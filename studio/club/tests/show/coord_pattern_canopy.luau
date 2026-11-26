--!strict
-- Offline tests for the CANOPY pattern's data (brief 85 item 13, studio/club/client/Show/Coord/Patterns/Canopy.luau):
-- the pattern is the spec's (docs/detail-notes/85-coordinated-firing/canopy/README.md): the calm and rest entries at both
-- venues, the 32-step table's spot values (README "The step table"), each group's lag, the strobes' off-beat chase read
-- through PhaseRule.step, the plans' groups against the built orders of the real venues (CoordPatternSites), the
-- REDUCE MOTION form with no flash, strobe or white, the beam counts within Kit.LaserEngine.Engine.BeamCap and the landing
-- brightness within its cap. PatternSlot.check accepts the pattern. Each check names the
-- failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_pattern_canopy.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check and the totals; it
-- exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local Canopy = require("../../client/Show/Coord/Patterns/Canopy")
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
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type LayerPlan = CoordTypes.LayerPlan

local LAYER = CoordNames.Layer
local LOOK_SHEET: LaserNames.Shape = CoordNames.LaserLook.CanopySheet
local LOOK_TENT: LaserNames.Shape = CoordNames.LaserLook.CanopyTent
local ORDER = CoordNames.Order
local ROUNDING = 1e-9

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
local pattern = Canopy.build(values)
local sites = CoordPatternSites.build(Kit, Plan)
local ECLIPSE = values.eclipse
local STADIUM = values.hanmadang
local BEAM_CAP: { [string]: number } = Kit.LaserEngine.Engine.BeamCap

local function planOf(venue: string, reduced: boolean, layer: string, pick: (LayerPlan) -> boolean): LayerPlan
	local venuePlan = pattern.entries[1].venues[venue]
	local stages: { CoordTypes.Stage } = if reduced then venuePlan.reduced else venuePlan.stages
	for _, stage in stages do
		for _, plan in stage.plans do
			if plan.layer == layer and pick(plan) then
				return plan
			end
		end
	end
	error("no plan for " .. layer)
end

local function any(_: LayerPlan): boolean
	return true
end

-- the ids of one layer's group n of an order
local function idsOf(orders: CoordTypes.Orders, order: string, layer: string, n: number): string
	local ids: { string } = {}
	for _, ref in FixtureOrders.groupsOf(orders, order, layer)[n] do
		table.insert(ids, ref.id)
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

local function idsAt(plan: LayerPlan, orders: CoordTypes.Orders): string
	local out: { string } = {}
	local order = plan.order :: string
	local own = FixtureOrders.groupsOf(orders, order, plan.layer)
	for _, n in plan.groups or table.create(#own, 0) do
		table.insert(out, idsOf(orders, order, plan.layer, n))
	end
	return table.concat(out, ";")
end

-- the pattern -----------------------------------------------------------------------------------------------------

check(
	pattern.name == "canopy"
		and #pattern.entries == 2
		and pattern.entries[1].section == CoordNames.Section.Calm
		and pattern.entries[2].section == CoordNames.Section.Rest
		and pattern.entries[1].reversed == nil
		and pattern.entries[1].parity == nil,
	"CANOPY plays the calm and rest sections, every phrase, forward (a missing section leaves a breakdown with no pattern)"
)
check(pattern.variants == nil, "CANOPY has no variants (the spec gives none; a variant would change a track's look)")
check(
	pattern.landing.base == values.landing.Brightness
		and pattern.landing.hot == pattern.landing.base
		and pattern.landing.base <= values.landing.BrightnessMax,
	"the landing light is steady at the pattern's brightness within the Kit cap (a brighter pool blows faces out)"
)
do
	local outcome = PatternSlot.check(pattern, Kit.ShowCoord.Grid.ReduceFadeBeats)
	check(outcome.ok, "PatternSlot.check accepts CANOPY (every name, At, grid and level in range)")
end
do
	local both = true
	for _, entry in pattern.entries do
		both = both
			and entry.venues[ECLIPSE] ~= nil
			and entry.venues[STADIUM] ~= nil
			and #entry.venues[ECLIPSE].stages == 1
			and #entry.venues[ECLIPSE].reduced == 1
			and entry.venues[ECLIPSE].stages[1].lead[1] == LAYER.Lasers
	end
	check(both, "both venues have one stage led by the lasers and a REDUCE MOTION form")
end

-- the step table (README "The step table"; spot values) -----------------------------------------------------------

do
	local sheet = planOf(ECLIPSE, false, LAYER.Lasers, any)
	local steps = sheet.levels.steps :: { number }
	local hot, base = sheet.levels.hot :: number, sheet.levels.base
	local function level(i: number): number
		return base + (hot - base) * steps[i + 1]
	end
	check(#steps == 32, "the wave table has 32 steps")
	check(
		near(steps[1], 1) and near(steps[5], 0.85) and near(steps[9], 0.5) and near(steps[17], 0),
		"wave values at steps 0, 4, 8 and 16 are 1, 0.85, 0.5 and 0"
	)
	check(
		near(steps[18], steps[16]) and near(steps[32], steps[2]),
		"steps 17 to 31 climb back by the same values (step 32 - k equals step k)"
	)
	check(
		near(level(0), 0.95, 1e-6)
			and near(level(4), 0.845, 1e-6)
			and near(level(8), 0.6, 1e-6)
			and near(level(16), 0.25, 1e-6),
		"levels at steps 0, 4, 8 and 16 are the README's 0.95, 0.845, 0.6 and 0.25"
	)
	local reduced = planOf(ECLIPSE, true, LAYER.Lasers, any)
	local rl, rh = reduced.levels.base, reduced.levels.hot :: number
	check(
		near(rl + (rh - rl) * steps[1], 0.77, 1e-6)
			and near(rl + (rh - rl) * steps[9], 0.6, 1e-6)
			and near(rl + (rh - rl) * steps[17], 0.43, 1e-6),
		"REDUCE MOTION levels at steps 0, 8 and 16 are the README's 0.77, 0.6 and 0.43"
	)
	local maxStep = 0
	for i = 1, #steps do
		maxStep = math.max(maxStep, math.abs(steps[i] - steps[i % #steps + 1]) * (rh - rl))
	end
	check(maxStep <= 0.034 + 1e-6, "REDUCE MOTION levels move at most 0.034 a step (the README's)")
	local far = sheet.lookSteps :: { number }
	check(
		near(values.canopyFar.FarLow + (values.canopyFar.FarHigh - values.canopyFar.FarLow) * far[5], 15.05, 1e-6),
		"the far-end height at step 4 is the README's 15.05 studs"
	)
	local held = reduced.lookSteps :: { number }
	local allHeld = true
	for _, v in held do
		allHeld = allHeld
			and near(
				values.canopyFar.FarLow + (values.canopyFar.FarHigh - values.canopyFar.FarLow) * v,
				values.canopyFar.FarHeld,
				1e-6
			)
	end
	check(allHeld and #held == #steps, "REDUCE MOTION holds every far end at 13 studs")
	local accent = planOf(ECLIPSE, false, LAYER.Wash, any).levels.steps :: { number }
	check(
		near(accent[1], 0) and near(accent[5], 0.15) and near(accent[9], 0.5) and near(accent[17], 1),
		"the pars' share of the second colour at steps 0, 4, 8 and 16 is the README's 0, 0.15, 0.5 and 1"
	)
end

-- the grids and the lags -------------------------------------------------------------------------------------------

do
	local bar = values.barBeats
	local sheet = planOf(ECLIPSE, false, LAYER.Lasers, any)
	local grid = sheet.grid :: CoordTypes.Grid
	check(
		near(grid.stepBeats, values.stepBeats) and near(grid.lapBeats, 2 * bar),
		"the ECLIPSE sheet steps a sixteenth and cycles in 2 bars (a step off the grid breaks the sixteenth lines)"
	)
	local booth = sheet.rankSteps :: { number }
	check(
		#booth == 4 and booth[1] == 0 and booth[2] == 4 and booth[3] == 8 and booth[4] == 12,
		"each Booth group reads the table 4 steps (a beat) behind the group to its south"
	)
	local tent = planOf(STADIUM, false, LAYER.Lasers, any)
	local tentGrid = tent.grid :: CoordTypes.Grid
	check(
		near(tentGrid.stepBeats, 2 * values.stepBeats) and near(tentGrid.lapBeats, 4 * bar),
		"the stadium tent steps an eighth and cycles in 4 bars"
	)
	local rule = tent.rule :: CoordTypes.PhaseRule
	local count = #FixtureOrders.groupsOf(sites.stadium, ORDER.Blocks, LAYER.Lasers)
	local lag: { number } = {}
	for rank = 0, count - 1 do
		lag[rank + 1] = PhaseRule.place(rule, rank, count, 1) * (tentGrid.lapBeats / tentGrid.stepBeats)
	end
	check(
		count == 8 and near(lag[2] - lag[1], 4, 1e-6) and near(lag[8], 28, 1e-6),
		"the eight blocks read 4 eighth steps (2 beats) apart: one full turn of the table"
	)
	local pars = planOf(ECLIPSE, false, LAYER.Wash, any)
	local parGrid = pars.grid :: CoordTypes.Grid
	check(
		near(parGrid.stepBeats, 2 * values.stepBeats)
			and near(parGrid.lapBeats, 4 * bar)
			and (pars.rankSteps :: { number })[2] == 8,
		"the pars step an eighth over 4 bars and the back pair reads 8 steps (a quarter cycle, 4 beats) behind the front"
	)
end

-- the strobes: one low flash on every off-beat -----------------------------------------------------------------------

do
	local outer = planOf(ECLIPSE, false, LAYER.Strobes, function(p: LayerPlan)
		return #(p.groups or {}) == 4
	end)
	local grid = outer.grid :: CoordTypes.Grid
	local steps = grid.lapBeats / grid.stepBeats
	local ok = true
	local rankSteps = outer.rankSteps :: { number }
	for k, rank in rankSteps do
		for beat = 0, values.barBeats * 2 - 1 do
			for _, offset in { 0, 0.25, 0.5, 0.75 } do
				local fires = PhaseRule.step(grid, rank / steps, beat + offset)
				local expected = (beat % values.barBeats == k - 1) and offset == 0.5
				ok = ok and fires == expected
			end
		end
	end
	check(ok, "each outer strobe flashes once a bar, on the off-beat of its own beat, in the order 45, 135, 225, 315")
	check(
		near(outer.levels.hot :: number, 0.35) and near(grid.fireBeats :: number, values.stepBeats / 2),
		"the flash is 0.35 and lasts half a sixteenth (the spec's one tick)"
	)
	check(
		idsAt(outer, sites.eclipse) == "Strobe45;Strobe135;Strobe225;Strobe315",
		"the outer strobes' groups are the four outer strobes in azimuth order (a wrong group would flash an inner strobe)"
	)
	local inner = planOf(ECLIPSE, false, LAYER.Strobes, function(p: LayerPlan)
		return #(p.groups or {}) == 2
	end)
	local innerGrid = inner.grid :: CoordTypes.Grid
	check(
		idsAt(inner, sites.eclipse) == "Strobe90;Strobe270"
			and near(innerGrid.lapBeats, 2 * values.barBeats)
			and select(1, PhaseRule.step(innerGrid, 0, 0))
			and not select(1, PhaseRule.step(innerGrid, 0, values.barBeats)),
		"the two inner strobes flash together on the downbeat of every second bar"
	)
	local blocks = planOf(STADIUM, false, LAYER.LedBars, any)
	local bGrid = blocks.grid :: CoordTypes.Grid
	local count = #FixtureOrders.groupsOf(sites.stadium, ORDER.Blocks, LAYER.LedBars)
	local rule = blocks.rule :: CoordTypes.PhaseRule
	local blockOk = count == 8 and near(bGrid.lapBeats, 8)
	for rank = 0, count - 1 do
		local place = PhaseRule.place(rule, rank, count, 1)
		blockOk = blockOk and PhaseRule.step(bGrid, place, rank + 0.5) and not PhaseRule.step(bGrid, place, rank)
	end
	check(blockOk, "the stadium's LED bars flash one block at a time on the off-beats, a lap every 2 bars")
end

-- the plans' groups against the real orders --------------------------------------------------------------------------

do
	local sheet = planOf(ECLIPSE, false, LAYER.Lasers, any)
	check(
		idsAt(sheet, sites.eclipse) == "Booth1;Booth2;Booth3;Booth4",
		"the sheet's groups in Lanes are Booth1 to Booth4, south to north"
	)
	local pars = planOf(ECLIPSE, false, LAYER.Wash, any)
	check(
		idsAt(pars, sites.eclipse) == "Par292.5,Par67.5;Par112.5,Par247.5",
		"the pars' groups in Rows are the front pair, then the back pair"
	)
	local wall = planOf(ECLIPSE, false, LAYER.Led, function(p: LayerPlan)
		return #(p.groups or {}) == 1
	end)
	local rest = planOf(ECLIPSE, false, LAYER.Led, function(p: LayerPlan)
		return #(p.groups or {}) > 1
	end)
	check(
		idsAt(wall, sites.eclipse) == "wall" and wall.levels.base == 0.4,
		"the LED wall alone holds 0.4 (the Depth group of the wall)"
	)
	check(
		idsAt(rest, sites.eclipse) == "dj;haloE;corona;haloN;haloS;inner;haloW" and rest.levels.base == 0.3,
		"the rest of the LED holds 0.3"
	)
	local washes = planOf(STADIUM, false, LAYER.Wash, any)
	local halves = FixtureOrders.groupsOf(sites.stadium, ORDER.Halves, LAYER.Wash)
	check(
		#halves == 2 and (washes.rankSteps :: { number })[2] == 8,
		"the stadium washes' back half reads 8 steps behind the front half"
	)
	local complete = true
	for _, venuePlan in { pattern.entries[1].venues[ECLIPSE], pattern.entries[1].venues[STADIUM] } do
		for _, stage in venuePlan.stages do
			for _, plan in stage.plans do
				if plan.order ~= nil then
					local orders = if venuePlan == pattern.entries[1].venues[ECLIPSE]
						then sites.eclipse
						else sites.stadium
					local own = #FixtureOrders.groupsOf(orders, plan.order, plan.layer)
					local groups = plan.groups
					if groups ~= nil then
						for _, n in groups do
							complete = complete and n >= 1 and n <= own
						end
					end
					local ranks = plan.rankSteps
					if ranks ~= nil then
						complete = complete and #ranks == (if groups ~= nil then #groups else own)
					end
				end
			end
		end
	end
	check(
		complete,
		"every plan's groups exist in its layer's own groups of the order and its rankSteps match them one for one"
	)
end

-- the limits ----------------------------------------------------------------------------------------------------------

do
	-- the sheet's beams on ECLIPSE and the tent's on the stadium, counted on the built layouts, are within the cap
	local venues = CoordPatternSites.venues(Kit, Plan)
	local sheet = LaserCoordFigures.count(LOOK_SHEET, venues.eclipse.layout, nil)
	local tent = LaserCoordFigures.count(LOOK_TENT, venues.stadium.layout, nil)
	check(
		sheet > 0 and sheet <= BEAM_CAP[ECLIPSE],
		"the ECLIPSE sheet's " .. sheet .. " beams are within the venue's beam cap"
	)
	check(
		tent > 0 and tent <= BEAM_CAP[STADIUM],
		"the stadium tent's " .. tent .. " beams are within the venue's beam cap"
	)
	check(
		planOf(ECLIPSE, false, LAYER.Lasers, any).look == CoordNames.LaserLook.CanopySheet
			and planOf(STADIUM, false, LAYER.Lasers, any).look == CoordNames.LaserLook.CanopyTent
			and planOf(ECLIPSE, true, LAYER.Lasers, any).look == CoordNames.LaserLook.CanopySheet,
		"the sheet and the tent are the figures' CanopySheet and CanopyTent (REDUCE MOTION keeps the sheet's 20 beams)"
	)
end

-- REDUCE MOTION -------------------------------------------------------------------------------------------------------

do
	for _, venue in { ECLIPSE, STADIUM } do
		local reduced = pattern.entries[1].venues[venue].reduced
		local flaws = CoordPatternSites.reducedFlaws(reduced, values.reduceFadeBeats)
		check(
			#flaws == 0,
			"REDUCE MOTION has no flash, strobe or white at " .. venue .. " " .. table.concat(flaws, ", ")
		)
		local colour = planOf(venue, true, LAYER.Wash, any)
		check(
			colour.colours.mixBySteps ~= true and colour.colours.base == "hero",
			"REDUCE MOTION holds the pars and washes in the first colour at " .. venue
		)
	end
	local normal = CoordPatternSites.reducedFlaws(pattern.entries[1].venues[ECLIPSE].stages, values.reduceFadeBeats)
	check(#normal > 0, "the flaw check sees the normal form's strobe fire (the check can fail)")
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
	error("coord_pattern_canopy: " .. failed .. " failed")
end
