--!strict
-- Canopy: the CANOPY pattern as data (brief 85 item 13; docs/detail-notes/85-coordinated-firing/canopy/README.md and
-- spec/patterns.py's canopy). The breakdown (the section map's calm and rest) at both venues: lasers lead quietly, one
-- flat sheet of 20 beams over the ECLIPSE floor (a 24-beam tent in the stadium) with a slow wave crossing it group by
-- group, read from one 32-step table; strobes pop one at a time on the off-beats; pars and washes sweep between the two
-- colours; heads and LED hold. Its REDUCE MOTION form keeps the wave at half depth, with no strobe, and the pars and
-- washes held in the first colour.
--   Canopy.build(values, far) -> Pattern
--     values: the Values below; far: the sheet's far-end heights in studs (the figure's FarLow and FarHigh, and
--     FarHeld, REDUCE MOTION's height); the landing light is steady at values.landing.Brightness
-- The step table: one wave value per grid step, held for the whole step, so every change falls on the step grid: a
-- sixteenth for the ECLIPSE sheet, an eighth for the stadium tent and for the pars and washes. A group reads it
-- LAG_STEPS behind the group before it. Level = base + (hot - base) * value; the pars' accent share is 1 - value.
-- The strobes flash white (white is for hits and strobes only). Orders (plans' groups are the layer's own groups of the order): ECLIPSE lasers by Lanes (south to north; the Booth
-- lasers are LANES_BOOTH), strobes by RingSites (the four outer strobes, then the inner two), pars by Rows (front, back);
-- the stadium by Blocks (lasers, strobes) and Halves (washes, front then back).
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_canopy.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.Canopy. Mirror of studio/club/client/Show/Coord/Patterns/Canopy.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")

type Pattern = CoordTypes.Pattern
type Stage = CoordTypes.Stage
type LayerPlan = CoordTypes.LayerPlan
type Grid = CoordTypes.Grid
type VenuePlan = CoordTypes.VenuePlan

export type FarEnd = { FarLow: number, FarHigh: number, FarHeld: number }
-- the build's values, read from Kit by the caller: PatternValues' fields, and stepBeats (Kit.ShowCoord.Grid.StepBeats,
-- the finest step, a sixteenth)
export type Values = {
	eclipse: string,
	hanmadang: string,
	stepBeats: number,
	barBeats: number,
	phraseBeats: number,
	reduceFadeBeats: number,
	landing: { Brightness: number, BrightnessMax: number },
}

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local RULE = CoordNames.Rule
local SECTION = CoordNames.Section
local HERO: LaserNames.Colour = LaserNames.Colour.Hero
local WHITE: LaserNames.Colour = LaserNames.Colour.White

local NAME = "canopy"
local LOOK_SHEET = CoordNames.LaserLook.CanopySheet
local LOOK_TENT = CoordNames.LaserLook.CanopyTent

-- the wave table, steps 0 to 16 (README "The step table"); steps 17 to 31 climb back by the same values
local WAVE_HALF =
	{ 1.00, 0.99, 0.96, 0.92, 0.85, 0.78, 0.69, 0.60, 0.50, 0.40, 0.31, 0.22, 0.15, 0.08, 0.04, 0.01, 0.00 }
-- steps a group reads behind the group before it: a beat at the ECLIPSE sheet's sixteenth, two at the tent's eighth
local LAG_STEPS = 4
-- levels at wave value 0 and 1: normal, and REDUCE MOTION's half depth
local LEVEL_LOW, LEVEL_HIGH = 0.25, 0.95
local LEVEL_LOW_REDUCED, LEVEL_HIGH_REDUCED = 0.43, 0.77
-- the ECLIPSE Booth lasers' groups in the lasers' own Lanes (south to north across the 12 lasers)
local LANES_BOOTH = table.freeze({ 5, 6, 7, 8 })
-- the held layers' levels
local HEAD_LEVEL = 0.25
local PAR_LEVEL = 0.5
local LED_LEVEL = 0.3
local LED_WALL_LEVEL = 0.4
-- the strobes' one low flash
local STROBE_LEVEL = 0.35
-- the ECLIPSE LED's groups in Depth (nearest the DJ first: wall, dj, haloE, corona, haloN, haloS, inner, haloW)
local LED_WALL_GROUP = 1
local LED_OTHER_GROUPS = table.freeze({ 2, 3, 4, 5, 6, 7, 8 })
-- ECLIPSE strobes' RingSites groups: the four outer strobes (45, 135, 225, 315), then the inner two (90, 270)
local STROBES_OUTER = table.freeze({ 1, 2, 3, 4 })
local STROBES_INNER = table.freeze({ 5, 6 })
-- steps (eighths) the back pair of pars and the back half of washes read behind the front: a quarter cycle
local COLOUR_LAG_STEPS = 8
-- a beat, the unit a grid's step and lap count in
local BEAT = 1
local AT_START: CoordTypes.At = table.freeze({ share = 0, beats = 0 })

-- the wave table, all steps
local function waveTable(): { number }
	local steps = (#WAVE_HALF - 1) * 2
	local out = table.create(steps)
	for k = 0, steps - 1 do
		out[k + 1] = WAVE_HALF[(if k <= #WAVE_HALF - 1 then k else steps - k) + 1]
	end
	return table.freeze(out)
end

local WAVE = waveTable()
local Canopy = {}

-- the pars' and washes' share of the accent colour: the wave's mirror image
local function accentTable(): { number }
	local out = table.create(#WAVE)
	for i, v in WAVE do
		out[i] = 1 - v
	end
	return table.freeze(out)
end

-- a held layer plan
local function hold(layer: string, level: number, order: string?, groups: { number }?): LayerPlan
	return {
		layer = layer,
		role = ROLE.Hold,
		order = order,
		groups = groups,
		levels = { base = level },
		colours = { base = HERO },
	}
end

local function dark(layer: string): LayerPlan
	return { layer = layer, role = ROLE.Dark, levels = { base = 0 }, colours = { base = HERO } }
end

local function stage(plans: { LayerPlan }): Stage
	return { start = AT_START, lead = { LAYER.Lasers }, plans = plans }
end

function Canopy.build(values: Values, far: FarEnd): Pattern
	local step = values.stepBeats
	local eighth = 2 * step
	local waveBeats = #WAVE * step
	local colourBeats = #WAVE * eighth
	local accent = accentTable()
	local tick = step / 2
	-- the far-end height as a share of the figure's range, per step: the wave itself; REDUCE MOTION holds one height
	local reducedFar = table.create(#WAVE, (far.FarHeld - far.FarLow) / (far.FarHigh - far.FarLow))

	-- each Booth laser's group reads the table LAG_STEPS behind the one to its south
	local boothSteps = table.create(#LANES_BOOTH, 0)
	for i = 1, #LANES_BOOTH do
		boothSteps[i] = LAG_STEPS * (i - 1)
	end
	table.freeze(boothSteps)

	local function sheet(reduced: boolean): LayerPlan
		local lo, hi = LEVEL_LOW, LEVEL_HIGH
		if reduced then
			lo, hi = LEVEL_LOW_REDUCED, LEVEL_HIGH_REDUCED
		end
		return {
			layer = LAYER.Lasers,
			role = ROLE.Lead,
			look = LOOK_SHEET,
			lookSteps = if reduced then table.freeze(reducedFar) else WAVE,
			order = ORDER.Lanes,
			groups = LANES_BOOTH,
			rule = { kind = RULE.Unison },
			rankSteps = boothSteps,
			grid = { stepBeats = step, lapBeats = waveBeats },
			levels = { base = lo, hot = hi, steps = WAVE },
			colours = { base = HERO },
		}
	end

	local function tent(reduced: boolean): LayerPlan
		local lo, hi = LEVEL_LOW, LEVEL_HIGH
		if reduced then
			lo, hi = LEVEL_LOW_REDUCED, LEVEL_HIGH_REDUCED
		end
		-- the tent's blocks, a full turn of the table over them (LAG_STEPS steps apart at eight blocks)
		return {
			layer = LAYER.Lasers,
			role = ROLE.Lead,
			look = LOOK_TENT,
			order = ORDER.Blocks,
			rule = { kind = RULE.Blocks, span = 1 },
			grid = { stepBeats = eighth, lapBeats = colourBeats },
			levels = { base = lo, hot = hi, steps = WAVE },
			colours = { base = HERO },
		}
	end

	-- pars and washes: level held, the accent's share stepping by the table, the second group a quarter cycle behind
	local function colourSweep(layer: string, order: string, groups: { number }?): LayerPlan
		return {
			layer = layer,
			role = ROLE.Support,
			order = order,
			groups = groups,
			rule = { kind = RULE.Unison },
			rankSteps = { 0, COLOUR_LAG_STEPS },
			grid = { stepBeats = eighth, lapBeats = colourBeats },
			levels = { base = PAR_LEVEL, steps = accent },
			colours = { base = HERO, mixBySteps = true },
		}
	end

	local function headsHold(look: string): LayerPlan
		local plan = hold(LAYER.Heads, HEAD_LEVEL)
		plan.heads = {
			looks = { look },
			holdBars = 1,
			move = { kind = CoordNames.Move.Snap, window = AT_START },
		}
		return plan
	end

	-- one low flash on every off-beat, one strobe (or block) a beat in turn; a lap is a bar (ECLIPSE) or two (stadium)
	local function strobeChase(
		layer: string,
		order: string,
		groups: { number }?,
		rankSteps: { number }?,
		count: number
	): LayerPlan
		return {
			layer = layer,
			role = ROLE.Support,
			order = order,
			groups = groups,
			rule = if rankSteps == nil then { kind = RULE.Blocks, span = 1 } else { kind = RULE.Unison },
			rankSteps = rankSteps,
			grid = { stepBeats = BEAT, lapBeats = count, offsetBeats = BEAT / 2, fireBeats = tick },
			levels = { base = 0, hot = STROBE_LEVEL },
			colours = { base = WHITE },
		}
	end

	local eclipsePlans: { LayerPlan } = {
		sheet(false),
		headsHold(CoordNames.HeadLook.Crown),
		strobeChase(LAYER.Strobes, ORDER.RingSites, STROBES_OUTER, { 0, 1, 2, 3 }, values.barBeats),
		{
			layer = LAYER.Strobes,
			role = ROLE.Support,
			order = ORDER.RingSites,
			groups = STROBES_INNER,
			rankSteps = { 0, 0 },
			rule = { kind = RULE.Unison },
			grid = { stepBeats = 2 * values.barBeats, lapBeats = 2 * values.barBeats, fireBeats = tick },
			levels = { base = 0, hot = STROBE_LEVEL },
			colours = { base = WHITE },
		},
		colourSweep(LAYER.Wash, ORDER.Rows, { 1, 2 }),
		hold(LAYER.Led, LED_LEVEL, ORDER.Depth, LED_OTHER_GROUPS),
		hold(LAYER.Led, LED_WALL_LEVEL, ORDER.Depth, { LED_WALL_GROUP }),
	}
	local eclipseReduced: { LayerPlan } = {
		sheet(true),
		headsHold(CoordNames.HeadLook.Crown),
		dark(LAYER.Strobes),
		hold(LAYER.Wash, PAR_LEVEL),
		hold(LAYER.Led, LED_LEVEL, ORDER.Depth, LED_OTHER_GROUPS),
		hold(LAYER.Led, LED_WALL_LEVEL, ORDER.Depth, { LED_WALL_GROUP }),
	}
	local stadiumPlans: { LayerPlan } = {
		tent(false),
		headsHold(CoordNames.HeadLook.OneRing),
		strobeChase(LAYER.LedBars, ORDER.Blocks, nil, nil, 2 * values.barBeats),
		colourSweep(LAYER.Wash, ORDER.Halves, nil),
		hold(LAYER.Led, LED_LEVEL),
	}
	local stadiumReduced: { LayerPlan } = {
		tent(true),
		headsHold(CoordNames.HeadLook.OneRing),
		dark(LAYER.LedBars),
		hold(LAYER.Wash, PAR_LEVEL),
		hold(LAYER.Led, LED_LEVEL),
	}

	local byVenue: { [string]: VenuePlan } = {
		[values.eclipse] = { stages = { stage(eclipsePlans) }, reduced = { stage(eclipseReduced) } },
		[values.hanmadang] = { stages = { stage(stadiumPlans) }, reduced = { stage(stadiumReduced) } },
	}
	return {
		name = NAME,
		entries = {
			{ section = SECTION.Calm, venues = byVenue },
			{ section = SECTION.Rest, venues = byVenue },
		},
		landing = { base = values.landing.Brightness, hot = values.landing.Brightness },
	}
end

return table.freeze(Canopy)
