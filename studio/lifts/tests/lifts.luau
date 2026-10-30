-- Offline tests for the lifts' runtime geometry and ride times (phase 5o: the pure part of studio/lifts/Lifts.luau,
-- Lifts.shaft, Lifts.cab and Lifts.ride). Run from the repo root:
--     luau studio/lifts/tests/lifts.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan numbers and
-- values below are the tests' own (Plan's and Kit's as typed here), and every expected value is worked out by hand.
local Lifts = require("../Lifts")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local PLAN = {
	LOBBY = { 58, 118, 78, 150 },
	LOBBY_WALL = 1,
	LIFT_SIZE = 10,
	LIFT_DOOR = 5,
	LIFT_PITCH = 10.5,
	LIFTS_PER_BANK = 3,
	CORE = { 44, 116, 92, 164 },
	CORE_WALL = 2,
}
local CFG = {
	CarGap = 0.1,
	CarWall = 0.4,
	CarFront = 1,
	Step = 2,
	SpotGap = 3,
	SpotRow = 3,
	FrontStep = 3.5,
	Floors = { G = { n = 0 }, ["150"] = { n = 150 }, ["151"] = { n = 151 }, ["181"] = { n = 181 } },
	NearFloors = 1,
	RideNear = 4,
	RideFar = 9,
}
local DOORS = Lifts.doors(PLAN)

test("shaft: the west car fills its shaft from the lobby wall's back to the core wall, less the gap", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	eq(s.out, -1, "into the car is plan west")
	near(s.front, 56.9, "lobby wall back face 57, less 0.1")
	near(s.frontIn, 55.9, "the front wall 1 thick: the door line")
	near(s.back, 46.1, "core wall inner face 46, plus 0.1")
	near(s.backIn, 46.5, "the back wall 0.4 thick")
	near(s.y0, 118, "door 1's middle 123 less half the lift's 10")
	near(s.y1, 128)
	near(s.yIn0, 118.4, "side walls 0.4 thick")
	near(s.yIn1, 127.6)
end)

test("shaft: the east car mirrors it", function()
	local s = Lifts.shaft(PLAN, DOORS[4], CFG)
	eq(s.out, 1, "into the car is plan east")
	near(s.front, 79.1, "lobby wall back face 79, plus 0.1")
	near(s.frontIn, 80.1)
	near(s.back, 89.9, "core wall inner face 90, less 0.1")
	near(s.backIn, 89.5)
	near(s.y0, 118)
	local s3 = Lifts.shaft(PLAN, DOORS[3], CFG)
	near(s3.y0, 139, "door 3's middle 144 less 5")
	near(s3.y1, 149, "inside the lobby's north wall line at 150")
end)

test("shaft: the car's two leaves butt at the door's middle, light-tight, each as wide as the jamb it parks in", function()
	local d = DOORS[1]
	local s = Lifts.shaft(PLAN, d, CFG)
	eq(#s.leaves, 2, "two leaves")
	near(s.leaves[1][1], 120.5, "door 1 from 118 plus the 2.5 jamb")
	near(s.leaves[1][2], 123, "leaf 1 ends at the door's middle")
	near(s.leaves[2][1], 123, "leaf 2 starts where leaf 1 ends: no joint")
	near(s.leaves[2][2], 125.5, "to the door's far edge")
	near(s.leaves[1][2] - s.leaves[1][1], d.a0 - s.y0, "leaf 1 as wide as its jamb")
	near(s.leaves[2][2] - s.leaves[2][1], s.y1 - d.a1, "leaf 2 as wide as its jamb")
end)

test("cab: rows of three from the door line inward, as many as fit before the back wall", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	-- inside 9.4 deep: rows at 2 and 5 from the door line; a third at 8 would stand 1.4 from the back wall, under Step
	local six = Lifts.cab(DOORS[1], s, 6, CFG)
	eq(#six, 6, "a party of six")
	near(six[1][1], 53.9, "first row 2 in from 55.9")
	near(six[1][2], 126, "across, out turned a quarter: the first spot is the northmost")
	near(six[2][2], 123)
	near(six[3][2], 120)
	near(six[4][1], 50.9, "second row 3 further in")
	eq(#Lifts.cab(DOORS[1], s, 8, CFG), 6, "eight: only the six spots that fit")
	local four = Lifts.cab(DOORS[1], s, 4, CFG)
	near(four[4][1], 50.9, "four: the odd one behind")
	near(four[4][2], 123, "centred")
	local east = Lifts.cab(DOORS[4], Lifts.shaft(PLAN, DOORS[4], CFG), 2, CFG)
	near(east[1][1], 82.1, "east: 2 in from 80.1")
	near(east[1][2], 121.5, "a couple, centred on 123")
	near(east[2][2], 124.5)
end)

test("front: the first row stands FrontStep in from the lobby wall's face, the next a spot gap further", function()
	local west = Lifts.front(DOORS[1], 4, CFG)
	near(west[1][1], 61.5, "west: 3.5 in from the face at 58")
	near(west[4][1], 64.5, "second row 3 further in")
	local east = Lifts.front(DOORS[4], 1, CFG)
	near(east[1][1], 74.5, "east: 3.5 in from the face at 78")
end)

test("ride: about 4 s between adjacent floors, about 9 s for the rest, either way", function()
	eq(Lifts.ride(CFG, "150", "151"), 4)
	eq(Lifts.ride(CFG, "151", "150"), 4)
	eq(Lifts.ride(CFG, "G", "150"), 9, "the street to the lower floor")
	eq(Lifts.ride(CFG, "151", "181"), 9, "the main floor to the Sky Garden")
	eq(Lifts.ride(CFG, "181", "G"), 9)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("lifts tests failed: " .. table.concat(failed, "; "))
end
