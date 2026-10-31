-- The menu's data (phase 6b1, decisions 3 and 38; Kit.Food.Menu): pure Luau on plain values, shared by the server
-- (ServerScriptService.DalbitFood.Menu publishes the items; MenuRules holds a client's order to them) and the MENU
-- panel (ReplicatedStorage.DalbitFood.MenuPanel), and driven by the offline tests
-- (studio/services/ReplicatedStorage/DalbitFood/tests/menu.luau). No game access, no requires.
-- An item: key (its name in a basket and in a ticket), name (the romanized name, in capitals), english (the English line
-- under it, in capitals), category (one of Kit.Food.Menu.Categories), class (the kitchen class, one of
-- Kit.Food.Menu.Classes) and places (the places it may be ordered, a list of Kit.Food.Menu.Places). The vocabulary is
-- read from `V`, Kit.Food.Menu's values by name (a table on the server, an attribute reader on a client).
-- A basket: { [itemKey] = count }, a count a whole number of one or more.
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
}
export type Basket = { [string]: number }

-- why a basket or an item is refused
MenuData.Reason = {
	NotATable = "NotATable", -- not a table
	UnknownItem = "UnknownItem", -- a key that is no item's (or not a string)
	BadCount = "BadCount", -- a count that is not a whole number of one or more
	BadItem = "BadItem", -- an item whose fields are missing, the wrong type or off the vocabulary
	DuplicateKey = "DuplicateKey", -- two items with one key
}
local Reason = MenuData.Reason

-- The items. PLACEHOLDERS: two to a category, with no real dish among them (the full menu replaces them).
MenuData.items = {
	{ key = "PlaceholderGrill1", name = "ITEM GRILL 1", english = "PLACEHOLDER", category = "GRILL", class = "MeatThin", places = { "Grill" } },
	{ key = "PlaceholderGrill2", name = "ITEM GRILL 2", english = "PLACEHOLDER", category = "GRILL", class = "MeatThick", places = { "Grill" } },
	{ key = "PlaceholderSets1", name = "ITEM SETS 1", english = "PLACEHOLDER", category = "SETS", class = "Set", places = { "Grill" } },
	{ key = "PlaceholderSets2", name = "ITEM SETS 2", english = "PLACEHOLDER", category = "SETS", class = "Set", places = { "Grill" } },
	{ key = "PlaceholderPlates1", name = "ITEM PLATES 1", english = "PLACEHOLDER", category = "PLATES", class = "Plate", places = { "Grill" } },
	{ key = "PlaceholderPlates2", name = "ITEM PLATES 2", english = "PLACEHOLDER", category = "PLATES", class = "Stew", places = { "Grill" } },
	{ key = "PlaceholderDrinks1", name = "ITEM DRINKS 1", english = "PLACEHOLDER", category = "DRINKS", class = "Drink", places = { "Grill" } },
	{ key = "PlaceholderDrinks2", name = "ITEM DRINKS 2", english = "PLACEHOLDER", category = "DRINKS", class = "Drink", places = { "Grill" } },
	{ key = "PlaceholderDesserts1", name = "ITEM DESSERTS 1", english = "PLACEHOLDER", category = "DESSERTS", class = "Dessert", places = { "Grill" } },
	{ key = "PlaceholderDesserts2", name = "ITEM DESSERTS 2", english = "PLACEHOLDER", category = "DESSERTS", class = "Dessert", places = { "Grill" } },
	{ key = "PlaceholderSignature1", name = "ITEM SIGNATURE 1", english = "PLACEHOLDER", category = "SIGNATURE", class = "Plate", places = { "Grill" } },
	{ key = "PlaceholderSignature2", name = "ITEM SIGNATURE 2", english = "PLACEHOLDER", category = "SIGNATURE", class = "Drink", places = { "Grill" } },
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
local function shown(text: any): boolean
	return type(text) == "string" and text ~= "" and text == string.upper(text) and not string.find(text, "\u{B7}")
end

-- Whether `item` is an item of `V`'s vocabulary, and the reason when not (BadItem).
function MenuData.check(item: any, V): (boolean, string?)
	if type(item) ~= "table" then
		return false, Reason.BadItem
	end
	local _, categories = words(V.Categories)
	local _, classes = words(V.Classes)
	local _, places = words(V.Places)
	local ok = type(item.key) == "string" and item.key ~= ""
		and shown(item.name) and shown(item.english)
		and categories[item.category] == true and classes[item.class] == true
		and type(item.places) == "table" and #item.places > 0
	if ok then
		for _, place in item.places do
			ok = ok and places[place] == true
		end
	end
	return ok, if ok then nil else Reason.BadItem
end

-- Whether every item of `items` passes check and no two share a key; the reason, and the first fault's key or place in
-- the list, when not.
function MenuData.checkAll(items: { any }, V): (boolean, string?, any?)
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

-- The items of `items` in `category` that may be ordered at `place` (any place when nil), in the list's order.
function MenuData.list(items: { Item }, category: string, place: string?): { Item }
	local out = {}
	for _, item in items do
		if item.category == category and (place == nil or table.find(item.places, place)) then
			table.insert(out, item)
		end
	end
	return out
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

return MenuData
