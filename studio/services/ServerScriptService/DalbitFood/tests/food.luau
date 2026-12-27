-- Offline tests for the food loop's runtime rules at the grill tables (phase 6b1): FoodRules (a table's grill size by
-- its seats, its empty setting's name, a basket as the kitchen's classes, a ticket's part of a basket, the panel's state
-- words, the meal's id and its rule, a tablet place's record, what a delivered tray lays), Tables' registry with plain
-- stand-ins (seat lookup, sizes, a key taken twice, the tablet places beside the grills), Setting's hide and restore
-- bookkeeping and the flair store, FoodBus' gift (refused without a rule, the payload it sends), moving a place (brief
-- 22 item 38: shared, personal, ticketMove, footprintOf, Grill.adopt's fit and overflow), Kit.Food.Table against the
-- vocabularies it maps between, Kit.Food.Menu.Notice's words for every reason the toast tells, and the hand's
-- refusals the toast tells (FoodNotice.forHand: an empty glass or bottle shows the EMPTY hint, once in NoticeGap), the
-- rate gaps every hand act and a Tool's equip flip have (F1-47, X15-01), and the seat an NPC's grill take lands at
-- (FoodGrill.takerSeat: only an occupied seat with a plate). Kit and Plan are passed in as source text and loaded in a
-- shim environment (as
-- tests/../../../ReplicatedStorage/DalbitFood/tests/menu.luau does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/food.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local FoodRules = require("../FoodRules")
local FoodGrill = require("../FoodGrill")
local Grill = require("../../../ReplicatedStorage/DalbitFood/Grill")
local Tables = require("../Tables")
local Setting = require("../Setting")
local MenuData = require("../../../ReplicatedStorage/DalbitFood/MenuData")
local MenuRules = require("../MenuRules")
local FoodNotice = require("../FoodNotice")
local EatNames = require("../EatNames")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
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
	TabletPlaceAttribute = "Place",
	TabletPlaceKeyAttribute = "Key",
}
-- the tests' own Kit.Food.Menu stand-in for the tablet places: the places and the longest key
local MENU = { Places = "Grill,Cart,Jeongja", MaxKeyLength = 8 }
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

-- ---------------------------------------------------------------- what a delivered tray lays (layPieces, Kit's own)
-- the menu items a tray carries (MenuData's shape: a meat item may name its tone ramp, a refill item is marked)
local LAY_ITEMS = {
	{ key = "Soju", class = "Drink" },
	{ key = "Samgyeopsal", class = "MeatThick", meat = "Pork" },
	{ key = "Jjigae", class = "Stew" },
	{ key = "Bingsu", class = "Dessert" },
	{ key = "Banchan", class = "Banchan" },
	{ key = "Refill", class = "Banchan", refill = true },
}
local KT, KA = Kit.Food.Table, Kit.Food.Detail.Attr
local FIRST_LEVEL = Kit.Food.Models.Levels[1]
local function noPick(): string
	error("a player's tray picks no cut")
end
-- the pieces as "Recipe:FoodItem" in order, so a whole tray compares in one line
local function recipes(pieces): string
	local out = {}
	for _, p in pieces do
		table.insert(out, p.recipe .. ":" .. tostring(p.attrs[KA.FoodItem]))
	end
	return table.concat(out, ",")
end
local function rep(text: string, n: number): string
	return string.rep(text .. ",", n - 1) .. text
end

test("layPieces: drinks only, a SojuBottle per GlassesPerBottle drinks then a SojuGlass per drink, full", function()
	local n = 3
	local pieces, refill = FoodRules.layPieces({ items = { Drink = n }, payload = { basket = { Soju = n } } }, LAY_ITEMS,
		Kit, false, noPick)
	eq(recipes(pieces), rep("SojuBottle:Soju", math.ceil(n / KT.GlassesPerBottle)) .. "," .. rep("SojuGlass:Soju", n))
	eq(refill, false, "no refill")
	local bottle, glass = pieces[1], pieces[#pieces]
	eq(bottle.kind, "SojuBottle", "the bottle's footprint")
	eq(bottle.attrs[KA.FoodKind], "Bottle")
	eq(glass.attrs[KA.FoodKind], "Glass")
	eq(glass.attrs[KA.Fill], 1, "a full glass")
	eq(glass.attrs[KA.Seed], nil, "the layer's seed, not the rule's")
end)

test("layPieces: meat and soju, a MeatPlate per meat item with its cut and tone ramp; the lane keeps its own", function()
	local basket = { Samgyeopsal = 2, Soju = 1 }
	local pieces = FoodRules.layPieces({ items = { MeatSet = 2, Drink = 1 }, payload = { basket = basket } }, LAY_ITEMS,
		Kit, false, noPick)
	eq(recipes(pieces), "MeatPlate:Samgyeopsal,MeatPlate:Samgyeopsal,SojuBottle:Soju,SojuGlass:Soju",
		"the basket's items by key")
	local plate, class = pieces[1], KT.GrillClass.MeatThick
	eq(plate.attrs[KA.Class], class, "the item's grill class")
	eq(plate.attrs[KA.Pieces], KT.PlatePieces, "a plate's raw pieces")
	eq(plate.attrs[KA.MeatClass], "Pork", "the item's tone ramp")
	eq(plate.attrs[KA.FoodKind], "Meat")
	eq(plate.cutKind, KT.CutKind[class], "the footprint's cut")
	eq(plate.count, KT.PlatePieces, "the footprint's pieces")
	-- the fast lane's ticket carries only the drink
	pieces = FoodRules.layPieces({ items = { Drink = 1 }, payload = { basket = basket } }, LAY_ITEMS, Kit, false, noPick)
	eq(recipes(pieces), "SojuBottle:Soju,SojuGlass:Soju", "the fast lane's tray")
end)

test("layPieces: a stew a StewPot, a dessert a Plate, both at the first Level", function()
	local pieces = FoodRules.layPieces({ items = { Stew = 1, Plate = 2 }, payload = { basket = { Jjigae = 1, Bingsu = 2 } } },
		LAY_ITEMS, Kit, false, noPick)
	eq(recipes(pieces), "Plate:Bingsu,Plate:Bingsu,StewPot:Jjigae")
	eq(pieces[3].attrs[KA.Level], FIRST_LEVEL, "a full pot")
	eq(pieces[3].attrs[KA.FoodKind], "Stew")
	eq(pieces[1].attrs[KA.FoodKind], "Plate")
end)

test("layPieces: banchan lays BanchanPer dishes where none are, else fills them; a refill item only fills", function()
	local tray = { items = { Banchan = 1 }, payload = { basket = { Banchan = 1 } } }
	local pieces, refill = FoodRules.layPieces(tray, LAY_ITEMS, Kit, false, noPick)
	eq(recipes(pieces), rep("Banchan:Banchan", KT.BanchanPer), "new dishes")
	eq(refill, false)
	for i, p in pieces do
		eq(p.attrs[KA.Food], (i - 1) % #Kit.Finish.Banchan + 1, "dish " .. i .. "'s food")
		eq(p.attrs[KA.Level], FIRST_LEVEL)
	end
	pieces, refill = FoodRules.layPieces(tray, LAY_ITEMS, Kit, true, noPick)
	eq(#pieces, 0, "dishes there: none laid")
	eq(refill, true, "the dishes there fill")
	pieces, refill = FoodRules.layPieces({ items = { Banchan = 1 }, payload = { basket = { Refill = 1 } } }, LAY_ITEMS,
		Kit, false, noPick)
	eq(#pieces, 0, "a refill lays none, even at a bare table")
	eq(refill, true)
end)

test("layPieces: a party's tray by its classes, its meat cut picked from NpcCuts; an unknown class lays nothing", function()
	local cut = next(KT.NpcCuts)
	local asked = 0
	local function pick(weights)
		eq(weights, KT.NpcCuts, "the party's cut weights")
		asked += 1
		return cut
	end
	local pieces, refill = FoodRules.layPieces({ items = { MeatSet = 2, Drink = 1, Stew = 1, Nope = 1 } }, LAY_ITEMS, Kit,
		false, pick)
	eq(recipes(pieces), "SojuBottle:Drink,SojuGlass:Drink,MeatPlate:MeatSet,MeatPlate:MeatSet,StewPot:Stew",
		"the classes by name")
	eq(asked, 2, "a cut per meat set")
	eq(pieces[3].attrs[KA.Class], cut)
	eq(pieces[3].attrs[KA.MeatClass], nil, "a party's meat takes its cut's ramp")
	eq(refill, false)
end)

test("layPieces: a grill side lays its SideRecipe dish, full; a meat item on the same tray still a MeatPlate", function()
	local garlic = assert(MenuData.find(MenuData.items, "Maneul"), "MenuData's garlic side")
	local mushroom = assert(MenuData.find(MenuData.items, "Saesongi"), "MenuData's king oyster side")
	eq(garlic.grill, MenuData.GRILL_SIDE.Garlic, "the garlic is a grill side")
	eq(mushroom.grill, MenuData.GRILL_SIDE.Mushroom, "the king oyster is a grill side")
	eq(KT.KitchenClass[garlic.class], "MeatSet", "a side's class is a meat set's (so the side rule must come first)")
	local items = table.clone(LAY_ITEMS)
	table.insert(items, garlic)
	table.insert(items, mushroom)
	local basket = { [garlic.key] = 1, [mushroom.key] = 2, Samgyeopsal = 1 }
	local pieces, refill, unknown = FoodRules.layPieces({ items = { MeatSet = 4 }, payload = { basket = basket } }, items,
		Kit, false, noPick)
	local garlicDish = KT.SideRecipe[MenuData.GRILL_SIDE.Garlic]
	local mushroomPlate = KT.SideRecipe[MenuData.GRILL_SIDE.Mushroom]
	eq(recipes(pieces), garlicDish .. ":Maneul," .. rep(mushroomPlate .. ":Saesongi", 2) .. ",MeatPlate:Samgyeopsal",
		"the basket's items by key")
	eq(refill, false)
	eq(#unknown, 0, "every item has a rule")
	local dish, plate, meat = pieces[1], pieces[2], pieces[4]
	eq(dish.kind, garlicDish, "the garlic dish's footprint")
	eq(dish.attrs[KA.FoodKind], FoodRules.KIND.Side)
	eq(dish.attrs[KA.Level], FIRST_LEVEL, "a full dish")
	eq(dish.attrs[KA.Pieces], nil)
	eq(dish.attrs[KA.Class], nil, "no grill cut")
	eq(plate.kind, mushroomPlate, "the mushroom plate's footprint")
	eq(plate.attrs[KA.FoodKind], FoodRules.KIND.Side)
	eq(plate.attrs[KA.Pieces], Kit.Food.Models.Mushroom.Count, "every slice")
	eq(plate.attrs[KA.Level], nil)
	eq(plate.cutKind, nil, "no cut")
	eq(meat.attrs[KA.FoodKind], "Meat", "the meat item still lays meat")
	eq(meat.attrs[KA.Class], KT.GrillClass.MeatThick)
	eq(meat.attrs[KA.Pieces], KT.PlatePieces)
end)

-- ---------------------------------------------------------------- gifts, the check and the tablet's note
local M = { TableFormat = "TABLE %s", GiftMaxTargets = 3, CheckThanks = "THANK YOU", CheckTotal = "0 WON",
	TabletOnItsWay = "ORDER ON ITS WAY" }

test("tableName: a numbered table by its number, else its key in capitals with spaces", function()
	eq(FoodRules.tableName(12, "GrillTable_1_2", M), "TABLE 12")
	eq(FoodRules.tableName(nil, "Trench_North_3", M), "TRENCH NORTH 3")
end)

test("giftTargets: seated tables but the sender's own, numbered by number then the rest by key, at most the cap", function()
	local rows = {
		{ key = "B", seated = 2, number = 9 },
		{ key = "A", seated = 0, number = 1 }, -- nobody there
		{ key = "Own", seated = 4, number = 2 }, -- the sender's
		{ key = "Z", seated = 1 },
		{ key = "C", seated = 3, number = 5 },
		{ key = "Y", seated = 1 },
		{ key = "D", seated = 1, number = 20 },
	}
	local out = FoodRules.giftTargets(rows, "Own", M)
	eq(#out, 3, "capped at GiftMaxTargets")
	eq(out[1].key, "C", "number 5 first")
	eq(out[1].name, "TABLE 5")
	eq(out[1].seated, 3)
	eq(out[2].key, "B", "then 9")
	eq(out[3].key, "D", "then 20; the unnumbered fall past the cap")
	M.GiftMaxTargets = 10
	out = FoodRules.giftTargets(rows, "Own", M)
	eq(#out, 5, "the five seated tables but the own")
	eq(out[4].key .. out[5].key, "YZ", "unnumbered by key after the numbered")
	eq(out[4].name, "Y", "an unnumbered table is named by its key")
	eq(#FoodRules.giftTargets(rows, nil, M), 6, "no own table: all six seated")
	M.GiftMaxTargets = 3
end)

test("gift candidates break number ties by key and leave room for a replacement when own is excluded", function()
	local rows = {
		{ key = "B", seated = 2, number = 1 },
		{ key = "A", seated = 1, number = 1 },
		{ key = "C", seated = 1 },
	}
	local menu = { TableFormat = M.TableFormat, GiftMaxTargets = 2 }
	local list = FoodRules.giftCandidates(rows)
	local first = FoodRules.selectGifts(list, "A", menu)
	local second = FoodRules.selectGifts(list, "C", menu)
	eq(first[1].key .. first[2].key, "BC", "exclude before cap")
	eq(second[1].key .. second[2].key, "AB", "tie order")
	first[1].seated = 0
	eq(second[2].seated, 2, "private targets")
	eq(list[2].seated, 2, "candidates untouched")
	eq(rows[1].key, "B", "source order unchanged")
end)

test("giftSignature changes with the switch, the tables and their seated counts", function()
	local a = { { key = "A", seated = 1 } }
	local sig = FoodRules.giftSignature(true, a)
	truthy(sig ~= FoodRules.giftSignature(false, a), "on or off")
	truthy(sig ~= FoodRules.giftSignature(true, { { key = "A", seated = 2 } }), "a diner more")
	truthy(sig ~= FoodRules.giftSignature(true, { { key = "B", seated = 1 } }), "another table")
	eq(sig, FoodRules.giftSignature(true, { { key = "A", seated = 1, name = "other words" } }), "names do not count")
end)

test("giftRefusal: not seated, or the sender's own table; any other table passes", function()
	eq(FoodRules.giftRefusal(nil, "A"), "NotSeated")
	eq(FoodRules.giftRefusal("A", "A"), "OwnTable")
	eq(FoodRules.giftRefusal("A", "B"), nil)
end)

test("finished: an empty level, an empty glass or a plate with no pieces left; anything with some left stays", function()
	local levels = { "Full", "Half", "Little", "Empty" }
	eq(FoodRules.finished("Empty", nil, nil, levels), true, "an empty dish")
	eq(FoodRules.finished("Little", nil, nil, levels), false, "a little left")
	eq(FoodRules.finished(nil, 0, nil, levels), true, "an empty glass")
	eq(FoodRules.finished(nil, 0.3, nil, levels), false, "a third of a glass")
	eq(FoodRules.finished(nil, nil, 0, levels), true, "no pieces left")
	eq(FoodRules.finished(nil, nil, 4, levels), false, "pieces left")
	eq(FoodRules.finished(nil, nil, nil, levels), false, "a model with none of the three (the gift card)")
end)

test("tabletNote: the check's words over the tray's, nothing otherwise", function()
	eq(table.concat(FoodRules.tabletNote(true, true, M) :: any, "|"), "THANK YOU|0 WON", "checked wins")
	eq(table.concat(FoodRules.tabletNote(true, false, M) :: any, "|"), "ORDER ON ITS WAY")
	eq(FoodRules.tabletNote(false, false, M), nil)
end)

test("grillSpots: pieces wholly on the pan's circle or the section's rectangle, the denser lattice, nearest first", function()
	local L, W = 0.8, 0.425
	eq(#FoodRules.grillSpots(true, 0.96, 0, 0, L, W), 4, "a Small pan holds four")
	eq(#FoodRules.grillSpots(true, 1.192, 0, 0, L, W), 8, "a Large pan eight")
	eq(#FoodRules.grillSpots(false, 0, 1, 1, L, W), 8, "a 2 by 2 section")
	for _, at in FoodRules.grillSpots(true, 1.192, 0, 0, L, W) do
		local ax, az = math.abs(at.x) + L / 2, math.abs(at.z) + W / 2
		eq(ax * ax + az * az <= 1.192 * 1.192, true, "every corner on the pan")
	end
	local s = FoodRules.grillSpots(false, 0, 4, 1, L, W)
	eq(s[1].x * s[1].x + s[1].z * s[1].z <= s[#s].x * s[#s].x + s[#s].z * s[#s].z, true, "nearest the centre first")
	eq(#FoodRules.grillSpots(true, 0.3, 0, 0, L, W), 0, "none fits a pan smaller than a piece")
end)

test("mealId: <tableKey>:<userId>:<sitting start server ms>", function()
	eq(FoodRules.mealId("GrillTable_60_123", 42, 1730390400123), "GrillTable_60_123:42:1730390400123")
end)

test("mealComplete: a served ticket and a bite or sip, both needed", function()
	eq(FoodRules.mealComplete({ served = 1, bites = 1 }), true)
	eq(FoodRules.mealComplete({ served = 3, bites = 0 }), false, "served, nothing eaten")
	eq(FoodRules.mealComplete({ served = 0, bites = 5 }), false, "bites with nothing served")
end)

test("tabletPlace: a menu place and a short key make the record; anything else is refused with why", function()
	local r = FoodRules.tabletPlace({ Place = "Cart", Key = "Cart_1", Other = 3 }, T, MENU)
	eq(r and r.key, "Cart_1", "its key")
	eq(r and r.place, "Cart", "its place")
	eq(select(2, FoodRules.tabletPlace({ Place = "Lounge", Key = "L_1" }, T, MENU)), "BadPlace", "not a menu place")
	eq(select(2, FoodRules.tabletPlace({ Key = "L_1" }, T, MENU)), "BadPlace", "no place")
	eq(select(2, FoodRules.tabletPlace({ Place = "Grill,Cart", Key = "L_1" }, T, MENU)), "BadPlace", "a list is no place")
	eq(select(2, FoodRules.tabletPlace({ Place = "Cart" }, T, MENU)), "BadKey", "no key")
	eq(select(2, FoodRules.tabletPlace({ Place = "Cart", Key = "" }, T, MENU)), "BadKey", "an empty key")
	eq(select(2, FoodRules.tabletPlace({ Place = "Cart", Key = 7 }, T, MENU)), "BadKey", "a number")
	eq(select(2, FoodRules.tabletPlace({ Place = "Cart", Key = "Jeongja_1" }, T, MENU)), "BadKey", "nine characters")
	eq((FoodRules.tabletPlace({ Place = "Jeongja", Key = "Jeong_12" }, T, MENU) :: any).key, "Jeong_12", "eight is enough")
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

test("Tables: a tablet place's seats answer with its key; it has no grill and is not among the grills", function()
	Tables.configure(T, GRILL, NAMES, MENU)
	Tables.reset()
	local g1, c1, c2 = { Name = "G1" }, { Name = "C1" }, { Name = "C2" }
	local anchor = { Name = "TabletPlace" }
	Tables.add("GrillTable_1_1", { Name = "PartA" }, { g1 }, "Small")
	eq(show(Tables.setPlaces({ { key = "Cart_1", place = "Cart", anchor = anchor, seats = { c1, c2 } } })), "",
		"nothing refused")
	eq(Tables.ofSeat(c2), "Cart_1", "a cart stool")
	eq(Tables.ofSeat(g1), "GrillTable_1_1", "the grill's seat")
	eq(Tables.grillKeyOf(c1), nil, "no grill key at a cart stool")
	eq(Tables.grillKeyOf(g1), "GrillTable_1_1", "the grill key at the grill")
	eq(#Tables.seatsOf("Cart_1"), 2, "its seats")
	eq(Tables.placeOf("Cart_1"), "Cart", "its place")
	eq(Tables.placeOf("GrillTable_1_1"), nil, "a grill has no place of its own")
	eq(Tables.anchorOf("Cart_1"), anchor, "its Attachment")
	eq(Tables.grillOf("Cart_1"), nil, "no grill")
	eq(Tables.size("Cart_1"), nil, "no size")
	eq(Tables.partOf("Cart_1"), nil, "no Part")
	eq(Tables.modelOf("Cart_1"), nil, "no Model")
	eq(Tables.plane("Cart_1"), nil, "no plane")
	eq(table.concat(Tables.all(), ","), "GrillTable_1_1", "only the grill among the grills")
	eq(table.concat(Tables.places(), ","), "Cart_1", "the places")
end)

test("Tables.ofSeat: each bar's stools give its TabletPlace Key (the keys Eat's pick holds a drink to)", function()
	Tables.configure(T, GRILL, NAMES, MENU)
	Tables.reset()
	local list, stools = {}, {}
	for i, key in { "GlassBar_1", "Umbra_1", "Eclipse_1", "Cart_1" } do
		stools[key] = { { Name = key .. "_a" }, { Name = key .. "_b" } }
		table.insert(list, { key = key, place = "Cart", anchor = { Name = "TabletPlace" .. i }, seats = stools[key] })
	end
	eq(show(Tables.setPlaces(list)), "", "nothing refused")
	for key, seats in stools do
		eq(Tables.ofSeat(seats[1]), key, "a stool at " .. key)
		eq(Tables.ofSeat(seats[2]), key, "another stool at " .. key)
		eq(Tables.grillKeyOf(seats[1]), nil, "no grill at " .. key)
	end
	eq(table.concat(Tables.places(), ","), "Cart_1,Eclipse_1,GlassBar_1,Umbra_1", "the four places")
end)

test("Tables: a place may not take a grill's key or another place's; a grill may not take a place's; gone frees seats", function()
	Tables.configure(T, GRILL, NAMES, MENU)
	Tables.reset()
	local g1, a1, b1, j1 = { Name = "G1" }, { Name = "A1" }, { Name = "B1" }, { Name = "J1" }
	local first, second, jeongja = { Name = "First" }, { Name = "Second" }, { Name = "Jeongja" }
	Tables.add("Soban", { Name = "PartS" }, { g1 }, "Small")
	local refused = Tables.setPlaces({
		{ key = "Soban", place = "Cart", anchor = jeongja, seats = { j1 } },
		{ key = "Bar_1", place = "Cart", anchor = first, seats = { a1 } },
		{ key = "Bar_1", place = "Cart", anchor = second, seats = { b1 } },
	})
	eq(show(refused), "Bar_1=taken,Soban=taken", "the grill's key and the second Bar_1")
	eq(Tables.ofSeat(j1), nil, "the refused place's seat is at no table")
	eq(Tables.ofSeat(g1), "Soban", "the grill keeps its key")
	eq(Tables.anchorOf("Bar_1"), first, "the first Bar_1 kept")
	eq(Tables.ofSeat(b1), nil, "the second's seat is at no table")
	-- the registered one is kept even when another with its key comes first in a later pass
	Tables.setPlaces({
		{ key = "Bar_1", place = "Cart", anchor = second, seats = { b1 } },
		{ key = "Bar_1", place = "Cart", anchor = first, seats = { a1 } },
	})
	eq(Tables.anchorOf("Bar_1"), first, "still the first")
	local again, why = Tables.add("Bar_1", { Name = "PartB" }, {}, "Small")
	eq(again, nil, "a grill refused a place's key")
	eq(why, "taken")
	-- a pass without it: the place goes and its seats are free; a changed seat list is taken again
	Tables.setPlaces({ { key = "Jeongja_1", place = "Jeongja", anchor = jeongja, seats = { j1 } } })
	eq(Tables.ofSeat(a1), nil, "the gone place's seat is free")
	eq(Tables.anchorOf("Bar_1"), nil, "the gone place")
	eq(Tables.ofSeat(j1), "Jeongja_1", "the new place's seat")
	Tables.setPlaces({ { key = "Jeongja_1", place = "Jeongja", anchor = jeongja, seats = { j1, a1 } } })
	eq(Tables.ofSeat(a1), "Jeongja_1", "a seat added to its list")
	eq(table.concat(Tables.places(), ","), "Jeongja_1", "one place")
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

-- (flair builders are the clients' TableDetail.flair registry, brief 22 item 22)
test("Setting: flair is stored per player, cleared by nil", function()
	local p = {}
	local set = { Chopsticks = "Gold", Cup = "Moon" }
	Setting.equip(p, set)
	eq(Setting.setOf(p), set)
	Setting.equip(p, nil)
	eq(Setting.setOf(p), nil)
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

test("Kit: the tablet place's names are strings; its tag and key are not a grill's; a test place makes a record", function()
	local K = Kit.Food.Table
	for _, name in { "TabletPlaceTag", "TabletPlaceName", "TabletPlaceAttribute", "TabletPlaceKeyAttribute",
		"TabletPlaceSeats" } do
		eq(type(K[name]), "string", "Kit.Food.Table." .. name)
	end
	truthy(K.TabletPlaceTag ~= Kit.Grills.Tag, "its own tag")
	truthy(K.TabletPlaceAttribute ~= K.TabletPlaceKeyAttribute, "the place and the key are two attributes")
	local places = string.split(Kit.Food.Menu.Places, ",")
	for _, place in places do
		local attrs = { [K.TabletPlaceAttribute] = place, [K.TabletPlaceKeyAttribute] = place .. "_1" }
		truthy(FoodRules.tabletPlace(attrs, K, Kit.Food.Menu), "a tablet place at " .. place)
	end
end)

test("Kit: the set-down anchor's names are strings, its tag its own, its run the hand's reach", function()
	local K = Kit.Food.Table
	for _, name in { "SetDownTag", "SetDownName", "SetDownKeyAttribute", "SetDownSizeAttribute", "SetDownKeyPrefix" } do
		eq(type(K[name]), "string", "Kit.Food.Table." .. name)
	end
	truthy(K.SetDownTag ~= K.TabletPlaceTag and K.SetDownTag ~= Kit.Grills.Tag, "its own tag")
	truthy(K.SetDownName ~= K.TabletPlaceName, "its own name")
	truthy(K.SetDownKeyAttribute ~= K.SetDownSizeAttribute, "the key and the size are two attributes")
	eq(K.SetDownSpan, Kit.Food.Eat.Reach, "a run is the hand's reach")
	truthy(Kit.Food.Spot.Capacity.Ledge > 0, "a ledge spot takes something")
end)

-- builder4's tablet places (6b2, origin/23-builder4): Key, Place, Name, seats, whether it builds a tablet
local PLACES6B2 = {
	{ "Cart_1", "Cart", "DRINKS CART", 2, true },
	{ "Cart_Garden", "Cart", "WIND PORTAL", 10, false },
	{ "Cart_Lounge", "Cart", "HALL LOUNGE", 8, false },
	{ "GlassBar_1", "GlassBar", "GLASS BAR", 7, true },
	{ "GlassBar_Lounge", "GlassBar", "BAR LOUNGE", 35, false },
	{ "Umbra_1", "Umbra", "UMBRA", 82, true },
	{ "Eclipse_1", "Eclipse", "ECLIPSE", 72, true },
	{ "Jeongja_1", "Jeongja", "SKY GARDEN", 4, true },
}

test("each abandoned lounge round returns the full TABLE allowance to the next diner", function()
	local FoodMeals = require("../FoodMeals")
	local FoodState = require("../FoodState")
	local FoodSittings = require("../FoodSittings")
	local players = {}
	local env = getfenv(FoodMeals.new)
	env.game = {
		GetService = function()
			return {
				GetPlayers = function()
					return players
				end,
			}
		end,
	}
	env.Instance = {
		new = function()
			return {}
		end,
	}
	local key, place
	for _, bar in Kit.Bars.Places do
		for _, group in bar.groups do
			if group.clearAssigned == true then
				eq(key, nil, "only the lounge")
				key, place = group.key, bar.place
			end
		end
	end
	eq(key, "GlassBar_Lounge")
	local entries, seats, anchor = {}, {}, {}
	local function noop() end
	local root = { FindFirstChild = noop }
	local clock = 0
	local grillDiner, atGrill
	local grillKey = "grill"
	local world = {
		destination = function(player, k)
			if k == key and table.find(seats, player) then
				return { seat = player, key = key, class = Kit.Food.Table.Class.Assigned }
			end
			return nil
		end,
		now = function()
			return clock
		end,
		seatOf = function(player)
			if player == grillDiner and atGrill then
				return grillKey, player
			end
			if table.find(seats, player) then
				return key, player
			end
			return nil
		end,
		menuItems = { { key = "drink", class = Kit.Food.Table.KitchenClass.Drink } },
		mealEvent = { Parent = root },
		tablesRoot = root,
		occupiedSeats = function()
			return seats
		end,
	}
	local function snapshot()
		return table.clone(entries)
	end
	local function missingCheck(_player, _key)
		error("CHECK hook not installed")
	end
	local kitchen = KitchenModule.new(require("../../../../npc/Service").new(), Kit.Food.Kitchen)
	local m = {
		Kit = Kit,
		BuildNames = require("../../../../build/BuildNames"),
		FoodRules = FoodRules,
		FoodBus = { kitchen = kitchen },
		Kitchen = KitchenModule,
		MenuServer = { hooks = { onCheck = missingCheck }, showOrders = noop, showGifts = noop, showMenu = noop },
		Tables = {
			CLASS = Kit.Food.Table.Class,
			mayOrder = noop,
			all = function()
				return {}
			end,
			classOf = function()
				return Kit.Food.Table.Class.Assigned
			end,
			placeOf = function(k)
				return if k == key then place else nil
			end,
			anchorOf = function()
				return anchor
			end,
		},
		Setting = {
			release = noop,
			placeOf = function(player)
				return if player == grillDiner then grillKey else nil
			end,
			held = function()
				return false
			end,
		},
		TableItems = {
			entries = snapshot,
			remove = function(e)
				table.remove(entries, assert(table.find(entries, e)))
			end,
		},
	}
	local tablets = {
		checked = noop,
		placeTablet = noop,
		loose = snapshot,
		stillLoose = function(_, e)
			return table.find(entries, e) ~= nil
		end,
	}
	local st = FoodState.new()
	local meals = FoodMeals.new(m, world, st)
	require("../FoodHooks").new(m, world, st, { clearFinished = noop }, meals, tablets).install()
	local assigned = FoodSittings.new(m, world, st, {}, tablets).assigned
	local function advance(delta)
		clock += delta
		meals.step(clock)
		assigned(clock)
	end
	local attr = Kit.Food.Detail.Attr
	local attrs = { [attr.FoodKind] = EatNames.KIND.Glass, [attr.FoodItem] = "drink", [attr.Fill] = 1 }
	local grace = Kit.Food.Table.SittingGrace
	local function deliver()
		local entry = {
			GetAttribute = function(_, name)
				return attrs[name]
			end,
		}
		table.insert(entries, entry)
		return entry
	end
	local function sit(n)
		local diner = { UserId = n, SetAttribute = noop }
		table.insert(players, diner)
		seats = { diner }
		return diner
	end
	local function order(diner)
		local tickets = KitchenModule.order(kitchen, {
			owner = diner,
			zone = place,
			seat = diner,
			floor = nil,
			isPlayer = true,
			key = key,
			place = place,
			items = { [Kit.Food.Table.KitchenClass.Drink] = 1 },
			payload = { basket = { drink = 1 } },
		}, clock)
		eq(#tickets, 1)
	end
	for n = 1, Kit.Food.Menu.MaxOpenPerDiner + 1 do
		local diner = sit(n)
		advance(0)
		eq(meals.openAt(diner, key).table, 0, "fresh sitting")
		deliver()
		eq(meals.openAt(diner, key).table, 1, "unfinished glass")
		local checked = n % 2 == 0
		if checked then
			m.MenuServer.hooks.onCheck(diner, key)
		end
		seats = {}
		advance(grace / 2)
		eq(FoodState.mealAt(st, diner, key) == nil, checked, "only CHECK ends before grace")
		eq(#entries, 1)
		advance(grace / 2)
		eq(#entries, 0, "vacated")
		eq(FoodState.mealAt(st, diner, key), nil)
		table.clear(players)
	end

	local old = sit(1)
	advance(0)
	deliver()
	seats = {}
	advance(grace * 0.95)
	local arriving = sit(2)
	local new = deliver()
	advance(grace * 0.1)
	eq(FoodState.mealAt(st, old, key), nil)
	eq(meals.openAt(arriving, key).table, 1, "only the new party's drink counts")
	eq(entries[1], new)
	order(arriving)
	seats = {}
	advance(grace / 2)
	advance(grace)
	eq(#KitchenModule.of(kitchen, arriving), 1, "active ticket extends grace")
	eq(#entries, 1)
	KitchenModule.drop(kitchen, arriving, key)
	advance(0)
	eq(#entries, 0, "ticket release needs no second grace")
	eq(FoodState.mealAt(st, arriving, key), nil)

	grillDiner, atGrill = arriving, true
	advance(0)
	atGrill = false
	seats = { arriving }
	advance(0)
	eq(st.meals[arriving].key, grillKey)
	eq(st.tabs[arriving].key, key, "lounge tab beside the held grill")
	deliver()
	order(arriving)
	seats = {}
	advance(grace / 2)
	local nextDiner = sit(3)
	advance(grace)
	eq(#entries, 1, "prior open order protects the sitting across an arrival")
	meals.endMeal(arriving)
	table.remove(players, assert(table.find(players, arriving)))
	eq(#KitchenModule.of(kitchen, arriving), 0, "disconnect drops ticket")
	eq(FoodState.mealAt(st, arriving, key), nil, "disconnect ends visit")
	advance(0)
	eq(#entries, 1, "remaining diner protects the group")
	seats = {}
	advance(grace)
	eq(#entries, 0)
	eq(FoodState.mealAt(st, nextDiner, key), nil)
end)

test("tabletPlace with 6b2's Attachments: Name and Tablet read; a long or empty Name refused; Tablet only false turns it off", function()
	local K, M = Kit.Food.Table, Kit.Food.Menu
	for _, p in PLACES6B2 do
		local attrs = { [K.TabletPlaceAttribute] = p[2], [K.TabletPlaceKeyAttribute] = p[1],
			[K.TabletPlaceTitleAttribute] = p[3] }
		if not p[5] then
			attrs[K.TabletPlaceTabletAttribute] = false
		end
		local r, why = FoodRules.tabletPlace(attrs, K, M)
		eq(why, nil, p[1])
		eq(r and r.name, p[3], p[1] .. "'s name")
		eq(r and r.tablet, p[5], p[1] .. "'s tablet")
	end
	local base = { [K.TabletPlaceAttribute] = "Cart", [K.TabletPlaceKeyAttribute] = "Cart_1" }
	local r = FoodRules.tabletPlace(base, K, M) :: any
	eq(r.name, nil, "no Name: the place's words are the panel's")
	eq(r.tablet, true, "no Tablet attribute: a tablet")
	local long = table.clone(base)
	long[K.TabletPlaceTitleAttribute] = string.rep("W", M.WhereNameMax + 1)
	eq(select(2, FoodRules.tabletPlace(long, K, M)), "BadName", "longer than WhereNameMax")
	long[K.TabletPlaceTitleAttribute] = string.rep("W", M.WhereNameMax)
	truthy(FoodRules.tabletPlace(long, K, M), "WhereNameMax is enough")
	long[K.TabletPlaceTitleAttribute] = ""
	eq(select(2, FoodRules.tabletPlace(long, K, M)), "BadName", "an empty Name")
	local on = table.clone(base)
	on[K.TabletPlaceTabletAttribute] = true
	eq((FoodRules.tabletPlace(on, K, M) :: any).tablet, true, "Tablet = true")
end)

test("tabletKey with 6b2's keys: a key without a tablet takes its place's one; none of its place: nil", function()
	local places = {}
	for _, p in PLACES6B2 do
		places[p[1]] = { place = p[2], tablet = p[5] }
	end
	eq(FoodRules.tabletKey("Cart_Garden", places), "Cart_1", "the wind portal's loungers: the cart's tablet")
	eq(FoodRules.tabletKey("Cart_Lounge", places), "Cart_1", "the hall lounge: the cart's tablet")
	eq(FoodRules.tabletKey("Cart_1", places), "Cart_1", "its own")
	eq(FoodRules.tabletKey("GlassBar_Lounge", places), "GlassBar_1", "the bar lounge: the glass bar's tablet")
	eq(FoodRules.tabletKey("Jeongja_1", places), "Jeongja_1")
	eq(FoodRules.tabletKey("Nowhere", places), nil, "not a place")
	places.Cart_1 = nil
	eq(FoodRules.tabletKey("Cart_Garden", places), nil, "no cart tablet at all")
	places.Cart_2 = { place = "Cart", tablet = true }
	places.Cart_0 = { place = "Cart", tablet = true }
	eq(FoodRules.tabletKey("Cart_Lounge", places), "Cart_0", "two tablets of the place: the first by name")
end)

test("Tables with 6b2's keys: title, tablet and the same place's tablet key; several keys of one place stand apart", function()
	Tables.configure(T, GRILL, NAMES, MENU)
	Tables.reset()
	local list, seatsOf = {}, {}
	for _, p in PLACES6B2 do
		local seats = {}
		for i = 1, p[4] do
			seats[i] = { Name = p[1] .. "_Seat" .. i }
		end
		seatsOf[p[1]] = seats
		table.insert(list, { key = p[1], place = p[2], anchor = { Name = "TabletPlace" }, seats = seats, name = p[3],
			tablet = p[5] })
	end
	eq(show(Tables.setPlaces(list)), "", "nothing refused")
	for _, p in PLACES6B2 do
		eq(Tables.titleOf(p[1]), p[3], p[1] .. "'s title")
		eq(Tables.hasTablet(p[1]), p[5], p[1] .. "'s tablet")
		eq(Tables.placeOf(p[1]), p[2], p[1] .. "'s place")
		eq(#Tables.seatsOf(p[1]), p[4], p[1] .. "'s seats")
		eq(Tables.ofSeat(seatsOf[p[1]][p[4]]), p[1], p[1] .. "'s last seat")
	end
	eq(Tables.tabletKeyOf("Cart_Garden"), "Cart_1")
	eq(Tables.tabletKeyOf("GlassBar_Lounge"), "GlassBar_1")
	eq(Tables.hasTablet("GrillTable_1_1"), false, "no such place")
end)

test("where: the place's own Name, else its place's words; the seat's number among its seats, nil off them", function()
	local M = Kit.Food.Menu
	local a, b, c = {}, {}, {}
	local w = FoodRules.where("WIND PORTAL", "Cart", { a, b, c }, c, M)
	eq(w.name, "WIND PORTAL")
	eq(w.seat, 3)
	w = FoodRules.where(nil, "GlassBar", { a, b }, a, M)
	eq(w.name, M.PlaceNames.GlassBar, "the place's words")
	eq(w.seat, 1)
	eq(FoodRules.where(nil, "Cart", { a }, nil, M).seat, nil, "not on one of its seats")
end)

test("handFirst: the first glass of the pieces, nil without one", function()
	local A = Kit.Food.Detail.Attr
	local function piece(kind)
		return { recipe = "X", attrs = { [A.FoodKind] = kind } }
	end
	eq(FoodRules.handFirst({ piece("Bottle"), piece("Glass"), piece("Glass") }, A), 2)
	eq(FoodRules.handFirst({ piece("Plate") }, A), nil)
	eq(FoodRules.handFirst({}, A), nil)
end)

-- a stand-in world for seatSpots: tops as plan rectangles { x0, y0, x1, y1, z }, the floor at 0 elsewhere
local function world(tops)
	return function(x, y)
		local best = 0
		for _, t in tops do
			if x >= t[1] and x <= t[3] and y >= t[2] and y <= t[4] then
				best = math.max(best, t[5])
			end
		end
		return best
	end
end

test("seatSpots: the hall lounge's low table within reach takes the pieces; never the floor", function()
	local cfg = Kit.Food.Table.SeatTop
	-- a sofa seat at the origin facing +x; the low table's near edge three studs off, Plan.LOUNGE_TABLE_H high
	local h = modules.Plan.LOUNGE_TABLE_H
	local cast = world({ { 3, -5, 8, 5, h } })
	local spots, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0, lx = 1, ly = 0 }, { 0.3, 0.3, 0.5 }, cast, {}, cfg)
	eq(top, h, "the low table's top")
	eq(#spots, 3, "every piece placed")
	for i, at in spots do
		truthy(at.x >= 3 + 0.3 and at.z == h, "piece " .. i .. " wholly on the table")
		truthy(math.sqrt(at.x ^ 2 + at.y ^ 2) <= cfg.Reach, "within reach")
	end
	for i = 1, #spots do
		for j = i + 1, #spots do
			truthy((spots[i].x - spots[j].x) ^ 2 + (spots[i].y - spots[j].y) ^ 2 >= 0.3 ^ 2, "apart")
		end
	end
	-- the biggest first: the 0.5 at the nearest Fine point whose footprint is on the top (x 3 + 0.5); the 0.3s at the
	-- nearest clear of it (0.8 apart) along its edge, the one at lower y first
	eq(spots[3].x, 3.5, "the biggest piece's x")
	eq(spots[3].y, 0, "the biggest piece's y")
	eq(spots[1].x, 3.5, "the first small piece's x")
	eq(spots[1].y, -1, "the first small piece's y")
	eq(spots[2].y, 1, "the second small piece's y")
end)

test("seatSpots: a lounger with nothing but the floor and a low base round it has no top", function()
	local cfg = Kit.Food.Table.SeatTop
	local cast = world({ { 2, -0.5, 3, 0.5, cfg.Min / 2 } }) -- an umbrella's base, under Min
	local spots, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0 }, { 0.3 }, cast, {}, cfg)
	eq(top, nil)
	eq(#spots, 0)
	-- a top beyond reach is none either
	spots, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0 }, { 0.3 }, world({ { cfg.Reach + 1, -1, cfg.Reach + 4, 1, 3 } }), {}, cfg)
	eq(top, nil, "out of reach")
end)

test("seatSpots at a tablet (topZ given): round the tablet's foot, clear of it and of what stands there; a full top leaves the rest", function()
	local cfg = Kit.Food.Table.SeatTop
	local counter = world({ { -3, -1, 3, 1, 3.5 } }) -- a six by two counter top at 3.5
	local taken = { { x = 0, y = 0, r = 0.5 } } -- the tablet
	local spots = FoodRules.seatSpots({ x = 0, y = 0, floor = 3.5 - cfg.Min }, { 0.3, 0.3 }, counter, taken, cfg, 3.5)
	eq(#spots, 2)
	for _, at in spots do
		truthy(at.x ^ 2 + at.y ^ 2 >= 0.8 ^ 2, "clear of the tablet")
		eq(at.z, 3.5)
	end
	local many = {}
	for i = 1, 40 do
		many[i] = 0.4
	end
	local some = FoodRules.seatSpots({ x = 0, y = 0, floor = 3.5 - cfg.Min }, many, counter, taken, cfg, 3.5)
	local n = 0
	for _ in some do
		n += 1
	end
	truthy(n > 0 and n < 40, "the counter holds some, the rest have no spot (" .. n .. ")")
	eq(some[40], nil, "the last has none")
end)

test("seatSpots: a top found where no piece fits is no top, so the glass goes to the hand; a given top keeps what fits", function()
	local cfg = Kit.Food.Table.SeatTop
	-- a ledge two studs long and one deep at a low table's height, two studs off: found first, too shallow for a 0.6
	-- footprint, room for a 0.3 one at its middle
	local h = modules.Plan.LOUNGE_TABLE_H
	local pot = world({ { 2, -0.5, 4, 0.5, h } })
	local spots, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0 }, { 0.6, 0.6 }, pot, {}, cfg)
	eq(top, nil, "no top")
	eq(next(spots), nil, "no spots")
	-- the same ledge given as the top (a tablet's foot): it stays the top, with nothing on it
	spots, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0 }, { 0.6 }, pot, {}, cfg, h)
	eq(top, h, "a given top stays")
	eq(spots[1], nil)
	-- one piece fits, the other not: the top stays, the one laid
	spots, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0 }, { 0.3, 2 }, pot, {}, cfg)
	eq(top, h, "a top with a piece on it")
	truthy(spots[1] ~= nil and spots[2] == nil, "the small piece laid, the big one not")
end)

-- the wind-portal loungers (Plan's): the first lounger of the first row at (sx, sy), its side tables each side of the
-- next loungers as tops, the nearest of them its own, the floor at 0
local function loungerRow()
	local plan = modules.Plan
	local row, half, h = plan.LOUNGER_ROWS[1], plan.LOUNGER_TABLE_HALF, plan.LOUNGE_TABLE_H
	local sx, sy = plan.LOUNGER_X[1], (row[1] + row[2]) / 2
	local tops = {}
	for i, tx in plan.LOUNGER_TABLE_X do
		tops[i] = { tx - half, sy - half, tx + half, sy + half, h }
	end
	local own = tops[1]
	for _, t in tops do
		if math.abs((t[1] + t[3]) / 2 - sx) < math.abs((own[1] + own[3]) / 2 - sx) then
			own = t
		end
	end
	return sx, sy, tops, own, h
end

-- whether a piece of radius r at spot lies wholly on the top t
local function wholly(at, r: number, t): boolean
	return at.x - r >= t[1] and at.x + r <= t[3] and at.y - r >= t[2] and at.y + r <= t[4]
end

test("seatSpots: a wind-portal lounger lays on its own side table, never on the next one along", function()
	local cfg = Kit.Food.Table.SeatTop
	local sx, sy, tops, own, h = loungerRow()
	-- more pieces than one side table holds
	local radii = {}
	for i = 1, 20 do
		radii[i] = 0.3
	end
	local spots, top = FoodRules.seatSpots({ x = sx, y = sy, floor = 0, lx = 1, ly = 0 }, radii, world(tops), {}, cfg)
	eq(top, h, "the side table's top")
	local laid = 0
	for i, at in spots do
		laid += 1
		truthy(
			at.x - radii[i] >= own[1]
				and at.x + radii[i] <= own[3]
				and at.y - radii[i] >= own[2]
				and at.y + radii[i] <= own[4],
			"piece " .. i .. " wholly on the lounger's own side table (at x " .. at.x .. ")"
		)
	end
	truthy(laid > 0 and laid < #radii, "the side table holds some, the rest have no spot (" .. laid .. ")")
end)

test("seatSpots: a lounger's plates get its own side table round the umbrella's pole, with drinks", function()
	local cfg, plan, D, V = Kit.Food.Table.SeatTop, modules.Plan, Kit.Detail, Kit.Food.Models
	local sx, sy, tops, own = loungerRow()
	-- the umbrella in the first gap stands through the own side table's middle: its pole hides from the seat what is
	-- behind it (SeatServe's casts are in sight of the seat), and nothing else stands on the table
	local px = (plan.LOUNGER_X[D.UMBRELLA_GAPS[1]] + plan.LOUNGER_X[D.UMBRELLA_GAPS[1] + 1]) / 2
	local p = D.UMBRELLA_POLE / 2
	truthy(px > own[1] and px < own[3], "the pole stands through the own side table")
	local function hidden(x: number, y: number): boolean
		-- the seat-to-point segment against the pole's square (slab clipping)
		local t0, t1 = 0, 1
		for _, axis in { { sx, x - sx, px - p, px + p }, { sy, y - sy, sy - p, sy + p } } do
			local o, dir, lo, hi = axis[1], axis[2], axis[3], axis[4]
			if dir == 0 then
				if o < lo or o > hi then
					return false
				end
			else
				local a, b = (lo - o) / dir, (hi - o) / dir
				t0, t1 = math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
			end
		end
		return t0 <= t1
	end
	local top = world(tops)
	local function cast(x: number, y: number): number?
		return if hidden(x, y) then nil else top(x, y)
	end
	-- FoodModels.footprint's radii for a soju bottle, its glass and a plate (japchae's)
	local shot = V.Shot
	local bottle, glass = V.Soju.R, math.max(shot.R * (1 + shot.FootR), shot.R + shot.LipR)
	local plate = V.Plate.R + V.Plate.BeadT
	local orders = { { bottle, glass, plate }, { bottle, glass, plate, bottle, glass, plate } }
	for n, radii in orders do
		local spots = FoodRules.seatSpots({ x = sx, y = sy, floor = 0, lx = 1, ly = 0 }, radii, cast, {}, cfg)
		for i, r in radii do
			local at = spots[i]
			truthy(at ~= nil, "order " .. n .. ": piece " .. i .. " (radius " .. r .. ") has a spot")
			truthy(wholly(at, r, own), "order " .. n .. ": piece " .. i .. " wholly on the own side table")
			for j = 1, i - 1 do
				local o = spots[j]
				local apart = (at.x - o.x) ^ 2 + (at.y - o.y) ^ 2 >= (r + radii[j]) ^ 2
				truthy(apart, "pieces " .. j .. " and " .. i .. " apart")
			end
		end
	end
end)

test("seatSpots and SeatTop: a foot rail is no top, a counter, a table and a low lounge table are", function()
	local cfg, plan = Kit.Food.Table.SeatTop, modules.Plan
	local rail = world({ { 1, -3, 1.5, 3, plan.FOOTREST_Z } })
	local _, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0 }, { 0.3 }, rail, {}, cfg)
	eq(top, nil, "the bar's foot rail at FOOTREST_Z")
	for _, h in { plan.LOUNGE_TABLE_H, plan.SOBAN_Z, plan.TABLE_TOP_Z + plan.TABLE_TOP_T, plan.COUNTER_Z } do
		local spots
		spots, top = FoodRules.seatSpots({ x = 0, y = 0, floor = 0 }, { 0.3 }, world({ { 2, -3, 5, 3, h } }), {}, cfg)
		eq(top, h, "a top at " .. h)
		truthy(spots[1] ~= nil, "a piece on the top at " .. h)
	end
end)

test("SeatTop's start height: Clear over the highest top a diner eats at (Plan's table heights), from the floor", function()
	local cfg, plan = Kit.Food.Table.SeatTop, modules.Plan
	local highest = math.max(plan.COUNTER_Z, plan.TABLE_TOP_Z + plan.TABLE_TOP_T, plan.LOUNGE_TABLE_H, plan.SOBAN_Z)
	eq(highest, plan.COUNTER_Z, "a bar counter is the highest top")
	eq(cfg.Over, highest + cfg.Clear, "the casts start Clear over it")
	truthy(cfg.Clear > cfg.Tol, "clear of a top by more than the flatness tolerance")
end)

test("tabletKey with a reach: its own tablet within reach, else the nearest of its place within reach, else nil", function()
	local places = {
		Cart_1 = { place = "Cart", tablet = true, d = 8 },
		Cart_Garden = { place = "Cart", tablet = false, d = 0 },
		Cart_2 = { place = "Cart", tablet = true, d = 5 },
		Cart_0 = { place = "Cart", tablet = true, d = 5 },
		Eclipse_1 = { place = "Eclipse", tablet = true, d = 146 },
		GlassBar_1 = { place = "GlassBar", tablet = true },
	}
	eq(FoodRules.tabletKey("Cart_1", places, 12), "Cart_1", "its own within reach")
	eq(FoodRules.tabletKey("Cart_1", places, 6), "Cart_0", "its own past reach: the nearest, the first by name of two")
	eq(FoodRules.tabletKey("Cart_Garden", places, 12), "Cart_0", "the nearest, not the first by name with no reach")
	eq(FoodRules.tabletKey("Cart_Garden", places, 4), nil, "none within reach")
	eq(FoodRules.tabletKey("Eclipse_1", places, 12), nil, "the service bar's tablet 146 studs off is none")
	eq(FoodRules.tabletKey("Eclipse_1", places), "Eclipse_1", "no reach: no limit")
	eq(FoodRules.tabletKey("GlassBar_1", places, 12), nil, "no distance known: none")
end)

test("Tables.tabletKeyOf from a seat: its anchor's distance against the reach", function()
	local P = {}
	P.__index = P
	local function at(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, P)
	end
	P.__sub = function(a, b)
		return { Magnitude = math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2) }
	end
	Tables.configure(T, GRILL, NAMES, MENU)
	Tables.reset()
	eq(show(Tables.setPlaces({
		{ key = "Cart_1", place = "Cart", anchor = { WorldPosition = at(0, 0, 0) }, seats = { {} }, tablet = true },
		{ key = "Cart_Garden", place = "Cart", anchor = { WorldPosition = at(0, 0, 0) }, seats = { {} }, tablet = false },
	})), "", "nothing refused")
	local reach = Kit.Food.Table.SeatTop.Reach
	eq(Tables.tabletKeyOf("Cart_Garden", at(reach - 1, 0, 0), reach), "Cart_1", "within reach")
	eq(Tables.tabletKeyOf("Cart_Garden", at(reach + 1, 0, 0), reach), nil, "past reach")
	eq(Tables.tabletKeyOf("Cart_Garden"), "Cart_1", "no seat given: no limit")
	Tables.reset()
end)

test("Kit: the gift, check and tablet words are capitals with no middle dot; the remotes are distinct; the card's text fits", function()
	local K = Kit.Food.Menu
	for name, value in K do
		if type(value) == "string" and (string.find(name, "^Gift") or string.find(name, "^Check") or string.find(name, "^Tablet")
			or name == "SendText" or name == "TableFormat" or name == "SeatedFormat") and not string.find(name, "^Remote") and name ~= "TabletNoteState" then
			local words = string.gsub(value, "%%%a", "") -- a format's placeholders are not words
			truthy(words == string.upper(words), name .. " is not in capitals")
			truthy(not string.find(value, "\u{B7}"), name .. " has a middle dot")
		end
	end
	local seen = {}
	for name, value in K do
		if string.find(name, "^Remote") then
			truthy(not seen[value], "remote " .. value .. " twice")
			seen[value] = true
		end
	end
	truthy(K.GiftGap > 0 and K.GiftMaxTargets > 0, "the gift limits")
	local cardWords = Kit.Food.Models.GiftCard.From
	truthy(type(cardWords) == "string" and cardWords ~= "", "the card's FROM row has words")
	truthy(cardWords == string.upper(cardWords), "the card's words are capitals")
	local card = Kit.Food.Models.GiftCard
	truthy(card.KitchenFrom == string.upper(card.KitchenFrom) and card.KitchenFrom ~= cardWords, "the kitchen card's heading")
	truthy(type(card.KitchenKey) == "string" and card.KitchenKey ~= "giftFrom", "the kitchen card's payload field is not a gift's")
	-- every state has a word, but the step state, whose word is the order's step's (Step<step>)
	for _, state in string.split(K.States, ",") do
		truthy(type(K["State" .. state]) == "string" or state == K.StepState, "no word for " .. state)
	end
	for _, step in string.split(K.Steps, ",") do
		truthy(type(K["Step" .. step]) == "string", "no word for step " .. step)
	end
	truthy(table.find(string.split(K.States, ","), K.TabletNoteState), "the tablet's note state is a state")
end)

test("Kit.Food.Detail: Cut and Class are Grill's names; the near test's values; a slab per cut, a simple recipe per sized piece", function()
	local D = Kit.Food.Detail
	eq(D.Attr.Cut, Grill.ATTR.Cut, "Cut")
	eq(D.Attr.Class, Grill.ATTR.Class, "Class")
	eq(D.Attr.FoodKind, Kit.Food.Eat.KindAttribute, "FoodKind")
	eq(D.Attr.Pieces, Kit.Food.Table.PiecesAttribute, "Pieces")
	eq(D.Radius, 50, "the user's DetailRadius")
	truthy(D.Hysteresis > 0 and D.ScanSeconds > 0, "hysteresis and the scan's beat")
	-- the thin cut: two 0.014 crusts and a 0.008 band (Kit.Food.Models.Cuts.thin)
	truthy(math.abs(D.SlabT.thin - 0.036) < 1e-9, "the thin slab is the cut's own 0.036")
	for name in Kit.Food.Models.Cuts do
		truthy(D.SlabT[name] and D.SlabT[name] > 0, "no slab for the " .. name .. " cut")
	end
	for _, recipe in { "Plate", "Banchan", "SojuGlass", "BeerGlass", "SojuBottle", "StewPot" } do
		local s = D.Simple[recipe]
		truthy(s and s.R > 0 and s.H > 0 and s.Finish, recipe .. "'s simple size and finish")
	end
	truthy(D.Simple.MeatPlate.T > 0 and D.Simple.MeatPlate.Finish, "the meat plate's simple slab")
	local seen = {}
	for _, name in D.Attr do
		truthy(not seen[name], "attribute " .. name .. " twice")
		seen[name] = true
	end
end)

test("Kit.Food.Eat: sips are counted by recipe, SojuGlass and BeerGlass", function()
	truthy(Kit.Food.Eat.Sips.SojuGlass and Kit.Food.Eat.Sips.BeerGlass, "the glasses' sips")
end)

-- ---------------------------------------------------------------- moving a place (brief 22 item 38)
-- the tests' own Kit.Food.Table for a move: drinks personal, every other class the table's
local MOVE_T = {
	KitchenClass = T.KitchenClass,
	PersonalClasses = { Drink = true },
	CutKind = { Thin = "thin", Thick = "thick" },
	PlatePieces = 4,
}

test("shared: only when Setting says so and no other player's place is still held at the old table", function()
	eq(FoodRules.shared({ oldEmpty = true, newOccupied = false, shared = true }, false), true)
	eq(FoodRules.shared({ oldEmpty = true, newOccupied = false, shared = true }, true), false, "an away diner's place")
	eq(FoodRules.shared({ oldEmpty = true, newOccupied = true, shared = false }, false), false, "others sit at the new one")
	eq(FoodRules.shared({ oldEmpty = false, newOccupied = false, shared = false }, false), false, "others still sit")
	eq(FoodRules.shared(nil, false), false)
end)

test("personal: the mover's own drinks only; another's drink, their own meat and an unowned drink stay", function()
	local A = Kit.Food.Detail.Attr
	local function entry(item, owner)
		return { [A.FoodItem] = item, [A.Owner] = owner }
	end
	eq(FoodRules.personal(entry("Soju", 7), 7, ITEMS, MOVE_T, A), true, "their soju")
	eq(FoodRules.personal(entry("Soju", 8), 7, ITEMS, MOVE_T, A), false, "another player's soju")
	eq(FoodRules.personal(entry("Soju", nil), 7, ITEMS, MOVE_T, A), false, "a party's or a gift's soju")
	eq(FoodRules.personal(entry("Brisket", 7), 7, ITEMS, MOVE_T, A), false, "their meat is the table's")
	eq(FoodRules.personal(entry("Jjigae", 7), 7, ITEMS, MOVE_T, A), false, "their stew is the table's")
	eq(FoodRules.personal(entry("Nope", 7), 7, ITEMS, MOVE_T, A), false, "no such item")
end)

test("ticketMove: keep the whole drink round where the tower can be served", function()
	local tower = assert(MenuData.find(MenuData.items, Kit.Bars.Tower.Item))
	local basket = { [tower.key] = 1, Soju = 2 }
	local player = {}
	local config = Kit.Food.Table
	local round = {
		owner = player,
		isPlayer = true,
		items = FoodRules.classes(basket, MenuData.items, config),
		payload = { basket = basket },
	}
	local grill = Kit.Food.Menu.DefaultPlace
	eq(FoodRules.ticketMove(round, player, false, config, tower, grill), nil, "mixed round stays")
	eq(FoodRules.ticketMove(round, player, true, config, tower, grill), nil, "shared move respects service")
	eq(FoodRules.ticketMove(round, player, false, config, tower, tower.places[1]), "all", "compatible booth")
	eq(basket.Soju, 2, "other drinks preserved")
	eq(basket[tower.key], 1, "tower preserved")
	basket[tower.key] = nil
	round.items = FoodRules.classes(basket, MenuData.items, config)
	eq(FoodRules.ticketMove(round, player, false, config, tower, grill), "all", "ordinary drinks follow")
end)

test("ticketMove: the mover's drinks whole or split off; on shared every player's and gift's ticket; never a party's", function()
	local me, other = "me", "other"
	local function ticket(owner, items, isPlayer)
		return { owner = owner, items = items, isPlayer = if isPlayer == nil then true else isPlayer }
	end
	local how, classes = FoodRules.ticketMove(ticket(me, { Drink = 2 }), me, false, MOVE_T)
	eq(how, "all", "drinks only: the whole ticket")
	eq(classes, nil)
	how, classes = FoodRules.ticketMove(ticket(me, { Drink = 2, Banchan = 1 }), me, false, MOVE_T)
	eq(how, "split", "drinks and banchan: the drinks split off")
	eq(show(classes :: any), "Drink=2")
	eq(FoodRules.ticketMove(ticket(me, { MeatSet = 1, Stew = 1 }), me, false, MOVE_T), nil, "their food stays")
	eq(FoodRules.ticketMove(ticket(other, { Drink = 1 }), me, false, MOVE_T), nil, "another's drink stays")
	eq(FoodRules.ticketMove(ticket(other, { MeatSet = 1 }), me, true, MOVE_T), "all", "shared: the table's orders")
	eq(FoodRules.ticketMove(ticket("Gift:1:1", { Plate = 1 }), me, true, MOVE_T), "all", "shared: a gift too")
	eq(FoodRules.ticketMove(ticket({}, { Drink = 1 }, false), me, true, MOVE_T), nil, "an NPC party's never")
end)

test("footprintOf: a meat plate by its cut and a full plate, anything else by its recipe", function()
	local A = Kit.Food.Detail.Attr
	local kind, cut, n = FoodRules.footprintOf({ [A.Recipe] = "MeatPlate", [A.Class] = "Thick", [A.Pieces] = 1 }, MOVE_T,
		A)
	eq(kind, "MeatPlate")
	eq(cut, "thick")
	eq(n, 4, "the plate is built for PlatePieces, whatever is left")
	kind, cut, n = FoodRules.footprintOf({ [A.Recipe] = "SojuGlass", [A.Fill] = 1 }, MOVE_T, A)
	eq(kind, "SojuGlass")
	eq(cut, nil)
	eq(n, nil)	-- what the hand laid (brief 37): a side's grill Class is no cut, so it goes by its recipe like the rest
	kind, cut, n = FoodRules.footprintOf({ [A.Recipe] = "Side", [A.Class] = "Garlic" }, MOVE_T, A)
	eq(kind, "Side")
	eq(cut, nil)
	eq(n, nil)
end)

test("Grill.adopt: the old grill's pieces fit the new one up to its cap, cooking on; the rest are refused", function()
	-- the real grill values (v2's record reads its classes, flare and dirt values as pieces come and go) with the
	-- test's own capacities
	local cfg = table.clone(Kit.Food.Grill)
	cfg.Capacity = { Small = 3, Large = 6 }
	local from, to = Grill.new("Large", cfg), Grill.new("Small", cfg)
	Grill.place(to, "Brisket", "Thin", 0)
	for i = 1, 3 do
		Grill.place(from, "Galbi", "Thick", i)
	end
	local moved, over = {}, {}
	for _, id in { 1, 2, 3 } do
		local piece = Grill.take(from, id, 20) :: any
		local adopted, why = Grill.adopt(to, piece, 20)
		if adopted then
			table.insert(moved, adopted)
		else
			eq(why, "full")
			table.insert(over, piece)
		end
	end
	eq(#from.pieces, 0, "the old grill is empty")
	eq(#moved, 2, "the small grill had room for two more")
	eq(#over, 1, "the third goes to the plate")
	eq(over[1].frozen, true, "a refused piece stays taken")
	local p = moved[1]
	eq(p.id, 2, "the new grill's next id")
	eq(p.secs, 19, "its seconds as taken: on from 1, off at 20")
	eq(p.frozen, false, "it cooks on")
	eq(Grill.seconds(p, 25), 24, "from where it was, cooking from the move")
	eq(#to.pieces, 3)
end)

test("Kit: PersonalClasses are kitchen classes, and Owner is an entry attribute", function()
	for class in Kit.Food.Table.PersonalClasses do
		truthy(Kit.Food.Kitchen.Classes[class], class .. " is no kitchen class")
	end
	eq(Kit.Food.Detail.Attr.Owner, "Owner")
end)

-- the reasons that never reach the player's toast (MenuServer's onRefused): the menu's own checks of its item list
-- (MenuData's BadItem, DuplicateKey, BadTabs), the published orders' check (BadOrders) and the gift's refusals, which go
-- back on GiftResult for the panel's GiftWord<Reason> (NotAGift, NoRule)
local NOT_TOLD = { BadItem = true, DuplicateKey = true, BadTabs = true, BadOrders = true, NotAGift = true, NoRule = true }
test("Kit: Menu.Notice has words for every reason an order, a check or a move can tell the player", function()
	local words = Kit.Food.Menu.Notice
	truthy(words[FoodNotice.FALLBACK], "the fallback " .. FoodNotice.FALLBACK .. " has words")
	for _, reasons in { MenuData.Reason, MenuRules.Reason, FoodNotice.REASON } do
		for _, reason in reasons do
			if NOT_TOLD[reason] == nil then
				eq(type(words[reason]), "string", reason .. "'s words")
				eq(string.upper(words[reason]), words[reason], reason .. "'s words in upper case")
			end
		end
	end
end)

test("FoodNotice.forHand: an empty glass or bottle is told, every other hand refusal is not", function()
	eq(FoodNotice.forHand(EatNames.WHY.emptyGlass), FoodNotice.REASON.EmptyGlass, "emptyGlass")
	eq(FoodNotice.forHand(EatNames.WHY.emptyBottle), FoodNotice.REASON.EmptyBottle, "emptyBottle")
	for name, why in EatNames.WHY do
		if why ~= EatNames.WHY.emptyGlass and why ~= EatNames.WHY.emptyBottle then
			eq(FoodNotice.forHand(why), nil, "WHY." .. name)
		end
	end
	for name, why in Hand.REASON do
		eq(FoodNotice.forHand(why), nil, "Hand.REASON." .. name)
	end
end)

test("FoodNotice: an empty glass or bottle shows Kit's EMPTY hint, quiet for NoticeGap", function()
	local words = Kit.Food.Menu.Notice
	local hint = words[FoodNotice.REASON.EmptyGlass]
	eq(type(hint), "string", "EmptyGlass's words")
	eq(words[FoodNotice.REASON.EmptyBottle], hint, "EmptyBottle's words are EmptyGlass's")
	truthy(string.find(hint, "EMPTY", 1, true) == 1, "the words start EMPTY")
	eq(string.find(hint, "\u{00B7}", 1, true), nil, "no middle dot")
	local now, sent = 0, {}
	local notice = FoodNotice.new({
		words = words,
		gap = Kit.Food.Menu.NoticeGap,
		now = function()
			return now
		end,
		send = function(_player, w)
			table.insert(sent, w)
			return true
		end,
		say = function() end,
	})
	local player = {}
	for _, why in { EatNames.WHY.emptyGlass, EatNames.WHY.emptyBottle } do
		local told = FoodNotice.forHand(why)
		truthy(told ~= nil, why .. " is told")
		eq(notice.tell(player, told :: string), true, why .. " shows")
		eq(notice.tell(player, told :: string), false, why .. " again at once is quiet")
	end
	eq(#sent, 2, "one toast each")
	eq(sent[1], hint, "the glass's toast")
	eq(sent[2], hint, "the bottle's toast")
	now += Kit.Food.Menu.NoticeGap
	eq(notice.tell(player, FoodNotice.REASON.EmptyGlass), true, "after the gap it shows again")
end)

test("FoodGrill.takerSeat: an NPC's take goes only to an occupied seat with a plate; none, no take", function()
	local a, b, c = { n = "a" }, { n = "b" }, { n = "c" }
	-- b is a placeless diner on another diner's held place: no plate
	local plated = { [a] = true, [c] = true }
	local function hasPlate(seat): boolean
		return plated[seat] == true
	end
	local asked = {}
	-- the pick is handed how many seats qualify and answers an index into them
	local function pickLast(n: number): number
		table.insert(asked, n)
		return n
	end
	eq(FoodGrill.takerSeat({ a, b, c }, hasPlate, pickLast), c, "the last of a and c")
	eq(asked[1], 2, "picked among two")
	local function pickFirst(_n: number): number
		return 1
	end
	eq(FoodGrill.takerSeat({ b, a }, hasPlate, pickFirst), a, "b is skipped")
	eq(FoodGrill.takerSeat({ b }, hasPlate, pickFirst), nil, "only b: no take")
	eq(FoodGrill.takerSeat({}, hasPlate, pickFirst), nil, "nobody seated: no take")
end)

-- F1-47: a gap of 0 lets every message through, so each act on Remotes.Hand (and Remotes.Tablet) has one above 0;
-- PourEnd's is one fill tick, below PourBegin's, so only a second pour begun and ended inside one tick meets it.
-- X15-01: a Tool's equip flips are applied at most once per Kit.Food.Tools.Gaps.Equip, above 0 too
test("every hand act, the Tablet and a Tool's equip flip have a rate gap above 0 (F1-47, X15-01)", function()
	local gaps = Kit.Food.Hand.Gaps
	for _, act in Hand.ACT do
		local gap = gaps[act]
		eq(type(gap), "number", act .. "'s gap")
		truthy(gap > 0, act .. "'s gap is above 0")
	end
	truthy(gaps[Hand.REMOTE.Tablet] > 0, "the Tablet's gap is above 0")
	eq(gaps.PourEnd, Kit.Food.Pour.Tick, "PourEnd's gap is one fill tick")
	truthy(gaps.PourEnd < gaps.PourBegin, "PourEnd's gap is below PourBegin's")
	eq(Kit.Food.Eat.Gaps.pourEnd, gaps.PourEnd, "EatDrinks' pourEnd gap is the hand's")
	truthy(Kit.Food.Tools.Gaps.Equip > 0, "a Tool's equip flip gap is above 0")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("food tests failed: " .. table.concat(failed, "; "))
end
