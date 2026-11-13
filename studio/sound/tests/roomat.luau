-- Offline tests for the music rooms' room test (the pure module studio/sound/client/RoomAt.luau): which of a zone's
-- rooms (a centre CFrame and a size, Room<i> and RoomSize<i>) holds a position, edges included, in the room's own X and
-- Z alone; the rooms read from a zone's attributes; and a room on a turned, raised building frame (BuildingFrame's,
-- the move's frame), which holds a point inside it and not a point the room's world axis-aligned box would hold. Run
-- from the repo root:
--     luau studio/sound/tests/roomat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rooms and
-- positions are the tests' own plain tables: a Vector3 is { X, Y, Z } and a room's CFrame a stand-in turned about +Y as
-- Roblox's CFrame.Angles(0, yaw, 0) turns, with the one method RoomAt calls, PointToObjectSpace.
local RoomAt = require("../client/RoomAt")
local BuildingFrame = require("../../build/BuildingFrame")

local TURNED = table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local IDENTITY = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
local ROOM_PREFIX, SIZE_PREFIX = "Room", "RoomSize"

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

local function at(x, y, z)
	return { X = x, Y = y, Z = z }
end

-- a CFrame stand-in at pos turned by yaw radians about +Y: local (x, z) stands at world (x c + z s, -x s + z c) from pos
local function turnedCFrame(pos, yaw)
	local c, s = math.cos(yaw), math.sin(yaw)
	return {
		Position = pos,
		PointToObjectSpace = function(_self, p)
			local dx, dy, dz = p.X - pos.X, p.Y - pos.Y, p.Z - pos.Z
			return at(c * dx - s * dz, dy, s * dx + c * dz)
		end,
	}
end

-- a room from its corners on world X and Z at today's frame (no turn)
local function box(x0, z0, x1, z1)
	return {
		cframe = turnedCFrame(at((x0 + x1) / 2, 0, (z0 + z1) / 2), 0),
		size = at(x1 - x0, 0, z1 - z0),
	}
end

-- the room over the plate rectangle x0..x1, y0..y1 (plan terms) as the Build stamps it and the frame carries it: its
-- centre's world point with the frame's turn, and its size along its own axes (width along plan x, depth along plan y)
local function plateRoom(frame, x0, y0, x1, y1)
	local wx, wy, wz = BuildingFrame.plateToWorld(frame, (x0 + x1) / 2, (y0 + y1) / 2, 0)
	return { cframe = turnedCFrame(at(wx, wy, wz), BuildingFrame.yawRadians(frame)), size = at(x1 - x0, 0, y1 - y0) }
end

local function plateAt(frame, x, y, z)
	return at(BuildingFrame.plateToWorld(frame, x, y, z))
end

local HALL = { box(0, 0, 10, 10), box(10, 20, 30, 40) }

test("the module is frozen", function()
	eq(table.isfrozen(RoomAt), true, "RoomAt frozen")
end)

test("a position inside a room is in it, the first room that holds it named", function()
	eq(RoomAt.room(HALL, at(5, 0, 5)), 1, "the first room")
	eq(RoomAt.room(HALL, at(20, 0, 30)), 2, "the second room")
	eq(RoomAt.inside(HALL, at(5, 0, 5)), true, "inside")
	eq(RoomAt.room({ box(0, 0, 10, 10), box(0, 0, 20, 20) }, at(5, 0, 5)), 1, "overlapping: the first")
end)

test("edges are inside; just past them is out", function()
	eq(RoomAt.room(HALL, at(0, 0, 0)), 1, "the low corner")
	eq(RoomAt.room(HALL, at(10, 0, 10)), 1, "the high corner")
	eq(RoomAt.room(HALL, at(10.01, 0, 5)), nil, "past the high X")
	eq(RoomAt.room(HALL, at(5, 0, -0.01)), nil, "before the low Z")
	eq(RoomAt.inside(HALL, at(15, 0, 15)), false, "between the rooms")
end)

test("height is not tested", function()
	eq(RoomAt.room(HALL, at(5, 1000, 5)), 1, "far above")
	eq(RoomAt.room(HALL, at(5, -1000, 5)), 1, "far below")
	eq(RoomAt.room({ box(0, 0, 10, 10) }, at(5, 5, 50)), nil, "Y inside but Z outside")
end)

test("no rooms: nowhere is inside", function()
	eq(RoomAt.room({}, at(0, 0, 0)), nil, "no room")
	eq(RoomAt.inside({}, at(0, 0, 0)), false, "not inside")
end)

test("rooms read from a zone's attributes, up to the first index missing either", function()
	local a, b = box(0, 0, 10, 10), box(10, 20, 30, 40)
	local attrs = {
		[ROOM_PREFIX .. 1] = a.cframe,
		[SIZE_PREFIX .. 1] = a.size,
		[ROOM_PREFIX .. 2] = b.cframe,
		[SIZE_PREFIX .. 2] = b.size,
		[ROOM_PREFIX .. 3] = a.cframe,
	}
	local rooms = RoomAt.rooms(function(name: string): unknown
		return attrs[name]
	end, ROOM_PREFIX, SIZE_PREFIX)
	eq(#rooms, 2, "two whole rooms; the third has no size")
	eq(rooms[2].cframe, b.cframe, "the second room's CFrame")
	eq(rooms[2].size, b.size, "the second room's size")
	local none = RoomAt.rooms(function(_name: string): unknown
		return nil
	end, ROOM_PREFIX, SIZE_PREFIX)
	eq(#none, 0, "no attributes: no rooms")
end)

test("at the identity frame a plate room tests as its world box", function()
	local room = { plateRoom(IDENTITY, 100, 200, 140, 210) }
	eq(RoomAt.inside(room, plateAt(IDENTITY, 138, 208, 3)), true, "inside")
	eq(RoomAt.inside(room, at(120, 0, -205)), true, "its centre on world X and Z (Z is -y)")
	eq(RoomAt.inside(room, at(120, 0, 205)), false, "plan y's sign: world Z is -y")
	eq(RoomAt.inside(room, plateAt(IDENTITY, 141, 205, 0)), false, "past its east side")
end)

test("on a turned, raised frame the room turns with the Building", function()
	local x0, y0, x1, y1 = 100, 200, 140, 210
	local room = { plateRoom(TURNED, x0, y0, x1, y1) }
	eq(RoomAt.inside(room, plateAt(TURNED, 138, 208, 3)), true, "a point inside the turned room")
	eq(RoomAt.inside(room, plateAt(TURNED, 101, 201, -2)), true, "another, near the opposite corner")
	eq(RoomAt.inside(room, plateAt(TURNED, 141, 205, 0)), false, "past its east side")
	eq(RoomAt.inside(room, plateAt(TURNED, 120, 211, 0)), false, "past its north side")
	-- the world axis-aligned box of the turned room's corners holds its own corner, which the room does not
	local lo, hi = { X = math.huge, Z = math.huge }, { X = -math.huge, Z = -math.huge }
	for _, corner in { { x0, y0 }, { x1, y0 }, { x0, y1 }, { x1, y1 } } do
		local p = plateAt(TURNED, corner[1], corner[2], 0)
		lo.X, lo.Z = math.min(lo.X, p.X), math.min(lo.Z, p.Z)
		hi.X, hi.Z = math.max(hi.X, p.X), math.max(hi.Z, p.Z)
	end
	local outside = at(lo.X + 0.5, TURNED.y0, lo.Z + 0.5)
	eq(outside.X <= hi.X and outside.Z <= hi.Z, true, "the point is in the world box")
	eq(RoomAt.inside(room, outside), false, "a point the world box would hold is outside the turned room")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
