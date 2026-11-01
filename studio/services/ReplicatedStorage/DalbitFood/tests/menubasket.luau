-- Offline test of the MENU panel's basket (the pure module studio/services/ReplicatedStorage/DalbitFood/MenuBasket.luau):
-- its limits (MaxPerItem, MaxLines, MaxPerOrder), the open-items caps through MenuData, ORDER's take and the basket kept
-- for the sitting. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/menubasket.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The limits below are
-- the test's own, so the expectations don't move when Kit is tuned.
local MenuBasket = require("../MenuBasket")
local MenuData = require("../MenuData")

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

local V = { MaxPerItem = 3, MaxLines = 2, MaxPerOrder = 5, MaxOpenPerPlayer = 4, MaxOpenPerDiner = 3 }

-- ---------------------------------------------------------------- tests
test("adds and removes, counts and totals", function()
	local b = MenuBasket.new(V)
	eq(b.isEmpty(), true, "new basket empty")
	eq(b.change("a", 1), true, "add a")
	eq(b.change("a", 1), true, "add a again")
	eq(b.change("b", 1), true, "add b")
	eq(b.count("a"), 2, "count a")
	eq(b.count("c"), 0, "count of an item not in it")
	eq(b.total(), 3, "total")
	eq(b.change("a", -1), true, "remove a")
	eq(b.change("a", -1), true, "remove a again")
	eq(b.count("a"), 0, "a gone")
	eq(b.change("a", -1), true, "a remove at none changes nothing")
	eq(b.count("a"), 0, "a still none")
	eq(b.total(), 1, "total after removes")
end)

test("MaxPerItem holds one item", function()
	local b = MenuBasket.new(V)
	for _ = 1, V.MaxPerItem do
		eq(b.change("a", 1), true, "add under MaxPerItem")
	end
	eq(b.canAdd("a"), false, "canAdd at MaxPerItem")
	eq(b.change("a", 1), false, "add at MaxPerItem refused")
	eq(b.count("a"), V.MaxPerItem, "count unchanged")
end)

test("MaxLines holds a new kind, not more of one already in", function()
	local b = MenuBasket.new(V)
	b.change("a", 1)
	b.change("b", 1)
	eq(b.canAdd("c"), false, "a third kind at MaxLines")
	eq(b.canAdd("a"), true, "more of a kind in the basket")
end)

test("MaxPerOrder holds the whole basket", function()
	local b = MenuBasket.new(V)
	for _ = 1, 3 do
		b.change("a", 1)
	end
	b.change("b", 1)
	b.change("b", 1)
	eq(b.total(), V.MaxPerOrder, "at MaxPerOrder")
	eq(b.canAdd("b"), false, "add at MaxPerOrder")
end)

test("the open-items caps hold adds and ORDER", function()
	local b = MenuBasket.new(V)
	local open = { player = 2, table = 2, seated = 2 }
	eq(b.held(nil), nil, "nothing held before the server sends the open items")
	eq(b.held(open), nil, "an empty basket with room")
	eq(b.change("a", 1, open), true, "add with room")
	eq(b.change("a", 1, open), true, "add to the player's cap")
	eq(b.canAdd("b", open), false, "the player's cap holds an add")
	eq(b.held(open), nil, "ORDER may go at the cap")
	eq(b.held({ player = 3, table = 2, seated = 2 }), MenuData.Reason.PlayerFull, "ORDER held past the player's cap")
	eq(b.held({ player = 0, table = 5, seated = 2 }), MenuData.Reason.TableFull, "ORDER held past the table's cap")
	eq(b.canAdd("b"), true, "without the open items only the basket's limits hold")
end)

test("take sends a copy and empties the basket", function()
	local b = MenuBasket.new(V)
	b.change("a", 1)
	b.change("b", 1)
	local sent = b.take()
	eq(sent.a, 1, "sent a")
	eq(sent.b, 1, "sent b")
	eq(b.isEmpty(), true, "emptied")
	b.change("c", 1)
	eq(sent.c, nil, "the sent copy is not the basket")
end)

test("the basket is kept for the sitting at its table", function()
	local b = MenuBasket.new(V)
	b.keepOpen("t1")
	b.change("a", 1)
	b.keepOpen("t1")
	eq(b.count("a"), 1, "opening again at the same table keeps it")
	b.keepMove("t1", "t2")
	b.keepOpen("t2")
	eq(b.count("a"), 1, "a SWITCH moves it to the new table")
	b.keepOpen("t3")
	eq(b.isEmpty(), true, "another table empties it")
	b.change("a", 1)
	b.keepEnd()
	eq(b.isEmpty(), true, "the meal's end empties it")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
