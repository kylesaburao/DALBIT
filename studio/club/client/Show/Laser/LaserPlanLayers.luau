--!strict
-- LaserPlanLayers: a stretch's layers from a shape's members, their contract LaserPlan's header (members, the beam cap
-- and the budgets): shapeOf a wanted shape's members, newLayer, layerOf a capped hero layer, heroColour, everyLaser
-- whether a slot's hero takes every laser (brief 76 item 16: a main section's fan move, while the engine's MainAllLasers
-- holds, takes every laser at one beam each up to the beam cap, its pool set aside), heroBudget a slot's budget by its
-- phase, and budgeted a layer from a budget. Allocation: each layer. State: none.
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserPlanLayers. Mirror of
-- studio/club/client/Show/Laser/LaserPlanLayers.luau. Test: studio/club/tests/show/laser_engine.luau.
local EnergyStep = require("./EnergyStep")
local LaserDraw = require("./LaserDraw")
local LaserFit = require("./LaserFit")
local LaserNames = require("./LaserNames")
local LaserScore = require("./LaserScore")

type Rig = LaserDraw.Rig
type Layer = LaserDraw.Layer
type Slot = LaserScore.Slot
type Colour = LaserNames.Colour
type Pool = LaserFit.Pool
type Turns = LaserFit.Turns

local LEVEL = LaserNames.Level
local COLOUR = LaserNames.Colour
local LAYERS = LaserDraw.Layers
local STEP = EnergyStep.Step

local LaserPlanLayers = {}

-- the fitting rule (LaserFit)
local units, whole, fit, within = LaserFit.units, LaserFit.whole, LaserFit.fit, LaserFit.within

-- a wanted shape's members on the venue; nil, warned, for a shape with none or that isn't at a level
local function shapeOf(rig: Rig, shape: string): LaserDraw.Members?
	local level = LaserDraw.levelOf(shape)
	local found = if level ~= nil then rig.members[LaserDraw.key(level, shape)] else nil
	if found == nil or #found.members == 0 then
		rig.warn("a shape has no lasers on this venue; its layer stays dark", shape)
		return nil
	end
	return found
end

local function newLayer(
	level: string,
	shape: string,
	members: { number },
	colour: Colour,
	bright: number,
	index: number,
	oneBeam: boolean
): Layer
	local layer: Layer = {
		level = level,
		shape = shape,
		members = table.freeze(members),
		colour = colour,
		bright = bright,
		index = index,
		oneBeam = oneBeam,
	}
	return table.freeze(layer)
end

-- a hero layer of a shape at its level, its members capped to count lasers and the beam cap left; a roof shape under a
-- cap lights one beam per laser (brief 55 items 25 and 27: a forced, reduced or between roof shape), the uncapped burst
-- its whole fans
local function layerOf(
	rig: Rig,
	level: string,
	shape: string,
	count: number,
	beams: number,
	colour: Colour,
	bright: number,
	turns: Turns?
): Layer?
	local found = rig.members[LaserDraw.key(level, shape)]
	if found == nil or #found.members == 0 then
		return nil
	end
	local oneBeam = whole(level, shape) and beams < math.huge
	local most = if oneBeam then 1 else math.max(1, found.perEmitter)
	local members = fit(rig.layout, level, shape, found.members, math.min(count, beams // most), turns)
	return newLayer(level, shape, table.clone(members), colour, bright, LAYERS.Hero, oneBeam)
end

-- a slot's hero colour role (the score sets it on every lit slot)
local function heroColour(slot: Slot): Colour
	local colour = slot.heroColour
	return if colour ~= nil then colour :: Colour else COLOUR.Hero
end

-- whether a slot's hero of a level takes every laser (the header)
local function everyLaser(rig: Rig, slot: Slot, level: string): boolean
	return rig.tuning.MainAllLasers and level == LEVEL.Fan and EnergyStep.ofPhase(slot.phase) == STEP.Groove
end

-- a slot's hero budget by its phase (the header): the members it may use, the most lasers and beams it lights, and
-- its level
local function heroBudget(
	rig: Rig,
	slot: Slot,
	found: LaserDraw.Members,
	pool: Pool?
): ({ number }, number, number, number, boolean)
	local level, all = found.level, within(found, pool)
	local beams = rig.cap
	local energy = EnergyStep.ofPhase(slot.phase)
	local calm = energy == STEP.Calm
	-- one beam per laser: a calm layer (item 9), or a roof shape drawn by its whole core (brief 55 item 25)
	local oneBeam = calm or whole(level, found.shape)
	if calm then
		beams = math.min(rig.cap, rig.tuning.CalmBeams)
	elseif everyLaser(rig, slot, level) then
		all, oneBeam = found.members, true
	elseif energy == STEP.Groove then
		beams = math.min(rig.cap, rig.tuning.GrooveBeams)
	end
	if slot.sparse then
		local bright = if level == LEVEL.Fan then 1 else rig.tuning.IntroLevel
		local first = units(rig.layout, all)[1]
		return all, if level == LEVEL.Fan then (if first ~= nil then #first else 0) else #all, beams, bright, oneBeam
	end
	return all, #all, beams, 1, oneBeam
end

-- a layer of a shape from its budget: members, at most count of them and beams beams
local function budgeted(
	rig: Rig,
	found: LaserDraw.Members,
	members: { number },
	count: number,
	beams: number,
	colour: Colour,
	bright: number,
	index: number,
	oneBeam: boolean,
	turns: Turns?
): Layer?
	local most = if oneBeam then 1 else math.max(1, found.perEmitter)
	local fitted = fit(rig.layout, found.level, found.shape, members, math.min(count, beams // most), turns)
	if #fitted == 0 then
		return nil
	end
	return newLayer(found.level, found.shape, table.clone(fitted), colour, bright, index, oneBeam)
end

LaserPlanLayers.shapeOf = shapeOf
LaserPlanLayers.newLayer = newLayer
LaserPlanLayers.layerOf = layerOf
LaserPlanLayers.heroColour = heroColour
LaserPlanLayers.everyLaser = everyLaser
LaserPlanLayers.heroBudget = heroBudget
LaserPlanLayers.budgeted = budgeted

return table.freeze(LaserPlanLayers)
