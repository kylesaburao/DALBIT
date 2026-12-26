-- Offline tests for the dropped food and drink tools on the server (brief 37 T7: ToolActs' drop and take, through
-- Eat.core on the tools' stand-in world, tests/tool_stage.luau): a drop puts the tool away and leaves the carried folder
-- as a loose item, a full drink spills where it lands with its WipeSpill at the table there and no meal record, an
-- empty one doesn't, a failed drop keeps the item carried, and a TAKE makes it the taker's tool in the taker's folder,
-- refused HANDS FULL at the limit. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/tool_drops.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local Stage = require("./tool_stage")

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

local R, I = Hand.REASON, Hand.ITEM
local newWorld, player, toolsOf, carried = Stage.newWorld, Stage.player, Stage.toolsOf, Stage.carried
local KEY, MAX = Stage.KEY, Stage.MAX

-- the player picks a glass (fill f) or a piece and holds it out as a tool
local function glassOut(w, me, fill: number)
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = fill })
	eq(w.api.handPick(me, KEY, g.Name), true)
	return g
end
local function pieceOut(w, me)
	local p = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, p.Name), true)
	return p
end

-- the loose item a drop made, as ToolDrop keeps it for a take
local function droppedOf(w, n: number?)
	local loose = w.loose[n or #w.loose]
	local c = loose.carried
	return { entry = c.entry, kind = c.kind, utensil = c.utensil, origin = c.origin, build = c.build }
end

test("a drop puts the tool away, takes the entry out of the carried folder and lets the Tool go", function()
	local w = newWorld()
	local me = player("a")
	local p = pieceOut(w, me)
	local tool = carried(w, me).tool
	eq(toolsOf(w).drop(me), true)
	eq(carried(w, me), nil, "nothing out")
	eq(me.HeldKind, nil, "the hand is empty")
	eq(p.carried, nil, "out of the player's carried folder (the meal's count)")
	eq(p.dropped, true, "parked as a dropped item")
	eq(tool.gone, true, "its Tool goes")
	eq(#w.loose, 1, "one loose item")
	eq(w.loose[1].by, me, "it falls from the dropper's hand")
	eq(w.loose[1].spills, false, "food never spills")
	eq(#w.spills, 0)
	eq(toolsOf(w).hold.out(me), nil)
end)

test("a drop with nothing out is refused Gone", function()
	local w = newWorld()
	local me = player("a")
	local ok, why = toolsOf(w).drop(me)
	eq(ok, false)
	eq(why, R.Gone)
	eq(#w.loose, 0)
end)

test("a full drink dropped spills where it lands: lies empty, WipeSpill at the table there, no meal record", function()
	local w = newWorld()
	local me = player("a")
	local g = glassOut(w, me, 1)
	w.landing = { key = "T2" }
	eq(toolsOf(w).drop(me), true)
	eq(w.loose[1].spills, true)
	eq(g.attrs.Fill, 0, "an empty glass anyone can take (answer 50)")
	eq(#w.spills, 1, "one puddle")
	eq(w.spills[1].at, w.landing, "where it lands")
	eq(#w.jobs, 1)
	eq(w.jobs[1].kind, "WipeSpill")
	eq(w.jobs[1].key, "T2", "the table it lands at")
	eq(#w.noted, 0, "drops are free (answer 91)")
end)

test("a drink dropped away from any table spills with no job (cleared on the drops' timer, answer 133)", function()
	local w = newWorld()
	local me = player("a")
	glassOut(w, me, 0.5)
	w.landing = { key = nil }
	eq(toolsOf(w).drop(me), true)
	eq(#w.spills, 1)
	eq(#w.jobs, 0)
end)

test("an empty glass dropped doesn't spill; nowhere to land lays no puddle", function()
	local w = newWorld()
	local me = player("a")
	glassOut(w, me, 0)
	w.landing = { key = KEY }
	eq(toolsOf(w).drop(me), true)
	eq(w.loose[1].spills, false)
	eq(#w.spills, 0)
	local you = player("b")
	glassOut(w, you, 1)
	w.landing = nil
	eq(toolsOf(w).drop(you), true)
	eq(#w.spills, 0, "fell where nothing is under it")
end)

test("a drop the world can't make keeps the item carried, in the hotbar", function()
	local w = newWorld()
	local me = player("a")
	local p = pieceOut(w, me)
	local c = carried(w, me)
	w.noDrop = true
	eq(select(2, toolsOf(w).drop(me)), R.Gone)
	eq(p.carried, me.owner, "back in the carried folder")
	eq(c.tool.gone, nil, "its Tool stays")
	eq(toolsOf(w).hold.out(me), nil, "put away")
	w.noDrop, w.noPark = nil, true
	eq(toolsOf(w).equip(me, c.tool), true)
	eq(select(2, toolsOf(w).drop(me)), R.Gone, "a park that fails")
	eq(p.carried, me.owner)
	eq(#w.loose, 0)
end)

test("a TAKE makes the dropped item the taker's tool, in the taker's carried folder (answers 12, 132)", function()
	local w = newWorld()
	local me, you = player("a"), player("b")
	w.world.originAt = function()
		return { id = "meal", paid = false }
	end
	local p = pieceOut(w, me)
	local origin = carried(w, me).origin
	assert(origin ~= nil, "origin captured")
	eq(toolsOf(w).drop(me), true)
	eq(toolsOf(w).take(you, droppedOf(w)), true)
	local c = carried(w, you)
	assert(c ~= nil, "the taker holds it out")
	eq(c.entry, p, "the same entry, its bites with it")
	eq(c.owner, you.owner, "the taker owns it")
	eq(p.carried, you.owner, "in the taker's carried folder")
	eq(c.kind, I.Piece)
	eq(c.origin, origin, "it keeps the meal it came from")
	eq(you.equipped, c.tool, "a Tool equipped for the taker")
	eq(carried(w, me), nil, "nothing back for the dropper")
end)

test("a TAKE at the carry limit is refused HANDS FULL on ToolsResult; the item stays loose (answer 60)", function()
	local w = newWorld()
	local me, you = player("a"), player("b")
	local p = pieceOut(w, me)
	eq(toolsOf(w).drop(me), true)
	local dropped = droppedOf(w)
	for _ = 1, MAX do
		w.clock += 1
		pieceOut(w, you)
	end
	w.results = {}
	local ok, why = toolsOf(w).take(you, dropped)
	eq(ok, false)
	eq(why, R.HandsFull)
	local r = w.results[#w.results]
	eq(r.owner, you.owner)
	eq(r.seq, nil, "a refusal the client did not number")
	eq(r.ok, false)
	eq(r.why, R.HandsFull)
	eq(p.dropped, true, "still dropped")
	eq(p.carried, nil)
end)

test("an empty dropped glass taken is an empty glass tool", function()
	local w = newWorld()
	local me, you = player("a"), player("b")
	local g = glassOut(w, me, 1)
	w.landing = { key = KEY }
	eq(toolsOf(w).drop(me), true)
	eq(toolsOf(w).take(you, droppedOf(w)), true)
	local c = carried(w, you)
	eq(c.entry, g)
	eq(c.tool.attrs.fill, 0)
	eq(c.tool.attrs.empty, true)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_drops: " .. table.concat(failed, "; "))
end
