-- Offline test of the MENU panel's state (the pure module studio/services/ReplicatedStorage/DalbitFood/MenuState.luau):
-- opening and closing at a table, the gift modes, the server's Orders and Gifts, and the title's note tokens. Run from
-- the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MenuState = require("../MenuState")

local Mode = MenuState.Mode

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

test("an older note's timer does not clear a newer note", function()
	local S = MenuState.new(PLACE, FIRST)
	local first = MenuState.note(S, "one")
	local second = MenuState.note(S, "two")
	eq(MenuState.clearNote(S, first), false, "the older token")
	eq(S.note, "two", "the newer note holds")
	eq(MenuState.clearNote(S, second), true, "the newer token")
	eq(S.note, nil, "cleared")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
