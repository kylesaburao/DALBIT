-- Offline tests for where the house's walkers are sent: a post's stand along its side (PostSlots), an arriving party's
-- lift cars and spots (ArriveSpots), a stand moved off a spot with no room (StandSearch), and the lift door passage a
-- guard walks out through (the lifts' pure door formulas, studio/lifts/Lifts.luau). Run from the repo root:
--     luau studio/npc/tests/walkplaces.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan numbers are
-- Plan's, typed here as the tests' own, and every expected value is worked out by hand from them.
local PostSlots = require("../PostSlots")
local ArriveSpots = require("../ArriveSpots")
local StandSearch = require("../StandSearch")
local Lifts = require("../../lifts/Lifts")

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

test("lift exit: each guard's exit point stands in the hall, a body clear of the passage, none shared", function()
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

test("StandSearch.near: nearest first, never back toward the table, never the spot itself", function()
	local list = StandSearch.near({ 0, 0 }, { 0, -2 }, 1, 1)
	eq(#list, 5, "i 0 to 1, j -1 to 1, less the spot itself")
	near(list[1][2], -1, "one step out first")
	near(list[1][1], 0, "straight out")
	for _, p in list do
		eq(p[2] <= 0, true, "never toward the table")
		eq(p[1] == 0 and p[2] == 0, false, "never the spot itself")
	end
	eq(#StandSearch.near({ 0, 0 }, { 0, 0 }, 1, 1), 0, "no direction")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
