--!strict
-- Offline tests for the food clients' input gate (ReplicatedStorage/DalbitFood/InputGate.luau): an input a UI took, and
-- every input in photo mode, stays off the table (review 2026-11-01 H3; brief 36 panel 15, brief 37 answer 56).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/input_gate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local InputGate = require("../InputGate")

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

test("photo mode is on only for true", function()
	eq(InputGate.photo(true), true, "true")
	eq(InputGate.photo(false), false, "false")
	eq(InputGate.photo(nil), false, "unset")
	eq(InputGate.photo(1), false, "a number")
	eq(InputGate.photo("true"), false, "a string")
end)

test("an unprocessed input reaches the world outside photo mode", function()
	eq(InputGate.reaches(false, nil), true, "attribute unset")
	eq(InputGate.reaches(false, false), true, "attribute false")
end)

test("an input a UI took never reaches the world", function()
	eq(InputGate.reaches(true, nil), false, "attribute unset")
	eq(InputGate.reaches(true, false), false, "attribute false")
	eq(InputGate.reaches(true, true), false, "photo mode")
end)

test("photo mode stands every input down", function()
	eq(InputGate.reaches(false, true), false, "a press photo mode did not take")
end)

test("the module is frozen", function()
	eq(table.isfrozen(InputGate), true)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("input_gate: " .. table.concat(failed, ", "))
end
