-- Offline tests for the food loop's runtime rules at the grill tables (phase 6b1): FoodRules (a table's grill size by
-- its seats, its empty setting's name, a basket as the kitchen's classes, a ticket's part of a basket, the panel's state
-- words, the meal's id and its rule), Tables' registry with plain stand-ins (seat lookup, sizes, a key taken twice),
-- Setting's hide and restore bookkeeping and the flair store, FoodBus' gift (refused without a rule, the payload it
-- sends), and Kit.Food.Table against the vocabularies it maps between. Kit and Plan are passed in as source text and
-- loaded in a shim environment (as tests/../../../ReplicatedStorage/DalbitFood/tests/menu.luau does). Run from the repo
-- root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local FoodRules = require("../FoodRules")
local Tables = require("../Tables")
local Setting = require("../Setting")
local FoodBus = require("../../../../npc/FoodBus")
local KitchenModule = require("../../../../npc/Kitchen")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline (menu.luau's shim)
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function colour(r, g, b)
	return { R = r, G = g, B = b, Lerp = function(self)
		return self
	end }
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string?)
	if not v then
		error(what or "expected a truthy value", 2)
	end
end

-- a map as sorted "k=v" text, so whole maps compare in one line
local function show(map): string
	local out = {}
	for k, v in map do
		table.insert(out, tostring(k) .. "=" .. tostring(v))
	end
	table.sort(out)
	return table.concat(out, ",")
end

-- the tests' own Kit.Food.Table, Kit.Food.Grill and Kit.Grills stand-ins (the shapes, not Kit's numbers)
local T = {
	LargeSeats = 6,
	SettingPrefix = "TableSetting_",
	KitchenClass = { Drink = "Drink", Dessert = "Plate", MeatThin = "MeatSet", Set = "MeatSet", Stew = "Stew" },
	TicketState = { Held = "Sent", Cooking = "Cooking", Carried = "OnItsWay" },
}
local GRILL = { Capacity = { Small = 6, Large = 12, Trench = 6 } }
local NAMES = { Tag = "DalbitGrill", Key = "GrillKey", Size = "GrillSize", Seats = "Seats" }
local ITEMS = {
	{ key = "Soju", class = "Drink" },
	{ key = "Bingsu", class = "Dessert" },
	{ key = "Brisket", class = "MeatThin" },
	{ key = "MoonSet", class = "Set" },
	{ key = "Jjigae", class = "Stew" },
}

-- ---------------------------------------------------------------- FoodRules
test("sizeOf: six seats and more are Large, fewer Small", function()
	eq(FoodRules.sizeOf(6, T), "Large", "a 6-top")
	eq(FoodRules.sizeOf(8, T), "Large", "eight")
	eq(FoodRules.sizeOf(4, T), "Small", "a lower 4-top")
	eq(FoodRules.sizeOf(2, T), "Small", "a 2-top")
end)

test("settingName: a model's <x>_<y> names its setting chunk; a singleton has none", function()
	eq(FoodRules.settingName("GrillTable_60_123", T), "TableSetting_60_123")
	eq(FoodRules.settingName("TerraceGrill_190_-4", T), "TableSetting_190_-4")
	eq(FoodRules.settingName("Soban_12.5_30", T), "TableSetting_12.5_30")
	eq(FoodRules.settingName("Soban", T), nil, "the lower west soban")
end)

test("classes: a basket as the kitchen's classes, a set and a cut both MeatSet, a dessert a Plate", function()
	eq(show(FoodRules.classes({ Soju = 2, Brisket = 1, MoonSet = 1, Bingsu = 3 }, ITEMS, T)), "Drink=2,MeatSet=2,Plate=3")
	truthy(not pcall(FoodRules.classes, { Nope = 1 }, ITEMS, T), "an unknown item is an error")
end)

test("basketOf: a ticket's lane keeps only its classes' items", function()
	local basket = { Soju = 2, Brisket = 1, Jjigae = 1 }
	eq(show(FoodRules.basketOf(basket, ITEMS, { Drink = 2 }, T)), "Soju=2", "the fast lane")
	eq(show(FoodRules.basketOf(basket, ITEMS, { MeatSet = 1, Stew = 1 }, T)), "Brisket=1,Jjigae=1", "the cooked lane")
end)

test("stateWord: a ticket's state as the panel's word; Served and unknown have none", function()
	eq(FoodRules.stateWord("Held", T), "Sent")
	eq(FoodRules.stateWord("Cooking", T), "Cooking")
	eq(FoodRules.stateWord("Carried", T), "OnItsWay")
	eq(FoodRules.stateWord("Served", T), nil)
	eq(FoodRules.stateWord("Plating", T, true), T.ChefPlateState, "the chef's plate from its claim on")
	eq(FoodRules.stateWord("Carried", T, true), T.ChefPlateState)
	eq(FoodRules.stateWord("Served", T, true), nil, "served: off the panel all the same")
end)

test("mealId: <tableKey>:<userId>:<sitting start server ms>", function()
	eq(FoodRules.mealId("GrillTable_60_123", 42, 1730390400123), "GrillTable_60_123:42:1730390400123")
end)

test("mealComplete: a served ticket and a bite or sip, both needed", function()
	eq(FoodRules.mealComplete({ served = 1, bites = 1 }), true)
	eq(FoodRules.mealComplete({ served = 3, bites = 0 }), false, "served, nothing eaten")
	eq(FoodRules.mealComplete({ served = 0, bites = 5 }), false, "bites with nothing served")
end)

-- ---------------------------------------------------------------- Tables (the pure core, stand-ins)
test("Tables: seat lookup, seats, size and a Grill record by its capacity", function()
	Tables.configure(T, GRILL, NAMES)
	Tables.reset()
	local a1, a2, b1 = { Name = "A1" }, { Name = "A2" }, { Name = "B1" }
	Tables.add("GrillTable_1_1", { Name = "PartA" }, { a1, a2 }, "Large")
	Tables.add("Communal_3", { Name = "PartB" }, { b1 }, "Trench")
	eq(Tables.ofSeat(a2), "GrillTable_1_1", "a seat of the 6-top")
	eq(Tables.ofSeat(b1), "Communal_3", "a trench stool")
	eq(Tables.ofSeat({ Name = "Other" }), nil, "a seat at no grill")
	eq(Tables.ofSeat(nil), nil, "no seat")
	eq(#Tables.seatsOf("GrillTable_1_1"), 2)
	eq(Tables.size("Communal_3"), "Trench")
	eq((Tables.grillOf("GrillTable_1_1") :: any).cap, 12, "the Large grill's capacity")
	eq(table.concat(Tables.all(), ","), "Communal_3,GrillTable_1_1", "sorted keys")
end)

test("Tables: a key taken by a second Part keeps the first; removing a grill frees its seats", function()
	Tables.configure(T, GRILL, NAMES)
	Tables.reset()
	local s = { Name = "S" }
	local first = { Name = "First" }
	Tables.add("Soban", first, { s }, "Small")
	local again, why = Tables.add("Soban", { Name = "Second" }, {}, "Large")
	eq(again, nil, "the second is refused")
	eq(why, "taken")
	eq(Tables.partOf("Soban"), first, "the first kept")
	Tables.remove("Soban")
	eq(Tables.ofSeat(s), nil, "its seat is free")
	eq(Tables.grillOf("Soban"), nil, "its record gone")
end)

-- ---------------------------------------------------------------- Setting (the bookkeeping, stand-ins)
test("Setting: hide hides all but the kept names and remembers exact values; restore puts them back", function()
	local plate = { Name = "Plate", Transparency = 0, CanQuery = true }
	local glass = { Name = "WaterCup", Transparency = 0.35, CanQuery = false }
	local number = { Name = "NumberPlate", Transparency = 0, CanQuery = true }
	local memo = Setting.hide({ plate, glass, number }, { NumberPlate = true })
	eq(#memo, 2, "two parts remembered")
	eq(plate.Transparency, 1, "plate hidden")
	eq(plate.CanQuery, false, "plate unqueryable")
	eq(glass.Transparency, 1, "glass hidden")
	eq(number.Transparency, 0, "the table number stays")
	eq(number.CanQuery, true, "the table number's query stays")
	Setting.restore(memo)
	eq(plate.Transparency, 0, "plate back")
	eq(plate.CanQuery, true, "plate queryable again")
	eq(glass.Transparency, 0.35, "glass back to its own transparency")
	eq(glass.CanQuery, false, "glass back to its own query")
end)

test("Setting: flair is stored per player, cleared by nil; builders by slot", function()
	local p = {}
	local set = { Chopsticks = "Gold", Cup = "Moon" }
	Setting.equip(p, set)
	eq(Setting.flairOf(p), set)
	Setting.equip(p, nil)
	eq(Setting.flairOf(p), nil)
	local fn = function() end
	Setting.flairBuilder("Tongs", fn)
	eq(Setting.builders.Tongs, fn)
end)

-- ---------------------------------------------------------------- FoodBus' gift
test("gift: refused without a rule, and when the rule says no", function()
	local from = { UserId = 7, DisplayName = "Mina" }
	FoodBus.setGiftRule(nil)
	local ok, why = FoodBus.gift(from, "GrillTable_1_1", "Soju")
	eq(ok, false)
	eq(why, "NoRule")
	FoodBus.setGiftRule(function()
		return false, "Cooldown"
	end)
	ok, why = FoodBus.gift(from, "GrillTable_1_1", "Soju")
	eq(ok, false)
	eq(why, "Cooldown")
end)

test("gift: past its rule it sends the giver's id and name and a one-item basket", function()
	local from = { UserId = 7, DisplayName = "Mina" }
	local sent = nil
	FoodBus.setGiftRule(function(f, key, item)
		return f == from and key == "Communal_2" and item == "Bingsu"
	end)
	local saved = FoodBus.sendGift
	FoodBus.sendGift = function(f, key, item, payload)
		sent = { f = f, key = key, item = item, payload = payload }
		return true
	end
	local ok = FoodBus.gift(from, "Communal_2", "Bingsu")
	FoodBus.sendGift = saved
	FoodBus.setGiftRule(nil)
	eq(ok, true)
	eq(sent.key, "Communal_2")
	eq(sent.payload.giftFrom, 7)
	eq(sent.payload.giftName, "Mina")
	eq(show(sent.payload.basket), "Bingsu=1")
end)

-- ---------------------------------------------------------------- Kit.Food.Table against its vocabularies
test("Kit: every menu class maps to a kitchen class, every meat class to a grill class and a cut", function()
	local KT, K = Kit.Food.Table, Kit.Food
	for _, class in string.split(K.Menu.Classes, ",") do
		truthy(K.Kitchen.Classes[KT.KitchenClass[class]], "menu class " .. class .. " has no kitchen class")
	end
	for menuClass, grillClass in KT.GrillClass do
		eq(KT.KitchenClass[menuClass], "MeatSet", menuClass .. " is meat")
		truthy(K.Grill.Classes[grillClass], grillClass .. " is no grill class")
		truthy(K.Models.Cuts[KT.CutKind[grillClass]], grillClass .. " has no cut")
	end
	for grillClass in KT.NpcCuts do
		truthy(KT.CutKind[grillClass], "an NPC cut " .. grillClass .. " has no model")
	end
end)

test("Kit: every ticket state but Served has a panel word, each one of Kit.Food.Menu.States", function()
	local states = string.split(Kit.Food.Menu.States, ",")
	for _, state in KitchenModule.STATES do
		local word = Kit.Food.Table.TicketState[state]
		if state == "Served" then
			eq(word, nil, "Served leaves the panel")
		else
			truthy(word and table.find(states, word), state .. " has no panel word")
		end
	end
end)

test("Kit: both grill sizes FoodRules gives have a capacity; the tablet stays on a top", function()
	truthy(Kit.Food.Grill.Capacity[FoodRules.sizeOf(Kit.Food.Table.LargeSeats, Kit.Food.Table)], "Large")
	truthy(Kit.Food.Grill.Capacity[FoodRules.sizeOf(Kit.Food.Table.LargeSeats - 1, Kit.Food.Table)], "Small")
	truthy(Kit.Food.Table.PlatePieces <= Kit.Food.Grill.Capacity.Small, "a meat plate fits a small grill")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("food tests failed: " .. table.concat(failed, "; "))
end
