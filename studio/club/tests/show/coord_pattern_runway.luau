--!strict
-- Offline tests for the RUNWAY pattern's data (brief 85 item 13, studio/club/client/Show/Coord/Patterns/Runway.luau):
-- the pattern is the spec's (docs/detail-notes/85-coordinated-firing/runway/README.md): an intro and a reversed outro
-- entry at both venues, and, read through PhaseRule.step on the real venues' built orders (CoordPatternSites), how many
-- heads, laser beams and LED elements are lit on each of the 8 bars (README "What each fixture does"; the peaks are
-- spec/check.json's beams_max, 12 and 24), the pars' and washes' rise, the REDUCE MOTION form with no flash, strobe or
-- white and each fade at least ReduceFadeBeats, the beam counts within Kit.LaserEngine.Engine.BeamCap and the landing
-- brightness within its cap. PatternSlot.check accepts the pattern. Each check names the
-- failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_pattern_runway.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check and the totals; it
-- exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local LaserCoordFigures = require("../../client/Show/Laser/LaserCoordFigures")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternChecks = require("./PatternChecks")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PhaseRule = require("../../client/Show/Coord/PhaseRule")
local Runway = require("../../client/Show/Coord/Patterns/Runway")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type LayerPlan = CoordTypes.LayerPlan

local LAYER = CoordNames.Layer
local ROUNDING = 1e-9
local BARS = 8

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

local function near(a: number, b: number, tolerance: number?): boolean
	return math.abs(a - b) <= (tolerance or ROUNDING)
end

local values = PatternValues.fromKit(Kit)
local pattern = Runway.build(values)
local sites = CoordPatternSites.build(Kit, Plan)
local ECLIPSE = values.eclipse
local STADIUM = values.hanmadang
local BEAM_CAP: { [string]: number } = Kit.LaserEngine.Engine.BeamCap
local bar = values.barBeats

local function plansOf(venue: string, reduced: boolean, layer: string): { LayerPlan }
	local venuePlan = pattern.entries[1].venues[venue]
	local out: { LayerPlan } = {}
	local stages: { CoordTypes.Stage } = if reduced then venuePlan.reduced else venuePlan.stages
	for _, stage in stages do
		for _, plan in stage.plans do
			if plan.layer == layer then
				table.insert(out, plan)
			end
		end
	end
	return out
end

-- the fixtures of a plan's layer lit on the 1-based bar, each counted by its figure's beams where perBeam is given
local function litAt(
	plan: LayerPlan,
	orders: CoordTypes.Orders,
	barNumber: number,
	perGroup: ((number) -> number)?
): number
	local own = FixtureOrders.groupsOf(orders, plan.order :: string, plan.layer)
	local grid = plan.grid :: CoordTypes.Grid
	local steps = grid.lapBeats / grid.stepBeats
	local count = 0
	local groups = plan.groups
	local ranks = plan.rankSteps :: { number }
	for i = 1, if groups ~= nil then #groups else #own do
		local n = if groups ~= nil then groups[i] else i
		local place = ranks[i] / steps
		-- a beat inside the bar, off its line
		local fires = PhaseRule.step(grid, place, (barNumber - 1) * bar + bar / 2)
		if fires then
			count += if perGroup ~= nil then perGroup(n) else #own[n]
		end
	end
	return count
end

-- the ids of a plan's layer lit on the 1-based bar, sorted
local function litIds(plan: LayerPlan, orders: CoordTypes.Orders, barNumber: number): { string }
	local own = FixtureOrders.groupsOf(orders, plan.order :: string, plan.layer)
	local grid = plan.grid :: CoordTypes.Grid
	local steps = grid.lapBeats / grid.stepBeats
	local ranks = plan.rankSteps :: { number }
	local groups = plan.groups
	local out: { string } = {}
	for i = 1, if groups ~= nil then #groups else #own do
		local n = if groups ~= nil then groups[i] else i
		if PhaseRule.step(grid, ranks[i] / steps, (barNumber - 1) * bar + bar / 2) then
			for _, ref in own[n] do
				table.insert(out, ref.id)
			end
		end
	end
	table.sort(out)
	return out
end

local function joined(ids: { string }): string
	return table.concat(ids, ",")
end

local function litBars(plans: { LayerPlan }, orders: CoordTypes.Orders, perGroup: ((number) -> number)?): { number }
	local out: { number } = {}
	for b = 1, BARS do
		local total = 0
		for _, plan in plans do
			total += litAt(plan, orders, b, perGroup)
		end
		out[b] = total
	end
	return out
end

local function same(a: { number }?, b: { number }?): boolean
	if a == nil or b == nil then
		return a == b
	end
	if #a ~= #b then
		return false
	end
	for i, v in a do
		if v ~= b[i] then
			return false
		end
	end
	return true
end

-- the pattern -----------------------------------------------------------------------------------------------------

check(
	pattern.name == "runway"
		and #pattern.entries == 2
		and pattern.entries[1].section == CoordNames.Section.Intro
		and pattern.entries[1].reversed == nil
		and pattern.entries[2].section == CoordNames.Section.Outro
		and pattern.entries[2].reversed == true
		and pattern.entries[1].parity == nil
		and pattern.entries[2].venues == pattern.entries[1].venues,
	"RUNWAY is the intro forward and the outro reversed over the same plans (bar for bar backwards)"
)
check(pattern.variants == nil, "RUNWAY has no variants (the spec gives none)")
check(
	pattern.landing.base == values.landing.Brightness
		and pattern.landing.hot == pattern.landing.base
		and pattern.landing.base <= values.landing.BrightnessMax,
	"the landing light is steady at the pattern's brightness within the Kit cap (a brighter pool blows faces out)"
)
do
	local outcome = PatternSlot.check(pattern, Kit.ShowCoord.Grid.ReduceFadeBeats)
	check(outcome.ok, "PatternSlot.check accepts RUNWAY (every name, At, grid and level in range)")
end
do
	local led = true
	for _, venue in { ECLIPSE, STADIUM } do
		local venuePlan = pattern.entries[1].venues[venue]
		led = led and #venuePlan.stages == 1 and #venuePlan.reduced == 1 and venuePlan.stages[1].lead[1] == LAYER.Heads
		for _, stage in venuePlan.stages do
			for _, plan in stage.plans do
				local grid = plan.grid
				if grid ~= nil then
					led = led
						and grid.latch == true
						and grid.once == true
						and near(grid.stepBeats, bar)
						and near(grid.lapBeats, values.phraseBeats)
				end
			end
		end
	end
	check(
		led,
		"each venue has one stage the heads lead; every plan steps a bar, laps a phrase once and holds what it lit"
	)
end

-- ECLIPSE: what is lit on each bar --------------------------------------------------------------------------------------

do
	local orders = sites.eclipse
	local heads = plansOf(ECLIPSE, false, LAYER.Heads)
	check(
		same(litBars(heads, orders), { 3, 5, 9, 12, 12, 12, 12, 12 }),
		"ECLIPSE heads light by rows, 3, 2, 4 and 3 heads on bars 1 to 4, and hold (a row on the wrong bar breaks the order)"
	)
	check(
		heads[1].levels.hot == 0.7
			and heads[1].colours.base == "hero"
			and heads[1].heads ~= nil
			and (heads[1].heads :: CoordTypes.HeadPlan).looks[1] == CoordNames.HeadLook.Columns,
		"ECLIPSE heads are COLUMNS in the first colour at 0.7"
	)
	local lasers = plansOf(ECLIPSE, false, LAYER.Lasers)
	-- each sheet laser's lit beam in the figure (the plan lights its beam 1), counted on ECLIPSE's built layout
	local eclipseLayout = CoordPatternSites.venues(Kit, Plan).eclipse.layout
	local sheetGroups = FixtureOrders.groupsOf(orders, lasers[1].order :: string, LAYER.Lasers)
	local beams = litBars(lasers, orders, function(n: number): number
		local total = 0
		for _, ref in sheetGroups[n] do
			total += math.min(
				1,
				LaserCoordFigures.perLaser(lasers[1].look :: LaserNames.Shape, eclipseLayout, ref.index)
			)
		end
		return total
	end)
	check(
		same(beams, { 0, 0, 0, 0, 2, 4, 6, 12 }),
		"ECLIPSE lasers: dark for bars 1 to 4, then Booth2 and 3, Booth1 and 4, the Stacks, and every laser's second beam on bar 8 (12 beams)"
	)
	local peak = 0
	for _, n in beams do
		peak = math.max(peak, n)
	end
	check(
		peak == 12 and peak <= BEAM_CAP[ECLIPSE],
		"ECLIPSE peaks at 12 beams of the cap (spec/check.json beams_max 12)"
	)
	check(
		same(lasers[1].beams, { 1 })
			and same(lasers[2].beams, { 2 })
			and lasers[1].look == CoordNames.LaserLook.RunwaySheet,
		"the first plan lights each laser's beam 1 and the second its beam 2, of the RunwaySheet figure"
	)
	local sheetIds = joined(litIds(lasers[1], orders, 4))
		.. "|"
		.. joined(litIds(lasers[1], orders, 5))
		.. "|"
		.. joined(litIds(lasers[1], orders, 6))
		.. "|"
		.. joined(litIds(lasers[1], orders, 7))
	check(
		sheetIds == "|Booth2,Booth3|Booth1,Booth2,Booth3,Booth4|Booth1,Booth2,Booth3,Booth4,Stacks1,Stacks2",
		"ECLIPSE beam 1 opens Booth2 and Booth3 on bar 5, Booth1 and Booth4 on 6, Stacks1 and Stacks2 on 7"
	)
	check(
		joined(litIds(lasers[2], orders, 7)) == "" and #litIds(lasers[2], orders, 8) == 6,
		"every one of the six lasers adds its second beam on bar 8, and none before"
	)
	local led = plansOf(ECLIPSE, false, LAYER.Led)
	local ledIds: { string } = {}
	for b = 1, BARS do
		ledIds[b] = joined(litIds(led[1], orders, b))
	end
	check(
		ledIds[1] == "dj,haloE"
			and ledIds[2] == "dj,haloE,haloN,haloS"
			and ledIds[3] == "dj,haloE,haloN,haloS,inner"
			and ledIds[4] == "dj,haloE,haloN,haloS,haloW,inner"
			and ledIds[5] == "dj,haloE,haloN,haloS,haloW,inner,wall"
			and ledIds[7] == ledIds[5]
			and ledIds[8] == "corona,dj,haloE,haloN,haloS,haloW,inner,wall",
		"ECLIPSE LED elements by name: dj and haloE, then haloN and haloS, inner, haloW, wall, corona on bar 8"
	)
	check(
		same(litBars(led, orders), { 2, 4, 5, 6, 7, 7, 7, 8 }),
		"ECLIPSE LED: DJ light and east arc on bar 1, north and south arcs on 2, inner on 3, west on 4, wall on 5, corona on 8"
	)
	check(near(led[1].levels.hot :: number, 0.49), "ECLIPSE LED lights at 0.49 (spec/patterns.py: 0.7 x 0.7)")
	local pars = plansOf(ECLIPSE, false, LAYER.Wash)
	local front, back = pars[1], pars[2]
	check(
		#pars == 2
			and front.start == nil
			and back.start ~= nil
			and near((back.start :: CoordTypes.At).beats, 4 * bar)
			and front.levels.risePerBar == 0.15
			and near(front.levels.hot :: number, 0.6),
		"the front pars rise 0.15 a bar from bar 1 to 0.6, the back pars from bar 5"
	)
	local rowSizes: { string } = {}
	for _, p in pars do
		local own = FixtureOrders.groupsOf(orders, p.order :: string, p.layer)
		table.insert(rowSizes, tostring(#own[(p.groups :: { number })[1]]))
	end
	check(table.concat(rowSizes, ",") == "2,2", "the pars' two row groups are the front pair and the back pair")
	local strobes = plansOf(ECLIPSE, false, LAYER.Strobes)
	check(#strobes == 1 and strobes[1].role == CoordNames.Role.Dark, "ECLIPSE strobes are dark")
	check(#plansOf(ECLIPSE, false, LAYER.Lasers) == 2, "the ECLIPSE Walls are in no plan: they stay dark")
end

-- the stadium: what is lit on each bar -----------------------------------------------------------------------------------

do
	local orders = sites.stadium
	local heads = plansOf(STADIUM, false, LAYER.Heads)
	local rings: { number } = {}
	for _, group in FixtureOrders.groupsOf(orders, heads[1].order :: string, LAYER.Heads) do
		table.insert(rings, #group)
	end
	local lit = litBars(heads, orders)
	check(
		#rings == 4 and lit[1] == rings[1] and lit[2] == rings[1] + rings[2] and lit[4] == 72 and lit[8] == 72,
		"stadium heads light by rings (r 89, 115, 139, the pylons), one a bar, all 72 by bar 4"
	)
	check(
		(heads[1].heads :: CoordTypes.HeadPlan).looks[1] == CoordNames.HeadLook.Rings and heads[1].levels.hot == 0.7,
		"stadium heads are RINGS in the first colour at 0.7"
	)
	local deck = plansOf(STADIUM, false, LAYER.Lasers)
	-- each deck laser's beams in the DECK FAN WIDE figure, counted on the stadium's built layout
	local stadiumVenue = CoordPatternSites.venues(Kit, Plan).stadium
	local deckGroups = FixtureOrders.groupsOf(orders, deck[1].order :: string, LAYER.Lasers)
	local beams = litBars(deck, orders, function(n: number): number
		local total = 0
		for _, ref in deckGroups[n] do
			total += LaserCoordFigures.perLaser(CoordNames.LaserLook.DeckFanWide, stadiumVenue.layout, ref.index)
		end
		return total
	end)
	check(
		same(beams, { 0, 0, 0, 0, 6, 12, 18, 24 }),
		"stadium deck lasers open in mirrored pairs from the stage front on bars 5 to 8, 3 beams each (24 beams)"
	)
	check(
		beams[8] <= BEAM_CAP[STADIUM] and deck[1].look == CoordNames.LaserLook.DeckFanWide,
		"the stadium's " .. beams[8] .. " beams are within the venue's cap"
	)
	-- the deck lasers (the stadium's inner ring, r under the head ring's) by their azimuth, lit on each bar
	local centre = CoordPatternSites.venues(Kit, Plan).stadium.sites.planAnchors.centre
	local azimuthOf: { [string]: number } = {}
	for _, site in CoordPatternSites.venues(Kit, Plan).stadium.sites.sites do
		if site.ref.layer == LAYER.Lasers and site.azimuth ~= nil then
			local r = math.sqrt((site.position.x - centre.x) ^ 2 + (site.position.y - centre.y) ^ 2)
			if r < Kit.ShowCoord.Orders[STADIUM].RingEdges[1] then
				azimuthOf[site.ref.id] = site.azimuth
			end
		end
	end
	local azimuthsByBar: { string } = {}
	for b = 5, 8 do
		local azimuths: { number } = {}
		for _, id in litIds(deck[1], orders, b) do
			if azimuthOf[id] ~= nil then
				table.insert(azimuths, azimuthOf[id])
			end
		end
		table.sort(azimuths)
		local names: { string } = {}
		for _, a in azimuths do
			table.insert(names, tostring(a))
		end
		azimuthsByBar[b - 4] = joined(names)
	end
	check(
		azimuthsByBar[1] == "144,216"
			and azimuthsByBar[2] == "108,144,216,252"
			and azimuthsByBar[3] == "72,108,144,216,252,288"
			and azimuthsByBar[4] == "36,72,108,144,216,252,288,324",
		"stadium deck lasers open by their bearings: 144 and 216 (the pair at the stage front) on bar 5, then 108 and 252, 72 and 288, 36 and 324"
	)
	local blocks = FixtureOrders.groupsOf(orders, deck[1].order :: string, LAYER.Lasers)
	check(#blocks == 8, "the stadium lasers have eight blocks, so the deck's eight lasers go a block each")
	local led = plansOf(STADIUM, false, LAYER.Led)
	local ledGroups = FixtureOrders.groupsOf(orders, led[1].order :: string, LAYER.Led)
	local ledLit = litBars(led, orders)
	check(
		#ledGroups == 5 and ledLit[1] == #ledGroups[1] + #ledGroups[2] and ledLit[4] == 30,
		"stadium LED rings light r 53 and 68 on bar 1, r 98 on 2, r 122 on 3, r 146 on 4 (all 30 strips)"
	)
	check(
		#plansOf(STADIUM, false, LAYER.LedBars) == 1
			and plansOf(STADIUM, false, LAYER.LedBars)[1].role == CoordNames.Role.Dark,
		"the stadium's LED bars (its strobes) are dark"
	)
	local washes = plansOf(STADIUM, false, LAYER.Wash)
	local halves = FixtureOrders.groupsOf(orders, washes[1].order :: string, LAYER.Wash)
	check(
		#washes == 2
			and #halves == 2
			and #halves[1] == 13
			and washes[2].start ~= nil
			and near((washes[2].start :: CoordTypes.At).beats, 4 * bar),
		"the stadium washes rise by half: the front blocks over bars 1 to 4, the back over bars 5 to 8"
	)
end

-- REDUCE MOTION ----------------------------------------------------------------------------------------------------------

do
	for _, venue in { ECLIPSE, STADIUM } do
		local flaws = CoordPatternSites.reducedFlaws(pattern.entries[1].venues[venue].reduced, values.reduceFadeBeats)
		check(
			#flaws == 0,
			"REDUCE MOTION has no flash, strobe or white at " .. venue .. " " .. table.concat(flaws, ", ")
		)
		local normal = pattern.entries[1].venues[venue].stages[1]
		local reduced = pattern.entries[1].venues[venue].reduced[1]
		-- each normal plan's rows, pairs and rings, each on its bar, are one reduced plan of the same layer, order, look and
		-- beams: its group, starting on its own bar (none: bar 1), as REDUCE MOTION fires on no grid
		local counts = true
		for _, plan in normal.plans do
			local steps = plan.rankSteps
			if steps == nil then
				continue
			end
			for k, step in steps do
				local group = if plan.groups ~= nil then plan.groups[k] else k
				local found = false
				for _, r in reduced.plans do
					local rStart = if r.start ~= nil then r.start.beats else 0
					found = found
						or (
							r.layer == plan.layer
							and r.look == plan.look
							and r.order == plan.order
							and r.grid == nil
							and r.groups ~= nil
							and #r.groups == 1
							and r.groups[1] == group
							and same(r.beams, plan.beams)
							and near(rStart, step * bar)
						)
				end
				counts = counts and found
			end
		end
		check(counts, "REDUCE MOTION is the same order, looks and beams at " .. venue)
	end
	local reducedHeads = plansOf(ECLIPSE, true, LAYER.Heads)[1]
	check(
		reducedHeads.levels.fadeBeats ~= nil and reducedHeads.levels.fadeBeats >= values.reduceFadeBeats,
		"REDUCE MOTION heads fade in over at least ReduceFadeBeats instead of snapping on"
	)
	local reducedPars = plansOf(ECLIPSE, true, LAYER.Wash)[1]
	check(
		reducedPars.levels.rampOver ~= nil and near((reducedPars.levels.rampOver :: CoordTypes.At).beats, 4 * bar),
		"REDUCE MOTION pars rise linearly over the four bars"
	)
	check(
		#CoordPatternSites.reducedFlaws(pattern.entries[1].venues[ECLIPSE].stages, values.reduceFadeBeats) > 0,
		"the flaw check sees the normal form's snapping rows (the check can fail)"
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
	error("coord_pattern_runway: " .. failed .. " failed")
end
