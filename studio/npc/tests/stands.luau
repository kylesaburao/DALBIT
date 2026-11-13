--!strict
-- Offline tests for where posted staff and a visit's bodyguards stand (brief 66's walk pass; MOONLIGHT's Play of
-- 2026-11-13 on main eb6e500dc): which stands step out of a row before a walk (PostSlots.sharesLine, LifePlaces.place's
-- out), and a bodyguard's stand moved off a table's end (StandSearch.find), kept off the table's top
-- (StandSearch.onLevel, LifeCelebParty's clearStand). The places are Plan's and the values the real Kit's; a post's
-- side is typed here as LifePlaces' POSTS and PICKUPS give it, and the furniture's footprints from render_plan's lower
-- walk obstacles. Kit comes in as source text with the stubs' host (kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/stands.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Each test says the
-- failure it catches.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("./kitload")
local Plan = require("../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local PostSlots = require("../PostSlots")
local HouseRules = require("../HouseRules")
local StandSearch = require("../StandSearch")
local CelebRules = require("../../services/ServerScriptService/DalbitCeleb/CelebRules")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local caught = table.pack(pcall(fn))
	local ok, err = caught[1], caught[2]
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local EPS = 1e-9

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local C = Kit.Npc
local M = C.Manners

-- a plan rect { x0, y0, x1, y1 } and a plan point { x, y }
type Rect = { number }
type P = { number }

-- whether a box side wide about plan point p overlaps a rect (touching edges do not)
local function overlaps(p: P, side: number, r: Rect): boolean
	local h = side / 2
	return p[1] + h > r[1] and p[1] - h < r[3] and p[2] + h > r[2] and p[2] - h < r[4]
end

local function inside(p: P, r: Rect): boolean
	return p[1] > r[1] and p[1] < r[3] and p[2] > r[2] and p[2] < r[4]
end

-- ---------------------------------------------------------------- lone posts and rows (finding 2)
-- MOONLIGHT's Play: "LifePlaces: CoatCheck's place has no room to step out of its row ... (plan 154.0,181.9)" and
-- Security's at (148.1, 160.5). The coat check stands Kit.Npc.CounterGap north of Plan.COAT_CHECK, a stud short of the
-- vestibule's north wall (Plan.VESTIBULE's north edge less VESTIBULE_WALL); the podium's stand CounterGap west of
-- Plan.SECURITY_PODIUM, 2.1 short of the interior wall's face (Plan.INT_X + INT_WALL). Each is its post's one stand.
local V = Plan.VESTIBULE
local NORTH_WALL: Rect = { V[1], V[4] - Plan.VESTIBULE_WALL, V[3], V[4] }
local INT_WALL: Rect = { Plan.INT_X, V[2], Plan.INT_X + Plan.INT_WALL, V[4] }
local COAT = HouseRules.post(Plan.COAT_CHECK, "N", C.CounterGap)
local PODIUM = HouseRules.post(Plan.SECURITY_PODIUM, "W", C.CounterGap)

-- a post's side (LifePlaces' sideOf): its stand line's two ends
local function sideOf(rect: Rect, side: string, gap: number): { P }
	return { HouseRules.post(rect, side, gap, 0).at, HouseRules.post(rect, side, gap, 1).at }
end

-- the house's other sides of the same facing, as LifePlaces' POSTS and PICKUPS give them: the north-facing stands (the
-- servers' stations and the pass pickup on Plan.KITCHEN_PASS, the lower servers' row along the core's north face east
-- of the service lift's door and its pickup in front of the door, and the coat check), and the west-facing ones (the
-- service bar's, the 151 service lift's load point on the core's west face, and the podium)
local CORE = Plan.CORE
local SERVICE_ROW: Rect = { Plan.SVC_DOOR_LOWER[2], CORE[4], Plan.FIRE_DOOR_LOWER[1] - C.AisleGap, CORE[4] }
local SERVICE_DOOR: Rect = { Plan.SVC_DOOR_LOWER[1], CORE[4], Plan.SVC_DOOR_LOWER[2], CORE[4] }
local STATIONS = sideOf(Plan.KITCHEN_PASS, "N", C.AisleGap)
local LOWER_ROW = sideOf(SERVICE_ROW, "N", C.AisleGap)
local LOWER_PICKUP = sideOf(SERVICE_DOOR, "N", C.AisleGap)
local COAT_SIDE = sideOf(Plan.COAT_CHECK, "N", C.CounterGap)
local PODIUM_SIDE = sideOf(Plan.SECURITY_PODIUM, "W", C.CounterGap)
local SERVICE_BAR = sideOf(Plan.SERVICE_BAR, "W", C.CounterGap)
local LIFT_LOAD = sideOf({ CORE[1], Plan.SVC_DOOR_MAIN[1], CORE[1], Plan.SVC_DOOR_MAIN[2] }, "W", C.AisleGap)

test("the coat check's and the podium's out points stand in a wall: the warnings were true", function()
	-- catches: a step-out read as the wrong side or distance. Out is a pass (Manners.Pass) away from the counter, and
	-- a steered body's room (Manners.Room) there meets the wall behind the stand: no shorter step clears it either
	local coatOut = PostSlots.out(COAT.at, COAT.toward, M.Pass)
	local podiumOut = PostSlots.out(PODIUM.at, PODIUM.toward, M.Pass)
	assert(coatOut ~= nil and podiumOut ~= nil, "a stand off its counter has an out point")
	eq(overlaps(coatOut, M.Room, NORTH_WALL), true, "the coat check's out point meets the vestibule's north wall")
	eq(overlaps(podiumOut, M.Room, INT_WALL), true, "the podium's out point meets the interior wall")
	-- the room behind each stand, from its centre to the wall's face, is under half a steered body's room
	truthy(NORTH_WALL[2] - COAT.at[2] < M.Room / 2, "the coat check's stand has under half a body's room behind it")
	truthy(PODIUM.at[1] - INT_WALL[3] < M.Pass, "the podium's stand has under a pass behind it")
end)

test(
	"a stand alone on its line has no row to step out of; the kitchen pass's and the service lift's pickups do",
	function()
		-- catches: every stand beside a counter given a step-out (LifePlaces.place's out for any spec.rect), so the coat
		-- check and the podium, single posts with a wall a stud or two behind, warned "no room to step out of its row" at
		-- every start; and a rule by staff count alone, which would take the step-out from the pickups (placed one of one),
		-- where a server waits among the stations' idle bodies
		local north = { STATIONS, LOWER_ROW, LOWER_PICKUP }
		local west = { SERVICE_BAR, LIFT_LOAD }
		eq(PostSlots.sharesLine(COAT_SIDE[1], COAT_SIDE[2], north, M.Pass), false, "the coat check: alone on its line")
		eq(PostSlots.sharesLine(PODIUM_SIDE[1], PODIUM_SIDE[2], west, M.Pass), false, "the podium: alone on its line")
		eq(
			PostSlots.sharesLine(STATIONS[1], STATIONS[2], { STATIONS }, M.Pass),
			true,
			"the pass pickup: the stations' row"
		)
		eq(
			PostSlots.sharesLine(LOWER_PICKUP[1], LOWER_PICKUP[2], { LOWER_ROW, COAT_SIDE }, M.Pass),
			true,
			"the service lift's pickup: beside the lower servers' row"
		)
		eq(
			PostSlots.sharesLine(LIFT_LOAD[1], LIFT_LOAD[2], { SERVICE_BAR, PODIUM_SIDE }, M.Pass),
			false,
			"the 151 load point: alone on its line"
		)
	end
)

-- ---------------------------------------------------------------- a bodyguard on a table's top (finding 1)
-- MOONLIGHT's Play: "Kwame from (38.7,135.3) to (20.0,170.5)" NoPath, then "Life: Kwame set onto its place (Post):
-- NoPath". Kwame is a visit's bodyguard (CelebLookData), its visit at the table of the lower floor's north west private
-- room (Plan.WEST_ROOMS[4], y 166 to 196): long axis y at Plan.WEST_ROOM_TABLE_X, its middle at WEST_ROOM_TABLES[4][1],
-- a four-seat top (TABLE_DEPTH_SMALL across, two SEAT_PITCH long), its seats Kit.Celeb.SeatInset off the top's long
-- edges (render_plan's private-room table, x 14.7 to 25.3 and y 169 to 177 with its chairs). The room's south wall is
-- ROOM_WALL thick each side of y 166.
local TX, TY = Plan.WEST_ROOM_TABLE_X, Plan.WEST_ROOM_TABLES[4][1]
local HALF_X, HALF_Y = Plan.TABLE_DEPTH_SMALL / 2, Plan.SEAT_PITCH
local TOP: Rect = { TX - HALF_X, TY - HALF_Y, TX + HALF_X, TY + HALF_Y }
local SEAT_X = HALF_X + Kit.Celeb.SeatInset
local SEATS: { P } = {}
for _, sx in { -1, 1 } do
	for _, sy in { -1, 1 } do
		table.insert(SEATS, { TX + sx * SEAT_X, TY + sy * Plan.SEAT_PITCH / 2 })
	end
end
-- the chairs, each CHAIR_W wide, CHAIR_DEPTH deep from CHAIR_GAP off the top
local CHAIRS: { Rect } = {}
for _, s in SEATS do
	local x0 = if s[1] < TX then TOP[1] - Plan.CHAIR_GAP - Plan.CHAIR_DEPTH else TOP[3] + Plan.CHAIR_GAP
	table.insert(CHAIRS, { x0, s[2] - Plan.CHAIR_W / 2, x0 + Plan.CHAIR_DEPTH, s[2] + Plan.CHAIR_W / 2 })
end
local ROOM_Y = Plan.WEST_ROOMS[4][1]
local SOUTH_WALL: Rect = { Plan.LOWER_WALL[2], ROOM_Y - Plan.ROOM_WALL, Plan.WEST_ROOM_X, ROOM_Y + Plan.ROOM_WALL }
-- each solid's top over the floor (a wall's and a chair's back: taller than a body's room starts)
local SOLIDS: { { rect: Rect, top: number } } =
	{ { rect = TOP, top = Plan.TABLE_TOP_Z }, { rect = SOUTH_WALL, top = math.huge } }
for _, r in CHAIRS do
	table.insert(SOLIDS, { rect = r, top = math.huge })
end

-- the floor a cast finds under p (LifeGeo.floorPoint, NpcWalk.floorUnder): the table's top over it, else the floor (0)
local function floorUnder(p: P): number
	return if inside(p, TOP) then Plan.TABLE_TOP_Z else 0
end

-- NpcWalk.clear's room at p: a box room wide from StandStep over the floor found under it, clear of every solid that
-- rises past that
local function roomAt(p: P, room: number): boolean
	local base = floorUnder(p) + C.StandStep
	for _, s in SOLIDS do
		if s.top > base and overlaps(p, room, s.rect) then
			return false
		end
	end
	return true
end

-- clearStand's sight check (NpcWalk.sees from the table's nearest seat): the room's south wall runs the room's whole
-- width, so a point south of its north face is out of sight of every seat
local function seen(p: P): boolean
	return p[2] >= SOUTH_WALL[4]
end

-- LifeCelebParty's guardFloor over clearStand's floor and room check (isClear) and its sight check: the stand where
-- it is clear for a body, else StandSearch's nearest with the path agent's room, else with a body's
local function guardFloor(at: P, face: P, isClear: (P, number) -> boolean): P?
	if isClear(at, C.StandRoom) and seen(at) then
		return at
	end
	local out = { face[1] - at[1], face[2] - at[2] }
	for _, room in { 2 * C.AgentRadius, C.StandRoom } do
		local p = StandSearch.find(at, out, C.StandRoom, Kit.Celeb.StandSteps, function(q: P): boolean
			return isClear(q, room) and seen(q)
		end)
		if p ~= nil then
			return p
		end
	end
	return nil
end

-- the visit's third bodyguard's stand (CelebRules.tableGuards: the seats' rect is wide, so its ends are its west and
-- east sides and the third guard takes the south one, Kit.Celeb.TableGap off it)
local function southStand(): { at: P, face: P }
	local rect = CelebRules.tableRect(SEATS, Kit.Celeb.SeatInset)
	return CelebRules.tableGuards(rect, 3, Kit.Celeb)[3]
end

test("the visit's south bodyguard stand at the private-room table falls on the table's end", function()
	-- catches: a change in where the stand starts. The seats span SEAT_PITCH along y, so the rect inset by SeatInset is
	-- under a stud long and its south side 3.2 inside the top's south end: TableGap off it is half a stud over the top
	local st = southStand()
	near(st.at[1], TX, "x")
	near(st.at[2], TY - (Plan.SEAT_PITCH / 2 - Kit.Celeb.SeatInset) - Kit.Celeb.TableGap, "y")
	eq(roomAt(st.at, C.StandRoom), false, "a body's room there meets the table's top")
end)

test("a bodyguard's stand moved off a table's end lands on the floor, never on the table's top", function()
	-- catches: Kwame's goal (20.0, 170.5): a step back from the end (StandSearch's i = -1) put the stand on the top,
	-- where the floor cast finds the top, a body's room above it is clear and it sees the seats, so clearStand took it;
	-- the walk found no path to a table top and Kwame was set onto it. The diners' level (StandSearch.onLevel within
	-- StandStep of the seats' approaches, here the floor) turns the top down
	local st = southStand()
	local before = guardFloor(st.at, st.face, roomAt)
	assert(before ~= nil, "before: a stand was found")
	near(before[1], 20, "before: Kwame's goal x")
	near(before[2], 170.5, "before: Kwame's goal y")
	eq(inside(before, TOP), true, "before: on the table's top")
	local after = guardFloor(st.at, st.face, function(p: P, room: number): boolean
		return StandSearch.onLevel(floorUnder(p), 0, C.StandStep) and roomAt(p, room)
	end)
	assert(after ~= nil, "after: a stand was found")
	eq(inside(after, TOP), false, "after: off the table's top")
	eq(floorUnder(after), 0, "after: on the floor")
	-- by hand: out (south) meets the room's wall and across meets the top, so the nearest with the path agent's room is
	-- four across (west) and one back: (12, 170.5), past the south west chair's back (x 14.7) by more than its half
	near(after[1], TX - 4 * C.StandRoom, "after: x")
	near(after[2], st.at[2] + C.StandRoom, "after: y")
	eq(roomAt(after, 2 * C.AgentRadius), true, "after: the path agent's room")
end)

test("StandSearch.onLevel: within the step of the diners' level either way", function()
	-- catches: a raised platform's own floor (WEST_PLATFORM_RISE over the room's) turned down for a table on it, or a
	-- table's top or the floor under a platform's railing taken
	eq(StandSearch.onLevel(C.StandStep, 0, C.StandStep), true, "a rug's height over the floor")
	eq(StandSearch.onLevel(Plan.TABLE_TOP_Z, 0, C.StandStep), false, "a table's top")
	local rise = Plan.WEST_PLATFORM_RISE
	eq(StandSearch.onLevel(rise, rise, C.StandStep), true, "a platform's floor, its seats approached from it")
	eq(StandSearch.onLevel(0, rise, C.StandStep), false, "the floor below a platform's edge")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stands: " .. table.concat(failed, ", "))
end
