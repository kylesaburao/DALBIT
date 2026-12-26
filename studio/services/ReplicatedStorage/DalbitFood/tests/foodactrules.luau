--!strict
-- Offline tests for the food acts' rules (ReplicatedStorage/DalbitFood/FoodActRules.luau): eat and feed, dip, wrap,
-- spoon, standing, the bites and the portions. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/foodactrules.luau
-- The values are the tests' own (not Kit's). It prints one line per test and ends with the totals; it exits with an
-- error when a test fails.
local Hand = require("../Hand")
local Rules = require("../FoodActRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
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

local I, R = Hand.ITEM, Hand.REASON
local LEVELS = { "full", "half", "little", "empty" }
local BITES = { Default = 2, Wrap = 3, Rice = 5 }
local PORTIONS = { Dish = { Banchan = 6, Plate = 6, Stew = 8 } }
local NAMES = {
	Piece = "Piece",
	Food = "Food",
	Glass = "Glass",
	Bottle = "Bottle",
	Stew = "Stew",
	Leaf = "Leaf",
	Dish = { Banchan = true, Plate = true },
}

test("heldKind reads the legacy hold by its dish and keeps a hand kind", function()
	eq(Rules.heldKind("Food", "Piece", NAMES), I.Piece, "a taken piece")
	eq(Rules.heldKind("Food", "Banchan", NAMES), I.Morsel, "a banchan morsel")
	eq(Rules.heldKind("Food", "Stew", NAMES), I.Spoonful, "a spoonful")
	eq(Rules.heldKind("Food", "Glass", NAMES), nil, "food off no dish")
	eq(Rules.heldKind("Glass", nil, NAMES), I.Glass, "a glass")
	eq(Rules.heldKind(I.Wrap, "Leaf", NAMES), I.Wrap, "a wrap")
	eq(Rules.heldKind("Nonsense", nil, NAMES), nil, "an unknown kind")
	eq(Rules.heldKind(nil, nil, NAMES), nil, "nothing")
end)

test("entryKind: a leaf by recipe, a piece, drinks; a shared dish is none", function()
	eq(Rules.entryKind({ foodKind = nil, recipe = "Leaf" }, NAMES), I.Leaf)
	eq(Rules.entryKind({ foodKind = "Piece", recipe = "Piece" }, NAMES), I.Piece)
	eq(Rules.entryKind({ foodKind = "Glass", recipe = "SojuGlass" }, NAMES), I.Glass)
	eq(Rules.entryKind({ foodKind = "Banchan", recipe = "Banchan" }, NAMES), nil)
end)

test("a laid portion folds without changing whole-entry pickup", function()
	local entry: Rules.EntryFacts = { foodKind = "Morsel", recipe = "Morsel" }
	eq(Rules.entryKind(entry, NAMES), nil)
	for _, kind in { I.Morsel, I.Side } do
		eq(Rules.wrapKind(entry, NAMES, kind), kind)
	end
	for _, kind in { I.Leaf, I.Wrap, I.Piece } do
		eq(Rules.wrapKind(entry, NAMES, kind), nil)
	end
end)

test("bites: by kind, Default when unnamed, every food more than one; morsels by dish", function()
	eq(Rules.bitesFor(I.Rice, BITES), 5)
	eq(Rules.bitesFor(I.Wrap, BITES), 3, "the wrap")
	eq(Rules.bitesFor(I.Piece, BITES), 2, "Default")
	for kind in Rules.FOOD do
		eq(Rules.bitesFor(kind, BITES) >= 2, true, kind .. " is several bites")
	end
	eq(Rules.dishPortions("Banchan", PORTIONS), 6)
	eq(Rules.dishPortions("Stew", PORTIONS), 8, "the stew pot has its spoonfuls")
	eq(Rules.dishPortions("Rice", PORTIONS), nil, "not a shared dish")
	eq(Rules.dishPortions(nil, PORTIONS), nil)
end)

test("checkBites: a Default and whole counts of at least 1", function()
	eq(Rules.checkBites(BITES), true)
	eq(Rules.checkBites({ Wrap = 3 }), false, "no Default")
	eq(Rules.checkBites({ Default = 2, Wrap = 0 }), false, "none")
	eq(Rules.checkBites({ Default = 2.5 }), false, "a fraction")
end)

test("keptAfter and takenFrom: a half-eaten food keeps its bites left and resumes from them", function()
	eq(Rules.keptAfter(3, 0), nil, "whole")
	eq(Rules.keptAfter(3, 1), 2)
	eq(Rules.keptAfter(3, 3), nil, "eaten up")
	eq(Rules.takenFrom(3, nil), 0, "whole")
	eq(Rules.takenFrom(3, 2), 1)
	eq(Rules.takenFrom(3, Rules.keptAfter(3, 2)), 2, "the round trip")
	eq(Rules.takenFrom(3, 5), 0, "more than it gives")
	eq(Rules.takenFrom(3, 0.5), 0, "not a count")
end)

-- every bite of a held food, through biteStep, as EatFood takes them
local function bitesOf(kind: string, whole: boolean): { Rules.BiteStep }
	local total = Rules.bitesFor(kind, BITES)
	local steps = {}
	for taken = 1, total do
		table.insert(steps, Rules.biteStep({ kind = kind, whole = whole, taken = taken, total = total }))
	end
	return steps
end

test("biteStep: a morsel off a dish takes its portion on the first bite, shrinks, and empties the hand", function()
	local steps = bitesOf(I.Morsel, false)
	eq(#steps, 2)
	eq(steps[1].portion, true, "the portion leaves the dish")
	eq(steps[1].done, false)
	eq(steps[1].left, 1)
	eq(steps[1].scale, 0.5, "half left")
	eq(steps[1].consume, false)
	eq(steps[2].portion, false, "one portion a morsel")
	eq(steps[2].done, true)
	eq(steps[2].consume, false, "the dish stays")
	eq(steps[2].scale, nil)
end)

test("biteStep: a wrap goes in three steps and is eaten up on the last", function()
	local steps = bitesOf(I.Wrap, false)
	eq(#steps, 3)
	eq(steps[1].portion, false, "a wrap is whole")
	eq(steps[1].scale, 2 / 3)
	eq(steps[2].scale, 1 / 3)
	eq(steps[2].done, false)
	eq(steps[3].done, true)
	eq(steps[3].consume, true)
end)

test("biteStep: a piece and a leaf held whole are eaten up; a rice bowl shows its share and goes back", function()
	local piece = bitesOf(I.Piece, false)
	eq(piece[#piece].consume, true, "a piece is always whole")
	local leaf = bitesOf(I.Leaf, true)
	eq(leaf[1].portion, false)
	eq(leaf[#leaf].consume, true)
	local basket = bitesOf(I.Leaf, false)
	eq(basket[#basket].consume, false, "a leaf off the basket leaves the basket")
	local rice = bitesOf(I.Rice, true)
	eq(#rice, 5)
	eq(rice[1].scale, nil, "the bowl is not shrunk")
	eq(rice[1].eaten, 1 / 5)
	eq(rice[5].eaten, 1)
	eq(rice[5].done, true)
	eq(rice[5].consume, false, "the empty bowl goes back")
end)

test("levelFor shows empty only when all is gone; eatenAt reads a level back", function()
	eq(Rules.levelFor(LEVELS, 0), "full")
	eq(Rules.levelFor(LEVELS, 1 / 6), "full")
	eq(Rules.levelFor(LEVELS, 2 / 6), "half")
	eq(Rules.levelFor(LEVELS, 4 / 6), "little")
	eq(Rules.levelFor(LEVELS, 5 / 6), "little", "a morsel left")
	eq(Rules.levelFor(LEVELS, 1), "empty")
	eq(Rules.eatenAt(LEVELS, "half"), 1 / 3)
	eq(Rules.eatenAt(LEVELS, "nope"), 0)
end)

test("portions: every pick of a 6-portion plate shows its own step, the sixth empty", function()
	local portions = PORTIONS.Dish.Plate
	local seen: { [string]: boolean } = {}
	local first = Rules.stepAt(LEVELS, LEVELS[1], nil)
	assert(first ~= nil, "full is a level")
	eq(first, 1, "a full dish with no share")
	local last: number = first
	for left = portions - 1, 0, -1 do
		local level, share = Rules.portionShown(LEVELS, portions, left)
		local key = level .. "/" .. tostring(share)
		eq(seen[key], nil, "a step of its own with " .. left .. " left")
		seen[key] = true
		local at = Rules.stepAt(LEVELS, level, share)
		assert(at ~= nil and at > last, "the look steps down with " .. left .. " left")
		last = at
		eq(Rules.portionsLeft(LEVELS, portions, level, share), left, "read back with " .. left .. " left")
	end
	local level, share = Rules.portionShown(LEVELS, portions, 0)
	eq(level, LEVELS[#LEVELS], "the sixth pick empties it")
	eq(share, 0)
	eq(last, #LEVELS, "the last step is empty's")
end)

test("portions: a share that disagrees with the Level (a refill, a dish seen first) counts from the Level", function()
	eq(Rules.portionsLeft(LEVELS, 6, "full", 0.5), 6, "refilled to full")
	eq(Rules.portionsLeft(LEVELS, 6, "half", nil), 4, "seen first at half")
	eq(Rules.portionsLeft(LEVELS, 6, "half", 0.5), 3, "its own share")
	eq(Rules.stepAt(LEVELS, "full", 0.5), 1, "a stale share shows the Level alone")
	eq(Rules.stepAt(LEVELS, "half", nil), 2)
	eq(Rules.stepAt(LEVELS, "nope", nil), nil, "no such level")
end)

test("checkEat: food to your mouth; a drink is a sip; nothing is gone", function()
	eq(Rules.checkEat({ alive = true, held = I.Piece }), true)
	local ok, why = Rules.checkEat({ alive = true, held = I.Glass })
	eq(ok, false)
	eq(why, Rules.WHY.Drink)
	ok, why = Rules.checkEat({ alive = true, held = nil })
	eq(why, R.Gone)
	ok, why = Rules.checkEat({ alive = true, held = I.Strip })
	eq(why, R.Spot, "raw strip")
	ok, why = Rules.checkEat({ alive = false, held = I.Piece })
	eq(why, R.Gone, "dead")
end)

test("checkFeed: another diner at your table or within reach", function()
	local base = {
		alive = true,
		held = I.Wrap,
		isSelf = false,
		targetAlive = true,
		sameTable = true,
		distance = 50,
		reach = 10,
	}
	eq(Rules.checkFeed(base), true, "same table, far")
	local f = table.clone(base)
	f.sameTable, f.distance = false, 4
	eq(Rules.checkFeed(f), true, "an Open table's neighbour")
	f.distance = 11
	local ok, why = Rules.checkFeed(f)
	eq(why, R.Reach)
	f = table.clone(base)
	f.isSelf = true
	ok, why = Rules.checkFeed(f)
	eq(why, R.Spot, "yourself is eat")
	f = table.clone(base)
	f.targetAlive = false
	ok, why = Rules.checkFeed(f)
	eq(why, R.Gone)
	f = table.clone(base)
	f.held = I.Cup
	ok, why = Rules.checkFeed(f)
	eq(ok, false)
	eq(why, Rules.WHY.Drink)
end)

test("checkDip: a held piece or wrap on a Dip spot at your table", function()
	eq(Rules.checkDip({ alive = true, held = I.Piece, isDip = true, atTable = true }), true)
	eq(Rules.checkDip({ alive = true, held = I.Wrap, isDip = true, atTable = true }), true)
	local _, why = Rules.checkDip({ alive = true, held = I.Morsel, isDip = true, atTable = true })
	eq(why, R.Spot, "a morsel")
	_, why = Rules.checkDip({ alive = true, held = I.Piece, isDip = false, atTable = true })
	eq(why, R.Spot, "a plate")
	_, why = Rules.checkDip({ alive = true, held = I.Piece, isDip = true, atTable = false })
	eq(why, R.Reach)
	_, why = Rules.checkDip({ alive = true, held = nil, isDip = true, atTable = true })
	eq(why, R.Gone)
end)

test("checkWrap: an empty hand, a free leaf on a plate with something on it", function()
	local base: Rules.WrapFacts = {
		alive = true,
		held = nil,
		leafKind = I.Leaf,
		leafTaken = false,
		onPlate = true,
		atTable = true,
		contents = 2,
	}
	eq(Rules.checkWrap(base), true)
	local f = table.clone(base)
	f.held = I.Piece
	local _, why = Rules.checkWrap(f)
	eq(why, R.Busy)
	f = table.clone(base)
	f.leafTaken = true
	_, why = Rules.checkWrap(f)
	eq(why, R.Missed)
	f = table.clone(base)
	f.onPlate = false
	_, why = Rules.checkWrap(f)
	eq(why, R.Spot, "a leaf in the basket")
	f = table.clone(base)
	f.contents = 0
	_, why = Rules.checkWrap(f)
	eq(why, R.Spot, "a bare leaf")
	f = table.clone(base)
	f.atTable = false
	_, why = Rules.checkWrap(f)
	eq(why, R.Reach)
end)

test("checkSpoon: an empty hand, a pot nobody holds, at the table", function()
	local base: Rules.SpoonFacts = { alive = true, held = nil, isPot = true, potTaken = false, atTable = true }
	eq(Rules.checkSpoon(base), true)
	local f = table.clone(base)
	f.held = I.Piece
	local _, why = Rules.checkSpoon(f)
	eq(why, R.Busy)
	f = table.clone(base)
	f.isPot = false
	_, why = Rules.checkSpoon(f)
	eq(why, R.Spot)
	f = table.clone(base)
	f.potTaken = true
	_, why = Rules.checkSpoon(f)
	eq(why, R.Missed)
end)

test("wrapContents: wrappables on the leaf's plate, not taken, by id", function()
	local leaf = { name = "leaf" }
	local cands: { Rules.Candidate } = {
		{ entry = leaf, id = "5", kind = I.Leaf, spot = "P1", taken = false },
		{ entry = {}, id = "9", kind = I.Piece, spot = "P1", taken = false },
		{ entry = {}, id = "3", kind = I.Morsel, spot = "P1", taken = false },
		{ entry = {}, id = "4", kind = I.Piece, spot = "P2", taken = false },
		{ entry = {}, id = "6", kind = I.Piece, spot = "P1", taken = true },
		{ entry = {}, id = "7", kind = I.Glass, spot = "P1", taken = false },
	}
	local out = Rules.wrapContents(cands, leaf, "P1")
	eq(#out, 2)
	eq(out[1].id, "3")
	eq(out[2].id, "9")
end)

test("joinWrap and splitWrap round-trip with Hand.SEP", function()
	local s = Rules.joinWrap({ "Samgyeopsal", "Kimchi" })
	eq(s, "Samgyeopsal" .. Hand.SEP .. "Kimchi")
	local back = Rules.splitWrap(s)
	eq(#back, 2)
	eq(back[2], "Kimchi")
	eq(#Rules.splitWrap(""), 0)
end)

test("backOnStand: food goes back, drinks stay", function()
	eq(Rules.backOnStand(I.Piece), true)
	eq(Rules.backOnStand(I.Wrap), true)
	eq(Rules.backOnStand(I.Glass), false)
	eq(Rules.backOnStand(I.Bottle), false)
	eq(Rules.backOnStand(nil), false)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("foodactrules: " .. #failed .. " failed")
end
