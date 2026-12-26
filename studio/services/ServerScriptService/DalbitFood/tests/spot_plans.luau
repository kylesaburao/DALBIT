--!strict
-- Offline test for SpotPlans (brief 70 item 6, F1-17): where an Open surface's scrap dish and a seat's Stand area go,
-- on plain numbers. The values are the test's own, worked out by hand. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/spot_plans.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SpotPlans = require("../SpotPlans")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: any)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function check(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

-- a 10 by 4 surface centred at (100, 50), its X along world X
local WIDE: SpotPlans.Box = { cx = 100, cz = 50, ax = 1, az = 0, hx = 5, hz = 2 }
-- the same surface turned a quarter: its X along world Z
local TURNED: SpotPlans.Box = { cx = 100, cz = 50, ax = 0, az = 1, hx = 5, hz = 2 }

test("the VIP dish sits across the service axis on turned tops, or stays off a full top", function()
	local marker = { x = 100, z = 53 }
	local side = assert(SpotPlans.flank(TURNED, marker, 0.5, 3))
	near(side.x, 98.5, "sideways to the edge")
	near(side.z, 50, "not toward the tray")
	check(SpotPlans.flank(TURNED, marker, 0.5, 4) == nil, "no room beside the tower")
end)

-- ---------------------------------------------------------------- dish
test("dish: the surface's centre with no anchor, or an anchor clear of it", function()
	local at = SpotPlans.dish(WIDE, nil, 0.5, 1)
	check(at ~= nil, "a spot")
	near((at :: SpotPlans.Point).x, 100, "x")
	near((at :: SpotPlans.Point).z, 50, "z")
	local clearOf = SpotPlans.dish(WIDE, { x = 103, z = 50 }, 0.5, 1)
	check(clearOf ~= nil, "a spot")
	near((clearOf :: SpotPlans.Point).x, 100, "an anchor 3 away leaves the centre")
end)

test("dish: slid along the longer side, away from an anchor within clear of the centre", function()
	-- the anchor 0.4 along +X from the centre, clear 1: the centre slides -X until 1 from the anchor (1.4 from the centre,
	-- along a line through both)
	local at = SpotPlans.dish(WIDE, { x = 100.4, z = 50 }, 0.5, 1)
	check(at ~= nil, "a spot")
	near((at :: SpotPlans.Point).x, 100 - 0.6, "x: 1 from the anchor, on the far side")
	near((at :: SpotPlans.Point).z, 50, "z: along the long side only")
	-- the anchor 0.4 along -X: the other way
	local other = SpotPlans.dish(WIDE, { x = 99.6, z = 50 }, 0.5, 1)
	near((other :: SpotPlans.Point).x, 100 + 0.6, "slid +X")
end)

test("dish: an anchor off the long axis is cleared by the least slide", function()
	-- the anchor 0.6 across (z) from the centre, clear 1: the dish needs 0.8 along X to be 1 from it
	local at = SpotPlans.dish(WIDE, { x = 100, z = 50.6 }, 0.5, 1)
	check(at ~= nil, "a spot")
	near((at :: SpotPlans.Point).x, 100 + 0.8, "slid along +X (a tie goes along +u)")
	near((at :: SpotPlans.Point).z, 50, "z stays on the centre line")
	local d = math.sqrt(((at :: SpotPlans.Point).x - 100) ^ 2 + (50 - 50.6) ^ 2)
	near(d, 1, "exactly clear of the anchor")
end)

test("dish: a turned surface slides along its own longer side", function()
	local at = SpotPlans.dish(TURNED, { x = 100, z = 50.4 }, 0.5, 1)
	check(at ~= nil, "a spot")
	near((at :: SpotPlans.Point).x, 100, "x stays")
	near((at :: SpotPlans.Point).z, 50 - 0.6, "slid along world Z, away from the anchor")
end)

test("dish: none when the slide away from the anchor leaves the surface", function()
	-- a 2.4 by 1.6 surface (long side X, half 1.2): with r 0.5 the dish may move 0.7 from the centre
	local box: SpotPlans.Box = { cx = 0, cz = 0, ax = 1, az = 0, hx = 1.2, hz = 0.8 }
	-- the anchor 0.2 along -X, clear 1: sliding +X needs 0.8, past 0.7
	local none, why = SpotPlans.dish(box, { x = -0.2, z = 0 }, 0.5, 1)
	check(none == nil and type(why) == "string", "no room")
	-- clear 0.8: sliding +X needs 0.6, which fits
	local fits = SpotPlans.dish(box, { x = -0.2, z = 0 }, 0.5, 0.8)
	near((fits :: SpotPlans.Point).x, 0.6, "slid 0.6")
end)

test("dish: a surface narrower than the dish, or a point, gets none", function()
	local thin: SpotPlans.Box = { cx = 0, cz = 0, ax = 1, az = 0, hx = 5, hz = 0.3 }
	local at, why = SpotPlans.dish(thin, nil, 0.5, 1)
	check(at == nil and type(why) == "string", "too narrow")
	local point: SpotPlans.Box = { cx = 0, cz = 0, ax = 1, az = 0, hx = 0, hz = 0 }
	check(SpotPlans.dish(point, nil, 0.5, 1) == nil, "a point")
end)

-- ---------------------------------------------------------------- stand
test("stand: the part of the surface within reach of a seat past one long edge", function()
	-- the seat 1 past the near edge (z = 52 + 1) at x 98, reach 3: along X 95 to 101, across z from 50 (the edge less
	-- nothing: seat 53 less reach 3 = 50) to 52, the surface's far edge
	local area = SpotPlans.stand(WIDE, { x = 98, z = 53 }, 3)
	check(area ~= nil, "an area")
	local a = area :: SpotPlans.Area
	near(a.w, 6, "width: seat x +- 3")
	near(a.d, 2, "depth: from 50 to the edge at 52")
	near(a.x, 98, "centre x")
	near(a.z, 51, "centre z")
end)

test("stand: clipped to the surface along its length", function()
	-- the seat at the right end (x 105): reach 3 covers 102 to 108, the surface ends at 105
	local area = SpotPlans.stand(WIDE, { x = 105, z = 53 }, 3) :: SpotPlans.Area
	near(area.w, 3, "width: 102 to 105")
	near(area.x, 103.5, "centre x")
end)

test("stand: a seat further than reach past the surface has none", function()
	check(SpotPlans.stand(WIDE, { x = 100, z = 56 }, 3) == nil, "4 past the edge, reach 3")
	check(SpotPlans.stand(WIDE, { x = 110, z = 50 }, 3) == nil, "5 past the end, reach 3")
	local point: SpotPlans.Box = { cx = 0, cz = 0, ax = 1, az = 0, hx = 0, hz = 0 }
	check(SpotPlans.stand(point, { x = 0, z = 0 }, 3) == nil, "a point has no area")
end)

test("stand: on a turned surface the area is turned with it", function()
	-- TURNED's X runs along world Z (half 5) and its Z along world -X (half 2); the seat at x 97, z 52 stands 2 along its
	-- X from the centre and 3 across
	local area = SpotPlans.stand(TURNED, { x = 97, z = 52 }, 3) :: SpotPlans.Area
	-- along its X: 2 +- 3, clipped to -5..5, so -1 to 5: 6 wide, centred 2 along (world z 52)
	near(area.w, 6, "width along world Z")
	near(area.z, 52, "centre z")
	-- across: 3 +- 3 clipped to -2..2, so 0 to 2: 2 deep, centred 1 across (world x 99)
	near(area.d, 2, "depth along world X")
	near(area.x, 99, "centre x")
end)

-- ---------------------------------------------------------------- nearestStand
-- two 6 by 1 ledges along world X, 4 and 3.5 high, at z 60 and z 56, centred on x 100
local FAR: SpotPlans.Surface = { box = { cx = 100, cz = 60, ax = 1, az = 0, hx = 3, hz = 0.5 }, top = 4 }
local NEAR: SpotPlans.Surface = { box = { cx = 100, cz = 56, ax = 1, az = 0, hx = 3, hz = 0.5 }, top = 3.5 }

test("nearestStand: the surface nearest the seat by edge gap, with its area", function()
	-- a seat at (101, 53): NEAR's edge is 2.5 off (55.5), FAR's 6.5 (reach 3 reaches NEAR only)
	local surface, area = SpotPlans.nearestStand({ FAR, NEAR }, { x = 101, z = 53 }, 3)
	check(surface == NEAR, "the near ledge, whichever order they are listed in")
	local on = area :: SpotPlans.Area
	near(on.w, 5, "its width: 98..104 clipped to the ledge's 97..103")
	near(on.x, 100.5, "centre x")
	near(on.d, 0.5, "depth: the seat's reach 50..56 clipped to the ledge's 55.5..56.5")
	near(on.z, 55.75, "centre z")
end)

test("nearestStand: of two within reach the smaller gap wins; none within reach is nil", function()
	local surface = SpotPlans.nearestStand({ FAR, NEAR }, { x = 100, z = 57.5 }, 3)
	check(surface == NEAR, "NEAR is 1 off, FAR 2 off")
	check(SpotPlans.nearestStand({ FAR, NEAR }, { x = 100, z = 80 }, 3) == nil, "20 past both")
	check(SpotPlans.nearestStand({}, { x = 100, z = 58 }, 3) == nil, "no ledges")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
