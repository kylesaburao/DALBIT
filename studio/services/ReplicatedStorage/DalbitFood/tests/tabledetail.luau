-- Offline tests for table detail near the player (brief 22 items 22 and 25): TableDetail's near and far decision
-- (near, scan; a table judged as one and one judged per entry) and its recipe and flair registries, and TableItems'
-- pure part (nearestFloor). Run from the repo root:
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
