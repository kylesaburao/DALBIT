--!strict
-- Riser: the RISER pattern as data (brief 85 item 13, docs/detail-notes/85-coordinated-firing/riser/README.md and
-- spec/patterns.py): the build. Four equal stages, strobes leading (ECLIPSE's six strobes, the stadium's 24 LED bars):
-- quarter notes all together, eighths alternating, a sixteenth chase, sixteenths all together; the strobe level rises
-- 0.4, 0.6, 0.8, 1.0 and the colour turns from the first to the second at stage 3. Under them every laser closes an iris
-- onto the meeting point (twelve equal steps over the first three stages, then closed), the heads glide their pools to it
-- over the same stages (ECLIPSE's from COLUMNS, the stadium's ring heads from RINGS) and hold it through stage 4; the
-- pars or washes and the LED step up; the build's last beat is black for the whole rig, the heads staying aimed. No
-- variants.
-- Time: every plan that spans the three closing stages starts at the section's start, so its iris steps and glide count
-- from there whatever stage it sits in (each stage's plan carries that stage's level and colour); the iris and glide scale
-- with the build's length through lookSpan and the move's share.
-- Group numbers are layer-local (FixtureOrders.groupsOf): ECLIPSE's strobes by RingSites (the outer four 45, 135, 225,
-- 315 then the inner two 90, 270) and its LED by Depth (wall, dj, haloE, corona, haloN, haloS, inner, haloW); the
-- stadium's lasers by Rings (deck, inner hoop, outer hoop, pylons, rim), its LED strips by Rings (r 53, 68, 98, 122, 146)
-- filling from the outside in, and its LED bars and washes by Blocks B1 to B8.
-- The REDUCE MOTION form has no strobes, no black beat and no glide: the iris is held half closed, the heads hold
-- COLUMNS or RINGS, and every level rises evenly from 0.4 to 0.8 across the build, in the first colour.
-- Landing light: a Landing plan per stage rises the brightness from Values.landing.base to its hot by stage, as a share
-- of the hot.
-- API:
--   Riser.Groups  the layer-local group numbers the plans use
--   Riser.build(values) -> Pattern
--     values: the ECLIPSE and stadium venue ids (Kit.ShowVenues' Id), Kit.ShowCoord.Grid's StepBeats and
--     ReduceFadeBeats, Kit.ClubLife.BarBeats and the landing light's brightness range (Kit.ShowCoord.Landing.Brightness
--     and BrightnessMax)
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_riser.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.Riser. Mirror of studio/club/client/Show/Coord/Patterns/Riser.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")
local PlanParts = require("./PlanParts")

type LayerPlan = CoordTypes.LayerPlan
type Stage = CoordTypes.Stage
type Grid = CoordTypes.Grid
type At = CoordTypes.At
type Colour = LaserNames.Colour

export type Values = {
	-- the venue ids (Kit.ShowVenues' Id)
	eclipse: string,
	stadium: string,
	stepBeats: number,
	reduceFadeBeats: number,
	barBeats: number,
	landing: CoordTypes.LandingLevels,
}

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local RULE = CoordNames.Rule
local LOOK = CoordNames.LaserLook
local HEAD_LOOK = CoordNames.HeadLook
local MOVE = CoordNames.Move
local COLOUR = LaserNames.Colour

local at = PlanParts.at
local steady = PlanParts.steady
local fired = PlanParts.fired
local dark = PlanParts.dark
local withLook = PlanParts.withLook
local rankSteps = PlanParts.rankSteps
local aim = PlanParts.aim
local snap = PlanParts.snap
local append = PlanParts.append

local NAME = "riser"
-- the build is cut into this many equal stages; the iris closes and the heads glide over the first of them but the last
local STAGES = 4
local CLOSING_STAGES = STAGES - 1
-- the spec's levels by stage: the lead layers', then the pars, washes and LED's
local STAGE_LEVELS = { 0.4, 0.6, 0.8, 1 }
local LAMP_LEVELS = { 0.3, 0.5, 0.7, 1 }
-- the first colour holds for the first two stages, the second for the last two
local FIRST_COLOUR_STAGES = 2
local FULL = 1
-- the iris held half closed, REDUCE MOTION
local HALF_IRIS = 1 / 2
-- REDUCE MOTION's levels rise from the first to the last
local REDUCED_FROM = 0.4
local REDUCED_TO = 0.8
-- a flash is this share of one step
local FLASH_SHARE = 1 / 2
-- the black beat is the build's last beat
local BLACK_BEATS = -1

-- ECLIPSE's layer-local groups
local STROBES_OUTER = { 1, 2, 3, 4 }
local STROBES_INNER = { 5, 6 }
local STROBES_ALL = { 1, 2, 3, 4, 5, 6 }
-- the outer strobes' chase takes a sixteenth a strobe; the inner two alternate on the eighths
local OUTER_CHASE_STEPS = { 0, 1, 2, 3 }
local INNER_ALTERNATE_STEPS = { 0, 2 }
local LED_DEPTH = { Wall = 1, Dj = 2, HaloE = 3, Corona = 4, HaloN = 5, HaloS = 6, Inner = 7, HaloW = 8 }
-- every element but the DJ light and the corona rises with the stage; the DJ light holds full, the corona joins at stage 4
local LED_STEPPING = {
	LED_DEPTH.Wall,
	LED_DEPTH.HaloE,
	LED_DEPTH.HaloN,
	LED_DEPTH.HaloS,
	LED_DEPTH.Inner,
	LED_DEPTH.HaloW,
}

-- the stadium's layer-local groups
local RING_LASERS = { Outer = 3, Pylon = 4 }
-- the iris uses the outer ring and the pylon hoops
local IRIS_RINGS = { RING_LASERS.Outer, RING_LASERS.Pylon }
-- the LED strip rings filling from the outside in: the rings lit by the end of each stage
local STRIPS_BY_STAGE = { { 5 }, { 4, 5 }, { 2, 3, 4, 5 }, { 1, 2, 3, 4, 5 } }
-- the bars' chase takes a sixteenth a block over a lap of two beats
local BLOCKS_LAP_BEATS = 2

local Riser = {}

-- the layer-local group numbers the plans use, for the test that checks them against FixtureOrders
Riser.Groups = table.freeze({
	StrobesOuter = STROBES_OUTER,
	StrobesInner = STROBES_INNER,
	LedDepth = LED_DEPTH,
	LedStepping = LED_STEPPING,
	RingLasers = RING_LASERS,
	StripsByStage = STRIPS_BY_STAGE,
})

local function stageStart(index: number): At
	return { share = (index - 1) / STAGES, beats = 0 }
end

local function blackStart(): At
	return { share = 1, beats = BLACK_BEATS }
end

-- the first colour for the first two stages, the second after
local function colourOf(index: number): Colour
	return if index <= FIRST_COLOUR_STAGES then COLOUR.Hero else COLOUR.Accent
end

local function flash(values: Values): number
	return values.stepBeats * FLASH_SHARE
end

-- a strobe grid: a flash every `lapBeats`, `offset` into it
local function strobeGrid(values: Values, lapBeats: number, offset: number?): Grid
	return { stepBeats = values.stepBeats, lapBeats = lapBeats, offsetBeats = offset, fireBeats = flash(values) }
end

-- the iris radius's steps: closing evenly from open (1) in CLOSING_STAGES * stage-beats equal steps, the value each step
-- opens at; closed after
local function irisSteps(values: Values): { number }
	local steps = CLOSING_STAGES * values.barBeats
	local out: { number } = {}
	for k = 0, steps - 1 do
		table.insert(out, 1 - k / steps)
	end
	return out
end

-- the iris plan of a stage: its steps count from the section's start (so every closing stage's plan draws the same
-- iris), the last stage's holding closed
local function irisPlan(
	values: Values,
	index: number,
	layer: string,
	order: string,
	groups: { number }?,
	look: string
): LayerPlan
	local plan = withLook(steady(layer, ROLE.Support, order, groups, STAGE_LEVELS[index], colourOf(index)), look, nil)
	if index <= CLOSING_STAGES then
		plan.lookSteps = irisSteps(values)
		plan.lookSpan = { share = CLOSING_STAGES / STAGES, beats = 0 }
		plan.start = at(0)
	else
		plan.lookSteps = { 0 }
		plan.lookSpan = { share = 1 / STAGES, beats = 0 }
	end
	return plan
end

-- the heads' glide from `home` to the meeting point across the closing stages and the hold on it: the same plan in every
-- stage (counted from the section's start), each at that stage's level and colour
local function glidePlan(index: number, home: string, hold: boolean?): LayerPlan
	local plan = aim(ORDER.All, STAGE_LEVELS[index], colourOf(index), { home, HEAD_LOOK.Meet }, 1, {
		kind = MOVE.Glide,
		window = { share = CLOSING_STAGES / STAGES, beats = 0 },
		land = { share = CLOSING_STAGES / STAGES, beats = 0 },
	})
	plan.start = at(0)
	if hold == true then
		plan.role = ROLE.Dark
		plan.levels = { base = 0 }
	end
	return plan
end

-- the landing light's brightness at a stage, as a share of the brightest
local function landingPlan(values: Values, index: number): LayerPlan
	local land = values.landing
	local brightness = land.base + (land.hot - land.base) * (index - 1) / (STAGES - 1)
	return steady(LAYER.Landing, ROLE.Support, ORDER.All, nil, brightness / land.hot, colourOf(index))
end

local function stageOf(index: number, lead: { string }, plans: { LayerPlan }): Stage
	return PlanParts.stage(stageStart(index), lead, plans)
end

local function blackStage(plans: { LayerPlan }): Stage
	return PlanParts.stage(blackStart(), {}, plans)
end

-- ECLIPSE ----------------------------------------------------------------------------------------------------------

local function eclipseStrobes(values: Values, index: number): { LayerPlan }
	local level = STAGE_LEVELS[index]
	local function on(groups: { number }, grid: Grid): LayerPlan
		return fired(LAYER.Strobes, ROLE.Lead, ORDER.RingSites, groups, grid, level, COLOUR.White)
	end
	local beat = strobeGrid(values, 1)
	if index == 1 then
		return { on(STROBES_ALL, beat) }
	elseif index == 2 then
		-- the outer four on the beat, the inner two on the off-beat
		return { on(STROBES_OUTER, beat), on(STROBES_INNER, strobeGrid(values, 1, 1 / 2)) }
	elseif index == 3 then
		return {
			rankSteps(on(STROBES_OUTER, beat), OUTER_CHASE_STEPS),
			rankSteps(on(STROBES_INNER, beat), INNER_ALTERNATE_STEPS),
		}
	end
	return { on(STROBES_ALL, strobeGrid(values, values.stepBeats)) }
end

local function eclipseStage(values: Values, index: number): Stage
	local lamp = LAMP_LEVELS[index]
	local plans: { LayerPlan } = {}
	append(plans, eclipseStrobes(values, index))
	table.insert(plans, irisPlan(values, index, LAYER.Lasers, ORDER.All, nil, LOOK.EclipseIris))
	table.insert(plans, glidePlan(index, HEAD_LOOK.Columns))
	table.insert(plans, steady(LAYER.Wash, ROLE.Support, ORDER.All, nil, lamp, COLOUR.Accent))
	if index < STAGES then
		table.insert(plans, steady(LAYER.Led, ROLE.Support, ORDER.Depth, LED_STEPPING, lamp, COLOUR.Accent))
		table.insert(plans, steady(LAYER.Led, ROLE.Support, ORDER.Depth, { LED_DEPTH.Dj }, FULL, COLOUR.Accent))
	else
		table.insert(plans, steady(LAYER.Led, ROLE.Support, ORDER.All, nil, lamp, COLOUR.Accent))
	end
	table.insert(plans, landingPlan(values, index))
	return stageOf(index, { LAYER.Strobes }, plans)
end

local function eclipseBlack(): Stage
	return blackStage({
		dark(LAYER.Lasers),
		glidePlan(STAGES, HEAD_LOOK.Columns, true),
		dark(LAYER.Strobes),
		dark(LAYER.Wash),
		dark(LAYER.Led),
	})
end

-- REDUCE MOTION: one level rising over the whole build
local function rising(plan: LayerPlan, colour: Colour): LayerPlan
	plan.levels = { base = REDUCED_FROM, hot = REDUCED_TO, rampOver = { share = 1, beats = 0 } }
	plan.colours = { base = colour }
	return plan
end

local function eclipseReduced(): Stage
	local iris = withLook(steady(LAYER.Lasers, ROLE.Lead, ORDER.All, nil, 0, COLOUR.Hero), LOOK.EclipseIris, nil)
	iris.lookSteps = { HALF_IRIS }
	local plans: { LayerPlan } = {
		rising(iris, COLOUR.Hero),
		rising(aim(ORDER.All, 0, COLOUR.Hero, { HEAD_LOOK.Columns }, 1, snap()), COLOUR.Hero),
		rising(steady(LAYER.Wash, ROLE.Support, ORDER.All, nil, 0, COLOUR.Hero), COLOUR.Hero),
		rising(steady(LAYER.Led, ROLE.Support, ORDER.All, nil, 0, COLOUR.Hero), COLOUR.Hero),
		dark(LAYER.Strobes),
	}
	return PlanParts.stage(at(0), { LAYER.Lasers }, plans)
end

-- the stadium ------------------------------------------------------------------------------------------------------

local function stadiumBars(values: Values, index: number): { LayerPlan }
	local level = STAGE_LEVELS[index]
	local function on(order: string, rule: CoordTypes.PhaseRule, grid: Grid): LayerPlan
		local plan = fired(LAYER.LedBars, ROLE.Lead, order, nil, grid, level, COLOUR.White)
		plan.rule = rule
		return plan
	end
	local beat = strobeGrid(values, 1)
	if index == 1 then
		return { on(ORDER.All, { kind = RULE.Unison }, beat) }
	elseif index == 2 then
		-- the odd blocks on the beat, the even blocks on the off-beat
		return { on(ORDER.Blocks, { kind = RULE.OddEven }, beat) }
	elseif index == 3 then
		-- a chase round the eight blocks, a sixteenth a block, each block twice a bar
		return { on(ORDER.Blocks, { kind = RULE.Chase }, strobeGrid(values, BLOCKS_LAP_BEATS)) }
	end
	return { on(ORDER.All, { kind = RULE.Unison }, strobeGrid(values, values.stepBeats)) }
end

local function stadiumStage(values: Values, index: number): Stage
	local lamp = LAMP_LEVELS[index]
	local plans: { LayerPlan } = {}
	append(plans, stadiumBars(values, index))
	table.insert(plans, irisPlan(values, index, LAYER.Lasers, ORDER.Rings, IRIS_RINGS, LOOK.StadiumIris))
	table.insert(plans, glidePlan(index, HEAD_LOOK.Rings))
	table.insert(plans, steady(LAYER.Wash, ROLE.Support, ORDER.All, nil, lamp, COLOUR.Accent))
	table.insert(plans, steady(LAYER.Led, ROLE.Support, ORDER.Rings, STRIPS_BY_STAGE[index], lamp, COLOUR.Accent))
	table.insert(plans, landingPlan(values, index))
	return stageOf(index, { LAYER.LedBars }, plans)
end

local function stadiumBlack(): Stage
	return blackStage({
		dark(LAYER.Lasers),
		glidePlan(STAGES, HEAD_LOOK.Rings, true),
		dark(LAYER.LedBars),
		dark(LAYER.Wash),
		dark(LAYER.Led),
	})
end

local function stadiumReduced(): Stage
	local iris =
		withLook(steady(LAYER.Lasers, ROLE.Lead, ORDER.Rings, IRIS_RINGS, 0, COLOUR.Hero), LOOK.StadiumIris, nil)
	iris.lookSteps = { HALF_IRIS }
	local plans: { LayerPlan } = {
		rising(iris, COLOUR.Hero),
		rising(aim(ORDER.All, 0, COLOUR.Hero, { HEAD_LOOK.Rings }, 1, snap()), COLOUR.Hero),
		rising(steady(LAYER.Wash, ROLE.Support, ORDER.All, nil, 0, COLOUR.Hero), COLOUR.Hero),
		rising(steady(LAYER.Led, ROLE.Support, ORDER.All, nil, 0, COLOUR.Hero), COLOUR.Hero),
		dark(LAYER.LedBars),
	}
	return PlanParts.stage(at(0), { LAYER.Lasers }, plans)
end

function Riser.build(values: Values): CoordTypes.Pattern
	local eclipse: { Stage } = {}
	local stadium: { Stage } = {}
	for index = 1, STAGES do
		table.insert(eclipse, eclipseStage(values, index))
		table.insert(stadium, stadiumStage(values, index))
	end
	table.insert(eclipse, eclipseBlack())
	table.insert(stadium, stadiumBlack())
	local byVenue: { [string]: CoordTypes.VenuePlan } = {
		[values.eclipse] = { stages = eclipse, reduced = { eclipseReduced() } },
		[values.stadium] = { stages = stadium, reduced = { stadiumReduced() } },
	}
	return {
		name = NAME,
		entries = { { section = CoordNames.Section.Build, venues = byVenue } },
		landing = values.landing,
	}
end

return table.freeze(Riser)
