-- Offline tests for the lifts' runtime geometry and ride times (phase 5o: the pure part of studio/lifts/Lifts.luau,
-- LiftGeometry's, Lifts.shaft, Lifts.depth, Lifts.cab, Lifts.board, Lifts.front, Lifts.through (on an identity landing,
-- the Building's and the G hall's), Lifts.ride, Lifts.aboard, Lifts.doorHold, the hall call ways Lifts.way and
-- Lifts.toward, the void net's Lifts.inShaft, Lifts.void and Lifts.nearest, and which floors' places are in the
-- building frame's terms, Lifts.onBuilding, with that frame's inverse turned and raised). Run
-- from the repo root:
--     luau studio/lifts/tests/lifts.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan numbers and
-- values below are the tests' own (Plan's and Kit's as typed here), and every expected value is worked out by hand.
local Lifts = require("../Lifts")
local BuildingFrame = require("../../build/BuildingFrame")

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
	SVC_LIFT = { 46, 151, 62, 162 },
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
-- the path agent's radius the cab's spots keep clear of the jambs (Kit.Npc.AgentRadius, as typed here)
local RADIUS = 2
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
	-- the first row clears the jambs: an outer spot 3 across passes a jamb (2.5 off the middle) 4 * 2.5 / 5 = 2 away
	-- at 4 in, the agent's radius; inside 9.4 deep: rows at 4 and 7 from the door line; a third at 10 is past the back
	-- wall less Step
	local six = Lifts.cab(DOORS[1], s, 6, CFG, RADIUS)
	eq(#six, 6, "a party of six")
	near(six[1][1], 51.9, "first row 4 in from 55.9")
	near(six[1][2], 126, "across, out turned a quarter: the first spot is the northmost")
	near(six[2][2], 123)
	near(six[3][2], 120)
	near(six[4][1], 48.9, "second row 3 further in, 2.4 clear of the back wall at 46.5")
	eq(#Lifts.cab(DOORS[1], s, 8, CFG, RADIUS), 6, "eight: only the six spots that fit")
	local four = Lifts.cab(DOORS[1], s, 4, CFG, RADIUS)
	near(four[4][1], 48.9, "four: the odd one behind")
	near(four[4][2], 123, "centred")
	local east = Lifts.cab(DOORS[4], Lifts.shaft(PLAN, DOORS[4], CFG), 2, CFG, RADIUS)
	near(east[1][1], 84.1, "east: 4 in from 80.1")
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

-- the least distance from point c to the segment a to b (plan points)
local function toSegment(c, a, b): number
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local t = math.clamp(((c[1] - a[1]) * dx + (c[2] - a[2]) * dy) / (dx * dx + dy * dy), 0, 1)
	return math.sqrt((a[1] + t * dx - c[1]) ^ 2 + (a[2] + t * dy - c[2]) ^ 2)
end

-- every spot of spots stands in the cab s (its inner rect), and its straight way to the doorway's middle on door's
-- line keeps RADIUS clear of both jambs (the opening's edges on the line)
local function clearsJambs(door, s, spots, what: string)
	local _, frontIn = Lifts.depth(door, s)
	local middle = Lifts.at(door, frontIn, door.mid)
	for _, p in spots do
		if p[1] <= s.inner[1] or p[1] >= s.inner[3] or p[2] <= s.inner[2] or p[2] >= s.inner[4] then
			error(string.format("%s: spot %.2f,%.2f is not in the cab", what, p[1], p[2]))
		end
		for _, a in { door.a0, door.a1 } do
			local gap = toSegment(Lifts.at(door, frontIn, a), p, middle)
			if gap < RADIUS - 1e-9 then
				error(string.format("%s: spot %.2f,%.2f passes a jamb %.2f away", what, p[1], p[2], gap))
			end
		end
	end
end

test("cab: every door's spots: the straight way to the doorway's middle clears the jambs by RADIUS", function()
	for i, door in DOORS do
		local s = Lifts.shaft(PLAN, door, CFG)
		for n = 1, 6 do
			local spots = Lifts.cab(door, s, n, CFG, RADIUS)
			eq(#spots, n, "door " .. i .. ": a party of " .. n .. " all have spots")
			clearsJambs(door, s, spots, "door " .. i .. ", " .. n)
		end
		-- a body at the cab's centre moves spots onto the fallback grid: those clear the jambs too
		local centre = { (s.inner[1] + s.inner[3]) / 2, (s.inner[2] + s.inner[4]) / 2 }
		clearsJambs(door, s, Lifts.board(door, s, 6, { centre }, CFG, RADIUS), "door " .. i .. ", board")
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
		eq(
			spotList(Lifts.board(DOORS[1], s, n, {}, CFG, RADIUS)),
			spotList(Lifts.cab(DOORS[1], s, n, CFG, RADIUS)),
			"a party of " .. n
		)
	end
end)

test(
	"board: a player on a guest's spot (the Play repro: the cab's centre); each spot taken moves to the nearest clear point",
	function()
		local s = Lifts.shaft(PLAN, DOORS[1], CFG)
		-- a party of four: front row 126, 123, 120 at x 51.9, the fourth behind at 48.9, 123. The player at 51.2, 123 is
		-- 0.7 from the front centre and 2.3 from the fourth; the front corners stand 3.08 away and stay. The front centre's
		-- nearest clear grid point (x 51.9 to 48.9, y 120 to 126, every 1.5) is 48.9, 120 (4.24 away; 48.9, 126 ties and
		-- comes later): 3.78 from the player, 3 from the corner 51.9, 120. The fourth's is then 48.9, 126, 3 away
		local four = Lifts.board(DOORS[1], s, 4, { { 51.2, 123 } }, CFG, RADIUS)
		eq(spotList(four), "51.9,126.0 48.9,120.0 51.9,120.0 48.9,126.0", "four spots, none under the player")
		for _, p in four do
			local d = math.sqrt((p[1] - 51.2) ^ 2 + (p[2] - 123) ^ 2)
			if d < CFG.SpotGap then
				error(string.format("spot %.1f,%.1f is %.2f from the player", p[1], p[2], d))
			end
		end
	end
)

test("board: no clear point left for a spot: it is dropped (that guest takes the next car)", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	-- a party of six with the player at the centre: the four corners stay; the two centre spots find no point 3 clear
	-- of the player and the corners (the middle row 50.4 is 1.5 from the corners' rows), so four board
	local six = Lifts.board(DOORS[1], s, 6, { { 51.2, 123 } }, CFG, RADIUS)
	eq(spotList(six), "51.9,126.0 51.9,120.0 48.9,126.0 48.9,120.0", "four of six")
	-- a body on every grid point: nobody boards
	local everywhere = {}
	for x = 0, 2 do
		for y = 0, 4 do
			table.insert(everywhere, { 51.9 - 1.5 * x, 120 + 1.5 * y })
		end
	end
	eq(#Lifts.board(DOORS[1], s, 2, everywhere, CFG, RADIUS), 0, "a full car")
end)

test("board: another party's spots count as taken", function()
	local s = Lifts.shaft(PLAN, DOORS[1], CFG)
	local first = Lifts.board(DOORS[1], s, 2, {}, CFG, RADIUS)
	eq(spotList(first), "51.9,124.5 51.9,121.5", "a couple, centred")
	-- a second couple boarding the same car: its own spots are the first couple's, so each moves to the nearest grid
	-- point 3 clear of both: straight behind it, 3 further in (the row at 50.4 is 2.12 or less from them)
	eq(spotList(Lifts.board(DOORS[1], s, 2, first, CFG, RADIUS)), "48.9,124.5 48.9,121.5", "behind the first couple")
end)

test("front: the first row stands FrontStep in from the lobby wall's face, the next a spot gap further", function()
	local west = Lifts.front(DOORS[1], 4, CFG)
	near(west[1][1], 61.5, "west: 3.5 in from the face at 58")
	near(west[4][1], 64.5, "second row 3 further in")
	local east = Lifts.front(DOORS[4], 1, CFG)
	near(east[1][1], 74.5, "east: 3.5 in from the face at 78")
end)

test(
	"through: the doorway's middle on the cab's door line, then the front row's middle, along the door's normal",
	function()
		local west = Lifts.through(DOORS[1], Lifts.shaft(PLAN, DOORS[1], CFG), CFG)
		eq(#west, 2, "two points")
		near(west[1][1], 55.9, "west: the cab's door line")
		near(west[2][1], 61.5, "west: the front row, 3.5 in from the face at 58")
		near(west[1][2], 123, "on door 1's middle")
		near(west[2][2], 123)
		local east = Lifts.through(DOORS[4], Lifts.shaft(PLAN, DOORS[4], CFG), CFG)
		near(east[1][1], 80.1, "east: the cab's door line, 78 + 1 + 0.1 + 1")
		near(east[2][1], 74.5, "east: the front row")
		-- the front row's middle is a party of three's middle front point
		near(Lifts.front(DOORS[4], 3, CFG)[2][2], east[2][2], "the first row's middle")
		-- every cab spot's straight way to the door line's point keeps RADIUS clear of both jambs (the line from a spot d
		-- in and o across passes a jamb, h off the middle, d * h / sqrt(d^2 + o^2) away)
		local s = Lifts.shaft(PLAN, DOORS[1], CFG)
		local h = (DOORS[1].a1 - DOORS[1].a0) / 2
		for k, p in Lifts.cab(DOORS[1], s, 6, CFG, RADIUS) do
			local d, o = math.abs(p[1] - west[1][1]), math.abs(p[2] - west[1][2])
			eq(d * h / math.sqrt(d * d + o * o) >= RADIUS - 1e-9, true, "spot " .. k .. "'s way clears the jambs")
		end
	end
)

test("through and front on three landings: the same plate points, turned and raised with each frame", function()
	-- an identity landing, the move's Building (151 at plan z 20) and the G hall's (its floor at plate z 0): the tests'
	-- own numbers, as Kit.Building and Kit.GroundHall hold them
	local landings: { { frame: BuildingFrame.Frame, z: number } } = {
		{ frame = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }, z = 20 },
		{ frame = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }, z = 20 },
		{
			frame = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -60.928, y0 = -1999.8 },
			z = 0,
		},
	}
	local door = DOORS[4]
	local points = Lifts.through(door, Lifts.shaft(PLAN, door, CFG), CFG)
	table.insert(points, Lifts.front(door, 3, CFG)[1])
	local o = Lifts.outward(door)
	for i, l in landings do
		local f = l.frame
		local world = {}
		for k, p in points do
			local wx, wy, wz = BuildingFrame.plateToWorld(f, p[1], p[2], l.z)
			world[k] = { wx, wy, wz }
			local x, y, z = BuildingFrame.worldToPlate(f, wx, wy, wz)
			near(x, p[1], "landing " .. i .. ": point " .. k .. "'s plate x")
			near(y, p[2], "landing " .. i .. ": point " .. k .. "'s plate y")
			near(z, l.z, "landing " .. i .. ": on its floor")
		end
		-- the way through runs along the door's normal turned by the frame, and keeps its plate length
		local ox, _, oz = BuildingFrame.plateVectorToWorld(f, o[1], o[2], 0)
		local dx, dz = world[2][1] - world[1][1], world[2][3] - world[1][3]
		local len = math.sqrt(dx * dx + dz * dz)
		near(len, math.abs(points[2][1] - points[1][1]), "landing " .. i .. ": the way through's length")
		near(dx / len, ox, "landing " .. i .. ": out along the turned normal (x)")
		near(dz / len, oz, "landing " .. i .. ": out along the turned normal (z)")
	end
end)

test("holdsDoor: a body in the doorway holds the doors unless its centre is in the cab", function()
	eq(Lifts.holdsDoor(true, false), true, "in the doorway, centre outside the cab: holds them")
	eq(Lifts.holdsDoor(true, true), false, "a rider at the front edge, its body over the door line: does not")
	eq(Lifts.holdsDoor(false, false), false, "clear of the doorway (in the lobby)")
	eq(Lifts.holdsDoor(false, true), false, "clear of the doorway (in the cab)")
end)

test(
	"aboard: any part in the cab, or the root over the cab's floor within reach (mid-jump); no root inside needed",
	function()
		local s = Lifts.shaft(PLAN, DOORS[1], CFG) -- the cab's floor x 46.5 to 55.9, y 118.4 to 127.6
		local reach = 12 -- the tests' own
		eq(Lifts.aboard(s, true, { 57.5, 123 }, 3.8, reach), true, "an arm in the cab, the root in the doorway: aboard")
		eq(Lifts.aboard(s, false, { 50, 123 }, 3.8, reach), true, "standing in the cab")
		eq(Lifts.aboard(s, false, { 50, 123 }, 11, reach), true, "the root at a jump's top, the body over the Cab")
		eq(Lifts.aboard(s, false, { 50, 123 }, 12.5, reach), false, "past reach")
		eq(Lifts.aboard(s, false, { 50, 123 }, -1, reach), false, "under the cab's floor")
		eq(Lifts.aboard(s, false, { 57.5, 123 }, 3.8, reach), false, "in the doorway, nothing in the cab")
		eq(Lifts.aboard(s, false, { 50, 128 }, 3.8, reach), false, "inside the side wall's line")
	end
)

test(
	"doorHold: a body in the doorway holds the doors max s from entering, then not till it leaves and comes back",
	function()
		local since, max = {}, 30 -- the tests' own cap
		eq(Lifts.doorHold(since, { "p" }, 0, max), true, "steps into the doorway: holds")
		eq(Lifts.doorHold(since, { "p" }, 29.9, max), true, "still holds just under the cap")
		eq(Lifts.doorHold(since, { "p" }, 30, max), false, "at the cap: no longer holds, though still there")
		eq(Lifts.doorHold(since, { "p", "q" }, 31, max), true, "another body arriving holds them on its own count")
		eq(Lifts.doorHold(since, { "p" }, 32, max), false, "q gone; p still capped")
		eq(since.q, nil, "a body that left is forgotten")
		eq(Lifts.doorHold(since, {}, 33, max), false, "p steps out")
		eq(Lifts.doorHold(since, { "p" }, 34, max), true, "and back in: a fresh count")
	end
)

test(
	"void: a root in a shaft with no cab at its level is in the void; in the cab, the doorway or the lobby it is not",
	function()
		local s = Lifts.shaft(PLAN, DOORS[1], CFG) -- x 46.1 to 56.9, y 118 to 128
		local reach = 12 -- the tests' own cab height
		local carZ = 20 -- the car stands at the main floor
		local levels, depth = { G = -2000, ["150"] = 0, ["151"] = 20, ["181"] = 692 }, 20 -- the tests' own
		eq(Lifts.inShaft(s, { 50, 123 }), true, "the car's middle is in the shaft")
		eq(Lifts.inShaft(s, { 56.5, 123 }), true, "on the car's sill, past the lobby wall")
		eq(Lifts.inShaft(s, { 57.5, 123 }), false, "in the landing's doorway, inside the lobby wall")
		eq(Lifts.inShaft(s, { 50, 129 }), false, "beside the shaft")
		eq(
			Lifts.void(s, { 50, 123 }, 23.8, carZ, reach, levels, depth),
			false,
			"standing in the cab (root 3.8 over its floor)"
		)
		eq(Lifts.void(s, { 50, 123 }, 31, carZ, reach, levels, depth), false, "mid-jump in the cab, under its ceiling")
		eq(
			Lifts.void(s, { 50, 123 }, 3.8, carZ, reach, levels, depth),
			true,
			"at the lower floor's level, the cab gone up to the main floor"
		)
		eq(Lifts.void(s, { 50, 123 }, 19, carZ, reach, levels, depth), true, "under the cab's floor: fell through")
		eq(Lifts.void(s, { 64, 123 }, 3.8, carZ, reach, levels, depth), false, "in the lobby: never")
		eq(
			Lifts.void(s, { 50, 123 }, 83.8, carZ, reach, levels, depth),
			false,
			"on a roof over the shaft between floors"
		)
		eq(Lifts.void(s, { 50, 123 }, 710, carZ, reach, levels, depth), false, "on the core's roof over the top floor")
		eq(
			Lifts.void(s, { 50, 123 }, 680, carZ, reach, levels, depth),
			true,
			"under the top floor's landing, its cab gone"
		)
		eq(Lifts.void(s, { 50, 123 }, -2010, carZ, reach, levels, depth), true, "in the pit under the street's landing")
	end
)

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

test(
	"way: a departing party's call toward to, else down, up on the lowest floor; not live or equal to is absent",
	function()
		local floors = { "G", "150", "151", "181" }
		eq(Lifts.way(floors, "151", "G"), -1, "down to the street")
		eq(Lifts.way(floors, "150", "181"), 1, "up to the Sky Garden")
		eq(Lifts.way(floors, "151", nil), -1, "no to: down")
		eq(Lifts.way(floors, "G", nil), 1, "the lowest floor: up")
		eq(Lifts.way(floors, "151", "151"), -1, "to the same floor: as none")
		eq(Lifts.way({ "150", "151" }, "151", "G"), -1, "to not live: as none")
		eq(Lifts.way({ "150", "151" }, "150", "G"), 1, "to not live, on the lowest floor: up")
		eq(pcall(Lifts.way, floors, "999", nil), false, "a floor not served is an error")
	end
)

test("toward: the way toward the car; at the floor, either way it offers (up, down on the top floor)", function()
	local floors = { "150", "151", "181" } -- the service lift's floors with 181
	eq(Lifts.toward(floors, "151", "181"), 1, "the car above")
	eq(Lifts.toward(floors, "151", "150"), -1, "the car below")
	eq(Lifts.toward(floors, "151", "151"), 1, "standing there: up")
	eq(Lifts.toward(floors, "181", "181"), -1, "standing on the top floor: down")
	eq(Lifts.toward(floors, "150", "150"), 1, "standing on the bottom floor: up")
	eq(Lifts.toward({ "150", "151" }, "151", "150"), -1, "two floors: the one way 151 offers")
end)

test(
	"onBuilding: the Building's two floors are in its frame's terms, the street, the Sky Garden and towers the site's",
	function()
		local cfg = { BuildingFloors = { ["150"] = true, ["151"] = true } } -- Kit.Lifts' as typed here
		eq(Lifts.onBuilding(cfg, "150"), true, "the lower floor")
		eq(Lifts.onBuilding(cfg, "151"), true, "the main floor")
		eq(Lifts.onBuilding(cfg, "G"), false, "the street")
		eq(Lifts.onBuilding(cfg, "181"), false, "the Sky Garden")
		eq(Lifts.onBuilding(cfg, "TowerLobby"), false, "a tower bank's floor")
		-- a turned, raised frame (the move's): a root on the main floor comes back to its plate point through the
		-- frame, while the street's root stays on the site's terms (x, -z, y), which the frame would turn
		local frame: BuildingFrame.Frame =
			{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
		local wx, wy, wz = BuildingFrame.plateToWorld(frame, 61.5, 120.25, 20)
		local x, y, z = BuildingFrame.worldToPlate(frame, wx, wy, wz)
		near(x, 61.5, "main floor x")
		near(y, 120.25, "main floor y")
		near(z, 20, "main floor z")
		local gx, gy = BuildingFrame.worldToPlate(frame, 1460.116, -600, -231.491)
		near(gx, 68, "the site anchor is the plate anchor in the frame's terms")
		near(gy, 134, "the site anchor's y")
		eq(gx == 1460.116, false, "the frame would move a street point off its site x")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("lifts tests failed: " .. table.concat(failed, "; "))
end
