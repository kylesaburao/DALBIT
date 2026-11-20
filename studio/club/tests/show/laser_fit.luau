--!strict
-- Offline tests for the laser engine's fitting rule (studio/club/client/Show/Laser/LaserFit.luau, brief 51 items 17 and
-- 22, brief 55 item 18) on every case of the shapes fixture (studio/club/tests/show/fixtures/lasershapes.luau: the real
-- stadium plan's lasers, the rig fixture's sets and ECLIPSE's tuples). Each check names the failure it catches: a thinned
-- set over its count or not the most units that fit; a mirrored pair split; units taken unevenly round the venue; a
-- whole-core shape thinned; a pool holding lasers outside its groups; within keeping a laser outside its pool. On the
-- live input (LaserVenueInput.eclipse over the real Plan and Kit, LaserVenueInput.stadium over the real SeoulShowPlan,
-- each venue's first track with a thinned venue-wide stretch), thinned lasers take turns (brief 55 item 33): over a
-- track's thinned venue-wide stretches of one energy step, kept size and candidates (the live lasers that can light the
-- shape: LaserVenueShapes.canLight at the venue level, as LaserPlan.rig leaves the others out, so the halo's turns run
-- over the stadium without its Centre deck), each of the candidates' units (LaserFit.units) is kept in a number of
-- stretches within one of every other's. The failure it catches: thinning that keeps the same units in every stretch
-- (seen on ECLIPSE, where Stacks1/2, Walls4 and Walls6 lit every thinned shape and Walls2 and Walls5 rarely lit). Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_fit.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local EnergyStep = require("../../client/Show/Laser/EnergyStep")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserFit = require("../../client/Show/Laser/LaserFit")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local LaserVenueShapes = require("../../client/Show/Laser/LaserVenueShapes")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Shapes = require("./fixtures/lasershapes")
local TrackData = require("../../client/Show/TrackData")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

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

local LEVEL = LaserNames.Level
-- the first roof shape in the venue level's order, and a shape that isn't one
local ROOF: string = LaserNames.Shape.Sunburst
for _, shape in LaserVenueShapes.Shapes do
	if LaserFit.whole(LEVEL.Venue, shape) then
		ROOF = shape
		break
	end
end
local NOT_ROOF: string = LaserNames.Shape.Star

for _, case in Shapes.cases(Kit, Plan, function() end) do
	local layout = case.build()
	local all = layout.order
	local units = LaserFit.units(layout, all)
	-- every laser in one unit, a pair's two together
	local seen, paired = 0, true
	for _, unit in units do
		seen += #unit
		if #unit == 2 then
			paired = paired and layout.partner[unit[1]] == unit[2]
		end
	end
	check(seen == #all and paired, `{case.name}: units hold every laser once, a mirrored pair together`)

	-- thin: at most count, the most units that fit, evenly round (the header's rule), pairs whole
	local thinOk = true
	for count = 1, #all do
		local out = LaserFit.thin(layout, all, count)
		local inOut: { [number]: boolean } = {}
		for _, i in out do
			inOut[i] = true
		end
		local whole = true
		for _, unit in units do
			local n = 0
			for _, i in unit do
				n += if inOut[i] then 1 else 0
			end
			whole = whole and (n == 0 or n == #unit)
		end
		local more = LaserFit.thin(layout, all, count + 1)
		thinOk = thinOk and #out <= count and whole and #more >= #out
	end
	check(thinOk, `{case.name}: thin keeps within its count, never splits a pair and grows with the count`)
	local half = LaserFit.thin(layout, all, #all // 2)
	local n = #LaserFit.units(layout, half)
	local even = true
	for u = 1, n do
		local want = units[math.floor((u - 1) * #units / n) + 1]
		even = even and table.find(half, want[1]) ~= nil
	end
	check(even, `{case.name}: thin takes its units evenly round the venue`)

	-- fit: a whole-core shape all or none, any other thinned
	local core = layout.core
	check(
		LaserFit.whole(LEVEL.Venue, ROOF)
			and not LaserFit.whole(LEVEL.Venue, NOT_ROOF)
			and #LaserFit.fit(layout, LEVEL.Venue, ROOF, core, #core) == #core
			and #LaserFit.fit(layout, LEVEL.Venue, ROOF, core, #core - 1) == 0
			and #LaserFit.fit(layout, LEVEL.Venue, NOT_ROOF, all, #all - 1) <= #all - 1,
		`{case.name}: fit takes a roof shape's whole core or none, any other shape thinned`
	)

	-- pools: one group's lasers alone, and within keeps only the pool's (a roof shape's all)
	local poolOk = true
	for g = 1, #layout.groupOrder do
		local pool = LaserFit.groupsFrom(layout, g, 1)
		local group = layout.groups[layout.groupOrder[g]]
		local size = 0
		for _ in pool do
			size += 1
		end
		local found: LaserDraw.Members =
			{ level = LEVEL.Group, shape = LaserNames.Shape.Sheet, members = all, perEmitter = 1 }
		local inside = LaserFit.within(found, pool)
		local roof: LaserDraw.Members = { level = LEVEL.Venue, shape = ROOF, members = core, perEmitter = 1 }
		poolOk = poolOk and size == #group and #inside == #group and #LaserFit.within(roof, pool) == #core
	end
	check(poolOk, `{case.name}: a pool is its groups' lasers, and within keeps them alone (a roof shape's whole core)`)
end

-- a Kit.ShowVenues entry's fields read here
type KitVenue = { Id: string, Lists: { Club: string, Hard: string } }

-- the venue's tracks with analysis, each once, in list order
local function tracksOf(venue: KitVenue): { string }
	local keys, seen = {}, {}
	for _, list in { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] } do
		for _, key in list do
			if TrackData[key] ~= nil and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	return keys
end

-- the energy steps whose heroes are thinned from a pool of neighbour groups, not the whole venue
local POOLED: { [string]: boolean } = { [EnergyStep.Step.Groove] = true, [EnergyStep.Step.Build] = true }

-- one thinning problem's tally: its candidates' units, each laser's unit, how many stretches keep each unit and the run
-- it last counted
type Tally = { label: string, unitOf: { [number]: number }, counts: { number }, lastRun: number }

-- a shape's candidates: the live lasers in azimuth order that can light it (LaserVenueShapes.canLight at the venue
-- level, as LaserPlan.rig leaves the others out of its members)
local function candidatesOf(layout: LaserField.Layout, level: string, shape: string): { number }
	local out: { number } = {}
	for _, i in layout.order do
		if level ~= LEVEL.Venue or LaserVenueShapes.canLight(shape :: LaserNames.Shape, layout, i) then
			table.insert(out, i)
		end
	end
	return out
end

local function tallyOf(layout: LaserField.Layout, label: string, candidates: { number }): Tally
	local units = LaserFit.units(layout, candidates)
	local unitOf: { [number]: number } = {}
	for u, unit in units do
		for _, i in unit do
			unitOf[i] = u
		end
	end
	return { label = label, unitOf = unitOf, counts = table.create(#units, 0), lastRun = 0 }
end

-- per energy step, kept size and candidates, how many of the track's thinned venue-wide stretches (a hero over every
-- laser that can light it, no pool and no accent) keep each of the candidates' units (a stretch: within a run of steps
-- drawing one hero and accent shape, each tally's first step, counted once; LaserFit holds one set per thinning
-- problem a run)
local function keptCounts(layout: LaserField.Layout, engine: LaserEngine.Engine): { [string]: Tally }
	local out: { [string]: Tally } = {}
	local lastRun, runs = "", 0
	for _, step in engine.steps do
		local hero, accent = step.hero, step.accent
		local run = `{if hero ~= nil then hero.shape else ""}|{if accent ~= nil then accent.shape else ""}`
		if run ~= lastRun then
			runs += 1
		end
		lastRun = run
		if
			hero == nil
			or accent ~= nil
			or POOLED[EnergyStep.ofPhase(step.phase)]
			or LaserFit.whole(hero.level, hero.shape)
		then
			continue
		end
		local candidates = candidatesOf(layout, hero.level, hero.shape)
		if #hero.members > 0 and #hero.members < #candidates then
			local key = `{EnergyStep.ofPhase(step.phase)} kept {#hero.members} of {table.concat(candidates, ",")}`
			local tally = out[key]
			if tally == nil then
				local label = `{EnergyStep.ofPhase(step.phase)} kept {#hero.members} of {#candidates} candidates`
				tally = tallyOf(layout, label, candidates)
				out[key] = tally
			end
			if tally.lastRun == runs then
				continue
			end
			tally.lastRun = runs
			local kept: { [number]: boolean } = {}
			for _, i in hero.members do
				kept[tally.unitOf[i]] = true
			end
			for u in kept do
				tally.counts[u] += 1
			end
		end
	end
	return out
end

local function turnsOn(label: string, input: LaserEngine.RigInput, venue: KitVenue)
	local made = LaserEngine.rig(input)
	assert(made.ok, "laser_fit: the engine declines " .. label)
	local rig = made.value
	local even, groups = true, 0
	for _, key in tracksOf(venue) do
		-- the first track with a thinned venue-wide stretch is the sample (one track keeps the suite in its budget, and a
		-- fixed first track may have none)
		if groups > 0 then
			break
		end
		local compileInput = LaserVenueInput.track(rig, TrackData[key], Kit)
		assert(compileInput ~= nil, "laser_fit: no beat map for " .. key)
		local outcome = LaserEngine.compile(compileInput)
		assert(outcome.ok, "laser_fit: the engine refuses " .. key)
		for _, tally in keptCounts(rig.layout, outcome.value) do
			groups += 1
			local low, high = math.huge, -math.huge
			for _, n in tally.counts do
				low, high = math.min(low, n), math.max(high, n)
			end
			even = even and high - low <= 1
			print(`INFO {label} {key} {tally.label}: stretches per unit {table.concat(tally.counts, " ")}`)
		end
	end
	check(
		groups > 0 and even,
		`{label}: over each track's thinned venue-wide stretches of one energy step, size and candidates, every candidate unit is kept within one of the others`
	)
end

local quiet = function() end
local eInput = LaserVenueInput.eclipse(Plan, Kit, Kit.ShowVenues.eclipse.Id, quiet)
assert(eInput ~= nil, "laser_fit: ECLIPSE's plan has no laser anchors")
turnsOn("ECLIPSE", eInput, Kit.ShowVenues.eclipse)
turnsOn(
	"stadium",
	LaserVenueInput.stadium(SeoulShowPlan, Kit, Kit.ShowVenues.hanmadang.Id, quiet),
	Kit.ShowVenues.hanmadang
)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
