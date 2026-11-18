--!strict
-- LaserPlanSteps: a track's stretches, their contract LaserPlan's header (each score slot's layers): poolsOf each
-- slot's pool of neighbour groups, and stepOf a stretch (its hero by its phase, a drop's accent, the burst, a build's
-- sweep bar, the forceable layer at each other level), its epochs not yet set. Levels lists every level a step fills
-- for a STAFF force that names no shape (every LaserNames.Level). Allocation: each stretch. State: none.
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserPlanSteps. Mirror of
-- studio/club/client/Show/Laser/LaserPlanSteps.luau. Test: studio/club/tests/show/laser_engine.luau.
local EnergyStep = require("./EnergyStep")
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserFit = require("./LaserFit")
local LaserNames = require("./LaserNames")
local LaserPlanLayers = require("./LaserPlanLayers")
local LaserScore = require("./LaserScore")
local SectionMap = require("./SectionMap")

type Rig = LaserDraw.Rig
type Layer = LaserDraw.Layer
type Step = LaserDraw.Step
type Engine = LaserDraw.Engine
type Shape = LaserNames.Shape
type Slot = LaserScore.Slot
type Colour = LaserNames.Colour
type Pool = LaserFit.Pool
type Turns = LaserFit.Turns

local SHAPE = LaserNames.Shape
local LEVEL = LaserNames.Level
local PHASE = LaserNames.Phase
local COLOUR = LaserNames.Colour
local LAYERS = LaserDraw.Layers
local LEVELS: { string } = { LEVEL.Fan, LEVEL.Group, LEVEL.Venue, LEVEL.Room }
local STEP = EnergyStep.Step

local LaserPlanSteps = {}

-- the fitting rule (LaserFit) and the layers (LaserPlanLayers)
local units, thin, whole, fit, groupsFrom =
	LaserFit.units, LaserFit.thin, LaserFit.whole, LaserFit.fit, LaserFit.groupsFrom
local shapeOf, newLayer, layerOf = LaserPlanLayers.shapeOf, LaserPlanLayers.newLayer, LaserPlanLayers.layerOf
local heroColour, heroBudget, budgeted =
	LaserPlanLayers.heroColour, LaserPlanLayers.heroBudget, LaserPlanLayers.budgeted

-- the forceable layer of the first shape of a menu at a level
local function firstAt(engine: Engine, order: { Shape }?, level: string): Layer?
	if order == nil then
		return nil
	end
	for _, shape in order do
		if LaserDraw.levelOf(shape) == level then
			local layer = engine.forced[LaserDraw.key(level, shape)]
			if layer ~= nil then
				return layer
			end
		end
	end
	return nil
end

-- each slot's pool by its index (the header): a groove (main) slot one group, walking the groups in azimuth order slot
-- by slot; a build's step its groups joining from the group after the last groove's, ceil(groups * step / steps) of
-- them; every other slot none (every laser). places holds a groove's group and a build's first group, by slot index
local function poolsOf(
	engine: Engine,
	score: LaserScore.Score,
	sections: SectionMap.Params
): ({ [number]: Pool }, { [number]: number })
	local layout = engine.rig.layout
	local groups = #layout.groupOrder
	local pools: { [number]: Pool } = {}
	local places: { [number]: number } = {}
	if groups == 0 then
		return pools, places
	end
	local walk, buildFirst = 0, 1
	for k, slot in score.slots do
		local energy = EnergyStep.ofPhase(slot.phase)
		if energy == STEP.Groove then
			walk += 1
			places[k] = (walk - 1) % groups + 1
			pools[k] = groupsFrom(layout, places[k], 1)
		elseif energy == STEP.Build then
			if slot.startBar == slot.segmentBar then
				buildFirst = walk % groups + 1
			end
			local steps = math.ceil(slot.shapeBars / sections.BuildStepBars)
			local step = math.min(slot.buildStep or steps, steps)
			places[k] = buildFirst
			pools[k] = groupsFrom(layout, buildFirst, math.ceil(groups * step / steps))
		end
	end
	return pools, places
end

-- a slot's hero layer by its phase (the header), its thinning taking turns when turns is given
local function heroLayer(engine: Engine, slot: Slot, pool: Pool?, turns: Turns?): Layer?
	local hero = slot.hero
	if hero == nil then
		return nil
	end
	local rig = engine.rig
	local found = shapeOf(rig, hero)
	if found == nil then
		return nil
	end
	local members, count, beams, bright, oneBeam = heroBudget(rig, slot, found, pool)
	local layer = budgeted(rig, found, members, count, beams, heroColour(slot), bright, LAYERS.Hero, oneBeam, turns)
	if layer == nil then
		-- an empty layer: it draws nothing, so its fallback shows (LaserFrame)
		return newLayer(found.level, found.shape, {}, heroColour(slot), bright, LAYERS.Hero, oneBeam)
	end
	return layer
end

-- a drop's accent (pick, the accent shape's members) and its hero, the accent at most AccentShare of the lit lasers and
-- of the beams, both within the cap, each thinning taking turns: the accent's from its own record (accentTurns), so an
-- accent's pick never spends the hero's turns
local function dropLayers(
	rig: Rig,
	slot: Slot,
	hero: Layer?,
	pick: LaserDraw.Members,
	turns: Turns,
	accentTurns: Turns
): (Layer?, Layer?)
	if hero == nil then
		return hero, nil
	end
	local level, shape = pick.level, pick.shape
	local heroPick = rig.members[LaserDraw.key(hero.level, hero.shape)]
	local heroWhole = whole(hero.level, hero.shape)
	local taken: { [number]: boolean } = {}
	local beamsLeft = rig.cap
	local from = pick.members
	if heroWhole then
		-- a whole-pick hero keeps every drawer; the accent takes from the rest (a whole-pick accent only untouched)
		for _, i in hero.members do
			taken[i] = true
		end
		beamsLeft -= #hero.members * (if hero.oneBeam then 1 else heroPick.perEmitter)
		from = {}
		for _, i in pick.members do
			if not taken[i] then
				table.insert(from, i)
			end
		end
		if whole(level, shape) and #from < #pick.members then
			from = {}
		end
	end
	local count = math.floor(rig.tuning.AccentShare * (#hero.members + #pick.members))
	local share = math.floor(rig.tuning.AccentShare * math.max(0, beamsLeft)) // math.max(1, pick.perEmitter)
	local accentMembers = fit(rig.layout, level, shape, from, math.min(count, share), accentTurns)
	for _, i in accentMembers do
		taken[i] = true
	end
	beamsLeft -= #accentMembers * pick.perEmitter
	local heroMembers = hero.members
	if not heroWhole then
		local rest: { number } = {}
		for _, i in heroPick.members do
			if not taken[i] then
				table.insert(rest, i)
			end
		end
		heroMembers = thin(rig.layout, rest, beamsLeft // math.max(1, heroPick.perEmitter), turns)
	end
	local colour: Colour = COLOUR.Accent
	local accentColour = slot.accentColour
	if accentColour ~= nil then
		colour = accentColour :: Colour
	end
	local newHero =
		newLayer(hero.level, hero.shape, table.clone(heroMembers), hero.colour, hero.bright, LAYERS.Hero, hero.oneBeam)
	if #accentMembers == 0 then
		return newHero, nil
	end
	return newHero, newLayer(level, shape, table.clone(accentMembers), colour, 1, LAYERS.Accent, false)
end

-- the burst's two layers: every laser of each shape
local function burstLayers(rig: Rig, slot: Slot): (Layer?, Layer?)
	local burst = LaserScore.Burst
	local colour: Colour = heroColour(slot)
	local star = layerOf(rig, LEVEL.Venue, burst[1], math.huge, math.huge, colour, 1)
	local sunburst = layerOf(rig, LEVEL.Venue, burst[2], math.huge, math.huge, colour, 1)
	if star == nil or sunburst == nil then
		rig.warn("a peak drop's burst has no lasers on this venue; the drop opens on its hero", slot.phase)
		return nil, nil
	end
	return star, sunburst
end

-- a stretch, its epochs not yet set (compile's epochs); its thinning takes turns (a drop's accent from accentTurns). A
-- drop with an accent thins its hero once, after the accent's pick, so a set it doesn't show takes no turn
local function stepOf(
	engine: Engine,
	score: LaserScore.Score,
	slot: Slot,
	sections: SectionMap.Params,
	pool: Pool?,
	turns: Turns,
	accentTurns: Turns
): Step
	local rig, map = engine.rig, sections
	local isBuild = slot.phase == PHASE.Build
	local steps = if isBuild then math.ceil(slot.shapeBars / map.BuildStepBars) else nil
	local accentShape = slot.accent
	local pick = if slot.phase == PHASE.Drop and accentShape ~= nil then shapeOf(rig, accentShape) else nil
	local hero = heroLayer(engine, slot, pool, if pick ~= nil then nil else turns)
	local accent: Layer? = nil
	if pick ~= nil then
		hero, accent = dropLayers(rig, slot, hero, pick, turns, accentTurns)
	end
	local star, sunburst = nil, nil
	if slot.burst then
		star, sunburst = burstLayers(rig, slot)
	end
	local sweep: Layer? = nil
	if isBuild and slot.lastBuildBar then
		local fan = rig.members[LaserDraw.key(LEVEL.Fan, SHAPE.Sweep)]
		if #fan.members > 0 then
			local unit = units(rig.layout, fan.members)[1]
			sweep = newLayer(LEVEL.Fan, SHAPE.Sweep, table.clone(unit), COLOUR.Hero, 1, LAYERS.Hero, false)
		end
	end
	local atLevel: { [string]: Layer } = {}
	for _, layer in { hero, accent } :: { Layer? } do
		if layer ~= nil then
			atLevel[layer.level] = layer
		end
	end
	for _, wanted in LEVELS do
		if atLevel[wanted] == nil then
			local order = LaserScore.order(score, slot.phase, false)
			local found = firstAt(engine, order, wanted)
			if found ~= nil then
				atLevel[wanted] = found
			end
		end
	end
	local bars = engine.bars
	local step: Step = {
		phase = slot.phase,
		startBeat = slot.startBeat,
		endBeat = slot.endBeat,
		startBar = slot.startBar,
		endBar = slot.startBar + slot.bars - 1,
		shapeBar = if isBuild then slot.segmentBar else slot.startBar,
		shapeBars = if isBuild then slot.shapeBars else slot.bars,
		turnBars = LaserField.turnBars(rig.layout.tuning, slot.phase, slot.buildStep, steps),
		hero = hero,
		accent = accent,
		heroFallbacks = {},
		accentFallbacks = {},
		star = star,
		sunburst = sunburst,
		sweep = sweep,
		darkBeat = slot.darkBeat,
		dropStart = slot.phase == PHASE.Drop and bars[slot.startBar].dropStart,
		whiteHits = slot.whiteHits,
		epoch = 0,
		starEpoch = nil,
		sunburstEpoch = nil,
		sweepEpoch = nil,
		atLevel = table.freeze(atLevel),
		sync = slot.sync,
	}
	return step
end

LaserPlanSteps.Levels = table.freeze(table.clone(LEVELS))
LaserPlanSteps.poolsOf = poolsOf
LaserPlanSteps.stepOf = stepOf

return table.freeze(LaserPlanSteps)
