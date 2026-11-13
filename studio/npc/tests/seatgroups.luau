-- Offline tests for SeatGroups' pure grouping (chunk, order, axis, around, nearest, rows, split, groups), its benches
-- (entry, a horseshoe's curved bench: ring, mouth, and line, a U booth's joined bench, and leaveTo, the step off it) and
-- its view over stand-in seats and players. Run from the repo root:
--     luau studio/npc/tests/seatgroups.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Every expected
-- grouping below is written out by hand from the inputs, not computed by the code under test; the positions are the
-- tests' own, shaped like the Build's (plain { x, y } points).
local SeatGroups = require("../SeatGroups")
local Claims = require("../Claims")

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

-- a nested list as text, so whole groupings compare in one line: {{1,2},{3}}
local function show(v): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local parts = {}
	for _, x in v do
		table.insert(parts, show(x))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function same(actual, expected, what: string?)
	eq(show(actual), show(expected), what)
end

-- the items of list at idx, in idx's order
local function pick(list, idx)
	local out = {}
	for _, i in idx do
		table.insert(out, list[i])
	end
	return out
end

-- ---------------------------------------------------------------- chunk and order
test("chunk: a bar of 7 in runs of 2 is three couples and a single", function()
	same(SeatGroups.chunk(7, 2), { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7 } })
end)

test("chunk: exact, one run, none", function()
	same(SeatGroups.chunk(6, 2), { { 1, 2 }, { 3, 4 }, { 5, 6 } })
	same(SeatGroups.chunk(3, 6), { { 1, 2, 3 } })
	same(SeatGroups.chunk(0, 2), {})
end)

test("order: smallest first, ties by index", function()
	same(SeatGroups.order({ 3, 1, 2, 1 }), { 2, 4, 3, 1 })
end)

test("a bar run: stools ordered along the bar, then runs of 2 (the glass bar's x, given out of order)", function()
	local along = { 63, 53, 83, 58, 78, 68, 73 }
	local order = SeatGroups.order(along)
	same(order, { 2, 4, 1, 6, 7, 5, 3 })
	local runs = {}
	for _, run in SeatGroups.chunk(#order, 2) do
		table.insert(runs, pick(order, run))
	end
	same(runs, { { 2, 4 }, { 1, 6 }, { 7, 5 }, { 3 } })
end)

-- ---------------------------------------------------------------- axis
test("axis: a run along x, a run along y (the service bar)", function()
	eq(SeatGroups.axis({ { 53, 21 }, { 58, 21 }, { 83, 21 } }), 1, "glass bar")
	eq(SeatGroups.axis({ { 159, 196 }, { 159, 200 }, { 159, 222 } }), 2, "service bar")
	-- the communal counter's two rows: 6 apart across, 80 along
	eq(SeatGroups.axis({ { 46, 180 }, { 126, 180 }, { 46, 186 }, { 126, 186 } }), 1, "communal")
end)

-- ---------------------------------------------------------------- rows (the communal counter)
test("rows: 21 facing pairs in runs of 2 are ten fours and a last two", function()
	local row = {}
	for i = 1, 21 do
		row[i] = 42 + 4 * i -- 46 .. 126 at a 4-stud pitch
	end
	same(SeatGroups.rows({ row, row }, 2), {
		{ { 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 2 } },
		{ { 1, 3 }, { 2, 3 }, { 1, 4 }, { 2, 4 } },
		{ { 1, 5 }, { 2, 5 }, { 1, 6 }, { 2, 6 } },
		{ { 1, 7 }, { 2, 7 }, { 1, 8 }, { 2, 8 } },
		{ { 1, 9 }, { 2, 9 }, { 1, 10 }, { 2, 10 } },
		{ { 1, 11 }, { 2, 11 }, { 1, 12 }, { 2, 12 } },
		{ { 1, 13 }, { 2, 13 }, { 1, 14 }, { 2, 14 } },
		{ { 1, 15 }, { 2, 15 }, { 1, 16 }, { 2, 16 } },
		{ { 1, 17 }, { 2, 17 }, { 1, 18 }, { 2, 18 } },
		{ { 1, 19 }, { 2, 19 }, { 1, 20 }, { 2, 20 } },
		{ { 1, 21 }, { 2, 21 } },
	})
end)

test("rows: each row is ordered by position, not by its list's order", function()
	-- row 1 listed east to west, row 2 west to east: the same three columns
	same(SeatGroups.rows({ { 10, 6, 2 }, { 2, 6, 10 } }, 2), {
		{ { 1, 3 }, { 2, 1 }, { 1, 2 }, { 2, 2 } },
		{ { 1, 1 }, { 2, 3 } },
	})
end)

-- ---------------------------------------------------------------- nearest
test("nearest: an ECLIPSE banquette of 7 seats and 3 cocktail tables (ties to the first table)", function()
	-- Banquette_1's run along y at a 4-stud pitch, its tables 8 apart: the seats at 92 and 100 are equally near two
	-- tables and go to the first of them
	local seats = { { 235, 84 }, { 235, 88 }, { 235, 92 }, { 235, 96 }, { 235, 100 }, { 235, 104 }, { 235, 108 } }
	local tables = { { 231.3, 88 }, { 231.3, 96 }, { 231.3, 104 } }
	same(SeatGroups.nearest(seats, tables), { { 1, 2, 3 }, { 4, 5 }, { 6, 7 } })
end)

test("nearest: an UMBRA banquette run, two bench seats and the club chair to each table", function()
	-- bench seats at each table's y +-2, the club chairs across the tables at their y
	local seats = {
		{ 235, 39.5 },
		{ 235, 43.5 },
		{ 235, 47.5 },
		{ 235, 51.5 },
		{ 235, 55.5 },
		{ 235, 59.5 },
		{ 227, 41.5 },
		{ 227, 49.5 },
		{ 227, 57.5 },
	}
	local tables = { { 231, 41.5 }, { 231, 49.5 }, { 231, 57.5 } }
	same(SeatGroups.nearest(seats, tables), { { 1, 2, 7 }, { 3, 4, 8 }, { 5, 6, 9 } })
end)

test("nearest: the sunken lounge's six sofas to its two coffee tables", function()
	-- the sofas' middles: a foot sofa south of each table and two side sofas
	local sofas = {
		{ 176.5, 223.75 },
		{ 170.75, 227.5 },
		{ 182.25, 227.5 },
		{ 197.5, 223.75 },
		{ 191.75, 227.5 },
		{ 203.25, 227.5 },
	}
	same(SeatGroups.nearest(sofas, { { 176.5, 228 }, { 197.5, 228 } }), { { 1, 2, 3 }, { 4, 5, 6 } })
end)

test("nearest: a table with no seats near it keeps an empty group", function()
	same(SeatGroups.nearest({ { 0, 0 }, { 1, 0 } }, { { 0, 0 }, { 50, 0 } }), { { 1, 2 }, {} })
end)

-- ---------------------------------------------------------------- around (tables and booths)
-- a U booth 16 square, its back arm on the south, open north: three seats on each arm
local W14, W10, W6 = { 1.5, 14 }, { 1.5, 10 }, { 1.5, 6 }
local B4, B8, B12 = { 4, 1.5 }, { 8, 1.5 }, { 12, 1.5 }
local E6, E10, E14 = { 14.5, 6 }, { 14.5, 10 }, { 14.5, 14 }
local BOOTH = { E10, B8, W14, E6, W6, B12, E14, B4, W10 } -- listed out of order
local BOOTH_MIDDLE = { 8, 64.5 / 9 } -- the seats' middle

test("around: a booth's seats from its open side round the U (west arm, back, east arm)", function()
	-- by angle from the middle: E10 23.5, E14 46.4, W14 133.6, W10 156.4, W6 190.2, B4 234.8, B8 270, B12 305.2,
	-- E6 349.8 degrees; the widest gap (87.2, the open north side) is E14 to W14, so the sweep starts at W14
	same(SeatGroups.around(BOOTH, BOOTH_MIDDLE), { 3, 9, 5, 8, 2, 6, 4, 1, 7 })
end)

test("a booth of 9 split at PartyMax 6: one arm and the back, then the other arm", function()
	local order = SeatGroups.around(BOOTH, BOOTH_MIDDLE)
	local groups = {}
	for _, run in SeatGroups.chunk(#order, 6) do
		table.insert(groups, pick(order, run))
	end
	-- W14 W10 W6 B4 B8 B12 | E6 E10 E14
	same(groups, { { 3, 9, 5, 8, 2, 6 }, { 4, 1, 7 } })
end)

test("around: a six-seat grill table, one seat, none", function()
	-- three chairs each side of a table along x, swept from a point half a stud east of its middle (so the ends'
	-- gaps differ): angles NE 55.0, N 95.7, NW 132.0, SW 228.0, S 264.3, SE 305.0; gaps 40.7, 36.3, 96.0, 36.3, 40.7
	-- and 110.0 (SE round to NE, the east end), the widest, so the sweep starts at NE
	local chairs = { { -4, 5 }, { 0, 5 }, { 4, 5 }, { -4, -5 }, { 0, -5 }, { 4, -5 } }
	same(SeatGroups.around(chairs, { 0.5, 0 }), { 3, 2, 1, 4, 5, 6 })
	same(SeatGroups.around({ { 3, 3 } }, { 0, 0 }), { 1 })
	same(SeatGroups.around({}, { 0, 0 }), {})
end)

-- ---------------------------------------------------------------- view
-- stand-ins: a seat with Occupant, Disabled and Parent; a player with a Character holding a HumanoidRootPart
local FOLDER = {}

local function seat()
	return { Occupant = nil, Disabled = false, Parent = FOLDER }
end

local function playerAt(x: number, z: number)
	local root = { Position = { X = x, Y = 0, Z = z } }
	local character = {}
	function character:FindFirstChild(name)
		return if name == "HumanoidRootPart" then root else nil
	end
	return { Character = character }
end

test("unseated: a holder matching a pattern is left out; none without patterns", function()
	eq(SeatGroups.unseated("DrinksCart", { "^DrinksCart$" }), true, "the cart")
	eq(SeatGroups.unseated("DrinksCartB", { "^DrinksCart$" }), false, "a longer name")
	eq(SeatGroups.unseated("TerraceGrill_150_64", { "^DrinksCart$" }), false, "a grill table")
	eq(SeatGroups.unseated("DrinksCart", nil), false, "no patterns")
end)

local CFG = { PlayerNear = 6 }

local function groupOf(key, x, z, seats)
	return {
		key = key,
		zone = "Lower.Bar",
		venue = "Hwa",
		seats = seats,
		capacity = #seats,
		centre = { X = x, Y = 0, Z = z },
	}
end

test("view: free, npc (parties only) and player per group", function()
	local a, b, c, d = { seat(), seat() }, { seat(), seat() }, { seat(), seat() }, { seat(), seat() }
	local e = { seat(), seat() }
	local groups = {
		groupOf("A", 0, 0, a),
		groupOf("B", 20, 0, b),
		groupOf("C", 40, 0, c),
		groupOf("D", 60, 0, d),
		groupOf("E", 80, 0, e),
	}
	local party, dancer = { party = true }, { dancer = true }
	Claims.claim(b[1], party) -- B: an NPC party holds a seat
	Claims.claim(c[1], dancer) -- C: a dancer holds a seat: taken, but no party to send home
	local sitter = playerAt(200, 200) -- far from every table, sitting at D
	d[2].Occupant = { Parent = sitter.Character }
	e[1].Disabled = true -- E: a disabled seat is not free
	local near = playerAt(3, 4) -- 5 from A's centre: within PlayerNear
	local isParty = function(owner)
		return owner.party == true
	end
	local v = SeatGroups.view(groups, { near, sitter }, isParty, CFG)
	local got = {}
	for _, g in v do
		table.insert(got, { g.key, g.free, g.capacity, g.npc, g.player })
	end
	same(got, {
		{ "A", 2, 2, false, true },
		{ "B", 1, 2, true, false },
		{ "C", 1, 2, false, false },
		{ "D", 1, 2, false, true },
		{ "E", 1, 2, false, false },
	})
	eq(v[1].group, groups[1], "the view's group is the scan's")
	eq(v[1].venue, "Hwa", "venue kept")
	eq(v[1].zone, "Lower.Bar", "zone kept")
end)

test("view: with no isParty every claim is an NPC's; a player just past PlayerNear does not hold a table", function()
	local s = { seat() }
	Claims.claim(s[1], {})
	local v = SeatGroups.view({ groupOf("A", 0, 0, s) }, { playerAt(6.1, 0) }, nil, CFG)
	eq(v[1].npc, true, "npc")
	eq(v[1].player, false, "player")
	eq(v[1].free, 0, "free")
end)

test("view: an NPC sitting (an occupant, not a player's) takes a seat but is not a player", function()
	local s = { seat(), seat() }
	s[1].Occupant = { Parent = {} }
	local v = SeatGroups.view({ groupOf("A", 0, 0, s) }, {}, nil, CFG)
	eq(v[1].free, 1, "free")
	eq(v[1].player, false, "player")
end)

test("seats: a copy in the group's order", function()
	local s = { seat(), seat(), seat() }
	local g = groupOf("A", 0, 0, s)
	local out = SeatGroups.seats(g)
	eq(#out, 3, "count")
	for i = 1, 3 do
		eq(out[i], s[i], "seat " .. i)
	end
	table.remove(out)
	eq(#g.seats, 3, "the group's own list is untouched")
end)

test("join: a room's two tables as one group: both tables' seats in order, their capacity, a centre between", function()
	-- a stand-in Vector3 with the sum and the division join uses
	local V = {}
	V.__index = V
	local function vec(x, z)
		return setmetatable({ X = x, Y = 0, Z = z }, V)
	end
	V.__add = function(a, b)
		return vec(a.X + b.X, a.Z + b.Z)
	end
	V.__div = function(a, k)
		return vec(a.X / k, a.Z / k)
	end
	local a, b = groupOf("A", 0, 0, { seat(), seat(), seat(), seat() }), groupOf("B", 0, 16, { seat(), seat() })
	a.centre, b.centre, a.room, b.room = vec(20, -143), vec(20, -159), "W3", "W3"
	local j = SeatGroups.join(a, b)
	eq(j.key, "A", "the first table's key")
	eq(j.zone, a.zone, "its zone")
	eq(j.capacity, 6, "both capacities")
	eq(#j.seats, 6, "both tables' seats")
	eq(j.seats[1], a.seats[1], "the first table's first")
	eq(j.seats[5], b.seats[1], "then the second's")
	eq(j.centre.Z, -151, "between them")
	eq(j.tables[1], a, "its tables")
	eq(j.tables[2], b, "both")
	eq(j.room, "W3", "their room")
	eq(#a.seats, 4, "the tables' own lists untouched")
end)

test("view: a group's room is carried to Seating", function()
	local g = groupOf("A", 0, 0, { seat() })
	g.room = "N4"
	eq(SeatGroups.view({ g }, {}, nil, { PlayerNear = 3 })[1].room, "N4", "the room")
end)

-- ---------------------------------------------------------------- entry (benches)
-- a booth bench's three 3.9-wide seats at a 4-stud pitch (GrillTable_137.5_180's: x 133.5, 137.5, 141.5), the glass
-- at the high end: only the open end's seat is near its approach
local function benchRow(nears)
	local row = {}
	for i, n in nears do
		row[i] = { a = 129.5 + 4 * i, w = 3.9, near = n }
	end
	return row
end

test("entry: a booth seat closed by the glass, and the middle one, are taken from the open end", function()
	local row = benchRow({ true, false, false })
	eq(SeatGroups.entry(row, 3, 2), 1, "the glass end")
	eq(SeatGroups.entry(row, 2, 2), 1, "the middle")
	eq(SeatGroups.entry(row, 1, 2), nil, "the open end sits from the floor")
end)

test("entry: the nearest near seat, either way along (the glass at the low end; a near seat at each end)", function()
	eq(SeatGroups.entry(benchRow({ false, false, true }), 1, 2), 3, "glass at the low end")
	local both = benchRow({ true, false, false, true })
	eq(SeatGroups.entry(both, 2, 2), 1, "second: the low end")
	eq(SeatGroups.entry(both, 3, 2), 4, "third: the high end")
end)

test("entry: none when no seat of the bench is near", function()
	eq(SeatGroups.entry(benchRow({ false, false, false }), 2, 2), nil)
end)

test("entry: a gap a body fits in ends the bench", function()
	-- seats at 0, 4 and 10, 3.9 wide: 0.1 between the first two, 2.1 before the third
	local row = { { a = 0, w = 3.9, near = true }, { a = 4, w = 3.9, near = false }, { a = 10, w = 3.9, near = false } }
	eq(SeatGroups.entry(row, 2, 2), 1, "joined")
	eq(SeatGroups.entry(row, 3, 2), nil, "past the gap")
	eq(SeatGroups.entry(row, 3, 2.5), 1, "a wider gap allowed")
end)

-- ---------------------------------------------------------------- curved benches (brief 20: the horseshoe booths)
-- a horseshoe of five seats on a circle of radius 5 round (0, 0), each facing the centre, its 270-degree banquette
-- opening south: the seats' middles at 342, 36, 90, 144 and 198 degrees, so the opening between the end seats'
-- middles is 144 degrees round 270
local HORSESHOE_DEG = { 342, 36, 90, 144, 198 }
local function horseshoe(radius)
	local seats = {}
	for i, d in HORSESHOE_DEG do
		local t = math.rad(d)
		seats[i] = { p = { radius * math.cos(t), radius * math.sin(t) }, look = { -math.cos(t), -math.sin(t) } }
	end
	return seats
end

-- a number within tol (default 1e-6) of the expected; the mouth's places are written to 4 decimals
local function close(a, b, what, tol)
	if math.abs(a - b) > (tol or 1e-6) then
		error(string.format("%s: expected %.6f, got %.6f", what or "value", b, a), 2)
	end
end
local DECIMALS_4 = 1e-4

test("ring: a horseshoe's seats face one centre, at one radius, whichever seat asks", function()
	local seats = horseshoe(5)
	for j = 1, #seats do
		local r = SeatGroups.ring(seats, j, 1.25)
		assert(r, "seat " .. j .. " finds the curve")
		close(r.centre[1], 0, "centre x")
		close(r.centre[2], 0, "centre y")
		close(r.radius, 5, "radius")
		same(r.members, { 1, 2, 3, 4, 5 }, "seat " .. j .. "'s members")
	end
end)

test("ring: none for a straight bench (parallel looks), two seats, or seats off the circle", function()
	local bench =
		{ { p = { 0, 0 }, look = { 0, 1 } }, { p = { 4, 0 }, look = { 0, 1 } }, { p = { 8, 0 }, look = { 0, 1 } } }
	eq(SeatGroups.ring(bench, 2, 1.25), nil, "a straight bench")
	local two = horseshoe(5)
	two = { two[1], two[2] }
	eq(SeatGroups.ring(two, 1, 1.25), nil, "two seats are not a curve")
	-- a U booth's side seats facing each other (parallel, skipped) and a back seat: only one other meets the back's
	-- look at each point
	local u =
		{ { p = { 0, -3 }, look = { 0, 1 } }, { p = { -3, 1 }, look = { 1, 0 } }, { p = { 3, 2 }, look = { -1, 0 } } }
	eq(SeatGroups.ring(u, 1, 1.25), nil, "a U's back seat")
	-- the horseshoe with its back seat pulled 2 in: off the others' circle by more than the tolerance
	local off = horseshoe(5)
	off[3].p = { 0, 3 }
	eq(SeatGroups.ring(off, 3, 1.25), nil, "the back seat off the circle")
	same(SeatGroups.ring(off, 1, 1.25).members, { 1, 2, 4, 5 }, "the rest still a curve without it")
end)

test("around and entry: a horseshoe in order from its opening, each inner seat taken from the nearer end", function()
	local seats = horseshoe(5)
	local points = {}
	for i, s in seats do
		points[i] = s.p
	end
	-- from the opening (the widest gap, 198 to 342 degrees) round: 342, 36, 90, 144, 198
	same(SeatGroups.around(points, { 0, 0 }), { 1, 2, 3, 4, 5 })
	-- along the arc: 54 degrees (0.3 pi radians) a seat on radius 5, 3.5 wide: 1.21 between neighbours, joined
	local row = {}
	for k = 1, 5 do
		row[k] = { a = 5 * (k - 1) * math.pi * 0.3, w = 3.5, near = k == 1 or k == 5 }
	end
	eq(SeatGroups.entry(row, 2, 2), 1, "the second from its end")
	eq(SeatGroups.entry(row, 4, 2), 5, "the fourth from its end")
	eq(SeatGroups.entry(row, 3, 2), 1, "the back seat: either end, the first found")
	eq(SeatGroups.entry(row, 1, 2), nil, "an end seat sits from the opening")
	eq(SeatGroups.entry(row, 5, 2), nil, "the other end too")
end)

test("mouth: the places by a horseshoe's end seats lie in its opening, up to its middle", function()
	local open = math.rad(144)
	-- the first end seat (342 degrees) into the opening the way angles fall: 3 and 5 along the arc past its middle
	-- (half its width 1.5 + a gap 1.5, then a step 2), the next (7, 80 degrees) past the opening's middle (72)
	local a = SeatGroups.mouth({ 0, 0 }, 5, math.rad(342), -1, 1.5, 1.5, 2, open)
	eq(#a, 2, "the first end's places")
	close(a[1][1], -1.703, "first place x", DECIMALS_4)
	close(a[1][2], -2.4152, "first place y", DECIMALS_4)
	close(a[2][1], -3.4861, "second place x", DECIMALS_4)
	close(a[2][2], -3.2912, "second place y", DECIMALS_4)
	-- the other end (198 degrees) the way angles grow: the mirror image across the opening's middle (270)
	local b = SeatGroups.mouth({ 0, 0 }, 5, math.rad(198), 1, 1.5, 1.5, 2, open)
	eq(#b, 2, "the other end's places")
	close(b[1][1], 1.703, "its first place x", DECIMALS_4)
	close(b[1][2], -2.4152, "its first place y", DECIMALS_4)
	close(b[2][1], 3.4861, "its second place x", DECIMALS_4)
	close(b[2][2], -3.2912, "its second place y", DECIMALS_4)
	-- every place is in the opening: south of the horseshoe's end seats' middles, between 198 and 342 degrees
	for _, list in { { a, 342 }, { b, 198 } } do
		local t = math.rad(list[2])
		for _, o in list[1] do
			local x, y = 5 * math.cos(t) + o[1], 5 * math.sin(t) + o[2]
			local d = math.deg(math.atan2(y, x)) % 360
			assert(d > 198 and d < 342, string.format("a place at %.1f degrees is not in the opening", d))
		end
	end
	eq(#SeatGroups.mouth({ 0, 0 }, 5, math.rad(342), -1, 1.5, 1.5, 2, math.rad(40)), 0, "a gap too narrow: none")
end)

-- ---------------------------------------------------------------- joined benches (brief 66 answer 25: the U booths)
-- Booth_168's nine seats as Fitout.booth lays them (plan positions from the mock build): the back run (1-3, 4.9 long,
-- facing +y) and the west (4-6) and east (7-9) arms (4.13 long, facing in), each 2.5 deep; its opening is at +y
local BENCH_CFG = { ApproachGap = 1.5, StandRoom = 2 }
local function boothRecs()
	local recs = {}
	for _, x in { 171, 176, 181 } do
		table.insert(recs, { p = { x, 5.05 }, look = { 0, 1 }, w = 4.9, d = 2.5 })
	end
	for _, side in { { 169.75, 1 }, { 182.25, -1 } } do
		for _, y in { 8.41, 12.64, 16.87 } do
			table.insert(recs, { p = { side[1], y }, look = { side[2], 0 }, w = 4.13, d = 2.5 })
		end
	end
	return recs
end
local function ks(steps)
	local out = {}
	for i, st in steps do
		out[i] = st.k
	end
	return out
end

-- fails when a U booth's three runs stay three benches (its inner seats then sit from approaches inside the U, which
-- the turned building's navmesh cannot reach)
test("line: a U booth's three runs join round its corners into one bench, end to end, whichever seat asks", function()
	for _, j in { 2, 4, 6, 8 } do
		local steps, joined = SeatGroups.line(boothRecs(), j, BENCH_CFG)
		eq(joined, true, "joined, asked by " .. j)
		-- the east arm from its open end, the back from east to west, the west arm out to its open end
		same(ks(steps), { 9, 8, 7, 3, 2, 1, 4, 5, 6 }, "order, asked by " .. j)
	end
	local steps = SeatGroups.line(boothRecs(), 5, BENCH_CFG)
	-- measured centre to centre: 4.23 along an arm, sqrt(1.25^2 + 3.36^2) round a corner, 5 along the back
	local corner = math.sqrt(1.25 ^ 2 + 3.36 ^ 2)
	local along = { 0, 4.23, 8.46 }
	for _, d in { corner, 5, 5, corner, 4.23, 4.23 } do
		table.insert(along, along[#along] + d)
	end
	for i, st in steps do
		close(st.a, along[i], "along " .. i)
	end
	-- each corner's edges 3.36 - 1.25 - 2.065 apart, less than StandRoom
	close(steps[4].edge, 0.045, "the east corner's edges", DECIMALS_4)
	close(steps[7].edge, 0.045, "the west corner's edges", DECIMALS_4)
end)

-- fails when the end seats lose the opening's approach, or it points anywhere but out of the U's mouth
test("line: a joined bench's end seats are approached from its opening, out along their arms", function()
	local recs = boothRecs()
	local steps = SeatGroups.line(recs, 2, BENCH_CFG)
	-- half the seat's long side + ApproachGap past its middle: 4.13 / 2 + 1.5 = 3.565 along +y
	for _, i in { 1, 9 } do
		local st = steps[i]
		local p = recs[st.k].p
		eq(#st.extra, 1, "one opening point at end " .. i)
		close(p[2] + st.extra[1][2], 20.435, "the opening's y at end " .. i, DECIMALS_4)
		close(st.extra[1][1], 0, "straight out along the arm at end " .. i)
	end
	close(recs[steps[1].k].p[1], 182.25, "the east end")
	close(recs[steps[9].k].p[1], 169.75, "the west end")
	for i = 2, 8 do
		eq(steps[i].extra, nil, "no opening at inner seat " .. i)
	end
end)

-- fails when a bench elsewhere changes: a straight run, two facing rows (a banquette and its club chairs), an L facing
-- out (a sofa's corner), an inner corner with a body's room between, or a horseshoe
test("line: straight benches, facing rows, outward and open corners and horseshoes stay as they were", function()
	local row = {
		{ p = { 133.5, 0 }, look = { 0, 1 }, w = 3.9, d = 2.5 },
		{ p = { 137.5, 0 }, look = { 0, 1 }, w = 3.9, d = 2.5 },
		{ p = { 141.5, 0 }, look = { 0, 1 }, w = 3.9, d = 2.5 },
	}
	local steps, joined = SeatGroups.line(row, 2, BENCH_CFG)
	eq(joined, false, "a straight run")
	-- ordered along the seat's right ({ -look.y, look.x } = -x), at its offset along it, as before
	same(ks(steps), { 3, 2, 1 }, "a straight run's order")
	close(steps[1].a, -4, "the far seat's offset")
	eq(steps[1].edge, nil, "no edges kept on a straight run")
	local facing = table.clone(row)
	for _, x in { 133.5, 137.5, 141.5 } do
		table.insert(facing, { p = { x, 6 }, look = { 0, -1 }, w = 3.9, d = 2.5 })
	end
	local _, facingJoined = SeatGroups.line(facing, 2, BENCH_CFG)
	eq(facingJoined, false, "two facing rows")
	-- the U's west arm turned to face out (west): the back's west end and the arm's end are a corner facing out
	local out = boothRecs()
	for i = 4, 6 do
		out[i].look = { -1, 0 }
	end
	same(ks((SeatGroups.line(out, 2, BENCH_CFG))), { 9, 8, 7, 3, 2, 1 }, "an outward corner does not join")
	-- the west arm moved 2.5 further from the back: its end's edges 2.545 from the back seat's, a body's room
	local apart = boothRecs()
	for i = 4, 6 do
		apart[i].p = { apart[i].p[1], apart[i].p[2] + 2.5 }
	end
	same(ks((SeatGroups.line(apart, 2, BENCH_CFG))), { 9, 8, 7, 3, 2, 1 }, "a corner with room between does not join")
	local shoe = {}
	for i, s in horseshoe(5) do
		shoe[i] = { p = s.p, look = s.look, w = 3.5, d = 2.5 }
	end
	local curved, curvedJoined = SeatGroups.line(shoe, 3, BENCH_CFG)
	eq(curvedJoined, false, "a horseshoe is curved, not joined")
	same(ks(curved), { 1, 2, 3, 4, 5 }, "a horseshoe from its opening")
	eq(#curved[1].extra, #SeatGroups.mouth({ 0, 0 }, 5, math.rad(342), -1, 1.75, 1.5, 2, math.rad(144)), "its mouth")
	eq(curved[3].extra, nil, "its back seat has no opening")
end)

-- fails when a booth's seating groups differ from scan's split of the table, or an inner seat's slide crosses another
-- group's seats (the nearer end of the bench) instead of coming from its own group's end
test("split and entry: a U booth's 6 + 3 groups, each inner seat taken from its own group's end", function()
	local recs = boothRecs()
	local points = {}
	for i, r in recs do
		points[i] = r.p
	end
	-- round the middle from the opening (the widest gap): the west arm out to in, the back west to east, the east arm
	same(SeatGroups.split(points, 6), { { 6, 5, 4, 1, 2, 3 }, { 7, 8, 9 } }, "scan's split")
	same(SeatGroups.groups(points, 6), { 1, 1, 1, 1, 1, 1, 2, 2, 2 }, "each seat's group")
	-- the joined bench in order, only its two ends near
	local groups = SeatGroups.groups(points, 6)
	local row = SeatGroups.line(recs, 2, BENCH_CFG)
	for i, st in row do
		st.g = groups[st.k]
		st.near = i == 1 or i == #row
	end
	eq(SeatGroups.entry(row, 4, 2), 9, "the back's east seat: from the west end, though the east end is nearer")
	eq(SeatGroups.entry(row, 7, 2), 9, "the west arm's inner seat: the west end")
	eq(SeatGroups.entry(row, 3, 2), 1, "the east arm's inner seat: the east end")
	eq(SeatGroups.entry(row, 2, 2), 1, "the east arm's middle: the east end")
	eq(SeatGroups.entry(row, 1, 2), nil, "an end seat sits from its opening")
	-- a group with no end of its own (the middle of three) has no way in
	local middle = {}
	for i, g in { 1, 1, 2, 2, 2, 3, 3 } do
		middle[i] = { a = 4 * i, w = 3.9, near = i == 1 or i == 7, g = g }
	end
	eq(SeatGroups.entry(middle, 4, 2), nil, "a middle group: none")
	eq(SeatGroups.entry(middle, 2, 2), 1, "the first group's: its end")
end)

-- ---------------------------------------------------------------- leaving a joined bench (brief 66 answers 25, 27)
-- Booth_168's bench for its j-th seat along the joined bench, as SeatGroups.bench makes it from line and entry: from
-- (the recs index of the end seat it is taken from) and points (that end's approaches: its opening's first, then one
-- beside it), and the seat's own first approach, in front of it inside the U (half its depth + ApproachGap along its
-- look), the point a sitter set onto it holds
local function leaving(j: number)
	local recs = boothRecs()
	local points = {}
	for i, r in recs do
		points[i] = r.p
	end
	local groups = SeatGroups.groups(points, 6)
	local row = SeatGroups.line(recs, 2, BENCH_CFG)
	for i, st in row do
		st.g = groups[st.k]
		st.near = i == 1 or i == #row
	end
	local i = SeatGroups.entry(row, j, 2)
	local endRec, own = recs[row[i].k], recs[row[j].k]
	local opening = { endRec.p[1] + row[i].extra[1][1], endRec.p[2] + row[i].extra[1][2] }
	local reach = own.d / 2 + BENCH_CFG.ApproachGap
	local beside = { endRec.p[1] + endRec.look[1] * reach, endRec.p[2] }
	local inside = { own.p[1] + own.look[1] * reach, own.p[2] + own.look[2] * reach }
	return { from = row[i].k, points = { opening, beside } }, inside
end

-- fails when a Life guest on a U's inner seat, slid out to its end, steps off to the approach stored as it sat (one
-- inside the U, the guest's own seat's when it was set onto it): that point lies on the booth's navmesh island, so its
-- next walk finds no path out (as TestPlace2 showed for a club dancer, below)
test("leaveTo: a Life guest slid out of a U's inner seat steps off to the end seat's opening, not inside", function()
	local bench, inside = leaving(7)
	eq(bench.from, 6, "the west arm's inner seat is taken from the west end")
	close(inside[1], 172.5, "the inner seat's own approach lies inside the U")
	local off = SeatGroups.leaveTo(bench, true, inside)
	eq(off, bench.points[1], "the end seat's opening")
	close(off[1], 169.75, "the opening's x, out along the west arm")
	close(off[2], 20.435, "the opening's y, past the U's mouth", DECIMALS_4)
	eq(SeatGroups.leaveTo(bench, true, bench.points[2]), bench.points[2], "an end approach it walked up to is kept")
	eq(SeatGroups.leaveTo(bench, false, inside), inside, "no slide: where it sat from")
	eq(SeatGroups.leaveTo(nil, false, inside), inside, "a plain seat: where it sat from")
end)

-- fails when a club dancer on a U's inner seat holding that seat's own first approach (inside the U), or one holding no
-- approach, slid out to its end, steps off inside the booth or not at all: ClubLifeDancer.sit
-- then walks it from the booth's navmesh island to a dancing spot and finds no path (TestPlace2, VipBooth_190: "Dahye
-- NoPath at plan 194.2,88.0", then "set onto a dancing spot: NoPath")
test("leaveTo: a club dancer placed on a U's inner seat, slid out, steps off to the end seat's opening", function()
	local bench, inside = leaving(4)
	eq(bench.from, 6, "the back's east seat is taken from its own group's end, the west arm's")
	eq(SeatGroups.leaveTo(bench, true, inside), bench.points[1], "the placed dancer: the end seat's opening")
	eq(SeatGroups.leaveTo(bench, true, nil), bench.points[1], "no approach held: the end seat's opening")
	close(bench.points[1][2], 20.435, "the opening's y, past the U's mouth", DECIMALS_4)
	eq(SeatGroups.leaveTo(bench, false, inside), inside, "its slide's way still taken: where it sat from")
end)

-- fails when a dancer placed on a U's inner seat at the club's start holds an approach inside the U (ClubLifeSpawn.seatAt
-- stores its bench's first point, bench.points[1], as LifeWarm sets a guest): then a stand-up whose slide's way is still
-- taken steps off onto the booth's navmesh island
test("seatAt's approach: a dancer placed on a U's inner seat holds one outside the U, slid out or not", function()
	local bench, inside = leaving(4)
	local held = bench.points[1]
	local recs = boothRecs()
	local mouth = recs[bench.from].p[2] + recs[bench.from].w / 2
	assert(held[2] > mouth, string.format("the held approach's y %.3f lies past the U's mouth %.3f", held[2], mouth))
	assert(inside[2] < mouth, "the inner seat's own approach lies inside the U")
	eq(SeatGroups.leaveTo(bench, false, held), held, "its slide's way still taken: past the mouth all the same")
	eq(SeatGroups.leaveTo(bench, true, held), held, "slid out: the same point")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
