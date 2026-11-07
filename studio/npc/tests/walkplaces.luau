-- Offline tests for where the house's walkers are sent: a post's stand along its side (PostSlots), an arriving party's
-- lift cars and spots (ArriveSpots), a stand moved off a spot with no room (StandSearch), the lift door passage a
-- guard walks out through (the lifts' pure door formulas, studio/lifts/Lifts.luau) and its exit point in the hall
-- (GuardExits), the order a party takes its greeting places in and when a visit's star walks to its own (FillOrder),
-- when a leaving party starts its gather (WaitHold), and the line a walk that finally gives up warns, once after its
-- caller's last try, with its floor (WalkFail). Run from the repo root:
--     luau studio/npc/tests/walkplaces.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan numbers are
-- Plan's, typed here as the tests' own, and every expected value is worked out by hand from them.
local PostSlots = require("../PostSlots")
local ArriveSpots = require("../ArriveSpots")
local StandSearch = require("../StandSearch")
local Lifts = require("../../lifts/Lifts")
local GuardExits = require("../GuardExits")
local FillOrder = require("../FillOrder")
local WaitHold = require("../WaitHold")
local WalkFail = require("../WalkFail")
local NpcSense = require("../NpcSense")
local HouseRules = require("../HouseRules")

-- ---------------------------------------------------------------- harness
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

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local EPS = 1e-6

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function dist(p: { number }, q: { number }): number
	return math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
end

-- whether a box room wide about p overlaps a plan rect { x0, y0, x1, y1 } (touching edges do not)
local function overlaps(p: { number }, room: number, r: { number }): boolean
	local h = room / 2
	return p[1] + h > r[1] and p[1] - h < r[3] and p[2] + h > r[2] and p[2] - h < r[4]
end

-- ---------------------------------------------------------------- PostSlots: the kitchen pass's stations
-- Plan.KITCHEN_PASS { 6, 164, 36, 168 }; the stations stand on its north side, Kit.Npc.AisleGap (Plan.CLEAR_AISLE / 2,
-- 3) out: the line y 171 from x 6 to 36. The dining booth Plan.BOOTHS_NORTH[1] (centre 9.5, 176, six seats, turned
-- 270) has the footprint x 3.5 to 15.5, y 168 to 184 (render_plan's booth_bbox): it stands against the pass's north
-- face. The Pass pickup (the side's middle, x 21) is given out first; then the six Station servers in roster order,
-- slot k of 6 at base k / 7 (HouseRules.slotApart: 30 / 7 >= 4), each trying the path agent's room (4: 2 *
-- Kit.Npc.AgentRadius) then a body's (2: Kit.Npc.StandRoom), apart max(room, 2), in StandRoom steps (2 / 30 in t).
local PASS_A, PASS_B = { 6, 171 }, { 36, 171 }
local BOOTH = { 3.5, 168, 15.5, 184 }
local PICKUP = { 21, 171 }
local LENGTH, STAND_ROOM, AGENT_ROOM, STATIONS = 30, 2, 4, 6

local function placeStations(): { { number } | false }
	local given = { PICKUP }
	local out: { { number } | false } = {}
	for k = 1, STATIONS do
		local got: { number }? = nil
		for _, room in { AGENT_ROOM, STAND_ROOM } do
			local t = PostSlots.pick(
				PASS_A,
				PASS_B,
				k / 7,
				math.max(room, STAND_ROOM),
				STAND_ROOM / LENGTH,
				given,
				function(p)
					return not overlaps(p, room, BOOTH)
				end
			)
			if t ~= nil then
				got = PostSlots.pointAt(PASS_A, PASS_B, t)
				break
			end
		end
		out[k] = if got ~= nil then got else false
		if got ~= nil then
			table.insert(given, got)
		end
	end
	return out
end

test("PostSlots: all six stations on the pass's north side find clear floor beside the booth", function()
	-- a grid anchored on each base alone left the sixth with none: by then every grid point lay within a body of a
	-- station or the pickup, while 4.3-stud gaps stood between them
	local got = placeStations()
	for k = 1, STATIONS do
		local p = got[k]
		if p == false then
			error("station " .. k .. " found no clear floor")
		end
	end
end)

test(
	"PostSlots: the stations by hand: the path agent's room for three, a body's for the rest, the booth left clear",
	function()
		local got = placeStations()
		-- with room 4 the free line is x 17.5 (the booth's east face 15.5 and half the room) to 36, at least 4 from the
		-- pickup at 21: x 25 to 36. Station 1 (base 10.29): the nearest free candidate is the pickup's apart point 25;
		-- station 2 (base 14.57) the next apart point, 29; station 3 (base 18.86) 33. Station 4 (base 23.14) has no x 4
		-- clear of 21, 25, 29 and 33 left, so room 2: its nearest free candidate is 23 (2 from 21 and 25); station 5 (base
		-- 27.43) 27; station 6 (base 31.71) 31
		local want = { 25, 29, 33, 23, 27, 31 }
		for k, x in want do
			local p = got[k]
			if p == false then
				error("station " .. k .. " found no clear floor")
			else
				near(p[1], x, "station " .. k .. "'s x")
				near(p[2], 171, "station " .. k .. "'s y")
			end
		end
	end
)

test("PostSlots: candidates are nearest base first, within the side, with gap middles and apart points", function()
	-- a side 10 long, base 0.5, step 0.25 (2.5 studs), one given point at t 0.2 (x 2), apart 2 (0.2 in t)
	local c = PostSlots.candidates({ 0, 0 }, { 10, 0 }, 0.5, 2, 0.25, { { 2, 0 } })
	near(c[1], 0.5, "base first")
	for _, t in c do
		if t < 0 or t > 1 then
			error("a candidate off the side: " .. t)
		end
	end
	local has = function(x: number): boolean
		for _, t in c do
			if math.abs(t - x) < EPS then
				return true
			end
		end
		return false
	end
	eq(has(0.4), true, "the given point's apart point east (0.2 + 0.2)")
	eq(has(0.6), true, "the middle of the gap from the given point to the side's end ((0.2 + 1) / 2)")
	eq(has(0.1), true, "the middle of the gap from the side's start to the given point")
end)

test("PostSlots: nil when nothing on the side is clear", function()
	eq(
		PostSlots.pick({ 0, 0 }, { 10, 0 }, 0.5, 2, 0.2, {}, function()
			return false
		end),
		nil,
		"no clear place"
	)
end)

-- ---------------------------------------------------------------- ArriveSpots: a party bigger than a car
-- A passenger car holds six spots (Lifts.cab: two rows of three); a whole idol group's visit is twelve (Kit.Celeb's
-- UNBROKEN: five members, four bodyguards, two managers and a stylist).
test("ArriveSpots.assign: twelve guests over two six-spot cars, no spot twice", function()
	local places = ArriveSpots.assign({ 6, 6 }, 12)
	local seen = {}
	for k = 1, 12 do
		local p = places[k]
		if p == nil then
			error("guest " .. k .. " has no spot")
		end
		local key = p.ticket .. ":" .. p.spot
		eq(seen[key], nil, "guest " .. k .. "'s spot " .. key .. " shared")
		seen[key] = true
	end
	eq(places[6].ticket, 1, "guest 6 in the first car")
	eq(places[6].spot, 6, "guest 6's spot")
	eq(places[7].ticket, 2, "guest 7 in the second car")
	eq(places[7].spot, 1, "guest 7's spot")
end)

test("ArriveSpots.assign: guests past the last spot get none, never a shared one", function()
	-- the rule before: spots[(k - 1) % #spots + 1] set guest 7 onto guest 1's spot
	local places = ArriveSpots.assign({ 6 }, 12)
	eq(places[6] ~= nil, true, "guest 6 has a spot")
	for k = 7, 12 do
		eq(places[k], nil, "guest " .. k)
	end
	eq(ArriveSpots.short({ 6 }, 12), 6, "short")
	eq(ArriveSpots.short({ 6, 6 }, 12), 0, "two cars hold everyone")
	eq(ArriveSpots.short({ 6, 6 }, 4), 0, "fewer guests than spots")
end)

test("ArriveSpots.join: the cars' spots in order, aboard any car, carAt, and every car opened and done", function()
	local opened, done = {}, {}
	local function ticket(car: string, spots: { string }, x0: number, x1: number): ArriveSpots.Ticket<string, number>
		return {
			floor = "151",
			car = car,
			spots = spots,
			ready = nil,
			open = function(): boolean
				opened[car] = true
				return car ~= "Lift5"
			end,
			aboard = function(x: number): boolean
				return x >= x0 and x <= x1
			end,
			done = function()
				done[car] = true
			end,
		}
	end
	local j = ArriveSpots.join({ ticket("Lift2", { "a", "b" }, 0, 10), ticket("Lift5", { "c" }, 20, 30) })
	eq(j.floor, "151", "floor")
	eq(j.car, "Lift2", "the first car")
	eq(table.concat(j.spots, ","), "a,b,c", "spots")
	eq(j.aboard(5), true, "aboard the first")
	eq(j.aboard(25), true, "aboard the second")
	eq(j.aboard(15), false, "between them")
	eq(j.carAt(25), "Lift5", "carAt")
	eq(j.carAt(15), nil, "carAt off both")
	eq(j.open(), false, "one car did not open")
	eq(opened.Lift2 and opened.Lift5, true, "both asked to open, after one said no")
	j.done()
	eq(done.Lift2 and done.Lift5, true, "both done")
end)

-- ---------------------------------------------------------------- the lift door passage
-- The east bank's middle door (Lifts.doors(Plan)[5]): Plan.LOBBY { 58, 118, 78, 150 }, LOBBY_WALL 1, LIFT_SIZE 10,
-- LIFT_DOOR 5, LIFT_PITCH 10.5: its wall's hall face x 78, inward -1, the opening y 131 to 136, middle 133.5. Its car
-- (Lifts.shaft, Kit.Lifts CarGap 0.1, CarWall 0.4, CarFront 1): front face x 79.1, the door line (frontIn) x 80.1, so
-- the passage a body walks through runs x 78 to 80.1. Lifts.front (FrontStep 3.5: AgentRadius 2 + SpotGap 3 / 2;
-- SpotGap 3, SpotRow 3) puts four points at x 74.5 (y 136.5, 133.5, 130.5) and x 71.5 (y 133.5).
local PLAN = {
	LOBBY = { 58, 118, 78, 150 },
	LOBBY_WALL = 1,
	LIFT_SIZE = 10,
	LIFT_DOOR = 5,
	LIFT_PITCH = 10.5,
	LIFTS_PER_BANK = 3,
	CORE = { 44, 116, 92, 164 },
	CORE_WALL = 2,
	SVC_LIFT = { 46, 151, 62, 162 }, -- not read by these doors; Lifts' Plan type has it
}
local CAR = { CarGap = 0.1, CarWall = 0.4, CarFront = 1 }
local FRONT = { FrontStep = 3.5, SpotGap = 3, SpotRow = 3 }

test("lift exit: a leader just out of its cab still stands in the door passage (the guards' old goal)", function()
	local door = Lifts.doors(PLAN)[5]
	eq(door.face, 78, "the hall face")
	eq(door.a0, 131, "the opening's south jamb")
	local s = Lifts.shaft(PLAN, door, CAR)
	near(s.frontIn, 80.1, "the door line")
	-- a root at x 80 (y the door's middle) is not over the cab's floor, so its party reads it as out of the car
	local root = { 80, 133.5 }
	eq(root[1] >= s.inner[1] and root[1] <= s.inner[3], false, "not over the cab's floor")
	eq(root[1] > door.face and root[1] < s.frontIn, true, "between the hall face and the door line")
end)

test("lift exit: Lifts.front's points stand in the hall, a body clear of the passage, none shared", function()
	local door = Lifts.doors(PLAN)[5]
	local pts = Lifts.front(door, 4, FRONT)
	local want = { { 74.5, 136.5 }, { 74.5, 133.5 }, { 74.5, 130.5 }, { 71.5, 133.5 } }
	for k, w in want do
		near(pts[k][1], w[1], "exit " .. k .. "'s x")
		near(pts[k][2], w[2], "exit " .. k .. "'s y")
		-- the hall face is x 78 and the hall lies west: a body (half StandRoom) is clear of the passage
		eq(pts[k][1] + STAND_ROOM / 2 < door.face, true, "exit " .. k .. " clear of the passage")
		for j = 1, k - 1 do
			eq(dist(pts[k], pts[j]) >= STAND_ROOM, true, "exits " .. j .. " and " .. k .. " apart")
		end
	end
end)

-- ---------------------------------------------------------------- StandSearch: a guard's stand at a terrace grill
-- TerraceGrill_162_64 (Plan.TERRACE_X 162, y 64; render_plan's grill_table rot=True, six seats): its top x 159 to 165,
-- y 58 to 70 (TABLE_DEPTH 6, SEAT_PITCH 4 times 3); patio heaters x 161.2 to 162.8 at y 53.2 to 54.8 and 73.2 to 74.8.
-- Its seats stand at y 60, 64, 68, so CelebRules.tableRect (SeatInset 1.8) gives y 61.8 to 66.2, and the south guard's
-- stand (TableGap 4.3: CHAIR_GAP 0.8 + CHAIR_DEPTH 2 + SpotGap 3 / 2) is at (162, 57.5), facing south: a body's room
-- there (StandRoom 2) overlaps the top by half a stud.
local TOP = { 159, 58, 165, 70 }
local HEATERS = { { 161.2, 53.2, 162.8, 54.8 }, { 161.2, 73.2, 162.8, 74.8 } }
local function clearOfGrill(p: { number }): boolean
	if overlaps(p, STAND_ROOM, TOP) then
		return false
	end
	for _, h in HEATERS do
		if overlaps(p, STAND_ROOM, h) then
			return false
		end
	end
	return true
end

test("StandSearch: the south guard's stand overlaps the grill's top", function()
	eq(clearOfGrill({ 162, 57.5 }), false, "the stand as Celeb gives it")
end)

test("StandSearch.find: a step out and across to the first clear floor", function()
	-- one step (StandRoom) out: (162, 55.5) meets the south heater; across: (160, 57.5) and (164, 57.5) meet the top;
	-- the diagonals next, the lower j first: (160, 55.5) is clear
	local p = StandSearch.find({ 162, 57.5 }, { 0, -1 }, STAND_ROOM, 2, clearOfGrill)
	if p == nil then
		error("no clear floor found")
	end
	near(p[1], 160, "x")
	near(p[2], 55.5, "y")
end)

-- GrillTable_102_220 and its pair at x 138 (Plan.NORTH_ROOMS' { 94, 144, 102 } and NORTH_ROOM_EXTRA_TABLES' 138, y 220,
-- both tables taken together by a group's visit): the east table's bbox x 134 to 142, y 214.7 to 225.3, the room's east
-- wall from x 143.2 (ROOM_WALL 0.8). The pair's seats at x 100 to 140 and SeatInset 1.8 give a rect to x 138.2, so the
-- east guard's stand (TableGap 4.3) is at (142.5, 220), facing east: its only floor is back along the table, past the
-- chairs.
local PAIR_EAST = { 134, 214.7, 142, 225.3 }
-- the room's east wall, and the floor past it, which clearStand's sight check turns down
local ROOM_EAST_WALL = { 143.2, 204, 160, 235 }
local function clearOfRoomEnd(room: number): (p: { number }) -> boolean
	return function(p: { number }): boolean
		return not overlaps(p, room, PAIR_EAST) and not overlaps(p, room, ROOM_EAST_WALL)
	end
end

test(
	"StandSearch.find: a table's end at a wall: back along it and past its chairs, with the path agent's room",
	function()
		eq(clearOfRoomEnd(STAND_ROOM)({ 142.5, 220 }), false, "the stand as Celeb gives it")
		eq(
			StandSearch.find({ 142.5, 220 }, { 1, 0 }, STAND_ROOM, 2, clearOfRoomEnd(STAND_ROOM)),
			nil,
			"2 steps: no floor"
		)
		-- one step back and four across, the lower j first: the nearest with a 4 wide box clear of the chairs and the wall
		local p = StandSearch.find({ 142.5, 220 }, { 1, 0 }, STAND_ROOM, 4, clearOfRoomEnd(4))
		if p == nil then
			error("no clear floor found")
		end
		near(p[1], 140.5, "x")
		near(p[2], 212, "y")
	end
)

test("StandSearch.near: nearest first, out before across before back, never the spot itself", function()
	local list = StandSearch.near({ 0, 0 }, { 0, -2 }, 1, 1)
	eq(#list, 8, "i and j -1 to 1, less the spot itself")
	near(list[1][2], -1, "one step out first")
	near(list[1][1], 0, "straight out")
	near(list[4][2], 1, "one step back after the steps across")
	for _, p in list do
		eq(p[1] == 0 and p[2] == 0, false, "never the spot itself")
	end
	eq(#StandSearch.near({ 0, 0 }, { 0, 0 }, 1, 1), 0, "no direction")
end)

-- ---------------------------------------------------------------- GuardExits: a guard's exit point in the lift hall
-- The lift halls' pieces as HouseRules.liftHall gives them (Circulation.lobbyPieces' layouts Kit.LiftHall.Console 150
-- and 151, the main floor's spawn pad Plan.LOBBY_SPAWN 68, 138 with Kit.Detail.SPAWN 6, and the staff teleport's
-- landing Kit.Lifts.Teleport 61.5, 134 as a point; printed by tests/waiting.luau's plot mode): the benches on the last
-- pier of each lift wall, a console and planters on 150, a console and the vitrine on 151. The hall's floor is
-- Plan.LOBBY less Kit.LiftHall.CLAD_D (0.1) each side. Clear is Kit.Npc.Waiting.Clear (Kit.House.AgentRadius, 2);
-- ExitLines 2; FrontStep 3.5.
local BENCHES = { { 58, 136.5, 59.6, 141 }, { 76.4, 136.5, 78, 141 } }
local TELEPORT = { 61.5, 134, 61.5, 134 }
local HALL_PIECES: { [string]: { { number } } } = {
	["150"] = {
		BENCHES[1],
		BENCHES[2],
		{ 64, 148.5, 72, 150 },
		{ 76, 148, 78, 150 },
		{ 58, 148, 60, 150 },
		TELEPORT,
	},
	["151"] = {
		BENCHES[1],
		BENCHES[2],
		{ 59, 148.5, 66, 150 },
		{ 76, 147, 78, 150 },
		{ 65, 135, 71, 141 },
		TELEPORT,
	},
}
local HALL_RECT = { 58.1, 118.1, 77.9, 149.9 }
local CLEAR, EXIT_LINES = 2, 2

local function exitsFor(door: any, floor: string, n: number): { { number } }
	local step = FRONT.FrontStep
	local out = Lifts.outward(door)
	local rows =
		GuardExits.rows(GuardExits.depth(HALL_RECT, out, Lifts.at(door, door.face, door.mid)), step, step, CLEAR)
	return GuardExits.points(Lifts.front(door, EXIT_LINES, FRONT), out, step, rows, n, function(q)
		return GuardExits.clearOf(q, HALL_PIECES[floor], HALL_RECT, CLEAR)
	end)
end

test("GuardExits: the old exits (Lifts.front for every guard) put a third guard by the east bench on 151", function()
	-- door 5's third front point (74.5, 136.5) is 1.9 from the east bench's face (x 76.4), under Clear
	local pts = Lifts.front(Lifts.doors(PLAN)[5], 3, FRONT)
	near(pts[1][1], 74.5, "the third guard's x")
	near(pts[1][2], 136.5, "the third guard's y")
	eq(GuardExits.clearOf(pts[1], HALL_PIECES["151"], HALL_RECT, CLEAR), false, "clear of the bench")
end)

test("GuardExits: the first two front points of every door clear every lobby piece but the teleport landing", function()
	for _, floor in { "150", "151" } do
		for i, door in Lifts.doors(PLAN) do
			local clear = 0
			for _, p in Lifts.front(door, EXIT_LINES, FRONT) do
				if GuardExits.clearOf(p, HALL_PIECES[floor], HALL_RECT, CLEAR) then
					clear += 1
				end
			end
			-- door 2's second point (61.5, 135) stands a stud from the staff teleport's landing (61.5, 134)
			eq(clear, if i == 2 then 1 else 2, floor .. " door " .. i .. "'s clear front points")
		end
	end
end)

test("GuardExits: four guards on every door of 150 and 151 each find a clear point, a body apart", function()
	for _, floor in { "150", "151" } do
		for i, door in Lifts.doors(PLAN) do
			local pts = exitsFor(door, floor, 4)
			eq(#pts, 4, floor .. " door " .. i .. "'s exits")
			for k, p in pts do
				eq(GuardExits.clearOf(p, HALL_PIECES[floor], HALL_RECT, CLEAR), true, "exit " .. k .. " clear")
				-- in the hall, a body clear of the door passage
				eq((door.face - p[1]) * door.inward < -STAND_ROOM / 2, true, "exit " .. k .. " off the passage")
				for j = 1, k - 1 do
					eq(dist(p, pts[j]) >= STAND_ROOM, true, "exits " .. j .. " and " .. k .. " apart")
				end
			end
		end
	end
end)

test("GuardExits: door 5 on 151 by hand: its two lines, then a FrontStep out on each", function()
	-- the front points (74.5, 135) and (74.5, 132), then x 71 on the same lines: (71, 135) meets the spawn pad's
	-- corner (65 to 71, 135 to 141), so the second row's second line (71, 132) is next, then the third row's (67.5, 132)
	local pts = exitsFor(Lifts.doors(PLAN)[5], "151", 4)
	local want = { { 74.5, 135 }, { 74.5, 132 }, { 71, 132 }, { 67.5, 132 } }
	for k, w in want do
		near(pts[k][1], w[1], "exit " .. k .. "'s x")
		near(pts[k][2], w[2], "exit " .. k .. "'s y")
	end
	-- on 150 (no spawn pad) the second row takes both lines
	local lower = exitsFor(Lifts.doors(PLAN)[5], "150", 4)
	near(lower[3][1], 71, "150 exit 3's x")
	near(lower[3][2], 135, "150 exit 3's y")
	near(lower[4][1], 71, "150 exit 4's x")
	near(lower[4][2], 132, "150 exit 4's y")
end)

test("GuardExits.rows and depth: the hall's 19.9 from the west wall holds five rows a FrontStep apart", function()
	local door = Lifts.doors(PLAN)[1]
	local depth = GuardExits.depth(HALL_RECT, Lifts.outward(door), Lifts.at(door, door.face, door.mid))
	near(depth, 19.9, "the hall's depth from the west wall's face (58) to the floor's east edge (77.9)")
	-- rows at 3.5, 7, 10.5, 14, 17.5 from the wall: the last 2.4 short of the far edge, over Clear
	eq(GuardExits.rows(depth, 3.5, 3.5, CLEAR), 5, "rows")
	eq(GuardExits.rows(4, 3.5, 3.5, CLEAR), 0, "no room for one")
end)

-- ---------------------------------------------------------------- FillOrder: the greeting's rows by the host desk
-- HouseRules.greetSpot: the core door's middle (Plan.CORE_DOOR 62 to 74: 68) and the host's post (Plan.HOST_DESK's
-- south side, x 79), halved: x 73.5, Kit.Npc.GreetGap (5) south of the core's south face (Plan.CORE[2], 116): y 111,
-- rows stepping south (0, -1). Kit.Npc.PartyGap (Kit.Lifts.SpotGap, 3) apart, PartyRow 3 to a row. The guests come out
-- of the core door at (68, 116), about in member order.
local GREET_AT, GREET_DIR, GREET_FROM = { 73.5, 111 }, { 0, -1 }, { 68, 116 }
local PARTY_GAP, PARTY_ROW = 3, 3

-- the distance from p to the segment a..b
local function segDist(p: { number }, a: { number }, b: { number }): number
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local len2 = dx * dx + dy * dy
	local t = if len2 > 0 then math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / len2, 0, 1) else 0
	return dist(p, { a[1] + dx * t, a[2] + dy * t })
end

-- the members (in arrival order) whose straight way in from the door passes within a body (StandRoom, centre to
-- centre) of a place taken before theirs
local function walledIn(places: { { number } }, arrival: { number }): { number }
	local out = {}
	for i, k in arrival do
		for j = 1, i - 1 do
			if segDist(places[arrival[j]], GREET_FROM, places[k]) < STAND_ROOM then
				table.insert(out, k)
				break
			end
		end
	end
	return out
end

test(
	"FillOrder: a party of six in member order walks its second row in through its first (the stuck greeting)",
	function()
		local guards = { false, false, false, false, false, false }
		local places = HouseRules.guardsBehind(guards, GREET_AT, GREET_DIR, PARTY_GAP, PARTY_ROW)
		near(places[5][1], 73.5, "member 5's x")
		near(places[5][2], 108, "member 5 in the second row")
		-- member 5's way from (68, 116) to (73.5, 108) passes 0.77 from member 1's (70.5, 111)
		eq(#walledIn(places, { 1, 2, 3, 4, 5, 6 }) > 0, true, "someone walks into a standing row")
	end
)

test("FillOrder.byGroup: the farthest places first, nobody walks through a standing body", function()
	local guards = { false, false, false, false, false, false }
	local places = FillOrder.byGroup(
		HouseRules.guardsBehind(guards, GREET_AT, GREET_DIR, PARTY_GAP, PARTY_ROW),
		guards,
		GREET_FROM
	)
	eq(#walledIn(places, { 1, 2, 3, 4, 5, 6 }), 0, "walled in")
	-- the leader takes the farthest place, (76.5, 108)
	near(places[1][1], 76.5, "the leader's x")
	near(places[1][2], 108, "the leader's y")
end)

-- a visit's places with its star (member 1) at the front centre, and every member's way in clear of the places taken
-- before it, the star walking last (its guards first: their rows are farthest, then its guests, farthest first)
local function visitPlaces(guards: { boolean }): { { number } }
	return FillOrder.byGroup(
		HouseRules.guardsBehind(guards, GREET_AT, GREET_DIR, PARTY_GAP, PARTY_ROW),
		guards,
		GREET_FROM,
		1,
		GREET_AT
	)
end

-- the members in arrival order: the guards, then the guests, then the star (member 1)
local function starLast(guards: { boolean }): { number }
	local out = {}
	for _, which in { true, false } do
		for k = 2, #guards do
			if guards[k] == which then
				table.insert(out, k)
			end
		end
	end
	table.insert(out, 1)
	return out
end

test("FillOrder.byGroup: a visit's star at the front centre, walking last; no way in meets a standing body", function()
	-- a star, two bodyguards and three guests: the guards' rows stand behind the guests'
	local guards = { false, true, true, false, false, false }
	local places = visitPlaces(guards)
	near(places[1][1], 73.5, "the star's x (the front centre)")
	near(places[1][2], 111, "the star's y (the front row)")
	eq(#walledIn(places, starLast(guards)), 0, "walled in (the star included)")
	for _, k in { 2, 3 } do
		eq(places[k][2] < 108 + EPS, true, "guard " .. k .. " behind the guests' row")
	end
	-- the star's way from the door (68, 116) to (73.5, 111) passes the front row's door-side place (70.5, 111) 2.02
	-- off, past StandRoom (2)
	eq(segDist({ 70.5, 111 }, GREET_FROM, places[1]) >= STAND_ROOM, true, "the star clears (70.5, 111)")
end)

test("FillOrder.byGroup: smaller visits: the star at the front centre, last, nobody walled in", function()
	-- a star, one guard and two guests; a star and two guards; a star and one guest (an even row: the centre's tie goes
	-- to the place nearer the door)
	for _, case in
		{
			{ guards = { false, true, false, false }, at = { 73.5, 111 } },
			{ guards = { false, true, true }, at = { 73.5, 111 } },
			{ guards = { false, false }, at = { 72, 111 } },
		}
	do
		local places = visitPlaces(case.guards)
		local what = #case.guards .. " members"
		near(places[1][1], case.at[1], what .. ": the star's x")
		near(places[1][2], case.at[2], what .. ": the star's y")
		eq(#walledIn(places, starLast(case.guards)), 0, what .. ": walled in")
	end
end)

test("FillOrder.starGoes: a held star goes once the rest stand, or at its limit", function()
	eq(FillOrder.starGoes({ true, true, true }, 0, 12), true, "all done")
	eq(FillOrder.starGoes({ true, false, true }, 3, 12), false, "one still walking")
	eq(FillOrder.starGoes({ true, false, true }, 12, 12), true, "the limit")
	eq(FillOrder.starGoes({}, 0, 12), true, "nobody else")
end)

test("FillOrder.farFirst: ties keep the lower index first", function()
	local order = FillOrder.farFirst({ { 1, 0 }, { -1, 0 }, { 2, 0 } }, { 0, 0 })
	eq(table.concat(order, ","), "3,1,2", "order")
end)

-- ---------------------------------------------------------------- WaitHold: a leaving party's gather
-- The main floor's lift hall has ten waiting spots (tests/waiting.luau's SPOTS 151); the largest party is six
-- (Kit.Npc.PartySizes); Kit.Npc.Waiting.Hold is Kit.Npc.LiftWait (30).
test(
	"WaitHold.ready: a party of six with four spots free stays put until there are six, or the hold runs out",
	function()
		eq(WaitHold.ready(4, 6, 10, 0, 30), false, "four free")
		eq(WaitHold.ready(6, 6, 10, 5, 30), true, "six free")
		eq(WaitHold.ready(4, 6, 10, 30, 30), true, "the hold over: it gathers on what is free")
		eq(WaitHold.ready(10, 12, 10, 0, 30), true, "a party larger than the hall: every spot free")
		eq(WaitHold.ready(9, 12, 10, 0, 30), false, "a party larger than the hall: one spot held")
	end
)

-- ---------------------------------------------------------------- WalkFail: the line a walk that gave up warns
test("WalkFail.near: bodies within reach of a point, its edge included", function()
	eq(WalkFail.near({ { 0, 0 }, { 4, 0 }, { 4.01, 0 }, { 3, 3 } }, { 0, 0 }, 4), 2, "within 4")
end)

test("NpcSense.folderBodies: every model with a root in the folders, the walker left out", function()
	local function body(at: number?): any
		local root = if at ~= nil
			then {
				Position = at,
				IsA = function(): boolean
					return true
				end,
			}
			else nil
		return {
			FindFirstChild = function(): any
				return root
			end,
		}
	end
	local walker = body(1)
	local function folder(children: { any }): any
		return {
			GetChildren = function(): { any }
				return children
			end,
		}
	end
	local out = NpcSense.folderBodies({ folder({ walker, body(2) }), folder({ body(3), body(nil) }) }, walker)
	eq(#out, 2, "the two others with a root")
	eq(out[1], 2, "the first folder's other")
	eq(out[2], 3, "the second folder's")
end)

test("WalkFail.line: a Stuck walk names its waypoint, a NoPath walk the goal", function()
	local stuck = WalkFail.line({
		name = "ServerLowerB",
		why = "Stuck",
		at = { 45.9, 211.3 },
		goal = { 63.1, 167.0 },
		index = 3,
		count = 9,
		waypoint = { 41, 205 },
		bodies = 2,
		reach = 4,
		formation = WalkFail.Formation.Alone,
		floor = "150",
		retries = 0,
		stepOut = false,
	})
	eq(
		stuck,
		"NpcWalk: ServerLowerB Stuck at plan 45.9,211.3 to 63.1,167.0: waypoint 3 of 9 at plan 41.0,205.0, "
			.. "2 bodies within 4.0 of it, formation Alone, floor 150, 0 retries, no step out",
		"Stuck"
	)
	local noPath = WalkFail.line({
		name = "Ara",
		why = "NoPath",
		at = { 177.8, 163.6 },
		goal = { 152, 171.5 },
		bodies = 0,
		reach = 4,
		formation = WalkFail.Formation.Released,
		retries = 2,
		stepOut = true,
	})
	eq(
		noPath,
		"NpcWalk: Ara NoPath at plan 177.8,163.6 to 152.0,171.5: no waypoint (no path), 0 bodies within 4.0 of the "
			.. "goal, formation Released, floor none, 2 retries, stepped out",
		"NoPath"
	)
end)

-- a caller's tries (LifeWalk.go's: a NoPath tried again, anything else ends it) over scripted walk results, each
-- { arrived, why, fail }, and the lines it warns: one per walk at most, after its last try (WalkFail.outcome). The
-- walker's floor is HouseRules.floorNear's over these test floors (a storey apart, the band a storey), as report's
local FLOORS = { ["150"] = { z = 0 }, ["151"] = { z = 20 } }
local BAND = 20
local function walkLines(results: { { any } }, stepOut: boolean, feetZ: number): { string }
	local lines = {}
	local tries, last = 0, nil
	for _, r in results do
		tries += 1
		last = r
		if r[1] or r[2] ~= "NoPath" then
			break
		end
	end
	local o = WalkFail.outcome(last[1], last[2], last[3], tries, stepOut)
	if o ~= nil then
		table.insert(
			lines,
			WalkFail.line({
				name = "Ara",
				why = o.why,
				at = { 10, 20 },
				goal = { 30, 40 },
				bodies = 0,
				reach = 4,
				formation = o.fail.formation,
				floor = HouseRules.floorNear(feetZ, FLOORS, BAND),
				retries = o.retries,
				stepOut = o.stepOut,
			})
		)
	end
	return lines
end

test(
	"WalkFail.outcome: a walk a retry recovers warns nothing, one that gives up warns one line with its floor",
	function()
		local noPath = { false, "NoPath", { formation = WalkFail.Formation.Alone } }
		eq(#walkLines({ noPath, { true } }, false, 20), 0, "NoPath, then arrived")
		eq(#walkLines({ noPath, { true } }, true, 20), 0, "stepped out, then arrived")
		eq(#walkLines({ { false, "Halted" } }, false, 20), 0, "halted")
		local lines = walkLines({ noPath, noPath, noPath }, true, 20.5)
		eq(#lines, 1, "three NoPaths: one line")
		eq(
			lines[1],
			"NpcWalk: Ara NoPath at plan 10.0,20.0 to 30.0,40.0: no waypoint (no path), 0 bodies within 4.0 of the goal, "
				.. "formation Alone, floor 151, 2 retries, stepped out",
			"the line"
		)
		local stuck = { false, "Stuck", { formation = WalkFail.Formation.Leader, stepOut = true } }
		local after = walkLines({ noPath, stuck }, false, 0)
		eq(#after, 1, "NoPath, then Stuck: one line")
		eq(string.find(after[1], "Stuck at plan", 1, true) ~= nil, true, "names the last try's why")
		eq(
			string.find(after[1], "floor 150, 1 retries, stepped out", 1, true) ~= nil,
			true,
			"floor, retries, walk's step"
		)
	end
)

test("WalkFail.outcome: nothing without a Fail record, retries never below 0", function()
	eq(WalkFail.outcome(false, "NoPath", nil, 1, false), nil, "no record (an error)")
	eq(WalkFail.outcome(true, nil, nil, 2, true), nil, "arrived")
	local o = WalkFail.outcome(false, "Stuck", { formation = WalkFail.Formation.Alone }, 0, false)
	eq(o ~= nil and o.retries, 0, "retries")
	eq(o ~= nil and o.stepOut, false, "no step out")
end)

test("WalkFail.limiter: once a gap per key", function()
	local limit = WalkFail.limiter()
	local a, b = {}, {}
	eq(limit.allow(a, 0, 8), true, "a's first")
	eq(limit.allow(a, 7.9, 8), false, "a again inside the gap")
	eq(limit.allow(b, 7.9, 8), true, "b's own")
	eq(limit.allow(a, 8, 8), true, "a after the gap")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
