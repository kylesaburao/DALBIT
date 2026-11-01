-- Offline tests for the food loop's shared state and names (ServerScriptService/DalbitFood/FoodState.luau and
-- FoodNames.luau): a table's record made once and only by stateOf, dropped and reset (meals kept), a new meal's
-- fields, and the name tables frozen. Run from the repo root:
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
	st.meals[player] = FoodState.newMeal("B", 1)
	FoodState.reset(st)
	eq(next(st.tables), nil, "tables reset")
	eq(st.meals[player].key, "B", "meal kept")
end)

test("newMeal starts empty at the table, its start in ms", function()
	local meal = FoodState.newMeal("G1", 12.3456)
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
