--!strict
-- Offline tests for the PlayKit's structural-lock rules (ServerStorage.DalbitPlayKit.PlayKitLocksRules; brief 70 item 2,
-- studio/gates/locks.luau at parity). They catch: a structural part not Locked or not Anchored passing, a part not
-- structural but Locked passing, a part with both faults counted once, the failure list not capped at MAX_LISTED while the
-- failed count and `more` still cover the rest, a root with no structural part passing, a missing root passing, and a
-- verdict PASS with no rows or with one failing row. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_locks_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../PlayKitLocksRules")

local NAMES = Rules.NAMES

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function part(path: string, structural: boolean, locked: boolean, anchored: boolean): Rules.Part
	return { path = path, structural = structural, locked = locked, anchored = anchored }
end

test("a root of locked, anchored structural parts and unlocked others passes with its counts", function()
	local t = Rules.newTally()
	Rules.add(t, part("W.A", true, true, true))
	Rules.add(t, part("W.B", true, true, true))
	Rules.add(t, part("W.Chair", false, false, false))
	local row = Rules.row("W", t)
	check(row.verdict == NAMES.Verdict.Pass, "verdict " .. row.verdict)
	check(row.structural == 2 and row.locked == 2 and row.anchored == 2, "structural counts")
	check(row.notStructural == 1 and row.notStructuralLocked == 0 and row.failed == 0, "other counts")
	check(#row.failures == 0 and #row.notes == 0 and row.more == 0, "a passing root lists nothing")
end)

test("each fault fails the root and is named with its path, a double fault twice", function()
	local t = Rules.newTally()
	Rules.add(t, part("W.A", true, false, true))
	Rules.add(t, part("W.B", true, true, false))
	Rules.add(t, part("W.C", true, false, false))
	Rules.add(t, part("W.D", false, true, false))
	Rules.add(t, part("W.E", true, true, true))
	local row = Rules.row("W", t)
	check(row.verdict == NAMES.Verdict.Fail, "a faulty root passed")
	check(row.failed == 5 and #row.failures == 5, "failed " .. row.failed)
	check(row.failures[1] == NAMES.Fault.Unlocked .. " W.A", "first failure " .. row.failures[1])
	check(row.failures[2] == NAMES.Fault.Unanchored .. " W.B", "second failure " .. row.failures[2])
	check(row.failures[5] == NAMES.Fault.Stray .. " W.D", "last failure " .. row.failures[5])
	check(row.locked == 2 and row.anchored == 2 and row.notStructuralLocked == 1, "counts " .. row.locked)
end)

test("the failure list stops at MAX_LISTED while failed and more count the rest", function()
	local t = Rules.newTally()
	local extra = 7
	for i = 1, NAMES.MAX_LISTED + extra do
		Rules.add(t, part("W.P" .. i, false, true, true))
	end
	local row = Rules.row("W", t)
	check(#row.failures == NAMES.MAX_LISTED, "listed " .. #row.failures)
	check(row.failed == NAMES.MAX_LISTED + extra and row.more == extra, "failed " .. row.failed .. " more " .. row.more)
end)

test("a root with no structural part fails with a note even when nothing else is wrong", function()
	local t = Rules.newTally()
	Rules.add(t, part("W.Chair", false, false, false))
	local row = Rules.row("W", t)
	check(row.verdict == NAMES.Verdict.Fail and row.failed == 0, "an unlocked build passed")
	check(row.notes[1] == NAMES.Fault.NoStructural, "no note")
	check(Rules.row("W", Rules.newTally()).verdict == NAMES.Verdict.Fail, "an empty root passed")
end)

test("a missing root is a failing row", function()
	local row = Rules.missing("Dalbit.Building")
	check(row.verdict == NAMES.Verdict.Fail and row.failed == 1, "a missing root passed")
	check(row.failures[1] == NAMES.Fault.Missing .. " Dalbit.Building", row.failures[1])
end)

test("the verdict is PASS only for at least one row and every row passing", function()
	local good = Rules.newTally()
	Rules.add(good, part("W.A", true, true, true))
	local goodRow = Rules.row("W", good)
	check(Rules.verdict({}) == NAMES.Verdict.Fail, "no rows passed")
	check(Rules.verdict({ goodRow }) == NAMES.Verdict.Pass, "a good row failed")
	check(Rules.verdict({ goodRow, Rules.missing("X") }) == NAMES.Verdict.Fail, "a failing row was outvoted")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("playkit_locks_rules: " .. table.concat(failed, ", "))
end
