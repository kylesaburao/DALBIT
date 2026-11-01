--!strict
-- Offline tests for a meal's MOON record (ServerScriptService/DalbitFood/MealMoon.luau): the CHEF tally adds whole
-- counts only, the spill count climbs one a spill, the tally a copy (zeros for no record), and a grill actor names a
-- player only as a whole UserId above 0. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/meal_moon.luau
-- The expectations are worked out by hand. Exits with an error when a test fails.
local MealMoon = require("../MealMoon")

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

test("a new record has nothing grilled, burnt or spilt", function()
	local rec = MealMoon.new()
	eq(rec.chef.grilled, 0, "grilled")
	eq(rec.chef.burnt, 0, "burnt")
	eq(rec.spills, 0, "spills")
end)

test("addChef adds whole counts and refuses the rest", function()
	local rec = MealMoon.new()
	eq(MealMoon.addChef(rec, 1, 0), true, "a grilled piece")
	eq(MealMoon.addChef(rec, 1, 0), true, "another")
	eq(MealMoon.addChef(rec, 0, 1), true, "a burnt piece")
	eq(MealMoon.addChef(rec, -1, 0), false, "negative refused")
	eq(MealMoon.addChef(rec, 0.5, 0), false, "a fraction refused")
	eq(MealMoon.addChef(rec, 1, math.huge), false, "infinity refused")
	eq(MealMoon.addChef(rec, (nil :: any), 0), false, "nil refused")
	eq(rec.chef.grilled, 2, "two grilled")
	eq(rec.chef.burnt, 1, "one burnt")
end)

test("addSpill returns the meal's count after each spill", function()
	local rec = MealMoon.new()
	eq(MealMoon.addSpill(rec), 1, "first")
	eq(MealMoon.addSpill(rec), 2, "second")
	eq(MealMoon.addSpill(rec), 3, "third")
	eq(rec.spills, 3, "kept")
end)

test("chef is a copy, and zeros for no record", function()
	local rec = MealMoon.new()
	MealMoon.addChef(rec, 3, 0)
	local c = MealMoon.chef(rec)
	eq(c.grilled, 3, "grilled")
	eq(c.burnt, 0, "burnt")
	c.grilled = 99
	eq(rec.chef.grilled, 3, "the record unchanged by the copy")
	local none = MealMoon.chef(nil)
	eq(none.grilled, 0, "no record: grilled")
	eq(none.burnt, 0, "no record: burnt")
end)

test("userIdOf names a player only by a whole UserId above 0", function()
	eq(MealMoon.userIdOf(12345), 12345, "a UserId")
	eq(MealMoon.userIdOf(0), nil, "nobody")
	eq(MealMoon.userIdOf(nil), nil, "nil")
	eq(MealMoon.userIdOf("npc_7"), nil, "an NPC's key")
	eq(MealMoon.userIdOf(-3), nil, "negative")
	eq(MealMoon.userIdOf(1.5), nil, "a fraction")
	eq(MealMoon.userIdOf(math.huge), nil, "infinity")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
