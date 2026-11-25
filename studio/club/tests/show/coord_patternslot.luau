--!strict
-- Offline tests for PatternSlot (brief 85 items 4 and 7, studio/club/client/Show/Coord/PatternSlot.luau): check accepts
-- the test pattern and refuses each out-of-range field, pick follows section and phrase parity and skips held runs and
-- between, variant takes the playlist index plus the offset, stageAt finds a section's stages (its REDUCE MOTION form
-- too) and plays a reversed entry bar for bar, sectionBeat mirrors bars, and leadOf gives the plan a Support plan
-- inherits. Each check names the failure it catches.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_patternslot.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordTestPattern = require("../../client/Show/Coord/CoordTestPattern")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type Pattern = CoordTypes.Pattern
type SongRun = CoordTypes.SongRun
type SongPos = CoordTypes.SongPos

local SECTION = CoordNames.Section
local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ECLIPSE = Kit.ShowVenues.eclipse.Id
local STADIUM = Kit.ShowVenues.hanmadang.Id
local BAR = Kit.ClubLife.BarBeats
local PHRASE = Kit.ClubLife.PhraseBeats
local FADE = Kit.ShowCoord.Grid.ReduceFadeBeats

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- a run of a section starting at beat 0, one phrase long unless given
local function runOf(section: CoordNames.Section, phrase: number, length: number?): SongRun
	local beats = if length ~= nil then length else PHRASE
	return {
		section = section,
		sectionIndex = 1,
		phrase = phrase,
		run = phrase,
		startBeat = 0,
		endBeat = beats,
		sectionStartBeat = 0,
		sectionEndBeat = beats,
		reversed = section == SECTION.Outro,
		held = false,
		afterBuild = false,
	}
end

local function posAt(run: SongRun, beat: number): SongPos
	return {
		beat = beat,
		bar = 1,
		beatInBar = beat % BAR,
		step = 0,
		beatsIn = beat - run.startBeat,
		period = 0.5,
		run = run,
	}
end

local function test(): Pattern
	return CoordTestPattern.build({ ECLIPSE, STADIUM }, Kit.ShowCoord.Landing.Brightness)
end

-- whether check refuses a fresh test pattern with one field broken
local function refused(edit: (p: Pattern) -> ()): boolean
	local p = test()
	edit(p)
	return not PatternSlot.check(p, FADE).ok
end

-- a value of a name type that the name table doesn't hold, as a pattern written with a typo would carry
local function unnamed<T>(text: string): T
	return (text :: unknown) :: T
end

-- a pattern of two stages (the second from the section's middle), each with its lead and a Support plan with nothing of
-- its own, with a reversed outro entry
local function twoStage(): Pattern
	local half: CoordTypes.At = { share = 0.5, beats = 0 }
	local function stage(start: CoordTypes.At, lead: CoordNames.Layer): CoordTypes.Stage
		return {
			start = start,
			lead = { lead },
			plans = {
				{
					layer = lead,
					role = ROLE.Lead,
					order = CoordNames.Order.Rows,
					rule = { kind = CoordNames.Rule.Chase },
					grid = { stepBeats = 1, lapBeats = BAR },
					levels = { base = 0, hot = 1 },
					colours = { base = LaserNames.Colour.Hero },
				},
				{
					layer = LAYER.Wash,
					role = ROLE.Support,
					levels = { base = 0.2, hot = 0.8 },
					colours = { base = LaserNames.Colour.Accent },
				},
			},
		}
	end
	local plan: CoordTypes.VenuePlan = {
		stages = { stage({ share = 0, beats = 0 }, LAYER.Lasers), stage(half, LAYER.Heads) },
		reduced = { stage({ share = 0, beats = 0 }, LAYER.Heads) },
	}
	-- the reduced form fires nothing: its lead plan holds
	plan.reduced[1].plans[1].levels = { base = 0.4 }
	plan.reduced[1].plans[2].levels = { base = 0.2 }
	return {
		name = "two_stage",
		entries = {
			{ section = SECTION.Main, parity = CoordNames.Parity.Odd, venues = { [ECLIPSE] = plan } },
			{ section = SECTION.Outro, reversed = true, venues = { [ECLIPSE] = plan } },
		},
		variants = {
			offset = 1,
			list = {
				{ name = "a", patch = {} },
				{ name = "b", patch = { pointers = 2 } },
				{ name = "c", patch = { kind = CoordNames.Rule.Wave } },
			},
		},
		landing = { base = 6, hot = 8 },
	}
end

-- check -------------------------------------------------------------------------------------------------------------

check(PatternSlot.check(test(), FADE).ok, "check accepts the test pattern (catches a check refusing valid data)")
check(PatternSlot.check(twoStage(), FADE).ok, "check accepts a two-stage pattern with variants and a reversed entry")
check(
	refused(function(p)
		p.entries[1].section = unnamed("nowhere")
	end),
	"check refuses a section CoordNames doesn't name (catches a magic or misspelt section)"
)
check(
	refused(function(p)
		p.entries[1].venues[ECLIPSE].stages[1].plans[1].layer = unnamed("Lazers")
	end),
	"check refuses a layer CoordNames doesn't name"
)
check(
	refused(function(p)
		p.entries[1].venues[ECLIPSE].stages[1].start = { share = 1.5, beats = 0 }
	end),
	"check refuses an At share past the section (catches a stage that never starts)"
)
check(
	refused(function(p)
		p.entries[1].venues[ECLIPSE].stages[1].plans[1].levels.hot = 1.2
	end),
	"check refuses a level above full"
)
check(
	refused(function(p)
		(p.entries[1].venues[ECLIPSE].stages[1].plans[1].grid :: CoordTypes.Grid).lapBeats = 1.5
	end),
	"check refuses a lap that isn't a whole number of steps (catches a cycle drifting off the beat grid)"
)
check(
	refused(function(p)
		local grid = p.entries[1].venues[ECLIPSE].stages[1].plans[1].grid :: CoordTypes.Grid
		grid.skipEvery, grid.skipCycles = 4, { 4 }
	end),
	"check refuses a skipped cycle outside its skipEvery block"
)
check(
	refused(function(p)
		local plan = p.entries[1].venues[ECLIPSE].reduced[1].plans[1]
		plan.grid = { stepBeats = 1, lapBeats = 1 }
		plan.levels.hot = 1
	end),
	"check refuses a REDUCE MOTION plan that fires a hot level on a grid (catches a flash under REDUCE MOTION)"
)

-- the spec's REDUCE MOTION rule on its own reduced forms (INDEX: "no strobe, no white and no level rise faster than a
-- 4-beat fade"), each a one-plan reduced stage on a copy of the test pattern
do
	-- spec CANOPY's step table: 32 steps of a cosine wave, crest 1 and trough 0, read a sixteenth a step in ECLIPSE
	local canopySteps = 32
	local wave: { number } = {}
	for k = 0, canopySteps - 1 do
		wave[k + 1] = 0.5 + 0.5 * math.cos(2 * math.pi * k / canopySteps)
	end
	local function reducedWith(plan: CoordTypes.LayerPlan, start: CoordTypes.At?): boolean
		local p = test()
		p.entries[1].venues[ECLIPSE].reduced = {
			{ start = start or { share = 0, beats = 0 }, lead = { plan.layer }, plans = { plan } },
		}
		return PatternSlot.check(p, FADE).ok
	end
	local hero: LaserNames.Colour = LaserNames.Colour.Hero
	-- CANOPY's reduced sheet: the half-depth wave (spec CANOPY_LEVEL_RED) on the sixteenth grid
	local canopy: CoordTypes.LayerPlan = {
		layer = LAYER.Lasers,
		role = ROLE.Lead,
		order = CoordNames.Order.All,
		rule = { kind = CoordNames.Rule.Wave },
		grid = { stepBeats = Kit.ShowCoord.Grid.StepBeats, lapBeats = canopySteps * Kit.ShowCoord.Grid.StepBeats },
		levels = { base = 0.43, hot = 0.77, steps = wave },
		colours = { base = hero },
	}
	check(reducedWith(canopy), "the spec's CANOPY REDUCE MOTION wave passes the rule")
	-- RUNWAY's reduced rows: a row from its bar, fading in over the fade (spec runway()'s red branch)
	local row: CoordTypes.LayerPlan = {
		layer = LAYER.Heads,
		role = ROLE.Hold,
		levels = { base = 0.7, fadeBeats = FADE },
		colours = { base = hero },
		start = { share = 0, beats = 2 * BAR },
	}
	check(reducedWith(row), "the spec's RUNWAY REDUCE MOTION rows, fading in from their bar, pass the rule")
	local snapRow = table.clone(row)
	snapRow.levels = { base = 0.7 }
	check(not reducedWith(snapRow), "a reduced row that snaps on mid-section fails the rule")
	local fired = table.clone(canopy)
	fired.levels = { base = 0, hot = 1 }
	check(not reducedWith(fired), "a reduced plan that fires (snaps base to hot on its grid) fails the rule")
	local steep = table.clone(canopy)
	steep.levels = { base = 0, hot = 1, steps = wave }
	check(not reducedWith(steep), "a reduced step table rising faster than dark to full over the fade fails")
	local strobe: CoordTypes.LayerPlan =
		{ layer = LAYER.Strobes, role = ROLE.Hold, levels = { base = 0.3 }, colours = { base = hero } }
	check(not reducedWith(strobe), "a lit strobe in a REDUCE MOTION form fails the rule (no strobes)")
end
check(
	refused(function(p)
		p.entries[1].venues[ECLIPSE].reduced[1].plans[1].colours.base = LaserNames.Colour.White
	end),
	"check refuses white in a REDUCE MOTION form"
)
check(
	refused(function(p)
		p.entries[1].venues[ECLIPSE].reduced = {}
	end),
	"check refuses a venue plan with no REDUCE MOTION form"
)

-- pick ---------------------------------------------------------------------------------------------------------------

do
	local two = twoStage()
	local patterns = { two, test() }
	check(PatternSlot.pick(patterns, runOf(SECTION.Main, 1)) == two, "pick takes the first pattern playing an odd main")
	check(
		PatternSlot.pick(patterns, runOf(SECTION.Main, 2)) ~= two,
		"pick skips a pattern whose parity is odd on an even phrase (catches CAROUSEL on KICK WAVE's phrases)"
	)
	local heldRun = runOf(SECTION.Intro, 1)
	heldRun.held = true
	check(PatternSlot.pick(patterns, heldRun) == nil, "pick plays nothing on a held run (the look before it holds)")
	check(PatternSlot.pick(patterns, runOf(SECTION.Between, 1)) == nil, "pick plays nothing between tracks")
	check(PatternSlot.pick({ two }, runOf(SECTION.Build, 1)) == nil, "pick gives nil when no pattern plays the run")
end

-- variant ------------------------------------------------------------------------------------------------------------

do
	local two = twoStage()
	local names = {}
	for index = 0, 5 do
		local v = PatternSlot.variant(two, index)
		table.insert(names, if v ~= nil then v.name else "-")
	end
	check(
		table.concat(names, ",") == "b,c,a,b,c,a",
		"variant is list[(index + offset) % #list + 1] (catches a variant off by the offset or by one)"
	)
	check(PatternSlot.variant(test(), 3) == nil, "variant is nil for a pattern with no variants")
end

-- stageAt ------------------------------------------------------------------------------------------------------------

do
	local two = twoStage()
	local main = runOf(SECTION.Main, 1)
	local first = PatternSlot.stageAt(two, ECLIPSE, posAt(main, 0), false)
	local second = PatternSlot.stageAt(two, ECLIPSE, posAt(main, PHRASE / 2), false)
	local lastOfFirst = PatternSlot.stageAt(two, ECLIPSE, posAt(main, PHRASE / 2 - 0.25), false)
	check(
		first ~= nil and first.lead[1] == LAYER.Lasers and lastOfFirst == first,
		"stageAt plays the first stage from the section's start to the next stage's"
	)
	check(
		second ~= nil and second.lead[1] == LAYER.Heads,
		"stageAt switches stage on its At (catches a stage switch off its bar line)"
	)
	local reduced = PatternSlot.stageAt(two, ECLIPSE, posAt(main, 0), true)
	check(
		reduced ~= nil and reduced == two.entries[1].venues[ECLIPSE].reduced[1],
		"stageAt plays the REDUCE MOTION form under reduce motion"
	)
	check(PatternSlot.stageAt(two, STADIUM, posAt(main, 0), false) == nil, "stageAt is nil for a venue with no plan")
	check(PatternSlot.stageAt(two, ECLIPSE, posAt(main, PHRASE), false) == nil, "stageAt is nil off the run")
	local outro = runOf(SECTION.Outro, 1)
	local outFirst = PatternSlot.stageAt(two, ECLIPSE, posAt(outro, 0), false)
	local outMid = PatternSlot.stageAt(two, ECLIPSE, posAt(outro, PHRASE / 2 - 0.25), false)
	local outLate = PatternSlot.stageAt(two, ECLIPSE, posAt(outro, PHRASE / 2), false)
	check(
		outFirst ~= nil and outFirst.lead[1] == LAYER.Heads and outMid == outFirst,
		"a reversed entry plays its last stage first, through its whole bars (catches a reversal off by a bar)"
	)
	check(outLate ~= nil and outLate.lead[1] == LAYER.Lasers, "a reversed entry ends on its first stage")
end

-- sectionBeat --------------------------------------------------------------------------------------------------------

do
	local outro = runOf(SECTION.Outro, 1)
	local bars = PHRASE // BAR
	local ok = true
	for k = 0, bars - 1 do
		for _, into in { 0, BAR / 2 } do
			ok = ok and PatternSlot.sectionBeat(outro, k * BAR + into, false, BAR, true) == (bars - 1 - k) * BAR
		end
	end
	check(ok, "a reversed section plays bar k of n as bar n + 1 - k from its start, held for the bar (spec outro())")
	check(
		PatternSlot.sectionBeat(outro, 1.5, true, BAR, true) == PHRASE - 1.5,
		"under REDUCE MOTION a reversed section plays continuously backwards (spec outro()'s red branch)"
	)
	check(
		PatternSlot.sectionBeat(runOf(SECTION.Main, 1), 5, false, BAR, false) == 5,
		"a section that isn't reversed reads its own beat"
	)
end

-- leadOf -------------------------------------------------------------------------------------------------------------

do
	local stage = twoStage().entries[1].venues[ECLIPSE].stages[1]
	local lead = PatternSlot.leadOf(stage)
	check(
		lead ~= nil and lead.layer == LAYER.Lasers and lead.order == CoordNames.Order.Rows,
		"leadOf gives the first lead layer's plan, whose order, rule and grid a bare Support plan takes"
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_patternslot: " .. failed .. " failed")
end
