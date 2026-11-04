--!strict
-- Offline tests for the lift front's row of points (the pure module studio/club/ClubLifeFrontRow.luau): the door
-- line's axis and the row's distances from the lift front. Run from the repo root:
--     luau studio/club/tests/clublifefrontrow.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The counts and steps
-- are the tests' own (Kit.ClubLife.LiftFront's shape, not its numbers), so the expectations don't move when Kit is
-- tuned.
local Row = require("../ClubLifeFrontRow")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function list(t: { number }): string
	local out = {}
	for _, v in t do
		table.insert(out, tostring(v))
	end
	return table.concat(out, ",")
end

local function eq(a: string, b: string, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, b, a), 2)
	end
end

test("axis: a door line along plan x or y, either way round", function()
	eq(list(Row.axis({ 48, 164, 56, 164 })), "1,0", "along +x")
	eq(list(Row.axis({ 56, 164, 48, 164 })), "-1,0", "along -x")
	eq(list(Row.axis({ 44, 120, 44, 128 })), "0,1", "along +y")
	eq(list(Row.axis({ 10, 0, 12, 9 })), "0,1", "the longer side")
end)

test("offsets: one point is the lift front itself", function()
	eq(list(Row.offsets(1, 4)), "0", "one")
end)

test("offsets: an odd row is centred on the front, nearest first, the negative side before the positive", function()
	eq(list(Row.offsets(3, 4)), "0,-4,4", "three")
	eq(list(Row.offsets(5, 2)), "0,-2,2,-4,4", "five")
end)

test("offsets: an even row straddles the front, step apart", function()
	eq(list(Row.offsets(2, 4)), "-2,2", "two")
	eq(list(Row.offsets(4, 3)), "-1.5,1.5,-4.5,4.5", "four")
end)

test("offsets: none for an empty row", function()
	eq(list(Row.offsets(0, 4)), "", "zero")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " lift front row test(s) failed: " .. table.concat(failed, "; "))
end
