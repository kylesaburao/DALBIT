--!strict
-- Burst: the BURST pattern as data (brief 85 item 13, docs/detail-notes/85-coordinated-firing/burst/README.md and
-- spec/patterns.py): the drop. One white hit from every fixture on the drop's downbeat (an eighth note; the strobes as
-- one fire), a wave out from the DJ a sixteenth a rank with the pools flying out under it (to beat 4), then the held drop
-- look to the section's end: the lasers lead, the fan's two interleaved halves A and B (beams {1, 3} and {2, 4}) and
-- the side lasers' rungs answering on beats 2 and 4, the heads bumping by alternate rows or rings, one strobe flash on
-- each bar line, the pars or washes turning colour on bar 3 (front, then back two beats later). Both venues; no variants.
-- Time: every grid counts from the run's start (the drop's first bar), so beats 1 and 3 are lap-2 steps at offset 0 and
-- beats 2 and 4 at offset 1; the wave's grids are offset by the hit's eighth, so a wave rank's step counts from the
-- wave's start (rank r on the r-th sixteenth after the hit, as the spec's wave). After a build the heads start on the meeting point (Meet) and fly out; with no build before
-- the drop they hold the look the hit and the fly-out would reach (Columns, Rings).
-- Group numbers are layer-local (FixtureOrders.groupsOf): ECLIPSE Rows (lasers: the DJ's six, then Walls4 and 6, Walls3
-- and 5, Walls1 and 2; heads by row; pars front pair then back pair), Depth for the LED (wall, dj, haloE, corona, haloN,
-- haloS, inner, haloW), the stadium's Rings (lasers: deck, inner hoop, outer hoop, pylons, rim; heads: r 89, r 115,
-- r 139, the pylon heads; LED strips: r 53, 68, 98, 122, 146) and Blocks B1 to B8 (the LED bars and washes).
-- The REDUCE MOTION form has no hit, no bumps and no flash: the drop look fades in over Kit.ShowCoord.Grid
-- ReduceFadeBeats and holds, the heads still.
-- API:
--   Burst.Groups  the layer-local group numbers the plans use
--   Burst.build(values) -> Pattern    the pattern for values' two venues (PatternValues)
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_burst.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.Burst. Mirror of studio/club/client/Show/Coord/Patterns/Burst.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")
local PatternParts = require("./PatternParts")
local PatternValues = require("./PatternValues")

type LayerPlan = CoordTypes.LayerPlan
type Stage = CoordTypes.Stage
type Grid = CoordTypes.Grid
type At = CoordTypes.At
type Role = CoordNames.Role

type Values = PatternValues.Values

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local LOOK = CoordNames.LaserLook
local HEAD_LOOK = CoordNames.HeadLook
local MOVE = CoordNames.Move
local COLOUR = LaserNames.Colour

local NAME = "burst"
-- the spec's levels
local HIT_LEVEL = 1
local FLY_LEVEL = 0.8
local FULL = 1
local OFFBEAT_LEVEL = 0.6
local HEAD_BASE = 0.4
local LED_BASE = 0.7
local PAR_BASE = 0.8
-- REDUCE MOTION's held level
local REDUCED_LEVEL = 0.7
-- beat 4 starts this many beats into the drop: the fly-out lands there and the held look starts
local BEAT_FOUR = 3
-- a flash is this share of one step
local FLASH_SHARE = 1 / 2
-- the hit lasts this many steps (its eighth note); the wave starts after it
local HIT_STEPS = 2
-- the pars or washes' first colour turns: on bar 3's line (two bars in) and two beats later for the back
local TURN_BARS = 2
local TURN_BACK_BEATS = 2
-- the heads change look every two bars, the sweep taking the last PatternParts.SweepBeats beats
local LOOK_HOLD_BARS = 2

-- ECLIPSE's layer-local groups
local ROWS_FAN = { 1 }
local ROWS_RUNGS = { 2, 3, 4 }
-- a rung row fires one sixteenth after the row before it, the fan being row 0
local RUNG_RANK_STEPS = { 1, 2, 3 }
local HEAD_ROWS_DJ_SIDE = { 1, 3 }
local HEAD_ROWS_ANSWER = { 2, 4 }
local PARS_FRONT = { 1 }
local PARS_BACK = { 2 }
-- Depth's LED groups by element
local LED_DEPTH = { Wall = 1, Dj = 2, HaloE = 3, Corona = 4, HaloN = 5, HaloS = 6, Inner = 7, HaloW = 8 }
-- the LED wave out: the inner ring, then the halo's east, north and south arcs, then the west arc, then the corona
local LED_WAVE_GROUPS =
	{ LED_DEPTH.Inner, LED_DEPTH.HaloE, LED_DEPTH.HaloN, LED_DEPTH.HaloS, LED_DEPTH.HaloW, LED_DEPTH.Corona }
local LED_WAVE_RANK_STEPS = { 0, 1, 1, 1, 2, 3 }

-- the stadium's layer-local groups
local RING_LASERS = { Deck = 1, Inner = 2, Outer = 3, Pylon = 4, Rim = 5 }
local RING_HEADS_DJ_SIDE = { 1, 3 }
local RING_HEADS_ANSWER = { 2, 4 }
local STRIP_RINGS = { 1, 2, 3, 4, 5 }
-- the wave's rank of each hoop and strip ring (the deck is rank 0, held)
local HOOP_RANK = { Inner = 1, Outer = 5, Pylon = 6, Rim = 7 }
local STRIP_RANK_STEPS = { 1, 2, 3, 4, 5 }
local WAVE_RANKS_STADIUM = 8
-- the front four blocks (B7, B8, B1, B2) and the back four
local BLOCKS_FRONT = { 7, 8, 1, 2 }
local BLOCKS_BACK = { 3, 4, 5, 6 }

local at = PatternParts.at
local steady = PatternParts.steady
local fired = PatternParts.fired
local dark = PatternParts.dark
local withLook = PatternParts.withLook
local rankSteps = PatternParts.rankSteps
local startsAt = PatternParts.startsAt
local aim = PatternParts.aim
local snap = PatternParts.snap
local append = PatternParts.append

local Burst = {}

-- the layer-local group numbers the plans use, for the test that checks them against FixtureOrders
Burst.Groups = table.freeze({
	RowsFan = ROWS_FAN,
	RowsRungs = ROWS_RUNGS,
	HeadRowsDjSide = HEAD_ROWS_DJ_SIDE,
	HeadRowsAnswer = HEAD_ROWS_ANSWER,
	ParsFront = PARS_FRONT,
	ParsBack = PARS_BACK,
	LedDepth = LED_DEPTH,
	RingLasers = RING_LASERS,
	RingHeadsDjSide = RING_HEADS_DJ_SIDE,
	RingHeadsAnswer = RING_HEADS_ANSWER,
	StripRings = STRIP_RINGS,
	BlocksFront = BLOCKS_FRONT,
	BlocksBack = BLOCKS_BACK,
})

local function stage(startBeats: number, lead: { string }, plans: { LayerPlan }): Stage
	return PatternParts.stageAt(at(startBeats), lead, plans)
end

-- the heads for the hit and the fly-out: after a build they start on Meet and fly to `home`, else they hold `home`
local function flyHeads(level: number, colour: LaserNames.Colour, home: string, moveBeats: number): { LayerPlan }
	local after = aim(ORDER.All, level, colour, { HEAD_LOOK.Meet, home }, 1, {
		kind = MOVE.Sweep,
		window = at(moveBeats),
		land = at(moveBeats),
	})
	after.afterBuild = true
	local alone = aim(ORDER.All, level, colour, { home }, 1, snap())
	alone.afterBuild = false
	return { after, alone }
end

local function hitHeads(home: string): { LayerPlan }
	local after = aim(ORDER.All, HIT_LEVEL, COLOUR.White, { HEAD_LOOK.Meet }, 1, snap())
	after.afterBuild = true
	local alone = aim(ORDER.All, HIT_LEVEL, COLOUR.White, { home }, 1, snap())
	alone.afterBuild = false
	return { after, alone }
end

-- the held look's bump grids: a first-eighth fire on beats 1 and 3 (offset 0) or on beats 2 and 4 (offset 1)
local function bumpGrid(values: Values, answering: boolean): Grid
	local eighth = values.stepBeats * 2
	return { stepBeats = eighth, lapBeats = 2, offsetBeats = if answering then 1 else 0 }
end

-- a first eighth of every beat
local function beatGrid(values: Values): Grid
	local eighth = values.stepBeats * 2
	return { stepBeats = eighth, lapBeats = 1 }
end

-- the second eighth of every beat
local function offBeatGrid(values: Values): Grid
	local eighth = values.stepBeats * 2
	return { stepBeats = eighth, lapBeats = 1, offsetBeats = eighth }
end

-- the hit's one fire: the strobes (ECLIPSE's six, the stadium's bars) fire once on the downbeat for the hit's eighth, so
-- each flashes once through its own limiter (a strobe flashes only on a fire)
local function hitGrid(values: Values): Grid
	local eighth = values.stepBeats * 2
	return { stepBeats = eighth, lapBeats = eighth, once = true }
end

local function barFlash(values: Values): Grid
	return {
		stepBeats = values.stepBeats,
		lapBeats = values.barBeats,
		fireBeats = values.stepBeats * FLASH_SHARE,
	}
end

-- a one-off wave from the hit's end: ranks fire a sixteenth apart by their own step from the wave's start, each for
-- `fireSteps` steps
local function waveGrid(values: Values, ranks: number, fireSteps: number): Grid
	return {
		stepBeats = values.stepBeats,
		lapBeats = values.stepBeats * (ranks + fireSteps),
		offsetBeats = values.stepBeats * HIT_STEPS,
		once = true,
		fireBeats = values.stepBeats * fireSteps,
	}
end

-- ECLIPSE ----------------------------------------------------------------------------------------------------------

local function eclipseHit(values: Values): Stage
	local plans: { LayerPlan } = {
		withLook(steady(LAYER.Lasers, ROLE.Lead, ORDER.Rows, ROWS_FAN, HIT_LEVEL, COLOUR.White), LOOK.BurstFan, nil),
		fired(LAYER.Strobes, ROLE.Lead, ORDER.All, nil, hitGrid(values), HIT_LEVEL, COLOUR.White),
		steady(LAYER.Wash, ROLE.Lead, ORDER.All, nil, HIT_LEVEL, COLOUR.White),
		steady(LAYER.Led, ROLE.Lead, ORDER.All, nil, HIT_LEVEL, COLOUR.White),
	}
	append(plans, hitHeads(HEAD_LOOK.Columns))
	return stage(0, { LAYER.Lasers, LAYER.Heads, LAYER.Strobes, LAYER.Wash, LAYER.Led }, plans)
end

local function eclipseWave(values: Values): Stage
	local hitBeats = values.stepBeats * HIT_STEPS
	local plans: { LayerPlan } = {
		withLook(steady(LAYER.Lasers, ROLE.Lead, ORDER.Rows, ROWS_FAN, FULL, COLOUR.Hero), LOOK.BurstFan, { 1, 3 }),
		rankSteps(
			withLook(
				fired(
					LAYER.Lasers,
					ROLE.Support,
					ORDER.Rows,
					ROWS_RUNGS,
					waveGrid(values, #RUNG_RANK_STEPS + 1, 2),
					FULL,
					COLOUR.Accent
				),
				LOOK.BurstRungs,
				nil
			),
			RUNG_RANK_STEPS
		),
		dark(LAYER.Strobes),
		steady(LAYER.Wash, ROLE.Support, ORDER.Rows, nil, PAR_BASE, COLOUR.Accent),
		steady(LAYER.Led, ROLE.Support, ORDER.All, nil, LED_BASE, COLOUR.Accent),
		rankSteps(
			fired(LAYER.Led, ROLE.Support, ORDER.Depth, LED_WAVE_GROUPS, waveGrid(values, 4, 1), FULL, COLOUR.Accent),
			LED_WAVE_RANK_STEPS
		),
	}
	append(plans, flyHeads(FLY_LEVEL, COLOUR.Accent, HEAD_LOOK.Columns, BEAT_FOUR - hitBeats))
	return stage(hitBeats, { LAYER.Lasers }, plans)
end

local function eclipseHeld(values: Values): Stage
	local plans: { LayerPlan } = {
		-- the fan's half A every beat, half B on beats 1 and 3 in full and on every off-beat at 0.6, the rungs on beats 2
		-- and 4: 24 beams, then 12 (A and the rungs) or 12 (B alone)
		withLook(
			fired(LAYER.Lasers, ROLE.Lead, ORDER.Rows, ROWS_FAN, beatGrid(values), FULL, COLOUR.Hero),
			LOOK.BurstFan,
			{ 1, 3 }
		),
		withLook(
			fired(LAYER.Lasers, ROLE.Lead, ORDER.Rows, ROWS_FAN, bumpGrid(values, false), FULL, COLOUR.Hero),
			LOOK.BurstFan,
			{ 2, 4 }
		),
		withLook(
			fired(LAYER.Lasers, ROLE.Lead, ORDER.Rows, ROWS_FAN, offBeatGrid(values), OFFBEAT_LEVEL, COLOUR.Hero),
			LOOK.BurstFan,
			{ 2, 4 }
		),
		withLook(
			fired(LAYER.Lasers, ROLE.Support, ORDER.Rows, ROWS_RUNGS, bumpGrid(values, true), FULL, COLOUR.Accent),
			LOOK.BurstRungs,
			nil
		),
		aim(ORDER.All, HEAD_BASE, COLOUR.Hero, { HEAD_LOOK.Columns, HEAD_LOOK.Spread }, LOOK_HOLD_BARS, {
			kind = MOVE.Sweep,
			window = at(PatternParts.SweepBeats.Eclipse),
		}),
		fired(LAYER.Heads, ROLE.Support, ORDER.Rows, HEAD_ROWS_DJ_SIDE, bumpGrid(values, false), FULL, COLOUR.Hero),
		fired(LAYER.Heads, ROLE.Support, ORDER.Rows, HEAD_ROWS_ANSWER, bumpGrid(values, true), FULL, COLOUR.Accent),
		fired(LAYER.Strobes, ROLE.Support, ORDER.All, nil, barFlash(values), FULL, COLOUR.White),
		steady(LAYER.Wash, ROLE.Support, ORDER.Rows, nil, PAR_BASE, COLOUR.Accent),
		startsAt(
			steady(LAYER.Wash, ROLE.Support, ORDER.Rows, PARS_FRONT, PAR_BASE, COLOUR.Hero),
			TURN_BARS * values.barBeats
		),
		startsAt(
			steady(LAYER.Wash, ROLE.Support, ORDER.Rows, PARS_BACK, PAR_BASE, COLOUR.Hero),
			TURN_BARS * values.barBeats + TURN_BACK_BEATS
		),
		steady(LAYER.Led, ROLE.Support, ORDER.All, nil, LED_BASE, COLOUR.Accent),
		steady(LAYER.Led, ROLE.Support, ORDER.Depth, { LED_DEPTH.Wall }, FULL, COLOUR.Hero),
	}
	return stage(BEAT_FOUR, { LAYER.Lasers }, plans)
end

local function eclipseReduced(values: Values): Stage
	local function fade(plan: LayerPlan): LayerPlan
		plan.levels = { base = REDUCED_LEVEL, fadeBeats = values.reduceFadeBeats }
		return plan
	end
	local plans: { LayerPlan } = {
		fade(withLook(steady(LAYER.Lasers, ROLE.Lead, ORDER.Rows, ROWS_FAN, 0, COLOUR.Hero), LOOK.BurstFan, { 1, 3 })),
		fade(
			withLook(steady(LAYER.Lasers, ROLE.Support, ORDER.Rows, ROWS_RUNGS, 0, COLOUR.Accent), LOOK.BurstRungs, nil)
		),
		fade(aim(ORDER.All, 0, COLOUR.Hero, { HEAD_LOOK.Columns }, 1, snap())),
		fade(steady(LAYER.Wash, ROLE.Support, ORDER.All, nil, 0, COLOUR.Accent)),
		fade(steady(LAYER.Led, ROLE.Support, ORDER.All, nil, 0, COLOUR.Accent)),
		dark(LAYER.Strobes),
	}
	return stage(0, { LAYER.Lasers }, plans)
end

-- the stadium ------------------------------------------------------------------------------------------------------

local function stadiumHit(values: Values): Stage
	local function hoop(look: string, group: number): LayerPlan
		return withLook(steady(LAYER.Lasers, ROLE.Lead, ORDER.Rings, { group }, HIT_LEVEL, COLOUR.White), look, nil)
	end
	local plans: { LayerPlan } = {
		hoop(LOOK.DeckFan, RING_LASERS.Deck),
		hoop(LOOK.HoopRim, RING_LASERS.Rim),
		hoop(LOOK.HoopInner, RING_LASERS.Inner),
		fired(LAYER.LedBars, ROLE.Lead, ORDER.All, nil, hitGrid(values), HIT_LEVEL, COLOUR.White),
		steady(LAYER.Wash, ROLE.Lead, ORDER.All, nil, HIT_LEVEL, COLOUR.White),
		steady(LAYER.Led, ROLE.Lead, ORDER.All, nil, HIT_LEVEL, COLOUR.White),
	}
	append(plans, hitHeads(HEAD_LOOK.Rings))
	return stage(0, { LAYER.Lasers, LAYER.Heads, LAYER.LedBars, LAYER.Wash, LAYER.Led }, plans)
end

local function stadiumWave(values: Values): Stage
	local hitBeats = values.stepBeats * HIT_STEPS
	local function hoop(look: string, group: number, rank: number): LayerPlan
		return rankSteps(
			withLook(
				fired(
					LAYER.Lasers,
					ROLE.Support,
					ORDER.Rings,
					{ group },
					waveGrid(values, WAVE_RANKS_STADIUM, 2),
					FULL,
					COLOUR.Accent
				),
				look,
				nil
			),
			{ rank }
		)
	end
	local plans: { LayerPlan } = {
		withLook(
			steady(LAYER.Lasers, ROLE.Lead, ORDER.Rings, { RING_LASERS.Deck }, FULL, COLOUR.Hero),
			LOOK.DeckFan,
			nil
		),
		hoop(LOOK.HoopInner, RING_LASERS.Inner, HOOP_RANK.Inner),
		hoop(LOOK.HoopOuter, RING_LASERS.Outer, HOOP_RANK.Outer),
		hoop(LOOK.HoopPylonLow, RING_LASERS.Pylon, HOOP_RANK.Pylon),
		hoop(LOOK.HoopRim, RING_LASERS.Rim, HOOP_RANK.Rim),
		dark(LAYER.LedBars),
		steady(LAYER.Wash, ROLE.Support, ORDER.All, nil, PAR_BASE, COLOUR.Accent),
		steady(LAYER.Led, ROLE.Support, ORDER.All, nil, LED_BASE, COLOUR.Accent),
		rankSteps(
			fired(
				LAYER.Led,
				ROLE.Support,
				ORDER.Rings,
				STRIP_RINGS,
				waveGrid(values, WAVE_RANKS_STADIUM, 1),
				FULL,
				COLOUR.Accent
			),
			STRIP_RANK_STEPS
		),
	}
	append(plans, flyHeads(FLY_LEVEL, COLOUR.Accent, HEAD_LOOK.Rings, BEAT_FOUR - hitBeats))
	return stage(hitBeats, { LAYER.Lasers }, plans)
end

local function stadiumHeld(values: Values): Stage
	local function hoop(look: string, group: number, answering: boolean): LayerPlan
		return withLook(
			fired(
				LAYER.Lasers,
				ROLE.Support,
				ORDER.Rings,
				{ group },
				bumpGrid(values, answering),
				FULL,
				if answering then COLOUR.Accent else COLOUR.Hero
			),
			look,
			nil
		)
	end
	local plans: { LayerPlan } = {
		-- the deck's 16 beams every beat: full on the first eighth, 0.6 on the off-beat
		withLook(
			steady(LAYER.Lasers, ROLE.Lead, ORDER.Rings, { RING_LASERS.Deck }, OFFBEAT_LEVEL, COLOUR.Hero),
			LOOK.DeckFan,
			nil
		),
		withLook(
			fired(LAYER.Lasers, ROLE.Lead, ORDER.Rings, { RING_LASERS.Deck }, beatGrid(values), FULL, COLOUR.Hero),
			LOOK.DeckFan,
			nil
		),
		hoop(LOOK.HoopRim, RING_LASERS.Rim, false),
		hoop(LOOK.HoopInner, RING_LASERS.Inner, false),
		hoop(LOOK.HoopPylonLow, RING_LASERS.Pylon, true),
		hoop(LOOK.HoopOuter, RING_LASERS.Outer, true),
		aim(ORDER.All, HEAD_BASE, COLOUR.Hero, { HEAD_LOOK.Rings, HEAD_LOOK.Spiral }, LOOK_HOLD_BARS, {
			kind = MOVE.Sweep,
			window = at(PatternParts.SweepBeats.Stadium),
		}),
		fired(LAYER.Heads, ROLE.Support, ORDER.Rings, RING_HEADS_DJ_SIDE, bumpGrid(values, false), FULL, COLOUR.Hero),
		fired(LAYER.Heads, ROLE.Support, ORDER.Rings, RING_HEADS_ANSWER, bumpGrid(values, true), FULL, COLOUR.Accent),
		fired(LAYER.LedBars, ROLE.Support, ORDER.All, nil, barFlash(values), FULL, COLOUR.White),
		steady(LAYER.Wash, ROLE.Support, ORDER.Blocks, nil, PAR_BASE, COLOUR.Accent),
		startsAt(
			steady(LAYER.Wash, ROLE.Support, ORDER.Blocks, BLOCKS_FRONT, PAR_BASE, COLOUR.Hero),
			TURN_BARS * values.barBeats
		),
		startsAt(
			steady(LAYER.Wash, ROLE.Support, ORDER.Blocks, BLOCKS_BACK, PAR_BASE, COLOUR.Hero),
			TURN_BARS * values.barBeats + TURN_BACK_BEATS
		),
		steady(LAYER.Led, ROLE.Support, ORDER.All, nil, LED_BASE, COLOUR.Accent),
	}
	return stage(BEAT_FOUR, { LAYER.Lasers }, plans)
end

local function stadiumReduced(values: Values): Stage
	local function fade(plan: LayerPlan): LayerPlan
		plan.levels = { base = REDUCED_LEVEL, fadeBeats = values.reduceFadeBeats }
		return plan
	end
	local function hoop(look: string, group: number, colour: LaserNames.Colour): LayerPlan
		return fade(withLook(steady(LAYER.Lasers, ROLE.Lead, ORDER.Rings, { group }, 0, colour), look, nil))
	end
	local plans: { LayerPlan } = {
		hoop(LOOK.DeckFan, RING_LASERS.Deck, COLOUR.Hero),
		hoop(LOOK.HoopRim, RING_LASERS.Rim, COLOUR.Hero),
		hoop(LOOK.HoopInner, RING_LASERS.Inner, COLOUR.Accent),
		fade(aim(ORDER.All, 0, COLOUR.Hero, { HEAD_LOOK.Rings }, 1, snap())),
		fade(steady(LAYER.Wash, ROLE.Support, ORDER.All, nil, 0, COLOUR.Accent)),
		fade(steady(LAYER.Led, ROLE.Support, ORDER.All, nil, 0, COLOUR.Accent)),
		dark(LAYER.LedBars),
	}
	return stage(0, { LAYER.Lasers }, plans)
end

function Burst.build(values: Values): CoordTypes.Pattern
	local byVenue: { [string]: CoordTypes.VenuePlan } = {
		[values.eclipse] = {
			stages = { eclipseHit(values), eclipseWave(values), eclipseHeld(values) },
			reduced = { eclipseReduced(values) },
		},
		[values.hanmadang] = {
			stages = { stadiumHit(values), stadiumWave(values), stadiumHeld(values) },
			reduced = { stadiumReduced(values) },
		},
	}
	return {
		name = NAME,
		entries = { { section = CoordNames.Section.Drop, venues = byVenue } },
		landing = { base = values.landing.Brightness, hot = values.landing.BrightnessMax },
	}
end

return table.freeze(Burst)
