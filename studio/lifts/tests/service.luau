-- Offline tests for the service lift (brief 22 B1): the pure parts of studio/lifts/Lifts.luau (LiftGeometry's) that
-- place it (Lifts.serviceDoors, Lifts.serviceShaft, Lifts.banks, Lifts.front and Lifts.outward on a door across plan y,
-- Lifts.aboard and Lifts.inShaft on its car, and a rider ticket's spots: Lifts.depth, Lifts.cab and Lifts.board through
-- each of its doors, and Lifts.through on an identity and a turned landing) and of studio/lifts/ServiceLift.luau (its
-- tray rack). Run from the repo root:
--     luau studio/lifts/tests/service.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan numbers and
-- values below are the tests' own (Plan's and Kit's as typed here), and every expected value is worked out by hand.
local Lifts = require("../Lifts")
local ServiceLift = require("../ServiceLift")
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

local function list(t: { any }): string
	local out = {}
	for i, v in t do
		out[i] = tostring(v)
	end
	return table.concat(out, ",")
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
local function config(floors: { string })
	return {
		CarGap = 0.1,
		CarWall = 0.4,
		CarFront = 1,
		FrontStep = 3.5,
		Step = 2,
		SpotGap = 3,
		SpotRow = 3,
		BoardPitch = 1.5,
		Banks = { "West", "East" },
		CarName = "Lift",
		MAIN = "151",
		Service = {
			Bank = "Service",
			CarName = "ServiceLift",
			Floors = floors,
			Landings = { ["150"] = { face = "north" }, ["151"] = { face = "west" }, ["181"] = { face = "west" } },
			Doors = { north = { 48, 56 }, west = { 152, 160 } },
		},
	}
end
local CFG = config({ "150", "151" })
-- the path agent's radius the cab's spots keep clear of the jambs (Kit.Npc.AgentRadius, as typed here): an 8-wide service
-- door leaves the first row at Step
local RADIUS = 2

test(
	"serviceDoors: 150's door in the core's north face, 151's in its west face, each opening out of the core",
	function()
		local doors = Lifts.serviceDoors(PLAN, CFG)
		local lower, main = doors["150"], doors["151"]
		eq(lower.axis, "y", "the north face's normal runs along plan y")
		near(lower.face, 164, "the core's north face")
		eq(lower.inward, 1, "the hall is north of the core")
		near(lower.a0, 48)
		near(lower.a1, 56)
		near(lower.mid, 52)
		eq(main.axis, "x", "the west face's normal runs along plan x")
		near(main.face, 44, "the core's west face")
		eq(main.inward, -1, "the hall (the kitchen) is west of the core")
		near(main.mid, 156, "between 152 and 160")
		eq(doors.G, nil, "no door where the lift does not stop")
	end
)

test("front and outward: spots in the hall in front of each service door, across plan y and plan x", function()
	local doors = Lifts.serviceDoors(PLAN, CFG)
	local north = Lifts.front(doors["150"], 4, CFG)
	near(north[1][1], 49, "the first row across the door along x: 52 less a gap")
	near(north[1][2], 167.5, "3.5 out of the north face at 164")
	near(north[2][1], 52)
	near(north[4][2], 170.5, "the second row a gap further out")
	near(north[4][1], 52, "a row of one on the door's middle")
	local west = Lifts.front(doors["151"], 1, CFG)
	near(west[1][1], 40.5, "3.5 out of the west face at 44")
	near(west[1][2], 156)
	eq(list(Lifts.outward(doors["150"])), "0,1", "north")
	eq(list(Lifts.outward(doors["151"])), "-1,0", "west")
end)

test(
	"serviceShaft: the car fills SVC_LIFT less the gap; 1-thick door walls on the north and west, 0.4 elsewhere",
	function()
		local s = Lifts.serviceShaft(PLAN, CFG)
		eq(list(s.outer), "46.1,151.1,61.9,161.9", "outer")
		near(s.inner[1], 47.1, "west door wall 1 thick")
		near(s.inner[2], 151.5, "south wall 0.4")
		near(s.inner[3], 61.5, "east wall 0.4")
		near(s.inner[4], 160.9, "north door wall 1 thick")
		eq(s.fronts.north and s.fronts.west, true, "the two door faces")
		eq(s.fronts.east or s.fronts.south, nil, "no door east or south")
	end
)

test("serviceShaft: a door face off the core wall is refused", function()
	local plan = table.clone(PLAN)
	plan.SVC_LIFT = { 47, 151, 62, 162 }
	eq(pcall(Lifts.serviceShaft, plan, CFG), false, "the west side a stud off the core wall")
end)

test("aboard and inShaft on the service car: the cab inside its walls; the footprint to its outer faces", function()
	local s = Lifts.serviceShaft(PLAN, CFG)
	local reach = 12 -- the tests' own
	eq(Lifts.aboard(s, false, { 50, 155 }, 3.8, reach), true, "standing in the cab")
	eq(Lifts.aboard(s, false, { 46.5, 156 }, 3.8, reach), false, "in the west door wall's doorway")
	eq(Lifts.aboard(s, false, { 52, 161.5 }, 3.8, reach), false, "in the north door wall's doorway")
	eq(Lifts.inShaft(s, { 46.5, 156 }), true, "the car's west wall is in its footprint")
	eq(Lifts.inShaft(s, { 45, 156 }), false, "the core wall is not")
	eq(Lifts.inShaft(s, { 52, 163 }), false, "nor the core's north wall")
end)

test("banks: two passenger banks of three on every live floor with tickets, and the service bank on its own", function()
	local banks = Lifts.banks(PLAN, CFG, { "150", "151" })
	eq(#banks, 3, "West, East and Service")
	eq(banks[1].name, "West")
	eq(list(banks[1].cars), "Lift1,Lift2,Lift3")
	eq(list(banks[2].cars), "Lift4,Lift5,Lift6")
	eq(list(banks[2].doors), "4,5,6")
	eq(banks[1].tickets, true)
	eq(banks[1].home, "151")
	local sv = banks[3]
	eq(sv.name, "Service")
	eq(list(sv.cars), "ServiceLift")
	eq(list(sv.floors), "150,151")
	eq(sv.tickets, false, "no NPC tickets")
	eq(sv.service, true)
	eq(sv.home, "151")
end)

test("banks: the service bank keeps to its own floors; a third stop (6b2's 181) needs only the floor list", function()
	local live = { "G", "150", "151", "181" }
	local banks = Lifts.banks(PLAN, CFG, live)
	eq(list(banks[1].floors), "G,150,151,181", "the passenger banks: every live floor")
	eq(list(banks[3].floors), "150,151", "the service lift: 150 and 151 only")
	local garden = Lifts.banks(PLAN, config({ "150", "151", "181" }), live)
	eq(list(garden[3].floors), "150,151,181", "with 181 listed")
	local doors = Lifts.serviceDoors(PLAN, config({ "150", "151", "181" }))
	eq(doors["181"].axis, "x", "181's door in the west face as 151's")
	near(doors["181"].mid, 156)
end)

test("banks: no service bank while fewer than two of its floors are live", function()
	local banks = Lifts.banks(PLAN, CFG, { "151", "181" })
	eq(#banks, 2, "the passenger banks only")
end)

-- spots as "x,y" with one decimal, in order
local function spotList(spots): string
	local out = {}
	for _, p in spots do
		table.insert(out, string.format("%.1f,%.1f", p[1], p[2]))
	end
	return table.concat(out, " ")
end

test("depth: the cab through each door, from its door wall's inner face to the opposite wall's", function()
	local doors, s = Lifts.serviceDoors(PLAN, CFG), Lifts.serviceShaft(PLAN, CFG)
	local out, frontIn, backIn = Lifts.depth(doors["151"], s)
	eq(out, 1, "151: into the car is east")
	near(frontIn, 47.1, "the west door wall's inner face")
	near(backIn, 61.5, "the east wall's")
	out, frontIn, backIn = Lifts.depth(doors["150"], s)
	eq(out, -1, "150: into the car is south")
	near(frontIn, 160.9, "the north door wall's inner face")
	near(backIn, 151.5, "the south wall's")
end)

test("cab: a rider's spots past each door's line, rows across the door's wall", function()
	local doors, s = Lifts.serviceDoors(PLAN, CFG), Lifts.serviceShaft(PLAN, CFG)
	-- 151, west: 14.4 deep, rows at x 49.1, 52.1, 55.1, 58.1 (a fifth at 61.1 would stand 0.4 from the east wall)
	eq(spotList(Lifts.cab(doors["151"], s, 4, CFG, RADIUS)), "49.1,153.0 49.1,156.0 49.1,159.0 52.1,156.0", "151: four")
	eq(#Lifts.cab(doors["151"], s, 13, CFG, RADIUS), 12, "151: four rows of three")
	-- 150, north: 9.4 deep, rows at y 158.9 and 155.9; across along x, out (-1) turned a quarter: the first is the east
	eq(spotList(Lifts.cab(doors["150"], s, 4, CFG, RADIUS)), "55.0,158.9 52.0,158.9 49.0,158.9 52.0,155.9", "150: four")
	eq(#Lifts.cab(doors["150"], s, 8, CFG, RADIUS), 6, "150: two rows of three")
	for _, key in { "150", "151" } do
		for _, p in Lifts.cab(doors[key], s, 12, CFG, RADIUS) do
			if p[1] < s.inner[1] or p[1] > s.inner[3] or p[2] < s.inner[2] or p[2] > s.inner[4] then
				error(string.format("%s: spot %.1f,%.1f outside the cab", key, p[1], p[2]))
			end
		end
	end
end)

-- the least distance from point c to the segment a to b (plan points)
local function toSegment(c, a, b): number
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local t = math.clamp(((c[1] - a[1]) * dx + (c[2] - a[2]) * dy) / (dx * dx + dy * dy), 0, 1)
	return math.sqrt((a[1] + t * dx - c[1]) ^ 2 + (a[2] + t * dy - c[2]) ^ 2)
end

test("cab: a rider's spots: the straight way to the doorway's middle clears the jambs by RADIUS", function()
	local doors, s = Lifts.serviceDoors(PLAN, CFG), Lifts.serviceShaft(PLAN, CFG)
	for _, key in { "150", "151" } do
		local door = doors[key]
		local _, frontIn = Lifts.depth(door, s)
		local middle = Lifts.at(door, frontIn, door.mid)
		for _, p in Lifts.cab(door, s, 12, CFG, RADIUS) do
			for _, a in { door.a0, door.a1 } do
				local gap = toSegment(Lifts.at(door, frontIn, a), p, middle)
				if gap < RADIUS - 1e-9 then
					error(string.format("%s: spot %.2f,%.2f passes a jamb %.2f away", key, p[1], p[2], gap))
				end
			end
		end
	end
end)

test(
	"through: each service door's way, cab's door line to the front row's middle, on an identity and a turned landing",
	function()
		local doors, s = Lifts.serviceDoors(PLAN, CFG), Lifts.serviceShaft(PLAN, CFG)
		-- 151, west: the door wall's inner face 47.1, the front row 3.5 out of the face at 44; 150, north: 160.9 and 167.5
		local west, north = Lifts.through(doors["151"], s, CFG), Lifts.through(doors["150"], s, CFG)
		eq(spotList(west), "47.1,156.0 40.5,156.0", "151: through the west door")
		eq(spotList(north), "52.0,160.9 52.0,167.5", "150: through the north door")
		-- on a turned, raised landing (the move's Building frame, the tests' own numbers) the two points are the frame's
		-- image of the plate points and the way runs along the door's normal turned by it, its plate length kept
		local frames: { BuildingFrame.Frame } = {
			{ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 },
			{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 },
		}
		for i, f in frames do
			for key, way in { ["151"] = west, ["150"] = north } do
				local a = { BuildingFrame.plateToWorld(f, way[1][1], way[1][2], 20) }
				local b = { BuildingFrame.plateToWorld(f, way[2][1], way[2][2], 20) }
				local o = Lifts.outward(doors[key])
				local ox, _, oz = BuildingFrame.plateVectorToWorld(f, o[1], o[2], 0)
				local dx, dz = b[1] - a[1], b[3] - a[3]
				local len = math.sqrt(dx * dx + dz * dz)
				local plate = math.abs(way[2][1] - way[1][1]) + math.abs(way[2][2] - way[1][2])
				near(len, plate, "frame " .. i .. ", " .. key .. ": the way's length")
				near(dx / len, ox, "frame " .. i .. ", " .. key .. ": out along the turned normal (x)")
				near(dz / len, oz, "frame " .. i .. ", " .. key .. ": out along the turned normal (z)")
				local x, y = BuildingFrame.worldToPlate(f, a[1], a[2], a[3])
				near(x, way[1][1], "frame " .. i .. ", " .. key .. ": the door line's plate x")
				near(y, way[1][2], "frame " .. i .. ", " .. key .. ": the door line's plate y")
			end
		end
	end
)

test("board: through the north door a taken spot moves to the nearest clear grid point", function()
	local doors, s = Lifts.serviceDoors(PLAN, CFG), Lifts.serviceShaft(PLAN, CFG)
	eq(
		spotList(Lifts.board(doors["150"], s, 2, {}, CFG, RADIUS)),
		spotList(Lifts.cab(doors["150"], s, 2, CFG, RADIUS)),
		"nobody aboard"
	)
	-- a body on the one rider's spot (52, 158.9): the grid's first point 3 clear is 49, 158.9 (55, 158.9 and 52, 155.9
	-- tie and come later)
	eq(spotList(Lifts.board(doors["150"], s, 1, { { 52, 158.9 } }, CFG, RADIUS)), "49.0,158.9", "beside the body")
	-- through the west door the same: the body on 49.1, 156; the grid across 153 to 159 every 1.5
	eq(spotList(Lifts.board(doors["151"], s, 1, { { 49.1, 156 } }, CFG, RADIUS)), "49.1,153.0", "151: beside the body")
end)

-- ---------------------------------------------------------------- the tray rack (ServiceLift)

test("rack: trays take the first free slot, each ticket once; the rack fills and frees", function()
	local rack = ServiceLift.rack(4)
	eq(ServiceLift.free(rack), 4)
	eq(ServiceLift.put(rack, "t1", "150"), 1)
	eq(ServiceLift.put(rack, "t2", "150"), 2)
	eq(ServiceLift.put(rack, "t1", "150"), nil, "a ticket already aboard")
	eq(ServiceLift.free(rack), 2)
	eq(ServiceLift.put(rack, "t3", "181"), 3)
	eq(ServiceLift.put(rack, "t4", "150"), 4)
	eq(ServiceLift.put(rack, "t5", "150"), nil, "full")
	local slot, to = ServiceLift.take(rack, "t2")
	eq(slot, 2)
	eq(to, "150")
	eq(ServiceLift.take(rack, "t2"), nil, "taken once")
	eq(ServiceLift.free(rack), 1)
	eq(ServiceLift.put(rack, "t5", "150"), 2, "the freed slot")
end)

test("rack: the trays bound for a floor, in slot order", function()
	local rack = ServiceLift.rack(4)
	ServiceLift.put(rack, "a", "150")
	ServiceLift.put(rack, "b", "181")
	ServiceLift.put(rack, "c", "150")
	eq(list(ServiceLift.bound(rack, "150")), "a,c")
	eq(list(ServiceLift.bound(rack, "181")), "b")
	eq(#ServiceLift.bound(rack, "151"), 0)
	eq(ServiceLift.slot(rack, "c"), 3)
	eq(ServiceLift.slot(rack, "z"), nil)
end)

test("ticketOf: the ticket whose loaded record holds a tray, by the tray itself", function()
	local a, b, c = {}, {}, {}
	local records = { t1 = { tray = a, weld = {} }, t2 = { tray = b, weld = {} } }
	eq(ServiceLift.ticketOf(records, a), "t1")
	eq(ServiceLift.ticketOf(records, b), "t2")
	eq(ServiceLift.ticketOf(records, c), nil, "a tray not aboard")
	eq(ServiceLift.ticketOf({}, a), nil, "nothing aboard")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("service tests failed: " .. table.concat(failed, "; "))
end
