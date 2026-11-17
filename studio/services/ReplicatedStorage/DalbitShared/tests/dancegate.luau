--!strict
-- Offline tests for the shared dance gate (ReplicatedStorage.DalbitShared.DanceGate). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/dancegate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local DanceGate = require("../DanceGate")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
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

test("canDance: alive, present and not seated", function()
	eq(DanceGate.canDance(100, false), true, "alive and standing")
	eq(DanceGate.canDance(100, true), false, "seated")
	eq(DanceGate.canDance(0, false), false, "dead")
	eq(DanceGate.canDance(nil, false), false, "no Humanoid")
	eq(DanceGate.canDance(nil, true), false, "no Humanoid, seated")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
