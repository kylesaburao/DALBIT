-- The food loop's pure rules at the grill tables (phase 6b1; docs/detail-notes/6b/interfaces.md): what the runtime
-- (ServerScriptService.DalbitFood.Food, Tables) decides from plain values. No Roblox API and no requires, so the
-- offline tests (tests/food.luau) drive it; every number and map comes in as `T`, Kit.Food.Table.
--
--   FoodRules.sizeOf(seats, T)                   -- a grill table's GrillSize (a Kit.Food.Grill.Capacity key) by its seats
--   FoodRules.settingName(modelName, T)          -- the empty setting chunk's name for a grill table's model, or nil when
--                                                -- its name carries no <x>_<y> (a singleton: matched by distance)
--   FoodRules.classes(basket, items, T)          -- a basket { [itemKey] = n } as the kitchen's { [class] = n }
--   FoodRules.basketOf(basket, items, classes, T) -- the part of a basket whose items fall in classes (a ticket's lane)
--   FoodRules.stateWord(state, T, chefPlate?)    -- a ticket's state as the MENU panel's ("Sent", "Cooking", "OnItsWay");
--                                                -- T.ChefPlateState for a plate the chef claimed (Kitchen.claimPlate)
--   FoodRules.mealId(key, userId, startMs)       -- "<tableKey>:<userId>:<sitting start server ms>"
--   FoodRules.mealComplete(meal)                 -- a sitting that ended is a meal: a served ticket and a bite or sip
-- Mirror of studio/services/ServerScriptService/DalbitFood/FoodRules.luau in the project folder.
local FoodRules = {}

function FoodRules.sizeOf(seats: number, T): string
	return if seats >= T.LargeSeats then "Large" else "Small"
end

function FoodRules.settingName(modelName: string, T): string?
	local xy = string.match(modelName, "_(%-?[%d%.]+_%-?[%d%.]+)$")
	return if xy then T.SettingPrefix .. xy else nil
end

local function itemOf(items, key)
	for _, item in items do
		if item.key == key then
			return item
		end
	end
	return nil
end

function FoodRules.classes(basket: { [string]: number }, items, T): { [string]: number }
	local out = {}
	for key, n in basket do
		local item = itemOf(items, key)
		local class = item and T.KitchenClass[item.class]
		assert(class, "FoodRules.classes: no kitchen class for " .. tostring(key))
		out[class] = (out[class] or 0) + n
	end
	return out
end

function FoodRules.basketOf(basket: { [string]: number }, items, classes: { [string]: any }, T): { [string]: number }
	local out = {}
	for key, n in basket do
		local item = itemOf(items, key)
		if item and classes[T.KitchenClass[item.class]] then
			out[key] = n
		end
	end
	return out
end

function FoodRules.stateWord(state: string, T, chefPlate: boolean?): string?
	local word = T.TicketState[state]
	if chefPlate and word ~= nil then
		return T.ChefPlateState
	end
	return word
end

function FoodRules.mealId(key: string, userId: number, startMs: number): string
	return string.format("%s:%d:%d", key, userId, startMs)
end

function FoodRules.mealComplete(meal: { served: number, bites: number }): boolean
	return meal.served >= 1 and meal.bites >= 1
end

return FoodRules
