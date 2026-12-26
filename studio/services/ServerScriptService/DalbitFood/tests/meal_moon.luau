--!strict
-- Offline tests for a meal's MOON record (ServerScriptService/DalbitFood/MealMoon.luau): the CHEF tally adds whole
-- counts only, the spill count climbs one a spill, the tally a copy (zeros for no record), a grill actor names a
-- player only as a whole UserId above 0, an ended meal is kept while its player carries a tool from it (or a reissue is
-- pending), and a bite, spill or CHEF note goes to the open meal, else the kept one. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/meal_moon.luau
-- The expectations are worked out by hand. Exits with an error when a test fails.
local MealMoon = require("../MealMoon")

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
	eq(MealMoon.addChef(rec, nil :: any, 0), false, "nil refused")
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

test("keeps: diner and visit are part of origin, even on the same table", function()
	local state = require("../FoodState")
	local meal = state.newMeal("t1", 1, 1)
	local tab = state.newMeal("bar", 2, 1)
	meal.key = "t2"
	eq(MealMoon.keeps(meal.origin, meal.origin), true, "after switch")
	eq(MealMoon.keeps(meal.origin, state.newMeal("t1", 1, 2).origin), false, "another diner")
	eq(MealMoon.keeps(meal.origin, state.newMeal("t1", 2, 1).origin), false, "later visit")
	eq(MealMoon.keeps(meal.origin, nil), false, "no eligible meal")
	state.fold(meal, tab)
	eq(MealMoon.keeps(meal.origin, tab.origin), true, "folded tab")
end)

test("creditOf: the eater's open meal, else their kept meal, else none", function()
	eq(MealMoon.creditOf(true, false), MealMoon.CREDIT.Open, "open")
	eq(MealMoon.creditOf(true, true), MealMoon.CREDIT.Open, "open before kept")
	eq(MealMoon.creditOf(false, true), MealMoon.CREDIT.Kept, "kept after leaving")
	eq(MealMoon.creditOf(false, false), nil, "no meal")
end)

test("a meal's late tool bites count once: the kept meal's bites, then completion", function()
	-- the eater's meal at t1 ends while they carry a tool from it: kept; three bites of it later
	local open, kept = false, true
	local bites = 2
	for _ = 1, 3 do
		local credit = MealMoon.creditOf(open, kept)
		if credit == MealMoon.CREDIT.Kept then
			bites += 1
		end
	end
	eq(bites, 5, "each late bite on the kept meal, once")
	eq(
		MealMoon.keeps(require("../FoodState").newMeal("t1", 1, 1).origin, nil),
		false,
		"the last tool eaten: the meal completes"
	)
end)

test("perfectPieces: grilled pieces count only for the open meal", function()
	eq(MealMoon.perfectPieces(true, true, 1), 1, "an open meal's piece")
	eq(MealMoon.perfectPieces(true, true, 3), 3, "each piece")
	eq(MealMoon.perfectPieces(true, true, 0), 0, "a burnt note adds none")
	eq(MealMoon.perfectPieces(false, true, 1), 0, "a kept meal counts none")
	eq(MealMoon.perfectPieces(false, true, 2), 0, "no open meal counts none")
	eq(MealMoon.perfectPieces(true, false, 2), 0, "an open meal but stood up counts none")
	eq(MealMoon.perfectPieces(true, true, 0.5), 0, "a fraction counts none")
end)

test("staffSkips: only a player on shift with no meal is skipped quietly", function()
	eq(MealMoon.staffSkips(false, true), true, "staff with no meal")
	eq(MealMoon.staffSkips(false, false), false, "a diner with no meal is warned of")
	eq(MealMoon.staffSkips(true, true), false, "a meal counts")
	eq(MealMoon.staffSkips(true, false), false, "a diner's meal counts")
end)

test("perfectBite pays up to the cap, then nothing, and counts only what it paid", function()
	local rec = MealMoon.new()
	local cap = 3
	for n = 1, cap do
		eq(MealMoon.perfectBite(rec, cap), true, "bite " .. n)
		eq(rec.perfect, n, "count after " .. n)
	end
	eq(MealMoon.perfectBite(rec, cap), false, "past the cap")
	eq(rec.perfect, cap, "count held at the cap")
end)

test("perfectBite refuses a cap that is not a whole number, and a new record starts at 0", function()
	local rec = MealMoon.new()
	eq(rec.perfect, 0, "new record")
	eq(MealMoon.perfectBite(rec, -1), false, "negative cap")
	eq(MealMoon.perfectBite(rec, 0.5), false, "fractional cap")
	eq(MealMoon.perfectBite(rec, 0), false, "cap 0 pays nothing")
	eq(rec.perfect, 0, "nothing counted")
end)

test("fullness fires on the bite that crosses, not before or after", function()
	local full = 5
	eq(MealMoon.fullness(3, 4, full), false, "under")
	eq(MealMoon.fullness(4, 5, full), true, "the crossing bite")
	eq(MealMoon.fullness(5, 6, full), false, "already past")
	eq(MealMoon.fullness(4, 7, full), true, "a jump over it still crosses")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
