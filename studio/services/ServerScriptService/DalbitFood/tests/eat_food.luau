-- Offline tests for the hand's food acts (brief 31 B3): EatFood's eat, feed, the bites, dip, wrap, spoon, stand, the scrap dish
-- and the jobs, through Eat.core on a stand-in world of plain tables, and the toast's pause (Toast.new), with two diners
-- where the act is shared (feed, the toast). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/eat_food.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local Eat = require("../Eat")
local EatFood = require("../EatFood")
local Toast = require("../Toast")
local Interact = require("../../../ReplicatedStorage/DalbitFood/Interact")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")
local Stew = require("../../../ReplicatedStorage/DalbitFood/Stew")
local Rules = require("../../../ReplicatedStorage/DalbitFood/FoodActRules")
local GrillModel = require("../../../ReplicatedStorage/DalbitFood/Grill")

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

local I, R, ACT = Hand.ITEM, Hand.REASON, Hand.ACT
local LEAF = "Leaf"
local CFG = {
	Reach = 10,
	ToastRange = 10,
	Piece = "Piece",
	Gaps = { pick = 0.5, bite = 1, sip = 1, pour = 1, toast = 5, drop = 0.5 },
	Sips = { Default = 3 },
	PourShots = 7,
	Levels = { "full", "half", "little", "empty" },
	ChaserWindow = 5,
	-- the drinks' values EatDrinks needs to start (Kit.Food.Pour; tests/drinks.luau drives them)
	Pour = {
		FillTime = { Default = 1 },
		SpillAfter = 0.5,
		Tick = 0.1,
		GlassShots = { Default = 1 },
		BottleShots = { Default = 7 },
		SwigShots = 1,
		WaterBottle = "WaterBottle",
		WaterItem = "Water",
		DouseShots = 1,
		StewShots = 1,
		SomaekFrom = { Soju = true },
		SomaekInto = "Beer",
		SomaekItem = "Somaek",
		WarnGap = 30,
	},
}
local KIT = {
	Food = {
		Eat = {
			Piece = "Piece",
			Bites = { Default = 2, Wrap = 3, Rice = 5 },
			Portions = { Dish = { Banchan = 6, Plate = 6, Stew = 8 }, LeftAttribute = "DishLeft" },
		},
		Hand = { Gaps = { Pick = 0.25, Eat = 1, Feed = 1, Dip = 0.4, Wrap = 0.5, Return = 0.25 } },
		Stew = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 },
		Table = { PiecesAttribute = "Pieces" },
		-- a strip's bite-sized pieces, for a grill piece's bites (Grill.portions)
		Grill = { Strip = { Pieces = 4 } },
	},
}
local SHARED = {
	Hand = Hand,
	Spots = Spots,
	Stew = Stew,
	FoodActRules = Rules,
	FoodModels = { NAME = { Leaf = LEAF } },
	Grill = GrillModel,
}

-- ---------------------------------------------------------------- the stand-in world
-- a diner: { name, player, seat (its table's key), pos }; an entry: { name, attrs, key, pos, holder, Parent }
local function newWorld(withBus: boolean?)
	local w = { clock = 100, items = {}, spots = {}, posted = {}, warnings = {}, acts = {}, nextId = 0 }
	local world = {}
	w.world = world
	function world.spawn(fn, ...)
		fn(...)
	end
	function world.now()
		return w.clock
	end
	function world.alive(c)
		return c.alive ~= false
	end
	function world.isPlayer(c)
		return c.player == true
	end
	function world.seatKey(c)
		return c.seat
	end
	function world.holderOf(m)
		return m.holder
	end
	function world.tableOf(m)
		return if m.holder then m.holder.seat else m.key
	end
	function world.kindOf(m)
		if m.attrs.PieceId ~= nil then
			return if m.attrs.Frozen then "Piece" else nil
		end
		return m.attrs.FoodKind
	end
	function world.distance(c, m)
		return math.abs(c.pos - (if m.holder then m.holder.pos else m.pos))
	end
	function world.level(m)
		return m.attrs.Level
	end
	function world.setLevel(m, level)
		m.attrs.Level = level
	end
	function world.fill(m)
		return m.attrs.Fill or 1
	end
	function world.setFill(m, f)
		m.attrs.Fill = f
	end
	function world.item(m)
		return m.attrs.FoodItem
	end
	function world.recipeOf(m)
		return m.attrs.Recipe
	end
	function world.hold(c, m)
		m.attrs.Held, m.holder = true, c
		return m
	end
	function world.holdFood(_c, source, utensil, kind)
		w.utensil, w.heldAs = utensil, kind -- what the held model is told: the Hand.ITEM it builds at the tips
		return { chopsticks = true, attrs = {}, source = source }
	end
	function world.release(c, rec)
		c.scale = nil
		local m = rec.model
		if m.chopsticks then
			m.destroyed = true
			return
		end
		m.attrs.Held, m.holder = nil, nil
	end
	function world.consume(m)
		m.Parent = nil
	end
	function world.setHeld(c, item, kind)
		c.HeldItem, c.HeldKind = item, kind
	end
	-- every SipAt is one MEAL bite (FoodMeals counts its changes)
	function world.setSipAt(c, t)
		c.SipAt = t
		c.mealBites = (c.mealBites or 0) + 1
	end
	-- the bites (EatHeldModel's in the game): BitesLeft, the held food's scale, a held dish's copy level
	function world.setBitesLeft(c, left)
		c.BitesLeft = left
	end
	function world.trimHeld(c, scale, left)
		c.scale, c.trimLeft = scale, left
		return true
	end
	function world.heldLevel(m, level)
		m.heldLevel = level
	end
	function world.keepBites(m, left)
		m.attrs[Hand.ATTR.EntryBitesLeft] = left
	end
	function world.keptBites(m)
		return m.attrs[Hand.ATTR.EntryBitesLeft]
	end
	function world.play() end
	function world.seats()
		return {}
	end
	function world.occupant()
		return nil
	end
	function world.glassFor()
		return nil
	end
	function world.bottleFor()
		return nil
	end
	function world.near()
		return {}
	end
	function world.seatInfo()
		return nil, nil
	end
	-- the hand's
	function world.apart(a, b)
		return math.abs(a.pos - b.pos)
	end
	function world.atTable(c, key)
		return c.seat == key
	end
	function world.spot(key, id)
		local t = w.spots[key]
		return if t then t[id] else nil
	end
	function world.spotOf(m)
		return m.attrs.Spot
	end
	function world.entriesOf(key)
		local out = {}
		for _, m in w.items do
			if m.key == key and m.Parent then
				table.insert(out, m)
			end
		end
		return out
	end
	function world.idOf(m)
		return m.name
	end
	function world.hide(m, hidden)
		m.attrs.Held = if hidden then true else nil
	end
	function world.hidden(m)
		return m.attrs.Held == true
	end
	function world.attrs(m)
		return table.clone(m.attrs)
	end
	function world.setAttrs(m, attrs)
		for k, v in attrs do
			m.attrs[k] = v
		end
	end
	function world.setDipped(c, on)
		c.Dipped = if on then true else nil
	end
	function world.setWrap(c, s)
		c.Wrap = s
	end

	local bus = if withBus
		then {
			postJob = function(kind, key, spotId)
				table.insert(w.posted, { kind = kind, key = key, spot = spotId })
				return "job" .. #w.posted
			end,
		}
		else nil
	local deps = EatFood.deps(
		function(name)
			return SHARED[name]
		end,
		KIT,
		bus,
		function(msg)
			table.insert(w.warnings, msg)
		end
	)
	w.api = Eat.core(world, CFG, Interact, Toast.new({} :: any), { food = deps })
	w.infos = {}
	w.api.onAct(function(c, act, item, info)
		table.insert(w.acts, { c, act, item })
		table.insert(w.infos, info)
	end)
	-- CarriedItems.depth's stand-in: a piece's grade from its StubGrade attribute
	world.depth = {
		grade = function(m)
			return m.attrs.StubGrade
		end,
	}

	function w.item(recipe, kind, key, pos, attrs)
		w.nextId += 1
		local m = { name = tostring(w.nextId), attrs = attrs or {}, key = key, pos = pos or 0, Parent = true }
		m.attrs.Recipe, m.attrs.FoodKind = recipe, kind
		table.insert(w.items, m)
		return m
	end
	function w.piece(key, spot, item)
		return w.item("Piece", nil, key, 1, { PieceId = 1, Frozen = true, Spot = spot, FoodItem = item })
	end
	function w.spot(key, id, kind, capacity)
		w.spots[key] = w.spots[key] or {}
		w.spots[key][id] =
			{ id = id, kind = kind, centre = { x = 0, z = 0 }, size = { x = 1, z = 1 }, capacity = capacity or 6 }
	end
	function w.diner(name, player, key, pos)
		return { name = name, player = player, seat = key, pos = pos or 0 }
	end
	function w.advance(seconds)
		w.clock += seconds
	end
	function w.lastAct()
		local a = w.acts[#w.acts]
		return if a then a[2] else nil
	end
	-- bites (act: eat by default) a second apart until the diner's hand is empty; the bites it took
	function w.eatUp(c, act)
		local n = 0
		while c.HeldKind ~= nil do
			n += 1
			assert(n <= 10, "the hand never empties")
			eq((act or w.api.eat)(c), true, "bite " .. n)
			w.advance(1)
		end
		return n
	end
	return w
end

local BITES = KIT.Food.Eat.Bites
local function bitesOf(kind: string): number
	return Rules.bitesFor(kind, BITES)
end

-- ---------------------------------------------------------------- eat
test("eat: a banchan morsel is several bites; the dish loses one of its 6 portions a morsel", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Level = "full", FoodItem = "KIMCHI" })
	local total = bitesOf(I.Morsel)
	for n = 1, 6 do
		eq(w.api.pick(me, dish), true, "pick " .. n)
		eq(me.BitesLeft, total, "the morsel's bites as it is picked")
		eq(w.api.eat(me), true, "eat " .. n)
		eq(me.SipAt, w.clock)
		eq(w.lastAct(), ACT.Eat)
		eq(me.HeldKind, "Food", "a bite left on the chopsticks")
		eq(me.BitesLeft, total - 1)
		eq(me.scale, (total - 1) / total, "the morsel shows the bite")
		eq(me.trimLeft, total - 1, "the held model is told the bites left (a meshed one shows that bite stage)")
		w.advance(1)
		eq(w.eatUp(me), total - 1)
		eq(me.BitesLeft, nil, "cleared with the hand")
	end
	eq(me.mealBites, 6 * total, "every bite is one MEAL bite")
	eq(dish.attrs.Level, "empty", "six morsels empty it")
	eq(dish.Parent, true, "the empty stays for the next visit")
end)

test("eat: a bite's act carries its info: the first bite's grade and sauce, a later bite not first", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local piece = w.piece("T1", nil, "SAMGYEOPSAL")
	piece.attrs.StubGrade = "Perfect"
	piece.attrs.Sauce, piece.attrs.WrapPerfect = "Gireum", true
	eq(w.api.pick(me, piece), true)
	eq(w.api.eat(me), true)
	local first = w.infos[1]
	eq(first.first, true, "the item's first bite")
	eq(first.kind, I.Piece, "the kind eaten")
	eq(first.grade, "Perfect", "the source's grade")
	eq(first.sauce, "Gireum")
	eq(first.perfect, true)
	eq(first.contents, nil, "no WrapOf on a piece")
	w.advance(1)
	eq(w.api.eat(me), true)
	eq(w.infos[2].first, false, "a later bite")
	eq(w.infos[2].grade, "Perfect", "every bite carries the grade")
	w.eatUp(me)
	eq(w.infos[#w.infos].first, false, "the last bite is read before the source goes")
	eq(w.infos[#w.infos].sauce, "Gireum")
end)

test("eat: a piece put away after one bite and resumed is not first on its next bite", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local piece = w.piece("T1", nil, "SAMGYEOPSAL")
	eq(w.api.pick(me, piece), true)
	eq(w.api.eat(me), true)
	eq(w.infos[1].first, true)
	w.advance(1)
	eq(w.api.drop(me), true, "put away with bites left")
	w.advance(1)
	eq(w.api.pick(me, piece), true, "resumed")
	eq(w.api.eat(me), true)
	eq(w.infos[2].first, false, "the item's first bite was the earlier one")
end)

test("eat: every morsel off a plate steps its look; the sixth empties it", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Plate", "Plate", "T1", 1, { Level = "full", FoodItem = "JAPCHAE" })
	local shown: { [string]: boolean } = {}
	for n = 1, 6 do
		eq(w.api.pick(me, dish), true, "pick " .. n)
		w.eatUp(me)
		local step = tostring(dish.attrs.Level) .. "/" .. tostring(dish.attrs.DishLeft)
		eq(shown[step], nil, "morsel " .. n .. " shows a step of its own")
		shown[step] = true
		w.advance(1)
	end
	eq(dish.attrs.Level, "empty")
	eq(dish.attrs.DishLeft, 0)
end)

test("eat: a spoonful lifted off the pot by hand takes one spoonful on its first bite", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local pot = w.item("StewPot", "Stew", "T1", 1, { Level = "full", FoodItem = "KIMCHI_JJIGAE" })
	eq(w.api.pick(me, pot), true)
	w.eatUp(me)
	eq(pot.attrs[Stew.ATTR.Level], 7, "8 less one")
end)

test("eat: a refilled dish counts its portions from full again", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Level = "full" })
	for _ = 1, 3 do
		w.api.pick(me, dish)
		w.eatUp(me)
	end
	eq(dish.attrs.Level, "half")
	dish.attrs.Level = "full"
	w.api.pick(me, dish)
	w.eatUp(me)
	eq(dish.attrs.Level, "full", "one of six from full")
end)

test("eat: a taken piece goes in its bites and is gone; a drink is a sip's; nothing held is Gone", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local piece = w.piece("T1", nil, "SAMGYEOPSAL")
	eq(w.api.pick(me, piece), true)
	eq(w.api.eat(me), true)
	eq(piece.Parent, true, "a bite left")
	w.advance(1)
	eq(w.eatUp(me), bitesOf(I.Piece) - 1)
	eq(piece.Parent, nil, "eaten")
	eq(me.HeldKind, nil)
	eq(me.mealBites, bitesOf(I.Piece))
	eq(select(2, w.api.eat(me)), R.Gone)
	local glass = w.item("SojuGlass", "Glass", "T1", 1)
	eq(w.api.pick(me, glass), true)
	local ok, why = w.api.eat(me)
	eq(ok, false)
	eq(why, Rules.WHY.Drink)
	eq(me.HeldKind, "Glass", "the glass stays in hand")
end)

test("eatHeld (the Hand remote's Eat): a held glass is a sip, held food a bite", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local glass = w.item("SojuGlass", "Glass", "T1", 1, { Fill = 1 })
	eq(w.api.pick(me, glass), true)
	eq(w.api.eatHeld(me), true, "the glass is sipped")
	eq(me.HeldKind, "Glass", "the glass stays in hand")
	eq(w.api.drop(me), true)
	w.advance(1)
	local piece = w.piece("T1", nil, "SAMGYEOPSAL")
	eq(w.api.pick(me, piece), true)
	eq(w.eatUp(me, w.api.eatHeld), bitesOf(I.Piece), "a bite an Eat")
	eq(piece.Parent, nil, "eaten")
end)

test("bite (the Act remote's): the same bites as eat, the dish's portion once", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Plate", "Plate", "T1", 1, { Level = "full", FoodItem = "JAPCHAE" })
	eq(w.api.pick(me, dish), true)
	eq(w.eatUp(me, w.api.bite), bitesOf(I.Morsel))
	eq(w.lastAct(), "bite")
	eq(me.mealBites, bitesOf(I.Morsel))
	eq(dish.attrs.Level, "full", "one of six portions")
	eq(w.api.pick(me, dish), true)
	w.eatUp(me, w.api.bite)
	eq(dish.attrs.Level, "half", "two of six")
end)

test("eat: a second bite inside the gap is refused", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Level = "full" })
	w.api.pick(me, dish)
	eq(w.api.eat(me), true)
	w.advance(0.6)
	eq(select(2, w.api.eat(me)), R.Rate)
	eq(me.BitesLeft, bitesOf(I.Morsel) - 1, "the refused bite takes none")
end)

-- ---------------------------------------------------------------- feed (two diners)
test("feed: A's piece goes into B's mouth at the same table; B's hand is untouched", function()
	local w = newWorld()
	local a = w.diner("a", true, "T1", 0)
	local b = w.diner("b", true, "T1", 6)
	local glass = w.item("SojuGlass", "Glass", "T1", 6)
	w.api.pick(b, glass)
	local piece = w.piece("T1", nil, "GALBI")
	w.api.pick(a, piece)
	eq(w.api.feed(a, b), true)
	eq(piece.Parent, true, "a bite left in A's hand")
	eq(a.BitesLeft, bitesOf(I.Piece) - 1, "the bite is off A's held piece")
	eq(a.scale, (bitesOf(I.Piece) - 1) / bitesOf(I.Piece))
	eq(a.trimLeft, bitesOf(I.Piece) - 1, "the held piece is told its bites left")
	eq(b.BitesLeft, nil, "B holds a glass")
	w.advance(1)
	eq(
		w.eatUp(a, function(c)
			return w.api.feed(c, b)
		end),
		bitesOf(I.Piece) - 1
	)
	eq(piece.Parent, nil, "B ate it")
	eq(b.SipAt, w.clock - 1, "B's last bite")
	eq(b.mealBites, bitesOf(I.Piece), "every bite fed is one of B's MEAL bites")
	eq(a.SipAt, nil, "A did not eat")
	eq(a.HeldKind, nil, "A's chopsticks are empty")
	eq(b.HeldKind, "Glass", "B still holds the glass")
	eq(w.lastAct(), ACT.Feed)
end)

test("feed: not yourself; another table only within reach (an Open table's neighbour)", function()
	local w = newWorld()
	local a = w.diner("a", true, "T1", 0)
	w.api.pick(a, w.piece("T1", nil, "GALBI"))
	eq(select(2, w.api.feed(a, a)), R.Spot)
	local far = w.diner("far", true, "T2", 30)
	eq(select(2, w.api.feed(a, far)), R.Reach)
	local near = w.diner("near", false, nil, 4)
	eq(w.api.feed(a, near), true, "an NPC standing within reach")
	eq(near.SipAt, w.clock)
end)

-- ---------------------------------------------------------------- dip
test("dip: a held piece on a Dip spot is Dipped until it is eaten", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	w.spot("T1", "D1", Spots.KIND.Dip)
	w.spot("T1", "P1", Spots.KIND.Plate)
	w.api.pick(me, w.piece("T1", nil, "GALBI"))
	eq(select(2, w.api.dip(me, "T1", "P1")), R.Spot, "a plate is not a dip")
	eq(select(2, w.api.dip(me, "T1", "nope")), R.Spot, "no such spot")
	eq(w.api.dip(me, "T1", "D1"), true)
	eq(me.Dipped, true)
	eq(w.lastAct(), ACT.Dip)
	eq(w.api.eat(me), true)
	eq(me.Dipped, true, "still dipped with a bite left")
	w.advance(1)
	w.eatUp(me)
	eq(me.Dipped, nil, "eaten")
end)

test("dip: a morsel is not dipped; another table's dish is out of reach", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	w.spot("T1", "D1", Spots.KIND.Dip)
	w.spot("T2", "D1", Spots.KIND.Dip)
	w.api.pick(me, w.item("Banchan", "Banchan", "T1", 1, { Level = "full" }))
	eq(select(2, w.api.dip(me, "T1", "D1")), R.Spot)
	w.api.drop(me)
	w.advance(1)
	w.api.pick(me, w.piece("T1", nil, "GALBI"))
	eq(select(2, w.api.dip(me, "T2", "D1")), R.Reach)
end)

-- ---------------------------------------------------------------- wrap
local function wrapTable(w)
	w.spot("T1", "P1", Spots.KIND.Plate)
	w.spot("T1", "P2", Spots.KIND.Plate)
	local leaf = w.item(LEAF, nil, "T1", 1, { Spot = "P1" })
	local p1 = w.piece("T1", "P1", "SAMGYEOPSAL")
	local p2 = w.piece("T1", "P1", "GALBI")
	local other = w.piece("T1", "P2", "CHADOL")
	return leaf, p1, p2, other
end

test("wrap: the leaf and what is on its plate fold into a held wrap, eaten in its bites", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf, p1, p2, other = wrapTable(w)
	eq(w.api.wrap(me, leaf), true)
	eq(me.HeldKind, I.Wrap)
	eq(w.heldAs, I.Wrap, "told it is a wrap: the folded leaf is at the tips")
	eq(me.Wrap, Rules.joinWrap({ "SAMGYEOPSAL", "GALBI" }))
	eq(leaf.attrs.Held, true, "the leaf is in the wrap")
	eq(p1.attrs.Held, true)
	eq(other.attrs.Held, nil, "another plate's piece stays")
	eq(w.lastAct(), ACT.Wrap)
	eq(me.BitesLeft, bitesOf(I.Wrap))
	w.spot("T1", "D1", Spots.KIND.Dip)
	eq(w.api.dip(me, "T1", "D1"), true, "a wrap dips")
	for n = 1, bitesOf(I.Wrap) - 1 do
		w.advance(1)
		eq(w.api.eat(me), true, "bite " .. n)
		eq(me.BitesLeft, bitesOf(I.Wrap) - n)
		eq(me.scale, (bitesOf(I.Wrap) - n) / bitesOf(I.Wrap), "the wrap shrinks a step")
		eq(leaf.Parent, true, "the wrap is still in hand")
		eq(p1.attrs.Held, true, "its contents with it")
	end
	w.advance(1)
	eq(w.api.eat(me), true, "the last bite")
	eq(me.mealBites, bitesOf(I.Wrap))
	eq(leaf.Parent, nil)
	eq(p1.Parent, nil)
	eq(p2.Parent, nil)
	eq(other.Parent, true)
	eq(me.HeldKind, nil)
	eq(me.Wrap, nil)
	eq(me.Dipped, nil)
end)

test("wrap: mixed plate takes a side and morsel alongside pieces but leaves the dish and folded wrap", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf = wrapTable(w)
	local function portion(kind, item)
		return w.item(kind, "Morsel", "T1", 1, { Spot = "P1", [Hand.ENTRY.Item] = kind, FoodItem = item })
	end
	local side = portion(I.Side, "Garlic")
	local morsel = portion(I.Morsel, "Spinach")
	local folded = portion(I.Wrap, "Wrap")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Spot = "P1", [Hand.ENTRY.Item] = I.Morsel })
	eq(w.api.wrap(me, leaf), true)
	eq(me.Wrap, Rules.joinWrap({ "SAMGYEOPSAL", "GALBI", "Garlic", "Spinach" }))
	eq(side.attrs.Held, true)
	eq(morsel.attrs.Held, true)
	eq(folded.attrs.Held, nil)
	eq(dish.attrs.Held, nil)
end)

test("wrap: put back unshown, its leaf and contents show on the plate again", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf, p1 = wrapTable(w)
	eq(w.api.wrap(me, leaf), true)
	w.advance(1)
	eq(w.api.drop(me), true)
	eq(leaf.attrs.Held, nil)
	eq(p1.attrs.Held, nil)
	eq(p1.Parent, true)
	eq(me.Wrap, nil)
end)

test("wrap: hidden contents are taken: a second leaf on the plate wraps nothing", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf = wrapTable(w)
	local second = w.item(LEAF, nil, "T1", 1, { Spot = "P1" })
	eq(w.api.wrap(me, leaf), true)
	local guest = w.diner("guest", true, "T1")
	eq(select(2, w.api.wrap(guest, second)), R.Spot)
	eq(select(2, w.api.wrap(guest, leaf)), R.Missed, "the wrapped leaf")
end)

test("wrap: forgotten (death, leaving), its leaf and contents show again on restore", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf, p1 = wrapTable(w)
	eq(w.api.wrap(me, leaf), true)
	w.api.forget(me)
	w.api.restore(me)
	eq(leaf.attrs.Held, nil)
	eq(p1.attrs.Held, nil)
end)

test("wrap: a full hand, a bare leaf, a leaf off a plate or at another table are refused", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf = wrapTable(w)
	w.api.pick(me, w.item("Banchan", "Banchan", "T1", 1, { Level = "full" }))
	eq(select(2, w.api.wrap(me, leaf)), R.Busy)
	w.api.drop(me)
	w.spot("T1", "P3", Spots.KIND.Plate)
	local bare = w.item(LEAF, nil, "T1", 1, { Spot = "P3" })
	eq(select(2, w.api.wrap(me, bare)), R.Spot, "nothing on it")
	w.spot("T1", "L1", Spots.KIND.Lettuce)
	local basket = w.item(LEAF, nil, "T1", 1, { Spot = "L1" })
	eq(select(2, w.api.wrap(me, basket)), R.Spot, "in the basket")
	local guest = w.diner("guest", true, "T2")
	eq(select(2, w.api.wrap(guest, leaf)), R.Reach)
end)

-- ---------------------------------------------------------------- standing
test("stand: held food goes back; a held drink stays in the hand", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Level = "full" })
	w.api.pick(me, dish)
	eq(w.api.stand(me), true)
	eq(me.HeldKind, nil)
	eq(w.lastAct(), ACT.Return)
	eq(dish.attrs.Level, "full", "nothing eaten")
	w.advance(1)
	local glass = w.item("SojuGlass", "Glass", "T1", 1)
	w.api.pick(me, glass)
	eq(w.api.stand(me), true)
	eq(me.HeldKind, "Glass", "the drink stays")
end)

test("stand: a wrap goes back unwrapped", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf, p1 = wrapTable(w)
	w.api.wrap(me, leaf)
	eq(w.api.stand(me), true)
	eq(me.HeldKind, nil)
	eq(leaf.attrs.Held, nil)
	eq(p1.attrs.Held, nil)
end)

-- ---------------------------------------------------------------- the stew
test("spoon: a spoonful off the pot on the chopsticks, in its bites; the pot shows its level", function()
	local w = newWorld(true)
	local me = w.diner("me", true, "T1")
	local pot = w.item("StewPot", "Stew", "T1", 1, { Level = "full", FoodItem = "KIMCHI_JJIGAE" })
	eq(w.api.spoon(me, pot), true)
	eq(me.HeldKind, I.Spoonful)
	eq(w.utensil, Hand.UTENSIL.Chopsticks, "chopsticks do it all")
	eq(w.heldAs, I.Spoonful, "told it is a spoonful: the item at the tips is the pot's morsel")
	eq(pot.attrs[Stew.ATTR.Level], 7, "8 less one")
	eq(w.lastAct(), ACT.Pick)
	eq(select(2, w.api.spoon(me, pot)), R.Busy)
	eq(me.BitesLeft, bitesOf(I.Spoonful))
	eq(w.eatUp(me), bitesOf(I.Spoonful))
	eq(pot.attrs[Stew.ATTR.Level], 7, "one spoonful however many bites")
	eq(me.HeldKind, nil)
	eq(pot.Parent, true, "the pot stays")
end)

test("spoon: the last spoonful scorches the pot and posts ClearPot once; JobDone takes it", function()
	local w = newWorld(true)
	local me = w.diner("me", true, "T1")
	local pot = w.item("StewPot", "Stew", "T1", 1, { Level = "full", Spot = "B1" })
	for n = 1, 8 do
		eq(w.api.spoon(me, pot), true, "spoon " .. n)
		w.eatUp(me)
	end
	eq(pot.attrs.Level, "empty")
	eq(#w.posted, 1)
	eq(w.posted[1].kind, Rules.JOB.ClearPot)
	eq(w.posted[1].spot, "B1")
	eq(select(2, w.api.spoon(me, pot)), R.Gone, "scorched")
	eq(w.api.stewStep(pot), false, "posted already")
	eq(#w.posted, 1)
	eq(w.api.jobDone({ kind = Rules.JOB.ClearPot, key = "T1", spot = "B1" }), 1)
	eq(pot.Parent, nil)
end)

test("stewStep: a pot left on its burner boils dry and posts ClearPot", function()
	local w = newWorld(true)
	local pot = w.item("StewPot", "Stew", "T1", 1, Stew.encode(Stew.new(100, KIT.Food.Stew)))
	pot.attrs.FoodKind = "Stew"
	eq(w.api.stewStep(pot), false, "simmering")
	w.advance(8 * 60)
	eq(w.api.stewStep(pot), true)
	eq(w.posted[1].kind, Rules.JOB.ClearPot)
end)

-- ---------------------------------------------------------------- the scrap dish
test("scrapped: a full scrap dish posts EmptyScrap; JobDone empties it", function()
	local w = newWorld(true)
	w.spot("T1", "S1", Spots.KIND.Scrap, 3)
	w.piece("T1", "S1", "BURNT")
	w.piece("T1", "S1", "BURNT")
	eq(w.api.scrapped("T1", "S1"), false, "2 of 3")
	local plate = w.piece("T1", "P1", "GALBI")
	w.piece("T1", "S1", "BURNT")
	eq(w.api.scrapped("T1", "S1"), true, "full")
	eq(w.posted[1].kind, Rules.JOB.EmptyScrap)
	eq(w.posted[1].spot, "S1")
	eq(w.api.jobDone({ kind = Rules.JOB.EmptyScrap, key = "T1", spot = "S1" }), 3)
	eq(plate.Parent, true, "a plate's piece stays")
	eq(w.api.jobDone({} :: any), 0, "a job with nothing")
end)

test("scrapped: with no FoodBus.postJob it warns once per table and posts nothing", function()
	local w = newWorld(false)
	w.spot("T1", "S1", Spots.KIND.Scrap, 1)
	w.piece("T1", "S1", "BURNT")
	eq(w.api.scrapped("T1", "S1"), false)
	eq(w.api.scrapped("T1", "S1"), false)
	eq(#w.warnings, 1)
	w.spot("T1", "P1", Spots.KIND.Plate)
	eq(w.api.scrapped("T1", "P1"), false, "not a scrap dish")
	eq(#w.warnings, 2)
end)

-- ---------------------------------------------------------------- the toast (two diners)
test("toast: everyone raises what they hold; each player's hand pauses until settle after the cue", function()
	local fired, paused, done = {}, {}, {}
	local timers = {}
	local clock = 10
	local players = {}
	local runner = Toast.new({
		now = function()
			return clock
		end,
		after = function(s, fn)
			table.insert(timers, { at = clock + s, fn = fn })
		end,
		fire = function(cue, _, members)
			table.insert(fired, { cue = cue, members = members })
		end,
		centre = function()
			return "centre"
		end,
		isPlayer = function(m)
			return players[m] == true
		end,
		play = function() end,
		done = function(key, members)
			table.insert(done, { key = key, n = #members })
		end,
	})
	runner.defaults = {
		lead = 1.5,
		settle = 3,
		pause = function(m, untilAt)
			paused[m] = untilAt
		end,
	}
	local withGlass, withPiece, npc = { name = "glass" }, { name = "piece" }, { name = "npc" }
	players[withGlass], players[withPiece] = true, true
	local h = runner.start(withGlass, { withGlass, withPiece, npc }, { key = "T1" })
	eq(h ~= nil, true)
	eq(#fired[1].members, 3, "an empty-handed or food-holding diner raises too")
	eq(paused[withGlass], 10 + 1.5 + 3)
	eq(paused[withPiece], 10 + 1.5 + 3)
	eq(paused[npc], nil, "an NPC has no IK hand")
	eq(runner.busy(withPiece), true)
	clock += 1.5
	timers[1].fn()
	eq(done[1].n, 3)
	eq(done[1].key, "T1")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eat_food: " .. #failed .. " failed")
end
