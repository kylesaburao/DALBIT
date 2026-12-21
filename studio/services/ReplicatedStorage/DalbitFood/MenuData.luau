--!strict
-- The menu's data (phase 6b1, decisions 3, 30 to 33, 36, 38 and 66 to 67; 6c-design 11 and 31; Kit.Food.Menu): pure Luau on
-- plain values, shared by the server (ServerScriptService.DalbitFood.Menu publishes the items; MenuRules holds a client's
-- order to them) and the MENU panel (ReplicatedStorage.DalbitFood.MenuPanel), and driven by the offline tests
-- (studio/services/ReplicatedStorage/DalbitFood/tests/menu.luau). No game access, no requires.
-- An item has:
--   key       its name in a basket and in a ticket
--   name      the romanized name, in capitals
--   english   the English line under it, in capitals
--   category  the tab it belongs to, one of Kit.Food.Menu.Categories
--   class     the kitchen class, one of Kit.Food.Menu.Classes (Kit.Food.Table.KitchenClass maps it to the kitchen's
--             Drink, Banchan, Plate, Stew or MeatSet; MeatThin, MeatThick and Set are a MeatSet whose grill class
--             (Kit.Food.Table.GrillClass) and cut (Kit.Food.Table.CutKind) follow from the class)
--   places    where it may be ordered, a list of Kit.Food.Menu.Places (the tablets' Place values; 6b1 serves Grill and
--             Trench, 6b2 the rest). Who makes it there: the place's bar where the place has one
--             (Kit.Food.Menu.BarPlaces) and the item's class is a bar's (Kit.Food.Menu.BarClasses, the drinks), else the
--             kitchen (MenuData.barMakes; the Kitchen's lanes follow the same values)
--   glyph     the name of its vector shape in the panel (one of MenuData.glyphs)
--   step      the kitchen step the panel names while its order is in Kit.Food.Menu.StepState (one of Kit.Food.Menu.Steps,
--             brief 22 item 31): Pouring for a drink; Preparing for raw cuts and sets (grilled at the table), desserts and
--             the banchan refill; Cooking for hot plates and stews. `item` sets it from the class (STEP); an item may name
--             its own in `extra`
--   Optional:
--   meat      "Beef" or "Pork", the tone ramp of a MeatThin or MeatThick item's cut (Kit.Food.Models.Tones)
--   also      other categories that list it as well as `category` (a list of Kit.Food.Menu.Categories)
--   refill    true on the one item that is the banchan refill job (REFILL BANCHAN: free, class Banchan), not new dishes;
--             the menu has no prices, and nothing charges for any item (the check shows 0 WON, decision 41)
--   tag       a small chip on its row, in capitals (the UNBROKEN wordmark on the K-pop items, decision 66)
--   grill     a grill side's Grill v2 class (one of MenuData.GRILL_SIDE; brief 22 item 43, brief 31 6b3-C): the item is
--             a side for the table grill, not meat. Its class stays a MenuData class the kitchen knows (Set: prepared raw
--             on the line, like a cut), and what it lays is its side dish (Kit.Food.Table.SideRecipe[grill])
--   unlock    the name of a player attribute; the item is shown and may be ordered only while that attribute is true on
--             the player. A tab can carry one too (MenuData.tabs): it is shown only while its attribute is true. The
--             panel reads the attribute on the local player (MenuData.visible, MenuData.tabShown); MenuRules.basket
--             reads it again on the server (rules.unlocked) and refuses a locked item whatever the client sent.
-- The vocabulary is read from `V`, Kit.Food.Menu's values by name (a table on the server, an attribute reader on a
-- client).
-- A basket: { [itemKey] = count }, a count a whole number of one or more.
-- Open items (brief 22 item 30): `open` is { player, table, seated }, the items the player and the whole table have open
-- (ordered and not yet delivered) and the diners seated at the table now, as the server counts them and sends them with
-- the Orders remote. MenuData.full and held hold an order to Kit.Food.Menu's MaxOpenPerPlayer and MaxOpenPerDiner on the
-- server (MenuRules.basket) and in the panel alike.
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuData. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuData.luau in the project folder.
local MenuData = {}

export type Item = {
	key: string,
	name: string,
	english: string,
	category: string,
	class: string,
	places: { string },
	glyph: string,
	step: string,
	meat: string?,
	also: { string }?,
	tag: string?,
	refill: boolean?,
	unlock: string?,
	grill: string?,
}
export type Basket = { [string]: number }
export type Open = { player: number, table: number, seated: number }
-- reads a player attribute by name (nil when unset): `function(name) return player:GetAttribute(name) end`
export type Attribute = (name: string) -> any

-- The grill sides' Grill v2 classes (an item's `grill`): the class entries themselves are Kit.Food.Grill's, added by
-- 6b3-C's Grill v2. Every piece cooks through as one, with no flip (brief 74 item 34).
MenuData.GRILL_SIDE = table.freeze({
	Garlic = "Garlic",
	Mushroom = "Mushroom",
})
local GRILL_SIDE = MenuData.GRILL_SIDE
local SIDES = {}
for _, side in GRILL_SIDE do
	SIDES[side] = true
end

-- why a basket or an item is refused
MenuData.Reason = {
	NotATable = "NotATable", -- not a table
	UnknownItem = "UnknownItem", -- a key that is no item's (or not a string)
	BadCount = "BadCount", -- a count that is not a whole number of one or more
	BadItem = "BadItem", -- an item whose fields are missing, the wrong type or off the vocabulary
	DuplicateKey = "DuplicateKey", -- two items with one key
	BadTabs = "BadTabs", -- a tab that is no category, or whose unlock is not an attribute name
	PlayerFull = "PlayerFull", -- the player's open items would pass MaxOpenPerPlayer (Kit.Food.Menu.HeldWordPlayerFull)
	TableFull = "TableFull", -- the table's open items would pass MaxOpenPerDiner times its seated diners (HeldWordTableFull)
}
local Reason = MenuData.Reason

-- The shapes the panel draws a row's glyph from (decision 67): one per category, and the soju bottle, the coupe (the
-- champagne tower), the lightstick, the ttukbaegi pot (the stews) and the crescent (Moonlight's signatures).
MenuData.glyphs = { "grate", "board", "plate", "glass", "scoop", "crescent", "bottle", "coupe", "lightstick", "pot" }

-- The player attribute the UMBRA FOUND badge sets (6c-design 30): AFTER DARK's tab and drinks wait for it.
local UMBRA_FOUND = "Profile_UmbraFound"

-- The tabs that are gated: a tab's name (one of Kit.Food.Menu.Categories) to { unlock = the player attribute that
-- shows it }. Every other tab is always shown (a tab with nothing to list at the table's place is left out by the panel).
MenuData.tabs = {
	["AFTER DARK"] = { unlock = UMBRA_FOUND }, -- 6c-design 31: UMBRA's secret list, once the badge is held
} :: { [string]: { unlock: string } }

-- Where an item may be ordered (decision 30). The grill tables and the communal trench get everything that belongs to no
-- other venue; the bars, the lounges and the cart get drinks, cooked plates, stews and desserts and no raw meat; ECLIPSE
-- gets drinks only; the jeongja gets tea, drinks and desserts. An item named for one venue (UMBRA's, the champagne
-- tower, the tea set) is served there only.
local TABLE = { "Grill", "Trench" }
local DRINK = { "Grill", "Trench", "GlassBar", "Umbra", "Eclipse", "Cart", "Jeongja" }
local COOKED = { "Grill", "Trench", "GlassBar", "Umbra", "Cart" }
local SWEET = { "Grill", "Trench", "GlassBar", "Umbra", "Cart", "Jeongja" }
local UMBRA = { "Umbra" }
local ECLIPSE = { "Eclipse" }
local JEONGJA = { "Jeongja" }

-- an item's kitchen step by its class (the user, brief 22 item 31): drinks are poured; raw cuts and sets are prepared for
-- the table's grill, as are desserts and the banchan; hot plates and stews are cooked
local STEP = {
	Drink = "Pouring",
	Banchan = "Preparing",
	MeatThin = "Preparing",
	MeatThick = "Preparing",
	Set = "Preparing",
	Dessert = "Preparing",
	Plate = "Cooking",
	Stew = "Cooking",
}

-- one item (makeItem), its step its class's (STEP); `extra` adds the optional fields (meat, also, tag, unlock) or names its own step
local function makeItem(
	key: string,
	name: string,
	english: string,
	category: string,
	class: string,
	places: { string },
	glyph: string,
	extra: { [string]: any }?
): Item
	local it = {
		key = key,
		name = name,
		english = english,
		category = category,
		class = class,
		places = table.clone(places),
		glyph = glyph,
		step = STEP[class],
	}
	if extra ~= nil then
		for field, value in extra do
			it[field] = if type(value) == "table" then table.clone(value) else value
		end
	end
	return it
end
local SIGNATURE = { "SIGNATURE" } -- the house showpieces are listed under SIGNATURE as well as in their own tab
local AFTER_DARK = { "AFTER DARK" }
local GARLIC, MUSHROOM = { grill = GRILL_SIDE.Garlic }, { grill = GRILL_SIDE.Mushroom } -- the grill sides' extra

local TOWER = "ChampagneTower"

-- The booth has a single tower stand. The panel and server enforce the same per-order limit.
function MenuData.itemLimit(key: string, maxPerItem: number): number
	return if key == TOWER then 1 else maxPerItem
end

-- The items, in the order the panel lists each category.
MenuData.items = {
	-- GRILL: raw cuts for the table grill (decision 31)
	makeItem("Samgyeopsal", "SAMGYEOPSAL", "PORK BELLY", "GRILL", "MeatThick", TABLE, "grate", { meat = "Pork" }),
	makeItem("Moksal", "MOKSAL", "PORK NECK", "GRILL", "MeatThick", TABLE, "grate", { meat = "Pork" }),
	makeItem("Hangjeongsal", "HANGJEONGSAL", "PORK JOWL", "GRILL", "MeatThick", TABLE, "grate", { meat = "Pork" }),
	makeItem(
		"Chadolbaegi",
		"CHADOLBAEGI",
		"THIN-SLICED BRISKET",
		"GRILL",
		"MeatThin",
		TABLE,
		"grate",
		{ meat = "Beef" }
	),
	makeItem(
		"HanwooRibeye",
		"HANWOO RIBEYE",
		"KOREAN BEEF RIBEYE",
		"GRILL",
		"MeatThick",
		TABLE,
		"grate",
		{ meat = "Beef" }
	),
	makeItem(
		"HanwooGalbi",
		"HANWOO GALBI",
		"KOREAN BEEF SHORT RIB",
		"GRILL",
		"MeatThick",
		TABLE,
		"grate",
		{ meat = "Beef" }
	),
	makeItem(
		"YangnyeomGalbi",
		"YANGNYEOM GALBI",
		"MARINATED SHORT RIB",
		"GRILL",
		"MeatThick",
		TABLE,
		"grate",
		{ meat = "Beef" }
	),
	makeItem("Bulgogi", "BULGOGI", "SOY-MARINATED BEEF", "GRILL", "MeatThin", TABLE, "grate", { meat = "Beef" }),
	makeItem(
		"BeefTongue",
		"BEEF TONGUE",
		"SLICED THIN FOR THE GRILL",
		"GRILL",
		"MeatThin",
		TABLE,
		"grate",
		{ meat = "Beef" }
	),
	makeItem(
		"MoonriseCut",
		"MOONRISE CUT",
		"SOY-PEAR GLAZED SHORT RIB",
		"GRILL",
		"MeatThick",
		TABLE,
		"crescent",
		{ meat = "Beef", also = SIGNATURE }
	),
	makeItem(
		"HanwooOmakase",
		"HANWOO OMAKASE",
		"CHEF'S FIVE BEEF CUTS",
		"GRILL",
		"Set",
		TABLE,
		"crescent",
		{ meat = "Beef", also = SIGNATURE }
	),
	makeItem(
		"WagyuFlight",
		"CULTIVATED WAGYU FLIGHT",
		"LAB-GROWN A5, 3 GRADES",
		"GRILL",
		"MeatThin",
		TABLE,
		"crescent",
		{ meat = "Beef", also = SIGNATURE }
	),
	-- the grill sides (item 43): a dish of sliced garlic, a plate of 6 king oyster slices
	makeItem("Maneul", "MANEUL", "SLICED GARLIC FOR THE GRILL", "GRILL", "Set", TABLE, "grate", GARLIC),
	makeItem("Saesongi", "SAESONGI", "SIX KING OYSTER SLICES", "GRILL", "Set", TABLE, "grate", MUSHROOM),

	-- SETS: meat for the whole table
	makeItem("MoonlightSet", "MOONLIGHT SET", "PORK AND BEEF TO SHARE", "SETS", "Set", TABLE, "board"),
	makeItem("PorkSet", "PORK SET", "PORK CUTS FOR THE TABLE", "SETS", "Set", TABLE, "board", { meat = "Pork" }),
	makeItem(
		"SixHundredBoard",
		"600 M BOARD",
		"BOARD, CUTS AND SSAM",
		"SETS",
		"Set",
		TABLE,
		"crescent",
		{ also = SIGNATURE }
	),

	-- PLATES: the free banchan refill first, then cooked plates and stews
	makeItem(
		"RefillBanchan",
		"REFILL BANCHAN",
		"MORE SIDES, ON THE HOUSE",
		"PLATES",
		"Banchan",
		TABLE,
		"plate",
		{ refill = true }
	),
	makeItem("DoenjangJjigae", "DOENJANG JJIGAE", "SOYBEAN PASTE STEW", "PLATES", "Stew", COOKED, "pot"),
	makeItem("KimchiJjigae", "KIMCHI JJIGAE", "SPICY KIMCHI STEW", "PLATES", "Stew", COOKED, "pot"),
	makeItem("GyeranJjim", "GYERAN-JJIM", "FLUFFY STEAMED EGG", "PLATES", "Stew", COOKED, "pot"),
	makeItem(
		"MidnightNaengmyeon",
		"MIDNIGHT NAENGMYEON",
		"BUCKWHEAT, ICE BROTH",
		"PLATES",
		"Plate",
		COOKED,
		"crescent",
		{ also = SIGNATURE }
	),
	makeItem("Japchae", "JAPCHAE", "GLASS NOODLES, VEGETABLES", "PLATES", "Plate", COOKED, "plate"),
	makeItem("KimchiFriedRice", "KIMCHI FRIED RICE", "WOK-FRIED RICE, KIMCHI", "PLATES", "Plate", COOKED, "plate"),
	makeItem("HaemulPajeon", "HAEMUL PAJEON", "SEAFOOD SCALLION PANCAKE", "PLATES", "Plate", COOKED, "plate"),
	makeItem("SteamedRice", "STEAMED RICE", "BOWL OF WHITE RICE", "PLATES", "Plate", COOKED, "plate"),

	-- DRINKS: real drinks (decision 35); the bars make them (6c-design 11)
	makeItem("Soju", "SOJU", "ORIGINAL, SERVED ICE COLD", "DRINKS", "Drink", DRINK, "bottle"),
	makeItem("GrapefruitSoju", "GRAPEFRUIT SOJU", "SOJU AND FRESH GRAPEFRUIT", "DRINKS", "Drink", DRINK, "bottle"),
	makeItem("YujaSoju", "YUJA SOJU", "SOJU AND YUJA CITRUS", "DRINKS", "Drink", DRINK, "bottle"),
	makeItem("Beer", "BEER", "COLD DRAFT LAGER", "DRINKS", "Drink", DRINK, "glass"),
	makeItem("Somaek", "SOMAEK", "SOJU STIRRED INTO BEER", "DRINKS", "Drink", DRINK, "glass"),
	makeItem("Makgeolli", "MAKGEOLLI", "MILKY RICE WINE", "DRINKS", "Drink", DRINK, "glass"),
	makeItem("BarleyTea", "BARLEY TEA", "ROASTED BARLEY TEA", "DRINKS", "Drink", DRINK, "glass"),
	makeItem("Eclipse", "ECLIPSE", "BLACK SOJU, VIOLET CITRUS", "DRINKS", "Drink", DRINK, "glass"),
	makeItem("FullMoon", "FULL MOON", "YUJA AND HONEY HIGHBALL", "DRINKS", "Drink", DRINK, "glass"),
	makeItem("Halo", "HALO", "OMIJA AND PEAR, NO ABV", "DRINKS", "Drink", DRINK, "glass"),
	makeItem(
		"Moonwater",
		"MOONWATER",
		"YUJA SODA, BLUE TO VIOLET",
		"DRINKS",
		"Drink",
		DRINK,
		"crescent",
		{ also = SIGNATURE }
	),
	makeItem(
		"UmbraOldFashioned",
		"UMBRA OLD FASHIONED",
		"BOURBON, JUJUBE, SUGAR",
		"DRINKS",
		"Drink",
		UMBRA,
		"glass",
		{ also = AFTER_DARK }
	),
	makeItem(TOWER, "CHAMPAGNE TOWER", "COUPES FOR THE BOOTH", "DRINKS", "Drink", ECLIPSE, "coupe"),

	-- DESSERTS
	makeItem("BlackSesameMoon", "BLACK SESAME MOON", "BLACK SESAME PUDDING", "DESSERTS", "Dessert", SWEET, "scoop"),
	makeItem(
		"CloudlineBingsu",
		"CLOUDLINE BINGSU",
		"SHAVED MILK ICE, INJEOLMI",
		"DESSERTS",
		"Dessert",
		SWEET,
		"crescent",
		{ also = SIGNATURE }
	),
	makeItem("Hotteok", "HOTTEOK", "FILLED SWEET PANCAKE", "DESSERTS", "Dessert", SWEET, "scoop"),
	makeItem(
		"BlackoutChocolate",
		"BLACKOUT CHOCOLATE",
		"MELTING DOME, CARAMEL",
		"DESSERTS",
		"Dessert",
		SWEET,
		"crescent",
		{ also = SIGNATURE }
	),
	makeItem(
		"PineCloudTeaSet",
		"PINE CLOUD TEA SET",
		"PINE-NEEDLE TEA, YAKGWA",
		"DESSERTS",
		"Dessert",
		JEONGJA,
		"scoop"
	),

	-- SIGNATURE: the K-pop items of UNBROKEN (decisions 36, 37 and 66); the house showpieces above are listed here too
	makeItem(
		"StageCornDogs",
		"STAGE CORN DOGS",
		"FIVE MOZZARELLA CORN DOGS",
		"SIGNATURE",
		"Plate",
		COOKED,
		"crescent",
		{ tag = "UNBROKEN" }
	),
	makeItem(
		"LightstickSoda",
		"LIGHTSTICK SODA",
		"GRAPEFRUIT, GLOW STICK",
		"SIGNATURE",
		"Drink",
		DRINK,
		"lightstick",
		{ tag = "UNBROKEN" }
	),

	-- AFTER DARK: UMBRA's secret list (6c-design 11 and 31), shown once the UMBRA FOUND badge is held; the OLD FASHIONED
	-- above is on the regular UMBRA menu and listed here too
	makeItem(
		"OxbloodNegroni",
		"OXBLOOD NEGRONI",
		"GIN, CAMPARI, OMIJA",
		"AFTER DARK",
		"Drink",
		UMBRA,
		"glass",
		{ unlock = UMBRA_FOUND }
	),
	makeItem(
		"WalnutSmoke",
		"WALNUT SMOKE",
		"BOURBON, WALNUT, SMOKE",
		"AFTER DARK",
		"Drink",
		UMBRA,
		"glass",
		{ unlock = UMBRA_FOUND }
	),
	makeItem(
		"Gramophone",
		"GRAMOPHONE",
		"RUM, BLACK SESAME, CREAM",
		"AFTER DARK",
		"Drink",
		UMBRA,
		"glass",
		{ unlock = UMBRA_FOUND }
	),
	makeItem(
		"BlueHour",
		"BLUE HOUR",
		"GIN, YUJA, BUTTERFLY PEA",
		"AFTER DARK",
		"Drink",
		UMBRA,
		"glass",
		{ unlock = UMBRA_FOUND }
	),
} :: { Item }

-- the words of a comma-separated list of the vocabulary (Categories, Classes, Places) as a set, and as a list
local function words(list: string): ({ string }, { [string]: boolean })
	local ordered, set = string.split(list, ","), {}
	for _, word in ordered do
		set[word] = true
	end
	return ordered, set
end

-- The categories of `V` in the panel's order.
function MenuData.categories(V): { string }
	return (words(V.Categories))
end

-- a text on the menu is in capitals and has no middle dot (the house's screen text)
local glyphs = {}
for _, name in MenuData.glyphs do
	glyphs[name] = true
end

local function shown(text: any): boolean
	return type(text) == "string" and text ~= "" and text == string.upper(text) and not string.find(text, "\u{B7}")
end

-- Whether `item` is an item of `V`'s vocabulary, and the reason when not (BadItem).
function MenuData.check(item: any, V: any): (boolean, string?)
	if type(item) ~= "table" then
		return false, Reason.BadItem
	end
	local _, categories = words(V.Categories)
	local _, classes = words(V.Classes)
	local _, places = words(V.Places)
	local _, steps = words(V.Steps)
	local ok = type(item.key) == "string"
		and item.key ~= ""
		and shown(item.name)
		and shown(item.english)
		and categories[item.category] == true
		and classes[item.class] == true
		and type(item.places) == "table"
		and #item.places > 0
		and glyphs[item.glyph] == true
		and steps[item.step] == true
		and (item.meat == nil or (type(item.meat) == "string" and item.meat ~= ""))
		and (item.tag == nil or shown(item.tag))
		and (item.refill == nil or type(item.refill) == "boolean")
		and (item.unlock == nil or (type(item.unlock) == "string" and item.unlock ~= ""))
		and (item.also == nil or type(item.also) == "table")
		and (item.grill == nil or SIDES[item.grill] == true)
	if ok then
		for _, place in item.places do
			ok = ok and places[place] == true
		end
		for _, other in item.also or {} do
			ok = ok and categories[other] == true and other ~= item.category
		end
	end
	return ok, if ok then nil else Reason.BadItem
end

-- Whether `tabs` (MenuData.tabs) names only categories of `V` and gives each an attribute name to wait for; the reason
-- (BadTabs) and the first fault's tab when not.
function MenuData.checkTabs(tabs: any, V: any): (boolean, string?, any?)
	local _, categories = words(V.Categories)
	for name, tab in tabs do
		if categories[name] ~= true or type(tab) ~= "table" or type(tab.unlock) ~= "string" or tab.unlock == "" then
			return false, Reason.BadTabs, name
		end
	end
	return true, nil, nil
end

-- Whether every item of `items` passes check and no two share a key; the reason, and the first fault's key or place in
-- the list, when not.
function MenuData.checkAll(items: { any }, V: any): (boolean, string?, any?)
	local seen = {}
	for i, item in items do
		local ok, reason = MenuData.check(item, V)
		if not ok then
			return false, reason, i
		end
		if seen[item.key] then
			return false, Reason.DuplicateKey, item.key
		end
		seen[item.key] = true
	end
	return true, nil, nil
end

-- The item of `items` with this key, nil when none.
function MenuData.find(items: { Item }, key: any): Item?
	for _, item in items do
		if item.key == key then
			return item
		end
	end
	return nil
end

-- Lists `place` (the sky car bay bar's tablet place, Kit.SkyCar.Bar.Place) among the places of the items V.BayBarItems
-- names (brief 68 item 47: its drinks), once each. The server's menu does it before it checks and publishes the items.
function MenuData.addBayBar(items: { Item }, V: any, place: string)
	local ordered, keys = words(V.BayBarItems)
	for _, key in ordered do
		assert(MenuData.find(items, key) ~= nil, "MenuData.addBayBar: Kit.Food.Menu.BayBarItems names no item " .. key)
	end
	for _, item in items do
		if keys[item.key] and not table.find(item.places, place) then
			table.insert(item.places, place)
		end
	end
end

-- Whether `place`'s bar makes `item` (decisions 19 and 24): the place has a bar (V.BarPlaces) and the item is of a class a
-- bar makes (V.BarClasses, the drinks), or the place's bar makes every item on its menu (V.BarAllPlaces, the cart;
-- answer 19). Everything else ordered there comes from the kitchen.
function MenuData.barMakes(item: Item, place: string?, V: any): boolean
	if place == nil then
		return false
	end
	local _, bars = words(V.BarPlaces)
	local _, all = words(V.BarAllPlaces or "")
	local _, classes = words(V.BarClasses)
	return bars[place] == true and (all[place] == true or classes[item.class] == true)
end

-- The items of `items` listed under `category` (their own, and the ones that name it in `also`) that may be ordered at
-- `place` (any place when nil), in the list's order. Locks are not looked at here (MenuData.visible).
function MenuData.list(items: { Item }, category: string, place: string?): { Item }
	local out = {}
	for _, item in items do
		local listed = item.category == category or (item.also ~= nil and table.find(item.also, category) ~= nil)
		if listed and (place == nil or table.find(item.places, place)) then
			table.insert(out, item)
		end
	end
	return out
end

-- Whether an item or a tab (anything that may carry `unlock`) is open to the player whose attributes `attribute` reads:
-- it has no lock, or the attribute it names is true. With no reader (nil) only the unlocked are open.
function MenuData.unlocked(entry: { unlock: string? }, attribute: Attribute?): boolean
	if entry.unlock == nil then
		return true
	end
	return attribute ~= nil and attribute(entry.unlock) == true
end

-- What the panel lists under `category` at `place` for this player: MenuData.list without the locked items, and
-- nothing at all while the category's tab (MenuData.tabs) is locked.
function MenuData.visible(items: { Item }, category: string, place: string?, attribute: Attribute?): { Item }
	local tab = MenuData.tabs[category]
	if tab ~= nil and not MenuData.unlocked(tab, attribute) then
		return {}
	end
	local out = {}
	for _, item in MenuData.list(items, category, place) do
		if MenuData.unlocked(item, attribute) then
			table.insert(out, item)
		end
	end
	return out
end

-- Whether the panel shows the tab `category` at `place` for this player: something is listed under it (MenuData.visible).
function MenuData.tabShown(items: { Item }, category: string, place: string?, attribute: Attribute?): boolean
	return #MenuData.visible(items, category, place, attribute) > 0
end

-- How many items a basket holds.
function MenuData.total(basket: Basket): number
	local n = 0
	for _, count in basket do
		n += count
	end
	return n
end

-- A basket's lines: how many different items it holds.
function MenuData.lines(basket: Basket): number
	local n = 0
	for _ in basket do
		n += 1
	end
	return n
end

-- `basket` as a new basket when it is one of `items`: a table whose every key is an item's and whose every count is a
-- whole number of one or more (an empty basket passes); otherwise nil and the first reason (NotATable, UnknownItem,
-- BadCount).
function MenuData.basket(items: { Item }, basket: any): (Basket?, string?)
	if type(basket) ~= "table" then
		return nil, Reason.NotATable
	end
	local clean = {}
	for key, count in basket do
		if type(key) ~= "string" or MenuData.find(items, key) == nil then
			return nil, Reason.UnknownItem
		end
		if type(count) ~= "number" or count ~= count or count < 1 or count % 1 ~= 0 then
			return nil, Reason.BadCount
		end
		clean[key] = count
	end
	return clean, nil
end

-- The step an order's line names while it is in V.StepState (brief 22 item 31): the step of its slowest item, the one the
-- kitchen finishes last, by V.Pace (Kit.Food.Menu.Pace, server only: each menu class's rank in the kitchen's finishing
-- order, the cooked lane after the fast lane, then the longer cook, then the longer plating); between items the kitchen
-- finishes together (a dessert and a hot plate are both its Plate), the later step in V.Steps (COOKING over PREPARING over
-- POURING). Nil for an empty basket.
function MenuData.step(items: { Item }, basket: Basket, V: any): string?
	local order = words(V.Steps)
	local best, bestPace, bestAt = nil, -math.huge, 0
	for key in basket do
		local item = MenuData.find(items, key)
		if item then
			local pace, at = V.Pace[item.class], table.find(order, item.step) or 0
			if pace > bestPace or (pace == bestPace and at > bestAt) then
				best, bestPace, bestAt = item.step, pace, at
			end
		end
	end
	return best
end

-- The caps on a table's open items with `seated` diners: the player's (V.MaxOpenPerPlayer) and the table's
-- (V.MaxOpenPerDiner for each diner seated).
function MenuData.caps(seated: number, V: any): (number, number)
	return V.MaxOpenPerPlayer, V.MaxOpenPerDiner * seated
end

-- `open` as sent (the Orders remote's last value), as a clean copy: whole numbers of none or more; nil when it is not.
function MenuData.open(open: any): Open?
	if type(open) ~= "table" then
		return nil
	end
	for _, field in { "player", "table", "seated" } do
		local n = open[field]
		if type(n) ~= "number" or n ~= n or n < 0 or n % 1 ~= 0 then
			return nil
		end
	end
	return { player = open.player, table = open.table, seated = open.seated }
end

-- Why `n` more items do not fit the open-items caps, nil when they do: PlayerFull when the player's open items would pass
-- V.MaxOpenPerPlayer, else TableFull when the table's would pass its cap (MenuData.caps). An item counts from its order
-- until it is delivered, so both free up as trays arrive.
function MenuData.full(n: number, open: Open, V: any): string?
	local mine, all = MenuData.caps(open.seated, V)
	if open.player + n > mine then
		return Reason.PlayerFull
	end
	if open.table + n > all then
		return Reason.TableFull
	end
	return nil
end

-- Why ORDER is held for `basket`, nil when it may go: MenuData.full for the basket's items, or for one item while the
-- basket is empty (nothing more can be added: ORDER says why).
function MenuData.held(basket: Basket, open: Open, V: any): string?
	return MenuData.full(math.max(MenuData.total(basket), 1), open, V)
end

-- The panel's unsent basket, kept for the sitting (brief 22 item 35): `basket` is the one the panel fills, `key` the
-- table it was filled at. Closing the panel (the player left the seat, another panel opened, the prompt pressed again)
-- keeps it; opening at the same table shows it again, at another table empties it; the meal's end (the server closes the
-- panel: OpenMenu with nil) empties it. Each changes `basket` in place, so the panel's reference stays good.
export type Kept = { key: string?, basket: Basket }
function MenuData.kept(): Kept
	return { key = nil, basket = {} }
end
-- the panel opens at `key`: the kept basket if it was filled there, else an empty one
function MenuData.keepOpen(kept: Kept, key: string): Basket
	if kept.key ~= key then
		table.clear(kept.basket)
		kept.key = key
	end
	return kept.basket
end
-- the player's place moved from table `from` to `to` (a SWITCH, brief 22 item 38): a basket kept at from is kept at to
function MenuData.keepMove(kept: Kept, from: string, to: string)
	if kept.key == from then
		kept.key = to
	end
end
-- the meal at the kept basket's table is over: nothing kept
function MenuData.keepEnd(kept: Kept)
	table.clear(kept.basket)
	kept.key = nil
end

return MenuData
