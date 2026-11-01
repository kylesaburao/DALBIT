-- Offline tests for the hand's pick, place, return and cut on the server (ServerScriptService/DalbitFood/EatHand.luau,
-- through Eat.core with its hand rules), on a stand-in world of plain tables, two diners at one table included. Run
-- from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/hand_acts.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local Eat = require("../Eat")
local EatFood = require("../EatFood")
local Stew = require("../../../ReplicatedStorage/DalbitFood/Stew")
local Rules = require("../../../ReplicatedStorage/DalbitFood/FoodActRules")
local Interact = require("../../../ReplicatedStorage/DalbitFood/Interact")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local HandRules = require("../../../ReplicatedStorage/DalbitFood/HandRules")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")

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

local A, R, I, U, K = Hand.ACT, Hand.REASON, Hand.ITEM, Hand.UTENSIL, Spots.KIND
local CFG = {
	Reach = 10,
	Piece = "Piece",
	Gaps = { pick = 0.5, bite = 1, sip = 1, pour = 1, toast = 5, drop = 0.5, grill = 0.3 },
	Sips = { SojuGlass = 2, BeerGlass = 5, Default = 3 },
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
local KEY = "G1"
-- the food acts' Kit values (EatFood.deps), the tests' own
local KIT = {
	Food = {
		Eat = {
			Piece = "Piece",
			Bites = { Default = 2, Wrap = 3, Rice = 5 },
			Portions = { Dish = { Banchan = 6, Plate = 6, Side = 6 } },
		},
		Hand = { Gaps = { Pick = 0.25, Eat = 1, Feed = 1, Dip = 0.4, Wrap = 0.5, Return = 0.25 } },
		Stew = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 },
	},
}
local SHARED =
	{ Hand = Hand, Spots = Spots, Stew = Stew, FoodActRules = Rules, FoodModels = { NAME = { Leaf = "Leaf" } } }

-- the stand-in world: an entry { attrs, key, pos, holder, Name }; a spot { id, kind, capacity }; the grill a record of
-- pieces { id, cut, slots, side, done, needsCut, down } with a slot count
local function newWorld()
	local w = { clock = 0, entries = {}, spots = {}, laid = {}, pieces = {}, slots = 4, used = 0, nextId = 1 }
	local world: any = {}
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
	function world.holderOf(e)
		return e.holder
	end
	function world.tableOf(e)
		return e.key
	end
	function world.kindOf(e)
		return e.attrs.FoodKind
	end
	-- a diner with a pos (a zone key's booth) is that far from an entry along the line; any other within reach
	function world.distance(c, e)
		if c.pos ~= nil then
			return math.abs(e.pos - c.pos)
		end
		return 1
	end
	function world.level(e)
		return e.attrs.Level
	end
	function world.fill(e)
		return e.attrs.Fill or 1
	end
	function world.item(e)
		return e.attrs.FoodItem
	end
	function world.recipeOf(e)
		return e.attrs.Recipe
	end
	function world.hold(c, e)
		e.holder = c
		return e
	end
	function world.holdFood(c, source)
		return { tool = true, holder = c, source = source }
	end
	function world.release(c, rec)
		local m = rec.model
		if m == nil then
			return
		end
		if m.tool then
			m.destroyed = true
			if rec.whole and rec.source ~= nil and rec.source.holder == c then
				rec.source.holder = nil
			end
			return
		end
		m.holder = nil
	end
	function world.consume(e)
		e.gone = true
		e.holder = nil
		e.Parent = nil
	end
	function world.setHeld(c, item, kind)
		c.HeldItem, c.HeldKind = item, kind
	end
	function world.setHand(c, utensil, from)
		c.Utensil, c.HeldFrom = utensil or U.Chopsticks, from
	end
	function world.play() end
	function world.seatInfo() end
	-- the bites' (EatFood's)
	function world.setSipAt(c, t)
		c.SipAt = t
		c.mealBites = (c.mealBites or 0) + 1
	end
	function world.setLevel(e, level)
		e.attrs.Level = level
	end
	function world.setBitesLeft(c, left)
		c.BitesLeft = left
	end
	function world.trimHeld(c, scale)
		c.scale = scale
		return true
	end
	function world.heldLevel(e, level)
		e.heldLevel = level
	end
	function world.keepBites(e, left)
		e.attrs[Hand.ATTR.EntryBitesLeft] = left
	end
	function world.keptBites(e)
		return e.attrs[Hand.ATTR.EntryBitesLeft]
	end
	-- the dip's (EatFoodWorld's in the game)
	function world.spot(key, id)
		local sp = w.spots[id]
		return if sp ~= nil then { id = id, kind = sp.kind, capacity = sp.capacity } else nil
	end
	function world.atTable(c, key)
		return c.seat == key
	end
	function world.setDipped(c, on)
		c.Dipped = if on then true else nil
	end
	function world.setWrap(c, wrap)
		c.Wrap = wrap
	end
	-- the hand's
	function world.actor(c)
		return c.name
	end
	function world.isHeld(e)
		return e.holder ~= nil or e.attrs.Held == true
	end
	function world.entryOf(key, id)
		for _, e in w.entries do
			if e.key == key and e.Name == id and not e.gone then
				return e
			end
		end
		return nil
	end
	function world.liftFacts(e)
		return {
			foodKind = e.attrs.FoodKind,
			recipe = e.attrs.Recipe,
			item = e.attrs.FoodItem,
			frozenPiece = e.attrs.Frozen == true,
			kimchi = e.attrs.Kimchi == true,
		}
	end
	function world.nearestFree(e, radius)
		for _, o in w.entries do
			if
				o ~= e
				and not o.holder
				and not o.gone
				and o.attrs.Recipe == e.attrs.Recipe
				and math.abs(o.pos - e.pos) <= radius
			then
				return o
			end
		end
		return nil
	end
	function world.spotInfo(key, id)
		return w.spots[id]
	end
	function world.standing(key, id)
		local n = 0
		for _, e in w.entries do
			if e.attrs.Spot == id and not e.holder and not e.gone then
				n += 1
			end
		end
		return n
	end
	function world.landing(spot, at)
		return { spot = spot.id, at = at }
	end
	function world.holdTool(c, source, utensil)
		return { tool = true, utensil = utensil, holder = c, source = source }
	end
	-- a laid entry carried whole on the utensil: the entry is held, the pair is the model
	function world.holdCarried(c, e, utensil)
		e.holder = c
		return { tool = true, utensil = utensil, holder = c, source = e }
	end
	function world.mintPiece(c, key, piece)
		local e = w.entry("Piece", "Piece", { Frozen = true, FoodItem = piece.cut })
		e.piece = piece
		e.holder = c
		return e
	end
	function world.pieceOf(e)
		return e.piece
	end
	function world.moveEntry(e, at, spotId)
		e.attrs.Spot, e.landed = spotId, at
	end
	function world.layEntry(key, kind, source, at, spotId)
		local e = w.entry(kind, kind, { Spot = spotId, FoodItem = source.attrs.FoodItem })
		table.insert(w.laid, e)
		return e
	end
	function world.positionOf(at)
		return at
	end
	-- a diner with a pos is that far from a point on the line; any other within reach
	function world.distanceTo(c, at)
		if c.pos ~= nil then
			return if at ~= nil then math.abs(at - c.pos) else nil
		end
		return 1
	end
	function w.entry(recipe, kind, attrs, pos)
		local e = { attrs = attrs or {}, key = KEY, pos = pos or 0, Name = tostring(w.nextId), Parent = true }
		w.nextId += 1
		e.attrs.Recipe, e.attrs.FoodKind = recipe, kind
		table.insert(w.entries, e)
		return e
	end
	function w.spot(id, kind, capacity)
		w.spots[id] = { id = id, kind = kind, capacity = capacity }
	end
	-- the grill's hand acts (FoodGrillHand's shape)
	local grill = {}
	-- where a piece lies on the line (its `where`, 0 by default)
	function grill.at(_key, id)
		local p = w.pieces[id]
		return if p ~= nil then p.where or 0 else nil
	end
	function grill.facts(key, id)
		local p = w.pieces[id]
		return if p ~= nil then { side = p.side == true, needsCut = p.needsCut == true, done = p.done == true } else nil
	end
	function grill.lift(key, id)
		local p = w.pieces[id]
		w.pieces[id] = nil
		if p ~= nil then
			w.used -= p.slots
		end
		return p
	end
	function grill.room(key, slots)
		return w.used + slots <= w.slots
	end
	function grill.land(key, piece, at, flip, actor)
		if w.used + piece.slots > w.slots then
			return false, true
		end
		if flip then
			piece.down = 3 - piece.down
		end
		piece.actor, piece.at = actor, at
		w.pieces[piece.id] = piece
		w.used += piece.slots
		return true, nil
	end
	function grill.placeStrip(key, platter, at, actor)
		if w.used + 4 > w.slots then
			return false, true
		end
		w.used += 4
		w.strips = (w.strips or 0) + 1
		return true, nil
	end
	function grill.placeSide(key, dish, cls, at, actor)
		w.side = cls
		w.used += 1
		return true, nil
	end
	function grill.cut(key, id, at, actor)
		w.cutAt = at
		return w.pieces[id] ~= nil
	end
	function w.piece(id, over)
		local p = { id = id, cut = "Brisket", slots = 1, down = 1 }
		for k, v in over or {} do
			p[k] = v
		end
		w.pieces[id] = p
		w.used += p.slots
		return p
	end
	local food = EatFood.deps(function(name)
		return SHARED[name]
	end, KIT, nil, function() end)
	w.api = Eat.core(world, CFG, Interact, {
		start = function() end,
		busy = function()
			return false
		end,
	}, {
		food = food,
		hand = {
			Hand = Hand,
			HandRules = HandRules,
			Spots = Spots,
			cfg = {
				lift = {
					Piece = "Piece",
					SpoonItems = {},
					Kind = {
						Glass = "Glass",
						Bottle = "Bottle",
						Meat = "Meat",
						Banchan = "Banchan",
						Stew = "Stew",
						Plate = "Plate",
						Side = "Side",
						Rice = "Rice",
						Morsel = "Morsel",
					},
					Recipe = {
						ToolRest = "ToolRest",
						Basket = "Basket",
						LettuceLeaf = "Leaf",
						WaterBottle = "WaterBottle",
					},
				},
				snap = 0.6,
				sideClass = { GarlicDish = "Garlic", Banchan = "Kimchi" },
			},
			grill = function()
				return grill
			end,
		},
	})
	return w
end

local function diner(name)
	return { name = name, player = true, seat = KEY }
end

local BITES = KIT.Food.Eat.Bites
-- eats a second apart until the hand is empty; the bites it took
local function eatUp(w, c)
	local n = 0
	while c.HeldKind ~= nil do
		n += 1
		assert(n <= 10, "the hand never empties")
		eq(w.api.eatHeld(c), true, "bite " .. n)
		w.clock += 1
	end
	return n
end

test("pick a glass whole and place it on a free drink spot; the spot then counts it", function()
	local w = newWorld()
	local me = diner("a")
	local glass = w.entry("SojuGlass", "Glass")
	w.spot("Drink_1", K.Drink, 1)
	eq(w.api.handPick(me, KEY, glass.Name), true)
	eq(me.HeldKind, I.Glass)
	eq(me.Utensil, U.None, "held by the glass itself")
	eq(me.HeldFrom, Hand.ref(KEY, glass.Name))
	eq(w.api.handPlace(me, KEY, "Drink_1"), true)
	eq(glass.attrs.Spot, "Drink_1")
	eq(me.HeldKind, nil)
	eq(me.Utensil, U.Chopsticks, "back to the resting chopsticks")
	local other = w.entry("BeerGlass", "Glass")
	eq(w.api.handPick(me, KEY, other.Name), true)
	local ok, why = w.api.handPlace(me, KEY, "Drink_1")
	eq(ok, false)
	eq(why, R.Spot, "a full spot is the soft tick")
end)

test("a zone key (Eclipse_1): a drink at another booth is out of reach; one at your own booth lifts", function()
	local w = newWorld()
	local zone = "Eclipse_1"
	local me = diner("a")
	me.seat, me.pos = zone, 0
	local theirs = w.entry("SojuGlass", "Glass", nil, CFG.Reach + 5)
	local mine = w.entry("SojuGlass", "Glass", nil, CFG.Reach / 2)
	theirs.key, mine.key = zone, zone
	local ok, why = w.api.handPick(me, zone, theirs.Name)
	eq(ok, false, "another booth's drink")
	eq(why, R.Reach, "out of reach")
	eq(theirs.holder, nil, "it stays there")
	eq(w.api.handPick(me, zone, mine.Name), true, "your own booth's drink")
	eq(me.HeldKind, I.Glass)
end)

test("a grill table's diner reaches across the table: a pick at the far side lifts", function()
	local w = newWorld()
	local me = diner("a")
	me.pos = 0
	local glass = w.entry("SojuGlass", "Glass", nil, CFG.Reach)
	eq(w.api.handPick(me, KEY, glass.Name), true, "at the reach's edge")
end)

test("a grill piece: a member out of reach can't lift it; within reach it lifts", function()
	local w = newWorld()
	local me = diner("a")
	me.pos = 0
	w.piece(7, { done = true, where = CFG.Reach + 3 })
	w.piece(8, { done = true, where = CFG.Reach / 2 })
	local ok, why = w.api.handPick(me, KEY, "slab7", "7")
	eq(ok, false, "beyond reach")
	eq(why, R.Reach, "out of reach")
	eq(w.pieces[7] ~= nil, true, "it stays on the grill")
	eq(w.api.handPick(me, KEY, "slab8", "8"), true, "within reach")
	eq(me.HeldKind, I.Piece)
end)

test("one thing in hand: a second pick is Busy", function()
	local w = newWorld()
	local me = diner("a")
	local a, b = w.entry("SojuGlass", "Glass"), w.entry("SojuGlass", "Glass")
	eq(w.api.handPick(me, KEY, a.Name), true)
	eq(select(2, w.api.handPick(me, KEY, b.Name)), R.Busy)
end)

test("a banchan morsel comes off with chopsticks, the dish stays, and lands on a plate as an entry", function()
	local w = newWorld()
	local me = diner("a")
	local dish = w.entry("Banchan", "Banchan", { FoodItem = "Banchan" })
	w.spot("Plate_1", K.Plate, 6)
	eq(w.api.handPick(me, KEY, dish.Name), true)
	eq(me.HeldKind, I.Morsel)
	eq(me.Utensil, U.Chopsticks)
	eq(dish.holder, nil, "the dish stays on the table")
	eq(w.api.handPlace(me, KEY, "Plate_1"), true)
	eq(#w.laid, 1)
	eq(w.laid[1].attrs.Spot, "Plate_1")
end)

test("the wrong spot: a morsel on a drink spot is the tick, and stays in hand", function()
	local w = newWorld()
	local me = diner("a")
	local dish = w.entry("Banchan", "Banchan")
	w.spot("Drink_1", K.Drink, 1)
	w.api.handPick(me, KEY, dish.Name)
	eq(select(2, w.api.handPlace(me, KEY, "Drink_1")), R.Spot)
	eq(me.HeldKind, I.Morsel, "still held")
end)

test("raw meat: the tongs lift a strip off the platter and it goes on the grill as a strip", function()
	local w = newWorld()
	local me = diner("a")
	local platter = w.entry("MeatPlate", "Meat")
	w.spot("Grill", K.Grill, 0)
	eq(w.api.handPick(me, KEY, platter.Name), true)
	eq(me.HeldKind, I.Strip)
	eq(me.Utensil, U.Tongs, "the auto-swap to the tongs")
	eq(w.api.handPlace(me, KEY, "Grill", 3), true)
	eq(w.strips, 1)
	eq(me.Utensil, U.Chopsticks, "the tongs back on the rest")
end)

test("a full grill refuses a strip with the tick", function()
	local w = newWorld()
	local me = diner("a")
	local platter = w.entry("MeatPlate", "Meat")
	w.spot("Grill", K.Grill, 0)
	w.piece(9)
	w.api.handPick(me, KEY, platter.Name)
	eq(select(2, w.api.handPlace(me, KEY, "Grill")), R.Spot)
end)

test("a pick and place on the grill flips the piece; a return lays it back unturned", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Grill", K.Grill, 0)
	local p = w.piece(5)
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	eq(me.HeldKind, I.Strip, "a raw piece rides the tongs")
	eq(me.HeldFrom, Hand.ref(KEY, "5"))
	eq(w.api.handPlace(me, KEY, "Grill", 2), true)
	eq(p.down, 2, "turned over")
	eq(p.actor, "a", "the flip's actor (CHEF)")
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	eq(w.api.handReturn(me), true)
	eq(p.down, 2, "a return does not turn it")
	eq(w.pieces[5], p)
end)

test("a done piece is lifted with chopsticks and may be set on a plate", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Plate_1", K.Plate, 6)
	w.piece(7, { done = true })
	eq(w.api.handPick(me, KEY, "Piece_7", "7"), true)
	eq(me.HeldKind, I.Piece)
	eq(me.Utensil, U.Chopsticks)
	eq(w.api.handPlace(me, KEY, "Plate_1"), true)
	eq(w.pieces[7], nil, "off the grill")
end)

test("a contested grab: two diners click one piece; the first wins, the second's chopsticks snap on air", function()
	local w = newWorld()
	local a, b = diner("a"), diner("b")
	w.piece(3, { done = true })
	eq(w.api.handPick(a, KEY, "Piece_3", "3"), true)
	local ok, why = w.api.handPick(b, KEY, "Piece_3", "3")
	eq(ok, false)
	eq(why, R.Missed)
	eq(b.HeldKind, nil)
end)

test("a contested glass snaps to the nearest free one like it, else misses", function()
	local w = newWorld()
	local a, b = diner("a"), diner("b")
	local g1 = w.entry("SojuGlass", "Glass", nil, 0)
	local g2 = w.entry("SojuGlass", "Glass", nil, 0.4)
	eq(w.api.handPick(a, KEY, g1.Name), true)
	eq(w.api.handPick(b, KEY, g1.Name), true, "snapped")
	eq(g2.holder, b)
	local c = diner("c")
	eq(select(2, w.api.handPick(c, KEY, g1.Name)), R.Missed)
end)

test("the scissors: off the rest with nothing held, a cut at the hand's fraction, back on the rest", function()
	local w = newWorld()
	local me = diner("a")
	local rest = w.entry("ToolRest", nil)
	w.piece(4, { needsCut = true, slots = 4 })
	eq(select(2, w.api.handCut(me, KEY, "4", 0.5)), R.Busy, "no scissors yet")
	eq(w.api.handPick(me, KEY, rest.Name), true)
	eq(me.Utensil, U.Scissors)
	eq(me.HeldKind, nil)
	eq(w.api.handCut(me, KEY, "4", 0.25), true)
	eq(w.cutAt, 0.25)
	eq(w.api.handReturn(me), true)
	eq(me.Utensil, U.Chopsticks)
end)

test("a side off the garlic dish goes on the grill as its class; a kimchi morsel as Kimchi", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Grill", K.Grill, 0)
	local garlic = w.entry("GarlicDish", "Side")
	eq(w.api.handPick(me, KEY, garlic.Name), true)
	eq(me.HeldKind, I.Side)
	eq(w.api.handPlace(me, KEY, "Grill"), true)
	eq(w.side, "Garlic")
	local kimchi = w.entry("Banchan", "Banchan", { Kimchi = true })
	eq(w.api.handPick(me, KEY, kimchi.Name), true)
	eq(me.HeldKind, I.Side)
	eq(w.api.handPlace(me, KEY, "Grill"), true)
	eq(w.side, "Kimchi")
end)

test("a wrap's hidden contents (Held, in no hand of their own) cannot be lifted", function()
	local w = newWorld()
	local me = diner("a")
	local hidden = w.entry("Piece", "Piece", { Held = true, Frozen = true })
	eq(select(2, w.api.handPick(me, KEY, hidden.Name)), R.Missed)
end)

test("return: a lifted glass shows where it stood, and an empty hand has nothing to return", function()
	local w = newWorld()
	local me = diner("a")
	local glass = w.entry("SojuGlass", "Glass")
	w.api.handPick(me, KEY, glass.Name)
	eq(w.api.handReturn(me), true)
	eq(glass.holder, nil)
	eq(select(2, w.api.handReturn(me)), R.Gone)
end)

test("Eat.HAND names a row for every Hand.ACT, each argument shape a known one", function()
	local shapes = {}
	for _, s in require("../EatNames").ARG do
		shapes[s] = true
	end
	for _, act in A do
		local row = Eat.HAND[act]
		assert(row ~= nil, "no row for " .. act)
		for _, s in row.args do
			assert(shapes[s], act .. ": unknown shape " .. s)
		end
	end
end)

test("each Eat.HAND row calls a function of the API Eat.core builds with its hand rules", function()
	local w = newWorld()
	for act, row in Eat.HAND do
		eq(type((w.api :: any)[row.call]), "function", act .. "'s call " .. row.call)
	end
end)

test(
	"Wrap takes an entry: HandServer.entryArg finds it, and refuses a held glass, a bad name or a gone one Gone",
	function()
		local HandServer = require("../HandServer")
		eq(Eat.HAND[A.Wrap].args[1], require("../EatNames").ARG.Entry)
		eq(#Eat.HAND[A.Wrap].args, 1)
		local leaf = { Name = "L1" }
		local function find(key, id)
			return if key == KEY and id == leaf.Name then leaf else nil
		end
		local got, why = HandServer.entryArg(KEY, leaf.Name, Hand, find)
		eq(got, leaf)
		eq(why, nil)
		eq(select(2, HandServer.entryArg(Hand.TARGET.Held, "someone", Hand, find)), R.Gone, "a diner's held glass")
		eq(select(2, HandServer.entryArg(KEY, "nope", Hand, find)), R.Gone, "not there")
		eq(select(2, HandServer.entryArg(KEY, 5, Hand, find)), R.Gone, "not a name")
		eq(select(2, HandServer.entryArg("", leaf.Name, Hand, find)), R.Gone, "an empty key")
	end
)

-- ---------------------------------------------------------------- the bites of what the hand lifts
test("a kimchi side lifted with the hand is several bites; the banchan dish loses one portion and stays", function()
	local w = newWorld()
	local me = diner("a")
	local dish = w.entry("Banchan", "Banchan", { FoodItem = "KIMCHI", Kimchi = true, Level = "full" })
	eq(w.api.handPick(me, KEY, dish.Name), true)
	eq(me.HeldKind, I.Side)
	eq(me.BitesLeft, Rules.bitesFor(I.Side, BITES), "the side's own kind")
	w.clock += 1
	eq(eatUp(w, me), Rules.bitesFor(I.Side, BITES))
	eq(dish.gone, nil, "the dish stays")
	eq(dish.attrs.Level, "full", "one of six portions")
	eq(me.mealBites, Rules.bitesFor(I.Side, BITES))
	eq(me.BitesLeft, nil)
end)

test("a grill piece lifted with chopsticks goes in its bites, shrinking, and is gone", function()
	local w = newWorld()
	local me = diner("a")
	w.piece(5, { done = true })
	eq(w.api.handPick(me, KEY, "x", "5"), true)
	local held = w.entries[#w.entries]
	local total = Rules.bitesFor(I.Piece, BITES)
	w.clock += 1
	eq(w.api.eatHeld(me), true)
	eq(me.BitesLeft, total - 1)
	eq(me.scale, (total - 1) / total)
	eq(held.gone, nil, "a bite left")
	w.clock += 1
	eatUp(w, me)
	eq(held.gone, true, "eaten")
	eq(me.Utensil, U.Chopsticks, "the chopsticks back at rest")
end)

test("a rice bowl lifted whole shows each bite on its Level and in hand, then goes back empty", function()
	local w = newWorld()
	local me = diner("a")
	local bowl = w.entry("Plate", "Rice", { FoodItem = "RICE", Level = "full" })
	eq(w.api.handPick(me, KEY, bowl.Name), true)
	eq(me.HeldKind, I.Rice)
	eq(me.BitesLeft, Rules.bitesFor(I.Rice, BITES))
	w.clock += 1
	eq(w.api.eatHeld(me), true)
	eq(bowl.attrs.Level, bowl.heldLevel, "the held copy shows the table's level")
	eq(me.scale, nil, "the bowl is not shrunk")
	w.clock += 1
	eatUp(w, me)
	eq(bowl.attrs.Level, "empty")
	eq(bowl.gone, nil, "the empty bowl goes back")
	eq(bowl.holder, nil)
end)

test("a leaf off the basket is eaten in its bites; the basket stays", function()
	local w = newWorld()
	local me = diner("a")
	local basket = w.entry("Basket", nil, {})
	eq(w.api.handPick(me, KEY, basket.Name), true)
	eq(me.HeldKind, I.Leaf)
	w.clock += 1
	eq(eatUp(w, me), Rules.bitesFor(I.Leaf, BITES))
	eq(basket.gone, nil)
end)

-- ---------------------------------------------------------------- half-eaten food, the put-backs, a laid morsel
local KEPT = Hand.ATTR.EntryBitesLeft

test("a half-eaten leaf returned keeps its bites left; picked again it resumes from them, trimmed", function()
	local w = newWorld()
	local me = diner("a")
	local leaf = w.entry("Leaf", nil, {})
	local total = Rules.bitesFor(I.Leaf, BITES)
	eq(w.api.handPick(me, KEY, leaf.Name), true)
	eq(leaf.attrs[KEPT], nil, "a whole leaf keeps nothing")
	w.clock += 1
	eq(w.api.eatHeld(me), true)
	w.clock += 1
	eq(w.api.handReturn(me), true)
	eq(leaf.attrs[KEPT], total - 1, "the bites left stay on the leaf")
	eq(leaf.holder, nil)
	eq(me.BitesLeft, nil, "the hand is empty")
	w.clock += 1
	eq(w.api.handPick(me, KEY, leaf.Name), true)
	eq(me.BitesLeft, total - 1, "resumed")
	eq(me.scale, (total - 1) / total, "the held leaf shows the bite taken before")
	w.clock += 1
	eq(eatUp(w, me), total - 1)
	eq(leaf.gone, true)
	eq(me.mealBites, total, "every bite counted once")
end)

test("a Place clears Dipped; a bitten piece placed on a plate keeps its bites", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Dip_1", K.Dip, 1)
	w.spot("Plate_1", K.Plate, 6)
	w.piece(5, { done = true })
	eq(w.api.handPick(me, KEY, "x", "5"), true)
	local piece = w.entries[#w.entries]
	w.clock += 1
	eq(w.api.dip(me, KEY, "Dip_1"), true)
	eq(me.Dipped, true)
	w.clock += 1
	eq(w.api.eatHeld(me), true)
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Plate_1"), true)
	eq(me.Dipped, nil, "the dip ends with the Place")
	eq(me.Wrap, nil)
	eq(piece.attrs.Spot, "Plate_1")
	eq(piece.attrs[KEPT], Rules.bitesFor(I.Piece, BITES) - 1)
end)

test("a morsel laid on a plate is lifted again on chopsticks and eaten; its dish gives one portion for it", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Plate_1", K.Plate, 6)
	local dish = w.entry("Banchan", "Banchan", { FoodItem = "SPINACH", Level = "full" })
	for _ = 1, 2 do
		eq(w.api.handPick(me, KEY, dish.Name), true)
		w.clock += 1
		eq(w.api.handPlace(me, KEY, "Plate_1"), true)
		w.clock += 1
	end
	eq(dish.attrs.Level, "half", "two morsels laid: two of six portions")
	local laid = w.laid[1]
	eq(laid.attrs.FoodKind, I.Morsel)
	eq(laid.attrs[KEPT], nil, "laid whole")
	eq(w.api.handPick(me, KEY, laid.Name), true)
	eq(me.HeldKind, I.Morsel)
	eq(me.Utensil, U.Chopsticks)
	eq(laid.holder, me, "the laid morsel itself is in hand")
	eq(me.BitesLeft, Rules.bitesFor(I.Morsel, BITES))
	w.clock += 1
	eq(eatUp(w, me), Rules.bitesFor(I.Morsel, BITES))
	eq(laid.gone, true, "eaten")
	eq(dish.attrs.Level, "half", "no second portion off the dish")
end)

test("a bitten morsel laid on a plate keeps its bites; lifted again it resumes", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Plate_1", K.Plate, 6)
	local dish = w.entry("Banchan", "Banchan", { FoodItem = "SPINACH", Level = "full" })
	local total = Rules.bitesFor(I.Morsel, BITES)
	eq(w.api.handPick(me, KEY, dish.Name), true)
	w.clock += 1
	eq(w.api.eatHeld(me), true)
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Plate_1"), true)
	local laid = w.laid[1]
	eq(laid.attrs[KEPT], total - 1)
	w.clock += 1
	eq(w.api.handPick(me, KEY, laid.Name), true)
	eq(me.BitesLeft, total - 1)
	w.clock += 1
	eq(eatUp(w, me), total - 1)
	eq(laid.gone, true)
	eq(me.mealBites, total)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hand_acts: " .. table.concat(failed, ", "))
end
