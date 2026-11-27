--!strict
-- Offline test of studio/player/client/MixPendRules.luau (when the TAKE THE DECKS prompt's pending look starts and ends).
-- It catches a pulse that never starts (a press under another action), one that outlives the answer (the role landing, a
-- new call, a refusal, the offer's end), one a cleared notice cuts short, and a second press restarting it. Run from the
-- repo root:
--     luau studio/player/tests/mix_pend.luau
-- It prints one line per test; it exits with an error when a test fails.
local MixLineNames = require("../../services/ReplicatedStorage/DalbitMix/MixLineNames")
local MixPendRules = require("../client/MixPendRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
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

local function mine(action: string, calledEndsAt: number?, notice: string?, answered: number?): MixPendRules.Line
	return { action = action, calledEndsAt = calledEndsAt, notice = notice, answered = answered }
end

local Action = MixLineNames.Action
local TAKE = Action.Take

test("a press under Take starts it and keeps the snapshot", function()
	local held = MixPendRules.begin(mine(Action.Take, 50, nil), TAKE, false)
	assert(held ~= nil, "started")
	eq(held.calledEndsAt, 50, "calledEndsAt")
	eq(MixPendRules.endsAt(held), 50, "endsAt")
end)

test("a press under another action, or while waiting, starts nothing", function()
	eq(MixPendRules.begin(mine(Action.Join, nil, nil), TAKE, false), nil, "Join")
	eq(MixPendRules.begin(mine(Action.Take, 50, nil), TAKE, true), nil, "already pending")
end)

test("it holds while nothing changed", function()
	local held = MixPendRules.begin(mine(Action.Take, 50, nil), TAKE, false)
	assert(held ~= nil, "started")
	eq(MixPendRules.ended(held, mine(Action.Take, 50, nil), 49), false, "unchanged")
end)

test("the role landing ends it", function()
	local held = MixPendRules.begin(mine(Action.Take, 50, nil), TAKE, false)
	assert(held ~= nil, "started")
	eq(MixPendRules.ended(held, mine(Action.None, nil, nil), 10), true, "None")
end)

test("a new call ends it", function()
	local held = MixPendRules.begin(mine(Action.Take, 50, nil), TAKE, false)
	assert(held ~= nil, "started")
	eq(MixPendRules.ended(held, mine(Action.Take, 80, nil), 10), true, "new CalledEndsAt")
end)

test("a refusal ends it, a cleared notice does not", function()
	local held = MixPendRules.begin(mine(Action.Take, 50, "OLD"), TAKE, false)
	assert(held ~= nil, "started")
	eq(MixPendRules.ended(held, mine(Action.Take, 50, "UNLOCK"), 10), true, "new notice")
	eq(MixPendRules.ended(held, mine(Action.Take, 50, nil), 10), false, "notice cleared")
end)

test("the offer's end ends it", function()
	local held = MixPendRules.begin(mine(Action.Take, 50, nil), TAKE, false)
	assert(held ~= nil, "started")
	eq(MixPendRules.ended(held, mine(Action.Take, 50, nil), 50), true, "at the end")
end)

test("a new answered count ends it though nothing else changed", function()
	-- catches: a press the server dropped leaving the pulse running until the offer's end
	local held = MixPendRules.begin(mine(Action.Take, 50, nil, 3), TAKE, false)
	assert(held ~= nil, "started")
	eq(MixPendRules.ended(held, mine(Action.Take, 50, nil, 3), 10), false, "same count")
	eq(MixPendRules.ended(held, mine(Action.Take, 50, nil, 4), 10), true, "new count")
	local first = MixPendRules.begin(mine(Action.Take, 50, nil, nil), TAKE, false)
	assert(first ~= nil, "started")
	eq(MixPendRules.ended(first, mine(Action.Take, 50, nil, 1), 10), true, "first count")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
