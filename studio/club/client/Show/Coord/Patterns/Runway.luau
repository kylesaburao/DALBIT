--!strict
-- Runway: the RUNWAY pattern as data (brief 85 item 13; docs/detail-notes/85-coordinated-firing/runway/README.md and
-- spec/patterns.py's runway). The intro and, reversed, the outro (the track's last 8 bars): the heads lead and lay rows
-- of light from the DJ outward, one a bar over bars 1 to 4, then the DJ's lasers open a flat sheet from the centre
-- out over bars 5 to 8. The outro entry plays the same stage bar for bar backwards (SectionEntry.reversed). A longer
-- intro holds the full look after bar 8: every member latches lit to the stage's end.
--   Runway.build(values) -> Pattern
--     values: the Values below; the landing light is steady at values.landing.Brightness
-- Every plan has one grid: a bar a step, a phrase a lap, once, latched; each group's own bar is the plan's rankSteps
-- (0-based bars), in the order of the plan's groups (the layer's own groups of the order). Orders: heads by Rows
-- (ECLIPSE) or Rings (stadium); ECLIPSE lasers by Lanes (the six of LANES_SHEET, Stacks1 to Stacks2); stadium deck lasers by
-- Blocks (pairs from the stage front); pars and washes by Rows and Halves (front pair or half, back); LED by
-- Depth (ECLIPSE's eight elements, one group each) and Rings (the stadium's five strip rings).
-- The outro entry shares the intro's plans, so its REDUCE MOTION form is the fade-in played backwards, a fade-out: REDUCE MOTION
-- never flashes (the spec's outro(red) draws the normal form, whose rows snap off).
-- Its REDUCE MOTION form is the same order with each row, pair and ring fading in over ReduceFadeBeats instead of
-- snapping on, and the pars and washes rising linearly over the four bars.
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_runway.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.Runway. Mirror of studio/club/client/Show/Coord/Patterns/Runway.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")

type Pattern = CoordTypes.Pattern
type Stage = CoordTypes.Stage
type LayerPlan = CoordTypes.LayerPlan
type VenuePlan = CoordTypes.VenuePlan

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

local NAME = "runway"
local LOOK_ECLIPSE_PAIRS = CoordNames.LaserLook.RunwaySheet
local LOOK_DECK_FAN = CoordNames.LaserLook.DeckFanWide

-- the heads' and lasers' lit level; the LED's is the same share of it again (spec: 0.7 and 0.7 * 0.7)
local LIT_LEVEL = 0.7
local LED_LEVEL = LIT_LEVEL * LIT_LEVEL
-- the pars' and washes' level rises this much a bar, over RISE_BARS bars, front first, then back
local PAR_RISE = 0.15
local RISE_BARS = 4
-- bars: the heads and front pars from bar 1, the back pars and the lasers from bar 5
local BACK_START_BAR = 4
-- ECLIPSE lasers' groups in the lasers' own Lanes, Stacks1, Booth1 to Booth4, Stacks2 (south to north), and their bars:
-- the pair nearest the centre line first (Booth2 and 3 on bar 5), Booth1 and 4 on 6, the Stacks on 7
local LANES_SHEET = table.freeze({ 4, 5, 6, 7, 8, 9 })
local BAR_SHEET = table.freeze({ 6, 5, 4, 4, 5, 6 })
-- the bar every laser of the sheet adds its second beam
local BAR_SECOND = 7
-- ECLIPSE LED: the bar each of its eight elements lights on, by their groups in Depth (wall, dj, haloE, corona, haloN,
-- haloS, inner, haloW): the DJ light and the east arc on bar 1, the north and south arcs on 2, the inner ring on 3, the
-- west arc on 4, the wall on 5, the corona on 8
local BAR_LED_ECLIPSE = table.freeze({ 4, 0, 0, 7, 1, 1, 2, 3 })
-- stadium LED strip rings (r 53, 68, 98, 122, 146), by Rings, and the bar each lights on
local BAR_LED_STADIUM = table.freeze({ 0, 0, 1, 2, 3 })
-- stadium deck lasers by Blocks (B1 at the stage front, one deck laser a block) and the bar each opens on: the pair
-- nearest the stage front (B8 and B1) on bar 5, then B7 and B2, B6 and B3, B5 and B4 on bar 8
local BAR_DECK = table.freeze({ 4, 5, 6, 7, 7, 6, 5, 4 })
-- head rows (ECLIPSE) or rings (stadium), one a bar
local BAR_HEADS = table.freeze({ 0, 1, 2, 3 })

local AT_START: CoordTypes.At = table.freeze({ share = 0, beats = 0 })

local Runway = {}

function Runway.build(values: Values): Pattern
	local bar = values.barBeats
	local fade = values.reduceFadeBeats
	local backStart: CoordTypes.At = table.freeze({ share = 0, beats = BACK_START_BAR * bar })
	local rise = table.freeze({ share = 0, beats = RISE_BARS * bar })

	-- the one grid: a bar a step, a phrase a lap, once, lit members held
	local grid: CoordTypes.Grid =
		table.freeze({ stepBeats = bar, lapBeats = values.phraseBeats, once = true, latch = true })

	-- a plan that lights each group on its own bar and holds it lit
	local function bars(
		layer: string,
		role: CoordNames.Role,
		order: string,
		groups: { number }?,
		rankSteps: { number },
		level: number,
		reduced: boolean
	): LayerPlan
		return {
			layer = layer,
			role = role,
			order = order,
			groups = groups,
			rule = { kind = RULE.Unison },
			rankSteps = rankSteps,
			grid = grid,
			levels = { base = 0, hot = level, fadeBeats = if reduced then fade else nil },
			colours = { base = HERO },
		}
	end

	local function heads(order: string, look: string, reduced: boolean): LayerPlan
		local plan = bars(LAYER.Heads, ROLE.Lead, order, nil, BAR_HEADS, LIT_LEVEL, reduced)
		plan.heads = {
			looks = { look },
			holdBars = 1,
			move = { kind = CoordNames.Move.Snap, window = AT_START },
		}
		return plan
	end

	-- the pars and washes: one group (a pair or a half) rising PAR_RISE a bar for four bars from its own start
	local function rising(
		layer: string,
		order: string,
		group: number,
		start: CoordTypes.At?,
		reduced: boolean
	): LayerPlan
		return {
			layer = layer,
			role = ROLE.Support,
			order = order,
			groups = { group },
			rule = { kind = RULE.Unison },
			grid = grid,
			levels = if reduced
				then { base = 0, hot = PAR_RISE * RISE_BARS, rampOver = rise }
				else { base = 0, hot = PAR_RISE * RISE_BARS, risePerBar = PAR_RISE },
			colours = { base = HERO },
			start = start,
		}
	end

	local function dark(layer: string): LayerPlan
		return { layer = layer, role = ROLE.Dark, levels = { base = 0 }, colours = { base = HERO } }
	end

	local function stage(plans: { LayerPlan }): Stage
		return { start = AT_START, lead = { LAYER.Heads }, plans = plans }
	end

	local function eclipse(reduced: boolean): Stage
		local sheet = bars(LAYER.Lasers, ROLE.Support, ORDER.Lanes, LANES_SHEET, BAR_SHEET, LIT_LEVEL, reduced)
		sheet.look = LOOK_ECLIPSE_PAIRS
		sheet.beams = { 1 }
		local second = bars(
			LAYER.Lasers,
			ROLE.Support,
			ORDER.Lanes,
			LANES_SHEET,
			table.create(#LANES_SHEET, BAR_SECOND),
			LIT_LEVEL,
			reduced
		)
		second.look = LOOK_ECLIPSE_PAIRS
		second.beams = { 2 }
		return stage({
			heads(ORDER.Rows, CoordNames.HeadLook.Columns, reduced),
			sheet,
			second,
			dark(LAYER.Strobes),
			rising(LAYER.Wash, ORDER.Rows, 1, nil, reduced),
			rising(LAYER.Wash, ORDER.Rows, 2, backStart, reduced),
			bars(LAYER.Led, ROLE.Support, ORDER.Depth, nil, BAR_LED_ECLIPSE, LED_LEVEL, reduced),
		})
	end

	local function stadium(reduced: boolean): Stage
		local deck = bars(LAYER.Lasers, ROLE.Support, ORDER.Blocks, nil, BAR_DECK, LIT_LEVEL, reduced)
		deck.look = LOOK_DECK_FAN
		return stage({
			heads(ORDER.Rings, CoordNames.HeadLook.Rings, reduced),
			deck,
			dark(LAYER.LedBars),
			rising(LAYER.Wash, ORDER.Halves, 1, nil, reduced),
			rising(LAYER.Wash, ORDER.Halves, 2, backStart, reduced),
			bars(LAYER.Led, ROLE.Support, ORDER.Rings, nil, BAR_LED_STADIUM, LED_LEVEL, reduced),
		})
	end

	local byVenue: { [string]: VenuePlan } = {
		[values.eclipse] = { stages = { eclipse(false) }, reduced = { eclipse(true) } },
		[values.hanmadang] = { stages = { stadium(false) }, reduced = { stadium(true) } },
	}
	return {
		name = NAME,
		entries = {
			{ section = SECTION.Intro, venues = byVenue },
			{ section = SECTION.Outro, reversed = true, venues = byVenue },
		},
		landing = { base = values.landing.Brightness, hot = values.landing.Brightness },
	}
end

return table.freeze(Runway)
