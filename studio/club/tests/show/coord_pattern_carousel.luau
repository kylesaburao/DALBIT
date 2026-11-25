--!strict
-- Offline tests for CAROUSEL's data (brief 85 item 13, studio/club/client/Show/Coord/Patterns/Carousel.luau), against
-- docs/detail-notes/85-coordinated-firing/carousel/README.md and spec/patterns.py's carousel and spec/check.json.
-- Each check names the failure it catches:
--   the slot accepts the pattern; it plays main's odd phrases only (PatternSlot.pick), not KICK WAVE's even ones;
--   the variant a track plays is the spec's: playlist index 0, 1, 2 give ROUND, MIRROR, OPPOSITES (offset 0);
--   the pointer's timing, by PhaseRule under each variant (patterns.py pointer()): ROUND one station a step, E first;
--     a later phrase turns the other way and keeps E first (E, SE, S ...); MIRROR two pointers leave station 1 and return,
--     station 1 firing again at step 7, with no reversal; OPPOSITES two pointers half a turn apart on a half lap,
--     stations 1 and 5 on step 1 (reversed: 8 and 4); the stadium's blocks a beat each with the hoops half a beat later;
--   the levels equal the spec's (heads, pars, washes, LED arcs 0.3, fence and hoops 0.35, a fire 1 then 0.6, the DJ
--     light 0.5, wall 0.4, inner ring and corona 0.3); the strobes and the stadium's LED bars are dark;
--   REDUCE MOTION has no flashes, strobes or white and fades in over Kit.ShowCoord.Grid.ReduceFadeBeats or more;
--   the beams held stay within Kit.LaserEngine.Engine.BeamCap and equal check.json's 10 and 32 (LaserCoordFigures'
--     per-figure counts are the ones below);
--   the landing light is Kit's Brightness held and BrightnessMax lit; the heads' sweep is a beat.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_pattern_carousel.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Carousel = require("../../client/Show/Coord/Patterns/Carousel")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserCoordFigures = require("../../client/Show/Laser/LaserCoordFigures")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternChecks = require("./PatternChecks")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

local LAYER = CoordNames.Layer
local ORDER = CoordNames.Order
local LOOK = CoordNames.LaserLook
local VARIANT = Carousel.Variant

local values = PatternValues.fromKit(Kit)
local venues = CoordPatternSites.venues(Kit, Plan)
local pattern = Carousel.build(values)
local ECLIPSE, STADIUM = values.eclipse, values.hanmadang
local BEAT = values.barBeats / 4
local STATIONS = 8
local ODD_PHRASE, EVEN_PHRASE = 1, 2
-- the first and the second CAROUSEL phrase of a section: SongRun.run, which turns each later run the other way
local FIRST_RUN, SECOND_RUN = 1, 2
-- spec/check.json: beams held, normal and REDUCE MOTION alike
local SPEC_BEAMS = { [ECLIPSE] = 10, [STADIUM] = 32 }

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

local function patchOf(name: string): CoordTypes.RulePatch
	for _, variant in (pattern.variants :: CoordTypes.Variants).list do
		if variant.name == name then
			return variant.patch
		end
	end
	error("no variant " .. name)
end

local function runNumber(n: number): CoordTypes.SongRun
	local run = table.clone(PatternChecks.runOf(values.phraseBeats, ODD_PHRASE))
	run.run = n
	return run
end

-- the slot and the pick ---------------------------------------------------------------------------------------------

check(PatternSlot.check(pattern, Kit.ShowCoord.Grid.ReduceFadeBeats).ok, "PatternSlot accepts CAROUSEL")
do
	check(
		PatternSlot.pick({ pattern }, PatternChecks.runOf(values.phraseBeats, ODD_PHRASE)) == pattern,
		"CAROUSEL plays main's odd phrases"
	)
	check(
		PatternSlot.pick({ pattern }, PatternChecks.runOf(values.phraseBeats, EVEN_PHRASE)) == nil,
		"CAROUSEL leaves main's even phrases to KICK WAVE"
	)
	local names: { string } = {}
	for index = 0, 2 do
		local variant = PatternSlot.variant(pattern, index)
		table.insert(names, if variant ~= nil then variant.name else "none")
	end
	check(
		table.concat(names, ",") == table.concat({ VARIANT.Round, VARIANT.Mirror, VARIANT.Opposites }, ","),
		"playlist index 0, 1, 2 give ROUND, MIRROR, OPPOSITES"
	)
end

-- the pointer ------------------------------------------------------------------------------------------------------

local heads = PatternChecks.onLayer(PatternChecks.stageOf(pattern, ECLIPSE, false), LAYER.Heads)[1]
-- the steps of one lap at which a station fires, as a list
local function stepsOf(plan: CoordTypes.LayerPlan, patchName: string, run: CoordTypes.SongRun, station: number): string
	local patch = patchOf(patchName)
	local grid = plan.grid :: CoordTypes.Grid
	local lap = grid.lapBeats * (patch.lapScale or 1)
	local out: { string } = {}
	for step = 0, STATIONS - 1 do
		local beatsIn = step * grid.stepBeats
		if beatsIn < lap and PatternChecks.firesAt(plan, patch, run, station - 1, STATIONS, 1, beatsIn) then
			table.insert(out, tostring(step))
		end
	end
	return table.concat(out, ",")
end
local function lapStations(plan: CoordTypes.LayerPlan, patchName: string, run: CoordTypes.SongRun, step: number): string
	local out: { string } = {}
	for station = 1, STATIONS do
		local grid = plan.grid :: CoordTypes.Grid
		if PatternChecks.firesAt(plan, patchOf(patchName), run, station - 1, STATIONS, 1, step * grid.stepBeats) then
			table.insert(out, tostring(station))
		end
	end
	return table.concat(out, "")
end
local function sequence(plan: CoordTypes.LayerPlan, patchName: string, run: CoordTypes.SongRun, steps: number): string
	local out: { string } = {}
	for step = 0, steps - 1 do
		table.insert(out, lapStations(plan, patchName, run, step))
	end
	return table.concat(out, " ")
end

do
	local first, second = runNumber(FIRST_RUN), runNumber(SECOND_RUN)
	check(
		sequence(heads, VARIANT.Round, first, STATIONS) == "1 2 3 4 5 6 7 8",
		"ROUND: stations 1 to 8 an eighth note each, E first (patterns.py pointer, var 0)"
	)
	check(
		sequence(heads, VARIANT.Round, second, STATIONS) == "1 8 7 6 5 4 3 2",
		"ROUND's next phrase turns the other way and keeps E first: E, SE, S, SW, W, NW, N, NE"
	)
	check(
		sequence(heads, VARIANT.Mirror, first, STATIONS) == "1 28 37 46 5 46 37 28",
		"MIRROR: two pointers leave station 1, meet at the back (5) and return (patterns.py pointer, var 1)"
	)
	check(
		sequence(heads, VARIANT.Mirror, second, STATIONS) == sequence(heads, VARIANT.Mirror, first, STATIONS),
		"MIRROR is its own mirror image: a later phrase is the same"
	)
	check(
		sequence(heads, VARIANT.Opposites, first, STATIONS / 2) == "15 26 37 48",
		"OPPOSITES: two pointers half a turn apart, 1 and 5 then 2 and 6, a lap of four steps (patterns.py var 2)"
	)
	check(
		sequence(heads, VARIANT.Opposites, second, STATIONS / 2) == "15 48 37 26",
		"OPPOSITES' next phrase turns the other way: 1 and 5, then 8 and 4, then 7 and 3"
	)
	check(
		stepsOf(heads, VARIANT.Round, first, 3) == "2" and stepsOf(heads, VARIANT.Round, first, 5) == "4",
		"quarter N fires on beat 2 and W on beat 3 (station 3 an eighth pair in)"
	)
	check(heads.rule ~= nil and heads.rule.reverseEachRun == true, "the base rule turns each later phrase")
end

-- the stadium's blocks and hoops
do
	local blockHeads = PatternChecks.onLayer(PatternChecks.stageOf(pattern, STADIUM, false), LAYER.Heads)[1]
	local hoop = PatternChecks.withLook(PatternChecks.stageOf(pattern, STADIUM, false), LOOK.HoopRim)[1]
	local run = runNumber(FIRST_RUN)
	local ok = true
	for block = 0, STATIONS - 1 do
		ok = ok
			and PatternChecks.firesAt(blockHeads, patchOf(VARIANT.Round), run, block, STATIONS, 1, block * BEAT)
			and not PatternChecks.firesAt(
				blockHeads,
				patchOf(VARIANT.Round),
				run,
				block,
				STATIONS,
				1,
				block * BEAT + BEAT
			)
			and PatternChecks.firesAt(hoop, patchOf(VARIANT.Round), run, block, STATIONS, 1, block * BEAT + BEAT / 2)
			and not PatternChecks.firesAt(hoop, patchOf(VARIANT.Round), run, block, STATIONS, 1, block * BEAT)
	end
	check(ok, "stadium: block k's heads fire on beat k and its hoops half a beat later, one lap every two bars")
	check(
		sequence(blockHeads, VARIANT.Opposites, run, STATIONS / 2) == "15 26 37 48",
		"stadium OPPOSITES: B1 and B5 then B2 and B6 on a half lap"
	)
end

-- levels ------------------------------------------------------------------------------------------------------------

do
	local flawed: { string } = {}
	for _, venue in { ECLIPSE, STADIUM } do
		for _, plan in PatternChecks.stageOf(pattern, venue, false).plans do
			if plan.grid ~= nil and (plan.levels.hot ~= 1 or plan.levels.tail ~= 0.6 or plan.varies ~= true) then
				table.insert(flawed, venue .. " " .. plan.layer)
			end
		end
	end
	check(#flawed == 0, "every fire is full then 0.6 and takes the variant: " .. table.concat(flawed, ","))
	local stage = PatternChecks.stageOf(pattern, ECLIPSE, false)
	local fence = PatternChecks.withLook(stage, LOOK.CarouselFence)[1]
	check(heads.levels.base == 0.3 and fence.levels.base == 0.35, "ECLIPSE heads rest at 0.3 and the fence at 0.35")
	local rests: { string } = {}
	for _, plan in PatternChecks.onLayer(stage, LAYER.Led) do
		if plan.grid == nil then
			table.insert(rests, table.concat(plan.groups :: { number }, "") .. "=" .. plan.levels.base)
		end
	end
	check(
		table.concat(rests, ";") == "1=0.4;2=0.5;47=0.3",
		"ECLIPSE LED holds: wall 0.4, DJ light 0.5, corona and inner ring 0.3 (Depth's groups 1, 2, 4 and 7)"
	)
	check(
		PatternChecks.onLayer(stage, LAYER.Strobes)[1].role == CoordNames.Role.Dark
			and PatternChecks.onLayer(PatternChecks.stageOf(pattern, STADIUM, false), LAYER.LedBars)[1].role
				== CoordNames.Role.Dark,
		"the strobes and the stadium's LED bars are dark"
	)
	local hoops = PatternChecks.withLook(PatternChecks.stageOf(pattern, STADIUM, false), LOOK.HoopOuter)[1]
	check(
		hoops.levels.base == 0.35
			and (hoops.grid :: CoordTypes.Grid).offsetBeats == BEAT / 2
			and hoops.order == ORDER.Blocks,
		"stadium hoops rest at 0.35 on the blocks, half a beat behind"
	)
end

-- REDUCE MOTION, beams, landing, heads ------------------------------------------------------------------------------

for _, venue in { ECLIPSE, STADIUM } do
	local flaws = PatternChecks.reducedFlaws(pattern, venue, Kit.ShowCoord.Grid.ReduceFadeBeats)
	check(
		#flaws == 0,
		"REDUCE MOTION at " .. venue .. " has no flash, strobe or white, fades in slowly: " .. table.concat(flaws, "; ")
	)
	local layout = if venue == ECLIPSE then venues.eclipse.layout else venues.stadium.layout
	local function held(reduced: boolean): number
		local total = 0
		for _, plan in PatternChecks.onLayer(PatternChecks.stageOf(pattern, venue, reduced), LAYER.Lasers) do
			total += LaserCoordFigures.count(plan.look :: LaserNames.Shape, layout, plan.beams)
		end
		return total
	end
	check(
		held(false) == SPEC_BEAMS[venue] and held(true) == SPEC_BEAMS[venue],
		"beams at " .. venue .. " equal check.json's, normal and reduced"
	)
	check(held(false) <= Kit.LaserEngine.Engine.BeamCap[venue], "beams at " .. venue .. " stay within the cap")
	local reducedHeads = PatternChecks.onLayer(PatternChecks.stageOf(pattern, venue, true), LAYER.Heads)[1].heads
	check(
		reducedHeads ~= nil
			and reducedHeads.looks[1]
				== (if venue == ECLIPSE then CoordNames.HeadLook.Columns else CoordNames.HeadLook.OneRing),
		"REDUCE MOTION holds COLUMNS (ECLIPSE) or ONE RING (stadium)"
	)
end
check(
	pattern.landing.base == Kit.ShowCoord.Landing.Brightness
		and pattern.landing.hot == Kit.ShowCoord.Landing.BrightnessMax,
	"the landing light is Kit's brightness held and its cap on the lit quarter or block"
)
do
	local stadiumHeads = PatternChecks.onLayer(PatternChecks.stageOf(pattern, STADIUM, false), LAYER.Heads)[1].heads
	check(
		heads.heads ~= nil
			and heads.heads.holdBars == 1
			and heads.heads.looks[2] == CoordNames.HeadLook.Crown
			and heads.heads.move.window.beats == 1
			and stadiumHeads ~= nil
			and stadiumHeads.holdBars == 2
			and stadiumHeads.looks[2] == CoordNames.HeadLook.TightRing
			and stadiumHeads.move.window.beats == 1,
		"heads: COLUMNS and CROWN every bar, ONE RING and TIGHT RING every two, one lit beat's sweep"
	)
end

-- every stage's lit beams stay within each venue's beam cap (LaserCoordFigures' counts on the built layouts)
do
	local flaws, most =
		PatternChecks.capFlaws(pattern, CoordPatternSites.venues(Kit, Plan), Kit, PatternValues.fromKit(Kit))
	check(
		#flaws == 0 and most > 0,
		"every stage's lit beams stay within the venue's beam cap (the most lit: "
			.. most
			.. ") "
			.. table.concat(flaws, "; ")
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_pattern_carousel: " .. failed .. " failed")
end
