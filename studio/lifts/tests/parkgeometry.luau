--!strict
-- Offline tests for the park lift's geometry (ParkGeometry, brief 66 items 21.2 and 21.33): each stop's landing door
-- read from its leaves (its own wall, way and face), the car's footprint and each stop's doorway, and the bank's floors,
-- look and spec. The stops are hall-park-lift.md's in plate terms: the shaft x 171.7 to 180.7, y 248 to 257, the 151
-- door facing east at x 180.2 and the park door facing north at y 256.7, each 5 wide in two leaves; the cab floor, the
-- leaves' thickness and the bank's values are the tests' own.
-- Run from the repo root:
--     luau studio/lifts/tests/parkgeometry.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LiftGeometry = require("../LiftGeometry")
local ParkGeometry = require("../ParkGeometry")

type Box = ParkGeometry.Box

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	-- a value back, so pcall gives the error in err when fn fails
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function box(x0: number, y0: number, x1: number, y1: number, z0: number, z1: number): Box
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1, z0 = z0, z1 = z1 }
end

-- the cab floors (the 151 cab straight over the park cab) and each stop's two leaves, 0.2 thick, 8.5 high
local MAIN_Z, COURT_Z, DOOR_H, LEAF_T = 20, -10.8, 8.5, 0.2
local CAB = box(172.5, 248.8, 179.9, 256.2, MAIN_Z - 0.3, MAIN_Z)
local COURT_CAB = box(172.5, 248.8, 179.9, 256.2, COURT_Z - 0.3, COURT_Z)
local EAST_X, NORTH_Y = 180.2, 256.7
local EAST = {
	box(EAST_X - LEAF_T / 2, 250, EAST_X + LEAF_T / 2, 252.5, MAIN_Z, MAIN_Z + DOOR_H),
	box(EAST_X - LEAF_T / 2, 252.5, EAST_X + LEAF_T / 2, 255, MAIN_Z, MAIN_Z + DOOR_H),
}
local NORTH = {
	box(173.7, NORTH_Y - LEAF_T / 2, 176.2, NORTH_Y + LEAF_T / 2, COURT_Z, COURT_Z + DOOR_H),
	box(176.2, NORTH_Y - LEAF_T / 2, 178.7, NORTH_Y + LEAF_T / 2, COURT_Z, COURT_Z + DOOR_H),
}

-- catches a door read on the wrong wall, facing back into the cab, or with its span across the wrong way
test("the 151 door: its wall across plate x, facing east, its face the leaves' outer face", function()
	local d = ParkGeometry.door(CAB, EAST)
	eq(d.axis, LiftGeometry.Axis.X, "axis")
	eq(d.inward, 1, "inward")
	near(d.face, EAST_X + LEAF_T / 2, "face")
	near(d.x :: number, EAST_X, "the leaves' middle along the normal")
	near(d.a0, 250, "a0")
	near(d.a1, 255, "a1")
	near(d.mid, 252.5, "mid")
end)

-- catches the park door taking the 151 door's wall (one wall for the whole bank, as a tower bank has)
test("the park door: its wall across plate y, facing north", function()
	local d = ParkGeometry.door(COURT_CAB, NORTH)
	eq(d.axis, LiftGeometry.Axis.Y, "axis")
	eq(d.inward, 1, "inward")
	near(d.face, NORTH_Y + LEAF_T / 2, "face")
	near(d.a0, 173.7, "a0")
	near(d.a1, 178.7, "a1")
	near(d.mid, 176.2, "mid")
end)

-- catches a sign error: a door on the cab's low side faces down its axis, its face the leaves' low edge
test("a door on the cab's south side faces south (inward -1), its face the leaves' south edge", function()
	local south = {
		box(173.7, 248.1, 176.2, 248.3, COURT_Z, COURT_Z + DOOR_H),
		box(176.2, 248.1, 178.7, 248.3, COURT_Z, COURT_Z + DOOR_H),
	}
	local d = ParkGeometry.door(COURT_CAB, south)
	eq(d.axis, LiftGeometry.Axis.Y, "axis")
	eq(d.inward, -1, "inward")
	near(d.face, 248.1, "face")
end)

-- catches a footprint that leaves the doorways out of the void net's shaft, or a cab that is not the floor's rect
test("the car's footprint: the cab floor inside, grown to both doors' faces", function()
	local doors = { ParkGeometry.door(CAB, EAST), ParkGeometry.door(COURT_CAB, NORTH) }
	local s = ParkGeometry.shaft(CAB, doors)
	for k, v in { 172.5, 248.8, 179.9, 256.2 } do
		near(s.inner[k], v, "inner " .. k)
	end
	for k, v in { 172.5, 248.8, EAST_X + LEAF_T / 2, NORTH_Y + LEAF_T / 2 } do
		near(s.outer[k], v, "outer " .. k)
	end
end)

-- catches a doorway on the wrong wall, or one that stops short of the leaves (nobody could hold the doors)
test("each stop's doorway runs from the cab's edge through its leaves, the door's span wide", function()
	local east, north = ParkGeometry.door(CAB, EAST), ParkGeometry.door(COURT_CAB, NORTH)
	local s = ParkGeometry.shaft(CAB, { east, north })
	local e = ParkGeometry.doorway(east, s)
	for k, v in { 179.9, 250, EAST_X + LEAF_T / 2, 255 } do
		near(e[k], v, "151 doorway " .. k)
	end
	local n = ParkGeometry.doorway(north, s)
	for k, v in { 173.7, 256.2, 178.7, NORTH_Y + LEAF_T / 2 } do
		near(n[k], v, "park doorway " .. k)
	end
end)

-- the bank's values (Kit.Lifts.Park's shape, the tests' own numbers)
local CFG: ParkGeometry.Cfg = {
	Bank = "Park",
	CarName = "ParkCar",
	Number = "7",
	MAIN = "ParkMain",
	CabH = 9.5,
	Kind = "Moving",
	Ride = 8,
	Soft = 2,
	Stops = {
		ParkMain = { label = "151", ko = "달빛", en = "MOONLIGHT", n = 151 },
		ParkCourt = { label = "PARK", ko = "공원", en = "", n = 150 },
	},
}
local LEVELS = { ParkMain = MAIN_Z, ParkCourt = COURT_Z }

-- catches a stop shown by its key, a level not the built one, or the car's number lost (the displays size for it)
test("the bank's floors and look: each stop's figure, names, counter and built level; the car's number", function()
	local served = ParkGeometry.served(CFG, LEVELS, DOOR_H)
	local court, main = served.floors.ParkCourt, served.floors.ParkMain
	eq(court.label, "PARK", "the court's figure")
	eq(court.ko, "공원", "the court's Korean name")
	eq(court.en, "", "the court's English name")
	eq(court.n, 150, "the court's counter")
	eq(court.z, COURT_Z, "the court's level")
	eq(main.label, "151", "151's figure")
	eq(main.z, MAIN_Z, "151's level")
	eq(served.numbers.ParkCar, "7", "the car's number")
	eq(served.carH, 9.5, "the cab's height")
	eq(served.doorH, DOOR_H, "the doors' height")
	eq(served.home, "ParkMain", "home")
end)

-- catches the stops out of order (the HUD and the dispatch read floors lowest first), tickets let on, or the car
-- left on the house's stationary ride (no motion)
test("the bank's spec: one car, the stops lowest first, home 151, no tickets, the glide's motion", function()
	local spec = ParkGeometry.spec(CFG, LEVELS)
	eq(#spec.cars, 1, "one car")
	eq(spec.cars[1], "ParkCar", "its name")
	eq(spec.floors[1], "ParkCourt", "the court first")
	eq(spec.floors[2], "ParkMain", "151 second")
	eq(spec.home, "ParkMain", "home")
	eq(spec.tickets, false, "no tickets")
	eq(spec.service, false, "not the service bank")
	local motion = spec.motion
	assert(motion ~= nil, "the spec has no motion")
	eq(motion.kind, "Moving", "the moving kind")
	eq(motion.ride, 8, "the ride's time")
	eq(motion.soft, 2, "the soft start and stop")
end)

print(string.format("parkgeometry: %d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("parkgeometry: " .. table.concat(failed, "; "))
end
