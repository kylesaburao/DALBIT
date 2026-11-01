--!strict
-- Offline tests for the dropped items' rules (ReplicatedStorage/DalbitFood/DropRules.luau): the per-player drop limit
-- with the oldest removed first, the tidy-away expiry, a TAKE at the tool limit, the TAKE prompt's words and the table a
-- spill is at.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/drop_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Hand = require("../Hand")
local DropRules = require("../DropRules")

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local err = ""
	local ok = xpcall(fn, function(e: any)
		err = tostring(e)
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. err)
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the test's own values (not Kit's)
local DROP_MAX = 3
local SECONDS = 120
local MAX = 10

local function drops(n: number): { DropRules.Drop }
	local out: { DropRules.Drop } = {}
	for i = 1, n do
		table.insert(out, { id = "d" .. i, at = i })
	end
	return out
end

test("drops below the limit are all kept, oldest first", function()
	local kept, removed = DropRules.add(drops(1), { id = "new", at = 5 }, DROP_MAX)
	eq(#kept, 2)
	eq(#removed, 0)
	eq(kept[1].id, "d1")
	eq(kept[2].id, "new")
end)

test("one past the limit removes that player's oldest (answer 67)", function()
	local kept, removed = DropRules.add(drops(DROP_MAX), { id = "new", at = 10 }, DROP_MAX)
	eq(#kept, DROP_MAX)
	eq(#removed, 1)
	eq(removed[1].id, "d1", "the oldest goes")
	eq(kept[#kept].id, "new", "the new drop stays")
end)

test("the oldest is by drop time, not list order", function()
	local list: { DropRules.Drop } = { { id = "late", at = 9 }, { id = "early", at = 1 }, { id = "mid", at = 4 } }
	local kept, removed = DropRules.add(list, { id = "new", at = 12 }, DROP_MAX)
	eq(removed[1].id, "early")
	eq(kept[1].id, "mid")
end)

test("add leaves its input untouched", function()
	local list = drops(DROP_MAX)
	DropRules.add(list, { id = "new", at = 10 }, DROP_MAX)
	eq(#list, DROP_MAX)
	eq(list[1].id, "d1")
end)

test("a drop expires after the tidy-away time (answer 12)", function()
	local d: DropRules.Drop = { id = "d", at = 100 }
	eq(DropRules.isExpired(d, 100 + SECONDS - 1, SECONDS), false, "just before")
	eq(DropRules.isExpired(d, 100 + SECONDS, SECONDS), true, "at the time")
	local list: { DropRules.Drop } = { { id = "old", at = 0 }, { id = "fresh", at = 100 } }
	local gone = DropRules.expired(list, SECONDS + 1, SECONDS)
	eq(#gone, 1)
	eq(gone[1].id, "old")
end)

test("a TAKE at the tool limit is refused HandsFull (answer 60)", function()
	eq(DropRules.take(MAX - 1, MAX), true)
	local ok, why = DropRules.take(MAX, MAX)
	eq(ok, false)
	eq(why, Hand.REASON.HandsFull)
end)

test("the TAKE prompt reads the word and the name in capitals (answer 48)", function()
	eq(DropRules.promptText("TAKE", "Somaek"), "TAKE SOMAEK")
	eq(DropRules.promptText("TAKE", ""), "TAKE", "no name: the word alone")
end)

-- a top of 4 by 2 studs, the point at (dx, dy, dz) in its frame
local function top(key: string, dx: number, dy: number, dz: number): DropRules.Top
	return { key = key, dx = dx, dy = dy, dz = dz, sizeX = 4, sizeZ = 2 }
end
local REACH, BAND = 3, 2.5

test("a point over a top is at that table", function()
	eq(DropRules.tableAt({ top("G1", 1, 0.1, 0.5) }, REACH, BAND), "G1")
end)

test("a point beside a top within reach is at it; one past reach is at none", function()
	eq(DropRules.tableAt({ top("G1", 2 + 2.9, -2, 0) }, REACH, BAND), "G1", "the floor beside it")
	eq(DropRules.tableAt({ top("G1", 2 + 3.1, -2, 0) }, REACH, BAND), nil)
end)

test("a top a storey above or below is not the point's table", function()
	eq(DropRules.tableAt({ top("G1", 0, -BAND - 1, 0) }, REACH, BAND), nil)
	eq(DropRules.tableAt({ top("G1", 0, BAND + 1, 0) }, REACH, BAND), nil)
end)

test("of two tops the nearer wins; a tie goes to the lower key", function()
	eq(DropRules.tableAt({ top("G2", 3, 0, 0), top("G1", 4, 0, 0) }, REACH, BAND), "G2")
	eq(DropRules.tableAt({ top("G2", 3, 0, 0), top("G1", 3, 0, 0) }, REACH, BAND), "G1")
	eq(DropRules.tableAt({}, REACH, BAND), nil, "no tables")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("drop_rules: " .. table.concat(failed, ", "))
end
