-- Offline tests for the lifts' runtime geometry and ride times (phase 5o: the pure part of studio/lifts/Lifts.luau, LiftGeometry's,
-- Lifts.shaft, Lifts.depth, Lifts.cab, Lifts.board, Lifts.front, Lifts.ride, Lifts.aboard, Lifts.doorHold, the hall
-- call ways Lifts.way and Lifts.toward, and the void net's Lifts.inShaft, Lifts.void and Lifts.nearest). Run from the
-- repo root:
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
	BoardPitch = 1.5,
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

test("shaft: the car's leaves butt at the door's middle, each as wide as the jamb it parks in", function()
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

test("depth: a passenger car's door line and back wall through its door, as its shaft's", function()
	for _, i in { 1, 4 } do
		local s = Lifts.shaft(PLAN, DOORS[i], CFG)
		local out, frontIn, backIn = Lifts.depth(DOORS[i], s)
		eq(out, s.out, "door " .. i .. ": out")
		near(frontIn, s.frontIn, "door " .. i .. ": the door line")
		near(backIn, s.backIn, "door " .. i .. ": the back wall")
	end
end)

-- spots as "x,y" with one decimal, in order
local function spotList(spots): string
	local out = {}
	for _, p in spots do
		table.insert(out, string.format("%.1f,%.1f", p[1], p[2]))
	end
	return table.concat(out, " ")
end

test("board: with nobody in the car, the party's own spots", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	for n = 1, 6 do
		eq(spotList(Lifts.board(DOORS[1], s, n, {}, CFG)), spotList(Lifts.cab(DOORS[1], s, n, CFG)), "a party of " .. n)
	end
end)

test("board: a player on a guest's spot (the Play repro: the cab's centre); each spot taken moves to the nearest clear point", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	-- a party of four: front row 126, 123, 120 at x 53.9, the fourth behind at 50.9, 123. The player at 51.2, 123 is
	-- 0.3 from the fourth and 2.7 from the front centre; the front corners stand 4.04 away and stay. The front centre's
	-- nearest clear grid point (x 53.9 to 49.4, y 120 to 126, every 1.5) is 50.9, 120 (4.24 away; 50.9, 126 ties and
	-- comes later): 3.02 from the player, 3 from the corner 53.9, 120. The fourth's is then 50.9, 126, 3 away
	local four = Lifts.board(DOORS[1], s, 4, { { 51.2, 123 } }, CFG)
	eq(spotList(four), "53.9,126.0 50.9,120.0 53.9,120.0 50.9,126.0", "four spots, none under the player")
	for _, p in four do
		local d = math.sqrt((p[1] - 51.2) ^ 2 + (p[2] - 123) ^ 2)
		if d < CFG.SpotGap then
			error(string.format("spot %.1f,%.1f is %.2f from the player", p[1], p[2], d))
		end
	end
end)

test("board: no clear point left for a spot: it is dropped (that guest takes the next car)", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	-- a party of six with the player at the centre: the four corners stay; the two centre spots find no point 3 clear
	-- of the player and the corners (the back row 49.4 is 1.5 from the corners at 50.9), so four board
	local six = Lifts.board(DOORS[1], s, 6, { { 51.2, 123 } }, CFG)
	eq(spotList(six), "53.9,126.0 53.9,120.0 50.9,126.0 50.9,120.0", "four of six")
	-- a body on every grid point: nobody boards
	local everywhere = {}
	for x = 0, 3 do
		for y = 0, 4 do
			table.insert(everywhere, { 53.9 - 1.5 * x, 120 + 1.5 * y })
		end
	end
	eq(#Lifts.board(DOORS[1], s, 2, everywhere, CFG), 0, "a full car")
end)

test("board: another party's spots count as taken", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	local first = Lifts.board(DOORS[1], s, 2, {}, CFG)
	eq(spotList(first), "53.9,124.5 53.9,121.5", "a couple, centred")
	-- a second couple boarding the same car: its own spots are the first couple's, so each moves to the nearest grid
	-- point 3 clear of both: straight behind it, 3 further in (the row at 52.4 is 2.12 or less from them)
	eq(spotList(Lifts.board(DOORS[1], s, 2, first, CFG)), "50.9,124.5 50.9,121.5", "behind the first couple")
end)

test("front: the first row stands FrontStep in from the lobby wall's face, the next a spot gap further", function()
	local west = Lifts.front(DOORS[1], 4, CFG)
	near(west[1][1], 61.5, "west: 3.5 in from the face at 58")
	near(west[4][1], 64.5, "second row 3 further in")
	local east = Lifts.front(DOORS[4], 1, CFG)
	near(east[1][1], 74.5, "east: 3.5 in from the face at 78")
end)

test("holdsDoor: a body in the doorway holds the doors unless its centre is in the cab", function()
	eq(Lifts.holdsDoor(true, false), true, "in the doorway, centre outside the cab: holds them")
	eq(Lifts.holdsDoor(true, true), false, "a rider at the front edge, its body over the door line: does not")
	eq(Lifts.holdsDoor(false, false), false, "clear of the doorway (in the lobby)")
	eq(Lifts.holdsDoor(false, true), false, "clear of the doorway (in the cab)")
end)

test("aboard: any part in the cab, or the root over the cab's floor within reach (mid-jump); no root inside needed", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG) -- the cab's floor x 46.5 to 55.9, y 118.4 to 127.6
	local reach = 12 -- the tests' own
	eq(Lifts.aboard(s, true, { 57.5, 123 }, 3.8, reach), true, "an arm in the cab, the root in the doorway: aboard")
	eq(Lifts.aboard(s, false, { 50, 123 }, 3.8, reach), true, "standing in the cab")
	eq(Lifts.aboard(s, false, { 50, 123 }, 11, reach), true, "the root at a jump's top, the body over the Cab")
	eq(Lifts.aboard(s, false, { 50, 123 }, 12.5, reach), false, "past reach")
	eq(Lifts.aboard(s, false, { 50, 123 }, -1, reach), false, "under the cab's floor")
	eq(Lifts.aboard(s, false, { 57.5, 123 }, 3.8, reach), false, "in the doorway, nothing in the cab")
	eq(Lifts.aboard(s, false, { 50, 128 }, 3.8, reach), false, "inside the side wall's line")
end)

test("doorHold: a body in the doorway holds the doors max s from entering, then not till it leaves and comes back", function()
	local since, max = {}, 30 -- the tests' own cap
	eq(Lifts.doorHold(since, { "p" }, 0, max), true, "steps into the doorway: holds")
	eq(Lifts.doorHold(since, { "p" }, 29.9, max), true, "still holds just under the cap")
	eq(Lifts.doorHold(since, { "p" }, 30, max), false, "at the cap: no longer holds, though still there")
	eq(Lifts.doorHold(since, { "p", "q" }, 31, max), true, "another body arriving holds them on its own count")
	eq(Lifts.doorHold(since, { "p" }, 32, max), false, "q gone; p still capped")
	eq(since.q, nil, "a body that left is forgotten")
	eq(Lifts.doorHold(since, {}, 33, max), false, "p steps out")
	eq(Lifts.doorHold(since, { "p" }, 34, max), true, "and back in: a fresh count")
end)

test("void: a root in a shaft with no cab at its level is in the void; in the cab, the doorway or the lobby it is not", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG) -- x 46.1 to 56.9, y 118 to 128
	local reach = 12 -- the tests' own cab height
	local carZ = 20 -- the car stands at the main floor
	local levels, depth = { G = -2000, ["150"] = 0, ["151"] = 20, ["181"] = 692 }, 20 -- the tests' own
	eq(Lifts.inShaft(s, { 50, 123 }), true, "the car's middle is in the shaft")
	eq(Lifts.inShaft(s, { 56.5, 123 }), true, "on the car's sill, past the lobby wall")
	eq(Lifts.inShaft(s, { 57.5, 123 }), false, "in the landing's doorway, inside the lobby wall")
	eq(Lifts.inShaft(s, { 50, 129 }), false, "beside the shaft")
	eq(Lifts.void(s, { 50, 123 }, 23.8, carZ, reach, levels, depth), false, "standing in the cab (root 3.8 over its floor)")
	eq(Lifts.void(s, { 50, 123 }, 31, carZ, reach, levels, depth), false, "mid-jump in the cab, under its ceiling")
	eq(Lifts.void(s, { 50, 123 }, 3.8, carZ, reach, levels, depth), true, "at the lower floor's level, the cab gone up to the main floor")
	eq(Lifts.void(s, { 50, 123 }, 19, carZ, reach, levels, depth), true, "under the cab's floor: fell through")
	eq(Lifts.void(s, { 64, 123 }, 3.8, carZ, reach, levels, depth), false, "in the lobby: never")
	eq(Lifts.void(s, { 50, 123 }, 83.8, carZ, reach, levels, depth), false, "on a roof over the shaft between floors")
	eq(Lifts.void(s, { 50, 123 }, 710, carZ, reach, levels, depth), false, "on the core's roof over the top floor")
	eq(Lifts.void(s, { 50, 123 }, 680, carZ, reach, levels, depth), true, "under the top floor's landing, its cab gone")
	eq(Lifts.void(s, { 50, 123 }, -2010, carZ, reach, levels, depth), true, "in the pit under the street's landing")
end)

test("nearest: the floor whose level is nearest the root's, the lower on a tie", function()
	local levels = { G = -2700, ["150"] = 0, ["151"] = 20, ["181"] = 600 }
	eq(Lifts.nearest(levels, 3.8), "150", "just over the lower floor")
	eq(Lifts.nearest(levels, 16), "151", "nearer the main floor")
	eq(Lifts.nearest(levels, 10), "150", "midway: the lower")
	eq(Lifts.nearest(levels, -1500), "G", "falling toward the street")
	eq(Lifts.nearest(levels, 900), "181", "over the Sky Garden")
end)

test("ride: about 4 s between adjacent floors, about 9 s for the rest, either way", function()
	eq(Lifts.ride(CFG, "150", "151"), 4)
	eq(Lifts.ride(CFG, "151", "150"), 4)
	eq(Lifts.ride(CFG, "G", "150"), 9, "the street to the lower floor")
	eq(Lifts.ride(CFG, "151", "181"), 9, "the main floor to the Sky Garden")
	eq(Lifts.ride(CFG, "181", "G"), 9)
end)

test("way: a departing party's call toward to, else down, up on the lowest floor; not live or equal to is absent", function()
	local floors = { "G", "150", "151", "181" }
	eq(Lifts.way(floors, "151", "G"), -1, "down to the street")
	eq(Lifts.way(floors, "150", "181"), 1, "up to the Sky Garden")
	eq(Lifts.way(floors, "151", nil), -1, "no to: down")
	eq(Lifts.way(floors, "G", nil), 1, "the lowest floor: up")
	eq(Lifts.way(floors, "151", "151"), -1, "to the same floor: as none")
	eq(Lifts.way({ "150", "151" }, "151", "G"), -1, "to not live: as none")
	eq(Lifts.way({ "150", "151" }, "150", "G"), 1, "to not live, on the lowest floor: up")
	eq(pcall(Lifts.way, floors, "999", nil), false, "a floor not served is an error")
end)

test("toward: the way toward the car; at the floor, either way it offers (up, down on the top floor)", function()
	local floors = { "150", "151", "181" } -- the service lift's floors with 181
	eq(Lifts.toward(floors, "151", "181"), 1, "the car above")
	eq(Lifts.toward(floors, "151", "150"), -1, "the car below")
	eq(Lifts.toward(floors, "151", "151"), 1, "standing there: up")
	eq(Lifts.toward(floors, "181", "181"), -1, "standing on the top floor: down")
	eq(Lifts.toward(floors, "150", "150"), 1, "standing on the bottom floor: up")
	eq(Lifts.toward({ "150", "151" }, "151", "150"), -1, "two floors: the one way 151 offers")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("lifts tests failed: " .. table.concat(failed, "; "))
end
