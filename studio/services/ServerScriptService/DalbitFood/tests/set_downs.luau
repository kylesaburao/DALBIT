-- Offline tests for the bare ledges' set-down surfaces (phase 6b3, interfaces.md C1 and C8; brief 70 item 6): Tables'
-- set-down registry (setSetDowns, setDownKeys, setDownOf, classOf, boxOf, reset) and LedgeSpots (diff, sync, reset)
-- against stand-ins. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/set_downs.luau
-- The values are the tests' own (not Kit's). It prints one line per test and ends with the totals; it exits with an
-- error when a test fails.
local Tables = require("../Tables")
local LedgeSpots = require("../LedgeSpots")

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
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local CLASS = { Assigned = "Assigned", Open = "Open" }
local T = { Class = CLASS }
local GRILL = { Capacity = { Small = 4 } }

-- a world frame: its position and its X axis; a flat size
local function frame(x: number, z: number, ax: number, az: number)
	return { Position = { X = x, Y = 0, Z = z }, XVector = { X = ax, Y = 0, Z = az } }
end
local function size(x: number, z: number)
	return { X = x, Y = 0, Z = z }
end

-- the anchor a key's set-down record names
local function anchorOf(key: string)
	local record = Tables.setDownOf(key)
	assert(record ~= nil, key .. " has no set-down record")
	return record.anchor
end

local function fresh()
	Tables.configure(T, GRILL, {})
	Tables.reset()
end

test("setSetDowns: a set-down is an Open surface with its own box; its keys come sorted", function()
	fresh()
	local a, b = { Name = "A" }, { Name = "B" }
	local refused = Tables.setSetDowns({
		{ key = "Ledge_B", anchor = b, pivot = frame(10, 20, 0, 1), size = size(4, 2) },
		{ key = "Ledge_A", anchor = a, pivot = frame(0, 0, 1, 0), size = size(6, 1) },
	})
	eq(next(refused), nil, "nothing refused")
	local keys = Tables.setDownKeys()
	eq(table.concat(keys, ","), "Ledge_A,Ledge_B", "sorted keys")
	assert(table.isfrozen(keys) and Tables.setDownKeys() == keys, "shared read-only ledges")
	eq(Tables.classOf("Ledge_A"), CLASS.Open, "class")
	eq(anchorOf("Ledge_B"), b, "the record")
	local box = Tables.boxOf("Ledge_B") :: any
	eq(box.cx, 10, "centre x")
	eq(box.cz, 20, "centre z")
	eq(box.ax, 0, "axis x (flattened, unit)")
	eq(box.az, 1, "axis z")
	eq(box.hx, 2, "half extent along the axis")
	eq(box.hz, 1, "half extent across it")
	eq(#Tables.places(), 0, "not a place")
	eq(#Tables.all(), 0, "not a grill")
	eq(Tables.anchorOf("Ledge_A"), nil, "no tablet place anchor")
	Tables.setPlaces({})
	eq(Tables.setDownKeys(), keys, "independent of places")
	Tables.setSetDowns({ { key = "Ledge_B", anchor = b, pivot = frame(30, 40, 1, 0), size = size(8, 2) } })
	eq(table.concat(Tables.setDownKeys(), ","), "Ledge_B", "remaining ledge")
	eq(#keys, 2, "old snapshot unchanged")
	local moved = assert(Tables.boxOf("Ledge_B"))
	eq(moved.cx, 30, "same anchor moved")
	eq(moved.hx, 4, "same anchor resized")
	Tables.setSetDowns({ { key = "Ledge_B", anchor = a, pivot = frame(0, 0, 1, 0), size = size(1, 1) } })
	eq(anchorOf("Ledge_B"), a, "same key replacement")
end)

test("setSetDowns: a grill's or a place's key, or a repeat, is refused; the registered anchor keeps its key", function()
	fresh()
	Tables.add("GrillTable_1", { Name = "Part" }, {}, "Small")
	Tables.setPlaces({ { key = "Hall_1", place = "Umbra", anchor = { Name = "P" }, seats = {} } })
	local first, second, again = { Name = "first" }, { Name = "second" }, { Name = "again" }
	local refused = Tables.setSetDowns({
		{ key = "GrillTable_1", anchor = again, pivot = frame(0, 0, 1, 0), size = size(1, 1) },
		{ key = "Hall_1", anchor = again, pivot = frame(0, 0, 1, 0), size = size(1, 1) },
		{ key = "Ledge_X", anchor = first, pivot = frame(0, 0, 1, 0), size = size(1, 1) },
		{ key = "Ledge_X", anchor = second, pivot = frame(5, 5, 1, 0), size = size(1, 1) },
	})
	eq(refused.GrillTable_1, "taken", "a grill's key")
	eq(refused.Hall_1, "taken", "a place's key")
	eq(refused.Ledge_X, "taken", "a repeat")
	eq(anchorOf("Ledge_X"), first, "the first of a new key")
	Tables.setSetDowns({
		{ key = "Ledge_X", anchor = second, pivot = frame(5, 5, 1, 0), size = size(1, 1) },
		{ key = "Ledge_X", anchor = first, pivot = frame(0, 0, 1, 0), size = size(1, 1) },
	})
	eq(anchorOf("Ledge_X"), first, "the registered anchor keeps it whatever the order")
	eq(Tables.classOf("GrillTable_1"), CLASS.Assigned, "the grill is still Assigned")
	eq(Tables.classOf("Hall_1"), CLASS.Assigned, "the place says nothing: Assigned")
end)

test("setSetDowns: a set-down that goes leaves no class, box or key; reset empties the registry", function()
	fresh()
	Tables.setSetDowns({ { key = "Ledge_A", anchor = { Name = "A" }, pivot = frame(0, 0, 1, 0), size = size(1, 1) } })
	Tables.setSetDowns({})
	eq(#Tables.setDownKeys(), 0, "empty after removal")
	eq(Tables.classOf("Ledge_A"), nil, "class")
	eq(Tables.boxOf("Ledge_A"), nil, "box")
	Tables.setSetDowns({ { key = "Ledge_A", anchor = { Name = "A" }, pivot = frame(0, 0, 1, 0), size = size(1, 1) } })
	Tables.reset()
	eq(#Tables.setDownKeys(), 0, "reset")
end)

-- ---------------------------------------------------------------- LedgeSpots
test("diff: new and changed keys are written, gone keys dropped, both sorted; same pivot and size is left", function()
	local p1, p2, s1, s2 = frame(0, 0, 1, 0), frame(1, 0, 1, 0), size(4, 1), size(5, 1)
	local written = {
		Ledge_A = { pivot = p1, size = s1 },
		Ledge_B = { pivot = p1, size = s1 },
		Ledge_C = { pivot = p1, size = s1 },
	}
	local wanted = {
		Ledge_A = { pivot = p1, size = s1 },
		Ledge_B = { pivot = p2, size = s1 },
		Ledge_D = { pivot = p1, size = s2 },
	}
	local write, drop = LedgeSpots.diff(written, wanted)
	eq(table.concat(write, ","), "Ledge_B,Ledge_D", "write")
	eq(table.concat(drop, ","), "Ledge_C", "drop")
	local w2, d2 = LedgeSpots.diff({}, {})
	eq(#w2 + #d2, 0, "nothing")
end)

-- stand-ins for sync: the spots written, in order
local function rig()
	local log = {}
	local deps = {
		Tables = Tables,
		TableItems = {
			spotsExtent = function(key, pivot, sz, class)
				table.insert(log, { "extent", key, pivot, sz, class })
			end,
			spot = function(key, id, attrs)
				table.insert(log, { "spot", key, id, attrs })
			end,
			unspot = function(key, id)
				table.insert(log, { "unspot", key, id })
			end,
		},
		Spots = {
			ATTR = { Kind = "SpotKind", Pivot = "Pivot", Size = "Size", Capacity = "Capacity", Class = "Class" },
			KIND = { Ledge = "Ledge" },
			CLASS = CLASS,
		},
		Kit = { Food = { Spot = { Capacity = { Ledge = 3 } } } },
	}
	return deps, log
end

test("sync: a set-down's extent and its one Ledge spot are written once, from its pivot and size, Open", function()
	fresh()
	local pivot, sz = frame(3, 4, 1, 0), size(6, 2)
	Tables.setSetDowns({ { key = "Ledge_A", anchor = { Name = "A" }, pivot = pivot, size = sz } })
	local deps, log = rig()
	local written = {}
	LedgeSpots.sync(deps, written)
	eq(#log, 2, "an extent and a spot")
	eq(log[1][1], "extent", "extent first")
	eq(log[1][2], "Ledge_A", "extent key")
	eq(log[1][3], pivot, "extent pivot")
	eq(log[1][4], sz, "extent size")
	eq(log[1][5], CLASS.Open, "extent class")
	eq(log[2][1], "spot", "spot")
	eq(log[2][3], "Ledge", "spot id is the kind's name")
	local attrs = log[2][4]
	eq(attrs.SpotKind, "Ledge", "kind")
	eq(attrs.Pivot, pivot, "pivot")
	eq(attrs.Size, sz, "size")
	eq(attrs.Capacity, 3, "capacity from Kit")
	eq(attrs.Class, CLASS.Open, "class")
	LedgeSpots.sync(deps, written)
	eq(#log, 2, "a second pass over the same set-downs writes nothing")
end)

test("sync: a moved set-down is written again, a gone one dropped; reset drops what is left", function()
	fresh()
	local deps, log = rig()
	local written = {}
	local anchor = { Name = "A" }
	Tables.setSetDowns({ { key = "Ledge_A", anchor = anchor, pivot = frame(0, 0, 1, 0), size = size(1, 1) } })
	LedgeSpots.sync(deps, written)
	Tables.setSetDowns({ { key = "Ledge_A", anchor = anchor, pivot = frame(9, 0, 1, 0), size = size(1, 1) } })
	LedgeSpots.sync(deps, written)
	eq(#log, 4, "written twice")
	Tables.setSetDowns({})
	LedgeSpots.sync(deps, written)
	eq(log[5][1], "unspot", "dropped")
	eq(log[5][2], "Ledge_A", "its key")
	eq(next(written), nil, "record empty")
	Tables.setSetDowns({ { key = "Ledge_B", anchor = { Name = "B" }, pivot = frame(0, 0, 1, 0), size = size(1, 1) } })
	LedgeSpots.sync(deps, written)
	LedgeSpots.reset(deps, written)
	eq(log[#log][1], "unspot", "reset drops")
	eq(log[#log][2], "Ledge_B", "reset's key")
	eq(next(written), nil, "reset clears the record")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
