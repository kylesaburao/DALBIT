-- Offline tests for the food and drink tools on the server (brief 37: ServerScriptService/DalbitFood ToolActs, ToolHold
-- and ToolStore, through Eat.core with its hand rules and the tools' values), on a stand-in world of plain tables: a pick
-- becoming a tool, the carry limit and HANDS FULL, bites until it vanishes, sips to an empty tool (a water cup's two),
-- the put back with the empties' tag and key, the respawn's reissue, StowFood, the tower's coupe, the servers' collect,
-- one thing in hand with the water bottle and with the seated CHOPSTICKS (one pair in hand), the fold, the dip and the
-- wrap's attributes (brief 74), the mix, the grill, the scrap dish and leaving (the soju and beer bottle tools are
-- tests/bottle_tools.luau's). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local Eat = require("../Eat")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")
local Stew = require("../../../ReplicatedStorage/DalbitFood/Stew")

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

local Stage = require("./tool_stage")

local R, I, K = Hand.REASON, Hand.ITEM, Spots.KIND
local newWorld, player, toolsOf, carried = Stage.newWorld, Stage.player, Stage.toolsOf, Stage.carried
local KEY, MAX, SIDE = Stage.KEY, Stage.MAX, Stage.SIDE

test("a glass picked becomes a carried tool, equipped, held as the glass itself", function()
	local w = newWorld()
	local me = player("a")
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	local c = carried(w, me)
	assert(c ~= nil, "the glass is the tool out")
	eq(c.entry, glass, "a whole item's own entry is carried")
	eq(glass.carried, me.owner, "in the player's carried folder")
	eq(glass.key, nil, "off the table")
	eq(me.equipped, c.tool, "its Tool is equipped")
	eq(me.HeldKind, I.Glass)
	eq(w.api.heldOf(me), "Glass", "the legacy kind sips read")
	eq(c.tool.attrs.fill, 1)
	eq(c.tool.attrs.empty, false)
end)

test("a morsel off a shared dish becomes a carried morsel, the dish's portion taken at the pick", function()
	local w = newWorld()
	local me = player("a")
	local dish = w.entry("Banchan", "Banchan", { FoodItem = "Kimchi", Level = "full", Food = 2 })
	eq(w.api.handPick(me, KEY, dish.Name), true)
	local c = carried(w, me)
	assert(c ~= nil, "a morsel tool")
	eq(c.kind, I.Morsel)
	w.spot("Grill", K.Grill, 0)
	eq(toolsOf(w).grill(me, KEY, "Grill", nil), false, "ordinary banchan stays off the grill")
	eq(carried(w, me), c, "still equipped")
	assert(c.entry ~= dish, "made apart from the dish")
	eq(c.entry.carried, me.owner)
	eq(c.entry.attrs.FoodItem, "Kimchi", "made of the dish's food")
	eq(c.utensil, Hand.UTENSIL.Chopsticks, "it rides on the chopsticks")
	eq(dish.attrs.Level, "half", "the dish shows a portion gone")
	eq(dish.holder, nil, "the dish stays on the table, free")
end)

test("a plate dish's portion is carried as a morsel entry of its food, on the chopsticks", function()
	local w = newWorld()
	local me = player("a")
	local bowl = w.entry("Plate", "Plate", { FoodItem = "Bingsu", Level = "full" })
	eq(w.api.handPick(me, KEY, bowl.Name), true)
	local c = carried(w, me)
	eq(c.kind, I.Morsel)
	eq(c.utensil, Hand.UTENSIL.Chopsticks)
	eq(c.entry.attrs.FoodKind, "Morsel")
	eq(c.entry.attrs.FoodItem, "Bingsu")
end)

test("a plate's every pick steps its look down; the sixth empties it and a seventh carries nothing", function()
	local w = newWorld()
	local plate = w.entry("Plate", "Plate", { FoodItem = "Tteok", Level = "full" })
	local shown: { [string]: boolean } = {}
	for n = 1, 6 do
		local me = player("p" .. n)
		eq(w.api.handPick(me, KEY, plate.Name), true, "pick " .. n)
		assert(carried(w, me) ~= nil, "pick " .. n .. " carries a morsel")
		local step = tostring(plate.attrs.Level) .. "/" .. tostring(plate.attrs.DishLeft)
		eq(shown[step], nil, "pick " .. n .. " shows a step of its own")
		shown[step] = true
		w.clock += 1
	end
	eq(plate.attrs.Level, "empty", "six picks empty it")
	eq(plate.attrs.DishLeft, 0)
	local late = player("late")
	w.api.handPick(late, KEY, plate.Name)
	eq(carried(w, late), nil, "an empty plate gives no morsel")
	eq(plate.attrs.Level, "empty")
	eq(plate.Parent, true, "the empty stays for the servers")
end)

test("a spoonful off the stew pot takes one of its spoonfuls; the emptied pot gives no more", function()
	local w = newWorld()
	local pot = w.entry("StewPot", "Stew", { FoodItem = "Doenjang", Level = "full", Spot = "B1" })
	local me = player("a")
	eq(w.api.handPick(me, KEY, pot.Name), true)
	local c = carried(w, me)
	assert(c ~= nil, "a spoonful tool")
	eq(c.kind, I.Spoonful)
	eq(pot.attrs[Stew.ATTR.Level], 7, "8 less one")
	for n = 2, 8 do
		w.clock += 1
		local other = player("s" .. n)
		eq(w.api.handPick(other, KEY, pot.Name), true, "spoonful " .. n)
		assert(carried(w, other) ~= nil, "spoonful " .. n .. " carried")
	end
	-- the pot's clock: its level as of its last write, boiling on since (Stew.level)
	eq(pot.attrs[Stew.ATTR.Level] <= 0, true, "eight spoonfuls empty it")
	w.clock += 1
	local late = player("late")
	w.api.handPick(late, KEY, pot.Name)
	eq(carried(w, late), nil, "an empty pot gives no spoonful")
end)

-- brief 37 answer 142: a dish gives its portions and then no more; a pick off an emptied dish answers Gone, silently,
-- with nothing lifted or carried (the MOONLIGHT lounge-booth run: a stew's picks 7 and 8 each made a spoonful tool)
local function emptyPicks(w, dish, from: number, to: number)
	local level, left, stew = dish.attrs.Level, dish.attrs.DishLeft, dish.attrs[Stew.ATTR.Level]
	for n = from, to do
		w.clock += 1
		local late = player("late" .. n)
		local ok, why = w.api.handPick(late, KEY, dish.Name)
		eq(ok, false, "pick " .. n .. " answers not-ok")
		eq(why, R.Gone, "pick " .. n .. " is Gone")
		eq(carried(w, late), nil, "pick " .. n .. " carries nothing")
		eq(late.HeldKind, nil, "pick " .. n .. " leaves the hand empty")
		eq(dish.holder, nil, "pick " .. n .. " leaves the dish free")
	end
	eq(dish.attrs.Level, level, "the dish's look stays")
	eq(dish.attrs.DishLeft, left, "its share stays")
	eq(dish.attrs[Stew.ATTR.Level], stew, "a pot's level stays")
	eq(dish.Parent, true, "the empty stays for the servers")
end

test("a plate's picks 7 and 8 after its sixth emptied it answer Gone and make no tool", function()
	local w = newWorld()
	local plate = w.entry("Plate", "Plate", { FoodItem = "Tteok", Level = "full" })
	for n = 1, 6 do
		w.clock += 1
		eq(w.api.handPick(player("p" .. n), KEY, plate.Name), true, "pick " .. n)
	end
	eq(plate.attrs.Level, "empty", "six picks empty it")
	emptyPicks(w, plate, 7, 8)
end)

test("a stew's picks 7 and 8 after its sixth emptied it (boiling down between picks) answer Gone, no tool", function()
	local w = newWorld()
	local pot = w.entry("StewPot", "Stew", { FoodItem = "DoenjangJjigae", Level = "full", Spot = "B1" })
	-- a pick every BOIL seconds: the pot on its burner loses BOIL / LossEvery of a spoonful between picks, so the
	-- sixth pick takes its last spoonful (8 less 6 picks less 6 x 0.4 boiled is below 0)
	local BOIL = 24
	for n = 1, 6 do
		w.clock += BOIL
		local me = player("s" .. n)
		eq(w.api.handPick(me, KEY, pot.Name), true, "pick " .. n)
		assert(carried(w, me) ~= nil, "pick " .. n .. " carries a spoonful")
	end
	eq(pot.attrs[Stew.ATTR.Level], 0, "the sixth pick emptied it")
	emptyPicks(w, pot, 7, 8)
end)

test("one portion an adopt: a morsel tool eaten up takes no more of its dish", function()
	local w = newWorld()
	local me = player("a")
	local plate = w.entry("Plate", "Plate", { FoodItem = "Tteok", Level = "full" })
	eq(w.api.handPick(me, KEY, plate.Name), true)
	local left = plate.attrs.DishLeft
	eq(left, 5 / 6, "one of six")
	for _ = 1, 4 do
		w.clock += 2
		toolsOf(w).use(me)
	end
	eq(plate.attrs.DishLeft, left, "its bites take nothing more")
	toolsOf(w).reissue(me.owner)
	eq(plate.attrs.DishLeft, left, "a respawn's reissue takes nothing")
end)

test("a mushroom slice off its plate takes one of the plate's pieces", function()
	local w = newWorld()
	local me = player("a")
	local plate = w.entry("MushroomPlate", "Side", { FoodItem = "Mushroom", Pieces = 3 })
	eq(w.api.handPick(me, KEY, plate.Name), true)
	assert(carried(w, me) ~= nil, "a side tool")
	eq(plate.attrs.Pieces, 2, "a slice gone")
	eq(carried(w, me).entry.attrs.Class, Stage.sideClass.MushroomPlate, "grill class")
	eq(carried(w, me).entry.attrs.Pieces, nil, "the slice is not a plate")
end)

test(
	"at the carry limit a tool pick is refused HANDS FULL before anything is lifted; the water bottle is still picked",
	function()
		local w = newWorld()
		local me = player("a")
		for n = 1, MAX do
			local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
			eq(w.api.handPick(me, KEY, g.Name), true, "glass " .. n)
			w.clock += 1
		end
		local last = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
		local ok, why = w.api.handPick(me, KEY, last.Name)
		eq(ok, false)
		eq(why, R.HandsFull)
		eq(last.holder, nil, "nothing lifted")
		eq(last.key, KEY, "it stays on the table")
		local told = w.results[#w.results]
		eq(told.why, R.HandsFull, "the hotbar hears HANDS FULL")
		eq(told.seq, nil, "on Remotes.ToolsResult, unnumbered")
		eq(told.owner, me.owner)
		local bottle = w.entry("WaterBottle", "Bottle", { Fill = 1 })
		w.clock += 1
		eq(w.api.handPick(me, KEY, bottle.Name), true, "the water bottle is no tool: it is picked at the limit")
		eq(me.HeldKind, I.Water)
		eq(carried(w, me), nil, "the tool out was put away for the water bottle (answer 61)")
		eq(me.equipped, nil)
	end
)

test("bites until a piece vanishes: its entry and its Tool go; every bite is the eater's meal bite", function()
	local w = newWorld()
	local me = player("a")
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, piece.Name), true)
	local c = carried(w, me)
	local tool = c.tool
	eq(tool.attrs.left, 2)
	eq(toolsOf(w).use(me), true, "bite 1")
	eq(tool.attrs.left, 1, "the Tool shows a bite left")
	local ok, why = toolsOf(w).use(me)
	eq(ok, false, "a bite sooner than the gap")
	eq(why, R.Rate)
	w.clock += 1
	eq(toolsOf(w).use(me), true, "bite 2")
	eq(piece.gone, true, "eaten up")
	eq(tool.gone, true, "its Tool goes")
	eq(carried(w, me), nil)
	eq(me.HeldKind, nil)
	eq(me.mealBites, 2, "two meal bites")
end)

test("a portion tool eaten up by the hand's own eat goes with its Tool; its bites left follow every bite", function()
	local w = newWorld()
	local me = player("a")
	local plate = w.entry("Plate", "Plate", { FoodItem = "Tteok", Level = "full" })
	eq(w.api.handPick(me, KEY, plate.Name), true)
	local c = carried(w, me)
	local tool = c.tool
	local total = tool.attrs.total
	assert(type(total) == "number" and total >= 2, "a morsel of two bites or more")
	for n = 1, total - 1 do
		eq(w.api.eatHeld(me), true, "bite " .. n)
		eq(tool.attrs.left, total - n, "the Tool shows the hand's bites left after bite " .. n)
		w.clock += 2
	end
	eq(w.api.eatHeld(me), true, "the last bite")
	eq(tool.gone, true, "its Tool goes")
	eq(carried(w, me), nil, "nothing carried")
	eq(me.HeldKind, nil)
	eq(me.pose, false, "the hold pose ends")
end)

test("a rice bowl eaten up vanishes too (answer 64)", function()
	local w = newWorld()
	local me = player("a")
	local rice = w.entry("Rice", "Rice", { FoodItem = "SteamedRice", Level = "full" })
	eq(w.api.handPick(me, KEY, rice.Name), true)
	local tool = carried(w, me).tool
	for n = 1, 5 do
		eq(toolsOf(w).use(me), true, "bite " .. n)
		w.clock += 1
	end
	eq(rice.gone, true, "the empty bowl goes")
	eq(tool.gone, true)
end)

test("a shot sipped empty stays as an empty tool; another sip is refused; a water cup gives two sips", function()
	local w = newWorld()
	local me = player("a")
	local shot = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, shot.Name), true)
	local c = carried(w, me)
	eq(toolsOf(w).use(me), true, "the one sip")
	eq(shot.attrs.Fill, 0)
	eq(c.tool.attrs.empty, true, "an empty glass tool")
	eq(c.tool.gone, nil, "it stays")
	eq(#w.drinks, 1, "the sip reached the tipsy tracker")
	w.clock += 2
	eq(toolsOf(w).use(me), false, "nothing to sip")
	local cup = w.entry("SojuGlass", "Glass", { FoodItem = "Water", Fill = 1 })
	w.clock += 2
	eq(w.api.handPick(me, KEY, cup.Name), true)
	eq(toolsOf(w).use(me), true, "sip 1")
	eq(cup.attrs.Fill, 0.5, "a water cup sips in two (Kit.Food.Tools.WaterSips)")
	w.clock += 2
	eq(toolsOf(w).use(me), true, "sip 2")
	eq(cup.attrs.Fill, 0)
end)

test("a drink tool's ring: its sips left and in all follow each sip and a refill (answers 35, 39, 53, 74)", function()
	local w = newWorld()
	local me = player("a")
	local function ring(c)
		return tostring(c.tool.attrs.left) .. "/" .. tostring(c.tool.attrs.total)
	end
	local beer = w.entry("BeerGlass", "Glass", { FoodItem = "Beer", Fill = 1 })
	eq(w.api.handPick(me, KEY, beer.Name), true)
	local c = carried(w, me)
	eq(ring(c), "3/3", "a full beer: three sips")
	eq(toolsOf(w).use(me), true)
	eq(ring(c), "2/3", "one sip down")
	w.clock += 2
	eq(toolsOf(w).use(me), true)
	eq(ring(c), "1/3")
	-- a pour fills it again while it is out: ToolWorld's follow runs the hold's sync on the entry's Fill
	beer.attrs.Fill = 1
	toolsOf(w).hold.sync(c)
	eq(ring(c), "3/3", "a refill restores every sip")
	for _ = 1, 3 do
		w.clock += 2
		eq(toolsOf(w).use(me), true)
	end
	eq(ring(c), "0/3", "an empty glass keeps its three segments (answer 39)")
	eq(c.tool.attrs.empty, true)
	w.clock += 2
	local cup = w.entry("SojuGlass", "Glass", { FoodItem = "Water", Fill = 1 })
	eq(w.api.handPick(me, KEY, cup.Name), true)
	eq(ring(carried(w, me)), "2/2", "a water cup: two sips (Kit.Food.Tools.WaterSips)")
	w.clock += 2
	local shot = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, shot.Name), true)
	eq(ring(carried(w, me)), "1/1", "a soju shot: one sip")
end)

test("the toast raises whatever tool is out, even an emptied glass or food; with nothing out, an empty hand", function()
	local w = newWorld()
	local me, friend, idle = player("a"), player("b"), player("c")
	w.seated[KEY] = { me, friend, idle }
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, piece.Name), true)
	local shot = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(friend, KEY, shot.Name), true)
	eq(toolsOf(w).use(friend), true, "the shot sipped empty")
	eq(carried(w, friend).tool.attrs.empty, true)
	w.clock += 1
	eq(w.api.toast(me), true, "a food tool out toasts")
	local members = w.toasts[1]
	eq(#members, 2)
	eq(table.find(members, me) ~= nil, true)
	eq(table.find(members, friend) ~= nil, true, "an emptied glass tool joins")
	eq(table.find(members, idle), nil, "an empty hand at the table stays out")
	eq(w.api.toast(idle), true, "with nothing out, the toaster's empty hand")
	eq(table.find(w.toasts[2], idle) ~= nil, true)
end)

test("an empty glass put back lies at its spot, tagged with its table's key; the Tool goes", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Drink_1", K.Drink, 1)
	local shot = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, shot.Name), true)
	local tool = carried(w, me).tool
	eq(toolsOf(w).use(me), true)
	eq(toolsOf(w).putBack(me, KEY, "Drink_1", nil), true)
	eq(shot.key, KEY)
	eq(shot.attrs.Spot, "Drink_1")
	eq(shot.tagged, KEY, "the empties' tag with its table's key")
	eq(shot.holder, nil)
	eq(tool.gone, true)
	eq(carried(w, me), nil)
	eq(me.HeldKind, nil, "the hand is empty")
end)

test("a put back onto a full spot, or one that doesn't take the kind, is refused Spot and keeps the tool", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Drink_1", K.Drink, 1)
	w.spot("Plate_1", K.Plate, 6)
	local other = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Spot = "Drink_1" })
	local shot = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, shot.Name), true)
	eq(select(2, toolsOf(w).putBack(me, KEY, "Drink_1", nil)), R.Spot, "full")
	eq(select(2, toolsOf(w).putBack(me, KEY, "Plate_1", nil)), R.Spot, "a plate takes no glass")
	eq(carried(w, me).entry, shot, "still out")
	eq(other.attrs.Spot, "Drink_1")
end)

test("a half-eaten piece put back keeps its bites left; picked again it resumes", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Plate_1", K.Plate, 6)
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, piece.Name), true)
	eq(toolsOf(w).use(me), true)
	eq(toolsOf(w).putBack(me, KEY, "Plate_1", nil), true)
	eq(piece.attrs[Hand.ATTR.EntryBitesLeft], 1, "one bite left on its entry")
	eq(piece.tagged, nil, "food is not the servers' empties")
	w.clock += 1
	eq(w.api.handPick(me, KEY, piece.Name), true)
	eq(carried(w, me).tool.attrs.left, 1, "resumes at one")
	eq(me.BitesLeft, 1)
end)

test("only the matching carried entry keeps its diner’s meal during reissue", function()
	local w = newWorld()
	local me = player("a")
	local tools = toolsOf(w)
	local state = require("../FoodState")
	local meal = state.newMeal(KEY, 1, 1)
	w.world.originAt = function(owner, key)
		assert(owner == me.owner and key == KEY, "source meal")
		return meal.origin
	end
	local p = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, p.Name), true)
	local item = carried(w, me)
	tools.putAway(me)
	item.tool = nil
	eq(tools.carries(me.owner, meal.origin, p), true)
	eq(tools.carries(me.owner, state.newMeal(KEY, 2, 1).origin, nil), false)
	tools.reissue(me.owner)
	eq(tools.carries(me.owner, meal.origin, p), true)
	tools.forget(me.owner)
	eq(tools.carries(me.owner, meal.origin, nil), false)
end)

test("a respawn gives every carried item a new Tool; nothing else (gear is never carried here)", function()
	local w = newWorld()
	local me = player("a")
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	local p = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, g.Name), true)
	w.clock += 1
	eq(w.api.handPick(me, KEY, p.Name), true)
	local before = #w.tools
	-- the character goes (Eat.connect's forget), a new one comes
	w.api.forget(me)
	local fresh = player("a")
	fresh.owner = me.owner
	me.owner.char = fresh
	toolsOf(w).reissue(me.owner)
	eq(#w.tools, before + 2, "two new Tools, one per carried item")
	eq(w.tools[#w.tools].attrs.total, 2, "a reissued Tool shows its bites before it is equipped")
	eq(w.tools[#w.tools].attrs.left, 2)
	eq(w.tools[#w.tools - 1].attrs.fill, 1, "a reissued glass shows its fill")
	eq(g.carried, me.owner, "the glass stays carried")
	eq(p.carried, me.owner, "the piece stays carried")
	eq(g.gone, nil)
	local t = w.tools[#w.tools]
	eq(toolsOf(w).equip(fresh, t), true, "the new Tool equips")
	eq(fresh.HeldKind, I.Piece)
end)

test(
	"StowFood puts a food tool away and keeps food from coming out; a drink stays out; cleared, the food returns",
	function()
		local w = newWorld()
		local me = player("a")
		local p = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
		local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
		eq(w.api.handPick(me, KEY, p.Name), true)
		local pieceTool = carried(w, me).tool
		me.StowFood = true
		toolsOf(w).stowFood(me, true)
		eq(carried(w, me), nil, "the food went back to the hotbar")
		eq(me.HeldKind, nil)
		eq(select(2, toolsOf(w).equip(me, pieceTool)), R.Busy, "food doesn't come out while dancing")
		w.clock += 1
		eq(w.api.handPick(me, KEY, g.Name), true, "a drink comes out")
		local glassTool = carried(w, me).tool
		toolsOf(w).stowFood(me, true)
		eq(carried(w, me).tool, glassTool, "a drink stays out")
		toolsOf(w).unequip(me, glassTool)
		me.StowFood = nil
		toolsOf(w).stowFood(me, false)
		eq(carried(w, me).tool, pieceTool, "the stowed food comes back")
		toolsOf(w).unequip(me, pieceTool)
		me.StowFood = true
		w.clock += 1
		local more = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
		eq(w.api.handPick(me, KEY, more.Name), true, "food picked while dancing is carried")
		local made = w.tools[#w.tools]
		eq(made.carried.entry, more)
		eq(made.attrs.left, 2, "its Tool shows its bites though it stays in the hotbar")
		eq(carried(w, me), nil, "not out")
	end
)

test("one thing in hand: equipping a tool sets the held water bottle back", function()
	local w = newWorld()
	local me = player("a")
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(w.api.handPick(me, KEY, g.Name), true)
	local tool = carried(w, me).tool
	w.clock += 1
	local bottle = w.entry("WaterBottle", "Bottle", { Fill = 1 })
	eq(w.api.handPick(me, KEY, bottle.Name), true)
	eq(bottle.holder, me)
	eq(toolsOf(w).equip(me, tool), true)
	eq(bottle.holder, nil, "the bottle went back")
	eq(me.HeldKind, I.Glass)
end)

-- one pair in hand (brief 74 two-tools contract section 2): the seated CHOPSTICKS, out, and a load the hand holds that
-- is no tool (a leaf here; a platter strip and a stem alike) never show together, whichever came first
local ToolNames = require("../../../ReplicatedStorage/DalbitFood/ToolNames")
local function seated(w, me)
	toolsOf(w).seat(me, KEY)
	local chopsticks = toolsOf(w).seats.toolOf(me.owner, ToolNames.GEAR.Chopsticks)
	assert(chopsticks ~= nil, "the seat gave the CHOPSTICKS")
	me.equipped = chopsticks
	eq(toolsOf(w).equip(me, chopsticks), true)
	eq(me.seatGripped, chopsticks, "the CHOPSTICKS in hand")
	return chopsticks
end

test("a hand-held load picked with the seat CHOPSTICKS out puts them away: one pair in hand", function()
	local w = newWorld()
	local me = player("a")
	seated(w, me)
	local leaf = w.entry("Leaf", "Leaf", {})
	eq(w.api.handPick(me, KEY, leaf.Name), true)
	eq(leaf.holder, me, "the leaf in hand")
	eq(me.seatGripped, nil, "the CHOPSTICKS' own pair let go")
	eq(me.equipped, nil, "the CHOPSTICKS back in the Backpack")
end)

test("a carried pick with the seat CHOPSTICKS out leaves the swap to its own Tool's equip", function()
	local w = newWorld()
	local me = player("a")
	seated(w, me)
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(w.api.handPick(me, KEY, g.Name), true)
	eq(me.equipped, carried(w, me).tool, "the glass's Tool out, not put away by the step aside")
end)

test("the seat CHOPSTICKS equipped with a load in hand set the load back first: one pair in hand", function()
	local w = newWorld()
	local me = player("a")
	local chopsticks = seated(w, me)
	local leaf = w.entry("Leaf", "Leaf", {})
	eq(w.api.handPick(me, KEY, leaf.Name), true)
	eq(leaf.holder, me)
	me.equipped = chopsticks
	eq(toolsOf(w).equip(me, chopsticks), true)
	eq(leaf.holder, nil, "the leaf went back")
	eq(me.seatGripped, chopsticks, "the CHOPSTICKS in hand")
end)

test("the tower's coupe: given as a full glass tool, three sips to empty, it can't be laid on a table", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Drink_1", K.Drink, 1)
	local built = 0
	local ok = toolsOf(w).give(
		me,
		"ChampagneTower",
		{ FoodKind = "Glass", FoodItem = "ChampagneTower", Fill = 1 },
		function()
			built += 1
			return {}
		end
	)
	eq(ok, true)
	local c = carried(w, me)
	assert(c ~= nil, "the coupe is out")
	eq(c.kind, I.Glass)
	for n = 1, 3 do
		eq(toolsOf(w).use(me), true, "sip " .. n)
		w.clock += 2
	end
	eq(c.entry.attrs.Fill, 0)
	eq(c.tool.attrs.empty, true)
	eq(#w.drinks, 3, "each sip reached the tipsy tracker")
	eq(select(2, toolsOf(w).putBack(me, KEY, "Drink_1", nil)), R.Spot)
end)

test(
	"the servers collect a tagged empty: it goes and frees its spot; a second collect, or an untagged one, is false",
	function()
		local w = newWorld()
		local me = player("a")
		w.spot("Drink_1", K.Drink, 1)
		local shot = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
		eq(w.api.handPick(me, KEY, shot.Name), true)
		eq(toolsOf(w).use(me), true)
		eq(toolsOf(w).putBack(me, KEY, "Drink_1", nil), true)
		local npc = { name = "server" }
		eq(toolsOf(w).collectEmpty(npc, shot), true)
		eq(shot.gone, true)
		eq(shot.tagged, nil, "untagged")
		eq(toolsOf(w).collectEmpty(npc, shot), false, "already gone")
		local full = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
		eq(toolsOf(w).collectEmpty(npc, full), false, "not an empty laid back")
	end
)

test("fold: a piece onto a leaf on your plate makes a wrap in the piece's own Tool", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Plate_1", K.Plate, 6)
	local leaf = w.entry("Leaf", "Leaf", { Spot = "Plate_1" })
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, piece.Name), true)
	local tool = carried(w, me).tool
	w.clock += 1
	eq(toolsOf(w).fold(me, leaf), true)
	local c = carried(w, me)
	eq(c.kind, I.Wrap)
	eq(c.tool, tool, "the same Tool, so the same slot")
	eq(tool.gone, nil)
	eq(leaf.gone, true, "the leaf went into the wrap")
	eq(piece.gone, true, "the piece went into the wrap")
	eq(c.tool.attrs.left, 3, "a wrap's three bites")
end)

-- ---------------------------------------------------------------- eating with depth (brief 74): dip, the wrap
local ATTR = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames").ATTR
local SAUCE = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames").SAUCE

-- a cooked piece picked whole off the table as the tool out
local function pieceOut(w, me, item, over)
	local attrs = { Frozen = true, FoodItem = item, CookSince = w.clock }
	for k, v in over or {} do
		attrs[k] = v
	end
	local piece = w.entry("Piece", "Piece", attrs)
	eq(w.api.handPick(me, KEY, piece.Name), true)
	return piece
end

-- catches: a dip that writes no sauce or the wrong well's, a refused dip that clears the earlier sauce, the latest dip
-- not replacing, a dip on the wrong spot or item, and a missing world.depth that throws instead of refusing
test("dip: the piece out takes the well's sauce under the point, the latest replacing; refusals keep it", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Dip_1", K.Dip, 0)
	w.spot("Plate_1", K.Plate, 6)
	local t = toolsOf(w)
	eq(select(2, t.dip(me, KEY, "Dip_1", -1)), R.Gone, "nothing out")
	local piece = pieceOut(w, me, "Brisket")
	eq(t.dip(me, KEY, "Dip_1", -1), true)
	eq(piece.attrs[ATTR.Sauce], SAUCE.Gireum, "the negative well")
	eq(t.dip(me, KEY, "Dip_1", 1), true)
	eq(piece.attrs[ATTR.Sauce], SAUCE.Ssamjang, "the latest dip replaces")
	eq(select(2, t.dip(me, KEY, "Dip_1", 5)), R.Spot, "over neither well")
	eq(select(2, t.dip(me, KEY, "Plate_1", 1)), R.Spot, "not a Dip spot")
	eq(select(2, t.dip(me, KEY, "Nowhere", 1)), R.Spot, "no such spot")
	eq(select(2, t.dip(me, KEY, "Dip_1", nil)), R.Spot, "no point")
	eq(piece.attrs[ATTR.Sauce], SAUCE.Ssamjang, "a refused dip keeps the sauce")
	w.world.depth = nil
	eq(select(2, t.dip(me, KEY, "Dip_1", -1)), R.Gone, "no world.depth")
	eq(#w.warnings, 1, "warned once")
	eq(select(2, t.dip(me, KEY, "Dip_1", -1)), R.Gone)
	eq(#w.warnings, 1, "only once")
	eq(piece.attrs[ATTR.Sauce], SAUCE.Ssamjang)
	local w2 = newWorld()
	local you = player("b")
	w2.spot("Dip_1", K.Dip, 0)
	local glass = w2.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w2.api.handPick(you, KEY, glass.Name), true)
	eq(select(2, toolsOf(w2).dip(you, KEY, "Dip_1", 1)), R.Spot, "a glass is not dipped")
	eq(glass.attrs[ATTR.Sauce], nil)
end)

-- catches: a grade the grill's seconds do not give, a missing grade on a piece's Tool, and a non-piece Tool that
-- carries one
test("Tool grade: a piece's Tool shows its grade; a non-piece shows none", function()
	local w = newWorld()
	local me = player("a")
	pieceOut(w, me, "Brisket", { Class = "Cut", CookSecs = 12 })
	eq(carried(w, me).tool.attrs.Grade, "Perfect", "inside the done window")
	local w2 = newWorld()
	local them = player("b")
	pieceOut(w2, them, "Brisket", { Class = "Cut", CookSecs = 40 })
	eq(carried(w2, them).tool.attrs.Grade, "Burnt", "past the char delay")
	local wUnder = newWorld()
	local third = player("c")
	pieceOut(wUnder, third, "Brisket", { Class = "Cut", CookSecs = 3 })
	eq(carried(wUnder, third).tool.attrs.Grade, "Under", "short of done")
	local wGlass = newWorld()
	local you = player("d")
	local glass = wGlass.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(wGlass.api.handPick(you, KEY, glass.Name), true)
	eq(carried(wGlass, you).tool.attrs.Grade, nil, "a glass has no grade")
end)

-- catches: a wrap minted without its contents' tokens, the folded piece's dip lost, a PERFECT piece inside not marked,
-- or the wrap's own dip not reaching its entry
test(
	"fold: the wrap's entry gets WrapOf, the last dipped content's Sauce and WrapPerfect; a dip then replaces it",
	function()
		local w = newWorld()
		local me = player("a")
		w.spot("Plate_1", K.Plate, 6)
		w.spot("Dip_1", K.Dip, 0)
		local leaf = w.entry("Leaf", "Leaf", { Spot = "Plate_1" })
		w.entry(
			"Piece",
			"Piece",
			{ Frozen = true, FoodItem = "Brisket", Spot = "Plate_1", [ATTR.Sauce] = SAUCE.Gireum }
		)
		pieceOut(w, me, "Samgyeopsal", { Perfect = true })
		local t = toolsOf(w)
		eq(t.dip(me, KEY, "Dip_1", 1), true)
		w.clock += 1
		eq(t.fold(me, leaf), true)
		local wrap = carried(w, me)
		eq(wrap.kind, I.Wrap)
		local D = Stage.DEPTH.Ingredients.Items
		eq(wrap.entry.attrs[ATTR.WrapOf], D.Brisket .. "," .. D.Samgyeopsal, "both contents, in the fold's order")
		eq(wrap.entry.attrs[ATTR.Sauce], SAUCE.Ssamjang, "the last dipped content's sauce")
		eq(wrap.entry.attrs[ATTR.WrapPerfect], true, "a PERFECT piece inside")
		eq(t.dip(me, KEY, "Dip_1", -1), true)
		eq(wrap.entry.attrs[ATTR.Sauce], SAUCE.Gireum, "the wrap's own dip replaces")
	end
)

test("mix: a full soju shot into a beer glass on the table makes somaek; the shot stays an empty tool", function()
	local w = newWorld()
	local me = player("a")
	local beer = w.entry("BeerGlass", "Glass", { FoodItem = "Beer", Fill = 1 })
	local shot = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, shot.Name), true)
	eq(toolsOf(w).mix(me, beer), true)
	eq(beer.attrs.FoodItem, "Somaek")
	eq(shot.attrs.Fill, 0)
	eq(carried(w, me).tool.attrs.empty, true)
	w.clock += 2
	eq(toolsOf(w).mix(me, beer), false, "repeated click on a changed glass")
	eq(toolsOf(w).mix(me, w.entry("BeerGlass", "Glass", { FoodItem = "Water", Fill = 1 })), false, "empty shot")
end)

test("grill: a cooked piece goes back on the grill; scrap: food goes into the scrap dish", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Grill", K.Grill, 0)
	w.spot("Scrap_1", K.Scrap, 1)
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	piece.piece = { id = 7, cut = "Brisket", slots = 1, down = 1 }
	eq(w.api.handPick(me, KEY, piece.Name), true)
	eq(toolsOf(w).grill(me, KEY, "Grill", 0.5), true)
	eq(w.pieces[7] ~= nil, true, "on the grill")
	eq(piece.gone, true, "the carried entry went onto the grill")
	eq(carried(w, me), nil)
	w.clock += 1
	local side = w.entry("Banchan", "Banchan", { FoodItem = "Kimchi", Level = "full" })
	eq(w.api.handPick(me, KEY, side.Name), true)
	local morsel = carried(w, me).entry
	eq(toolsOf(w).scrap(me, KEY, "Scrap_1", nil), true)
	eq(morsel.key, KEY)
	eq(morsel.attrs.Spot, "Scrap_1")
	w.clock += 1
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	eq(select(2, toolsOf(w).scrap(me, KEY, "Scrap_1", nil)), R.Spot, "a drink is no scrap")
end)

-- a cooked piece lifted off the grill whose carry fails (CarriedItems.carry nil) goes back on the grill where it lay,
-- else (the grill full) its frozen entry goes, warned: never left unheld with no grill record
test("a grill-lifted piece whose carry fails goes back on the grill, its frozen entry gone", function()
	local w = newWorld()
	local me = player("a")
	local p = w.piece(7, { done = true })
	w.carryFails = true
	w.api.handPick(me, KEY, "x", "7")
	local minted = w.entries[#w.entries]
	eq(minted.attrs.Frozen, true, "the lift minted its frozen entry")
	eq(carried(w, me), nil, "nothing carried")
	eq(w.pieces[7], p, "back on the grill")
	eq(minted.gone, true, "its frozen entry went")
	eq(me.HeldKind, nil, "the hand is empty")
end)

test("a grill-lifted piece whose carry fails, the grill since full, has its frozen entry removed", function()
	local w = newWorld()
	local me = player("a")
	w.piece(7, { done = true })
	w.carryFails = true
	w.used = w.slots -- no room left on the grill by the time it goes back
	w.api.handPick(me, KEY, "x", "7")
	local minted = w.entries[#w.entries]
	eq(minted.attrs.Frozen, true, "the lift minted its frozen entry")
	eq(carried(w, me), nil, "nothing carried")
	eq(w.pieces[7], nil, "no room on the grill")
	eq(minted.gone, true, "its frozen entry went")
end)

test("leaving takes every carried entry and Tool (drops: tests/tool_drops.luau)", function()
	local w = newWorld()
	local me = player("a")
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(w.api.handPick(me, KEY, g.Name), true)
	local tool = carried(w, me).tool
	toolsOf(w).forget(me.owner)
	eq(g.gone, true)
	eq(tool.gone, true)
end)

test("a live setting's glass is carried as a copy, the setting's own hidden where it stands", function()
	local w = newWorld()
	local me = player("a")
	local cup = w.entry("SojuGlass", "Glass", { FoodItem = "Water" })
	cup.setting = KEY
	eq(w.api.handPick(me, KEY, cup.Name), true)
	local c = carried(w, me)
	assert(c.entry ~= cup, "a copy is carried")
	eq(cup.key, KEY, "the setting's glass stays at its table")
	eq(cup.attrs.Held, true, "hidden")
	eq(c.entry.attrs.FoodItem, "Water")
end)

test("an NPC's pick is no tool: NPC diners keep the hand-held item", function()
	local w = newWorld()
	local npc = { name = "n", seat = KEY }
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(w.api.handPick(npc, KEY, g.Name), true)
	eq(g.holder, npc)
	eq(g.carried, nil)
end)

test("with a tool out, the hand's Place puts it back, its Return puts it away, and standing up keeps it", function()
	local w = newWorld()
	local me = player("a")
	w.spot("Drink_1", K.Drink, 1)
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	local p = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, g.Name), true)
	eq(w.api.handPlace(me, KEY, "Drink_1", nil), true, "the Place is the put back")
	eq(g.key, KEY)
	eq(g.attrs.Spot, "Drink_1")
	eq(carried(w, me), nil)
	w.clock += 1
	eq(w.api.handPick(me, KEY, p.Name), true)
	local c = carried(w, me)
	eq(w.api.stand(me), true)
	eq(carried(w, me), c, "standing keeps the tool out (answer 76)")
	eq(p.carried, me.owner)
	eq(w.api.handReturn(me), true, "the Return puts it away")
	eq(carried(w, me), nil)
	eq(me.HeldKind, nil)
	eq(c.tool.gone, nil, "still carried, in the hotbar")
end)

test("the legacy drop refuses a tool out: it is the tools' to put away or back", function()
	local w = newWorld()
	local me = player("a")
	local p = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, p.Name), true)
	eq(select(2, w.api.drop(me)), "busy")
	eq(carried(w, me).entry, p, "still out")
end)

test("a glass whose Tool was destroyed while out never locks the table: the next pick stands", function()
	local w = newWorld()
	local me = player("a")
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	local old = carried(w, me).tool
	old.gone = true -- destroyed with no Unequipped reaching the tools
	w.clock += 1
	local ok, why = w.api.handPick(me, KEY, piece.Name)
	eq(why, nil, "no refusal")
	eq(ok, true, "the pick stands")
	eq(me.HeldKind, I.Piece, "the piece is in hand now")
	eq(carried(w, me).entry, piece)
	eq(glass.carried, me.owner, "the glass is still carried")
	local tool = w.tools[#w.tools - 1]
	eq(tool.carried.entry, glass, "the glass got a new Tool")
	eq(tool.gone, nil)
end)

test("a tool held with no carried item left (its record gone) is cleared at the next pick, never Busy", function()
	local w = newWorld()
	local me = player("a")
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	toolsOf(w).forget(me.owner) -- the carried records go while the hand still holds the glass
	eq(me.HeldKind, I.Glass, "still held")
	w.clock += 1
	local ok, why = w.api.handPick(me, KEY, piece.Name)
	eq(why, nil, "no refusal")
	eq(ok, true, "the pick stands")
	eq(me.HeldKind, I.Piece)
end)

test("a hand-held glass that never became a Tool is adopted at the next pick, never Busy", function()
	local w = newWorld()
	local me = player("a")
	me.player = false -- an NPC's pick: the glass is hand-held, no Tool
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	eq(glass.holder, me)
	me.player = true -- now a player's hand, as a tool pick that failed half way leaves it
	w.clock += 1
	local other = w.entry("SojuGlass", "Glass", { FoodItem = "Beer", Fill = 1 })
	local ok, why = w.api.handPick(me, KEY, other.Name)
	eq(why, nil, "no refusal")
	eq(ok, true, "the pick stands")
	eq(glass.carried, me.owner, "the hand-held glass was carried as a tool")
	eq(carried(w, me).entry, other, "the new glass is out")
	eq(me.HeldKind, I.Glass)
end)

test("a hand-held glass that can't become a Tool leaves the hand (warned), never Busy", function()
	local w = newWorld()
	local me = player("a")
	me.player = false
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	me.player = true
	w.noTools = true
	w.clock += 1
	local bottle = w.entry("WaterBottle", "Bottle", { Fill = 1 })
	local ok, why = w.api.handPick(me, KEY, bottle.Name)
	eq(why, nil, "no refusal")
	eq(ok, true, "the pick stands")
	eq(me.HeldKind, I.Water, "the water bottle is in hand")
	eq(glass.holder, nil, "the glass left the hand")
	eq(#w.warnings > 0, true, "warned")
end)

test("a Tool lost while out (ToolWorld's Destroying) clears the hand at once", function()
	local w = newWorld()
	local me = player("a")
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	local tool = carried(w, me).tool
	tool.gone = true
	toolsOf(w).unequip(me, tool)
	eq(me.HeldKind, nil, "HeldKind cleared")
	eq(w.api.heldOf(me), nil)
end)

test(
	"switching LEFT-HANDED with a tool out moves it to the other hand and back, its pose with it (brief 40 item 8)",
	function()
		local w = newWorld()
		local me = player("a")
		local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
		eq(w.api.handPick(me, KEY, glass.Name), true)
		local c = carried(w, me)
		eq(me.weld, SIDE.Right, "out in the right hand")
		eq(me.poseSide, SIDE.Right)
		local grips, starts = me.grips, me.poseStarts
		me.owner.leftHanded = true
		eq(toolsOf(w).hold.regrip(me), true, "moved")
		eq(me.weld, SIDE.Left, "the copy's one weld at the left hand")
		eq(me.poseSide, SIDE.Left, "the left pose playing")
		eq(me.grips, grips + 1, "gripped once again")
		eq(me.poseStarts, starts + 1, "the pose restarted once")
		me.owner.leftHanded = false
		eq(toolsOf(w).hold.regrip(me), true, "moved back")
		eq(me.weld, SIDE.Right, "back at the right hand")
		eq(me.poseSide, SIDE.Right, "the right pose again")
		eq(me.gripped, c, "the same carried item, still out")
		eq(glass.holder, me, "held by the one character")
		eq(carried(w, me), c)
	end
)

test("switching LEFT-HANDED with no tool out does nothing", function()
	local w = newWorld()
	local me = player("a")
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, glass.Name), true)
	local c = carried(w, me)
	toolsOf(w).unequip(me, c.tool) -- put away into the hotbar
	local grips, starts = me.grips, me.poseStarts
	me.owner.leftHanded = true
	eq(toolsOf(w).hold.regrip(me), false, "nothing to move")
	eq(me.grips, grips, "no grip")
	eq(me.poseStarts, starts, "no pose")
	eq(me.weld, nil, "no weld")
	eq(me.pose, false, "the pose stays off")
	local warned = #w.warnings
	local other = player("b")
	other.owner.leftHanded = true
	eq(toolsOf(w).hold.regrip(other), false, "a player who never had a tool")
	eq(#w.warnings, warned, "not warned")
end)

-- the hold pose and the copy's weld as the hand's state says: on, the right side's, with that carried item gripped
local function holding(w, me, c, what: string)
	eq(carried(w, me), c, what .. ": out")
	eq(me.gripped, c, what .. ": gripped")
	eq(me.weld, SIDE.Right, what .. ": the weld at the right hand")
	eq(me.pose, true, what .. ": the pose on")
	eq(me.poseSide, SIDE.Right, what .. ": the right pose playing")
end

-- two glasses carried, the beer's Tool out (each picked by hand, the soju's put away by the second pick)
local function twoGlasses(w, me)
	local soju = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 1 })
	eq(w.api.handPick(me, KEY, soju.Name), true)
	local a = carried(w, me)
	w.clock += 1
	local beer = w.entry("SojuGlass", "Glass", { FoodItem = "Beer", Fill = 1 })
	eq(w.api.handPick(me, KEY, beer.Name), true)
	local b = carried(w, me)
	assert(a ~= nil and b ~= nil and a ~= b, "two carried glasses")
	return a, b
end

-- one Tool replacing another (Remotes.Tools Equip: Humanoid:EquipTool): the old Tool's Unequipped and the new one's
-- Equipped, in either order
local function switch(w, me, from, to, newFirst: boolean)
	local tools = toolsOf(w)
	me.equipped = to.tool -- the stand-in world's equip: the new Tool out on the character
	if newFirst then
		tools.equip(me, to.tool)
		tools.unequip(me, from.tool)
	else
		tools.unequip(me, from.tool)
		tools.equip(me, to.tool)
	end
end

test("switching one Tool to another, either event order, keeps the pose on and the copy gripped for it", function()
	for _, newFirst in { true, false } do
		local w = newWorld()
		local me = player("a")
		local a, b = twoGlasses(w, me)
		local order = if newFirst then "new first" else "old first"
		holding(w, me, b, "the second pick (" .. order .. ")")
		switch(w, me, b, a, newFirst)
		holding(w, me, a, "switched to the first (" .. order .. ")")
		switch(w, me, a, b, newFirst)
		holding(w, me, b, "and back (" .. order .. ")")
		toolsOf(w).unequip(me, b.tool)
		eq(carried(w, me), nil, "none out")
		eq(me.pose, false, "unequipped: the pose off")
		eq(me.poseSide, nil, "no pose playing")
		eq(me.weld, nil, "no weld")
	end
end)

test("a hand pickup with a Tool out, its Tools' events after in either order, keeps the pose on", function()
	for _, newFirst in { true, false } do
		local w = newWorld()
		local me = player("a")
		local a, b = twoGlasses(w, me)
		local tools = toolsOf(w)
		-- the put away soju's Unequipped and the new beer Tool's Equipped reach the server after the pick
		if newFirst then
			tools.equip(me, b.tool)
			tools.unequip(me, a.tool)
		else
			tools.unequip(me, a.tool)
			tools.equip(me, b.tool)
		end
		holding(w, me, b, "the beer picked (" .. (if newFirst then "new first" else "old first") .. ")")
		switch(w, me, b, a, newFirst)
		holding(w, me, a, "switched back to the soju")
		tools.unequip(me, a.tool)
		eq(me.pose, false, "unequipped: the pose off")
		eq(me.weld, nil, "no weld")
	end
end)

test("Eat and Feed are no hand rows (answers 7, 8): Remotes.Hand refuses them", function()
	eq(Eat.HAND[Hand.ACT.Eat], nil)
	eq(Eat.HAND[Hand.ACT.Feed], nil)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_acts: " .. table.concat(failed, "; "))
end
