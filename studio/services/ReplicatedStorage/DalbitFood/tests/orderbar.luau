-- Offline test of the MENU panel's ORDER bar and YOUR ORDERS rules (brief 36 panel 10): the pure modules
-- studio/services/ReplicatedStorage/DalbitFood/OrderBarRules.luau (the rails' fill, the counters, ORDER's words, the
-- bar's boxes) and studio/services/ReplicatedStorage/DalbitFood/MenuOrderRules.luau (an order's line and word, the
-- list's plan with its highlighted lines). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/orderbar.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own vocabulary and sizes (V), so the expectations don't move when Kit's are tuned.
local MenuOrderRules = require("../MenuOrderRules")
local OrderBarRules = require("../OrderBarRules")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the test's own Kit.Food.Menu
local V = {
	MaxOpenPerPlayer = 24,
	MaxOpenPerDiner = 24,
	OpenPlayerFormat = "YOU %d / %d",
	OpenTableFormat = "TABLE %d / %d",
	OrderEmptyText = "ORDER",
	OrderOneFormat = "ORDER %d ITEM",
	OrderItemsFormat = "ORDER %d ITEMS",
	HeldWordPlayerFull = "YOUR SHARE IS FULL",
	HeldWordTableFull = "TABLE FULL",
	PanelWidth = 440,
	PanelPadding = 20,
	SectionGap = 16,
	RowGap = 8,
	LabelHeight = 16,
	ChipHeight = 36,
	OrderRailHeight = 4,
	States = "Sent,Cooking,ChefPlate,OnItsWay",
	StepState = "Cooking",
	StateSent = "SENT",
	StateChefPlate = "CHEF'S PLATE",
	StateOnItsWay = "ON ITS WAY",
	StepPouring = "POURING",
	StepCooking = "COOKING",
	OrderLineFormat = "%d X %s",
	OrderLineSeparator = ", ",
	MoreFormat = "+%d MORE",
}

local ITEMS = {
	{ key = "pork", name = "SAMGYEOPSAL" },
	{ key = "beef", name = "HANWOO RIBEYE" },
	{ key = "soju", name = "SOJU" },
} :: any

-- ---------------------------------------------------------------- OrderBarRules
test("a rail's fill is count of cap, within 0 to 1", function()
	near(OrderBarRules.fraction(4, 24), 4 / 24, "YOU 4 / 24")
	near(OrderBarRules.fraction(9, 144), 9 / 144, "TABLE 9 / 144")
	eq(OrderBarRules.fraction(0, 24), 0, "empty")
	eq(OrderBarRules.fraction(24, 24), 1, "at the cap")
	eq(OrderBarRules.fraction(30, 24), 1, "past the cap stays full")
	eq(OrderBarRules.fraction(-1, 24), 0, "never below empty")
	eq(OrderBarRules.fraction(3, 0), 0, "no cap: empty")
end)

test("the counters: the basket over the open items, lit at the cap", function()
	eq(OrderBarRules.counters(V, nil, 3), nil, "nothing before the server sent the open items")
	local c = OrderBarRules.counters(V, { player = 1, table = 6, seated = 6 }, 3)
	assert(c ~= nil, "counters")
	eq(c.you.text, "YOU 4 / 24", "YOU's words")
	eq(c.table.text, "TABLE 9 / 144", "TABLE's words: MaxOpenPerDiner for each diner seated")
	near(c.you.fill, 4 / 24, "YOU's rail")
	near(c.table.fill, 9 / 144, "TABLE's rail")
	eq(c.you.lit, false, "YOU at rest under its cap")
	eq(c.table.lit, false, "TABLE at rest under its cap")
	local full = OrderBarRules.counters(V, { player = 20, table = 20, seated = 1 }, 4)
	assert(full ~= nil, "counters")
	eq(full.you.lit, true, "YOU lit at its cap")
	eq(full.table.lit, true, "TABLE lit at its cap")
	eq(full.you.fill, 1, "a full rail at the cap")
end)

test("ORDER's words: empty, one item, more, and held", function()
	eq(OrderBarRules.orderWord(V, 0, nil), "ORDER", "an empty basket")
	eq(OrderBarRules.orderWord(V, 1, nil), "ORDER 1 ITEM", "one item")
	eq(OrderBarRules.orderWord(V, 3, nil), "ORDER 3 ITEMS", "three items")
	eq(OrderBarRules.orderWord(V, 3, "PlayerFull"), "YOUR SHARE IS FULL", "held by the player's cap")
	eq(OrderBarRules.orderWord(V, 0, "TableFull"), "TABLE FULL", "held by the table's cap")
end)

test("the bar's boxes: two counter columns, ORDER across, two halves", function()
	local b = OrderBarRules.layout(V)
	eq(b.innerW, 400, "inside PanelPadding")
	eq(2 * b.columnW + V.SectionGap, b.innerW, "the counters' columns SectionGap apart across the bar")
	eq(2 * b.halfW + V.RowGap, b.innerW, "CHECK and JOIN RowGap apart across the bar")
	eq(b.counterH, 16 + 8 + 4, "a counter: words, RowGap, rail")
	eq(b.buttonsH, 36 + 8 + 36, "ORDER, RowGap, the halves")
	eq(b.height, b.counterH + 16 + b.buttonsH, "the bar: counters, SectionGap, buttons")
end)

-- ---------------------------------------------------------------- MenuOrderRules
test("an order's word: its state's, or its step's in the step state", function()
	eq(MenuOrderRules.word(V, { id = 1, items = {}, state = "Sent" }), "SENT", "a state")
	eq(MenuOrderRules.word(V, { id = 1, items = {}, state = "Cooking", step = "Pouring" }), "POURING", "a step")
	eq(
		MenuOrderRules.word(V, { id = 1, items = {}, state = "OnItsWay", step = "Pouring" }),
		"ON ITS WAY",
		"a step only in the step state"
	)
	eq(MenuOrderRules.word(V, { id = 1, items = {}, state = "Unknown" }), "", "no word")
end)

test("an order's line: the first item in the menu's order and +N MORE", function()
	eq(
		MenuOrderRules.line(V, ITEMS, { id = 1, items = { soju = 1, pork = 2 }, state = "Sent" }),
		"2 X SAMGYEOPSAL, +1 MORE",
		"two kinds"
	)
	eq(MenuOrderRules.line(V, ITEMS, { id = 1, items = { soju = 1 }, state = "Sent" }), "1 X SOJU", "one kind")
end)

test("the plan: a changed line highlighted, once", function()
	local last = {}
	local entries =
		{ { id = 7, items = { pork = 2 }, state = "Sent" }, { id = 8, items = { soju = 1 }, state = "Sent" } }
	local first = MenuOrderRules.plan(V, ITEMS, entries, false, last)
	eq(#first.lines, 2, "a line per order")
	eq(first.lines[1].changed, false, "a new order is not highlighted")
	eq(first.message, false, "no message before the check")
	eq(first.empty, false, "not empty")
	eq(last[7], "Sent", "the state shown is kept")
	entries[1] = { id = 7, items = { pork = 2 }, state = "Cooking", step = "Cooking" }
	local second = MenuOrderRules.plan(V, ITEMS, entries, false, last)
	eq(second.lines[1].changed, true, "its state changed: highlighted")
	eq(second.lines[1].state, "COOKING", "its step's word")
	eq(second.lines[2].changed, false, "the other line at rest")
	local third = MenuOrderRules.plan(V, ITEMS, entries, false, last)
	eq(third.lines[1].changed, false, "shown again unchanged: at rest")
end)

test("the plan after the check: the message, then NO OPEN ORDERS", function()
	local p = MenuOrderRules.plan(V, ITEMS, {}, true, {})
	eq(p.message, true, "THANK YOU and 0 WON lead")
	eq(#p.lines, 0, "no line")
	eq(p.empty, true, "NO OPEN ORDERS under the message")
	local before = MenuOrderRules.plan(V, ITEMS, nil, false, {})
	eq(before.empty, true, "nothing sent yet: NO OPEN ORDERS")
	eq(before.message, false, "no message")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
