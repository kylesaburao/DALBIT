-- Offline tests for SeatGroups' pure grouping (chunk, order, axis, around, nearest, rows) and its view over stand-in
-- seats and players. Run from the repo root:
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
		{ 235, 39.5 }, { 235, 43.5 }, { 235, 47.5 }, { 235, 51.5 }, { 235, 55.5 }, { 235, 59.5 },
		{ 227, 41.5 }, { 227, 49.5 }, { 227, 57.5 },
	}
	local tables = { { 231, 41.5 }, { 231, 49.5 }, { 231, 57.5 } }
	same(SeatGroups.nearest(seats, tables), { { 1, 2, 7 }, { 3, 4, 8 }, { 5, 6, 9 } })
end)

test("nearest: the sunken lounge's six sofas to its two coffee tables", function()
	-- the sofas' middles: a foot sofa south of each table and two side sofas
	local sofas = {
		{ 176.5, 223.75 }, { 170.75, 227.5 }, { 182.25, 227.5 },
		{ 197.5, 223.75 }, { 191.75, 227.5 }, { 203.25, 227.5 },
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

local CFG = { PlayerNear = 6 }

local function groupOf(key, x, z, seats)
	return {
		key = key, zone = "Lower.Bar", venue = "Hwa", seats = seats, capacity = #seats,
		centre = { X = x, Y = 0, Z = z },
	}
end

test("view: free, npc (parties only) and player per group", function()
	local a, b, c, d = { seat(), seat() }, { seat(), seat() }, { seat(), seat() }, { seat(), seat() }
	local e = { seat(), seat() }
	local groups = {
		groupOf("A", 0, 0, a), groupOf("B", 20, 0, b), groupOf("C", 40, 0, c), groupOf("D", 60, 0, d),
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

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
