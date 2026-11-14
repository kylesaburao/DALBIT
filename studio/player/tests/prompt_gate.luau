--!strict
-- Offline test of the proximity prompts' hold reasons (studio/player/client/PromptGateRules.luau, PromptGate's pure
-- part): the prompts off while any reason is held and on when none is, a reason held once, a release of an unheld
-- reason changing nothing, and the reasons' table. PromptGate's write to ProximityPromptService is Roblox glue, not run
-- here. Run from the repo root:
--     luau studio/player/tests/prompt_gate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PromptGateRules = require("../client/PromptGateRules")

local REASON = PromptGateRules.Reason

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

test("no reason held: the prompts on", function()
	eq(PromptGateRules.new().enabled(), true, "a new gate")
end)

test("hold turns the prompts off, release turns them back on", function()
	local holds = PromptGateRules.new()
	eq(holds.hold(REASON.PhotoMode), true, "hold flips")
	eq(holds.enabled(), false, "held")
	eq(holds.release(REASON.PhotoMode), true, "release flips")
	eq(holds.enabled(), true, "released")
end)

test("a reason is held once: a second hold and an unheld release change nothing", function()
	local holds = PromptGateRules.new()
	eq(holds.release(REASON.SkyCar), false, "release before any hold")
	eq(holds.enabled(), true, "still on")
	holds.hold(REASON.SkyCar)
	eq(holds.hold(REASON.SkyCar), false, "a second hold")
	eq(holds.release(REASON.SkyCar), true, "one release frees it")
	eq(holds.release(REASON.SkyCar), false, "a second release")
	eq(holds.enabled(), true, "on")
end)

test("two reasons: the prompts on only once both are released", function()
	local holds = PromptGateRules.new()
	eq(holds.hold(REASON.SkyCar), true, "the first reason flips")
	eq(holds.hold(REASON.PhotoMode), false, "the second doesn't")
	eq(holds.release(REASON.PhotoMode), false, "one reason left")
	eq(holds.enabled(), false, "still off")
	eq(holds.release(REASON.SkyCar), true, "the last reason flips")
	eq(holds.enabled(), true, "on")
end)

test("the reasons are reasons, and nothing else is one", function()
	local reasons: { PromptGateRules.Reason } = { REASON.PhotoMode, REASON.SkyCar }
	for _, reason in reasons do
		eq(PromptGateRules.isReason(reason), true, reason)
	end
	eq(PromptGateRules.isReason("Nothing"), false, "an unknown value")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("prompt_gate: " .. table.concat(failed, "; "))
end
