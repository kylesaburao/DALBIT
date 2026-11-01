-- Offline test of the MENU panel's state (the pure module studio/services/ReplicatedStorage/DalbitFood/MenuState.luau):
-- opening and closing at a table, the gift modes, the server's Orders and Gifts (and what a Gifts update draws again),
-- when the list goes to its top, and the title's note tokens; the title row and send mode (MenuSend), the category tab
-- track with its ghost tab (MenuTabs, on MenuData's own items and tabs) and each menu glyph's drawn icon (MenuIcons, on
-- HudIconShapes' names).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudIconShapes = require("../../../../player/client/HudIconShapes")
local MenuData = require("../MenuData")
local MenuIcons = require("../MenuIcons")
local MenuSend = require("../MenuSend")
local MenuState = require("../MenuState")
local MenuTabs = require("../MenuTabs")

local Mode, Note = MenuState.Mode, MenuState.Note
local Action, List = MenuSend.Action, MenuSend.List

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

local PLACE, OTHER_PLACE, FIRST, SECOND = "placeA", "placeB", "cat1", "cat2"

-- ---------------------------------------------------------------- tests
test("a new state is closed and ordering", function()
	local S = MenuState.new(PLACE, FIRST)
	eq(S.tableKey, nil, "no table")
	eq(S.mode, Mode.Order, "ordering")
	eq(S.place, PLACE, "default place")
	eq(S.category, FIRST, "first category")
	eq(S.giftsOn, false, "gifts off")
	eq(MenuState.openHere(S), nil, "no open items")
end)

test("open and close at a table", function()
	local S = MenuState.new(PLACE, FIRST)
	MenuState.toggleSend(S)
	MenuState.note(S, "x")
	MenuState.openAt(S, "t1", OTHER_PLACE, "seat")
	eq(S.tableKey, "t1", "table")
	eq(S.place, OTHER_PLACE, "place")
	eq(S.where, "seat", "where")
	eq(S.mode, Mode.Order, "ordering on open")
	eq(S.note, nil, "no note on open")
	MenuState.pickGift(S, "item")
	MenuState.close(S)
	eq(S.tableKey, nil, "no table on close")
	eq(S.mode, Mode.Order, "ordering on close")
	eq(S.giftItem, nil, "no gift on close")
	eq(S.place, OTHER_PLACE, "the place stays until the next open")
end)

test("the server's Orders, by table", function()
	local S = MenuState.new(PLACE, FIRST)
	local open = { player = 1, table = 2, seated = 3 }
	MenuState.received(S, "t1", {}, true, open)
	eq(MenuState.openHere(S), nil, "closed: nothing here")
	MenuState.openAt(S, "t1", PLACE, nil)
	eq(MenuState.openHere(S), open, "open items at the open table")
	eq(S.checkedAt.t1, true, "checked")
	MenuState.openAt(S, "t2", PLACE, nil)
	eq(MenuState.openHere(S), nil, "another table's not sent yet")
end)

test("the gift modes", function()
	local S = MenuState.new(PLACE, FIRST)
	MenuState.toggleSend(S)
	eq(S.mode, Mode.GiftItem, "SEND starts a gift")
	MenuState.pickGift(S, "item")
	eq(S.mode, Mode.GiftTable, "an item picked: its table")
	eq(S.giftItem, "item", "the gift's item")
	MenuState.chooseCategory(S, SECOND)
	eq(S.mode, Mode.GiftItem, "a category goes back to the item")
	eq(S.category, SECOND, "the category")
	MenuState.chooseCategory(S, FIRST)
	eq(S.mode, Mode.GiftItem, "a category while picking the item stays there")
	MenuState.toggleSend(S)
	eq(S.mode, Mode.Order, "SEND lit cancels")
	eq(S.giftItem, nil, "no gift after a cancel")
	MenuState.pickGift(S, "item")
	MenuState.endGift(S)
	eq(S.mode, Mode.Order, "a gift sent: ordering")
end)

test("gift orders going off end a gift", function()
	local S = MenuState.new(PLACE, FIRST)
	local targets = { { key = "t9", name = "TABLE 9", seated = 2 } }
	MenuState.gifts(S, true, targets)
	eq(S.giftsOn, true, "on")
	eq(S.targets, targets, "targets")
	MenuState.toggleSend(S)
	MenuState.gifts(S, true, {})
	eq(S.mode, Mode.GiftItem, "still on: the gift goes on")
	MenuState.gifts(S, false, {})
	eq(S.mode, Mode.Order, "off: the gift ends")
end)

test("a Gifts update draws again only what it changed", function()
	local S = MenuState.new(PLACE, FIRST)
	local Redraw = MenuState.Redraw
	local nine = { { key = "t9", name = "TABLE 9", seated = 2 } }
	eq(MenuState.gifts(S, false, {}), Redraw.None, "off and no tables again: nothing")
	eq(MenuState.gifts(S, true, nine), Redraw.Title, "on: SEND shows")
	eq(
		MenuState.gifts(S, true, { { key = "t9", name = "TABLE 9", seated = 3 } }),
		Redraw.None,
		"ordering: a seat taken redraws nothing"
	)
	MenuState.toggleSend(S)
	eq(MenuState.gifts(S, true, nine), Redraw.None, "picking an item: the cards stay")
	MenuState.pickGift(S, "item")
	eq(
		MenuState.gifts(S, true, { { key = "t9", name = "TABLE 9", seated = 2 } }),
		Redraw.None,
		"the same tables: nothing"
	)
	eq(
		MenuState.gifts(S, true, { { key = "t9", name = "TABLE 9", seated = 4 } }),
		Redraw.Targets,
		"a seated count: the tables"
	)
	eq(MenuState.gifts(S, true, {}), Redraw.Targets, "a table gone: the tables")
	eq(MenuState.gifts(S, false, {}), Redraw.All, "off while picking a table: back to the cards")
	eq(S.mode, Mode.Order, "the gift ended")
	MenuState.gifts(S, true, nine)
	MenuState.toggleSend(S)
	eq(MenuState.gifts(S, false, nine), Redraw.Rows, "off while picking an item: the title and the cards' footers")
	eq(S.mode, Mode.Order, "that gift ended too")
	-- a gift sent, a second one's table being picked, then the first one's GIFT SENT: its row shows, not the tables
	MenuState.gifts(S, true, nine)
	MenuState.toggleSend(S)
	MenuState.pickGift(S, "item")
	MenuState.sendGift(S, nine[1])
	MenuState.toggleSend(S)
	MenuState.pickGift(S, "item")
	MenuState.giftResult(S, true, "GIFT SENT")
	eq(MenuSend.list(S), List.Sent, "the sent gift's row shows")
	eq(MenuState.gifts(S, true, {}), Redraw.None, "a Gifts update leaves the sent gift's row")
end)

test("the list goes to its top on open, on a tab change and when what it lists changes", function()
	local S = MenuState.new(PLACE, FIRST)
	MenuState.openAt(S, "t1", PLACE, nil)
	eq(MenuState.listTop(S, List.Items, FIRST), true, "open: the top")
	eq(MenuState.listTop(S, List.Items, FIRST), false, "drawn again: where it was")
	eq(MenuState.listTop(S, List.Items, "other"), true, "another tab: the top")
	eq(MenuState.listTop(S, List.Targets, nil), true, "a gift's tables: the top")
	eq(MenuState.listTop(S, List.Targets, nil), false, "the tables again: where they were")
	eq(MenuState.listTop(S, List.Items, "other"), true, "back to the cards: the top")
	MenuState.close(S)
	MenuState.openAt(S, "t1", PLACE, nil)
	eq(MenuState.listTop(S, List.Items, "other"), true, "opened again: the top")
end)

test("an older note's timer does not clear a newer note", function()
	local S = MenuState.new(PLACE, FIRST)
	local first = MenuState.note(S, "one")
	local second = MenuState.note(S, "two")
	eq(MenuState.clearNote(S, first), false, "the older token")
	eq(S.note, "two", "the newer note holds")
	eq(MenuState.clearNote(S, second), true, "the newer token")
	eq(S.note, nil, "cleared")
end)

test("a gift's result: GIFT SENT keeps the gift until its note goes; a refusal keeps none", function()
	local S = MenuState.new(PLACE, FIRST)
	local target = { key = "t9", name = "TABLE 9", seated = 2 }
	MenuState.toggleSend(S)
	MenuState.pickGift(S, "item")
	eq(MenuState.sendGift(S, target), "item", "the gift's item")
	eq(S.mode, Mode.Order, "ordering once sent")
	local token = MenuState.giftResult(S, true, "sent words")
	eq(S.noteKind, Note.Sent, "a Sent note")
	eq(S.sent and S.sent.item, "item", "the sent item")
	eq(S.sent and S.sent.target, "TABLE 9", "the table it went to")
	eq(S.pending, nil, "nothing pending")
	eq(MenuState.clearNote(S, token), true, "the note goes")
	eq(S.sent, nil, "and its gift with it")
	MenuState.toggleSend(S)
	MenuState.pickGift(S, "item")
	MenuState.sendGift(S, target)
	MenuState.giftResult(S, false, "refused words")
	eq(S.noteKind, Note.Refused, "a Refused note")
	eq(S.sent, nil, "no sent gift")
	eq(MenuState.sendGift(S, target), nil, "SEND with no item picked sends nothing")
	eq(MenuState.note(S, "x"), S.noteToken, "a note's token")
	eq(S.noteKind, Note.Refused, "a note with no kind is a refusal's")
end)

-- a vocabulary of the words MenuSend reads (Kit.Food.Menu's names; the words are the test's own)
local WORDS = {
	Title = "T",
	GiftTitleItem = "PICK ONE",
	GiftTitleTable = "SEND %s TO",
	SendText = "S",
	CancelText = "C",
	GiftToText = "G",
	SeatedFormat = "%d SEATED",
	GiftSentToFormat = "TO %s",
	GiftSentStatus = "DONE",
}

test(
	"the title row: SEND at rest while ordering, CANCEL while picking, GIFT SENT with the check, refusals as strips",
	function()
		local S = MenuState.new(PLACE, FIRST)
		local t = MenuSend.title(S, nil, WORDS)
		eq(t.words, WORDS.Title, "ordering: the title")
		eq(t.action, Action.Send, "SEND")
		eq(t.actionShown, false, "hidden while gift orders are off")
		eq(t.where, true, "where the player sits shows")
		MenuState.gifts(S, true, {})
		eq(MenuSend.title(S, nil, WORDS).actionShown, true, "SEND while gift orders are on")
		MenuState.toggleSend(S)
		t = MenuSend.title(S, nil, WORDS)
		eq(t.words, WORDS.GiftTitleItem, "picking the item")
		eq(t.action, Action.Cancel, "CANCEL replaces SEND")
		eq(t.where, false, "no seat while picking")
		eq(MenuSend.list(S), List.Items, "the item cards to pick from")
		MenuState.pickGift(S, "item")
		t = MenuSend.title(S, "SOMAEK", WORDS)
		eq(t.words, "SEND SOMAEK TO", "picking the table")
		eq(t.action, Action.Cancel, "CANCEL")
		eq(MenuSend.list(S), List.Targets, "the tables")
		MenuState.sendGift(S, { key = "t9", name = "TABLE 9", seated = 2 })
		MenuState.giftResult(S, true, "GIFT SENT")
		t = MenuSend.title(S, nil, WORDS)
		eq(t.check, true, "the check glyph")
		eq(t.action, Action.Send, "SEND at rest: send mode has ended")
		eq(t.strip, false, "not a strip")
		eq(MenuSend.list(S), List.Sent, "the sent gift's row")
		MenuState.giftResult(S, false, "NOBODY")
		t = MenuSend.title(S, nil, WORDS)
		eq(t.strip, true, "a refusal's strip")
		eq(t.words, "NOBODY", "its words")
		eq(t.action, Action.Cancel, "with CANCEL")
		eq(t.actionShown, true, "shown even with gift orders off")
		eq(MenuSend.list(S), List.Items, "the list stays the menu")
		eq(MenuSend.actionText(Action.Cancel, WORDS), WORDS.CancelText, "CANCEL's words")
		eq(MenuSend.actionText(Action.Send, WORDS), WORDS.SendText, "SEND's words")
	end
)

test("the gift rows: a table over its seated count with SEND; the sent gift over its table with its status", function()
	local row = MenuSend.targetRow({ key = "t14", name = "TABLE 14", seated = 3 }, WORDS)
	eq(row.name, "TABLE 14", "the table")
	eq(row.sub, "3 SEATED", "its seated count")
	eq(row.action, WORDS.GiftToText, "SEND")
	eq(row.status, nil, "no status")
	row = MenuSend.sentRow("SOMAEK", { item = "Somaek", target = "TABLE 14" }, WORDS)
	eq(row.sub, "TO TABLE 14", "where it went")
	eq(row.status, WORDS.GiftSentStatus, "its status")
	eq(row.action, nil, "no action")
end)

-- ---------------------------------------------------------------- the tab track
local CATEGORIES = {}
for category in pairs(MenuData.tabs) do
	CATEGORIES[category] = true
end
-- the categories in the menu's order: every item's, then the gated tabs
local function categories(): { string }
	local order, seen = {}, {}
	for _, item in MenuData.items do
		if not seen[item.category] then
			seen[item.category] = true
			table.insert(order, item.category)
		end
	end
	for name in pairs(CATEGORIES) do
		if not seen[name] then
			table.insert(order, name)
		end
	end
	return order
end
-- a gated tab, its unlock attribute and a place where its items are served
local GATED, UNLOCK, GATED_PLACE = nil :: string?, nil :: string?, nil :: string?
for name, tab in pairs(MenuData.tabs) do
	GATED, UNLOCK = name, tab.unlock
	local listed = MenuData.list(MenuData.items, name, nil)
	GATED_PLACE = listed[1] and listed[1].places[1]
	break
end

test("the tab track: a gated tab is off the track until held, then a tab where it lists something", function()
	assert(GATED ~= nil and UNLOCK ~= nil and GATED_PLACE ~= nil, "MenuData has a gated tab with items")
	local cats = categories()
	local none = function(_: string): any
		return nil
	end
	local held = function(name: string): any
		return name == UNLOCK
	end
	local t = MenuTabs.track(MenuData.items, cats, GATED_PLACE, none, cats[1])
	eq(table.find(t.labels, GATED :: string), nil, "not held: off the track")
	t = MenuTabs.track(MenuData.items, cats, GATED_PLACE, none, GATED :: string)
	assert(t.chosen ~= GATED, "the chosen moves off a gated tab not held")
	eq(t.labels[t.selected :: number], t.chosen, "selected is the chosen's index")
	t = MenuTabs.track(MenuData.items, cats, GATED_PLACE, held, GATED :: string)
	assert(table.find(t.labels, GATED :: string) ~= nil, "held: on the track")
	eq(t.chosen, GATED, "and it may be chosen")
	eq(MenuTabs.choose(t, t.selected :: number), GATED, "a tap chooses it")
	-- held, at a place that serves none of its items: off the track
	for _, place in { "Grill", "Eclipse" } do
		if #MenuData.list(MenuData.items, GATED :: string, place) == 0 then
			local p = MenuTabs.track(MenuData.items, cats, place, held, cats[1])
			eq(table.find(p.labels, GATED :: string), nil, "held, nothing to list at " .. place)
		end
	end
	eq(MenuTabs.choose(t, #t.labels + 1), nil, "no tab past the end")
	eq(MenuTabs.rows(t, 3), math.ceil(#t.labels / 3), "rows of three")
	eq(MenuTabs.rows({ labels = {}, chosen = "", selected = nil }, 3), 1, "one row at least")
end)

test("every menu glyph has one of the drawn icons (MenuIcons over HudIcons.Name)", function()
	for _, glyph in MenuData.glyphs do
		local name = MenuIcons.of(glyph, HudIconShapes.Name)
		assert(name ~= nil, glyph .. " has no icon")
		eq(HudIconShapes.Name[name], name, glyph .. "'s icon is a drawn icon")
	end
	eq(MenuIcons.of("nothing", HudIconShapes.Name), nil, "an unknown glyph has none")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
