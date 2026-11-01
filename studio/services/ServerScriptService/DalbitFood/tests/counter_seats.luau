--!strict
-- Offline tests for the communal counter's seat numbers (bug 5, the user: "SEAT 1 to 42 across"): CounterSeats on a
-- stand-in counter of three grill sections. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/counter_seats.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local CounterSeats = require("../CounterSeats")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ...any)
	local ok, err = pcall(fn)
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

local PREFIX = "Counter_"

-- a stand-in counter: three stools a row at plan x 10, 14, 18, the south row at plan y 2, the north row at plan y 8;
-- the seats named by row and x, listed north first and east to west, so the order is the rule's and not the input's
local function counter(): { CounterSeats.PlanSeat<string> }
	local seats = {}
	for _, row in { { side = "N", y = 8 }, { side = "S", y = 2 } } do
		for _, x in { 18, 14, 10 } do
			table.insert(seats, { seat = row.side .. x, x = x, y = row.y })
		end
	end
	return seats
end

test("south row west to east, then north row west to east", function()
	local n = CounterSeats.number(counter())
	eq(n.S10, 1, "south west")
	eq(n.S14, 2, "south middle")
	eq(n.S18, 3, "south east")
	eq(n.N10, 4, "north west")
	eq(n.N14, 5, "north middle")
	eq(n.N18, 6, "north east")
end)

test("the count comes from the seats: one number per seat, no gaps", function()
	local seats = counter()
	table.insert(seats, { seat = "S22", x = 22, y = 2 })
	local n = CounterSeats.number(seats)
	local seen, count = {}, 0
	for _, v in n do
		count += 1
		seen[v] = true
	end
	eq(count, 7, "seats numbered")
	for i = 1, 7 do
		eq(seen[i], true, "number " .. i)
	end
	eq(n.S22, 4, "the new south east stool ends the south row")
	eq(n.N10, 5, "the north row starts after it")
end)

test("a section's seats keep their counter-wide numbers (two facing two at x 14 and 18)", function()
	local n = CounterSeats.number(counter())
	local section = { "S14", "S18", "N14", "N18" }
	local want = { 2, 3, 5, 6 }
	for i, seat in section do
		eq(n[seat], want[i], seat)
	end
end)

test("a counter with one row numbers it west to east", function()
	local n = CounterSeats.number({
		{ seat = "b", x = 5, y = 1 },
		{ seat = "a", x = 1, y = 1 },
	})
	eq(n.a, 1, "west")
	eq(n.b, 2, "east")
end)

test("no seats: no numbers", function()
	eq(next(CounterSeats.number({})), nil, "empty")
end)

test("isCounter: the sections' keys by their prefix", function()
	eq(CounterSeats.isCounter(PREFIX .. 1, PREFIX), true, "a section")
	eq(CounterSeats.isCounter(PREFIX .. 12, PREFIX), true, "a later section")
	eq(CounterSeats.isCounter("Grill_3", PREFIX), false, "a grill table")
	eq(CounterSeats.isCounter(PREFIX, ""), false, "an empty prefix matches nothing")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAIL counter_seats: " .. table.concat(failed, ", "))
end
