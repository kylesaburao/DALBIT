-- The Mixer's audio graph work (phase 5q; README section 27): pure Luau over an injected instance API, so the Mixer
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
-- api:
--   kind(inst)          "player" (an AudioPlayer), "output" (an emitter or a device output), "node" (any other audio
--                       processor: a fader, a filter), or "other"
--   source(wire), target(wire), setSource(wire, inst)
--   classify(player)    the player's group
--   fader(source, group) a new local AudioFader in the group, fed by `source` through a new local Wire; returns the
--                       fader and that Wire
--   volume(fader, v)    sets the fader's Volume
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixerGraph. Mirror of studio/player/client/MixerGraph.luau in the
-- project folder.
local MixerGraph = {}
MixerGraph.__index = MixerGraph

-- the longest chain followed back from a source: far past any built chain (player, filter, fader, filter), and a
-- stop for a loop of Wires
local MAX_DEPTH = 16

local function weak()
	return setmetatable({}, { __mode = "k" })
end

-- A player's group from what is known of it: tagged (it carries the music tag), character (it is in a model with a
-- Humanoid), assetGroup (its asset's group, or nil); and the map's names: CharacterGroup and DefaultGroup. Music by
-- the tag first, then a character's, then the asset's, then the default.
function MixerGraph.classify(facts, map): string
	if facts.tagged then
		return map.MusicGroup
	elseif facts.character then
		return map.CharacterGroup
	end
	return facts.assetGroup or map.DefaultGroup
end

function MixerGraph.new(api)
	return setmetatable({
		api = api,
		into = weak(), -- an instance -> the set of Wires (not the Mixer's) whose target it is
		targetOf = weak(), -- a Wire -> the target it is filed under in `into`
		faders = weak(), -- a source -> its group fader
		ours = weak(), -- the Mixer's own faders and Wires -> their group
		groups = {}, -- a group -> the set of its faders (weak)
		volumes = {}, -- a group -> its volume
		pending = weak(), -- Wires waiting for their ends or their chain
	}, MixerGraph)
end

-- file `wire` under its current target, for following chains back
function MixerGraph:index(wire)
	local old, new = self.targetOf[wire], self.api.target(wire)
	if old == new then
		return
	end
	if old and self.into[old] then
		self.into[old][wire] = nil
	end
	self.targetOf[wire] = new
	if new then
		self.into[new] = self.into[new] or weak()
		self.into[new][wire] = true
	end
end

-- The AudioPlayer `inst`'s chain starts from: inst itself, or followed back through the Wires into a processor.
-- Returns the player, or nil and whether the chain is foreign (it starts elsewhere: leave it) rather than incomplete
-- (try again later).
function MixerGraph:root(inst, depth: number?): (any, boolean)
	depth = depth or 0
	local kind = self.api.kind(inst)
	if kind == "player" then
		return inst, false
	elseif kind ~= "node" or (depth :: number) >= MAX_DEPTH then
		return nil, true
	end
	local foreign = false
	for wire in self.into[inst] or {} do
		local from = self.api.source(wire)
		if from then
			local player, isForeign = self:root(from, (depth :: number) + 1)
			if player then
				return player, false
			end
			foreign = foreign or isForeign
		end
	end
	return nil, foreign
end

-- source's group fader, made the first time
function MixerGraph:faderOf(source, group: string)
	local fader = self.faders[source]
	if fader then
		return fader
	end
	local wire
	fader, wire = self.api.fader(source, group)
	self.faders[source] = fader
	self.ours[fader], self.ours[wire] = group, group
	self.groups[group] = self.groups[group] or weak()
	self.groups[group][fader] = true
	local v = self.volumes[group]
	if v then
		self.api.volume(fader, v)
	end
	return fader
end

-- Considers `wire` (new, or its ends changed): files it, and puts its source's group fader before an output. Returns
-- "done" (its fader is in), "pending" (waiting), or "skip" (not the Mixer's: the Mixer's own, not into an output, or
-- a foreign chain).
function MixerGraph:consider(wire): string
	if self.ours[wire] then
		return "skip"
	end
	self:index(wire)
	self.pending[wire] = nil
	local from, to = self.api.source(wire), self.api.target(wire)
	if not (from and to) then
		self.pending[wire] = true
		return "pending"
	end
	if self.api.kind(to) ~= "output" then
		return "skip"
	end
	if self.ours[from] then
		return "done"
	end
	local player, foreign = self:root(from)
	if not player then
		if foreign then
			return "skip"
		end
		self.pending[wire] = true
		return "pending"
	end
	self.api.setSource(wire, self:faderOf(from, self.api.classify(player)))
	return "done"
end

-- tries every waiting Wire again
function MixerGraph:retry()
	local waiting = {}
	for wire in self.pending do
		table.insert(waiting, wire)
	end
	for _, wire in waiting do
		self:consider(wire)
	end
end

-- sets every fader of `group`, now and as they are made
function MixerGraph:setVolume(group: string, v: number)
	self.volumes[group] = v
	for fader in self.groups[group] or {} do
		self.api.volume(fader, v)
	end
end

return MixerGraph
