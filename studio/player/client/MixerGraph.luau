--!strict
-- The Mixer's audio graph work (phase 5q; README section 29): pure Luau over an injected instance API, so the Mixer
-- (ReplicatedStorage.DalbitPlayer.Mixer) runs it on the client's instances and the offline tests
-- (studio/player/tests/settings.luau) on a mock tree.
-- Each Wire into an output (an AudioEmitter or an AudioDeviceOutput) gets its source's group fader between them: a
-- local AudioFader, one per source (a zone's player or filter or fader feeding many emitters has one), that the source
-- feeds by a local Wire and every Wire from that source into an output is re-pointed from. Faders mix their inputs, so
-- one fader per source keeps each chain's sound on its own emitters. The fader's group is the group of the AudioPlayer
-- the source's chain starts from (followed back through the Wires into each processor). A source whose chain starts at
-- something other than an AudioPlayer (a listener, a microphone: voice chat) is left alone. A fader's group is made
-- once, when the Wire is first taken, and the tag that makes a player Music can arrive after the client wires it, so
-- regroup (the Mixer calls it as the tag is added or removed) classifies the player again and moves each of its
-- chain's faders to the group it now has, at that group's volume. A Wire whose ends or
-- chain aren't all here yet waits, and is tried again (retry) as Wires arrive or change. Nothing is inserted twice:
-- a Wire already from a group fader, and the Mixer's own Wires, are passed over.
-- Every table is strong: a weak-keyed table drops an Instance's entry once no Lua value holds the Instance, though it
-- is still in the game (nothing on the client holds a server-built player), and its fader would stop hearing the
-- volume. Each Instance the graph files is released when api.onGone says it left the game (forget), and an Instance
-- that has left is not seen again: a stream-in brings a new one.
-- api (MixerGraph.Api):
--   kind(inst)          MixerGraph.KIND: Player (an AudioPlayer), Output (an emitter or a device output), Node (any
--                       other audio processor: a fader, a filter), or Other
--   source(wire), target(wire), setSource(wire, inst)
--   classify(player)    the player's group
--   fader(source, group) a new local AudioFader in the group, fed by `source` through a new local Wire; returns the
--                       fader and that Wire
--   volume(fader, v)    sets the fader's Volume
--   rename(fader, group) names the fader for its new group (as api.fader named it)
--   onGone(inst, fn)    calls fn once when inst leaves the game (destroyed or taken out of it)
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
	rename: (fader: any, group: string) -> (),
	onGone: (inst: any, fn: () -> ()) -> (),
}

-- what is known of a player for classify, and the map's group names
export type Facts = { tagged: boolean, tail: boolean?, character: boolean, assetGroup: string? }
export type GroupMap = { MusicGroup: string, CharacterGroup: string, DefaultGroup: string }

type Set = { [any]: boolean }

-- a source's group fader, the local Wire that feeds it, and the group
type Made = { fader: any, wire: any, group: string }

export type Graph = typeof(setmetatable(
	{} :: {
		api: Api,
		into: { [any]: Set },
		targetOf: { [any]: any },
		faders: { [any]: Made },
		ours: { [any]: string },
		groups: { [string]: Set },
		volumes: { [string]: number },
		pending: Set,
		hooked: Set,
	},
	MixerGraph
))

-- the longest chain followed back from a source: far past any built chain (player, filter, fader, filter), and a
-- stop for a loop of Wires
local MAX_DEPTH = 16

-- A player's group from what is known of it: tagged (it carries the music tag), tail (it is a crossfade's tail, music
-- without the tag), character (it is in a model with a
-- Humanoid), assetGroup (its asset's group, or nil); and the map's names: CharacterGroup and DefaultGroup. Music by
-- the tag or as a tail first, then a character's, then the asset's, then the default.
function MixerGraph.classify(facts: Facts, map: GroupMap): string
	if facts.tagged or facts.tail == true then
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
		into = {}, -- an instance -> the set of Wires (not the Mixer's) whose target it is
		targetOf = {}, -- a Wire -> the target it is filed under in `into`
		faders = {}, -- a source -> its group fader, that fader's Wire and the group
		ours = {}, -- the Mixer's own faders and Wires -> their group
		groups = {}, -- a group -> the set of its faders
		volumes = {}, -- a group -> its volume
		pending = {}, -- Wires waiting for their ends or their chain
		hooked = {}, -- the instances api.onGone is already watching
	}
	return setmetatable(self, MixerGraph)
end

-- has api.onGone release `inst` when it leaves the game, once
local function hook(self: Graph, inst: any)
	if self.hooked[inst] == nil then
		self.hooked[inst] = true
		self.api.onGone(inst, function()
			MixerGraph.forget(self, inst)
		end)
	end
end

-- Drops everything filed under `inst`, in every role it can hold: a Wire (its target filing, its wait), a target (the
-- Wires filed under it) and a source (its group fader, with that fader's Wire).
function MixerGraph.forget(self: Graph, inst: any)
	self.hooked[inst] = nil
	self.pending[inst] = nil
	local target = self.targetOf[inst]
	if target ~= nil then
		self.targetOf[inst] = nil
		local set = self.into[target]
		if set ~= nil then
			set[inst] = nil
			if next(set) == nil then
				self.into[target] = nil
			end
		end
	end
	local wires = self.into[inst]
	if wires ~= nil then
		self.into[inst] = nil
		for wire in wires do
			self.targetOf[wire] = nil
		end
	end
	local made = self.faders[inst]
	if made ~= nil then
		self.faders[inst] = nil
		self.ours[made.fader], self.ours[made.wire] = nil, nil
		local set = self.groups[made.group]
		if set ~= nil then
			set[made.fader] = nil
		end
	end
end

-- file `wire` under its current target, for following chains back
function MixerGraph.index(self: Graph, wire: any)
	hook(self, wire)
	local old, new = self.targetOf[wire], self.api.target(wire)
	if old == new then
		return
	end
	if old ~= nil and self.into[old] ~= nil then
		self.into[old][wire] = nil
	end
	self.targetOf[wire] = new
	if new ~= nil then
		hook(self, new)
		local set = self.into[new]
		if set == nil then
			set = {}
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

-- Whether `player` is one of the AudioPlayers the chain of `inst` starts from: through any of its incoming Wires, not
-- only the first root finds (a node fed by two players, as a zone's fader is while a crossfade's tail plays).
local function reaches(self: Graph, inst: any, player: any, depth: number): boolean
	if inst == player then
		return true
	end
	local wires = self.into[inst]
	if wires == nil or depth >= MAX_DEPTH or self.api.kind(inst) ~= MixerGraph.KIND.Node then
		return false
	end
	for wire in wires do
		local from = self.api.source(wire)
		if from ~= nil and reaches(self, from, player, depth + 1) then
			return true
		end
	end
	return false
end

-- source's group fader, made the first time
function MixerGraph.faderOf(self: Graph, source: any, group: string): any
	local made = self.faders[source]
	if made ~= nil then
		return made.fader
	end
	local fader, wire = self.api.fader(source, group)
	self.faders[source] = { fader = fader, wire = wire, group = group }
	hook(self, source)
	self.ours[fader], self.ours[wire] = group, group
	local set = self.groups[group]
	if set == nil then
		set = {}
		self.groups[group] = set
	end
	set[fader] = true
	local v = self.volumes[group]
	if v ~= nil then
		self.api.volume(fader, v)
	end
	return fader
end

-- Classifies `player` again and moves every group fader whose chain starts at it (through any of its Wires) to the group it has now: out of the old
-- group's set and into the new one's, filed in `ours` under it, renamed and set to the new group's volume when one is
-- set. Returns how many faders moved. For a tag added or removed after the Wires were taken.
function MixerGraph.regroup(self: Graph, player: any): number
	local group = self.api.classify(player)
	local moving = {}
	for source, made in self.faders do
		if made.group ~= group and reaches(self, source, player, 0) then
			table.insert(moving, made)
		end
	end
	for _, made in moving do
		local old = self.groups[made.group]
		if old ~= nil then
			old[made.fader] = nil
		end
		local set = self.groups[group]
		if set == nil then
			set = {}
			self.groups[group] = set
		end
		set[made.fader] = true
		made.group = group
		self.ours[made.fader], self.ours[made.wire] = group, group
		self.api.rename(made.fader, group)
		local v = self.volumes[group]
		if v ~= nil then
			self.api.volume(made.fader, v)
		end
	end
	return #moving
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
