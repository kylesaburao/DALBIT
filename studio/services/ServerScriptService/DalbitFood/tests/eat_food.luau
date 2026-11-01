-- Offline tests for the hand's food acts (brief 31 B3): EatFood's eat, feed, dip, wrap, spoon, stand, the scrap dish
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
	Piece = "Piece",
	Gaps = { pick = 0.5, bite = 1, sip = 1, pour = 1, toast = 5, drop = 0.5 },
	Bites = { Plate = 3, Stew = 3, Banchan = 2, Piece = 2 },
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
			Portions = { Bites = { Piece = 1, Wrap = 1, Spoonful = 1, Rice = 5 }, Dish = { Banchan = 6, Plate = 6 } },
		},
		Hand = { Gaps = { Pick = 0.25, Eat = 1, Feed = 1, Dip = 0.4, Wrap = 0.5, Return = 0.25 } },
		Stew = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 },
	},
}
local SHARED =
	{ Hand = Hand, Spots = Spots, Stew = Stew, FoodActRules = Rules, FoodModels = { NAME = { Leaf = LEAF } } }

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
	function world.holdFood(c, source)
		return { chopsticks = true, attrs = {}, source = source }
	end
	function world.release(_, rec)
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
	function world.setSipAt(c, t)
		c.SipAt = t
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
	w.api.onAct(function(c, act, item)
		table.insert(w.acts, { c, act, item })
	end)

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
	return w
end

-- ---------------------------------------------------------------- eat
test("eat: a banchan morsel is one bite; the dish loses one of its 6 portions", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Level = "full", FoodItem = "KIMCHI" })
	for n = 1, 6 do
		eq(w.api.pick(me, dish), true, "pick " .. n)
		eq(w.api.eat(me), true, "eat " .. n)
		eq(me.HeldKind, nil, "the chopsticks are empty after one bite")
		eq(me.SipAt, w.clock)
		eq(w.lastAct(), ACT.Eat)
		w.advance(1)
	end
	eq(dish.attrs.Level, "empty", "six morsels empty it")
	eq(dish.Parent, true, "the empty stays for the next visit")
end)

test("eat: a refilled dish counts its portions from full again", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Level = "full" })
	for _ = 1, 3 do
		w.api.pick(me, dish)
		w.api.eat(me)
		w.advance(1)
	end
	eq(dish.attrs.Level, "half")
	dish.attrs.Level = "full"
	w.api.pick(me, dish)
	w.api.eat(me)
	eq(dish.attrs.Level, "full", "one of six from full")
end)

test("eat: a taken piece is one bite and is gone; a drink is a sip's; nothing held is Gone", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local piece = w.piece("T1", nil, "SAMGYEOPSAL")
	eq(w.api.pick(me, piece), true)
	eq(w.api.eat(me), true)
	eq(piece.Parent, nil, "eaten")
	eq(me.HeldKind, nil)
	w.advance(1)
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
	eq(w.api.eatHeld(me), true)
	eq(piece.Parent, nil, "eaten")
end)

test("eat: a second bite inside the gap is refused", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local dish = w.item("Banchan", "Banchan", "T1", 1, { Level = "full" })
	w.api.pick(me, dish)
	eq(w.api.eat(me), true)
	w.advance(0.6)
	w.api.pick(me, dish)
	eq(select(2, w.api.eat(me)), R.Rate)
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
	eq(piece.Parent, nil, "B ate it")
	eq(b.SipAt, w.clock, "B's bite")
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

test("wrap: the leaf and what is on its plate fold into a held wrap, eaten as one bite", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1")
	local leaf, p1, p2, other = wrapTable(w)
	eq(w.api.wrap(me, leaf), true)
	eq(me.HeldKind, I.Wrap)
	eq(me.Wrap, Rules.joinWrap({ "SAMGYEOPSAL", "GALBI" }))
	eq(leaf.attrs.Held, true, "the leaf is in the wrap")
	eq(p1.attrs.Held, true)
	eq(other.attrs.Held, nil, "another plate's piece stays")
	eq(w.lastAct(), ACT.Wrap)
	w.spot("T1", "D1", Spots.KIND.Dip)
	eq(w.api.dip(me, "T1", "D1"), true, "a wrap dips")
	eq(w.api.eat(me), true)
	eq(leaf.Parent, nil)
	eq(p1.Parent, nil)
	eq(p2.Parent, nil)
	eq(other.Parent, true)
	eq(me.HeldKind, nil)
	eq(me.Wrap, nil)
	eq(me.Dipped, nil)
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
test("spoon: a spoonful off the pot, one bite; the pot shows its level", function()
	local w = newWorld(true)
	local me = w.diner("me", true, "T1")
	local pot = w.item("StewPot", "Stew", "T1", 1, { Level = "full", FoodItem = "KIMCHI_JJIGAE" })
	eq(w.api.spoon(me, pot), true)
	eq(me.HeldKind, I.Spoonful)
	eq(pot.attrs[Stew.ATTR.Level], 7, "8 less one")
	eq(w.lastAct(), ACT.Pick)
	eq(select(2, w.api.spoon(me, pot)), R.Busy)
	eq(w.api.eat(me), true)
	eq(me.HeldKind, nil)
	eq(pot.Parent, true, "the pot stays")
end)

test("spoon: the last spoonful scorches the pot and posts ClearPot once; JobDone takes it", function()
	local w = newWorld(true)
	local me = w.diner("me", true, "T1")
	local pot = w.item("StewPot", "Stew", "T1", 1, { Level = "full", Spot = "B1" })
	for n = 1, 8 do
		eq(w.api.spoon(me, pot), true, "spoon " .. n)
		w.api.eat(me)
		w.advance(1)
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
