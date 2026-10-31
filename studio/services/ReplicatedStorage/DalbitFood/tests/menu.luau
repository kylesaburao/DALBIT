-- Offline tests for the menu (phase 6b1, decisions 3 and 38): the pure modules
-- studio/services/ReplicatedStorage/DalbitFood/MenuData.luau (the item schema, listing by category, a basket's shape)
-- and studio/services/ServerScriptService/DalbitFood/MenuRules.luau (a table's key, a basket against the limits and the
-- place, the orders list, the per-player rate limit), and Kit.Food.Menu as published. Plan.luau and Kit.luau are
-- passed in as source text and loaded in a shim environment (as studio/player/tests/events.luau's). Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/menu.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own vocabulary and limits (V, ITEMS), so the expectations don't move when Kit's are tuned; Kit's own are
-- checked at the end.
local MenuData = require("../MenuData")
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
local V = {
	Categories = "SOUP,MEAT", Classes = "Stew,MeatThin", Places = "Grill,Trench", States = "Sent,Cooking,OnItsWay",
	MaxPerItem = 3, MaxLines = 2, MaxPerOrder = 4, MaxKeyLength = 8, OrderGap = 2, RefillGap = 10, CheckGap = 10,
}
local function item(key, category, class, places)
	return { key = key, name = string.upper(key), english = "ENGLISH " .. string.upper(key), category = category,
		class = class, places = places or { "Grill" } }
end
local ITEMS = {
	item("Broth", "SOUP", "Stew"),
	item("Kimchi", "SOUP", "Stew", { "Grill", "Trench" }),
	item("Belly", "MEAT", "MeatThin", { "Trench" }),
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

test("MenuData.categories: the vocabulary's, in order", function()
	local c = MenuData.categories(V)
	eq(#c, 2, "count")
	eq(c[1], "SOUP", "first")
	eq(c[2], "MEAT", "second")
end)

test("MenuData.list: by category in the list's order, and by place", function()
	local soup = MenuData.list(ITEMS, "SOUP")
	eq(#soup, 2, "two soups")
	eq(soup[1].key, "Broth", "list order 1")
	eq(soup[2].key, "Kimchi", "list order 2")
	eq(#MenuData.list(ITEMS, "MEAT"), 1, "one meat")
	eq(#MenuData.list(ITEMS, "FISH"), 0, "none in an unknown category")
	eq(#MenuData.list(ITEMS, "MEAT", "Grill"), 0, "the meat is not served at the grill")
	eq(#MenuData.list(ITEMS, "MEAT", "Trench"), 1, "the meat is served at the trench")
	eq(#MenuData.list(ITEMS, "SOUP", "Trench"), 1, "only one soup at the trench")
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
	truthy(limiter.allow(a, "Refill", 100.1), "a refill is its own kind")
	truthy(not limiter.allow(a, "Refill", 100.1 + V.RefillGap - 0.1), "a refill too soon")
	truthy(limiter.allow(a, "Refill", 100.1 + V.RefillGap), "a refill at its gap")
	truthy(limiter.allow(a, "Check", 100.2), "a check is its own kind")
	truthy(not limiter.allow(a, "Check", 101), "a check too soon")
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
test("Kit: the placeholder items are the vocabulary's: two to a category, unique keys, no real dish", function()
	local ok, why, where = MenuData.checkAll(MenuData.items, K)
	truthy(ok, "Kit's vocabulary: " .. tostring(why) .. " at " .. tostring(where))
	for _, category in MenuData.categories(K) do
		eq(#MenuData.list(MenuData.items, category, K.DefaultPlace), 2, category .. " has two items at the default place")
	end
	for _, it in MenuData.items do
		truthy(string.find(it.name, "^ITEM ") and it.english == "PLACEHOLDER", it.key .. " is a placeholder")
	end
end)

test("Kit: the words are upper-case ASCII with no middle dot; the lists and limits agree", function()
	-- the words the panel shows (every other string is a name or a list of names)
	local WORDS = { "Categories", "Title", "OrderFormat", "RefillText", "CheckText", "OrdersHeading", "NoOrders",
		"NoItems", "PlusText", "MinusText", "OrderLineFormat", "OrderLineSeparator", "StateSent", "StateCooking",
		"StateOnItsWay" }
	for _, name in WORDS do
		local value = K[name]
		eq(type(value), "string", "Kit.Food.Menu." .. name .. " is a text")
		local words = string.gsub(value, "%%%d*[ds]", "") -- a format's numbers and names stay as they are
		eq(string.upper(words), words, "Kit.Food.Menu." .. name .. " in capitals")
		for _, c in utf8.codes(value) do
			truthy(c < 128, "Kit.Food.Menu." .. name .. " has a non-ASCII character")
		end
	end
	local categories = MenuData.categories(K)
	eq(#categories % K.ChipColumns, 0, "the chips fill whole rows")
	truthy(K.MaxPerItem <= K.MaxPerOrder and K.MaxLines <= K.MaxPerOrder, "the limits agree")
	truthy(K.OrderGap > 0 and K.RefillGap > 0 and K.CheckGap > 0, "the rate gaps")
	truthy(K.PanelWidth % Kit.Display.Unit == 0 and K.PanelHeight % Kit.Display.Unit == 0, "the panel on the grid")
	for _, state in string.split(K.States, ",") do
		eq(type(K["State" .. state]), "string", "a word for " .. state)
	end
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
