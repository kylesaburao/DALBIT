--!strict
-- KickWave: the KICK WAVE pattern as data (brief 85 item 13; docs/detail-notes/85-coordinated-firing/kickwave/README.md
-- and spec/patterns.py's kickwave). Main sections, the even 8-bar phrases, lasers lead: aims stay still and the firing
-- travels. Twice a bar (beats 1 and 3) a wave leaves the DJ (the stage), each rank an eighth note after the one before,
-- each firing for an eighth: the first colour on beat 1, the second on beat 3. The last wave of every second bar is left
-- out (half a bar with no lasers). Pars, washes and LED fire with the same rank, the heads hold at 0.5 and change look
-- in the gap (ECLIPSE COLUMNS and SPREAD, the stadium RINGS and SPIRAL, every two bars), the strobes are dark.
-- The rank maps (rankSteps, parallel to a plan's groups, by the layer's own groups of the order):
--   ECLIPSE   lasers Rows 1 to 4 on steps 0 to 3 by the rule (the DJ's fan, Walls 4 and 6, Walls 3 and 5, Walls 1 and 2);
--             pars Rows 1 and 2 (front, back) on steps 1 and 2; the LED by Quarters: DJ light, wall and the east arc
--             (quarter 1) on step 0, the north and south arcs (2 and 4) on steps 1 and 2, the west arc (3) on step 3
--   stadium   Rings: the lasers' five groups (deck, inner ring, outer ring, pylons, rim) on steps 0, 1, 2, 3, 3; the
--             LED strips' five (r 53, 68, 98, 122, 146) on 0, 1, 1, 2, 2; the washes' one (the rim's band) on 3
-- Variants (list order is the spec's; the track's pick is PatternSlot.variant, offset 1 so a track's two main looks are
-- not always the same pairing): OUT every wave runs from the stage outward; BOUNCE the beat-3 wave runs back in;
-- SIDES the beat-1 wave fires one half of the room (ECLIPSE north, the stadium front), the beat-3 wave the other, and
-- each half sits out one wave in 4 bars (bar 2's beat 3 and bar 4's beat 1). The base grid leaves out cycles 3 and 7 of
-- every 8 (the second and fourth bar's beat-3 wave); SIDES' patch moves the second rest to cycle 6.
-- The figures are LaserCoordFigures' (CoordNames.LaserLook); each picks its own lasers and the plan's groups only gate
-- the firing. REDUCE MOTION holds the figure at 0.5 in the first colour with no fire: ECLIPSE the DJ's fan thinned to 10
-- beams and the three crossings at two beams (22 beams), the stadium the rim, lower pylon and inner hoops (32 beams),
-- heads, pars, washes and LED held, the colours swapping on phrase lines.
-- API:
--   KickWave.build(values) -> Pattern    the pattern for values' two venues (PatternValues)
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_kickwave.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.KickWave. Mirror of
-- studio/club/client/Show/Coord/Patterns/KickWave.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")
local PatternParts = require("./PatternParts")
local PatternValues = require("./PatternValues")

type Pattern = CoordTypes.Pattern
type LayerPlan = CoordTypes.LayerPlan
type Stage = CoordTypes.Stage
type Grid = CoordTypes.Grid
type Values = PatternValues.Values

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local RULE = CoordNames.Rule
local MOVE = CoordNames.Move
local HEAD_LOOK = CoordNames.HeadLook
local LOOK = CoordNames.LaserLook
local HERO: LaserNames.Colour = LaserNames.Colour.Hero
local ACCENT: LaserNames.Colour = LaserNames.Colour.Accent

local NAME = "kick_wave"
-- the spec's landing-light brightness for this pattern, steady (kickwave/README.md "Landing-light brightness")
local LANDING_BRIGHTNESS = 8
-- the cycle: a wave is half a bar, its ranks an eighth note apart, each fire an eighth long; twice a bar
local EIGHTHS_PER_BAR = 8
local WAVES_PER_BAR = 2
-- the rest cycles' block: four bars of two waves; the base leaves out the second and fourth bar's beat-3 wave, SIDES
-- the second bar's beat-3 wave and the fourth bar's beat-1 wave (0-based cycles of the block)
local BLOCK_CYCLES = 8
local BASE_REST = table.freeze({ 3, 7 })
local SIDES_REST = table.freeze({ 3, 6 })
-- the rank spread: the ranks cover one cycle's span (a wave, four ranks an eighth apart over half a bar)
local WAVE_RULE: CoordTypes.PhaseRule = table.freeze({ kind = RULE.Wave, span = 1 })
local COLOURS_HOT = table.freeze({ HERO, ACCENT })
-- levels (kickwave/README.md): the fire is full; the heads hold 0.5; pars, washes and LED rest at 0.25; REDUCE MOTION
-- holds the lasers and heads at 0.5 and the lamps at 0.4
local FIRE_LEVEL = 1
local HEADS_LEVEL = 0.5
local LAMP_BASE = 0.25
local REDUCED_FIGURE = 0.5
local REDUCED_LAMP = 0.4
-- the heads' change: one lit sweep, a beat at ECLIPSE and two at the stadium (brief 85 item 17), landing on the bar line
local HEADS_HOLD_BARS = 2
local ECLIPSE_SWEEP_BEATS = 1
local STADIUM_SWEEP_BEATS = 2

-- the ranks
local ROWS_PARS = table.freeze({ 1, 2 })
local QUARTER_E_W = table.freeze({ 1, 3 })
local QUARTER_N_S = table.freeze({ 2, 4 })
local LED_E_W_STEPS = table.freeze({ 0, 3 })
local LED_N_S_FIRST = table.freeze({ 1, 1 })
local LED_N_S_SECOND = table.freeze({ 2, 2 })
local ROW_FAN = table.freeze({ 1 })
local ROWS_CROSSING = table.freeze({ 2, 3, 4 })
local STADIUM_LASER_STEPS = table.freeze({ 0, 1, 2, 3, 3 })
local STADIUM_STRIP_STEPS = table.freeze({ 0, 1, 1, 2, 2 })
local STADIUM_WASH_STEPS = table.freeze({ 3 })

local KickWave = {}

-- the variants' names, in the pick's order
KickWave.Variant = table.freeze({ Out = "OUT", Bounce = "BOUNCE", Sides = "SIDES" })
local VARIANT = KickWave.Variant

local function grid(values: Values, rest: { number }): Grid
	local step = values.barBeats / EIGHTHS_PER_BAR
	return table.freeze({
		stepBeats = step,
		lapBeats = values.barBeats / WAVES_PER_BAR,
		fireBeats = step,
		skipEvery = BLOCK_CYCLES,
		skipCycles = rest,
	})
end

type Fire = {
	layer: string,
	look: string?,
	order: string,
	groups: { number }?,
	rankSteps: { number }?,
	base: number,
	bothHalves: boolean?,
}

-- a plan that fires in the wave: the wave rule on the order, the pattern's grid, the two colours a cycle each
local function fire(values: Values, role: CoordNames.Role, f: Fire): LayerPlan
	return {
		layer = f.layer,
		role = role,
		look = f.look,
		order = f.order,
		groups = f.groups,
		rule = WAVE_RULE,
		rankSteps = f.rankSteps,
		grid = grid(values, BASE_REST),
		levels = { base = f.base, hot = FIRE_LEVEL },
		colours = { base = HERO, hot = COLOURS_HOT },
		varies = true,
		bothHalves = f.bothHalves,
	}
end

local function lead(values: Values, look: string, order: string, groups: { number }?, steps: { number }?): LayerPlan
	return fire(values, ROLE.Lead, {
		layer = LAYER.Lasers,
		look = look,
		order = order,
		groups = groups,
		rankSteps = steps,
		base = 0,
	})
end

local function support(values: Values, f: Fire): LayerPlan
	return fire(values, ROLE.Support, f)
end

local function headsChange(first: string, second: string, sweepBeats: number): LayerPlan
	local plan = PatternParts.heldHeads(HEADS_LEVEL, first)
	plan.heads = {
		looks = { first, second },
		holdBars = HEADS_HOLD_BARS,
		move = { kind = MOVE.Sweep, window = { share = 0, beats = sweepBeats } },
	}
	return plan
end

local function eclipse(values: Values): CoordTypes.VenuePlan
	local plans: { LayerPlan } = {
		lead(values, LOOK.KickFan, ORDER.Rows, ROW_FAN, nil),
		lead(values, LOOK.KickCross, ORDER.Rows, ROWS_CROSSING, nil),
		headsChange(HEAD_LOOK.Columns, HEAD_LOOK.Spread, ECLIPSE_SWEEP_BEATS),
		PatternParts.dark(LAYER.Strobes),
		support(values, { layer = LAYER.Wash, order = ORDER.Rows, rankSteps = ROWS_PARS, base = LAMP_BASE }),
		PatternParts.hold(LAYER.Led, LAMP_BASE),
		support(values, {
			layer = LAYER.Led,
			order = ORDER.Quarters,
			groups = QUARTER_E_W,
			rankSteps = LED_E_W_STEPS,
			base = LAMP_BASE,
		}),
		support(values, {
			layer = LAYER.Led,
			order = ORDER.Quarters,
			groups = QUARTER_N_S,
			rankSteps = LED_N_S_FIRST,
			base = LAMP_BASE,
		}),
		support(values, {
			layer = LAYER.Led,
			order = ORDER.Quarters,
			groups = QUARTER_N_S,
			rankSteps = LED_N_S_SECOND,
			base = LAMP_BASE,
		}),
	}
	local reduced: { LayerPlan } = {
		PatternParts.reduced(values, LAYER.Lasers, REDUCED_FIGURE, LOOK.KickFanThin),
		PatternParts.reduced(values, LAYER.Lasers, REDUCED_FIGURE, LOOK.KickCrossThin),
		PatternParts.reducedHeads(values, REDUCED_FIGURE, HEAD_LOOK.Columns),
		PatternParts.dark(LAYER.Strobes),
		PatternParts.reduced(values, LAYER.Wash, REDUCED_LAMP),
		PatternParts.reduced(values, LAYER.Led, REDUCED_LAMP),
	}
	return {
		stages = { PatternParts.stage({ LAYER.Lasers }, plans) },
		reduced = { PatternParts.stage({ LAYER.Lasers }, reduced) },
	}
end

local STADIUM_HOOPS = table.freeze({
	LOOK.DeckFan,
	LOOK.HoopInner,
	LOOK.HoopOuter,
	LOOK.HoopPylonLow,
	LOOK.HoopPylonHigh,
	LOOK.HoopRim,
})

local function stadium(values: Values): CoordTypes.VenuePlan
	local plans: { LayerPlan } = {}
	for _, look in STADIUM_HOOPS do
		table.insert(plans, lead(values, look, ORDER.Rings, nil, STADIUM_LASER_STEPS))
	end
	table.insert(plans, headsChange(HEAD_LOOK.Rings, HEAD_LOOK.Spiral, STADIUM_SWEEP_BEATS))
	table.insert(plans, PatternParts.dark(LAYER.LedBars))
	table.insert(
		plans,
		support(values, { layer = LAYER.Wash, order = ORDER.Rings, rankSteps = STADIUM_WASH_STEPS, base = LAMP_BASE })
	)
	table.insert(
		plans,
		support(values, {
			layer = LAYER.Led,
			order = ORDER.Rings,
			rankSteps = STADIUM_STRIP_STEPS,
			base = LAMP_BASE,
			bothHalves = true,
		})
	)
	local reduced: { LayerPlan } = {
		PatternParts.reduced(values, LAYER.Lasers, REDUCED_FIGURE, LOOK.HoopRim),
		PatternParts.reduced(values, LAYER.Lasers, REDUCED_FIGURE, LOOK.HoopPylonLow),
		PatternParts.reduced(values, LAYER.Lasers, REDUCED_FIGURE, LOOK.HoopInner),
		PatternParts.reducedHeads(values, REDUCED_FIGURE, HEAD_LOOK.Rings),
		PatternParts.dark(LAYER.LedBars),
		PatternParts.reduced(values, LAYER.Wash, REDUCED_LAMP),
		PatternParts.reduced(values, LAYER.Led, REDUCED_LAMP),
	}
	return {
		stages = { PatternParts.stage({ LAYER.Lasers }, plans) },
		reduced = { PatternParts.stage({ LAYER.Lasers }, reduced) },
	}
end

function KickWave.build(values: Values): Pattern
	local venues: { [string]: CoordTypes.VenuePlan } = {
		[values.eclipse] = eclipse(values),
		[values.hanmadang] = stadium(values),
	}
	return {
		name = NAME,
		entries = { { section = CoordNames.Section.Main, parity = CoordNames.Parity.Even, venues = venues } },
		variants = {
			offset = 1,
			list = {
				{ name = VARIANT.Out, patch = {} },
				{ name = VARIANT.Bounce, patch = { bounce = true } },
				{ name = VARIANT.Sides, patch = { halves = ORDER.Halves, skipCycles = SIDES_REST } },
			},
		},
		landing = { base = LANDING_BRIGHTNESS, hot = LANDING_BRIGHTNESS },
	}
end

return table.freeze(KickWave)
