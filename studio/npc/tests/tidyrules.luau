--!strict
-- Offline tests for the servers' tidy (brief 37 answers 29 and 81: studio/npc/TidyRules.luau): the vessels grouped by
-- table (each through TidyRules.entry, as LifeTidy derives it from the vessel's key attribute and Pivot position, a
-- missing Pivot or key leaving it out), the nearest unclaimed table picked, stale jobs found, and the collection with
-- and without FoodBus.collectEmpty.
-- Run from the repo root:
--     luau studio/npc/tests/tidyrules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The keys and points
-- below are the tests' own.
local TidyRules = require("../TidyRules")

type Entry = TidyRules.Entry<string>

-- ---------------------------------------------------------------- harness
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

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- a vessel's entry as the runtime derives it: its key attribute's value and its Pivot's position
local function entry(item: string, key: string, x: number, z: number): Entry
	local e, why = TidyRules.entry(item, key, { x = x, y = 0, z = z })
	assert(e ~= nil, "entry refused: " .. tostring(why))
	return e
end

local ORIGIN = { x = 0, y = 0, z = 0 }
local function none(_: string): boolean
	return false
end

-- three vessels at table A (one near, one far), one at B, one at C
local function sample(): { Entry }
	return {
		entry("a1", "A", 10, 0),
		entry("b1", "B", 4, 0),
		entry("a2", "A", 3, 0),
		entry("c1", "C", 0, 20),
	}
end

-- ---------------------------------------------------------------- entry
test("entry: a key and a place give the vessel's entry", function()
	local e, why = TidyRules.entry("a1", "A", { x = 1, y = 2, z = 3 })
	assert(e ~= nil, "an entry")
	eq(why, nil, "no reason")
	eq(e.item, "a1", "item")
	eq(e.key, "A", "key")
	eq(e.at.x, 1, "x")
	eq(e.at.y, 2, "y")
	eq(e.at.z, 3, "z")
end)

test("entry: a missing Pivot leaves the vessel out with NoPivot", function()
	local e, why = TidyRules.entry("a1", "A", nil)
	eq(e, nil, "no entry")
	eq(why, TidyRules.WHY.NoPivot, "why")
end)

test("entry: a missing or non-string key leaves the vessel out with NoKey", function()
	local e, why = TidyRules.entry("a1", nil, ORIGIN)
	eq(e, nil, "no entry")
	eq(why, TidyRules.WHY.NoKey, "why")
	local e2, why2 = TidyRules.entry("a1", 7, nil)
	eq(e2, nil, "no entry for a number key")
	eq(why2, TidyRules.WHY.NoKey, "the key is checked first")
end)

-- ---------------------------------------------------------------- group
test("group: vessels by table key, in the order given", function()
	local g = TidyRules.group(sample())
	eq(#g.A, 2, "A's vessels")
	eq(g.A[1].item, "a1", "A's first")
	eq(g.A[2].item, "a2", "A's second")
	eq(#g.B, 1, "B's vessels")
	eq(#g.C, 1, "C's vessels")
	eq(g.D, nil, "no D")
end)

-- ---------------------------------------------------------------- nearest
test("nearest: the table whose nearest vessel is closest", function()
	-- A's a2 at 3 beats B's b1 at 4, though A's a1 is at 10
	eq(TidyRules.nearest(TidyRules.group(sample()), ORIGIN, none), "A")
end)

test("nearest: a claimed table is passed over for the next nearest", function()
	local g = TidyRules.group(sample())
	eq(
		TidyRules.nearest(g, ORIGIN, function(key)
			return key == "A"
		end),
		"B"
	)
	eq(
		TidyRules.nearest(g, ORIGIN, function(key)
			return key ~= "C"
		end),
		"C",
		"only C left"
	)
end)

test("nearest: every table taken or out of reach gives nil", function()
	eq(
		TidyRules.nearest(TidyRules.group(sample()), ORIGIN, function()
			return true
		end),
		nil
	)
	eq(TidyRules.nearest({}, ORIGIN, none), nil, "no vessels")
end)

test("nearest: from elsewhere the answer follows the server", function()
	eq(TidyRules.nearest(TidyRules.group(sample()), { x = 0, y = 0, z = 18 }, none), "C")
end)

test("nearest: a tie goes to the key first in string order", function()
	local g = TidyRules.group({ entry("y", "Y", 5, 0), entry("x", "X", -5, 0) })
	eq(TidyRules.nearest(g, ORIGIN, none), "X")
end)

-- ---------------------------------------------------------------- stale
test("stale: open jobs at tables with no vessel left", function()
	local g = TidyRules.group(sample())
	local out = TidyRules.stale({ "A", "Z", "B", "Q" }, g)
	eq(#out, 2, "two stale")
	eq(out[1], "Z")
	eq(out[2], "Q")
	eq(#TidyRules.stale({}, g), 0, "none open")
end)

-- ---------------------------------------------------------------- collect
test("collect: true answers removed, false ones skipped (gone or taken)", function()
	local seen = {}
	local out = TidyRules.collect({ "a1", "a2", "a3" }, function(item: string): boolean
		table.insert(seen, item)
		return item ~= "a2"
	end)
	eq(#seen, 3, "every vessel tried")
	eq(out.removed, 2, "removed")
	eq(out.skipped, 1, "skipped")
	eq(out.why, nil, "no warning")
end)

test("collect: with no collectEmpty nothing is tried and the reason is NoCollect", function()
	local out = TidyRules.collect({ "a1", "a2" }, nil)
	eq(out.removed, 0, "removed")
	eq(out.skipped, 2, "skipped")
	eq(out.why, TidyRules.WHY.NoCollect, "why")
end)

test("collect: an error skips that vessel, the rest go on, the reason is Failed", function()
	local out = TidyRules.collect({ "a1", "bad", "a3" }, function(item: string): boolean
		if item == "bad" then
			error("boom")
		end
		return true
	end)
	eq(out.removed, 2, "removed")
	eq(out.skipped, 1, "skipped")
	eq(out.why, TidyRules.WHY.Failed, "why")
	assert(out.err ~= nil and string.find(out.err, "boom", 1, true) ~= nil, "the error's message kept")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tidyrules: " .. table.concat(failed, ", "))
end
