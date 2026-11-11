-- Offline tests for the music rooms' room test (the pure module studio/sound/client/RoomAt.luau): which of a zone's
-- Room<i> rects holds a position, edges included, on world X and Z alone. Run from the repo root:
--     luau studio/sound/tests/roomat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rects and
-- positions are the tests' own, plain tables shaped as Roblox's Rect (Min and Max, X and Y) and Vector3 (X, Y, Z).
local RoomAt = require("../client/RoomAt")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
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

local function rect(x0, z0, x1, z1)
	return { Min = { X = x0, Y = z0 }, Max = { X = x1, Y = z1 } }
end

local function at(x, y, z)
	return { X = x, Y = y, Z = z }
end

local HALL = { rect(0, 0, 10, 10), rect(10, 20, 30, 40) }

test("the module is frozen", function()
	eq(table.isfrozen(RoomAt), true, "RoomAt frozen")
end)

test("a position inside a rect is in its room, the first rect that holds it named", function()
	eq(RoomAt.room(HALL, at(5, 0, 5)), 1, "the first rect")
	eq(RoomAt.room(HALL, at(20, 0, 30)), 2, "the second rect")
	eq(RoomAt.inside(HALL, at(5, 0, 5)), true, "inside")
	eq(RoomAt.room({ rect(0, 0, 10, 10), rect(0, 0, 20, 20) }, at(5, 0, 5)), 1, "overlapping: the first")
end)

test("edges are inside; just past them is out", function()
	eq(RoomAt.room(HALL, at(0, 0, 0)), 1, "the Min corner")
	eq(RoomAt.room(HALL, at(10, 0, 10)), 1, "the Max corner")
	eq(RoomAt.room(HALL, at(10.01, 0, 5)), nil, "past Max.X")
	eq(RoomAt.room(HALL, at(5, 0, -0.01)), nil, "before Min.Y (world Z)")
	eq(RoomAt.inside(HALL, at(15, 0, 15)), false, "between the rects")
end)

test("height is not tested: the rect's Y is world Z", function()
	eq(RoomAt.room(HALL, at(5, 1000, 5)), 1, "far above")
	eq(RoomAt.room(HALL, at(5, -1000, 5)), 1, "far below")
	eq(RoomAt.room({ rect(0, 0, 10, 10) }, at(5, 5, 50)), nil, "Y inside but Z outside")
end)

test("no rects: nowhere is inside", function()
	eq(RoomAt.room({}, at(0, 0, 0)), nil, "no room")
	eq(RoomAt.inside({}, at(0, 0, 0)), false, "not inside")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
