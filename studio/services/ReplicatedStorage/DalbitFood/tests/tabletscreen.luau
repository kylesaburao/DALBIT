--!strict
-- Offline tests for the tablet's screen (ReplicatedStorage/DalbitFood/TabletScreen.luau; brief 22 item 44) and the grill
-- sides on the menu (MenuData's GRILL_SIDE items, brief 31 F2). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/tabletscreen.luau
-- The words are the tests' own (not Kit's), so the expectations don't move when Kit is tuned. It prints one line per
-- test and ends with the totals; it exits with an error when a test fails.
local TabletScreen = require("../TabletScreen")
local MenuData = require("../MenuData")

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
local function lines(got: { string }, want: { string }, what: string)
	eq(#got, #want, what .. ": lines")
	for i, w in want do
		eq(got[i], w, what .. ": line " .. i)
	end
end

local W = { TableFormat = "T-%s", Menu = "MNU", OnItsWay = "COMING", ThankYou = "THANKS" }
local CW = {
	TableFormat = "T-%s",
	Menu = "MNU",
	OnItsWay = "COMING",
	ThankYou = "THANKS",
	Wordmark = "MARK",
	TapToOrder = "TAP",
	Total = "ZERO",
}
local S = TabletScreen.SCREEN
local G = TabletScreen.GLYPH

-- ---------------------------------------------------------------- the screen
test("Menu: TABLE n over MENU, one row each", function()
	lines(TabletScreen.lines(S.Menu, 12, W), { "T-12", "MNU" }, "table 12")
	lines(TabletScreen.lines(S.Menu, "7", W), { "T-7", "MNU" }, "a number as text")
end)

test("Menu with no number: MENU alone", function()
	lines(TabletScreen.lines(S.Menu, nil, W), { "MNU" }, "none")
	lines(TabletScreen.lines(S.Menu, 0, W), { "MNU" }, "zero is no number")
	lines(TabletScreen.lines(S.Menu, 2.5, W), { "MNU" }, "not a whole number")
	lines(TabletScreen.lines(S.Menu, "", W), { "MNU" }, "an empty name")
end)

test("OnItsWay and ThankYou: one row, the number not shown", function()
	lines(TabletScreen.lines(S.OnItsWay, 12, W), { "COMING" }, "on its way")
	lines(TabletScreen.lines(S.ThankYou, 12, W), { "THANKS" }, "thank you")
end)

test("an unknown or missing screen shows Menu's", function()
	lines(TabletScreen.lines(nil, 3, W), { "T-3", "MNU" }, "nil")
	lines(TabletScreen.lines("Closed", nil, W), { "MNU" }, "not a screen")
	eq(TabletScreen.isScreen("Closed"), false, "isScreen: not one")
	eq(TabletScreen.isScreen(nil), false, "isScreen: nil")
end)

test("SCREEN and ATTR: the contract's names (interfaces.md C8)", function()
	eq(S.Menu, "Menu")
	eq(S.OnItsWay, "OnItsWay")
	eq(S.ThankYou, "ThankYou")
	for _, value in { S.Menu, S.OnItsWay, S.ThankYou } do
		eq(TabletScreen.isScreen(value), true, "isScreen " .. value)
	end
	eq(TabletScreen.ATTR.Screen, "Screen")
	eq(TabletScreen.ATTR.TableNumber, "TableNumber")
end)

-- ---------------------------------------------------------------- the screen's content (brief 36 panel 12)
test("content Menu: header with TABLE n, the meat glyph, the lit button and the hint", function()
	local c = TabletScreen.content(S.Menu, 12, "IGNORED", CW)
	eq(c.screen, S.Menu, "screen")
	eq(c.wordmark, "MARK", "wordmark")
	eq(c.tableName, "T-12", "table")
	eq(c.glyph, G.Meat, "glyph")
	eq(c.button, "MNU", "button")
	eq(c.hint, "TAP", "hint")
	eq(c.message, nil, "no message")
	eq(c.sub, nil, "no order line on the menu prompt")
	eq(c.figure, nil, "no figure")
end)

test("content OnItsWay: the cloche, the message and the order line", function()
	local c = TabletScreen.content(S.OnItsWay, 7, "2 X SAMGYEOPSAL", CW)
	eq(c.screen, S.OnItsWay, "screen")
	eq(c.tableName, "T-7", "table")
	eq(c.glyph, G.Cloche, "glyph")
	eq(c.message, "COMING", "message")
	eq(c.sub, "2 X SAMGYEOPSAL", "order line")
	eq(c.button, nil, "no button")
	eq(c.hint, nil, "no hint")
end)

test("content OnItsWay with no order line leaves the sub-line out", function()
	eq(TabletScreen.content(S.OnItsWay, 7, nil, CW).sub, nil, "nil")
	eq(TabletScreen.content(S.OnItsWay, 7, "", CW).sub, nil, "empty")
	eq(TabletScreen.content(S.OnItsWay, 7, 3, CW).sub, nil, "not a string")
end)

test("content ThankYou: the message over the figure, no glyph", function()
	local c = TabletScreen.content(S.ThankYou, 12, "2 X SAMGYEOPSAL", CW)
	eq(c.screen, S.ThankYou, "screen")
	eq(c.message, "THANKS", "message")
	eq(c.figure, "ZERO", "figure")
	eq(c.glyph, nil, "no glyph")
	eq(c.sub, nil, "no order line")
end)

test("content ThankYou with a summary page: its title over its rows, no figure", function()
	local page = { title = "SUM", rows = { { label = "A", value = "1" } } }
	local c = TabletScreen.content(S.ThankYou, 12, nil, CW, page)
	eq(c.message, "SUM", "title")
	eq(c.rows, page.rows, "rows")
	eq(c.figure, nil, "no figure")
	eq(TabletScreen.content(S.Menu, 12, nil, CW, page).rows, nil, "other screens ignore a page")
end)

test("pages: rows in pages of perPage, in order; none for no rows", function()
	local rows = {}
	for i = 1, 5 do
		table.insert(rows, { label = "L" .. i, value = tostring(i) })
	end
	local pages = TabletScreen.pages(rows, 2)
	eq(#pages, 3, "three pages")
	eq(#pages[1], 2, "first")
	eq(pages[3][1].label, "L5", "the last page holds the remainder")
	eq(#TabletScreen.pages({}, 2), 0, "no rows, no page")
end)

test("pageAt and nextPageIn: a new page every `seconds`, wrapping, never before the write", function()
	-- catches a page that skips at a boundary, never wraps, or starts on the wrong page for a late joiner
	eq(TabletScreen.pageAt(100, 100, 4, 3), 1, "at the write")
	eq(TabletScreen.pageAt(103.9, 100, 4, 3), 1, "just before the boundary")
	eq(TabletScreen.pageAt(104, 100, 4, 3), 2, "the boundary belongs to the later page")
	eq(TabletScreen.pageAt(112, 100, 4, 3), 1, "wraps after the last page")
	eq(TabletScreen.pageAt(50, 100, 4, 3), 1, "a clock before the write shows the first")
	eq(TabletScreen.pageAt(130, 100, 4, 1), 1, "one page stays")
	eq(TabletScreen.nextPageIn(101, 100, 4), 3, "three seconds to go")
	eq(TabletScreen.nextPageIn(104, 100, 4), 4, "on a boundary the next is a whole page away")
end)

test("content: no number leaves TABLE n out; an unknown screen shows Menu's", function()
	local c = TabletScreen.content(S.ThankYou, nil, nil, CW)
	eq(c.tableName, nil, "no number")
	eq(c.wordmark, "MARK", "the wordmark stays")
	local u = TabletScreen.content("Closed", 0, nil, CW)
	eq(u.screen, S.Menu, "unknown is Menu")
	eq(u.button, "MNU", "Menu's button")
	eq(u.tableName, nil, "zero is no number")
end)

test("ATTR.OrderLine and GLYPH: their names", function()
	eq(TabletScreen.ATTR.OrderLine, "OrderLine")
	eq(G.Meat, "Meat")
	eq(G.Cloche, "Cloche")
end)

-- ---------------------------------------------------------------- the grill sides on the menu
local V = { Categories = "GRILL,PLATES", Classes = "Set,MeatThin", Places = "Grill,Trench", Steps = "Preparing" }

test("GRILL: garlic and mushrooms, one item each, Set-class sides at the grill tables", function()
	local found = {}
	for _, it in MenuData.items do
		if it.grill ~= nil then
			eq(found[it.grill], nil, "one item per side " .. it.grill)
			found[it.grill] = it
			eq(it.category, "GRILL", it.key .. "'s tab")
			eq(it.class, "Set", it.key .. "'s class: prepared raw on the line")
			eq(it.meat, nil, it.key .. " is no meat")
			eq(it.step, "Preparing", it.key .. "'s step")
			eq(table.concat(it.places, ","), "Grill,Trench", it.key .. ": only where there is a grill")
		end
	end
	eq(found[MenuData.GRILL_SIDE.Garlic] ~= nil, true, "a garlic item")
	eq(found[MenuData.GRILL_SIDE.Mushroom] ~= nil, true, "a mushroom item")
end)

test("check: a grill side must be one of GRILL_SIDE", function()
	local base = {
		key = "X",
		name = "X",
		english = "X",
		category = "GRILL",
		class = "Set",
		places = { "Grill" },
		glyph = "grate",
		step = "Preparing",
	}
	local good = table.clone(base) :: any
	good.grill = MenuData.GRILL_SIDE.Mushroom
	eq((MenuData.check(good, V)), true, "a known side")
	local bad = table.clone(base) :: any
	bad.grill = "Corn"
	eq((MenuData.check(bad, V)), false, "an unknown side")
	eq((MenuData.check(base, V)), true, "no side at all")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
