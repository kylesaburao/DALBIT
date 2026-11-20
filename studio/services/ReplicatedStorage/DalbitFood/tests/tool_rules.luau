--!strict
-- Offline tests for the food and drink tools' names and rules (ReplicatedStorage/DalbitFood/ToolNames.luau and
-- ToolRules.luau): which kinds become tools (the soju and beer bottles among them, the water bottle not), the carry
-- limit, what a tool leaves after its last bite, the sips a glass and the swigs a bottle give, stowing for a dance, one
-- thing in hand and gear.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/tool_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Hand = require("../Hand")
local ToolNames = require("../ToolNames")
local ToolRules = require("../ToolRules")

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local err = ""
	local ok = xpcall(fn, function(e: any)
		err = tostring(e)
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. err)
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local I, AF, PK, ONE = Hand.ITEM, ToolRules.AFTER, ToolRules.PICKED, ToolRules.ONE

-- the test's own values (not Kit's)
local MAX = 10
local SIPS: ToolRules.Sips = { SojuGlass = 1, BeerGlass = 3, WaterCup = 2, ChampagneTower = 3, Default = 3 }
local GEAR = "Dance"

local TOOLS = { I.Piece, I.Wrap, I.Side, I.Morsel, I.Rice, I.Spoonful, I.Glass, I.Cup, I.Bottle }
local NOT_TOOLS = { I.Strip, I.Leaf, I.Stem, I.Water, I.Dish, I.Card }

test("ready food, glasses, cups and the soju and beer bottles are tools (answers 1, 147)", function()
	for _, kind in TOOLS do
		eq(ToolRules.isTool(kind), true, kind)
	end
end)

test("the steel water bottle stays hand-held; only a soju or beer bottle swigs (answers 147, 148)", function()
	eq(ToolRules.isTool(I.Water), false, "the water bottle")
	eq(ToolRules.isBottle(I.Bottle), true, "a soju or beer bottle")
	for _, kind in { I.Water, I.Glass, I.Cup, I.Piece } do
		eq(ToolRules.isBottle(kind), false, kind)
	end
	eq(ToolRules.isDrink(I.Bottle), true, "a drink: it stays out while dancing")
	eq(ToolRules.stows(I.Bottle, true), false, "a bottle tool is not stowed")
	eq(ToolRules.utensilFor(I.Bottle), Hand.UTENSIL.None, "held as itself")
end)

test("a bottle's swigs: its pours over a swig's, at least one", function()
	eq(ToolRules.swigsFor(7, 1), 7)
	eq(ToolRules.swigsFor(8, 2), 4)
	eq(ToolRules.swigsFor(1, 2), 1, "never none")
	-- a swig draws one of the bottle's whole pours (PourRules.draw's step), so the ring loses one segment a swig
	local pours = 7
	local swigs = ToolRules.swigsFor(pours, 1)
	for drawn = 1, pours do
		eq(ToolRules.sipsLeft((pours - drawn) / pours, swigs), swigs - drawn, "a swig takes one from the ring")
	end
end)

test("raw strips, leaves, stems, bottles, dishes and photocards are not (answer 1)", function()
	for _, kind in NOT_TOOLS do
		eq(ToolRules.isTool(kind), false, kind)
	end
	eq(ToolRules.isTool("Nothing"), false, "an unknown kind")
end)

test("every Hand.ITEM kind is named a tool or not, and ToolNames.KIND is its tool set", function()
	local seen = 0
	for _, kind: string in pairs(I) do
		seen += 1
		eq(ToolNames.KINDS[kind] == true, table.find(TOOLS, kind) ~= nil, kind)
	end
	eq(seen, #TOOLS + #NOT_TOOLS, "Hand.ITEM's kinds")
	local n = 0
	for name: string, kind: string in pairs(ToolNames.KIND) do
		n += 1
		eq(I[name], kind, "KIND." .. name)
	end
	eq(n, #TOOLS, "KIND's kinds")
end)

test("a pick fits below the limit and is refused HandsFull at it (answers 4, 60)", function()
	eq(ToolRules.mayTake(0, MAX), true)
	eq(ToolRules.mayTake(MAX - 1, MAX), true)
	local ok, why = ToolRules.mayTake(MAX, MAX)
	eq(ok, false)
	eq(why, ToolNames.REASON.HandsFull)
	eq(select(1, ToolRules.mayTake(MAX + 1, MAX)), false, "past the limit")
	eq(select(2, ToolRules.mayTake(0, MAX)), nil, "no reason when it fits")
end)

test("HandsFull is Hand's reason, reused by ToolNames", function()
	eq(ToolNames.REASON.HandsFull, Hand.REASON.HandsFull)
	for name: string, reason: string in pairs(ToolNames.REASON) do
		eq(Hand.REASON[name], reason, "REASON." .. name)
	end
end)

test("an emptied glass or cup stays as an empty tool; food and a rice bowl vanish (answers 2, 23, 64)", function()
	eq(ToolRules.afterLast(I.Glass), AF.Empty)
	eq(ToolRules.afterLast(I.Cup), AF.Empty)
	for _, kind in { I.Piece, I.Wrap, I.Side, I.Morsel, I.Rice, I.Spoonful } do
		eq(ToolRules.afterLast(kind), AF.Vanish, kind)
	end
	eq(ToolRules.afterLast(I.Bottle), AF.Vanish, "an emptied bottle vanishes (answer 149)")
	eq(ToolRules.afterLast(I.Water), nil, "the water bottle is no tool")
end)

test("sips: a soju shot 1, beer and champagne 3, a water cup 2, any other glass Default (answer 74)", function()
	eq(ToolRules.sipsFor("SojuGlass", SIPS), 1)
	eq(ToolRules.sipsFor("BeerGlass", SIPS), 3)
	eq(ToolRules.sipsFor("ChampagneTower", SIPS), 3)
	eq(ToolRules.sipsFor("WaterCup", SIPS), 2)
	eq(ToolRules.sipsFor("Highball", SIPS), SIPS.Default, "an unnamed glass")
	eq(ToolRules.sipsFor(nil, SIPS), SIPS.Default, "no recipe")
end)

test("sips left: a glass's fill in whole sips of its total, as a sip steps it down (answers 35, 53)", function()
	local Interact = require("../Interact")
	for _, total in { 1, 2, 3 } do
		eq(ToolRules.sipsLeft(1, total), total, "full: every sip")
		eq(ToolRules.sipsLeft(0, total), 0, "empty: none")
		local fill, left = 1, total
		while fill > 0 do
			fill = Interact.sip(fill, total)
			left -= 1
			eq(ToolRules.sipsLeft(fill, total), left, "a sip takes one")
		end
	end
	eq(ToolRules.sipsLeft(1.5, 3), 3, "never past its total")
	eq(ToolRules.sipsLeft(-1, 3), 0, "never below none")
end)

test("a dance or emote stows food tools; drinks stay out (answers 22, 87)", function()
	for _, kind in { I.Piece, I.Wrap, I.Side, I.Morsel, I.Rice, I.Spoonful } do
		eq(ToolRules.stows(kind, true), true, kind)
		eq(ToolRules.stows(kind, false), false, kind .. " without StowFood")
	end
	eq(ToolRules.stows(I.Glass, true), false, "a glass")
	eq(ToolRules.stows(I.Cup, true), false, "a cup")
	eq(ToolRules.stows(I.Leaf, true), false, "no tool")
end)

test("one thing at a time: the water bottle puts the tool away, a tool sets it back (answer 61)", function()
	eq(ToolRules.oneThing(false, true, PK.Bottle), ONE.PutToolAway)
	eq(ToolRules.oneThing(true, false, PK.Tool), ONE.ReturnBottle)
	eq(ToolRules.oneThing(false, false, PK.Bottle), ONE.Keep, "a bottle with nothing out")
	eq(ToolRules.oneThing(false, false, PK.Tool), ONE.Keep, "a tool with no bottle")
	eq(ToolRules.oneThing(false, true, PK.Tool), ONE.Keep, "a switch between tools")
end)

test("a Tool with the gear attribute is gear (answer 16)", function()
	eq(ToolRules.isGear(GEAR), true)
	eq(ToolRules.isGear(nil), false)
	eq(ToolRules.isGear(""), false, "an empty value")
end)

test("a kind's name: a drink or not, and the utensil it rides on", function()
	eq(ToolRules.isDrink(Hand.ITEM.Glass), true)
	eq(ToolRules.isDrink(Hand.ITEM.Cup), true)
	eq(ToolRules.isDrink(Hand.ITEM.Piece), false)
	eq(ToolRules.isDrink("NoSuchKind"), false)
	eq(ToolRules.utensilFor(Hand.ITEM.Spoonful), Hand.UTENSIL.Chopsticks)
	eq(ToolRules.utensilFor(Hand.ITEM.Piece), Hand.UTENSIL.Chopsticks)
	eq(ToolRules.utensilFor(Hand.ITEM.Glass), Hand.UTENSIL.None)
	eq(ToolRules.utensilFor("NoSuchKind"), Hand.UTENSIL.Chopsticks)
end)

test("a carried spoonful's entry is made as a morsel; the other kinds as themselves", function()
	eq(ToolRules.laysAs(Hand.ITEM.Spoonful), Hand.ITEM.Morsel)
	for _, kind in { Hand.ITEM.Morsel, Hand.ITEM.Side, Hand.ITEM.Wrap, Hand.ITEM.Piece } do
		eq(ToolRules.laysAs(kind), kind, kind)
	end
end)

test("the tool acts and remotes are named once and frozen", function()
	for name: string, act: string in pairs(ToolNames.ACT) do
		eq(act, name, "ACT." .. name)
	end
	for _, remote in { ToolNames.REMOTE.Tools, ToolNames.REMOTE.ToolsResult } do
		eq(ToolNames.REMOTE_CLASS[remote], Hand.REMOTE_CLASS[Hand.REMOTE.Hand], remote)
	end
	eq(table.isfrozen(ToolNames.KINDS), true, "KINDS")
	eq(table.isfrozen(ToolRules.AFTER), true, "AFTER")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_rules: " .. table.concat(failed, ", "))
end
