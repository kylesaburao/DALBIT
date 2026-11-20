--!strict
-- Offline tests for PairInHand (ServerScriptService/DalbitFood/PairInHand.luau, brief 74 item 39d): which HeldKinds ride
-- on chopsticks, and the tracker's two sources (the seat CHOPSTICKS Tool out, a food on the pair): held while either is
-- on, a change reported once, forgetting a holder. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/pair_in_hand.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PairInHand = require("../PairInHand")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")

local SEAT: PairInHand.Source = PairInHand.SOURCE.Seat :: PairInHand.Source
local LOAD: PairInHand.Source = PairInHand.SOURCE.Load :: PairInHand.Source
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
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

test("a food kind rides on chopsticks; a drink, a dish, a photocard and nothing do not", function()
	local I = Hand.ITEM
	for _, food in { I.Morsel, I.Piece, I.Strip, I.Rice, I.Leaf, I.Spoonful, I.Wrap, I.Side, I.Stem } do
		eq(PairInHand.loadOnPair(food), true, food)
	end
	for _, bare in { I.Glass, I.Bottle, I.Water, I.Cup } do
		eq(PairInHand.loadOnPair(bare), false, bare)
	end
	eq(PairInHand.loadOnPair(nil), false, "nothing held")
	eq(PairInHand.loadOnPair("NotAKind"), false, "an unknown kind")
	eq(PairInHand.loadOnPair(I.Dish), false, "a dish")
	eq(PairInHand.loadOnPair(I.Card), false, "a photocard")
end)

test("the seat pair out holds the pair; put away, it does not; a change is reported once", function()
	local t = PairInHand.new()
	local char = {}
	eq(t.held(char), false, "nothing yet")
	eq(t.set(char, SEAT, true), true, "out")
	eq(t.set(char, SEAT, true), nil, "out again: no change")
	eq(t.held(char), true, "held")
	eq(t.set(char, SEAT, false), false, "away")
	eq(t.held(char), false, "not held")
end)

test("either source holds it: the pair stays held until both are off", function()
	local t = PairInHand.new()
	local char = {}
	eq(t.set(char, SEAT, true), true, "seat out")
	eq(t.set(char, LOAD, true), nil, "a load on the pair: still held, no change")
	eq(t.set(char, SEAT, false), nil, "seat away: the load holds it")
	eq(t.held(char), true, "held")
	eq(t.set(char, LOAD, false), false, "load ends")
end)

test("holders are apart, and forgetting one ends only its pair", function()
	local t = PairInHand.new()
	local a, b = {}, {}
	t.set(a, LOAD, true)
	t.set(b, SEAT, true)
	eq(t.forget(a), false, "a forgotten")
	eq(t.forget(a), nil, "a forgotten again: no change")
	eq(t.held(a), false, "a not held")
	eq(t.held(b), true, "b still held")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("pair_in_hand: " .. table.concat(failed, "; "))
end
