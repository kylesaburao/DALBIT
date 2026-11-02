--!strict
-- Offline tests for the soju and beer bottles as tools (brief 37 answers 147 to 152: ToolActs, ToolHold and Eat's
-- drinks through Eat.core, on tool_stage's stand-in world): a SojuBottle or BrownBottle pick becomes a carried tool, the
-- steel water bottle stays hand-held, a bottle counts toward the carry limit, a use is a swig stepping the fill and the
-- ring down, an emptied bottle vanishes (by swigs, by a pour, or dropped with drink left: only its puddle stays), a pour
-- from a bottle tool into a diner's held glass, a pour healed first when the Tool is not out, the put back onto a free
-- drink spot (a full one refused), and standing up keeps it. Table access for a pour is HandServer's (Remotes.Hand's
-- PourBegin); only its pure rule, HandRules.access, runs here. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/bottle_tools.luau
-- The values are the tests' own (tool_stage's, not Kit's). Exits with an error when a test fails.
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local HandRules = require("../../../ReplicatedStorage/DalbitFood/HandRules")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")
local Stage = require("./tool_stage")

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
local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local I, R, K = Hand.ITEM, Hand.REASON, Spots.KIND
local newWorld, player, toolsOf, carried = Stage.newWorld, Stage.player, Stage.toolsOf, Stage.carried
local KEY, MAX, POUR = Stage.KEY, Stage.MAX, Stage.CFG.Pour
-- the swigs a full bottle gives in the stage: its pours over a swig's
local SWIGS = POUR.BottleShots.Default / POUR.SwigShots

-- a soju bottle picked by `who`, now its tool out
local function sojuOut(w: any, who: any, fill: number?): (any, any)
	local bottle = w.entry("SojuBottle", "Bottle", { FoodItem = "Soju", Fill = fill or 1 })
	eq(w.api.handPick(who, KEY, bottle.Name), true, "the bottle is picked")
	w.clock += 1
	local c = carried(w, who)
	assert(c ~= nil, "the bottle is a tool out")
	return bottle, c
end

test("a soju or beer bottle picked becomes a carried tool, held as itself (answer 147)", function()
	for _, row in { { "SojuBottle", "Soju" }, { "BrownBottle", "Beer" } } do
		local w = newWorld()
		local me = player("a")
		local bottle = w.entry(row[1], "Bottle", { FoodItem = row[2], Fill = 1 })
		eq(w.api.handPick(me, KEY, bottle.Name), true, row[1])
		local c = carried(w, me)
		assert(c ~= nil, row[1] .. " is a tool")
		eq(c.kind, I.Bottle, row[1] .. "'s kind")
		eq(c.entry, bottle, "its own entry, carried")
		eq(me.HeldKind, I.Bottle, row[1] .. "'s HeldKind")
		eq(me.Utensil, Hand.UTENSIL.None, "held as itself")
		eq(w.api.heldOf(me), "Bottle", "the drinks read it as a bottle")
		eq(c.tool.attrs.total, SWIGS, "the ring: one segment a swig")
		eq(c.tool.attrs.left, SWIGS, "full")
	end
end)

test("the steel water bottle stays hand-held (answer 147)", function()
	local w = newWorld()
	local me = player("a")
	local water = w.entry("WaterBottle", "Bottle", { Fill = 1 })
	eq(w.api.handPick(me, KEY, water.Name), true)
	eq(carried(w, me), nil, "no tool")
	eq(water.holder, me, "in the hand")
	eq(me.HeldKind, I.Water)
end)

test("a bottle tool counts toward the carry limit (answers 4, 150)", function()
	local w = newWorld()
	local me = player("a")
	for n = 1, MAX do
		local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
		eq(w.api.handPick(me, KEY, g.Name), true, "glass " .. n)
		w.clock += 1
	end
	local bottle = w.entry("SojuBottle", "Bottle", { FoodItem = "Soju", Fill = 1 })
	local ok, why = w.api.handPick(me, KEY, bottle.Name)
	eq(ok, false, "refused")
	eq(why, R.HandsFull)
	eq(bottle.holder, nil, "it stays on the table")
	local w2 = newWorld()
	local you = player("b")
	sojuOut(w2, you)
	for n = 2, MAX do
		local g = w2.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
		eq(w2.api.handPick(you, KEY, g.Name), true, "glass " .. n)
		w2.clock += 1
	end
	local over = w2.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(select(2, w2.api.handPick(you, KEY, over.Name)), R.HandsFull, "the bottle took a place among them")
end)

test("a use is a swig: the fill steps down by a swig's pours and the ring by one (answers 5, 148)", function()
	local w = newWorld()
	local me = player("a")
	local bottle, c = sojuOut(w, me)
	local swigged, why = toolsOf(w).use(me)
	eq(swigged, true, "a swig (" .. tostring(why) .. ")")
	near(bottle.attrs.Fill, (SWIGS - 1) / SWIGS, "one swig drawn")
	eq(c.tool.attrs.left, SWIGS - 1, "the ring loses a segment")
	eq(#w.drinks, 1, "the swig reaches the tipsy tracker")
	eq(w.drinks[1].servings, POUR.SwigShots, "a swig's shots (finding F1-12 is unchanged)")
	eq(carried(w, me), c, "still out")
end)

test("an emptied bottle vanishes, entry and Tool (answer 149)", function()
	local w = newWorld()
	local me = player("a")
	local bottle, c = sojuOut(w, me)
	local tool = c.tool
	for n = 1, SWIGS do
		eq(toolsOf(w).use(me), true, "swig " .. n)
		w.clock += 1
	end
	eq(bottle.gone, true, "its entry goes")
	eq(tool.gone, true, "its Tool goes")
	eq(carried(w, me), nil, "nothing out")
	eq(me.HeldKind, nil, "the hand is empty")
	eq(me.pose, false, "the hold pose stops")
end)

test("a bottle tool pours into a diner's held-out glass; poured dry, it vanishes (answers 13, 148, 149)", function()
	local w = newWorld()
	local me, you = player("a"), player("b")
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 0 })
	eq(w.api.handPick(you, KEY, glass.Name), true, "a glass tool held out")
	local bottle, c = sojuOut(w, me, 1 / SWIGS)
	local tool = c.tool
	eq(w.api.pourBegin(me, you), true, "the pour begins")
	w.clock += 2
	w.tick()
	eq(glass.attrs.Fill, 1, "the held glass fills")
	near(bottle.attrs.Fill, 0, "the bottle runs dry")
	eq(toolsOf(w).drained(c), true, "drained: the sync hook defers its drain")
	toolsOf(w).drain(c)
	eq(bottle.gone, true, "the bottle goes")
	eq(tool.gone, true, "its Tool goes")
	eq(carried(w, me), nil, "nothing out")
	eq(toolsOf(w).drained(c), false, "a second drain finds nothing to do")
end)

test("a pour heals the hand first: a bottle whose Tool is not out never pours", function()
	local w = newWorld()
	local me, you = player("a"), player("b")
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 0 })
	eq(w.api.handPick(you, KEY, glass.Name), true)
	local _, c = sojuOut(w, me)
	me.equipped = nil -- its Tool went back to the Backpack, unheard
	eq(w.api.pourBegin(me, you), false, "refused")
	eq(carried(w, me), nil, "the hand healed")
	eq(glass.attrs.Fill, 0, "nothing poured")
	eq(c.tool.gone, nil, "the Tool stays in the Backpack")
end)

test("a pour's table access is the hand's: another party's Assigned table refuses (answer 98)", function()
	local C = Spots.CLASS
	local ok, why = HandRules.access(C.Assigned, false, false, true)
	eq(ok, false, "not a member there")
	eq(why, R.Member)
	eq((HandRules.access(C.Assigned, true, true, true)), true, "your own table")
	eq(HandRules.TABLE_ACTS[Hand.ACT.PourBegin], true, "a pour is a table act on Remotes.Hand")
end)

test("a part-full bottle goes back on a free drink spot; a full one is refused (answer 152)", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Drink_1", K.Drink, 1)
	w.spot("Drink_2", K.Drink, 1)
	w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Spot = "Drink_2" })
	local bottle = sojuOut(w, me)
	eq(toolsOf(w).use(me), true, "a swig first")
	local ok, why = toolsOf(w).putBack(me, KEY, "Drink_2")
	eq(ok, false, "a full spot")
	eq(why, R.Spot)
	eq(carried(w, me) ~= nil, true, "still out")
	eq(toolsOf(w).putBack(me, KEY, "Drink_1"), true, "a free one")
	eq(bottle.key, KEY, "on the table")
	eq(bottle.attrs.Spot, "Drink_1")
	eq(carried(w, me), nil, "out of the hand")
	eq(bottle.tagged, nil, "never tagged as an empty for the servers")
end)

test("standing up keeps a bottle tool (answer 150)", function()
	local w = newWorld()
	local me = player("a")
	local _, c = sojuOut(w, me)
	eq(w.api.stand(me), true)
	eq(carried(w, me), c, "it comes along")
	eq(me.HeldKind, I.Bottle)
end)

test("a bottle dropped with drink left spills and goes: no empty bottle to take (answers 50, 149)", function()
	local w = newWorld()
	local me = player("a")
	w.landing = { key = KEY }
	local bottle, c = sojuOut(w, me)
	local tool = c.tool
	eq(toolsOf(w).drop(me), true)
	eq(#w.spilled, 1, "where it would land")
	eq(#w.spills, 1, "its puddle")
	eq(#w.loose, 0, "nothing lies to be taken")
	eq(bottle.gone, true, "its entry goes")
	eq(tool.gone, true, "its Tool goes")
	eq(carried(w, me), nil)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("bottle_tools: " .. table.concat(failed, ", "))
end
