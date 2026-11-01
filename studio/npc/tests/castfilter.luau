-- Offline tests for CastFilter's pure rules (the NPC efficiency review's A3 and A4): how old a players' snapshot a
-- cfg's queries take, when a snapshot still serves, and the filter list joined from cfg.FloorExclude, the body folders
-- and the characters. Run from the repo root:
--     luau studio/npc/tests/castfilter.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), and every expected value is worked by hand.
local CastFilter = require("../CastFilter")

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- ageOf
test("ageOf: a cfg with manners takes its SenseTick, one without its Tick, one with neither a new snapshot", function()
	eq(CastFilter.ageOf({ Tick = 0.2, Manners = { SenseTick = 0.4 } }), 0.4, "manners")
	eq(CastFilter.ageOf({ Tick = 0.2 }), 0.2, "no manners")
	eq(CastFilter.ageOf({ Tick = 0.2, Manners = {} }), 0.2, "manners without a SenseTick")
	eq(CastFilter.ageOf({ AgentHeight = 5 }), 0, "a bare sight cfg")
end)

-- ---------------------------------------------------------------- fresh
test("fresh: a snapshot serves until it is age old; age 0 never serves", function()
	eq(CastFilter.fresh(10, 10.3, 0.4), true, "0.3 s old at 0.4")
	eq(CastFilter.fresh(10, 10.5, 0.4), false, "0.5 s old at 0.4")
	eq(CastFilter.fresh(10, 10, 0), false, "age 0, same instant")
	eq(CastFilter.fresh(-math.huge, 0, 0.4), false, "none taken yet")
end)

-- ---------------------------------------------------------------- join
test("join: FloorExclude, then the folders, then the characters, in order, as a new list", function()
	local exclude, folders, characters = { "house", "crowd" }, { "streets" }, { "p1", "p2" }
	local out = CastFilter.join({ exclude, folders, characters })
	eq(#out, 5, "count")
	eq(table.concat(out, ","), "house,crowd,streets,p1,p2", "order")
	eq(#exclude, 2, "FloorExclude left as it was")
	eq(out ~= exclude, true, "a new list")
end)

test("join: empty lists add nothing", function()
	eq(#CastFilter.join({ {}, {}, { "p1" } }), 1)
	eq(#CastFilter.join({}), 0)
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
