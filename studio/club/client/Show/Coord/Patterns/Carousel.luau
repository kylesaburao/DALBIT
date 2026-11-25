--!strict
-- Carousel: the CAROUSEL pattern as data (brief 85 item 13; docs/detail-notes/85-coordinated-firing/carousel/README.md
-- and spec/patterns.py's carousel). Main sections, the odd 8-bar phrases, heads lead: a ring of beams fences the floor
-- and one pointer of light walks round the room, eight stations a lap. The Stations order is the eight stops: ECLIPSE
-- station k is quarter E, side NE, quarter N, side NW, quarter W, side SW, quarter S, side SE (the heads, pars and LED
-- arcs sit in the odd stops, the fence's lasers in the sides and FRONT with the first); the stadium's stops are the
-- Blocks B1 to B8. A fire goes full in the second colour for one step and then holds 0.6 for the next, the rest at the
-- base levels (heads, pars, washes, LED arcs 0.3, the fence and hoops 0.35). The chase is one full turn.
--   ECLIPSE  a step is an eighth note and a lap one bar; the heads change COLUMNS and CROWN every bar, one lit sweep
--            over beat 4
--   stadium  a step is a beat and a lap two bars; the heads change ONE RING and TIGHT RING every lap, one lit sweep over
--            its last beat; the three hoops run half a beat behind the heads and washes (the off-beat)
-- The DJ light (0.5), LED wall (0.4), inner ring and corona (0.3) only hold, addressed by Depth (the LED's local groups:
-- wall, DJ light, east arc, corona, north arc, south arc, inner ring, west arc). The strobes (the stadium's LED bars) are
-- dark; the LED strip rings hold at 0.3. The lasers not named (the booth lasers, the stadium's wall and speaker
-- pylon lasers) are in no figure and stay dark.
-- Variants (the track's pick is PatternSlot.variant, offset 0): ROUND one pointer, a full turn; MIRROR two pointers
-- leave station 1 together, one each way round, meet at the back and return; OPPOSITES two pointers half a turn apart,
-- on a lap half as long. ROUND and OPPOSITES turn the other way on each later CAROUSEL phrase of a section; MIRROR is its
-- own mirror image and has no reversal.
-- The figures are LaserCoordFigures' (CoordNames.LaserLook). REDUCE MOTION holds the fence (or the three hoops) and all
-- pools (COLUMNS or ONE RING) at 0.5 in the first colour with pars, washes and LED at 0.4, the colours swapping on phrase
-- lines.
-- API:
--   Carousel.build(values) -> Pattern    the pattern for values' two venues (PatternValues); landing light 6 on a held
--                                        pool and 10 on the lit quarter or block (Kit.ShowCoord.Landing's two values)
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_carousel.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.Carousel. Mirror of
-- studio/club/client/Show/Coord/Patterns/Carousel.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")
local PatternParts = require("./PatternParts")
local PatternValues = require("./PatternValues")

type Pattern = CoordTypes.Pattern
type LayerPlan = CoordTypes.LayerPlan
type Grid = CoordTypes.Grid
type Values = PatternValues.Values

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local RULE = CoordNames.Rule
local POINTER_MODE = CoordNames.PointerMode
local MOVE = CoordNames.Move
local HEAD_LOOK = CoordNames.HeadLook
local LOOK = CoordNames.LaserLook
local HERO: LaserNames.Colour = LaserNames.Colour.Hero
local ACCENT: LaserNames.Colour = LaserNames.Colour.Accent

local NAME = "carousel"
-- a lap is eight steps, one a station; a step as a fraction of a bar: an eighth note at ECLIPSE, a beat at the stadium; the stadium's lap is two bars
local ECLIPSE_STEPS_PER_BAR = 8
local STADIUM_STEPS_PER_BAR = 4
local STADIUM_LAP_BARS = 2
-- the hoops run half a beat behind the heads: half a step at the stadium
local HOOP_OFFSET_STEPS = 1 / 2
-- the chase is one full turn over the stations; a later phrase turns the other way
local CHASE: CoordTypes.PhaseRule = table.freeze({ kind = RULE.Chase, span = 1, reverseEachRun = true })
-- levels (carousel/README.md): the lit station is full for a step and holds 0.6 the step after, the rest rest at their
-- base; REDUCE MOTION holds the figure at 0.5 and the lamps at 0.4
local FIRE_LEVEL = 1
local TAIL_LEVEL = 0.6
local HEADS_BASE = 0.3
local FENCE_BASE = 0.35
local LED_WALL = 0.4
local LED_DJ = 0.5
local LED_REST = 0.3
local REDUCED_FIGURE = 0.5
local REDUCED_LAMP = 0.4
-- the heads' change: one lit sweep over a beat, landing on the bar line (ECLIPSE: every bar) or on the lap's end
-- (stadium: every lap of two bars)
local SWEEP_BEATS = 1
local ECLIPSE_HEADS_HOLD_BARS = 1
local STADIUM_HEADS_HOLD_BARS = 2
-- the LED's local groups of Depth that only hold (wall, DJ light, then the corona and the inner ring)
local DEPTH_WALL = table.freeze({ 1 })
local DEPTH_DJ = table.freeze({ 2 })
local DEPTH_CENTRE = table.freeze({ 4, 7 })
local FIRE_COLOURS = table.freeze({ ACCENT })
local OPPOSITE_POINTERS = 2
local OPPOSITE_LAP_SCALE = 1 / 2

local Carousel = {}

-- the variants' names, in the pick's order
Carousel.Variant = table.freeze({ Round = "ROUND", Mirror = "MIRROR", Opposites = "OPPOSITES" })
local VARIANT = Carousel.Variant

local function grid(step: number, lap: number, offset: number?): Grid
	return table.freeze({ stepBeats = step, lapBeats = lap, fireBeats = step, offsetBeats = offset })
end

type Lamp = { layer: string, look: string?, order: string, base: number, grid: Grid }

-- a plan that fires in the chase: the station order, the chase rule, the pattern's grid, the second colour on the fire
local function fire(role: CoordNames.Role, f: Lamp): LayerPlan
	return {
		layer = f.layer,
		role = role,
		look = f.look,
		order = f.order,
		rule = CHASE,
		grid = f.grid,
		levels = { base = f.base, hot = FIRE_LEVEL, tail = TAIL_LEVEL },
		colours = { base = HERO, hot = FIRE_COLOURS },
		varies = true,
	}
end

local function holdAt(layer: string, order: string, groups: { number }, level: number): LayerPlan
	local plan = PatternParts.hold(layer, level)
	plan.order = order
	plan.groups = groups
	return plan
end

local function headsChange(order: string, g: Grid, first: string, second: string, holdBars: number): LayerPlan
	local plan = fire(ROLE.Lead, { layer = LAYER.Heads, order = order, base = HEADS_BASE, grid = g })
	plan.heads = {
		looks = { first, second },
		holdBars = holdBars,
		move = { kind = MOVE.Sweep, window = { share = 0, beats = SWEEP_BEATS } },
	}
	return plan
end

local function eclipse(values: Values): CoordTypes.VenuePlan
	local step = values.barBeats / ECLIPSE_STEPS_PER_BAR
	local g = grid(step, values.barBeats)
	local heads = headsChange(ORDER.Stations, g, HEAD_LOOK.Columns, HEAD_LOOK.Crown, ECLIPSE_HEADS_HOLD_BARS)
	local plans: { LayerPlan } = {
		heads,
		fire(
			ROLE.Support,
			{ layer = LAYER.Lasers, look = LOOK.CarouselFence, order = ORDER.Stations, base = FENCE_BASE, grid = g }
		),
		fire(ROLE.Support, { layer = LAYER.Wash, order = ORDER.Stations, base = HEADS_BASE, grid = g }),
		fire(ROLE.Support, { layer = LAYER.Led, order = ORDER.Stations, base = HEADS_BASE, grid = g }),
		holdAt(LAYER.Led, ORDER.Depth, DEPTH_WALL, LED_WALL),
		holdAt(LAYER.Led, ORDER.Depth, DEPTH_DJ, LED_DJ),
		holdAt(LAYER.Led, ORDER.Depth, DEPTH_CENTRE, LED_REST),
		PatternParts.dark(LAYER.Strobes),
	}
	local reduced: { LayerPlan } = {
		PatternParts.reduced(values, LAYER.Lasers, REDUCED_FIGURE, LOOK.CarouselFence),
		PatternParts.reducedHeads(values, REDUCED_FIGURE, HEAD_LOOK.Columns),
		PatternParts.reduced(values, LAYER.Wash, REDUCED_LAMP),
		PatternParts.reduced(values, LAYER.Led, REDUCED_LAMP),
		PatternParts.dark(LAYER.Strobes),
	}
	return {
		stages = { PatternParts.stage({ LAYER.Heads }, plans) },
		reduced = { PatternParts.stage({ LAYER.Heads }, reduced) },
	}
end

local STADIUM_HOOPS = table.freeze({ LOOK.HoopRim, LOOK.HoopPylonLow, LOOK.HoopOuter })

local function stadium(values: Values): CoordTypes.VenuePlan
	local step = values.barBeats / STADIUM_STEPS_PER_BAR
	local lap = values.barBeats * STADIUM_LAP_BARS
	local onBeat = grid(step, lap)
	local offBeat = grid(step, lap, step * HOOP_OFFSET_STEPS)
	local heads = headsChange(ORDER.Blocks, onBeat, HEAD_LOOK.OneRing, HEAD_LOOK.TightRing, STADIUM_HEADS_HOLD_BARS)
	local plans: { LayerPlan } = { heads }
	for _, look in STADIUM_HOOPS do
		table.insert(
			plans,
			fire(
				ROLE.Support,
				{ layer = LAYER.Lasers, look = look, order = ORDER.Blocks, base = FENCE_BASE, grid = offBeat }
			)
		)
	end
	table.insert(
		plans,
		fire(ROLE.Support, { layer = LAYER.Wash, order = ORDER.Blocks, base = HEADS_BASE, grid = onBeat })
	)
	table.insert(plans, PatternParts.hold(LAYER.Led, LED_REST))
	table.insert(plans, PatternParts.dark(LAYER.LedBars))
	local reduced: { LayerPlan } = {}
	for _, look in STADIUM_HOOPS do
		table.insert(reduced, PatternParts.reduced(values, LAYER.Lasers, REDUCED_FIGURE, look))
	end
	table.insert(reduced, PatternParts.reducedHeads(values, REDUCED_FIGURE, HEAD_LOOK.OneRing))
	table.insert(reduced, PatternParts.reduced(values, LAYER.Wash, REDUCED_LAMP))
	table.insert(reduced, PatternParts.reduced(values, LAYER.Led, REDUCED_LAMP))
	table.insert(reduced, PatternParts.dark(LAYER.LedBars))
	return {
		stages = { PatternParts.stage({ LAYER.Heads }, plans) },
		reduced = { PatternParts.stage({ LAYER.Heads }, reduced) },
	}
end

function Carousel.build(values: Values): Pattern
	local venues: { [string]: CoordTypes.VenuePlan } = {
		[values.eclipse] = eclipse(values),
		[values.hanmadang] = stadium(values),
	}
	return {
		name = NAME,
		entries = { { section = CoordNames.Section.Main, parity = CoordNames.Parity.Odd, venues = venues } },
		variants = {
			offset = 0,
			list = {
				{ name = VARIANT.Round, patch = {} },
				-- one pointer's mirror image is its own: no reversal on a later phrase
				{ name = VARIANT.Mirror, patch = { pointerMode = POINTER_MODE.Mirror, reverseEachRun = false } },
				{ name = VARIANT.Opposites, patch = { pointers = OPPOSITE_POINTERS, lapScale = OPPOSITE_LAP_SCALE } },
			},
		},
		landing = { base = values.landing.Brightness, hot = values.landing.BrightnessMax },
	}
end

return table.freeze(Carousel)
