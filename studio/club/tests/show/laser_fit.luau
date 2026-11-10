--!strict
-- Offline tests for the laser engine's fitting rule (studio/club/client/Show/Laser/LaserFit.luau, brief 51 items 17 and
-- 22, brief 55 item 18) on every case of the shapes fixture (studio/club/tests/show/fixtures/lasershapes.luau: the real
-- stadium plan's lasers, the rig fixture's sets and ECLIPSE's tuples). Each check names the failure it catches: a thinned
-- set over its count or not the most units that fit; a mirrored pair split; units taken unevenly round the venue; a
-- whole-core shape thinned; a pool holding lasers outside its groups; within keeping a laser outside its pool. Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_fit.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserFit = require("../../client/Show/Laser/LaserFit")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserVenueShapes = require("../../client/Show/Laser/LaserVenueShapes")
local Shapes = require("./fixtures/lasershapes")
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

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
