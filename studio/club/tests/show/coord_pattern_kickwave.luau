--!strict
-- Offline tests for KICK WAVE's data (brief 85 item 13, studio/club/client/Show/Coord/Patterns/KickWave.luau), against
-- docs/detail-notes/85-coordinated-firing/kickwave/README.md and spec/patterns.py's kickwave and spec/check.json.
-- Each check names the failure it catches:
--   the slot accepts the pattern (a name outside CoordNames, an At or grid out of range);
--   it plays main's even phrases only (PatternSlot.pick), and not the odd ones (CAROUSEL's);
--   the variant a track plays is the spec's: playlist index 0, 1, 2 give BOUNCE, SIDES, OUT (offset 1);
--   the wave's timing, by PhaseRule under each variant: rank r fires r eighth notes after the cycle starts, twice a bar;
--     the base leaves out cycles 3 and 7 of 8, SIDES cycles 3 and 6; BOUNCE's beat-3 wave runs back in;
--   the rank maps equal the spec's (spec/patterns.py: pars on rows 1 and 2, the LED quarters' hotE, the stadium's LR and
--     ER maps);
--   REDUCE MOTION has no flashes, strobes or white and fades in over Kit.ShowCoord.Grid.ReduceFadeBeats or more;
--   the beams at once stay within Kit.LaserEngine.Engine.BeamCap and equal the spec's check.json peak (16 and 28) and REDUCE
--     MOTION count (22 and 32), from LaserCoordFigures' per-figure counts (counted on the venues' built layouts);
--   the landing light is the spec's 8 steady; the heads' sweep is a beat at ECLIPSE and two at the stadium (item 17).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_pattern_kickwave.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local KickWave = require("../../client/Show/Coord/Patterns/KickWave")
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
local VARIANT = KickWave.Variant

local values = PatternValues.fromKit(Kit)
local venues = CoordPatternSites.venues(Kit, Plan)
local pattern = KickWave.build(values)
local ECLIPSE, STADIUM = values.eclipse, values.hanmadang
local EIGHTH = values.barBeats / 8
local HALF_BAR = values.barBeats / 2
local ODD_PHRASE, EVEN_PHRASE = 1, 2
-- the ranks of one wave, and the spec's cycles in a block of four bars (patterns.py: half = s // 8, 8 cycles)
local RANKS = 4
-- the crossings' rows (Walls 4 and 6, 3 and 5, 1 and 2), one firing at a time
local CROSSING_ROWS = 3
local BLOCK = 8
-- spec/check.json: peak beams at once, and REDUCE MOTION's, at each venue
local SPEC_PEAK = { [ECLIPSE] = 16, [STADIUM] = 28 }
local SPEC_REDUCED = { [ECLIPSE] = 22, [STADIUM] = 32 }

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

-- the slot and the pick ---------------------------------------------------------------------------------------------

check(PatternSlot.check(pattern, Kit.ShowCoord.Grid.ReduceFadeBeats).ok, "PatternSlot accepts KICK WAVE")
do
	local even = PatternChecks.runOf(values.phraseBeats, EVEN_PHRASE)
	local odd = PatternChecks.runOf(values.phraseBeats, ODD_PHRASE)
	check(PatternSlot.pick({ pattern }, even) == pattern, "KICK WAVE plays main's even phrases")
	check(PatternSlot.pick({ pattern }, odd) == nil, "KICK WAVE leaves main's odd phrases to CAROUSEL")
	check(
		#pattern.entries == 1 and pattern.entries[1].section == CoordNames.Section.Main,
		"it plays main and nothing else"
	)
end

do
	local names: { string } = {}
	for index = 0, 2 do
		local variant = PatternSlot.variant(pattern, index)
		table.insert(names, if variant ~= nil then variant.name else "none")
	end
	check(
		table.concat(names, ",") == table.concat({ VARIANT.Bounce, VARIANT.Sides, VARIANT.Out }, ","),
		"playlist index 0, 1, 2 give BOUNCE, SIDES, OUT (the spec's number plus 1, modulo 3)"
	)
	check(PatternSlot.variant(pattern, 3) == PatternSlot.variant(pattern, 0), "the pick repeats every three tracks")
end

-- the wave's timing -------------------------------------------------------------------------------------------------

local run = PatternChecks.runOf(values.phraseBeats, EVEN_PHRASE)
local fan = PatternChecks.withLook(PatternChecks.stageOf(pattern, ECLIPSE, false), LOOK.KickFan)[1]
local crossing = PatternChecks.withLook(PatternChecks.stageOf(pattern, ECLIPSE, false), LOOK.KickCross)[1]

-- the cycles of a block in which the fan (rank 0, plan group 1) fires on any step of its half bar
local function firedCycles(patchName: string): string
	local out: { string } = {}
	for cycle = 0, BLOCK - 1 do
		for step = 0, RANKS - 1 do
			if PatternChecks.firesAt(fan, patchOf(patchName), run, 0, RANKS, 1, cycle * HALF_BAR + step * EIGHTH) then
				table.insert(out, tostring(cycle))
				break
			end
		end
	end
	return table.concat(out, ",")
end
check(firedCycles(VARIANT.Out) == "0,1,2,4,5,6", "OUT leaves out cycles 3 and 7 of 8: bar 2 and bar 4's beat-3 wave")
check(firedCycles(VARIANT.Bounce) == "0,1,2,4,5,6", "BOUNCE leaves out the same cycles")
check(
	firedCycles(VARIANT.Sides) == "0,1,2,4,5,7",
	"SIDES leaves out cycles 3 and 6: bar 2's beat-3 and bar 4's beat-1 wave"
)
do
	local out = patchOf(VARIANT.Out)
	-- the crossing's groups are rows 2 to 4, in plan groups 1 to 3 of the crossing plan; rows are ranks 1 to 3
	local timed = true
	for rank = 0, RANKS - 1 do
		local plan = if rank == 0 then fan else crossing
		local index = if rank == 0 then 1 else rank
		timed = timed
			and PatternChecks.firesAt(plan, out, run, rank, RANKS, index, rank * EIGHTH)
			and not PatternChecks.firesAt(plan, out, run, rank, RANKS, index, rank * EIGHTH + EIGHTH)
			and PatternChecks.firesAt(plan, out, run, rank, RANKS, index, HALF_BAR + rank * EIGHTH)
	end
	check(timed, "OUT: rank r fires r eighth notes after the half bar starts, for an eighth, twice a bar")
	local back = patchOf(VARIANT.Bounce)
	check(
		PatternChecks.firesAt(fan, back, run, 0, RANKS, 1, HALF_BAR + 3 * EIGHTH)
			and not PatternChecks.firesAt(fan, back, run, 0, RANKS, 1, HALF_BAR)
			and PatternChecks.firesAt(fan, back, run, 0, RANKS, 1, 0),
		"BOUNCE: the beat-1 wave runs out and the beat-3 wave runs back in (the fan is last)"
	)
	check(patchOf(VARIANT.Sides).halves == ORDER.Halves and out.halves == nil, "only SIDES splits the room by halves")
end

-- the rank maps -----------------------------------------------------------------------------------------------------

local function stepsOf(plan: CoordTypes.LayerPlan): string
	return table.concat(plan.rankSteps :: { number }, ",")
end
do
	local stage = PatternChecks.stageOf(pattern, ECLIPSE, false)
	local pars = PatternChecks.onLayer(stage, LAYER.Wash)[1]
	check(
		pars.order == ORDER.Rows and stepsOf(pars) == "1,2",
		"ECLIPSE pars fire with rows 1 and 2 (patterns.py: front pair r == 1, back pair r == 2)"
	)
	local led = PatternChecks.onLayer(stage, LAYER.Led)
	local spans: { string } = {}
	for _, plan in led do
		if plan.rankSteps ~= nil then
			table.insert(spans, table.concat(plan.groups :: { number }, "") .. ":" .. stepsOf(plan))
		end
	end
	check(
		table.concat(spans, ";") == "13:0,3;24:1,1;24:2,2",
		"ECLIPSE LED: quarters 1 and 3 on steps 0 and 3, 2 and 4 on steps 1 and 2 (patterns.py hotE: ranks 0, 1 and 2, 3)"
	)
	local sdj = PatternChecks.onLayer(PatternChecks.stageOf(pattern, STADIUM, false), LAYER.Wash)[1]
	check(stepsOf(sdj) == "3", "stadium washes fire with rank 3")
	local strips = PatternChecks.onLayer(PatternChecks.stageOf(pattern, STADIUM, false), LAYER.Led)[1]
	check(
		stepsOf(strips) == "0,1,1,2,2" and strips.bothHalves == true,
		"stadium LED strips: r 53 on 0, r 68 and 98 on 1, r 122 and 146 on 2 (patterns.py ER), whole in both halves"
	)
	local hoops = PatternChecks.withLook(PatternChecks.stageOf(pattern, STADIUM, false), LOOK.HoopRim)[1]
	check(
		stepsOf(hoops) == "0,1,2,3,3",
		"stadium lasers: deck, inner, outer, pylons, rim on 0, 1, 2, 3, 3 (patterns.py LR)"
	)
end

-- every plan that fires takes the variant's patch, and only those
do
	local flawed: { string } = {}
	for _, venue in { ECLIPSE, STADIUM } do
		for _, plan in PatternChecks.stageOf(pattern, venue, false).plans do
			local fires = plan.grid ~= nil
			if fires ~= (plan.varies == true) then
				table.insert(flawed, venue .. " " .. plan.layer)
			end
		end
	end
	check(#flawed == 0, "every firing plan is marked varies and no held plan is " .. table.concat(flawed, ","))
end

-- REDUCE MOTION -----------------------------------------------------------------------------------------------------

for _, venue in { ECLIPSE, STADIUM } do
	local flaws = PatternChecks.reducedFlaws(pattern, venue, Kit.ShowCoord.Grid.ReduceFadeBeats)
	check(
		#flaws == 0,
		"REDUCE MOTION at " .. venue .. " has no flash, strobe or white, fades in slowly: " .. table.concat(flaws, "; ")
	)
end

-- beams -------------------------------------------------------------------------------------------------------------

-- the stadium lasers' groups of the Rings order (patterns.py LK/LR): the deck, the inner ring, the outer ring, the
-- pylons (both hoops) and the rim, each figure's own group
local GROUP_OF_LOOK: { [string]: number } = {
	[LOOK.DeckFan] = 1,
	[LOOK.HoopInner] = 2,
	[LOOK.HoopOuter] = 3,
	[LOOK.HoopPylonLow] = 4,
	[LOOK.HoopPylonHigh] = 4,
	[LOOK.HoopRim] = 5,
}
-- the most beams lit at once: each laser plan's figure fires on its rank's step (a crossing plan fires one row a
-- step, the pair of lasers in it), a held plan always; the beams on one step add up
local function beamsAt(venue: string, reduced: boolean): number
	local stage = PatternChecks.stageOf(pattern, venue, reduced)
	local layout = if venue == ECLIPSE then venues.eclipse.layout else venues.stadium.layout
	local byStep: { [number]: number } = {}
	-- a whole figure's beams on the venue's built layout, shared by the lasers firing together
	local function add(step: number, look: string, beams: { number }?, share: number)
		byStep[step] = (byStep[step] or 0) + LaserCoordFigures.count(look :: LaserNames.Shape, layout, beams) / share
	end
	for _, plan in PatternChecks.onLayer(stage, LAYER.Lasers) do
		local look = plan.look :: string
		if plan.rankSteps ~= nil and venue == STADIUM then
			add(plan.rankSteps[GROUP_OF_LOOK[look]], look, plan.beams, 1)
		elseif plan.rankSteps == nil and plan.grid ~= nil then
			add(
				if look == LOOK.KickFan then 0 else 1,
				look,
				plan.beams,
				if look == LOOK.KickFan then 1 else CROSSING_ROWS
			)
		else
			add(-1, look, plan.beams, 1)
		end
	end
	local held = byStep[-1] or 0
	byStep[-1] = nil
	local most = 0
	for _, beams in byStep do
		most = math.max(most, beams)
	end
	return most + held
end
for _, venue in { ECLIPSE, STADIUM } do
	local cap = Kit.LaserEngine.Engine.BeamCap[venue]
	check(beamsAt(venue, false) == SPEC_PEAK[venue], "beams at once at " .. venue .. " equal check.json's peak")
	check(beamsAt(venue, true) == SPEC_REDUCED[venue], "REDUCE MOTION beams at " .. venue .. " equal check.json's")
	check(
		beamsAt(venue, false) <= cap and beamsAt(venue, true) <= cap,
		"beams at " .. venue .. " stay within the cap " .. cap
	)
end

-- landing, heads ----------------------------------------------------------------------------------------------------

check(
	pattern.landing.base == pattern.landing.hot and pattern.landing.hot <= Kit.ShowCoord.Landing.BrightnessMax,
	"the landing light is steady, within Kit's cap"
)
do
	local eclipseHeads = PatternChecks.onLayer(PatternChecks.stageOf(pattern, ECLIPSE, false), LAYER.Heads)[1].heads
	local stadiumHeads = PatternChecks.onLayer(PatternChecks.stageOf(pattern, STADIUM, false), LAYER.Heads)[1].heads
	check(
		eclipseHeads ~= nil
			and stadiumHeads ~= nil
			and eclipseHeads.move.window.beats == 1
			and stadiumHeads.move.window.beats == 2,
		"the heads' sweep takes a beat at ECLIPSE and two at the stadium (item 17)"
	)
	check(
		eclipseHeads ~= nil and eclipseHeads.holdBars == 2 and eclipseHeads.looks[2] == CoordNames.HeadLook.Spread,
		"ECLIPSE heads hold COLUMNS two bars, then SPREAD two bars"
	)
	check(
		stadiumHeads ~= nil and stadiumHeads.holdBars == 2 and stadiumHeads.looks[2] == CoordNames.HeadLook.Spiral,
		"stadium heads hold RINGS two bars, then SPIRAL two bars"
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
	error("coord_pattern_kickwave: " .. failed .. " failed")
end
