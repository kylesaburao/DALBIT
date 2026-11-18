--!strict
-- Offline tests for the meal card's size and life (ReplicatedStorage/DalbitFood/MealCardRules.luau; brief 74 item 13).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/meal_card_rules.luau
-- The sizes are the tests' own (not Kit's). It prints one line per test and ends with the totals; it exits with an error
-- when a test fails.
local MealCardRules = require("../MealCardRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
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
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local S = { padding = 20, rowHeight = 16, rowGap = 8, gap = 12 }

test("height: padding both sides, the title row, then a gap and the rows with a row gap between", function()
	-- catches a row gap counted after the last row, and the title-to-rows gap missing
	eq(MealCardRules.height(3, S), 40 + 16 + 12 + 3 * 16 + 2 * 8, "three rows")
	eq(MealCardRules.height(1, S), 40 + 16 + 12 + 16, "one row has no row gap")
end)

test("height: a card with no rows is the title alone", function()
	eq(MealCardRules.height(0, S), 40 + 16, "no rows")
end)

test("remaining: the card's life runs from the write and ends at its end", function()
	-- catches a card that outlives CardSeconds, or one that is already over for a client that joined mid-life
	eq(MealCardRules.remaining(100, 100, 20), 20, "at the write")
	eq(MealCardRules.remaining(112, 100, 20), 8, "mid-life")
	eq(MealCardRules.remaining(120, 100, 20), 0, "the end moment is over")
	eq(MealCardRules.remaining(500, 100, 20), 0, "long over")
	eq(MealCardRules.remaining(90, 100, 20), 20, "a clock before the write gives the whole life, never more")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
