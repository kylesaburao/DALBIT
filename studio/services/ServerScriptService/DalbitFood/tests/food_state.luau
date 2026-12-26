-- Offline tests for the food loop's shared state and names (ServerScriptService/DalbitFood/FoodState.luau and
-- FoodNames.luau): a table's record made once and only by stateOf, dropped and reset (meals kept), a new meal's
-- fields, the player's record at a table (mealAt: their meal or their tab, so CHECK at the tab leaves the meal), a
-- tab joining the meal (fold), and the name tables frozen. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_state.luau
-- The expectations are worked out by hand. Exits with an error when a test fails.
local FoodState = require("../FoodState")
local FoodNames = require("../FoodNames")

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

test("stateOf makes an empty record once; a raw read makes nothing", function()
	local st = FoodState.new()
	eq(st.tables.A, nil, "raw read before")
	local s = FoodState.stateOf(st, "A")
	eq(s.sat, false, "sat")
	eq(s.lastSat, 0, "lastSat")
	eq(s.occupied, 0, "occupied")
	eq(s.nextPlace, 0, "nextPlace")
	eq(s.tablet, nil, "tablet untried")
	eq(next(s.pieces), nil, "pieces")
	s.sat = true
	eq(FoodState.stateOf(st, "A"), s, "same record")
	eq(FoodState.stateOf(st, "A").sat, true, "kept")
	eq(st.tables.B, nil, "other key untouched")
end)

test("drop forgets one key; reset forgets every table and keeps the meals", function()
	local st = FoodState.new()
	FoodState.stateOf(st, "A")
	FoodState.stateOf(st, "B")
	FoodState.drop(st, "A")
	eq(st.tables.A, nil, "A dropped")
	eq(st.tables.B ~= nil, true, "B kept")
	local player = {}
	st.meals[player] = FoodState.newMeal("B", 1, 1)
	FoodState.reset(st)
	eq(next(st.tables), nil, "tables reset")
	eq(st.meals[player].key, "B", "meal kept")
end)

test("newMeal starts empty at the table, its start in ms", function()
	local meal = FoodState.newMeal("G1", 12.3456, 1)
	eq(meal.key, "G1", "key")
	eq(meal.startMs, 12345, "startMs")
	eq(meal.lastAt, 12.3456, "lastAt")
	eq(meal.bites, 0, "bites")
	eq(meal.served, 0, "served")
	eq(meal.checked, false, "checked")
	eq(meal.billed, false, "billed")
	eq(meal.sent, nil, "sent")
	eq(next(meal.items), nil, "items")
end)

test("mealAt: the grill meal or the tab at that table; CHECK at the tab leaves the grill meal", function()
	local st = FoodState.new()
	local player = {}
	eq(FoodState.mealAt(st, player, "G1"), nil, "no meal")
	local meal = FoodState.newMeal("G1", 1, 1)
	local tab = FoodState.newMeal("Cart_1", 2, 1)
	st.meals[player] = meal
	st.tabs[player] = tab
	eq(FoodState.mealAt(st, player, "G1"), meal, "the grill's")
	eq(FoodState.mealAt(st, player, "Cart_1"), tab, "the cart's")
	eq(FoodState.mealAt(st, player, "GlassBar_1"), nil, "nothing at another table")
	-- CHECK at the cart marks the record at the cart, the tab
	local checked = FoodState.mealAt(st, player, "Cart_1")
	if checked ~= nil then
		checked.checked = true
	end
	eq(tab.checked, true, "the tab is checked")
	eq(meal.checked, false, "the grill meal is not")
	eq(st.meals[player], meal, "the grill meal stays")
end)

test("fold: a tab's served trays and items join the meal; its panel signatures go", function()
	local meal = FoodState.newMeal("G1", 1, 1)
	meal.served, meal.items.Soju, meal.sent, meal.giftSent = 1, 1, "x", "y"
	local tab = FoodState.newMeal("Cart_1", 2, 1)
	tab.served, tab.items.Soju, tab.items.Coffee, tab.bites = 2, 2, 1, 1
	tab.origin.paid = true
	FoodState.fold(meal, tab)
	eq(tab.origin.parent, meal.origin, "tab food follows the meal")
	eq(tab.origin.paid, true, "paid tab stays paid")
	eq(meal.origin.paid, false, "grill has its own entitlement")
	eq(meal.served, 3, "served")
	eq(meal.items.Soju, 3, "Soju")
	eq(meal.items.Coffee, 1, "Coffee")
	eq(meal.bites, 1, "bites")
	eq(meal.sent, nil, "orders sent again")
	eq(meal.giftSent, nil, "gifts sent again")
	eq(meal.key, "G1", "the meal's table")
end)

test("heldKeys: every table a meal or a tab is at, once, whether or not anyone sits there", function()
	-- catches a table whose diner stood up (the meal held) dropping out, which would wipe its bond before their CHECK
	local st = FoodState.new()
	eq(#FoodState.heldKeys(st), 0, "none")
	st.meals.a = FoodState.newMeal("A", 0, 1)
	st.meals.b = FoodState.newMeal("A", 0, 1)
	st.tabs.a = FoodState.newMeal("B", 0, 1)
	local keys = FoodState.heldKeys(st)
	table.sort(keys)
	eq(table.concat(keys, ","), "A,B", "the meals' and tabs' tables once each")
	st.meals.a, st.meals.b, st.tabs.a = nil, nil, nil
	eq(#FoodState.heldKeys(st), 0, "none once the meals end")
end)

test("the name tables are frozen", function()
	eq(table.isfrozen(FoodNames), true, "FoodNames")
	for name, t in FoodNames :: any do
		eq(table.isfrozen(t), true, "FoodNames." .. name)
	end
	eq(table.isfrozen(FoodState), true, "FoodState")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("food_state: " .. table.concat(failed, ", "))
end
