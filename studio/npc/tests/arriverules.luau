--!strict
-- Offline tests for the arrival's deadline (ArriveRules.overrun): a party is dropped only when the stage it is in
-- overruns that stage's own limit, with an injected clock. The limits are the tests' own (not Kit's). Run from the
-- repo root:
--     luau studio/npc/tests/arriverules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ArriveRules = require("../ArriveRules")
local Stage = ArriveRules.Stage

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = (pcall :: any)(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the lift stage is long (queue and ride), the walk stage short
local LIMITS: ArriveRules.Limits = { Lift = 100, Walk = 20 }
local SINCE = 1000

test("a party still in the lift queue past the walk limit and the old single limit is not dropped", function()
	-- the old single deadline was Lift-ish plus walk = 120 s from since; at 119 s the lift stage is not overrun
	eq(ArriveRules.overrun(SINCE, nil, SINCE + 50, LIMITS), nil, "in the queue at 50 s")
	eq(ArriveRules.overrun(SINCE, nil, SINCE + 99, LIMITS), nil, "in the queue at 99 s")
end)

test("a party overruns its lift stage at the lift limit", function()
	eq(ArriveRules.overrun(SINCE, nil, SINCE + 100, LIMITS), Stage.Lift, "at the lift limit")
end)

test("a party out of the lift late still gets its whole walk limit", function()
	local enteredAt = SINCE + 95
	eq(ArriveRules.overrun(SINCE, enteredAt, enteredAt + 19, LIMITS), nil, "19 s into the walk, 114 s from since")
end)

test("a party overrunning its walk limit is dropped", function()
	local enteredAt = SINCE + 10
	eq(ArriveRules.overrun(SINCE, enteredAt, enteredAt + 20, LIMITS), Stage.Walk, "at the walk limit")
end)

test("a sky car party has one limit from its start and no lift stage", function()
	eq(ArriveRules.overrun(SINCE, SINCE, SINCE + 149, LIMITS, 150), nil, "under the whole")
	eq(ArriveRules.overrun(SINCE, SINCE, SINCE + 150, LIMITS, 150), Stage.Whole, "at the whole")
	eq(ArriveRules.overrun(SINCE, nil, SINCE + 120, LIMITS, 150), nil, "the lift limit does not apply")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
