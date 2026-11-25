--!strict
-- Offline tests for the BURST pattern's data (brief 85 item 13, studio/club/client/Show/Coord/Patterns/Burst.luau; spec:
-- docs/detail-notes/85-coordinated-firing/burst/README.md): PatternSlot accepts it, it has no variants, its stage
-- times and levels are the README's, the hit is white at full on every layer with its strobes one fire, the held
-- look's odd and even beats (simulated through PhaseRule on the plans' grids) light exactly the README's halves, rungs
-- and heads, the bar-line flash and the par turn fall where the README puts them, and the REDUCE MOTION form has no
-- flash, no strobe, no white and fades over at least Kit.ShowCoord.Grid.ReduceFadeBeats. Each check names the failure
-- it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_pattern_burst.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per check and ends with the totals; it exits with an error when a check fails.
local Burst = require("../../client/Show/Coord/Patterns/Burst")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local PatternChecks = require("./PatternChecks")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PhaseRule = require("../../client/Show/Coord/PhaseRule")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type LayerPlan = CoordTypes.LayerPlan
type Stage = CoordTypes.Stage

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

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local LOOK = CoordNames.LaserLook
local COLOUR = LaserNames.Colour
local ECLIPSE = Kit.ShowVenues.eclipse.Id
local STADIUM = Kit.ShowVenues.hanmadang.Id
local STEP = Kit.ShowCoord.Grid.StepBeats
local EIGHTH = STEP * 2
local BAR = Kit.ClubLife.BarBeats
-- the README's levels
local OFFBEAT_LEVEL = 0.6
local HEAD_BASE = 0.4
-- the README: the held look starts on beat 4 of the first bar, which is three beats in; the fly-out lands there
local BEAT_FOUR = BAR - 1
local FLY_WINDOW = 2.5
-- brief 85 item 17: the heads' sweep between looks is a beat at ECLIPSE and two at the stadium
local ECLIPSE_SWEEP, STADIUM_SWEEP = 1, 2
-- the README: the held look's bars: the heads change every two bars, the pars turn on bar 3 and the back pair two beats on
local LOOK_BARS = 2
local BACK_PARS_LATER = 2

local pattern = Burst.build(PatternValues.fromKit(Kit))
local entry = pattern.entries[1]
local eclipse = entry.venues[ECLIPSE]
local stadium = entry.venues[STADIUM]

-- the plans of a stage on a layer
local function plansOn(stage: Stage, layer: string): { LayerPlan }
	local out: { LayerPlan } = {}
	for _, plan in stage.plans do
		if plan.layer == layer then
			table.insert(out, plan)
		end
	end
	return out
end

-- whether a plan is lit, and at what level, at a beat of the run (the grid counts from the run's start)
local function levelAt(plan: LayerPlan, beat: number): number
	local grid = plan.grid
	if grid == nil then
		return plan.levels.base
	end
	local fires = PhaseRule.step(grid, 0, beat)
	return if fires then (plan.levels.hot or plan.levels.base) else plan.levels.base
end

-- the plans of a stage on a layer with a look and beams that are lit at a beat, as "look/beams/level" keys
local function litKeys(stage: Stage, layer: string, beat: number): { string }
	local keys: { string } = {}
	for _, plan in plansOn(stage, layer) do
		local level = levelAt(plan, beat)
		if level > 0 then
			local beams = if plan.beams ~= nil then table.concat(plan.beams, "") else "all"
			table.insert(keys, `{plan.look or "-"}/{beams}/{level}`)
		end
	end
	table.sort(keys)
	return keys
end

local function same(a: { string }, b: { string }): boolean
	return table.concat(a, ",") == table.concat(b, ",")
end

-- the pattern ------------------------------------------------------------------------------------------------------

check(
	PatternSlot.check(pattern, Kit.ShowCoord.Grid.ReduceFadeBeats).ok,
	"PatternSlot accepts BURST (catches a name, group, grid or level out of range)"
)
check(
	pattern.variants == nil
		and PatternSlot.variant(pattern, 0) == nil
		and PatternSlot.variant(pattern, 1) == nil
		and PatternSlot.variant(pattern, 2) == nil,
	"BURST has no variants: no track's pick returns one"
)
check(
	entry.section == CoordNames.Section.Drop and entry.parity == nil and entry.reversed == nil,
	"BURST plays every drop, forwards"
)
check(
	pattern.landing.base == Kit.ShowCoord.Landing.Brightness
		and pattern.landing.hot == Kit.ShowCoord.Landing.BrightnessMax,
	"landing light: the README's 6 between and 10 on the hit and the bumps, as Kit's"
)

for venue, plan in { [ECLIPSE] = eclipse, [STADIUM] = stadium } do
	local stages = plan.stages
	check(
		#stages == 3
			and stages[1].start.beats == 0
			and stages[2].start.beats == EIGHTH
			and stages[3].start.beats == BEAT_FOUR
			and stages[2].start.share == 0
			and stages[3].start.share == 0,
		`{venue}: stages are the hit (the first eighth), the wave and fly-out (to beat 4) and the held look from beat 4`
	)
	local allWhite = true
	for _, p in stages[1].plans do
		allWhite = allWhite and p.colours.base == COLOUR.White and levelAt(p, 0) == 1
	end
	check(
		allWhite and #stages[1].lead == 5,
		`{venue}: the hit is white at full on every layer and every layer leads it (catches a layer left out or coloured)`
	)
	check(
		#stages[2].lead == 1 and stages[2].lead[1] == LAYER.Lasers,
		`{venue}: the wave and the held look are lasers-led`
	)
end

-- the hit's strobes are one fire (a strobe flashes only on a fire: a steady plan leaves it dark): lit from the downbeat
-- through the hit's eighth, then never again
for _, pair in { { ECLIPSE, eclipse, LAYER.Strobes }, { STADIUM, stadium, LAYER.LedBars } } do
	local venue: string, plan = pair[1] :: string, pair[2] :: CoordTypes.VenuePlan
	local hits = plansOn(plan.stages[1], pair[3] :: string)
	local hit = hits[1]
	local grid = if hit ~= nil then hit.grid else nil
	local once = grid ~= nil and grid.once == true
	if once and hit ~= nil then
		for beat = EIGHTH, BAR, STEP / 2 do
			once = once and levelAt(hit, beat) == 0
		end
	end
	check(
		#hits == 1 and hit ~= nil and once and levelAt(hit, 0) == 1 and levelAt(hit, EIGHTH - STEP / 2) == 1,
		`{venue}: the hit's strobes fire once, lit for the hit's eighth and not again (catches a steady hit, never fired)`
	)
end

-- the heads: the README's table: a 2.5-beat fly-out landing on beat 4, a sweep every two bars (1 beat at ECLIPSE, 2 at the stadium) --------------------
do
	local flies = 0
	for _, venue in { eclipse, stadium } do
		for _, p in plansOn(venue.stages[2], LAYER.Heads) do
			if p.heads ~= nil and p.afterBuild == true then
				local move = p.heads.move
				flies += if move.window.beats == FLY_WINDOW
						and move.land ~= nil
						and move.land.beats == FLY_WINDOW
					then 1
					else 0
			end
		end
	end
	check(flies == 2, "both venues' fly-out takes 2.5 beats and lands 2.5 beats after the stage start (beat 4)")
	local held = 0
	for venueId, venue in { [ECLIPSE] = eclipse, [STADIUM] = stadium } do
		for _, p in plansOn(venue.stages[3], LAYER.Heads) do
			if p.heads ~= nil then
				held += if p.heads.move.window.beats == (if venueId == ECLIPSE then ECLIPSE_SWEEP else STADIUM_SWEEP)
						and p.heads.holdBars == LOOK_BARS
						and #p.heads.looks == 2
					then 1
					else 0
			end
		end
	end
	check(
		held == 2,
		"both venues' held look changes look every two bars by the item 17 sweep (1 beat at ECLIPSE, 2 at the stadium)"
	)
	local noBuild = 0
	for _, venue in { eclipse, stadium } do
		for _, stage in venue.stages do
			for _, p in plansOn(stage, LAYER.Heads) do
				noBuild += if p.afterBuild == false and p.heads ~= nil and #p.heads.looks == 1 then 1 else 0
			end
		end
	end
	check(noBuild == 4, "with no build before the drop the heads hold their home look in the hit and the fly-out stage")
end

-- ECLIPSE's held look, beat by beat ---------------------------------------------------------------------------------
do
	local held = eclipse.stages[3]
	local fanA = `{LOOK.BurstFan}/13/1`
	local fanB = `{LOOK.BurstFan}/24/1`
	local fanBoff = `{LOOK.BurstFan}/24/{OFFBEAT_LEVEL}`
	local rungs = `{LOOK.BurstRungs}/all/1`
	-- the run's beats: beat 1 is 0, so beats 1 and 3 are even indices
	check(
		same(litKeys(held, LAYER.Lasers, 4), { fanA, fanB }),
		"ECLIPSE beat 1 (first eighth): the full fan, halves A and B in full, no rungs (24 beams)"
	)
	check(
		same(litKeys(held, LAYER.Lasers, 5), { fanA, rungs }),
		"ECLIPSE beat 2 (first eighth): half A in full with the rungs, half B dark (12 + 12 beams)"
	)
	check(same(litKeys(held, LAYER.Lasers, 6), { fanA, fanB }), "ECLIPSE beat 3 (first eighth) answers like beat 1")
	check(same(litKeys(held, LAYER.Lasers, 7), { fanA, rungs }), "ECLIPSE beat 4 (first eighth) answers like beat 2")
	check(
		same(litKeys(held, LAYER.Lasers, 4 + EIGHTH), { fanBoff })
			and same(litKeys(held, LAYER.Lasers, 5 + EIGHTH), { fanBoff }),
		"ECLIPSE the off-beat eighth of every beat: half B alone at 0.6, never lit with the rungs (12 beams)"
	)
	check(
		same(litKeys(held, LAYER.Lasers, BEAT_FOUR + EIGHTH), { fanBoff }),
		"ECLIPSE the held look's first beat (beat 4): its off-beat is half B at 0.6 (the held look never goes dark)"
	)
	check(
		same(litKeys(held, LAYER.Lasers, BEAT_FOUR), { fanA, rungs }),
		"ECLIPSE the held look starts on beat 4, an answering beat: half A and the rungs"
	)
end

-- the held look's heads: base 0.4, rows 0 and 2 bump on beats 1 and 3, rows 1 and 3 on beats 2 and 4 --------------------
do
	local function bumps(venue: CoordTypes.VenuePlan, order: string, beat: number): string
		local out: { string } = {}
		for _, p in plansOn(venue.stages[3], LAYER.Heads) do
			if p.grid ~= nil and levelAt(p, beat) == 1 then
				table.insert(out, p.colours.base .. ":" .. table.concat(p.groups or {}, ""))
			end
		end
		table.sort(out)
		return table.concat(out, ",") .. order
	end
	check(
		bumps(eclipse, "", 4) == `{COLOUR.Hero}:13` and bumps(eclipse, "", 5) == `{COLOUR.Accent}:24`,
		"ECLIPSE heads: rows 0 and 2 in the first colour on beat 1, rows 1 and 3 in the second on beat 2"
	)
	check(
		bumps(stadium, "", 4) == `{COLOUR.Hero}:13` and bumps(stadium, "", 5) == `{COLOUR.Accent}:24`,
		"stadium heads: rings r 89 and r 139 in the first colour on beat 1, r 115 and the pylon heads in the second on beat 2"
	)
	local base = 0
	for _, venue in { eclipse, stadium } do
		for _, p in plansOn(venue.stages[3], LAYER.Heads) do
			base += if p.heads ~= nil and p.levels.base == HEAD_BASE and p.colours.base == COLOUR.Hero then 1 else 0
		end
	end
	check(base == 2, "the heads' held base is 0.4 in the first colour at both venues")
end

-- the stadium's held look, beat by beat -------------------------------------------------------------------------------
do
	local held = stadium.stages[3]
	local function lasersAt(beat: number): string
		return table.concat(litKeys(held, LAYER.Lasers, beat), ",")
	end
	local function has(keys: string, look: string): boolean
		return string.find(keys, look, 1, true) ~= nil
	end
	local deck, deckOff = `{LOOK.DeckFan}/all/1`, `{LOOK.DeckFan}/all/{OFFBEAT_LEVEL}`
	local odd, even = lasersAt(4), lasersAt(5)
	check(
		has(odd, deck)
			and has(odd, LOOK.HoopRim)
			and has(odd, LOOK.HoopInner)
			and not has(odd, LOOK.HoopOuter)
			and not has(odd, LOOK.HoopPylonLow),
		"stadium beat 1 (first eighth): the deck with the rim and inner hoops (40 beams), not the outer and pylon hoops"
	)
	check(
		has(even, deck)
			and has(even, LOOK.HoopOuter)
			and has(even, LOOK.HoopPylonLow)
			and not has(even, LOOK.HoopRim)
			and not has(even, LOOK.HoopInner)
			and not has(even, LOOK.HoopPylonHigh),
		"stadium beat 2 (first eighth): the deck with the outer hoop and the lower pylon hoop only (36 beams)"
	)
	check(
		lasersAt(4 + EIGHTH) == deckOff and lasersAt(5 + EIGHTH) == deckOff,
		"stadium the off-beat eighth: the deck alone at 0.6"
	)
	check(
		has(lasersAt(BEAT_FOUR), LOOK.HoopOuter) and not has(lasersAt(BEAT_FOUR), LOOK.HoopRim),
		"stadium the held look starts on beat 4, an answering beat (the outer and pylon hoops)"
	)
end

-- the bar-line flash and the par turn ---------------------------------------------------------------------------------
for _, pair in { { ECLIPSE, eclipse, LAYER.Strobes }, { STADIUM, stadium, LAYER.LedBars } } do
	local venue: string, plan = pair[1] :: string, pair[2] :: CoordTypes.VenuePlan
	local layer = pair[3] :: string
	local held = plan.stages[3]
	local flash: LayerPlan? = nil
	for _, p in plansOn(held, layer) do
		if p.grid ~= nil then
			flash = p
		end
	end
	local grid = if flash ~= nil then flash.grid else nil
	check(
		flash ~= nil
			and grid ~= nil
			and grid.lapBeats == BAR
			and grid.fireBeats == STEP / 2
			and (grid.offsetBeats or 0) == 0
			and levelAt(flash, BAR) == 1
			and levelAt(flash, BAR + 1) == 0,
		`{venue}: one white flash of half a sixteenth on each bar line, nothing between`
	)
	local turns: { number } = {}
	local washBase: LayerPlan? = nil
	for _, p in plansOn(held, LAYER.Wash) do
		if p.start ~= nil then
			table.insert(turns, p.start.beats)
			check(p.colours.base == COLOUR.Hero, `{venue}: the par or wash turns to the first colour`)
		else
			washBase = p
		end
	end
	check(
		washBase ~= nil
			and washBase.colours.base == COLOUR.Accent
			and washBase.levels.base == 0.8
			and #turns == 2
			and turns[1] == LOOK_BARS * BAR
			and turns[2] == LOOK_BARS * BAR + BACK_PARS_LATER,
		`{venue}: second colour at 0.8 for two bars, then the front turns on bar 3 and the back two beats later`
	)
	local last = plansOn(held, LAYER.Wash)
	check(
		last[#last].start ~= nil
			and (last[#last].start :: CoordTypes.At).beats > (last[1].start or { beats = -1 }).beats,
		`{venue}: the turn plans follow the base plan in the list (the later plan's colour wins a tie)`
	)
end

-- the wave: a sixteenth a rank ---------------------------------------------------------------------------------------
do
	for _, p in plansOn(eclipse.stages[2], LAYER.Lasers) do
		if p.look == LOOK.BurstRungs then
			local grid = p.grid :: CoordTypes.Grid
			check(
				p.rankSteps ~= nil
					and p.rankSteps[1] == 1
					and p.rankSteps[2] == 2
					and p.rankSteps[3] == 3
					and grid.stepBeats == STEP
					and grid.once == true
					and grid.fireBeats == 2 * STEP,
				"ECLIPSE wave: the side lasers' rows 1, 2 and 3 fire a sixteenth apart, two sixteenths each, once"
			)
		end
	end
	local stadiumRanks: { number } = {}
	for _, p in plansOn(stadium.stages[2], LAYER.Lasers) do
		if p.rankSteps ~= nil then
			table.insert(stadiumRanks, p.rankSteps[1])
		end
	end
	check(
		table.concat(stadiumRanks, ",") == "1,5,6,7",
		"stadium wave: inner hoop, outer hoop, lower pylon hoop, rim hoop by rank (the deck holds)"
	)
end

-- REDUCE MOTION ------------------------------------------------------------------------------------------------------
for _, pair in { { ECLIPSE, eclipse }, { STADIUM, stadium } } do
	local venue, plan = pair[1] :: string, pair[2] :: CoordTypes.VenuePlan
	local clean = #plan.reduced == 1
	local fades = true
	local lit = 0
	for _, stage in plan.reduced do
		for _, p in stage.plans do
			clean = clean
				and p.grid == nil
				and p.colours.base ~= COLOUR.White
				and p.levels.hot == nil
				and (p.heads == nil or p.heads.move.kind == CoordNames.Move.Snap)
			if p.role ~= ROLE.Dark then
				lit += 1
				fades = fades
					and (p.levels.fadeBeats or 0) >= Kit.ShowCoord.Grid.ReduceFadeBeats
					and p.levels.base == 0.7
			end
		end
	end
	check(clean, `{venue}: REDUCE MOTION has no flash, no grid, no white and no head sweep`)
	check(
		fades and lit == (if venue == ECLIPSE then 5 else 6),
		`{venue}: REDUCE MOTION fades in over the least fade and holds at 0.7`
	)
	local darkStrobes = false
	for _, p in plansOn(plan.reduced[1], if venue == ECLIPSE then LAYER.Strobes else LAYER.LedBars) do
		darkStrobes = p.role == ROLE.Dark
	end
	check(darkStrobes, `{venue}: REDUCE MOTION's strobes are off`)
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
	error("coord_pattern_burst: " .. failed .. " failed")
end
