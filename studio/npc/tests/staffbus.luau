-- Offline tests for clocking in's bookkeeping (StaffBus, phase 6c's job hooks): which NPC a taker stands in for,
-- giving it back, nil when no NPC of the role is free. Run from the repo root:
--     luau studio/npc/tests/staffbus.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StaffBus = require("../StaffBus")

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function record(name: string, role: string)
	return { name = name, entry = { role = role } }
end

test("take: the first free NPC of the role; another taker gets the next; nil when none is left", function()
	local book = StaffBus.new()
	local a, b, cook = record("CookA", "Cook"), record("CookB", "Cook"), record("PassCook", "Pass")
	local records = { cook, a, b }
	eq(StaffBus.take(book, "p1", records, "Cook"), a, "p1 retires CookA")
	eq(StaffBus.take(book, "p2", records, "Cook"), b, "p2 retires CookB")
	eq(StaffBus.take(book, "p3", records, "Cook"), nil, "no cook left")
	eq(StaffBus.take(book, "p3", records, "Server"), nil, "no NPC of the role at all")
	eq(StaffBus.holder(book, a), "p1")
	eq(StaffBus.holder(book, cook), nil, "the pass is not held")
end)

test("take: a taker who holds one keeps it, whatever role it asks again", function()
	local book = StaffBus.new()
	local a = record("CookA", "Cook")
	local records = { a, record("PassCook", "Pass") }
	eq(StaffBus.take(book, "p1", records, "Cook"), a)
	eq(StaffBus.take(book, "p1", records, "Pass"), a, "still CookA")
end)

test("give: returns the NPC, frees it for the next taker; nil for a taker holding none", function()
	local book = StaffBus.new()
	local a = record("CookA", "Cook")
	local records = { a }
	StaffBus.take(book, "p1", records, "Cook")
	eq(StaffBus.give(book, "p1"), a, "CookA back")
	eq(StaffBus.holder(book, a), nil, "held by nobody")
	eq(StaffBus.give(book, "p1"), nil, "nothing more to give")
	eq(StaffBus.take(book, "p2", records, "Cook"), a, "free again")
end)

test("take by names: a posted worker or any entry named; the first free of the set; role and names agree", function()
	local book = StaffBus.new()
	local a, b, dj = record("CookA", "Cook"), record("CookB", "Cook"), record("HallDj", "Dj")
	local records = { dj, a, b }
	eq(StaffBus.take(book, "p1", records, { HallDj = true }), dj, "a posted worker by name")
	eq(StaffBus.take(book, "p2", records, { CookB = true, CookA = true }), a, "the first free of the set")
	eq(StaffBus.take(book, "p3", records, { CookA = true }), nil, "its only name is held")
	eq(StaffBus.take(book, "p3", records, { CookB = true }), b, "another name of the set")
	eq(StaffBus.take(book, "p4", records, {}), nil, "an empty set names nobody")
	eq(StaffBus.holder(book, dj), "p1")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("staffbus tests failed: " .. table.concat(failed, "; "))
end
