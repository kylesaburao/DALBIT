-- Offline test of the MENU panel's basket (the pure module studio/services/ReplicatedStorage/DalbitFood/MenuBasket.luau):
-- its limits (MaxPerItem, MaxLines, MaxPerOrder), the open-items caps through MenuData, ORDER's take, an order sent
-- kept until the server's answer (and a refused one put back) and the basket kept for the sitting. Run from the repo root:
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

test("an order sent is kept until the server answers: taken it goes, refused it comes back", function()
	local b = MenuBasket.new(V)
	b.keepOpen("t1")
	b.change("a", 1)
	b.change("b", 1)
	local seq1, sent1 = b.send("t1")
	eq(sent1.a, 1, "sent a")
	eq(b.isEmpty(), true, "the basket empties on send")
	b.change("a", 1)
	local seq2 = b.send("t1")
	eq(seq2 ~= seq1, true, "each order has its own number")
	-- answered out of order: the second taken, then the first refused
	local back, lost = b.answered(seq2, true)
	eq(back, false, "a taken order does not come back")
	eq(lost, 0, "nothing lost when taken")
	eq(b.isEmpty(), true, "still empty after the taken answer")
	back, lost = b.answered(seq1, false)
	eq(back, true, "a refused order comes back")
	eq(lost, 0, "all of it fits")
	eq(b.count("a"), 1, "a back")
	eq(b.count("b"), 1, "b back")
	back, lost = b.answered(seq1, false)
	eq(back, false, "an answer already handled changes nothing")
	eq(lost, 0, "and loses nothing")
	eq(b.count("a"), 1, "a unchanged")
end)

test("a refused order comes back on top of what was picked since, as far as the limits hold", function()
	local b = MenuBasket.new(V)
	b.keepOpen("t1")
	b.change("a", 1)
	b.change("a", 1)
	local seq = b.send("t1")
	b.change("a", 1)
	b.change("a", 1)
	b.change("b", 1)
	local back, lost = b.answered(seq, false)
	eq(back, true, "some came back")
	eq(b.count("a"), V.MaxPerItem, "a filled to MaxPerItem")
	eq(lost, 2 - (V.MaxPerItem - 2), "what is past MaxPerItem is lost")
	local s2 = b.send("t1")
	b.change("a", 1)
	b.change("b", 1)
	-- the player's open items one short of their cap: the basket's two picks are already past it
	local open = { player = V.MaxOpenPerPlayer - 1, table = 0, seated = 2 }
	back, lost = b.answered(s2, false, open)
	eq(back, false, "the open-items caps hold every item that would come back")
	eq(lost, V.MaxPerItem + 1, "so all of the refused order is lost")
	eq(b.total(), 2, "the basket keeps what was picked since")
end)

test("a refused order comes back only to its own table", function()
	local b = MenuBasket.new(V)
	b.keepOpen("t1")
	b.change("a", 1)
	local moved = b.send("t1")
	b.keepMove("t1", "t2")
	local back, lost = b.answered(moved, false)
	eq(back, true, "a SWITCH takes the sent order with the basket")
	eq(lost, 0, "none lost after a SWITCH")
	eq(b.count("a"), 1, "back at the new table")
	local other = b.send("t2")
	b.keepOpen("t3")
	back, lost = b.answered(other, false)
	eq(back, false, "open at another table: nothing comes back")
	eq(lost, 1, "its items are lost")
	eq(b.isEmpty(), true, "the other table's basket is untouched")
	b.change("a", 1)
	local ended = b.send("t3")
	b.keepEnd()
	b.keepOpen("t3")
	back, lost = b.answered(ended, false)
	eq(back, false, "the meal's end forgets the orders sent")
	eq(lost, 0, "nothing to lose after the meal")
	eq(b.isEmpty(), true, "still empty")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
