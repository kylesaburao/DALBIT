-- Offline tests for the hand's pick, place, return and cut on the server (ServerScriptService/DalbitFood/EatHand.luau,
-- through Eat.core with its hand rules), on a stand-in world of plain tables, two diners at one table included. Run
-- from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/hand_acts.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local Eat = require("../Eat")
local EatFood = require("../EatFood")
local EatHandWorld = require("../EatHandWorld")
local EatNames = require("../EatNames")
local Stew = require("../../../ReplicatedStorage/DalbitFood/Stew")
local Rules = require("../../../ReplicatedStorage/DalbitFood/FoodActRules")
local GrillModel = require("../../../ReplicatedStorage/DalbitFood/Grill")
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
	ToastRange = 10,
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
-- the grill slots a strip takes (Kit.Food.Grill.Strip.Pieces' role), the tests' own; the stand-in grill holds as many
local STRIP_SLOTS = 4
-- the slots a side takes on the grill (Kit.Food.Grill.Classes' Slots' role), the tests' own, by grill class
local SIDE_SLOTS = { Garlic = 2, Mushroom = 2, Kimchi = 1 }
-- the names a lay writes (EatHandWorld.laidAttrs): Kit.Food.Detail.Attr's shape, the tests' own values
local LAY_NAMES = {
	A = { FoodKind = "FoodKind", FoodItem = "FoodItem", Food = "Food", Class = "Class" },
	spot = Spots.ATTR.Spot,
	item = Hand.ENTRY.Item,
	sideClass = { GarlicDish = "Garlic", MushroomPlate = "Mushroom", Banchan = "Kimchi" },
}
-- the food acts' Kit values (EatFood.deps), the tests' own
local KIT = {
	Food = {
		Eat = {
			Piece = "Piece",
			Bites = { Default = 2, Wrap = 3, Rice = 5 },
			Portions = { Dish = { Banchan = 6, Plate = 6, Side = 6, Stew = 8 }, LeftAttribute = "DishLeft" },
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
	FoodModels = { NAME = { Leaf = "Leaf" } },
	Grill = GrillModel,
}

-- the stand-in world: an entry { attrs, key, pos, holder, Name }; a spot { id, kind, capacity }; the grill a record of
-- pieces { id, cut, slots, side, done } with a slot count (and a strip's piece Grill.encode's fields, cls set)
local function newWorld()
	local w = {
		clock = 0,
		entries = {},
		spots = {},
		laid = {},
		pieces = {},
		slots = STRIP_SLOTS,
		used = 0,
		nextId = 1,
		warnings = {},
		heldAs = {},
		holdFails = false, -- the held copy can't be made (no hand)
		noGrill = false, -- no grill wired
	}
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
	-- a held copy that can't be made (w.holdFails: no hand to hold it) returns nil, as EatHeldModel's
	function world.hold(c, e)
		if w.holdFails == true then
			return nil
		end
		e.holder = c
		return e
	end
	function world.warn(message)
		table.insert(w.warnings, message)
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
		if m.pair ~= nil then
			m.pair.destroyed = true -- an entry's held copy goes with its release (EatHeldModel's)
		end
	end
	function world.consume(e)
		if e.pair ~= nil then
			e.pair.destroyed = true -- and with its consume
		end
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
			laid = e.attrs[Hand.ENTRY.Item],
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
	-- what each hold on the chopsticks was told to build at the tips: { source, kind } (the lift's Hand.ITEM kind)
	function world.holdTool(c, source, utensil, kind)
		table.insert(w.heldAs, { source = source, kind = kind })
		return { tool = true, utensil = utensil, holder = c, source = source }
	end
	-- a laid entry carried whole on the utensil: the entry is held, the pair is the model
	function world.holdCarried(c, e, utensil, kind)
		table.insert(w.heldAs, { source = e, kind = kind })
		e.holder = c
		return { tool = true, utensil = utensil, holder = c, source = e }
	end
	-- EatHeldModel's: an entry held whole on the chopsticks, its pair the entry's held copy (a hold that fails: nil)
	function world.holdWhole(c, e, utensil, kind)
		if w.holdFails == true then
			return nil
		end
		table.insert(w.heldAs, { source = e, kind = kind })
		e.holder, e.pair = c, { tool = true, utensil = utensil }
		return e
	end
	-- EatHandWorld's: the frozen entry laid, then held on the chopsticks; a hold that fails takes the entry away again
	function world.mintPiece(c, key, piece)
		-- a piece with a class carries Grill.encode's attributes (its bites read its portions), else the bare two
		local attrs = if piece.cls ~= nil then GrillModel.encode(piece) else {}
		attrs.Frozen, attrs.FoodItem = true, piece.cut
		local e = w.entry("Piece", "Piece", attrs)
		e.piece = piece
		if world.holdWhole(c, e, U.Chopsticks, I.Piece) == nil then
			world.consume(e)
			return nil
		end
		return e
	end
	function world.pieceOf(e)
		return e.piece
	end
	function world.classOf(e)
		return e.attrs.Class
	end
	function world.moveEntry(key, e, at, spotId)
		e.attrs.Spot, e.landed, e.key = spotId, at, key
	end
	-- the game's rule for what a lay becomes (EatHandWorld.laidAttrs), at the spot's key
	function world.layEntry(key, kind, source, at, spotId)
		local recipe, attrs = EatHandWorld.laidAttrs(kind, {
			item = source.attrs.FoodItem,
			food = source.attrs.Food,
			recipe = source.attrs.Recipe,
		}, spotId, LAY_NAMES)
		if recipe == nil or attrs == nil then
			return nil
		end
		local e = w.entry(recipe, attrs.FoodKind, attrs)
		e.key, e.landed = key, at
		table.insert(w.laid, e)
		return e
	end
	function world.settingKey(e)
		return e.setting
	end
	-- the wrap's (EatFoodWorld's in the game)
	function world.entriesOf(key)
		local out = {}
		for _, e in w.entries do
			if e.key == key and not e.gone then
				table.insert(out, e)
			end
		end
		return out
	end
	function world.idOf(e)
		return e.Name
	end
	function world.spotOf(e)
		return e.attrs.Spot
	end
	function world.hide(e, hidden)
		e.attrs.Held = if hidden then true else nil
	end
	function world.hidden(e)
		return e.attrs.Held == true
	end
	function world.attrs(e)
		return table.clone(e.attrs)
	end
	function world.setAttrs(e, attrs)
		for k, v in attrs do
			e.attrs[k] = v
		end
	end
	function world.positionOf(at)
		return at
	end
	-- the seated SCISSORS: a diner whose scissorsOut is set
	function world.scissorsOut(c)
		return c.scissorsOut == true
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
		return if p ~= nil then { side = p.side == true, done = p.done == true } else nil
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
	function grill.land(key, piece, at, actor)
		if w.used + piece.slots > w.slots then
			return false, true
		end
		piece.actor, piece.at = actor, at
		w.pieces[piece.id] = piece
		w.used += piece.slots
		return true, nil
	end
	function grill.placeStrip(key, platter, at, actor)
		w.stripTries = (w.stripTries or 0) + 1
		if w.used + STRIP_SLOTS > w.slots then
			return false, true
		end
		w.used += STRIP_SLOTS
		w.strips = (w.strips or 0) + 1
		return true, nil
	end
	function grill.placeSide(key, dish, cls, at, actor)
		w.side = cls
		w.used += SIDE_SLOTS[cls]
		return true, nil
	end
	function grill.cut(key, id, at, actor)
		w.cutAt = at
		return w.pieces[id] ~= nil
	end
	function w.piece(id, over)
		local p = { id = id, cut = "Brisket", slots = 1 }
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
						Basket = "Basket",
						LettuceLeaf = "Leaf",
						WaterBottle = "WaterBottle",
					},
				},
				snap = 0.6,
				sideClass = LAY_NAMES.sideClass,
				stripSlots = STRIP_SLOTS,
				slotsOf = function(cls: string): number
					return SIDE_SLOTS[cls]
				end,
			},
			grill = function()
				return if w.noGrill == true then nil else grill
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

-- brief 37 answer 142: an emptied dish gives no more; the pick is refused before anything is lifted (no tools here)
test("a pick off an emptied plate or stew pot is Gone: nothing in hand, no utensil, the dish untouched", function()
	local w = newWorld()
	local plate = w.entry("Plate", "Plate", { FoodItem = "Tteok", Level = "empty", DishLeft = 0 })
	local pot = w.entry("StewPot", "Stew", { FoodItem = "DoenjangJjigae", Level = "empty" })
	pot.attrs[Stew.ATTR.Level], pot.attrs[Stew.ATTR.At], pot.attrs[Stew.ATTR.Scorched] = 0, 0, true
	for _, dish in { plate, pot } do
		local me = diner("a" .. dish.Name)
		local ok, why = w.api.handPick(me, KEY, dish.Name)
		eq(ok, false, dish.Name .. " refused")
		eq(why, R.Gone, dish.Name .. " is Gone")
		eq(me.HeldKind, nil, dish.Name .. ": nothing in hand")
		eq(me.Utensil, nil, dish.Name .. ": no utensil out")
		eq(dish.holder, nil, dish.Name .. " stays free")
	end
	eq(plate.attrs.DishLeft, 0, "the plate's share stays")
	eq(pot.attrs[Stew.ATTR.Level], 0, "the pot's level stays")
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

test("raw meat: the chopsticks lift a strip off the platter and it goes on the grill as a strip", function()
	local w = newWorld()
	local me = diner("a")
	local platter = w.entry("MeatPlate", "Meat")
	w.spot("Grill", K.Grill, 0)
	eq(w.api.handPick(me, KEY, platter.Name), true)
	eq(me.HeldKind, I.Strip)
	eq(me.Utensil, U.Chopsticks, "chopsticks do it all")
	eq(w.api.handPlace(me, KEY, "Grill", 3), true)
	eq(w.strips, 1)
	eq(me.Utensil, U.Chopsticks)
end)

test("a grill that filled while a strip was held refuses its place with the tick, before Grill.placeStrip", function()
	local w = newWorld()
	local me = diner("a")
	local platter = w.entry("MeatPlate", "Meat")
	w.spot("Grill", K.Grill, 0)
	eq(w.api.handPick(me, KEY, platter.Name), true)
	w.piece(9) -- a tablemate lays one 1-slot piece: room for it, not for a whole strip
	w.clock += 1
	local ok, why = w.api.handPlace(me, KEY, "Grill", 2)
	eq(ok, false)
	eq(why, R.Spot)
	eq(w.stripTries, nil, "room() asked for a whole strip's slots and refused it first")
	eq(me.HeldKind, I.Strip, "still held; a right click returns it")
	w.clock += 1
	eq(w.api.handReturn(me), true)
	eq(me.HeldKind, nil)
end)

test(
	"a strip off the platter is refused Spot while the grill has no room for a whole strip; the hand stays empty",
	function()
		local w = newWorld() -- a Small grill: one strip fills it
		local me = diner("a")
		local platter = w.entry("MeatPlate", "Meat")
		w.spot("Grill", K.Grill, 0)
		w.spot("Plate_1", K.Plate, 6)
		eq(w.api.handPick(me, KEY, platter.Name), true, "the first strip")
		eq(w.api.handPlace(me, KEY, "Grill", 1), true, "on the grill")
		eq(w.used, STRIP_SLOTS, "the strip takes every slot")
		w.clock += 1
		local ok, why = w.api.handPick(me, KEY, platter.Name)
		eq(ok, false, "the second strip has nowhere to go")
		eq(why, R.Spot, "the full spot's refusal: the client ticks")
		eq(me.HeldKind, nil, "nothing in hand")
		eq(me.Utensil, U.Chopsticks, "the chopsticks stay")
		w.clock += 1
		w.used = 1 -- a quarter left after the rest were eaten: still no room for a whole strip
		eq(select(2, w.api.handPick(me, KEY, platter.Name)), R.Spot, "a partly full grill refuses too")
		w.clock += 1
		w.used = 0
		eq(w.api.handPick(me, KEY, platter.Name), true, "the grill cleared: the strip picks")
		w.clock += 1
		eq(w.api.handPlace(me, KEY, "Grill", 2), true, "and goes on")
	end
)

test("a Large grill takes a second strip: picked and placed", function()
	local w = newWorld()
	w.slots = 2 * STRIP_SLOTS
	local me = diner("a")
	local platter = w.entry("MeatPlate", "Meat")
	w.spot("Grill", K.Grill, 0)
	for n = 1, 2 do
		eq(w.api.handPick(me, KEY, platter.Name), true, "strip " .. n .. " picked")
		w.clock += 1
		eq(w.api.handPlace(me, KEY, "Grill", n), true, "strip " .. n .. " placed")
		w.clock += 1
	end
	eq(w.strips, 2)
	eq(select(2, w.api.handPick(me, KEY, platter.Name)), R.Spot, "a third has no room")
end)

test("no grill wired: a strip off the platter is refused Spot; other picks are unchanged", function()
	local w = newWorld()
	local me = diner("a")
	w.noGrill = true
	local platter = w.entry("MeatPlate", "Meat")
	eq(select(2, w.api.handPick(me, KEY, platter.Name)), R.Spot)
	eq(me.HeldKind, nil)
	local glass = w.entry("SojuGlass", "Glass")
	eq(w.api.handPick(me, KEY, glass.Name), true, "a glass needs no grill room")
end)

-- catches a pick and place turning the piece over (brief 74 item 34: no flip), or a return moving it
test("a pick and place on the grill moves the piece where it is set; a return lays it back where it lay", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Grill", K.Grill, 0)
	local p = w.piece(5)
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	eq(me.HeldKind, I.Strip, "a raw piece rides the chopsticks")
	eq(me.HeldFrom, Hand.ref(KEY, "5"))
	eq(w.api.handPlace(me, KEY, "Grill", 2), true)
	eq(p.at ~= nil, true, "laid where it was set")
	eq(p.actor, "a", "the placer's (CHEF)")
	eq(p.down, nil, "no side")
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	eq(w.api.handReturn(me), true)
	eq(p.at, nil, "a return lays it back where it lay")
	eq(w.pieces[5], p)
end)

-- the frozen Piece entries a grill lift left lying (not gone): none once the hand has let the piece go
local function frozenLeft(w): number
	local n = 0
	for _, e in w.entries do
		if e.attrs.Frozen == true and e.gone ~= true then
			n += 1
		end
	end
	return n
end

test("standing with a raw strip on the chopsticks: it goes back on the grill where it lay", function()
	local w = newWorld()
	local me = diner("a")
	local p = w.piece(5)
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	eq(me.HeldKind, I.Strip, "a raw strip is hand-held, not a tool")
	eq(w.api.stand(me), true)
	eq(w.pieces[5], p, "back on the grill")
	eq(w.used, 1, "its slot taken again")
	eq(frozenLeft(w), 0, "no frozen entry left at the grill's centre")
	eq(me.HeldKind, nil, "the hand is empty")
end)

test("a return then a stand lands the strip once", function()
	local w = newWorld()
	local me = diner("a")
	w.piece(5)
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	eq(w.api.handReturn(me), true)
	eq(w.api.stand(me), true)
	eq(w.used, 1, "one landing")
	eq(frozenLeft(w), 0)
end)

test("dying or leaving with a raw strip on the chopsticks: it goes back on the grill", function()
	local w = newWorld()
	local me = diner("a")
	local p = w.piece(5)
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	w.api.forget(me)
	eq(w.pieces[5], p, "back on the grill")
	eq(frozenLeft(w), 0, "no frozen entry left")
	eq(me.HeldKind, nil)
end)

test("standing after the grill filled: the strip is cleared, warned, and no frozen entry stays", function()
	local w = newWorld()
	local me = diner("a")
	w.piece(5)
	eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
	w.piece(6, { slots = w.slots }) -- a tablemate filled the grill
	eq(w.api.stand(me), true)
	eq(w.pieces[5], nil, "no room for it")
	eq(frozenLeft(w), 0, "nothing raw left to pick and eat")
	eq(#w.warnings, 1, "the lost strip is warned")
	eq(me.HeldKind, nil)
end)

test("a held copy that can't be made: the pick misses and the piece stays on the grill", function()
	local w = newWorld()
	local me = diner("a")
	local p = w.piece(5)
	w.holdFails = true
	local ok, why = w.api.handPick(me, KEY, "Piece_5", "5")
	eq(ok, false)
	eq(why, R.Missed)
	eq(w.pieces[5], p, "back on the grill")
	eq(w.used, 1, "its slot taken again")
	eq(frozenLeft(w), 0, "no frozen entry left")
	eq(me.HeldKind, nil)
end)

test("each pick hands the lift's Hand.ITEM kind to the held model: the item's own model at the tips", function()
	local w = newWorld()
	local me = diner("a")
	local function pickKind(entry)
		eq(w.api.handPick(me, KEY, entry.Name), true)
		local told = w.heldAs[#w.heldAs]
		eq(told.source, entry, "the held source")
		eq(w.api.handReturn(me), true)
		return told.kind
	end
	eq(pickKind(w.entry("Banchan", "Banchan", { FoodItem = "SPINACH" })), I.Morsel, "a banchan dish's morsel")
	eq(pickKind(w.entry("Banchan", "Banchan", { Kimchi = true })), I.Side, "a kimchi's side")
	eq(pickKind(w.entry("Plate", "Plate")), I.Morsel, "a plated dish's morsel")
	eq(pickKind(w.entry("GarlicDish", "Side")), I.Side, "a grill side dish's side")
	eq(pickKind(w.entry("Basket", nil, {})), I.Leaf, "a basket's leaf")
	eq(pickKind(w.entry("MeatPlate", "Meat")), I.Strip, "a platter's strip")
end)

test("a laid morsel, side or wrap lifted again is told its own kind (carried whole on the chopsticks)", function()
	local w = newWorld()
	local me = diner("a")
	local laidMorsel = w.entry("Morsel", I.Morsel, { [Hand.ENTRY.Item] = I.Morsel })
	local laidSide = w.entry("Side", I.Morsel, { [Hand.ENTRY.Item] = I.Side })
	local laidWrap = w.entry("Wrap", I.Morsel, { [Hand.ENTRY.Item] = I.Wrap })
	for _, pair in { { laidMorsel, I.Morsel }, { laidSide, I.Side }, { laidWrap, I.Wrap } } do
		eq(w.api.handPick(me, KEY, pair[1].Name), true)
		eq(w.heldAs[#w.heldAs].kind, pair[2], "told its kind")
		eq(w.api.handReturn(me), true)
	end
end)

-- the frozen Piece entry a grill lift minted that the diner holds
local function frozenEntry(w, me)
	for _, e in w.entries do
		if e.attrs.Frozen == true and e.gone ~= true and e.holder == me then
			return e
		end
	end
	return nil
end

test(
	"a lifted grill piece rides the chopsticks as its Piece; the pair goes with the piece, however the hand ends",
	function()
		local w = newWorld()
		local me = diner("a")
		w.spot("Plate_1", K.Plate, 6)
		w.spot("Grill", K.Grill, 0)
		-- placed on a plate: the entry stays (a laid piece), the pair goes
		w.piece(7, { done = true })
		eq(w.api.handPick(me, KEY, "Piece_7", "7"), true)
		local entry = frozenEntry(w, me)
		assert(entry ~= nil, "the frozen entry")
		eq(w.heldAs[#w.heldAs].kind, I.Piece, "told it is a Piece")
		local pair = entry.pair
		eq(pair.destroyed, nil, "the pair is in the hand")
		eq(w.api.handPlace(me, KEY, "Plate_1"), true)
		eq(pair.destroyed, true, "the pair goes when it is placed on a plate")
		eq(entry.gone, nil, "and the entry stays")
		eq(entry.holder, nil, "not held")
		-- onto the grill, a return, a settle and a leave: the entry goes with the pair
		for _, ends in
			{
				function()
					eq(w.api.handPlace(me, KEY, "Grill", 2), true)
				end,
				function()
					eq(w.api.handReturn(me), true)
				end,
				function()
					eq(w.api.stand(me), true)
				end,
				function()
					w.api.forget(me)
				end,
			}
		do
			w.piece(5)
			eq(w.api.handPick(me, KEY, "Piece_5", "5"), true)
			local minted = frozenEntry(w, me)
			assert(minted ~= nil, "a frozen entry")
			local mintedPair = minted.pair
			ends()
			eq(mintedPair.destroyed, true, "the pair goes")
			eq(minted.gone, true, "and the frozen entry")
			eq(w.pieces[5] ~= nil, true, "the piece is on the grill again")
			w.pieces[5] = nil
			w.used = 0
		end
	end
)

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

test("the seated SCISSORS: a cut at the hand's fraction only with them out; the tool rest is decor", function()
	local w = newWorld()
	local me = diner("a")
	local rest = w.entry("ToolRest", nil)
	w.piece(4, { slots = 4 })
	eq(select(2, w.api.handCut(me, KEY, "4", 0.5)), R.Gone, "no scissors out")
	eq(select(2, w.api.handPick(me, KEY, rest.Name)), R.Spot, "the rest gives nothing")
	me.scissorsOut = true
	eq(w.api.handCut(me, KEY, "4", 0.25), true)
	eq(w.cutAt, 0.25)
	eq(me.HeldKind, nil)
	eq(select(2, w.api.handReturn(me)), R.Gone, "nothing to send back")
end)

test("the garlic, mushroom and kimchi dishes grill as their side classes", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Grill", K.Grill, 0)
	w.slots = SIDE_SLOTS.Garlic + SIDE_SLOTS.Mushroom + SIDE_SLOTS.Kimchi
	local garlic = w.entry("GarlicDish", "Side")
	eq(w.api.handPick(me, KEY, garlic.Name), true)
	eq(me.HeldKind, I.Side)
	eq(w.api.handPlace(me, KEY, "Grill"), true)
	eq(w.side, "Garlic")
	local mushroom = w.entry("MushroomPlate", "Side", { Pieces = 3 })
	eq(w.api.handPick(me, KEY, mushroom.Name), true)
	eq(me.HeldKind, I.Side)
	eq(w.api.handPlace(me, KEY, "Grill"), true)
	eq(w.side, "Mushroom")
	local kimchi = w.entry("Banchan", "Banchan", { Kimchi = true })
	eq(w.api.handPick(me, KEY, kimchi.Name), true)
	eq(me.HeldKind, I.Side)
	eq(w.api.handPlace(me, KEY, "Grill"), true)
	eq(w.side, "Kimchi")
end)

test("a side needs its class's slots on the grill: one slot left refuses it with the Spot tick", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Grill", K.Grill, 0)
	local garlic = w.entry("GarlicDish", "Side")
	eq(w.api.handPick(me, KEY, garlic.Name), true)
	w.used = w.slots - SIDE_SLOTS.Garlic + 1
	local ok, why = w.api.handPlace(me, KEY, "Grill")
	eq(ok, false, "one slot short")
	eq(why, R.Spot, "the tick")
	w.used = w.slots - SIDE_SLOTS.Garlic
	eq(w.api.handPlace(me, KEY, "Grill"), true, "its slots free")
end)

-- catches a garlic slice (a side laid on a plate, lifted again itself) refused Spot at the grill: it is no grill piece
-- (Grill.decode finds none on its entry), so it goes on as a side of its Class, taking that class's slots
test("a garlic slice laid on a plate goes on the grill again as a side, taking its class's slots", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Grill", K.Grill, 0)
	w.spot("Plate_1", K.Plate, 6)
	local garlic = w.entry("GarlicDish", "Side", { FoodItem = "GARLIC" })
	eq(w.api.handPick(me, KEY, garlic.Name), true)
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Plate_1"), true)
	local laid = w.laid[1]
	w.clock += 1
	eq(w.api.handPick(me, KEY, laid.Name), true)
	eq(me.HeldKind, I.Side, "held as a side")
	w.used = w.slots - SIDE_SLOTS.Garlic + 1
	local ok, why = w.api.handPlace(me, KEY, "Grill")
	eq(ok, false, "one slot short: its class's slots, not one")
	eq(why, R.Spot, "the tick")
	w.used = w.slots - SIDE_SLOTS.Garlic
	eq(w.api.handPlace(me, KEY, "Grill"), true, "its slots free")
	eq(w.side, "Garlic", "as its class")
	eq(laid.gone, true, "the laid slice is spent")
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

test(
	"Eat.HAND names a row for every Hand.ACT but Eat and Feed (brief 37's tools), each argument shape a known one",
	function()
		local shapes = {}
		for _, s in require("../EatNames").ARG do
			shapes[s] = true
		end
		-- a bite or sip is a tool's Use (Remotes.Tools), and feeding is gone (answers 7, 8)
		local retired = { [A.Eat] = true, [A.Feed] = true }
		for _, act in A do
			local row = Eat.HAND[act]
			if retired[act] then
				assert(row == nil, act .. " has a row")
				continue
			end
			assert(row ~= nil, "no row for " .. act)
			for _, s in row.args do
				assert(shapes[s], act .. ": unknown shape " .. s)
			end
		end
	end
)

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

-- the user's case (brief 74 item 33): catches a done uncut strip that can't be eaten, or one that eats in a cut piece's
-- bites: it lifts as a Piece whose bites are the Piece's times its share of the strip's pieces; a cut quarter a Piece's
test("a done strip lifts to eat, cut or not; an uncut one takes its pieces' bites, a quarter a piece's", function()
	local function strip(len: number): any
		return {
			cls = "Lean",
			since = 0,
			secs = 0,
			frozen = true,
			strip = 1,
			cutIndex = 0,
			len = len,
			slots = 4 * len,
			done = true,
		}
	end
	local each = Rules.bitesFor(I.Piece, BITES)
	for _, case in { { len = 1, portions = KIT.Food.Grill.Strip.Pieces }, { len = 0.25, portions = 1 } } do
		local w = newWorld()
		local me = diner("a")
		local p = strip(case.len)
		p.id, p.cut = 7, "Brisket"
		w.pieces[7], w.used = p, p.slots
		eq(w.api.handPick(me, KEY, "x", "7"), true, "picked")
		eq(me.HeldKind, I.Piece, "an eatable piece, len " .. case.len)
		eq(me.BitesLeft, each * case.portions, "its bites, len " .. case.len)
	end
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

-- ---------------------------------------------------------------- brief 37: the plate (any table, any food)
test(
	"a lay's entry: a morsel, a side and a wrap stand as a carried Morsel with their own recipe; a leaf as itself",
	function()
		local K, RECIPE = EatNames.KIND, EatNames.RECIPE
		local src = { item = "SPINACH", food = 2, recipe = "Banchan" }
		for kind, recipe in { [I.Morsel] = RECIPE.Morsel, [I.Side] = RECIPE.Side, [I.Wrap] = RECIPE.Wrap } do
			local r, attrs = EatHandWorld.laidAttrs(kind, src, "Plate_1", LAY_NAMES)
			eq(r, recipe, kind .. "'s recipe")
			assert(attrs ~= nil, kind .. " lays")
			eq(attrs.FoodKind, K.Morsel, kind .. " lifts again carried")
			eq(attrs[Hand.ENTRY.Item], kind, kind .. " keeps its hand kind")
			eq(attrs[Spots.ATTR.Spot], "Plate_1")
			eq(attrs.FoodItem, "SPINACH")
			eq(attrs.Food, 2)
		end
		local r, attrs = EatHandWorld.laidAttrs(I.Leaf, src, "Plate_1", LAY_NAMES)
		eq(r, RECIPE.Leaf)
		eq(attrs and attrs.FoodKind, I.Leaf, "a leaf keeps its kind (lifted whole by its recipe)")
		local _, side = EatHandWorld.laidAttrs(I.Side, { item = "GARLIC", recipe = "GarlicDish" }, "Plate_1", LAY_NAMES)
		eq(side and side.Class, "Garlic", "a side carries its grill class")
		local _, morsel = EatHandWorld.laidAttrs(I.Morsel, src, "Plate_1", LAY_NAMES)
		eq(morsel and morsel.Class, nil, "a morsel carries none")
		eq(EatHandWorld.laidAttrs(I.Spoonful, src, "Plate_1", LAY_NAMES), nil, "a spoonful lays as nothing")
		for kind in EatHandWorld.LAID do
			local known = false
			for _, value in RECIPE do
				known = known or value == EatHandWorld.LAID[kind].recipe
			end
			eq(known, true, kind .. "'s recipe is an EatNames.RECIPE value")
		end
	end
)

test("a kimchi side laid on a plate is lifted again itself and moves to another plate; no second side", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Plate_1", K.Plate, 6)
	w.spot("Plate_2", K.Plate, 6)
	local kimchi = w.entry("Banchan", "Banchan", { Kimchi = true, Food = 1, FoodItem = "KIMCHI", Level = "full" })
	eq(w.api.handPick(me, KEY, kimchi.Name), true)
	eq(me.HeldKind, I.Side)
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Plate_1"), true)
	eq(#w.laid, 1)
	local laid = w.laid[1]
	eq(laid.attrs.Recipe, EatNames.RECIPE.Side, "drawn as a side")
	eq(laid.attrs.Class, "Kimchi")
	w.clock += 1
	eq(w.api.handPick(me, KEY, laid.Name), true)
	eq(laid.holder, me, "the laid side itself is in hand")
	eq(me.HeldKind, I.Side, "held as a side")
	eq(me.BitesLeft, Rules.bitesFor(I.Side, BITES), "with a side's bites")
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Plate_2"), true)
	eq(#w.laid, 1, "no second side")
	eq(laid.attrs.Spot, "Plate_2")
end)

test("a wrap is placed on a plate as one Wrap entry; its leaf and contents go with it", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Plate_1", K.Plate, 6)
	w.spot("Plate_2", K.Plate, 6)
	local leaf = w.entry("Leaf", nil, { Spot = "Plate_1", FoodItem = "LETTUCE" })
	local piece = w.entry("Piece", "Piece", { Spot = "Plate_1", Frozen = true, FoodItem = "GALBI" })
	eq(w.api.wrap(me, leaf), true)
	eq(me.HeldKind, I.Wrap)
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Plate_2"), true, "the wrap goes down")
	eq(me.HeldKind, nil)
	eq(me.Wrap, nil)
	eq(#w.laid, 1)
	local laid = w.laid[1]
	eq(laid.attrs.Recipe, EatNames.RECIPE.Wrap, "drawn as a wrap")
	eq(laid.attrs.Spot, "Plate_2")
	eq(laid.key, KEY)
	eq(leaf.gone, true, "the leaf is in the wrap on the plate, not back where it lay")
	eq(piece.gone, true, "and its contents")
	w.clock += 1
	eq(w.api.handPick(me, KEY, laid.Name), true, "the laid wrap is lifted again")
	eq(laid.holder, me)
	eq(me.HeldKind, I.Wrap, "held as a wrap")
	eq(me.BitesLeft, Rules.bitesFor(I.Wrap, BITES), "with a wrap's bites")
	w.spot("Dip_1", K.Dip, 1)
	w.clock += 1
	eq(w.api.dip(me, KEY, "Dip_1"), true, "and it dips")
end)

test("any table: a morsel off another table's dish lays at the spot's table; a glass from there moves to it", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Plate_1", K.Plate, 6)
	w.spot("Drink_1", K.Drink, 2)
	local open = "Open_1"
	local dish = w.entry("Banchan", "Banchan", { FoodItem = "SPINACH", Level = "full" })
	local glass = w.entry("SojuGlass", "Glass")
	dish.key, glass.key = open, open
	eq(w.api.handPick(me, open, dish.Name), true)
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Plate_1"), true)
	eq(w.laid[1].key, KEY, "laid at the plate's table")
	w.clock += 1
	eq(w.api.handPick(me, open, glass.Name), true)
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Drink_1"), true)
	eq(glass.key, KEY, "moved to the spot's table")
	eq(glass.attrs.Spot, "Drink_1")
end)

test("a setting's glass goes down at its own table only; another table's spot is the tick", function()
	local w = newWorld()
	local me = diner("a")
	w.spot("Drink_1", K.Drink, 2)
	local glass = w.entry("SojuGlass", "Glass")
	glass.setting = "G2"
	eq(w.api.handPick(me, KEY, glass.Name), true)
	w.clock += 1
	local ok, why = w.api.handPlace(me, KEY, "Drink_1")
	eq(ok, false, "G1's spot refuses G2's place glass")
	eq(why, R.Spot)
	eq(me.HeldKind, I.Glass, "it stays in hand")
	eq(glass.attrs.Spot, nil, "not moved")
	glass.setting = KEY
	w.clock += 1
	eq(w.api.handPlace(me, KEY, "Drink_1"), true, "at its own table it goes down")
end)

test("the hand client's stew FoodKind (Hand.FOOD) is the server's", function()
	eq(Hand.FOOD.Stew, EatNames.KIND.Stew)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hand_acts: " .. table.concat(failed, ", "))
end
