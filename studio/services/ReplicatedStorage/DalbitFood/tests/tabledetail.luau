-- Offline tests for table detail near the player (brief 22 items 22 and 25): TableDetail's near and far decision
-- (near, scan) and its recipe and flair registries, and TableItems' pure part (nearestFloor). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/tabledetail.luau
-- The values are the tests' own (not Kit's), so the expectations don't move when Kit is tuned; they are worked out by
-- hand. Exits with an error when a test fails.
local TableDetail = require("../TableDetail")
local TableItems = require("../TableItems")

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

-- ---------------------------------------------------------------- TableItems' pure part
test("nearestFloor: the floor nearest the height over the datum; a tie the same way every time", function()
	local floors = { ["150"] = { z = 0 }, ["151"] = { z = 20 } }
	eq(TableItems.nearestFloor(floors, 0, 2.5), "150", "a lower table top")
	eq(TableItems.nearestFloor(floors, 0, 23), "151", "a player on the main floor")
	eq(TableItems.nearestFloor(floors, 100, 123), "151", "over a raised datum")
	eq(TableItems.nearestFloor(floors, 0, 10), "150", "halfway: the first by name")
	eq(TableItems.nearestFloor({}, 0, 10), nil)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tabledetail tests failed: " .. table.concat(failed, ", "))
end
