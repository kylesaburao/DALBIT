-- Offline tests for the menu (phase 6b1, decisions 3, 30 to 38 and 66; 6c-design 31): the pure modules
-- studio/services/ReplicatedStorage/DalbitFood/MenuData.luau (the item schema, listing by category, a basket's shape)
-- and studio/services/ServerScriptService/DalbitFood/MenuRules.luau (a table's key, a basket against the limits, the
-- place and the open-items caps, the orders list with each order's step, the per-player rate limit), and Kit.Food.Menu
-- as published (brief 22 items 30 and 31: the open-items caps and the step words). Plan.luau and Kit.luau are
-- passed in as source text and loaded in a shim environment (as studio/player/tests/events.luau's). Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/menu.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own vocabulary and limits (V, ITEMS), so the expectations don't move when Kit's are tuned; Kit's own are
-- checked at the end.
local MenuData = require("../MenuData")
local MenuBasket = require("../MenuBasket")
local MenuRules = require("../../../ServerScriptService/DalbitFood/MenuRules")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
-- a colour with the methods Kit's other sections call while loading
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
local K = Kit.Food.Menu
MenuData.addBayBar(MenuData.items, K, Kit.SkyCar.Bar.Place) -- as ServerScriptService.DalbitFood.MenuServer does

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- the tests' own vocabulary and limits (Kit.Food.Menu's shape, not its numbers)
-- Pace: Drink first, then MeatThin, and Stew and Dessert finished together (a tie the Steps order breaks)
local V = {
	Categories = "SOUP,MEAT", Classes = "Stew,MeatThin,Drink,Dessert", Places = "Grill,Trench",
	States = "Sent,Cooking,OnItsWay", Steps = "Pouring,Preparing,Cooking", StepState = "Cooking",
	Pace = { Drink = 0, MeatThin = 1, Stew = 2, Dessert = 2 },
	MaxPerItem = 3, MaxLines = 2, MaxPerOrder = 4, MaxOpenPerPlayer = 5, MaxOpenPerDiner = 4, MaxKeyLength = 8,
	OrderGap = 2, CheckGap = 10, GiftGap = 5, GrillGap = 7,
}
local STEP = { Stew = "Cooking", MeatThin = "Preparing", Drink = "Pouring", Dessert = "Preparing" }
local function item(key, category, class, places, extra)
	local it = { key = key, name = string.upper(key), english = "ENGLISH " .. string.upper(key), category = category,
		class = class, places = places or { "Grill" }, glyph = MenuData.glyphs[1], step = STEP[class] }
	for field, value in extra or {} do
		it[field] = value
	end
	return it
end
local ITEMS = {
	item("Broth", "SOUP", "Stew"),
	item("Kimchi", "SOUP", "Stew", { "Grill", "Trench" }),
	item("Belly", "MEAT", "MeatThin", { "Trench" }),
	item("Secret", "SOUP", "Stew", { "Grill" }, { unlock = "Found" }),
}
local rules = MenuRules.new(MenuData, ITEMS, V)

-- ---------------------------------------------------------------- MenuData
test("MenuData.check: an item of the vocabulary passes", function()
	for _, it in ITEMS do
		local ok, why = MenuData.check(it, V)
		truthy(ok, "item " .. it.key .. ": " .. tostring(why))
	end
end)

test("MenuData.check: a missing field, a wrong category, class or place, lower case or a middle dot fails", function()
	local function bad(what: string, edit: (any) -> ())
		local it = item("Broth", "SOUP", "Stew")
		edit(it)
		local ok, why = MenuData.check(it, V)
		eq(ok, false, what)
		eq(why, MenuData.Reason.BadItem, what .. " reason")
	end
	bad("no key", function(it) it.key = nil end)
	bad("empty key", function(it) it.key = "" end)
	bad("no name", function(it) it.name = nil end)
	bad("no english line", function(it) it.english = nil end)
	bad("lower-case name", function(it) it.name = "Broth" end)
	bad("lower-case english", function(it) it.english = "Soup" end)
	bad("a middle dot", function(it) it.name = "A \u{B7} B" end)
	bad("unknown category", function(it) it.category = "FISH" end)
	bad("unknown class", function(it) it.class = "Fryer" end)
	bad("no places", function(it) it.places = {} end)
	bad("unknown place", function(it) it.places = { "Roof" } end)
	bad("places not a list", function(it) it.places = "Grill" end)
	bad("no step", function(it) it.step = nil end)
	bad("an unknown step", function(it) it.step = "Frying" end)
	bad("a step in lower case", function(it) it.step = "cooking" end)
	eq((MenuData.check("Broth", V)), false, "not a table")
end)

test("MenuData.checkAll: a list passes; a duplicate key or a bad item fails with where", function()
	truthy(MenuData.checkAll(ITEMS, V), "the list passes")
	local dup = { ITEMS[1], item("Broth", "MEAT", "MeatThin") }
	local ok, why, where = MenuData.checkAll(dup, V)
	eq(ok, false, "duplicate fails")
	eq(why, MenuData.Reason.DuplicateKey, "duplicate reason")
	eq(where, "Broth", "duplicate key")
	ok, why, where = MenuData.checkAll({ ITEMS[1], { key = "X" } }, V)
	eq(why, MenuData.Reason.BadItem, "bad item reason")
	eq(where, 2, "bad item index")
end)

test("MenuData.check: the optional fields (glyph, meat, also, tag, unlock)", function()
	local function bad(what: string, extra: { [string]: any })
		local ok, why = MenuData.check(item("Broth", "SOUP", "Stew", { "Grill" }, extra), V)
		eq(ok, false, what)
		eq(why, MenuData.Reason.BadItem, what .. " reason")
	end
	local function good(what: string, extra: { [string]: any })
		local ok, why = MenuData.check(item("Broth", "SOUP", "Stew", { "Grill" }, extra), V)
		truthy(ok, what .. ": " .. tostring(why))
	end
	bad("an unknown glyph", { glyph = "teapot" })
	bad("no glyph", { glyph = false })
	bad("an empty meat", { meat = "" })
	bad("a lower-case tag", { tag = "unbroken" })
	bad("a tag with a middle dot", { tag = "A \u{B7} B" })
	bad("a refill that is no boolean", { refill = "yes" })
	good("a refill", { refill = true })
	bad("an empty unlock", { unlock = "" })
	bad("a number for an unlock", { unlock = 3 })
	bad("also an unknown category", { also = { "FISH" } })
	bad("also its own category", { also = { "SOUP" } })
	bad("also not a list", { also = "MEAT" })
	good("a tag", { tag = "UNBROKEN" })
	good("a meat", { meat = "Beef" })
	good("an unlock", { unlock = "Found" })
	good("also another category", { also = { "MEAT" } })
	for _, name in MenuData.glyphs do
		good("glyph " .. name, { glyph = name })
	end
end)

test("MenuData.checkTabs: a gated tab is a category with an attribute name", function()
	truthy(MenuData.checkTabs({ MEAT = { unlock = "Found" } }, V), "a tab of the vocabulary")
	local ok, why, where = MenuData.checkTabs({ FISH = { unlock = "Found" } }, V)
	eq(ok, false, "an unknown category")
	eq(why, MenuData.Reason.BadTabs, "reason")
	eq(where, "FISH", "where")
	eq((MenuData.checkTabs({ MEAT = {} }, V)), false, "no unlock")
	eq((MenuData.checkTabs({ MEAT = { unlock = "" } }, V)), false, "an empty unlock")
	eq((MenuData.checkTabs({ MEAT = 3 }, V)), false, "not a table")
end)

test("MenuData.categories: the vocabulary's, in order", function()
	local c = MenuData.categories(V)
	eq(#c, 2, "count")
	eq(c[1], "SOUP", "first")
	eq(c[2], "MEAT", "second")
end)

test("MenuData.list: by category in the list's order, and by place", function()
	local soup = MenuData.list(ITEMS, "SOUP")
	eq(#soup, 3, "three soups")
	eq(soup[1].key, "Broth", "list order 1")
	eq(soup[2].key, "Kimchi", "list order 2")
	eq(soup[3].key, "Secret", "list order 3")
	eq(#MenuData.list(ITEMS, "MEAT"), 1, "one meat")
	eq(#MenuData.list(ITEMS, "FISH"), 0, "none in an unknown category")
	eq(#MenuData.list(ITEMS, "MEAT", "Grill"), 0, "the meat is not served at the grill")
	eq(#MenuData.list(ITEMS, "MEAT", "Trench"), 1, "the meat is served at the trench")
	eq(#MenuData.list(ITEMS, "SOUP", "Trench"), 1, "only one soup at the trench")
end)

test("MenuData.list: an item is listed under its also categories too", function()
	local items = { item("Broth", "SOUP", "Stew", { "Grill" }, { also = { "MEAT" } }), ITEMS[3] }
	eq(#MenuData.list(items, "MEAT"), 2, "the soup is listed under MEAT as well")
	eq(MenuData.list(items, "MEAT")[1].key, "Broth", "in the list's order")
	eq(#MenuData.list(items, "SOUP"), 1, "and still under its own")
	eq(#MenuData.list(items, "MEAT", "Grill"), 1, "the place filter applies to the also lists")
end)

test("MenuData.unlocked, visible and tabShown: items and tabs wait for their attribute", function()
	local has = { Found = true, Other = "yes" }
	local function read(name: string): any
		return has[name]
	end
	eq(MenuData.unlocked(ITEMS[1], nil), true, "no lock is open, even with no reader")
	eq(MenuData.unlocked(ITEMS[4], nil), false, "a lock is shut with no reader")
	eq(MenuData.unlocked(ITEMS[4], read), true, "the attribute is true")
	eq(MenuData.unlocked(ITEMS[4], function() return nil end), false, "the attribute is unset")
	eq(MenuData.unlocked(ITEMS[4], function() return false end), false, "the attribute is false")
	eq(MenuData.unlocked({ unlock = "Other" }, read), false, "only true opens a lock (not a truthy string)")
	eq(#MenuData.visible(ITEMS, "SOUP", "Grill", read), 3, "unlocked: the secret shows")
	eq(#MenuData.visible(ITEMS, "SOUP", "Grill", nil), 2, "locked: it does not")
	eq(#MenuData.visible(ITEMS, "SOUP", "Grill", function() return false end), 2, "locked by a false attribute")
	-- a gated tab hides everything under it while its attribute is not true
	local saved = MenuData.tabs
	MenuData.tabs = { MEAT = { unlock = "Found" } }
	eq(#MenuData.visible(ITEMS, "MEAT", "Trench", nil), 0, "the tab is shut")
	eq(#MenuData.visible(ITEMS, "MEAT", "Trench", read), 1, "the tab is open")
	eq(MenuData.tabShown(ITEMS, "MEAT", "Trench", nil), false, "tabShown: shut")
	eq(MenuData.tabShown(ITEMS, "MEAT", "Trench", read), true, "tabShown: open")
	eq(MenuData.tabShown(ITEMS, "MEAT", "Grill", read), false, "tabShown: nothing for this place")
	MenuData.tabs = saved
end)

test("MenuData.find, total and lines", function()
	eq(MenuData.find(ITEMS, "Kimchi").category, "SOUP", "found")
	eq(MenuData.find(ITEMS, "Nope"), nil, "not found")
	eq(MenuData.total({ Broth = 2, Kimchi = 3 }), 5, "total")
	eq(MenuData.lines({ Broth = 2, Kimchi = 3 }), 2, "lines")
	eq(MenuData.total({}), 0, "empty total")
end)

test("MenuData.basket: known items with whole counts of one or more", function()
	local clean, why = MenuData.basket(ITEMS, { Broth = 2, Belly = 1 })
	truthy(clean, tostring(why))
	eq(clean.Broth, 2, "Broth")
	eq(clean.Belly, 1, "Belly")
	local passed = { Broth = 1 }
	clean = MenuData.basket(ITEMS, passed)
	truthy(clean ~= passed, "a copy")
	eq(next((MenuData.basket(ITEMS, {}))), nil, "an empty basket passes empty")
	local function refused(what: string, basket: any, reason: string)
		local c, r = MenuData.basket(ITEMS, basket)
		eq(c, nil, what)
		eq(r, reason, what .. " reason")
	end
	refused("not a table", "Broth", MenuData.Reason.NotATable)
	refused("nil", nil, MenuData.Reason.NotATable)
	refused("unknown item", { Pizza = 1 }, MenuData.Reason.UnknownItem)
	refused("an array", { 1, 2 }, MenuData.Reason.UnknownItem)
	refused("zero", { Broth = 0 }, MenuData.Reason.BadCount)
	refused("negative", { Broth = -1 }, MenuData.Reason.BadCount)
	refused("fractional", { Broth = 1.5 }, MenuData.Reason.BadCount)
	refused("nan", { Broth = 0 / 0 }, MenuData.Reason.BadCount)
	refused("infinite", { Broth = math.huge }, MenuData.Reason.BadCount)
	refused("a string count", { Broth = "2" }, MenuData.Reason.BadCount)
	refused("a true count", { Broth = true }, MenuData.Reason.BadCount)
end)

-- ---------------------------------------------------------------- MenuRules
test("MenuRules.tableKey: a short non-empty string", function()
	eq((rules.tableKey("T1")), "T1", "a key")
	eq((rules.tableKey(string.rep("k", V.MaxKeyLength))), string.rep("k", V.MaxKeyLength), "at the limit")
	local function refused(what: string, key: any)
		local k, why = rules.tableKey(key)
		eq(k, nil, what)
		eq(why, MenuRules.Reason.BadKey, what .. " reason")
	end
	refused("empty", "")
	refused("too long", string.rep("k", V.MaxKeyLength + 1))
	refused("a number", 3)
	refused("nil", nil)
	refused("a table", {})
end)

test("MenuRules.basket: a good basket comes back clean", function()
	local clean, why = rules.basket({ Broth = 2, Kimchi = 1 }, "Grill")
	truthy(clean, tostring(why))
	eq(clean.Broth, 2, "Broth")
	eq(clean.Kimchi, 1, "Kimchi")
	truthy(rules.basket({ Broth = 3 }), "no place given: any place")
end)

test("MenuRules.basket: unknown items, bad counts and non-tables are refused with MenuData's reasons", function()
	eq(select(2, rules.basket({ Pizza = 1 })), MenuData.Reason.UnknownItem, "unknown item")
	eq(select(2, rules.basket({ Broth = 0 })), MenuData.Reason.BadCount, "zero")
	eq(select(2, rules.basket({ Broth = -2 })), MenuData.Reason.BadCount, "negative")
	eq(select(2, rules.basket({ Broth = 1.5 })), MenuData.Reason.BadCount, "fractional")
	eq(select(2, rules.basket("Broth")), MenuData.Reason.NotATable, "a string")
	eq(select(2, rules.basket(nil)), MenuData.Reason.NotATable, "nil")
end)

test("MenuRules.basket: an empty basket is refused", function()
	local clean, why = rules.basket({})
	eq(clean, nil, "refused")
	eq(why, MenuRules.Reason.Empty, "reason")
end)

test("MenuRules.basket: the per-item, per-order and line limits", function()
	truthy(rules.basket({ Broth = V.MaxPerItem }), "at the per-item limit")
	eq(select(2, rules.basket({ Broth = V.MaxPerItem + 1 })), MenuRules.Reason.TooMany, "over the per-item limit")
	truthy(rules.basket({ Broth = 2, Kimchi = 2 }), "at the per-order limit")
	eq(select(2, rules.basket({ Broth = 3, Kimchi = 2 })), MenuRules.Reason.TooMany, "over the per-order limit")
	-- three different items against two lines: the lines limit answers before the counts
	local three = { Broth = 1, Kimchi = 1, Belly = 1 }
	eq(select(2, rules.basket(three)), MenuRules.Reason.TooManyLines, "over the lines limit")
end)

test("MenuRules.basket: a locked item is refused unless the player's attribute is true", function()
	local function read(name: string): any
		return name == "Found"
	end
	local shut = function() return false end
	truthy(rules.basket({ Secret = 1 }, "Grill", read), "unlocked")
	eq(select(2, rules.basket({ Secret = 1 }, "Grill", shut)), MenuRules.Reason.Locked, "the attribute is false")
	eq(select(2, rules.basket({ Secret = 1 }, "Grill", nil)), MenuRules.Reason.Locked, "no reader: refused")
	eq(select(2, rules.basket({ Secret = 1 }, "Grill")), MenuRules.Reason.Locked, "no reader at all: refused")
	eq(select(2, rules.basket({ Broth = 1, Secret = 1 }, "Grill", shut)), MenuRules.Reason.Locked, "one locked item spoils it")
	truthy(rules.basket({ Broth = 1 }, "Grill", shut), "an item with no lock needs none")
	eq(select(2, rules.basket({ Secret = 1 }, "Trench", read)), MenuRules.Reason.WrongPlace, "the place is held as well")
	truthy(rules.unlocked(ITEMS[4], read), "rules.unlocked: open")
	eq(rules.unlocked(ITEMS[4], shut), false, "rules.unlocked: shut")
	eq(rules.unlocked(ITEMS[1], nil), true, "rules.unlocked: no lock")
end)

test("MenuRules.basket: an item in a gated tab is refused while the tab is locked", function()
	local saved = MenuData.tabs
	MenuData.tabs = { MEAT = { unlock = "Found" } }
	eq(select(2, rules.basket({ Belly = 1 }, "Trench", function() return false end)), MenuRules.Reason.Locked, "tab shut")
	truthy(rules.basket({ Belly = 1 }, "Trench", function(name) return name == "Found" end), "tab open")
	MenuData.tabs = saved
end)

test("MenuRules.basket: every item must be served at the table's place", function()
	truthy(rules.basket({ Belly = 1 }, "Trench"), "served at the trench")
	eq(select(2, rules.basket({ Belly = 1 }, "Grill")), MenuRules.Reason.WrongPlace, "not served at the grill")
	eq(select(2, rules.basket({ Broth = 1, Belly = 1 }, "Grill")), MenuRules.Reason.WrongPlace, "one wrong item spoils it")
end)

test("MenuRules.orders: { id, items, state } entries pass as clean copies", function()
	local list = { { id = 1, items = { Broth = 2 }, state = "Sent" }, { id = 2, items = {}, state = "OnItsWay" } }
	local clean, why = rules.orders(list)
	truthy(clean, tostring(why))
	eq(#clean, 2, "count")
	eq(clean[1].items.Broth, 2, "items")
	eq(clean[2].state, "OnItsWay", "state")
	truthy(clean[1] ~= list[1], "copies")
	eq(#(rules.orders({}) :: any), 0, "no orders")
	local function refused(what: string, orders: any)
		local c, r = rules.orders(orders)
		eq(c, nil, what)
		eq(r, MenuRules.Reason.BadOrders, what .. " reason")
	end
	refused("not a table", "x")
	refused("an unknown state", { { id = 1, items = {}, state = "Eaten" } })
	refused("a fractional id", { { id = 1.5, items = {}, state = "Sent" } })
	refused("no id", { { items = {}, state = "Sent" } })
	refused("an unknown item", { { id = 1, items = { Pizza = 1 }, state = "Sent" } })
	refused("an entry that is no table", { 3 })
end)

test("MenuRules.limiter: one order per OrderGap per player, each kind on its own gap", function()
	local limiter = rules.limiter()
	local a, b = {}, {}
	truthy(limiter.allow(a, "Order", 100), "the first order")
	truthy(not limiter.allow(a, "Order", 100 + V.OrderGap - 0.1), "too soon")
	truthy(limiter.allow(b, "Order", 100.5), "another player is not held")
	truthy(limiter.allow(a, "Order", 100 + V.OrderGap), "at the gap")
	-- a refused request does not move the last: the gap runs from the last allowed one
	truthy(not limiter.allow(a, "Order", 100 + V.OrderGap + 1), "soon after the second")
	truthy(limiter.allow(a, "Order", 100 + 2 * V.OrderGap), "the gap after the second")
	truthy(limiter.allow(a, "Gift", 100.1), "a gift is its own kind")
	truthy(not limiter.allow(a, "Gift", 100.1 + V.GiftGap - 0.1), "a gift too soon")
	truthy(limiter.allow(a, "Gift", 100.1 + V.GiftGap), "a gift at its gap")
	truthy(limiter.allow(a, "Check", 100.2), "a check is its own kind")
	truthy(not limiter.allow(a, "Check", 101), "a check too soon")
	truthy(limiter.allow(a, "Grill", 100.3), "REQUEST GRILL is its own kind")
	truthy(not limiter.allow(a, "Grill", 100.3 + V.GrillGap - 0.1), "a request too soon")
	truthy(limiter.allow(a, "Grill", 100.3 + V.GrillGap), "a request at its gap")
	limiter.forget(a)
	truthy(limiter.allow(a, "Check", 101), "forgotten: the first again")
	truthy(not pcall(limiter.allow, a, "Dance", 200), "an unknown kind has no rate")
end)

test("MenuRules.wait: the seconds until the gap has passed", function()
	eq(MenuRules.wait(10, 11, 2), 1, "one second to go")
	eq(MenuRules.wait(10, 12, 2), 0, "at the gap")
	eq(MenuRules.wait(10, 20, 2), 0, "long after")
	eq(MenuRules.wait(-math.huge, 0, 2), 0, "never")
end)

-- ---------------------------------------------------------------- Kit, as published
local function count(list: { any }): number
	return #list
end
local function keysOf(items: { any }): { [string]: boolean }
	local set = {}
	for _, it in items do
		set[it.key] = true
	end
	return set
end

test("Kit: every item of the menu is valid against Kit's vocabulary, with unique keys and the tabs gated", function()
	local ok, why, where = MenuData.checkAll(MenuData.items, K)
	truthy(ok, "Kit's vocabulary: " .. tostring(why) .. " at " .. tostring(where))
	ok, why, where = MenuData.checkTabs(MenuData.tabs, K)
	truthy(ok, "the tabs: " .. tostring(why) .. " at " .. tostring(where))
	local seen = {}
	for _, it in MenuData.items do
		truthy(not seen[it.key], "key " .. it.key .. " is unique")
		seen[it.key] = true
	end
end)

test("Kit: every class maps to a real kitchen class, and meat to a grill class, a cut and a tone", function()
	local T, F = Kit.Food.Table, Kit.Food
	for _, it in MenuData.items do
		local kitchen = T.KitchenClass[it.class]
		truthy(kitchen and F.Kitchen.Classes[kitchen], it.key .. ": class " .. it.class .. " has no kitchen class")
		if kitchen == "MeatSet" then
			local grill = T.GrillClass[it.class]
			truthy(grill and F.Grill.Classes[grill], it.key .. ": no grill class")
			truthy(T.CutKind[grill] and F.Models.Cuts[T.CutKind[grill]], it.key .. ": no cut")
		end
		if it.class == "MeatThin" or it.class == "MeatThick" then
			truthy(it.meat ~= nil and F.Models.Tones[it.meat], it.key .. ": a cut needs a meat with a tone ramp")
		end
		if it.meat ~= nil then
			truthy(F.Models.Tones[it.meat], it.key .. ": meat " .. it.meat .. " has no tone ramp")
			truthy(kitchen == "MeatSet", it.key .. ": only meat has a meat")
		end
	end
	-- the thin and the thick cuts both have items
	local thin, thick = 0, 0
	for _, it in MenuData.items do
		thin += if it.class == "MeatThin" then 1 else 0
		thick += if it.class == "MeatThick" then 1 else 0
	end
	truthy(thin > 0 and thick > 0, "both grill classes have an item")
end)

test("Kit: names and English lines are capitals with no middle dot and nothing else off the keyboard", function()
	for _, it in MenuData.items do
		for _, field in { "name", "english", "tag" } do
			local text = it[field]
			if text ~= nil then
				eq(string.upper(text), text, it.key .. "." .. field .. " in capitals")
				for _, c in utf8.codes(text) do
					truthy(c >= 32 and c < 127, it.key .. "." .. field .. " has a character off the keyboard")
				end
				truthy(not string.find(text, "\u{B7}"), it.key .. "." .. field .. " has a middle dot")
			end
		end
		-- the name and the English line on one row of a MENU card: measured in tests/menulayout.luau
		truthy(it.name ~= it.english, it.key .. ": the English line repeats the name")
	end
	for _, name in MenuData.glyphs do
		truthy(string.match(name, "^%l+$"), "glyph name " .. name)
	end
end)

test("Kit: no field of the data holds a middle dot", function()
	local function scan(value: any, path: string)
		if type(value) == "string" then
			truthy(not string.find(value, "\u{B7}"), path .. " has a middle dot")
		elseif type(value) == "table" then
			for k, v in value do
				scan(k, path .. ".key")
				scan(v, path .. "." .. tostring(k))
			end
		end
	end
	scan(MenuData.items, "items")
	scan(MenuData.tabs, "tabs")
	scan(MenuData.glyphs, "glyphs")
end)

test("Kit: the menu is whole: every category has items, and the numbers are as designed", function()
	for _, category in MenuData.categories(K) do
		truthy(count(MenuData.list(MenuData.items, category)) > 0, category .. " has items")
	end
	truthy(MenuData.find(MenuData.items, "StageCornDogs"), "STAGE CORN DOGS")
	truthy(MenuData.find(MenuData.items, "LightstickSoda"), "LIGHTSTICK SODA")
	eq(MenuData.find(MenuData.items, "StageCornDogs").category, "SIGNATURE", "the K-pop plate is a signature (decision 66)")
	eq(MenuData.find(MenuData.items, "LightstickSoda").category, "SIGNATURE", "the K-pop drink is a signature (decision 66)")
	eq(MenuData.find(MenuData.items, "StageCornDogs").tag, "UNBROKEN", "the UNBROKEN chip")
	-- the rejected dishes (decision 32) and the placeholders are gone
	for _, rejected in { "EmberGalbiJjim", "LanternDumplings", "StreetCartEomuk" } do
		eq(MenuData.find(MenuData.items, rejected), nil, rejected .. " is not on the menu")
	end
	for _, it in MenuData.items do
		truthy(not string.find(it.name, "^ITEM ") and it.english ~= "PLACEHOLDER", it.key .. " is a real dish")
	end
	-- every glyph shape the panel draws is used by some item
	local used = {}
	for _, it in MenuData.items do
		used[it.glyph] = true
	end
	for _, name in MenuData.glyphs do
		truthy(used[name], "glyph " .. name .. " is used")
	end
end)

test("Kit: the sky car bay bar lists its drinks only (brief 68 item 47)", function()
	local place = Kit.SkyCar.Bar.Place
	truthy(table.find(string.split(K.Places, ","), place), "the bay bar's place is a menu place")
	truthy(Kit.Food.Kitchen.Bar.Places[place] and not Kit.Food.Kitchen.Bar.All[place], "a bar that makes the drinks only")
	eq(K.PlaceNames[place], "SKY CAR BAR", "its title words")
	local keys = string.split(K.BayBarItems, ",")
	truthy(#keys > 0, "the bay bar lists items")
	for _, it in MenuData.items do
		local listed = table.find(it.places, place) ~= nil
		eq(listed, table.find(keys, it.key) ~= nil, it.key .. ": listed at the bay bar only when BayBarItems names it")
		if listed then
			eq(it.class, "Drink", it.key .. ": the bay bar lists drinks only")
		end
	end
	truthy(not pcall(MenuData.addBayBar, MenuData.items, { BayBarItems = "NoSuchItem" }, place), "a key naming no item errors")
	MenuData.addBayBar(MenuData.items, K, place)
	for _, it in MenuData.items do
		local n = 0
		for _, p in it.places do
			n += if p == place then 1 else 0
		end
		truthy(n <= 1, it.key .. ": the bay bar is listed once")
	end
end)

test("Kit: the place filter (decision 30)", function()
	local items = MenuData.items
	local function placed(it, place: string): boolean
		return table.find(it.places, place) ~= nil
	end
	local TWO = { Grill = true, Trench = true }
	local BARS = { GlassBar = true, Umbra = true, Cart = true } -- bars, lounges and the cart
	for _, it in items do
		local kitchen = Kit.Food.Table.KitchenClass[it.class]
		-- the grill tables and the trench get everything not tied to another venue
		eq(placed(it, "Grill"), placed(it, "Trench"), it.key .. ": the grill and the trench serve the same menu")
		if #it.places == 1 and not TWO[it.places[1]] then
			truthy(it.category == "DRINKS" or it.category == "AFTER DARK" or it.key == "PineCloudTeaSet",
				it.key .. ": a single-venue item is a venue's drink or tea")
		end
		-- no raw meat away from the grill tables and the trench
		if kitchen == "MeatSet" then
			for _, place in it.places do
				truthy(TWO[place], it.key .. ": raw meat is served at " .. place)
			end
		end
		for place in BARS do
			if placed(it, place) then
				truthy(kitchen ~= "MeatSet", it.key .. ": raw meat at the bar " .. place)
			end
		end
		-- ECLIPSE gets drinks only
		if placed(it, "Eclipse") then
			eq(kitchen, "Drink", it.key .. ": ECLIPSE serves drinks only")
		end
		-- the jeongja gets tea, drinks and desserts
		if placed(it, Kit.SkyGarden.Place) then
			truthy(kitchen == "Drink" or it.class == "Dessert", it.key .. ": the jeongja serves tea, drinks and desserts")
		end
		-- a place is listed once
		local places = {}
		for _, place in it.places do
			truthy(not places[place], it.key .. ": " .. place .. " is listed twice")
			places[place] = true
		end
	end
	-- the named exceptions
	eq(table.concat(MenuData.find(items, "UmbraOldFashioned").places, ","), "Umbra", "UMBRA OLD FASHIONED: UMBRA's bar only")
	eq(table.concat(MenuData.find(items, "ChampagneTower").places, ","), "Eclipse", "the tower: ECLIPSE only")
	eq(table.concat(MenuData.find(items, "PineCloudTeaSet").places, ","), Kit.SkyGarden.Place, "the tea set: the jeongja only")
	truthy(placed(MenuData.find(items, "Samgyeopsal"), "Trench"), "raw meat at the trench")
	truthy(not placed(MenuData.find(items, "Samgyeopsal"), "GlassBar"), "no raw meat at the glass bar")
	truthy(placed(MenuData.find(items, "DoenjangJjigae"), "Cart"), "stews at the cart")
	truthy(placed(MenuData.find(items, "LightstickSoda"), "Eclipse"), "LIGHTSTICK SODA at ECLIPSE")
	-- every place of Kit serves something, and the grill and the trench list every category but AFTER DARK
	for _, place in string.split(K.Places, ",") do
		local total = 0
		for _, category in MenuData.categories(K) do
			total += count(MenuData.list(items, category, place))
		end
		truthy(total > 0, place .. " has items")
	end
	for _, place in { "Grill", "Trench" } do
		for _, category in MenuData.categories(K) do
			if category ~= "AFTER DARK" then
				truthy(count(MenuData.list(items, category, place)) > 0, place .. " lists " .. category)
			end
		end
	end
	eq(count(MenuData.list(items, "AFTER DARK", "Grill")), 0, "AFTER DARK is not at the grill")
	eq(count(MenuData.list(items, "AFTER DARK", "Umbra")), 5, "AFTER DARK at UMBRA: the four secrets and the old fashioned")
end)

test("Kit: REFILL BANCHAN is a free item, first in PLATES, at the grill tables and the trench", function()
	local refills = {}
	for _, it in MenuData.items do
		if it.refill then
			table.insert(refills, it)
		end
	end
	eq(#refills, 1, "one refill item")
	local it = refills[1]
	eq(it.key, "RefillBanchan", "its key")
	eq(it.name, "REFILL BANCHAN", "its name")
	eq(it.class, "Banchan", "the Banchan class")
	eq(Kit.Food.Table.KitchenClass[it.class], "Banchan", "a real kitchen class")
	eq(it.category, "PLATES", "its category")
	eq(MenuData.list(MenuData.items, "PLATES")[1].key, it.key, "first in PLATES")
	eq(MenuData.list(MenuData.items, "PLATES", "Grill")[1].key, it.key, "first in PLATES at the grill")
	eq(table.concat(it.places, ","), "Grill,Trench", "the grill and the trench only")
	eq(it.unlock, nil, "not locked")
	-- free: the menu has no price field on any item, so nothing is charged
	for _, other in MenuData.items do
		eq(other.price, nil, other.key .. " has no price")
	end
	local real = MenuRules.new(MenuData, MenuData.items, K)
	truthy(real.basket({ RefillBanchan = 1 }, "Trench"), "orderable at the trench")
	eq(select(2, real.basket({ RefillBanchan = 1 }, "Umbra")), MenuRules.Reason.WrongPlace, "not at a bar")
end)

test("Kit: AFTER DARK (6c-design 31) waits for the UMBRA FOUND badge", function()
	local items = MenuData.items
	local tab = MenuData.tabs["AFTER DARK"]
	truthy(tab and tab.unlock == "Profile_UmbraFound", "the tab's attribute")
	local secrets = { "OxbloodNegroni", "WalnutSmoke", "Gramophone", "BlueHour" }
	for _, key in secrets do
		local it = MenuData.find(items, key)
		truthy(it, key)
		eq(it.category, "AFTER DARK", key .. " category")
		eq(it.unlock, tab.unlock, key .. " unlock")
		eq(it.class, "Drink", key .. " is a drink")
		eq(table.concat(it.places, ","), "Umbra", key .. " is UMBRA's")
	end
	local old = MenuData.find(items, "UmbraOldFashioned")
	eq(old.category, "DRINKS", "the old fashioned is on the regular menu")
	eq(old.unlock, nil, "and not locked")
	eq(count(MenuData.list(items, "AFTER DARK", "Umbra")), #secrets + 1, "the tab lists it as well")
	local function holding(held: boolean)
		return function(name: string): any
			return if name == tab.unlock then held else nil
		end
	end
	-- without the badge: no tab, no secrets, and the old fashioned stays under DRINKS
	eq(MenuData.tabShown(items, "AFTER DARK", "Umbra", holding(false)), false, "no tab without the badge")
	eq(MenuData.tabShown(items, "AFTER DARK", "Umbra", nil), false, "no tab without a reader")
	eq(count(MenuData.visible(items, "AFTER DARK", "Umbra", holding(false))), 0, "nothing listed without the badge")
	truthy(keysOf(MenuData.visible(items, "DRINKS", "Umbra", holding(false))).UmbraOldFashioned, "the old fashioned under DRINKS")
	for _, key in secrets do
		truthy(not keysOf(MenuData.visible(items, "DRINKS", "Umbra", holding(true)))[key], key .. " is in the tab only")
	end
	-- with the badge: the tab, the five drinks
	eq(MenuData.tabShown(items, "AFTER DARK", "Umbra", holding(true)), true, "the tab with the badge")
	eq(count(MenuData.visible(items, "AFTER DARK", "Umbra", holding(true))), #secrets + 1, "five drinks with the badge")
	eq(MenuData.tabShown(items, "AFTER DARK", "Grill", holding(true)), false, "never at a grill table")
	eq(MenuData.tabShown(items, "AFTER DARK", "GlassBar", holding(true)), false, "never at the glass bar")
	-- the server
	local real = MenuRules.new(MenuData, items, K)
	for _, key in secrets do
		eq(select(2, real.basket({ [key] = 1 }, "Umbra", holding(false))), MenuRules.Reason.Locked, key .. " locked")
		eq(select(2, real.basket({ [key] = 1 }, "Umbra")), MenuRules.Reason.Locked, key .. " locked with no reader")
		truthy(real.basket({ [key] = 1 }, "Umbra", holding(true)), key .. " unlocked")
		eq(select(2, real.basket({ [key] = 1 }, "Grill", holding(true))), MenuRules.Reason.WrongPlace, key .. " at the grill")
	end
	truthy(real.basket({ UmbraOldFashioned = 1 }, "Umbra", holding(false)), "the old fashioned needs no badge")
	truthy(real.basket({ Samgyeopsal = 2, Soju = 2 }, "Grill", holding(false)), "an ordinary order needs none")
end)

test("Kit: the words are upper-case ASCII with no middle dot; the lists and limits agree", function()
	-- the words the panel shows (every other string is a name or a list of names)
	local WORDS = { "Categories", "Title", "OrderFormat", "CheckText", "OrdersHeading", "NoOrders",
		"NoItems", "PlusText", "MinusText", "OrderLineFormat", "OrderLineSeparator", "StateSent", "StateOnItsWay",
		"StateChefPlate", "StepPouring", "StepPreparing", "StepCooking", "CountFormat", "OpenPlayerFormat",
		"OpenTableFormat", "HeldWordPlayerFull", "HeldWordTableFull" }
	for _, name in WORDS do
		local value = K[name]
		eq(type(value), "string", "Kit.Food.Menu." .. name .. " is a text")
		local words = string.gsub(value, "%%%d*[ds]", "") -- a format's numbers and names stay as they are
		eq(string.upper(words), words, "Kit.Food.Menu." .. name .. " in capitals")
		for _, c in utf8.codes(value) do
			truthy(c < 128, "Kit.Food.Menu." .. name .. " has a non-ASCII character")
		end
	end
	-- the chips of the tabs that always show (the gated ones come and go) fill whole rows
	local categories, gated = MenuData.categories(K), 0
	for name in MenuData.tabs do
		gated += 1
	end
	eq((#categories - gated) % K.ChipColumns, 0, "the always-shown chips fill whole rows")
	truthy(K.MaxPerItem <= K.MaxPerOrder and K.MaxLines <= K.MaxPerOrder, "the limits agree")
	truthy(K.OrderGap > 0 and K.CheckGap > 0 and K.GiftGap > 0 and K.GrillGap > 0, "the rate gaps")
	eq(K.GrillGap, K.CheckGap, "REQUEST GRILL is rate-limited as CHECK is")
	eq(table.find(string.split(K.Places, ","), K.DefaultPlace) ~= nil, true, "the default place")
	for _, place in string.split(K.GrillPlaces, ",") do
		truthy(table.find(string.split(K.Places, ","), place), "GrillPlaces names a place: " .. place)
	end
	truthy(K.PanelWidth % Kit.Display.Unit == 0 and K.OrdersHeight % Kit.Display.Unit == 0, "the panel on the grid")
	for _, state in string.split(K.States, ",") do
		eq(type(K["State" .. state]) == "string" or state == K.StepState, true, "a word for " .. state)
	end
	truthy(table.find(string.split(K.States, ","), K.StepState), "the step state is a state")
	for _, step in string.split(K.Steps, ",") do
		eq(type(K["Step" .. step]), "string", "a word for step " .. step)
	end
	for _, reason in { MenuData.Reason.PlayerFull, MenuData.Reason.TableFull } do
		eq(type(K["HeldWord" .. reason]), "string", "a held word for " .. reason)
	end
	eq(K.StateCooking, nil, "the cooking state's word is its step's")
end)

test("A booth order holds one tower alongside other drinks in the panel and on the server", function()
	local tower = Kit.Bars.Tower.Item
	local place = assert(MenuData.find(MenuData.items, tower)).places[1]
	local panel = MenuBasket.new(K)
	eq(panel.change(tower, 2), false, "no multi-step add")
	eq(panel.change(tower, 1), true, "first tower")
	eq(panel.canAdd(tower), false, "tower at capacity")
	eq(panel.change(tower, 1), false, "second tower")
	eq(panel.change("Soju", 1), true, "another drink")
	local real = MenuRules.new(MenuData, MenuData.items, K)
	local basket = panel.take()
	truthy(real.basket(basket, place), "mixed order")
	basket[tower] = 2
	eq(select(2, real.basket(basket, place)), MenuRules.Reason.TooMany, "second tower rejected")
end)

test("Kit: the rules run on Kit's own limits", function()
	local real = MenuRules.new(MenuData, MenuData.items, K)
	local first = MenuData.items[1].key
	truthy(real.basket({ [first] = K.MaxPerItem }, K.DefaultPlace), "a full line of one item")
	eq(select(2, real.basket({ [first] = K.MaxPerItem + 1 }, K.DefaultPlace)), MenuRules.Reason.TooMany, "over")
	local limiter = real.limiter()
	truthy(limiter.allow({}, "Order", 0), "an order")
	truthy(real.tableKey(string.rep("k", K.MaxKeyLength)), "a longest key")
end)

test("MenuData.barMakes: a bar makes the drinks at its own place, the cart and the jeongja everything; food at the other bars and the grill stays the kitchen's", function()
	local soju, corn = MenuData.find(MenuData.items, "Soju"), MenuData.find(MenuData.items, "StageCornDogs")
	local tea = MenuData.find(MenuData.items, "PineCloudTeaSet")
	local jeongja = Kit.SkyGarden.Place
	for _, place in { "GlassBar", "Umbra", "Eclipse", "Cart", jeongja } do
		eq(MenuData.barMakes(soju, place, K), true, "soju at " .. place)
		eq(MenuData.barMakes(corn, place, K), place == "Cart" or place == jeongja, "corn dogs at " .. place)
	end
	-- every item on the cart's menu is the cart bartender's (answer 19), and every item on the jeongja's the park's tea
	-- attendant's (brief 67): none of the jeongja's orders reaches the kitchen
	for _, place in { "Cart", jeongja } do
		for _, it in MenuData.items do
			if table.find(it.places, place) then
				eq(MenuData.barMakes(it, place, K), true, it.key .. " at " .. place)
			end
		end
	end
	for _, place in { "Grill", "Trench" } do
		eq(MenuData.barMakes(soju, place, K), false, "soju at " .. place)
	end
	eq(MenuData.barMakes(tea, jeongja, K), true, "the jeongja's tea is the tea attendant's")
	eq(MenuData.barMakes(soju, nil, K), false, "no place")
	-- every item a bar makes is a drink (but at a bar that makes everything), and the kitchen routes its class to the
	-- same bar (Kit.Food.Kitchen.Bar)
	local bar = Kit.Food.Kitchen.Bar
	for _, it in MenuData.items do
		for _, place in it.places do
			local makes = MenuData.barMakes(it, place, K)
			eq(makes, bar.Places[place] == true
				and (bar.All[place] == true or bar.Classes[Kit.Food.Table.KitchenClass[it.class]] == true),
				it.key .. " at " .. place)
			if makes and not bar.All[place] then
				eq(it.category == "DRINKS" or it.class == "Drink", true, it.key .. " is a drink")
			end
		end
	end
end)

test("Kit.Food.Menu.PlaceNames: every place has its title-row words, in capitals, ASCII, no middle dot", function()
	for _, place in string.split(K.Places, ",") do
		local name = K.PlaceNames[place]
		eq(type(name), "string", "words for " .. place)
		eq(string.upper(name), name, place .. "'s words in capitals")
		for _, c in utf8.codes(name) do
			truthy(c < 128, place .. "'s words are ASCII (no middle dot)")
		end
	end
end)

-- ---------------------------------------------------------------- open-items caps (brief 22 item 30)
local function open(player, all, seated)
	return { player = player, table = all, seated = seated }
end

test("MenuData.caps: the player's cap, and the table's per seated diner", function()
	local mine, all = MenuData.caps(1, V)
	eq(mine, V.MaxOpenPerPlayer, "the player's")
	eq(all, V.MaxOpenPerDiner, "one diner")
	eq(select(2, MenuData.caps(3, V)), 3 * V.MaxOpenPerDiner, "three diners")
	eq(select(2, MenuData.caps(0, V)), 0, "nobody seated: nothing fits")
end)

test("MenuData.full: at the player's cap, over it, and freed on delivery", function()
	local cap = V.MaxOpenPerPlayer
	eq(MenuData.full(cap, open(0, 0, 6), V), nil, "a basket up to the cap fits")
	eq(MenuData.full(1, open(cap - 1, cap - 1, 6), V), nil, "the last item to the cap fits")
	eq(MenuData.full(1, open(cap, cap, 6), V), MenuData.Reason.PlayerFull, "one over the cap")
	eq(MenuData.full(2, open(cap - 1, cap - 1, 6), V), MenuData.Reason.PlayerFull, "a basket over the cap")
	-- a delivered tray frees its items: the open count drops and the same basket fits
	eq(MenuData.full(2, open(cap - 2, cap - 2, 6), V), nil, "freed by a delivery")
end)

test("MenuData.full: the table's cap follows its seated diners", function()
	local per = V.MaxOpenPerDiner
	-- one diner: the table's cap is one diner's share, under the player's cap
	eq(MenuData.full(1, open(0, per, 1), V), MenuData.Reason.TableFull, "one diner, the table full")
	eq(MenuData.full(1, open(0, per - 1, 1), V), nil, "one diner, one item left")
	-- a second diner sits: the same table has twice the room
	eq(MenuData.full(1, open(0, per, 2), V), nil, "a second diner doubles it")
	eq(MenuData.full(1, open(0, 2 * per, 2), V), MenuData.Reason.TableFull, "two diners, full")
	eq(MenuData.full(per, open(0, per, 2), V), nil, "two diners, a basket to the cap")
	eq(MenuData.full(per + 1, open(0, per, 2), V), MenuData.Reason.TableFull, "two diners, a basket over")
	-- a diner stands: the cap drops with them, and what is open may now be over it
	eq(MenuData.full(1, open(0, 2 * per - 1, 1), V), MenuData.Reason.TableFull, "a diner left")
	-- the player's cap answers first when both are passed
	eq(MenuData.full(1, open(V.MaxOpenPerPlayer, per, 1), V), MenuData.Reason.PlayerFull, "both: the player's")
end)

test("MenuData.held: ORDER's reason, for the basket or for one more item while it is empty", function()
	local cap = V.MaxOpenPerPlayer
	eq(MenuData.held({}, open(0, 0, 2), V), nil, "an empty basket with room: not held")
	eq(MenuData.held({}, open(cap, cap, 2), V), MenuData.Reason.PlayerFull, "empty, at the player's cap: wait")
	eq(MenuData.held({}, open(0, 2 * V.MaxOpenPerDiner, 2), V), MenuData.Reason.TableFull, "empty, the table full")
	eq(MenuData.held({ Broth = 2 }, open(cap - 2, cap - 2, 2), V), nil, "a basket to the cap goes")
	eq(MenuData.held({ Broth = 2 }, open(cap - 1, cap - 1, 2), V), MenuData.Reason.PlayerFull, "a basket over")
end)

test("MenuData.open: whole counts of none or more, as a copy", function()
	local o = open(1, 2, 3)
	local clean = MenuData.open(o)
	truthy(clean and clean ~= o, "a copy")
	eq(clean and clean.table, 2, "the table's")
	eq(MenuData.open(nil), nil, "nil")
	eq(MenuData.open(open(1, 2)), nil, "no seated")
	eq(MenuData.open(open(-1, 2, 3)), nil, "negative")
	eq(MenuData.open(open(1.5, 2, 3)), nil, "fractional")
	eq(MenuData.open(open("1", 2, 3)), nil, "a string")
end)

test("MenuRules.basket: the open-items caps when the counts are given", function()
	local cap = V.MaxOpenPerPlayer
	truthy(rules.basket({ Broth = 2 }, "Grill", nil, open(cap - 2, cap - 2, 2)), "at the player's cap")
	eq(select(2, rules.basket({ Broth = 2 }, "Grill", nil, open(cap - 1, cap - 1, 2))), MenuRules.Reason.PlayerFull,
		"over the player's cap")
	eq(select(2, rules.basket({ Broth = 1 }, "Grill", nil, open(0, V.MaxOpenPerDiner, 1))), MenuRules.Reason.TableFull,
		"the table full")
	truthy(rules.basket({ Broth = 1 }, "Grill", nil, open(0, V.MaxOpenPerDiner, 2)), "a second diner seated")
	truthy(rules.basket({ Broth = 2 }, "Grill", nil, open(cap - 3, cap - 3, 2)), "freed on delivery")
	truthy(rules.basket({ Broth = 3 }, "Grill"), "no counts: no caps")
	eq(MenuRules.Reason.PlayerFull, MenuData.Reason.PlayerFull, "one reason for both sides")
	eq(MenuRules.Reason.TableFull, MenuData.Reason.TableFull, "one reason for both sides")
	truthy(not pcall(rules.basket, { Broth = 1 }, "Grill", nil, { player = 0 }), "bad counts are the server's fault")
end)

-- ---------------------------------------------------------------- the step words (brief 22 item 31)
local STEP_ITEMS = {
	item("Tea", "SOUP", "Drink"),
	item("Belly", "MEAT", "MeatThin"),
	item("Broth", "SOUP", "Stew"),
	item("Pudding", "SOUP", "Dessert"),
}

test("MenuData.step: each kind's own word", function()
	eq(MenuData.step(STEP_ITEMS, { Tea = 2 }, V), "Pouring", "a drink")
	eq(MenuData.step(STEP_ITEMS, { Belly = 1 }, V), "Preparing", "a raw cut")
	eq(MenuData.step(STEP_ITEMS, { Broth = 1 }, V), "Cooking", "a stew")
	eq(MenuData.step(STEP_ITEMS, { Pudding = 1 }, V), "Preparing", "a dessert")
	eq(MenuData.step(STEP_ITEMS, {}, V), nil, "nothing")
end)

test("MenuData.step: a mixed order shows its slowest item's word", function()
	eq(MenuData.step(STEP_ITEMS, { Tea = 3, Belly = 1 }, V), "Preparing", "a drink and a cut: the cut")
	eq(MenuData.step(STEP_ITEMS, { Tea = 1, Belly = 1, Broth = 1 }, V), "Cooking", "and a stew: the stew")
	-- the stew and the dessert finish together (one Pace): the later step in Steps wins, whichever is listed first
	eq(MenuData.step(STEP_ITEMS, { Pudding = 1, Broth = 1 }, V), "Cooking", "a tie: the later step")
	eq(MenuData.step(STEP_ITEMS, { Tea = 1, Pudding = 5 }, V), "Preparing", "a drink and a dessert: the dessert")
end)

test("MenuRules.orders: each order carries its step", function()
	local clean = rules.orders({ { id = 1, items = { Broth = 1, Belly = 1 }, state = "Cooking" },
		{ id = 2, items = { Belly = 2 }, state = "Sent" }, { id = 3, items = {}, state = "Cooking" } }) :: any
	eq(clean[1].step, "Cooking", "a stew and a cut")
	eq(clean[2].step, "Preparing", "a cut")
	eq(clean[3].step, nil, "no items, no step")
end)

test("Kit: every item's step is its kind's (drinks pouring; cuts, sets, desserts, banchan preparing; plates, stews cooking)", function()
	local want = { Drink = "Pouring", Banchan = "Preparing", MeatThin = "Preparing", MeatThick = "Preparing",
		Set = "Preparing", Dessert = "Preparing", Plate = "Cooking", Stew = "Cooking" }
	for _, it in MenuData.items do
		eq(it.step, want[it.class], it.key .. "'s step")
	end
	eq(MenuData.find(MenuData.items, "RefillBanchan").step, "Preparing", "the banchan refill")
	eq(MenuData.find(MenuData.items, "ChampagneTower").step, "Pouring", "the tower")
end)

test("Kit: Pace follows the kitchen: cooked lane after fast, then cook and plate times; a dessert with the plates", function()
	local P = K.Pace
	truthy(P.Drink < P.Banchan, "a drink before the banchan (both fast lane)")
	truthy(P.Banchan < P.MeatThin and P.Banchan < P.Set, "the fast lane before the cooked")
	eq(P.MeatThin, P.MeatThick, "the cuts alike")
	eq(P.MeatThin, P.Set, "a set like a cut")
	truthy(P.MeatThick < P.Plate, "meat before a plate")
	eq(P.Dessert, P.Plate, "a dessert is a plate to the kitchen")
	truthy(P.Plate < P.Stew, "the stew last")
	for _, class in string.split(K.Classes, ",") do
		eq(type(P[class]), "number", "a pace for " .. class)
	end
end)

test("Kit: a real mixed order's word", function()
	local real = MenuData.items
	eq(MenuData.step(real, { Soju = 2, Beer = 1 }, K), "Pouring", "drinks")
	eq(MenuData.step(real, { Soju = 2, RefillBanchan = 1 }, K), "Preparing", "drinks and the refill (the fast lane)")
	eq(MenuData.step(real, { Samgyeopsal = 2, MoonlightSet = 1 }, K), "Preparing", "cuts and a set")
	eq(MenuData.step(real, { Samgyeopsal = 2, KimchiJjigae = 1 }, K), "Cooking", "a cut and a stew")
	eq(MenuData.step(real, { Hotteok = 1, Japchae = 1 }, K), "Cooking", "a dessert and a plate together")
	eq(MenuData.step(real, { Hotteok = 2, Bulgogi = 1 }, K), "Preparing", "a dessert and a cut")
end)

test("Kit: the open-items caps (24 a player, 24 a diner: 144 at a full 6-top)", function()
	eq(K.MaxOpenPerPlayer, 24, "the player's")
	eq(select(2, MenuData.caps(Kit.Food.Table.LargeSeats, K)), 144, "a full 6-top")
	truthy(K.MaxPerOrder <= K.MaxOpenPerPlayer, "a full order fits an empty slate")
	local real = MenuRules.new(MenuData, MenuData.items, K)
	local first = MenuData.items[1].key
	truthy(real.basket({ [first] = 4 }, K.DefaultPlace, nil, open(K.MaxOpenPerPlayer - 4, 0, 1)), "to the cap")
	eq(select(2, real.basket({ [first] = 4 }, K.DefaultPlace, nil, open(K.MaxOpenPerPlayer - 3, 0, 1))),
		MenuRules.Reason.PlayerFull, "over the cap")
end)

test("Kit: the toast's words (no silent refusals): every request refusal has words, in capitals, no middle dot", function()
	local words = K.Notice
	truthy(type(words.Refused) == "string", "the fallback")
	for _, reason in { "TooSoon", "NotHere", "Locked", "WrongPlace", "PlayerFull", "TableFull" } do
		truthy(type(words[MenuRules.Reason[reason]]) == "string", "words for " .. reason)
	end
	eq(words.TooSoon, K.GiftWordTooSoon, "a gift too soon reads as an order too soon")
	eq(words.PlayerFull, K.HeldWordPlayerFull, "the panel's own words")
	for key, reason in MenuRules.Reason do
		eq(reason, key, "a reason is its own key")
	end
	for reason, text in words do
		eq(text, string.upper(text), reason .. " in capitals")
		truthy(not string.find(text, "\u{00B7}", 1, true), reason .. " has no middle dot")
	end
	eq(K.NoticeGap, Kit.Profile.Client.ToastSeconds, "quiet as long as a toast shows")
	for _, kind in MenuRules.KIND do
		truthy(type(K[kind .. "Gap"]) == "number", "the limiter's " .. kind .. " has a gap")
	end
end)

-- ---------------------------------------------------------------- the kept basket (brief 22 item 35)
test("the kept basket: kept over a close, shown again at its table, emptied at another or at the meal's end", function()
	local kept = MenuData.kept()
	local basket = MenuData.keepOpen(kept, "T1")
	eq(next(basket), nil, "a first open is empty")
	basket.Broth = 2
	-- the panel closed (left the seat) and opened again at the same table: the same basket, its items kept
	eq(MenuData.keepOpen(kept, "T1"), basket, "the same table keeps the basket table")
	eq(basket.Broth, 2, "its items kept")
	-- another table: empty, and the panel's reference still the basket it fills
	eq(MenuData.keepOpen(kept, "T2"), basket, "one basket table throughout")
	eq(next(basket), nil, "another table starts empty")
	basket.Kimchi = 1
	-- the meal is over (OpenMenu nil): nothing kept, and the same table then starts empty
	MenuData.keepEnd(kept)
	eq(kept.key, nil, "no table kept")
	eq(next(basket), nil, "the meal's end empties it")
	basket.Kimchi = 1
	MenuData.keepEnd(kept)
	MenuData.keepOpen(kept, "T2")
	eq(next(basket), nil, "the meal's table after its end starts empty")
end)

test("the kept basket follows a moved place (a SWITCH): kept at the new table; one kept elsewhere is left alone", function()
	local kept = MenuData.kept()
	local basket = MenuData.keepOpen(kept, "A")
	basket.Broth = 2
	MenuData.keepMove(kept, "A", "B")
	eq(kept.key, "B", "kept at the new table")
	eq(MenuData.keepOpen(kept, "B"), basket, "the same basket")
	eq(basket.Broth, 2, "its items kept")
	MenuData.keepMove(kept, "C", "D")
	eq(kept.key, "B", "a move from another table leaves it")
	eq(basket.Broth, 2)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
