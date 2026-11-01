--!strict
-- The Mixer's audio graph work (phase 5q; README section 29): pure Luau over an injected instance API, so the Mixer
-- (ReplicatedStorage.DalbitPlayer.Mixer) runs it on the client's instances and the offline tests
-- (studio/player/tests/settings.luau) on a mock tree.
-- Each Wire into an output (an AudioEmitter or an AudioDeviceOutput) gets its source's group fader between them: a
-- local AudioFader, one per source (a zone's player or filter or fader feeding many emitters has one), that the source
-- feeds by a local Wire and every Wire from that source into an output is re-pointed from. Faders mix their inputs, so
-- one fader per source keeps each chain's sound on its own emitters. The fader's group is the group of the AudioPlayer
-- the source's chain starts from (followed back through the Wires into each processor). A source whose chain starts at
-- something other than an AudioPlayer (a listener, a microphone: voice chat) is left alone. A Wire whose ends or
-- chain aren't all here yet waits, and is tried again (retry) as Wires arrive or change. Nothing is inserted twice:
-- a Wire already from a group fader, and the Mixer's own Wires, are passed over.
-- api (MixerGraph.Api):
--   kind(inst)          MixerGraph.KIND: Player (an AudioPlayer), Output (an emitter or a device output), Node (any
--                       other audio processor: a fader, a filter), or Other
--   source(wire), target(wire), setSource(wire, inst)
--   classify(player)    the player's group
--   fader(source, group) a new local AudioFader in the group, fed by `source` through a new local Wire; returns the
--                       fader and that Wire
--   volume(fader, v)    sets the fader's Volume
-- consider answers one of MixerGraph.RESULT: Done, Pending or Skip.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixerGraph. Mirror of studio/player/client/MixerGraph.luau in the
-- project folder.
local MixerGraph = {}
MixerGraph.__index = MixerGraph

-- an instance's kind, as api.kind answers it
MixerGraph.KIND = table.freeze({
	Player = "player",
	Output = "output",
	Node = "node",
	Other = "other",
})

-- what consider did with a Wire
MixerGraph.RESULT = table.freeze({
	Done = "done",
	Pending = "pending",
	Skip = "skip",
})

-- the instance API the graph works through: Instances on a client, plain tables in the tests
export type Api = {
	kind: (inst: any) -> string,
	source: (wire: any) -> any,
	target: (wire: any) -> any,
	setSource: (wire: any, inst: any) -> (),
	classify: (player: any) -> string,
	fader: (source: any, group: string) -> (any, any),
	volume: (fader: any, v: number) -> (),
}

-- what is known of a player for classify, and the map's group names
export type Facts = { tagged: boolean, character: boolean, assetGroup: string? }
export type GroupMap = { MusicGroup: string, CharacterGroup: string, DefaultGroup: string }

type Set = { [any]: boolean }

export type Graph = typeof(setmetatable(
	{} :: {
		api: Api,
		into: { [any]: Set },
		targetOf: { [any]: any },
		faders: { [any]: any },
		ours: { [any]: string },
		groups: { [string]: Set },
		volumes: { [string]: number },
		pending: Set,
	},
	MixerGraph
))

-- the longest chain followed back from a source: far past any built chain (player, filter, fader, filter), and a
-- stop for a loop of Wires
local MAX_DEPTH = 16

-- a table whose keys don't keep their instances alive
local function weak(): any
	return setmetatable({}, { __mode = "k" })
end

-- A player's group from what is known of it: tagged (it carries the music tag), character (it is in a model with a
-- Humanoid), assetGroup (its asset's group, or nil); and the map's names: CharacterGroup and DefaultGroup. Music by
-- the tag first, then a character's, then the asset's, then the default.
function MixerGraph.classify(facts: Facts, map: GroupMap): string
	if facts.tagged then
		return map.MusicGroup
	elseif facts.character then
		return map.CharacterGroup
	elseif facts.assetGroup ~= nil then
		return facts.assetGroup
	end
	return map.DefaultGroup
end

function MixerGraph.new(api: Api): Graph
	local self = {
		api = api,
		into = weak(), -- an instance -> the set of Wires (not the Mixer's) whose target it is
		targetOf = weak(), -- a Wire -> the target it is filed under in `into`
		faders = weak(), -- a source -> its group fader
		ours = weak(), -- the Mixer's own faders and Wires -> their group
		groups = {}, -- a group -> the set of its faders (weak)
		volumes = {}, -- a group -> its volume
		pending = weak(), -- Wires waiting for their ends or their chain
	}
	return setmetatable(self, MixerGraph)
end

-- file `wire` under its current target, for following chains back
function MixerGraph.index(self: Graph, wire: any)
	local old, new = self.targetOf[wire], self.api.target(wire)
	if old == new then
		return
	end
	if old ~= nil and self.into[old] ~= nil then
		self.into[old][wire] = nil
	end
	self.targetOf[wire] = new
	if new ~= nil then
		local set = self.into[new]
		if set == nil then
			set = weak()
			self.into[new] = set
		end
		set[wire] = true
	end
end

-- The AudioPlayer `inst`'s chain starts from: inst itself, or followed back through the Wires into a processor.
-- Returns the player, or nil and whether the chain is foreign (it starts elsewhere: leave it) rather than incomplete
-- (try again later).
function MixerGraph.root(self: Graph, inst: any, depth: number?): (any, boolean)
	local d = if depth ~= nil then depth else 0
	local kind = self.api.kind(inst)
	if kind == MixerGraph.KIND.Player then
		return inst, false
	elseif kind ~= MixerGraph.KIND.Node or d >= MAX_DEPTH then
		return nil, true
	end
	local foreign = false
	local wires = self.into[inst]
	if wires == nil then
		return nil, foreign
	end
	for wire in wires do
		local from = self.api.source(wire)
		if from ~= nil then
			local player, isForeign = MixerGraph.root(self, from, d + 1)
			if player ~= nil then
				return player, false
			end
			foreign = foreign or isForeign
		end
	end
	return nil, foreign
end

-- source's group fader, made the first time
function MixerGraph.faderOf(self: Graph, source: any, group: string): any
	local fader = self.faders[source]
	if fader ~= nil then
		return fader
	end
	local wire
	fader, wire = self.api.fader(source, group)
	self.faders[source] = fader
	self.ours[fader], self.ours[wire] = group, group
	local set = self.groups[group]
	if set == nil then
		set = weak()
		self.groups[group] = set
	end
	set[fader] = true
	local v = self.volumes[group]
	if v ~= nil then
		self.api.volume(fader, v)
	end
	return fader
end

-- Considers `wire` (new, or its ends changed): files it, and puts its source's group fader before an output. Returns
-- RESULT.Done (its fader is in), RESULT.Pending (waiting), or RESULT.Skip (not the Mixer's: the Mixer's own, not into
-- an output, or a foreign chain).
function MixerGraph.consider(self: Graph, wire: any): string
	if self.ours[wire] ~= nil then
		return MixerGraph.RESULT.Skip
	end
	MixerGraph.index(self, wire)
	self.pending[wire] = nil
	local from, to = self.api.source(wire), self.api.target(wire)
	if from == nil or to == nil then
		self.pending[wire] = true
		return MixerGraph.RESULT.Pending
	end
	if self.api.kind(to) ~= MixerGraph.KIND.Output then
		return MixerGraph.RESULT.Skip
	end
	if self.ours[from] ~= nil then
		return MixerGraph.RESULT.Done
	end
	local player, foreign = MixerGraph.root(self, from)
	if player == nil then
		if foreign then
			return MixerGraph.RESULT.Skip
		end
		self.pending[wire] = true
		return MixerGraph.RESULT.Pending
	end
	self.api.setSource(wire, MixerGraph.faderOf(self, from, self.api.classify(player)))
	return MixerGraph.RESULT.Done
end

-- tries every waiting Wire again
function MixerGraph.retry(self: Graph)
	local waiting = {}
	for wire in self.pending do
		table.insert(waiting, wire)
	end
	for _, wire in waiting do
		MixerGraph.consider(self, wire)
	end
end

-- sets every fader of `group`, now and as they are made
function MixerGraph.setVolume(self: Graph, group: string, v: number)
	self.volumes[group] = v
	local set = self.groups[group]
	if set == nil then
		return
	end
	for fader in set do
		self.api.volume(fader, v)
	end
end

return MixerGraph
