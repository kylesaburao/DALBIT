-- Offline tests for table detail near the player (brief 22 items 22 and 25): TableDetail's near and far decision
-- (near, scan; a table judged as one and one judged per entry), its recipe and flair registries and its live registry
-- (track, untrack), and TableItems' pure part (nearestFloor and datumOf; planPoint, planBearing, planDirection, planOf,
-- worldPose and longAxis in a building frame). Run from the repo root (luau_bundle, since TableItems requires DalbitShared.BuildingFrame, a
-- symlink plain luau does not resolve):
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/tabledetail.luau
-- The values are the tests' own (not Kit's), so the expectations don't move when Kit is tuned; they are worked out by
-- hand. Exits with an error when a test fails.
local TableDetail = require("../TableDetail")
local TableItems = require("../TableItems")
local BuildingFrame = require("../../DalbitShared/BuildingFrame")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local CFG = { Radius = 50, Hysteresis = 10 }

local function v(x, y, z)
	return { X = x, Y = y, Z = z }
end

-- ---------------------------------------------------------------- the live registry
test("track and untrack: entryOf and byKey hold the same models, grouped by table key", function()
	local live = TableDetail.live
	local a, b, c = {}, {}, {}
	local ea, eb, ec = {}, {}, {}
	TableDetail.track("T1", a :: any, ea :: any)
	TableDetail.track("T1", b :: any, eb :: any)
	TableDetail.track("T2", c :: any, ec :: any)
	eq(live.entryOf[a], ea, "entryOf")
	eq(live.byKey.T1[a], ea, "T1's first")
	eq(live.byKey.T1[b], eb, "T1's second")
	eq(live.byKey.T2[c], ec, "T2's")
	eq(live.byKey.T1[c], nil, "a model is only in its own table")
	TableDetail.untrack("T1", a :: any)
	eq(live.entryOf[a], nil, "forgotten in entryOf")
	eq(live.byKey.T1[a], nil, "forgotten in byKey")
	eq(live.byKey.T1[b], eb, "its neighbour stays")
	TableDetail.untrack("T3", b :: any) -- a table never tracked: nothing to forget, no error
	TableDetail.untrack("T1", b :: any)
	TableDetail.untrack("T2", c :: any)
	eq(next(live.byKey.T1), nil, "T1 empty")
	eq(next(live.byKey.T2), nil, "T2 empty")
end)

-- ---------------------------------------------------------------- one table
test("near: within Radius on the same floor; never on another floor", function()
	eq(TableDetail.near(false, true, 49, CFG), true)
	eq(TableDetail.near(false, true, 50, CFG), true, "the edge counts")
	eq(TableDetail.near(false, true, 51, CFG), false)
	eq(TableDetail.near(false, false, 1, CFG), false, "another floor")
	eq(TableDetail.near(true, false, 1, CFG), false, "a near table on another floor goes far at once")
end)

test("near: a near table stays near to Radius + Hysteresis, a far one comes near only within Radius", function()
	eq(TableDetail.near(true, true, 55, CFG), true)
	eq(TableDetail.near(true, true, 60, CFG), true)
	eq(TableDetail.near(true, true, 60.5, CFG), false)
	eq(TableDetail.near(false, true, 55, CFG), false)
end)

-- ---------------------------------------------------------------- every table
test("scan: the near set and the keys that changed, sorted; distance is 3D from the player", function()
	local tables = {
		A = { centre = v(30, 0, 40), floor = "151" }, -- 50 away: near
		B = { centre = v(0, 0, 70), floor = "151" },  -- 70: far
		C = { centre = v(10, 0, 0), floor = "150" },  -- another floor
	}
	local near, changed = TableDetail.scan(tables, v(0, 0, 0), "151", {}, CFG)
	eq(near.A, true)
	eq(near.B, nil)
	eq(near.C, nil)
	eq(#changed, 1)
	eq(changed[1], "A")
end)

test("scan: walking back and forth at the edge swaps once each way, not every scan", function()
	local tables = { A = { centre = v(0, 0, 0), floor = "151" } }
	local near, changed = TableDetail.scan(tables, v(45, 0, 0), "151", {}, CFG)
	eq(#changed, 1, "comes near")
	for _, x in { 52, 48, 58, 51 } do
		near, changed = TableDetail.scan(tables, v(x, 0, 0), "151", near, CFG)
		eq(#changed, 0, "stays near at " .. x)
		eq(near.A, true)
	end
	near, changed = TableDetail.scan(tables, v(61, 0, 0), "151", near, CFG)
	eq(#changed, 1, "goes far past 60")
	eq(near.A, nil)
	near, changed = TableDetail.scan(tables, v(55, 0, 0), "151", near, CFG)
	eq(#changed, 0, "stays far until 50")
end)

test("scan: a table whose folders went is reported changed; no player position makes nothing near", function()
	local near, changed = TableDetail.scan({}, v(0, 0, 0), "151", { Gone = true }, CFG)
	eq(near.Gone, nil)
	eq(changed[1], "Gone")
	near, changed = TableDetail.scan({ A = { centre = v(0, 0, 0), floor = "151" } }, nil, nil, { A = true }, CFG)
	eq(near.A, nil)
	eq(changed[1], "A")
end)

test("scan: a table with no centre yet is far", function()
	local near = TableDetail.scan({ A = { floor = "151" } }, v(0, 0, 0), "151", {}, CFG)
	eq(near.A, nil)
end)

-- ---------------------------------------------------------------- a table judged per entry (a tablet place's)
-- a bar's drinks as the client's units: its own ids, each the entry's Pivot point and floor. The bar's tablet at the
-- origin; a booth's glass 70 studs off and a VIP booth's 130 (UMBRA's and ECLIPSE's spans); one on the floor below.
local function bar()
	return {
		["1"] = { centre = v(0, 0, 0), floor = "151" }, -- at the bar
		["2"] = { centre = v(70, 0, 0), floor = "151" }, -- the far booth
		["3"] = { centre = v(130, 0, 0), floor = "151" }, -- the VIP booth
		["4"] = { centre = v(5, -20, 0), floor = "150" }, -- below, a few studs off in plan
	}
end

test("scan per entry: each entry by its own point, so a far booth's glass is near when the player is at it", function()
	local near, changed = TableDetail.scan(bar(), v(0, 0, 0), "151", {}, CFG)
	eq(near["1"], true, "at the bar")
	eq(near["2"], nil, "the booth, 70 off")
	eq(near["3"], nil, "the VIP booth, 130 off")
	eq(near["4"], nil, "another floor")
	eq(table.concat(changed, ","), "1")
	near, changed = TableDetail.scan(bar(), v(70, 0, 0), "151", near, CFG)
	eq(near["2"], true, "sitting at the booth: its glass is near")
	eq(near["1"], nil, "the bar, 70 off, went far")
	eq(near["3"], nil, "the VIP booth, 60 off and far before: past Radius")
	eq(table.concat(changed, ","), "1,2", "only the two that swapped")
	near, changed = TableDetail.scan(bar(), v(135, 0, 0), "151", near, CFG)
	eq(near["3"], true, "at the VIP booth: its glass is near")
	eq(near["2"], nil, "the booth, 65 off, went far")
	eq(table.concat(changed, ","), "2,3")
end)

test("scan per entry: Hysteresis holds each entry on its own; another floor's entry by its own floor", function()
	local near = TableDetail.scan(bar(), v(100, 0, 0), "151", {}, CFG)
	eq(near["2"], true, "30 off")
	eq(near["3"], true, "30 off")
	local changed
	near, changed = TableDetail.scan(bar(), v(125, 0, 0), "151", near, CFG)
	eq(near["2"], true, "55 off, near before: held within Radius + Hysteresis")
	eq(#changed, 0, "nothing swapped")
	near, changed = TableDetail.scan(bar(), v(131, 0, 0), "151", near, CFG)
	eq(near["2"], nil, "61 off: past Radius + Hysteresis")
	eq(table.concat(changed, ","), "2")
	near = TableDetail.scan(bar(), v(5, -20, 0), "150", near, CFG)
	eq(near["4"], true, "the player on its floor")
	eq(near["1"], nil, "the bar above, 21 off but on another floor")
end)

test("scan per entry: an entry that went is reported changed; a new one comes in far until near", function()
	local units = bar()
	local near = TableDetail.scan(units, v(0, 0, 0), "151", {}, CFG)
	units["1"] = nil
	units["5"] = { centre = v(10, 0, 0), floor = "151" }
	local changed
	near, changed = TableDetail.scan(units, v(0, 0, 0), "151", near, CFG)
	eq(near["1"], nil, "the drink taken away")
	eq(near["5"], true, "a new drink beside the player")
	eq(table.concat(changed, ","), "1,5")
end)

-- ---------------------------------------------------------------- the registries
test("define: a recipe needs a full; simple and update may be left out", function()
	local full = function() end
	TableDetail.define("TestDish", { full = full })
	eq(TableDetail.recipe("TestDish").full, full)
	eq(TableDetail.recipe("TestDish").simple, nil)
	eq(TableDetail.recipe("Nothing"), nil)
	eq(TableDetail.recipe(nil), nil)
	eq(pcall(TableDetail.define, "Bad", {}), false, "no full")
end)

test("flair: a slot's builder is kept and given back; wear without an id or a builder gives nothing", function()
	local fn = function() end
	TableDetail.flair("Cup", fn)
	eq(TableDetail.flairFor("Cup"), fn)
	eq(TableDetail.flairFor("Tongs"), nil)
	eq(TableDetail.wear("Cup", nil, {}), nil, "no id")
	eq(TableDetail.wear("Tongs", "Moon", {}), nil, "no builder")
end)

test("flair: a registration tells each listener its slot, after the builder is kept; a removed one hears nothing", function()
	local heard, builderThen = {}, nil
	local remove = TableDetail.onFlair(function(slot)
		table.insert(heard, slot)
		builderThen = TableDetail.flairFor(slot)
	end)
	local removeBroken = TableDetail.onFlair(function()
		error("a broken listener")
	end)
	local fn = function() end
	TableDetail.flair("Plate", fn)
	eq(#heard, 1, "one notice, a broken listener beside it")
	eq(heard[1], "Plate")
	eq(builderThen, fn, "the listener sees the new builder")
	remove()
	removeBroken()
	TableDetail.flair("Plate", fn)
	eq(#heard, 1, "removed: no notice")
end)

test("flair: worn gives the slots wear was asked for with an id since the last call, builder or not", function()
	TableDetail.worn()
	TableDetail.wear("Chopsticks", "Moon", {})
	TableDetail.wear("Tongs", nil, {})
	local worn = TableDetail.worn()
	eq(worn.Chopsticks, true, "asked with an id and no builder yet: the late registration's case")
	eq(worn.Tongs, nil, "no id: no flair to wear")
	eq(next(TableDetail.worn()), nil, "cleared by the read")
end)

-- ---------------------------------------------------------------- TableItems' pure part
test("nearestFloor: the floor nearest the height over its datum; a tie the same way every time", function()
	local floors = { ["150"] = { z = 0 }, ["151"] = { z = 20 } }
	local function at(y0: number): (string) -> number
		return function(_key: string): number
			return y0
		end
	end
	eq(TableItems.nearestFloor(floors, at(0), 2.5), "150", "a lower table top")
	eq(TableItems.nearestFloor(floors, at(0), 23), "151", "a player on the main floor")
	eq(TableItems.nearestFloor(floors, at(100), 123), "151", "over a raised datum")
	eq(TableItems.nearestFloor(floors, at(0), 10), "150", "halfway: the first by name")
	eq(TableItems.nearestFloor({}, at(0), 10), nil)
end)

-- a turned, raised frame (the test's own numbers) and the identity frame (today's place)
local TURNED = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local IDENTITY = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }
-- a round trip through sin and cos at site coordinates near 1,500 studs keeps about 1e-12 of a stud
local TOL = 1e-9

local function close(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > TOL then
		error(string.format("%s: expected %.12f, got %.12f", what, expected, actual), 2)
	end
end

-- degrees equal up to whole turns
local function sameBearing(actual: number, expected: number, what: string)
	local d = (actual - expected) % 360
	if math.min(d, 360 - d) > TOL then
		error(string.format("%s: expected %.12f, got %.12f", what, expected, actual), 2)
	end
end

-- the same number, the sign of a zero included
local function same(actual: number, expected: number, what: string)
	if actual ~= expected or 1 / actual ~= 1 / expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("planPoint, planDirection: a turned, raised frame's world point and direction back to the plate", function()
	for _, p in { { 61.5, 120.25, 20 }, { 0, 0, 0 }, { -14, 233.75, -3.5 } } do
		local wx, wy, wz = BuildingFrame.plateToWorld(TURNED, p[1], p[2], p[3])
		assert(math.abs(wx - p[1]) > 1 and math.abs(-wz - p[2]) > 1, "the frame moves the point")
		local x, y, z = TableItems.planPoint(v(wx, wy, wz), TURNED)
		close(x, p[1], "x")
		close(y, p[2], "y")
		close(z, p[3], "z")
	end
	local dx, dy, dz = BuildingFrame.plateVectorToWorld(TURNED, 0.6, -0.8, 0.25)
	assert(math.abs(dx - 0.6) > 0.1, "the frame turns the direction")
	local x, y = TableItems.planDirection(v(dx, dy, dz), TURNED)
	close(x, 0.6, "a direction's x")
	close(y, -0.8, "a direction's y")
end)

test("planBearing, planOf: a turned frame's world facing back to the plate bearing", function()
	for _, b in { 0, 45, 90, 179, -120, 180 } do
		local r = math.rad(b)
		local wx, wy, wz = BuildingFrame.plateVectorToWorld(TURNED, math.cos(r), math.sin(r), 0)
		sameBearing(TableItems.planBearing(v(wx, wy, wz), TURNED), b, "bearing " .. b)
	end
	local px, py, pz = BuildingFrame.plateToWorld(TURNED, 75.5, 140, 0.9)
	local xx, xy, xz = BuildingFrame.plateVectorToWorld(TURNED, 0, 1, 0)
	local x, y, z, yaw = TableItems.planOf({ Position = v(px, py, pz), XVector = v(xx, xy, xz) }, TURNED)
	close(x, 75.5, "the pivot's x")
	close(y, 140, "the pivot's y")
	close(z, 0.9, "the pivot's z")
	sameBearing(yaw, 90, "the pivot's yaw")
end)

test("datumOf, nearestFloor: the Building's floors on a raised frame, the street and the garden on the site", function()
	local lifts = { LOWER = "150", MAIN = "151" }
	local floors = { ["150"] = { z = 0 }, ["151"] = { z = 20 }, G = { z = -580 }, ["181"] = { z = 200 } }
	local datum = TableItems.datumOf(lifts, TURNED, 0)
	eq(datum("150"), 12, "the lower floor on the frame's y0")
	eq(datum("151"), 12, "the main floor on the frame's y0")
	eq(datum("G"), 0, "the street on the site's datum")
	eq(datum("181"), 0, "the garden on the site's datum")
	eq(TableItems.nearestFloor(floors, datum, 12 + 2.5), "150", "a lower table top, raised with the frame")
	eq(TableItems.nearestFloor(floors, datum, 12 + 21), "151", "the main floor, raised with the frame")
	eq(TableItems.nearestFloor(floors, datum, -579), "G", "the street stays where it was")
	eq(TableItems.nearestFloor(floors, datum, 201), "181", "the garden stays where it was")
	local same0 = TableItems.datumOf(lifts, IDENTITY, 0)
	eq(same0("151"), 0, "the identity frame: today's datum")
	eq(same0("G"), 0)
end)

test("worldPose: a plate pose to the world, planPoint's and planBearing's inverse on a turned, raised frame", function()
	for _, pose in { { 61.5, 120.25, 20, 0 }, { 68, 134, 0, 90 }, { -14, 233.75, -3.5, -135.5 } } do
		local wx, wy, wz, yaw = TableItems.worldPose(pose[1], pose[2], pose[3], pose[4], TURNED)
		local ex, ey, ez = BuildingFrame.plateToWorld(TURNED, pose[1], pose[2], pose[3])
		close(wx, ex, "x")
		close(wy, ey, "y")
		close(wz, ez, "z")
		local x, y, z = TableItems.planPoint(v(wx, wy, wz), TURNED)
		close(x, pose[1], "back x")
		close(y, pose[2], "back y")
		close(z, pose[3], "back z")
		local r = math.rad(yaw)
		sameBearing(TableItems.planBearing(v(math.cos(r), 0, -math.sin(r)), TURNED), pose[4], "back bearing")
	end
	local wx, wy, wz, yaw = TableItems.worldPose(3, 5, 4, 90, IDENTITY)
	same(wx, 3, "identity x")
	same(wy, 4, "identity y")
	same(wz, -5, "identity z")
	same(yaw, 90, "identity yaw")
end)

test("longAxis: the axis the seats spread less across, in plate terms on a turned frame and at the identity", function()
	-- seats spread more along plate x than along y
	local alongX = {}
	for _, p in { { -3, 1 }, { 0, 1 }, { 3, 1 }, { -3, -1 }, { 0, -1 }, { 3, -1 } } do
		local wx, wy, wz = BuildingFrame.plateVectorToWorld(TURNED, p[1], p[2], 0)
		table.insert(alongX, v(wx, wy, wz))
	end
	local ax, ay = TableItems.longAxis(alongX, TURNED)
	eq(ax, 0, "seats spread more along x: the long axis is plate y's")
	eq(ay, -1)
	-- the same seats on the identity frame read in world X and Z
	local flat = {}
	for _, d in alongX do
		local x, y, z = BuildingFrame.worldVectorToPlate(TURNED, d.X, d.Y, d.Z)
		table.insert(flat, v(x, z, -y))
	end
	ax, ay = TableItems.longAxis(flat, IDENTITY)
	eq(ax, 0, "the identity frame: the world's X and Z")
	eq(ay, -1)
	-- seats spread more along plate y: the long axis is plate x's
	local alongY = {}
	for _, p in { { 2, -3 }, { 2, 3 }, { -2, -3 }, { -2, 3 } } do
		local wx, wy, wz = BuildingFrame.plateVectorToWorld(TURNED, p[1], p[2], 0)
		table.insert(alongY, v(wx, wy, wz))
	end
	ax, ay = TableItems.longAxis(alongY, TURNED)
	eq(ax, 1, "seats spread more along y: the long axis is plate x's")
	eq(ay, 0)
	-- the identity frame reads the world's X and Z sums as they are
	local sx, sz = 0, 0
	for _, d in alongY do
		sx += math.abs(d.X)
		sz += math.abs(d.Z)
	end
	ax = TableItems.longAxis(alongY, IDENTITY)
	eq(ax == 1, not (sx > sz), "the identity frame reads world X and Z")
end)

test("at the identity frame: plan (X, -Z, Y) and the world bearing, bit for bit", function()
	local x, y, z = TableItems.planPoint(v(12.345, 20.5, -67.25), IDENTITY)
	same(x, 12.345, "x")
	same(y, 67.25, "y")
	same(z, 20.5, "z")
	local dx, dy = TableItems.planDirection(v(-0.28, 0, 0.96), IDENTITY)
	same(dx, -0.28, "a direction's x")
	same(dy, -0.96, "a direction's y")
	-- along each axis, with either zero: the bearing is math.atan2(-Z, X)'s, so a facing along world -X keeps its sign
	local axes =
		{ v(1, 0, 0), v(1, 0, -0), v(-1, 0, 0), v(-1, 0, -0), v(0, 0, 1), v(-0, 0, 1), v(0, 0, -1), v(-0, 0, -1) }
	for _, d in axes do
		local what = string.format("bearing of (%s, %s)", tostring(d.X), tostring(d.Z))
		same(TableItems.planBearing(d, IDENTITY), math.deg(math.atan2(-d.Z, d.X)), what)
	end
	local px, py, pz, yaw = TableItems.planOf({ Position = v(3, 4, -5), XVector = v(0, 0, -1) }, IDENTITY)
	same(px, 3, "the pivot's x")
	same(py, 5, "the pivot's y")
	same(pz, 4, "the pivot's z")
	same(yaw, 90, "the pivot's yaw")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tabledetail tests failed: " .. table.concat(failed, ", "))
end
