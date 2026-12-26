-- Offline tests for SeatPrompt's rules (sit on any seat, phase 5q) over stand-in seats and the shared Claims. Run from
-- the repo root:
--     luau studio/npc/tests/seatprompts.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. A stand-in seat is a
-- plain table with the fields the rules read (ClassName, Occupant, Disabled, Parent), a point a table of X, Y and Z.
-- The bench cfg against the real Kit.Npc and Kit.Seats.CallClear against Kit.Lifts are checked in kit.luau.
local SeatPrompt = require("../SeatPrompt")
local Claims = require("../Claims")
local SeatGroups = require("../SeatGroups")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	Claims.reset()
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local PLACE = {} -- a stand-in parent: the seat is in the place
local function seat(fields: { [string]: any }?)
	local s = { ClassName = "Seat", Occupant = nil, Disabled = false, Parent = PLACE }
	local values: { [string]: any } = fields or {}
	for k, v in values do
		s[k] = v
	end
	return s
end
local function point(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

-- ---------------------------------------------------------------- eligible
test("eligible: a Seat takes a prompt", function()
	eq(SeatPrompt.eligible(seat()), true)
end)

test("eligible: a VehicleSeat or a plain Part named Seat (an air taxi's) does not", function()
	eq(SeatPrompt.eligible({ ClassName = "VehicleSeat" }), false, "VehicleSeat")
	eq(SeatPrompt.eligible({ ClassName = "Part", Name = "Seat" }), false, "Part")
end)

-- ---------------------------------------------------------------- shown
test("shown: a free seat shows its prompt", function()
	eq(SeatPrompt.shown(seat()), true)
end)

test("shown: hidden while someone sits on it", function()
	eq(SeatPrompt.shown(seat({ Occupant = {} })), false)
end)

test("shown: hidden while an NPC holds it in Claims, shown again once freed", function()
	local s = seat()
	local party = {}
	Claims.claim(s, party)
	eq(SeatPrompt.shown(s), false, "claimed")
	Claims.release(s, party)
	eq(SeatPrompt.shown(s), true, "released")
end)

test("shown: any Claims owner hides it (a ClubLife dancer's record as much as a party)", function()
	local s = seat()
	Claims.claim(s, { name = "Dancer1" })
	eq(SeatPrompt.shown(s), false)
end)

test("shown: hidden while Disabled or out of the place", function()
	eq(SeatPrompt.shown(seat({ Disabled = true })), false, "disabled")
	local gone = seat()
	gone.Parent = nil
	eq(SeatPrompt.shown(gone), false, "unparented")
end)

test("shown: hidden while a prompt-sit's slide holds it in Claims, not for other seats", function()
	local s, other, me = seat(), seat(), {}
	Claims.claim(s, me)
	eq(SeatPrompt.shown(s), false, "held by the slide")
	eq(SeatPrompt.shown(other), true, "other")
	Claims.release(s, me)
	eq(SeatPrompt.shown(s), true, "released")
end)

-- ---------------------------------------------------------------- within
test("within: at, inside and just past the limit", function()
	eq(SeatPrompt.within(point(0, 0, 0), point(3, 4, 0), 5), true, "exactly at")
	eq(SeatPrompt.within(point(0, 0, 0), point(3, 0, 0), 5), true, "inside")
	eq(SeatPrompt.within(point(0, 0, 0), point(3, 4, 0.1), 5), false, "past")
end)

test("within: height counts (a seat a floor below is out of reach)", function()
	eq(SeatPrompt.within(point(0, 20, 0), point(0, 0, 0), 12), false)
end)

-- ---------------------------------------------------------------- pathFree
test("pathFree: an empty, unreserved bench is free", function()
	eq(SeatPrompt.pathFree({ seat(), seat(), seat() }, {}), true)
end)

test("pathFree: another sitter on the way blocks it; the player's own seat does not", function()
	local me, them = {}, {}
	eq(SeatPrompt.pathFree({ seat(), seat({ Occupant = them }), seat() }, me), false, "someone on the way")
	eq(SeatPrompt.pathFree({ seat({ Occupant = me }), seat(), seat() }, me), true, "the player's own")
end)

test("pathFree: a seat on the way held in Claims (an NPC's, or another slide's) blocks it", function()
	local a, b, c = seat(), seat(), seat()
	Claims.claim(b, {})
	eq(SeatPrompt.pathFree({ a, b, c }, {}), false, "claimed")
	Claims.reset()
	eq(SeatPrompt.pathFree({ a, b, c }, {}), true, "none")
end)

test("pathFree: disabled or held entry and intermediate seats cannot be used to start a slide", function()
	local path = { seat(), seat(), seat() }
	local function open()
		return true
	end
	for _, s in path do
		s.Disabled = true
		eq(SeatPrompt.pathFree(path, {}, open), false, "disabled")
		s.Disabled = false
		Claims.claim(s, {})
		eq(
			SeatPrompt.pathFree(path, {}, open, function(candidate)
				return candidate == s
			end),
			false,
			"VIP hold"
		)
		eq(
			SeatPrompt.pathFree(path, {}, open, function()
				return false
			end),
			true,
			"ordinary player hold"
		)
		Claims.reset()
	end
end)

-- ---------------------------------------------------------------- a U booth (brief 66 answer 27: players slide in too)
-- Booth_168's nine seats as Fitout.booth lays them (plan positions from the mock build): the back run (1-3), the west
-- arm (4-6) and the east arm (7-9), each facing in. SeatGroups' joined bench and seating groups say where a seat is
-- taken from, as SeatGroups.bench does in the place; a press sits the player at the bench's from when pathFree passes
-- (SeatPrompts.server), else on the seat itself
local function booth()
	local recs = {}
	for _, x in { 171, 176, 181 } do
		table.insert(recs, { p = { x, 5.05 }, look = { 0, 1 }, w = 4.9, d = 2.5 })
	end
	for _, side in { { 169.75, 1 }, { 182.25, -1 } } do
		for _, y in { 8.41, 12.64, 16.87 } do
			table.insert(recs, { p = { side[1], y }, look = { side[2], 0 }, w = 4.13, d = 2.5 })
		end
	end
	local row = SeatGroups.line(recs, 2, { ApproachGap = 1.5, StandRoom = 2 })
	local points = {}
	for i, r in recs do
		points[i] = r.p
	end
	local groups = SeatGroups.groups(points, 6)
	local seats = {}
	for i, st in row do
		st.g, st.near, st.seat = groups[st.k], i == 1 or i == #row, seat()
		seats[st.k] = st.seat
	end
	-- the from and path SeatGroups.bench returns for the seat at row index j
	local function benchOf(j)
		local i = SeatGroups.entry(row, j, 2)
		local path = {}
		for k = i, j, if i < j then 1 else -1 do
			table.insert(path, row[k].seat)
		end
		return row[i].seat, path
	end
	return seats, benchOf
end

-- fails when a player's Sit on a U booth's inner seat puts them on it from inside the U (the navmesh island), or
-- slides them past another seating group's seats
test("pathFree: a player's Sit on a U booth's inner seat starts at its group's open end, to slide in", function()
	local seats, benchOf = booth()
	-- the back's east seat (row index 4) is in the west arm's group of six: taken from the west end (seat 6)
	local from, path = benchOf(4)
	eq(from, seats[6], "the west end, its group's")
	eq(#path, 6, "sliding past its five groupmates' seats")
	eq(SeatPrompt.pathFree(path, {}), true, "an empty way: sat at the west end")
	-- someone on the far (east) arm, another group, is off its way
	seats[8].Occupant = {}
	eq(SeatPrompt.pathFree(path, {}), true, "the other group's sitter is off its way")
	-- someone on the way: sat on the seat directly, as before
	seats[5].Occupant = {}
	eq(SeatPrompt.pathFree(path, {}), false, "a sitter on the way")
end)

-- ---------------------------------------------------------------- furniture and ignore
-- a stand-in tree: a node's ClassName and Parent
local function node(class: string, parent)
	return { ClassName = class, Parent = parent }
end

test(
	"furniture: a chair's seat climbs the Models to the table group, below the Folder that holds the tables",
	function()
		local folder = node("Folder", PLACE)
		local table_ = node("Model", folder)
		local chair = node("Model", table_)
		local s = node("Seat", chair)
		eq(SeatPrompt.furniture(s, {}), table_, "the table group")
	end
)

test("furniture: a seat under a Folder, or no parent, is its own furniture", function()
	local s = node("Seat", node("Folder", PLACE))
	eq(SeatPrompt.furniture(s, {}), s, "in a Folder")
	local loose = node("Seat", nil)
	eq(SeatPrompt.furniture(loose, {}), loose, "no parent")
end)

test("furniture: the climb stops below a boundary Model (a root), so a Building never counts as furniture", function()
	local building = node("Model", PLACE)
	local group = node("Model", building)
	local s = node("Seat", group)
	eq(SeatPrompt.furniture(s, { [building] = true }), group, "below the root")
	eq(SeatPrompt.furniture(node("Seat", building), { [building] = true }) ~= building, true, "a seat in the root")
end)

test("ignore: the bodies and the seat's furniture, not a copy of the caller's list", function()
	local body = {}
	local bodies = { body }
	local group = node("Model", node("Folder", PLACE))
	local s = node("Seat", group)
	local out = SeatPrompt.ignore(s, bodies, {})
	eq(#out, 2, "body and furniture")
	eq(out[1], body, "the body")
	eq(out[2], group, "the furniture")
	eq(#bodies, 1, "the caller's list unchanged")
end)

-- ---------------------------------------------------------------- lift call panels
-- a stand-in reach (the place's is Kit.Seats.CallClear, checked against Kit in kit.luau)
local CLEAR = 15

test("nearCall: a seat's point under a call panel's is within reach, one past the reach is not", function()
	local panel = point(58.1, 5, -128.25)
	eq(SeatPrompt.nearCall(point(59, 3, -128.25), { panel }, CLEAR), true, "the bench under the panel")
	eq(SeatPrompt.nearCall(point(58.1 + CLEAR + 1, 5, -128.25), { panel }, CLEAR), false, "a seat past the reach")
	eq(SeatPrompt.nearCall(point(CLEAR, 5, 0), { point(0, 5, 0) }, CLEAR), true, "a seat at the reach")
end)

test("nearCall: any one panel in the list counts; none keeps every seat", function()
	local far, near = point(0, 0, 0), point(77.9, 5, -128.25)
	eq(SeatPrompt.nearCall(point(77, 3, -128.25), { far, near }, CLEAR), true, "the second panel")
	eq(SeatPrompt.nearCall(point(77, 3, -128.25), {}, CLEAR), false, "no panels")
end)

test("offered: a free seat far from the panels is offered; under a panel or taken it is not", function()
	local panels = { point(58.1, 5, -128.25) }
	eq(SeatPrompt.offered(seat(), point(200, 3, 0), panels, CLEAR), true, "free and far")
	eq(SeatPrompt.offered(seat(), point(59, 3, -128.25), panels, CLEAR), false, "free under a panel")
	eq(SeatPrompt.offered(seat({ Occupant = {} }), point(200, 3, 0), panels, CLEAR), false, "taken and far")
end)

-- ---------------------------------------------------------------- benchCfg
test("benchCfg: a copy of the values with an empty FloorExclude, the source untouched", function()
	local npc = { AgentHeight = 5, StandRoom = 3 }
	local cfg = SeatPrompt.benchCfg(npc)
	eq(cfg.AgentHeight, 5, "AgentHeight carried")
	eq(cfg.StandRoom, 3, "StandRoom carried")
	eq(type(cfg.FloorExclude), "table", "FloorExclude")
	eq(#cfg.FloorExclude, 0, "FloorExclude empty")
	eq(npc.FloorExclude, nil, "the source has no FloorExclude")
	eq(cfg == npc, false, "a copy")
end)

-- ---------------------------------------------------------------- Claims.watch
test("Claims.watch: told each change of a key's holder, once, and not an unchanged claim", function()
	local seen = {}
	local stop = Claims.watch(function(key)
		table.insert(seen, key)
	end)
	local a, b = {}, {}
	Claims.claim("k1", a)
	Claims.claim("k1", a)
	eq(#seen, 1, "claim, then the same claim again")
	Claims.claim("k1", b)
	eq(#seen, 1, "a refused claim")
	Claims.release("k1", b)
	eq(#seen, 1, "another owner's release")
	Claims.release("k1", a)
	Claims.release("k1", a)
	eq(#seen, 2, "release, then nothing to release")
	eq(seen[2], "k1")
	stop()
	Claims.claim("k2", a)
	eq(#seen, 2, "stopped")
end)

test("Claims.watch: releaseAll and reset tell each key they free, after it is free", function()
	local seen, freeAtCall = {}, {}
	local stop = Claims.watch(function(key)
		table.insert(seen, key)
		table.insert(freeAtCall, Claims.isFree(key))
	end)
	local a, b = {}, {}
	Claims.claim("x", a)
	Claims.claim("y", a)
	Claims.claim("z", b)
	seen, freeAtCall = {}, {}
	Claims.releaseAll(a)
	eq(#seen, 2, "x and y")
	eq(freeAtCall[1] and freeAtCall[2], true, "free when told")
	seen = {}
	Claims.reset()
	eq(#seen, 1, "z")
	eq(seen[1], "z")
	stop()
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
