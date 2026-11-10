--!strict
-- LaserPlanEpochs: the engine's REDUCE MOTION stretches, forceable layers and epochs, their contract LaserPlan's header
-- (each stretch's epochs, LaserDraw's contract): reducedOf, forcedOf and epochsOf, with EpochKey (a stretch part's
-- shapes as one key) and BetweenEpoch (between tracks' epoch). Allocation: the stretches and layers. State: none.
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserPlanEpochs. Mirror of
-- studio/club/client/Show/Laser/LaserPlanEpochs.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserDraw = require("./LaserDraw")
local LaserFit = require("./LaserFit")
local LaserNames = require("./LaserNames")
local LaserPlanLayers = require("./LaserPlanLayers")
local LaserScore = require("./LaserScore")

type Rig = LaserDraw.Rig
type Layer = LaserDraw.Layer
type Engine = LaserDraw.Engine

local PHASE = LaserNames.Phase
local COLOUR = LaserNames.Colour
-- a stretch part's shapes as one key (shapesKey): its hero's key and its accent's
local EPOCH_KEY = "%s|%s"
-- between tracks' epoch; every other epoch counts up from it
local BETWEEN_EPOCH = 0

local LaserPlanEpochs = {}

LaserPlanEpochs.EpochKey = EPOCH_KEY
LaserPlanEpochs.BetweenEpoch = BETWEEN_EPOCH

-- the layers (LaserPlanLayers)
local shapeOf, layerOf = LaserPlanLayers.shapeOf, LaserPlanLayers.layerOf

-- REDUCE MOTION's stretches, each its own run of turns
local function reducedOf(engine: Engine, score: LaserScore.Score): { LaserDraw.Reduced }
	local rig = engine.rig
	local out: { LaserDraw.Reduced } = {}
	local from: LaserNames.Colour = COLOUR.Hero
	local turns = LaserFit.turns()
	for _, r in score.reduced do
		local found = shapeOf(rig, r.shape)
		local layer: Layer? = nil
		if found ~= nil then
			LaserFit.newRun(turns)
			layer = layerOf(rig, found.level, found.shape, math.huge, rig.cap, r.colour, 1, turns)
		end
		local reduced: LaserDraw.Reduced =
			{ startBeat = r.startBeat, endBeat = r.endBeat, layer = layer, from = from, epoch = 0 }
		table.insert(out, reduced)
		from = r.colour
	end
	return out
end

local function forcedOf(rig: Rig): { [string]: Layer }
	local out: { [string]: Layer } = {}
	for key, found in rig.members do
		local layer = layerOf(rig, found.level, found.shape, math.huge, rig.cap, COLOUR.Hero, 1)
		if layer ~= nil then
			out[key] = layer
		end
	end
	return out
end

-- a stretch part's shapes as one key: its hero's and its accent's
local function shapesKey(hero: Layer?, accent: Layer?): string
	local h = if hero ~= nil then LaserDraw.key(hero.level, hero.shape) else ""
	local a = if accent ~= nil then LaserDraw.key(accent.level, accent.shape) else ""
	return string.format(EPOCH_KEY, h, a)
end

-- every epoch of the engine (the header): between's first, then the stretches' in time order (the burst's star and
-- its sunburst, the hero's, the sweep's bar), each new where its shapes differ from the part before; then each REDUCE MOTION stretch's
-- and each forceable shape's, apart. Steps and reduced stretches are frozen here
local function epochsOf(engine: Engine)
	engine.betweenEpoch = BETWEEN_EPOCH
	local n, last = BETWEEN_EPOCH, shapesKey(engine.between, nil)
	local function advance(key: string): number
		if key ~= last then
			n, last = n + 1, key
		end
		return n
	end
	for k, step in engine.steps do
		if step.phase == PHASE.Between then
			step.epoch, last = engine.betweenEpoch, shapesKey(engine.between, nil)
		else
			if step.star ~= nil and step.sunburst ~= nil then
				step.starEpoch = advance(shapesKey(step.star, nil))
				step.sunburstEpoch = advance(shapesKey(step.sunburst, nil))
			end
			step.epoch = advance(shapesKey(step.hero, step.accent))
			if step.sweep ~= nil then
				step.sweepEpoch = advance(shapesKey(step.sweep, step.accent))
			end
		end
		engine.steps[k] = table.freeze(step)
	end
	for k, r in engine.reduced do
		n += 1
		r.epoch = n
		engine.reduced[k] = table.freeze(r)
	end
	local keys: { string } = {}
	for key in engine.forced do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		n += 1
		engine.forcedEpoch[key] = n
	end
end

LaserPlanEpochs.reducedOf = reducedOf
LaserPlanEpochs.forcedOf = forcedOf
LaserPlanEpochs.epochsOf = epochsOf

return table.freeze(LaserPlanEpochs)
