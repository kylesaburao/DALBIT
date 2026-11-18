-- Offline tests for eating, pouring and the toast on the server: Eat.core (ServerScriptService/DalbitFood/Eat.luau) and
-- the toast runner Toast.new (Toast.luau), each on a stand-in world of plain tables, with the pure rules Interact
-- (ReplicatedStorage/DalbitFood/Interact.luau). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/eat.luau
-- The values are the tests' own (not Kit's), so the expectations don't move when Kit is tuned. Exits with an error
-- when a test fails.
local Eat = require("../Eat")
local EatFood = require("../EatFood")
local EatNames = require("../EatNames")
local Toast = require("../Toast")
local FoodNotice = require("../FoodNotice")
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

local CFG = {
	Reach = 10,
	ToastRange = 10,
	Piece = "Piece",
	Gaps = { pick = 0.5, bite = 1, sip = 1, pour = 1, toast = 5, drop = 0.5, grill = 0.3 },
	Sips = { SojuGlass = 2, BeerGlass = 5, Default = 3 },
	PourShots = 7,
	Levels = { "full", "half", "little", "empty" },
	ChaserWindow = 5,
	-- the drinks' values (Kit.Food.Pour; EatDrinks' held pour, tests/drinks.luau)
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
		Volume = { ShotGlass = "SojuGlass", ByVolume = { Soju = true } },
	},
}
local LEAD, SETTLE = 1.5, 3
-- the food acts' Kit values (EatFood.deps: the bites every bite reads), the tests' own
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
	FoodModels = { NAME = { Leaf = "Leaf" } },
	Grill = GrillModel,
}
local function bitesOf(kind: string): number
	return Rules.bitesFor(kind, KIT.Food.Eat.Bites)
end

-- ---------------------------------------------------------------- the stand-in world
-- a diner: { name, player, alive, seat (its table's key), pos }; an item is a TableItems entry's stand-in: { attrs (its
-- attributes: Recipe, FoodKind, Level, Fill, Held, ...), key (its table folder), pos (its Pivot), holder (the diner
-- holding its server copy) }
local function newWorld()
	local w = { clock = 100, plays = {}, fired = {}, timers = {}, seatsByKey = {}, items = {}, consumed = {} }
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
		if m.holder then
			return m.holder.seat
		end
		return m.key
	end
	function world.kindOf(m)
		if m.attrs.PieceId ~= nil then
			return if m.attrs.Frozen then "Piece" else nil
		end
		return m.attrs.FoodKind
	end
	function world.distance(c, m)
		local at = if m.holder then m.holder.pos else m.pos
		return math.abs(c.pos - at)
	end
	function world.level(m)
		return m.attrs.Level
	end
	function world.setLevel(m, level)
		m.attrs.Level = level
	end
	function world.attrs(e)
		return table.clone(e.attrs)
	end
	function world.spotOf(e)
		return e.attrs.Spot
	end
	function world.setAttrs(e, attrs)
		for k, v in attrs do
			e.attrs[k] = v
		end
	end
	function world.fill(m)
		return m.attrs.Fill or 1
	end
	function world.setFill(m, f)
		m.attrs.Fill = f
	end
	function world.item(m)
		return m.attrs.FoodItem or m.attrs.Cut
	end
	function world.recipeOf(m)
		return m.attrs.Recipe
	end
	-- the entry stays in its folder, Held, while its copy is in the hand
	function world.hold(c, m)
		m.attrs.Held, m.holder = true, c
		return m
	end
	function world.holdFood(c, source)
		return { chopsticks = true, attrs = {}, holder = c, source = source }
	end
	function world.release(c, rec)
		local m = rec.model
		if m.chopsticks then
			m.destroyed = true
			return
		end
		m.attrs.Held, m.holder = nil, nil
	end
	function world.consume(m)
		m.Parent = nil
		table.insert(w.consumed, m)
	end
	function world.setHeld(c, item, kind)
		c.HeldItem, c.HeldKind = item, kind
	end
	function world.setSipAt(c, t)
		c.SipAt = t
		c.mealBites = (c.mealBites or 0) + 1
	end
	-- the bites (EatHeldModel's in the game) and the hand's attributes EatFood clears
	function world.setBitesLeft(c, left)
		c.BitesLeft = left
	end
	function world.trimHeld(c, scale)
		c.scale = scale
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
	function world.setDipped(c, on)
		c.Dipped = if on then true else nil
	end
	function world.setWrap(c, wrap)
		c.Wrap = wrap
	end
	function world.play(c, act)
		table.insert(w.plays, { c, act })
	end
	function world.seats(key)
		return w.seatsByKey[key] or {}
	end
	function world.occupant(seat)
		return seat.occupant
	end
	function world.glassFor(key, c)
		for _, m in w.items do
			if m.key == key and m.attrs.FoodKind == "Glass" and not m.holder then
				return m
			end
		end
		return nil
	end
	function world.bottleFor(key, c)
		local best
		for _, m in w.items do
			if m.key == key and m.attrs.FoodKind == "Bottle" and not m.holder then
				if not best or world.fill(m) > world.fill(best) then
					best = m
				end
			end
		end
		return best
	end
	function world.near(c, radius)
		local out = {}
		for _, d in w.diners or {} do
			if math.abs(d.pos - c.pos) <= radius then
				table.insert(out, d)
			end
		end
		return out
	end
	function world.seatInfo(seat)
		return seat.key, w.seatsByKey[seat.key]
	end

	-- the toast runner's world
	local tw = {}
	function tw.now()
		return w.clock
	end
	function tw.after(seconds, fn)
		table.insert(w.timers, { at = w.clock + seconds, fn = fn })
	end
	function tw.fire(cue, centre, members, extra)
		table.insert(w.fired, { cue = cue, centre = centre, members = members, extra = extra })
	end
	function tw.centre(members, origin)
		return "centre of " .. #members
	end
	tw.isPlayer = world.isPlayer
	w.done = {}
	function tw.done(key, members, kind)
		table.insert(w.done, { key = key, members = members, kind = kind })
	end
	function tw.play(m, id)
		table.insert(w.plays, { m, "toast:" .. id })
	end
	w.toast = Toast.new(tw)
	w.toast.defaults = { anim = 42, clink = 7, lead = LEAD, settle = SETTLE }
	local food = EatFood.deps(function(name)
		return SHARED[name]
	end, KIT, nil, function() end)
	w.api = Eat.core(world, CFG, Interact, w.toast, { food = food })

	function w.item(recipe, kind, key, pos, attrs)
		local m = { attrs = attrs or {}, key = key, pos = pos or 0, Parent = true }
		m.attrs.Recipe = recipe
		m.attrs.FoodKind = kind
		table.insert(w.items, m)
		return m
	end
	function w.diner(name, player, key, pos)
		local d = { name = name, player = player, seat = key, pos = pos or 0 }
		w.diners = w.diners or {}
		table.insert(w.diners, d)
		if key then
			w.seatsByKey[key] = w.seatsByKey[key] or {}
			table.insert(w.seatsByKey[key], { occupant = d, key = key })
		end
		return d
	end
	function w.advance(seconds)
		w.clock += seconds
		local due = {}
		for i = #w.timers, 1, -1 do
			if w.timers[i].at <= w.clock then
				table.insert(due, table.remove(w.timers, i))
			end
		end
		for _, t in due do
			t.fn()
		end
	end
	return w
end

-- ---------------------------------------------------------------- picking and eating
test("pick: a dish at the seat's table becomes held food with chopsticks; the attributes say so", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local rice = w.item("Plate", "Plate", "T1", 2, { FoodItem = "RICE", Level = "full" })
	eq(w.api.pick(me, rice), true)
	eq(me.HeldKind, "Food")
	eq(me.HeldItem, "RICE")
	local kind, item = w.api.heldOf(me)
	eq(kind, "Food")
	eq(item, "RICE")
	eq(rice.attrs.Held, nil, "the dish stays on the table")
	w.advance(1)
	eq(select(2, w.api.pick(me, w.item("Glass", "Glass", "T1", 1))), "handFull")
end)

test(
	"pick: refused at another table, out of reach, empty or held by another; or too soon after one that stood",
	function()
		local w = newWorld()
		local me = w.diner("me", true, "T1", 0)
		eq(select(2, w.api.pick(me, w.item("P", "Plate", "T2", 1, { Level = "full" }))), "otherTable")
		w.advance(1)
		eq(select(2, w.api.pick(me, w.item("P", "Plate", "T1", 50, { Level = "full" }))), "far")
		w.advance(1)
		eq(select(2, w.api.pick(me, w.item("P", "Plate", "T1", 1, { Level = "empty" }))), "empty")
		w.advance(1)
		local other = w.diner("other", true, "T1", 1)
		local g = w.item("G", "Glass", "T1", 1)
		w.api.pick(other, g)
		eq(select(2, w.api.pick(me, g)), "taken")
		-- a refused act spends no gap; one that stands does
		local plate = w.item("P", "Plate", "T1", 1, { Level = "full" })
		eq(w.api.pick(me, plate), true)
		eq(w.api.drop(me), true)
		eq(select(2, w.api.pick(me, plate)), "rate")
	end
)

-- bites a second apart until the diner's hand is empty; the bites it took
local function biteUp(w, c): number
	local n = 0
	while c.HeldKind ~= nil do
		n += 1
		assert(n <= 10, "the hand never empties")
		w.advance(1)
		eq(w.api.bite(c), true, "bite " .. n)
	end
	return n
end

test("bite: a plate's morsel goes in its bites; the plate shows a portion gone a morsel; at empty it stays", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local plate = w.item("Plate", "Plate", "T1", 2, { FoodItem = "JAPCHAE", Level = "full" })
	local seen = {}
	for i = 1, 6 do
		eq(w.api.pick(me, plate), true, "pick " .. i)
		eq(me.BitesLeft, bitesOf(Hand.ITEM.Morsel))
		eq(biteUp(w, me), bitesOf(Hand.ITEM.Morsel), "morsel " .. i)
		eq(me.HeldKind, nil, "the chopsticks go with the morsel")
		seen[i] = plate.attrs.Level
		w.advance(1)
	end
	eq(seen[1], "full")
	eq(seen[2], "half")
	eq(seen[4], "little")
	eq(seen[6], "empty")
	eq(me.mealBites, 6 * bitesOf(Hand.ITEM.Morsel), "each bite one SipAt")
	eq(#w.plays, 0, "a player's gesture is the client's")
	eq(select(2, w.api.pick(me, plate)), "empty")
end)

test("bite: too soon is refused; a refilled dish counts from full again", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local banchan = w.item("Banchan", "Banchan", "T1", 2, { FoodItem = "KIMCHI", Level = "full" })
	w.api.pick(me, banchan)
	w.advance(1)
	eq(w.api.bite(me), true)
	eq(select(2, w.api.bite(me)), "rate")
	eq(me.BitesLeft, bitesOf(Hand.ITEM.Morsel) - 1, "the refused bite takes none")
	biteUp(w, me)
	w.advance(1)
	w.api.pick(me, banchan)
	biteUp(w, me)
	eq(banchan.attrs.Level, "half", "two of six")
	banchan.attrs.Level = "full" -- the kitchen's refill
	w.advance(1)
	w.api.pick(me, banchan)
	biteUp(w, me)
	eq(banchan.attrs.Level, "full", "one morsel into a refilled dish")
end)

test("bite: a morsel in hand from a dish another diner emptied is still eaten in its bites", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local plate = w.item("Plate", "Stew", "T1", 2, { Level = "little" })
	w.api.pick(me, plate)
	plate.attrs.Level = "empty"
	eq(biteUp(w, me), bitesOf(Hand.ITEM.Spoonful))
	eq(me.HeldKind, nil)
	eq(plate.attrs.Level, "empty")
end)

test("bite: a taken piece goes in its bites and is gone", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local piece = w.item("Piece_3", nil, "T1", 1, { PieceId = 3, Frozen = true, Cut = "SAMGYEOPSAL" })
	eq(w.api.pick(me, piece), true)
	eq(me.HeldItem, "SAMGYEOPSAL")
	w.advance(1)
	w.api.bite(me)
	eq(#w.consumed, 0)
	eq(me.scale, (bitesOf(Hand.ITEM.Piece) - 1) / bitesOf(Hand.ITEM.Piece), "the held piece shows the bite")
	eq(biteUp(w, me), bitesOf(Hand.ITEM.Piece) - 1)
	eq(w.consumed[1], piece)
	eq(me.HeldKind, nil)
end)

test("pick: a piece still on the grill is the Grill remote's, not a pick", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	eq(select(2, w.api.pick(me, w.item("Piece_1", nil, "T1", 1, { PieceId = 1, Frozen = false }))), "notPickable")
end)

-- ---------------------------------------------------------------- drinking and pouring
test("sip: a soju glass goes in two sips; an empty glass stays in hand and refuses a sip", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local glass = w.item("SojuGlass", "Glass", "T1", 1, { FoodItem = "SOJU", Fill = 1 })
	w.api.pick(me, glass)
	eq(glass.attrs.Held, true, "the glass is held (its copy in the hand)")
	w.advance(1)
	w.api.sip(me)
	eq(glass.attrs.Fill, 0.5)
	w.advance(1)
	w.api.sip(me)
	eq(glass.attrs.Fill, 0)
	w.advance(1)
	local why = select(2, w.api.sip(me))
	eq(why, "emptyGlass")
	eq(FoodNotice.forHand(why), FoodNotice.REASON.EmptyGlass, "the refusal shows the EMPTY toast")
	eq(me.HeldKind, "Glass")
end)

test(
	"pick and sip at a tablet place: a drink laid under the place's Key, picked from its seat, no grill or setting",
	function()
		local w = newWorld()
		local me = w.diner("me", true, "GlassBar_1", 0)
		local glass = w.item("SojuGlass", "Glass", "GlassBar_1", 1, { FoodItem = "SOJU", Fill = 1 })
		eq(w.api.pick(me, glass), true)
		eq(me.HeldKind, "Glass")
		w.advance(1)
		eq(w.api.sip(me), true)
		eq(glass.attrs.Fill, 0.5)
		local other = w.diner("other", true, "Umbra_1", 0)
		w.advance(1)
		eq(
			select(2, w.api.pick(other, w.item("SojuGlass", "Glass", "GlassBar_1", 1, { Fill = 1 }))),
			"otherTable",
			"another bar's stool"
		)
	end
)

test("sip: a held drink goes on after standing up (decision 22)", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local beer = w.item("BeerGlass", "Glass", "T1", 1, { Fill = 1 })
	w.api.pick(me, beer)
	me.seat = nil
	me.pos = 40
	w.advance(1)
	eq(w.api.sip(me), true)
	eq(beer.attrs.Fill, 0.8, "a beer goes in five")
end)

test("pour: holding a bottle fills another diner's glass and the bottle drops a shot", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local friend = w.diner("friend", true, "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 1, { Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 2, { Fill = 0 })
	w.api.pick(me, bottle)
	w.advance(1)
	w.api.pick(friend, glass)
	eq(w.api.pour(me, glass), true)
	eq(glass.attrs.Fill, 1)
	eq(bottle.attrs.Fill, 6 / 7)
	w.advance(1)
	eq(select(2, w.api.pour(me, w.item("G", "Glass", "T1", 30))), "far")
	w.advance(1)
	eq(select(2, w.api.pour(me, w.item("P", "Plate", "T1", 1))), "notAGlass")
end)

test("pour: an NPC pours from the fullest bottle on its table without picking it up, with its gesture", function()
	local w = newWorld()
	local npc = w.diner("npc", false, "T1", 0)
	local low = w.item("SojuBottle", "Bottle", "T1", 1, { Fill = 1 / 7 })
	local full = w.item("SojuBottle", "Bottle", "T1", 1, { Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 2, { Fill = 0 })
	eq(Eat.pour ~= nil, true)
	eq(w.api.pour(npc, glass), true)
	eq(glass.attrs.Fill, 1)
	eq(full.attrs.Fill, 6 / 7)
	eq(low.attrs.Fill, 1 / 7)
	eq(npc.HeldKind, nil)
	eq(w.plays[1][1], npc)
	eq(w.plays[1][2], "pour")
end)

test("pour: a player with a free hand pours nothing", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	w.item("SojuBottle", "Bottle", "T1", 1, { Fill = 1 })
	eq(select(2, w.api.pour(me, w.item("G", "Glass", "T1", 1))), "noBottle")
end)

test("drop: the glass goes back where it was picked up; the attributes clear", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local glass = w.item("SojuGlass", "Glass", "T1", 1, { FoodItem = "SOJU" })
	w.api.pick(me, glass)
	w.advance(1)
	eq(w.api.drop(me), true)
	eq(glass.attrs.Held, nil)
	eq(glass.key, "T1")
	eq(glass.holder, nil)
	eq(me.HeldKind, nil)
	eq(me.HeldItem, nil)
	w.advance(1)
	eq(select(2, w.api.drop(me)), "nothingHeld")
end)

test("forget: a character that goes puts its item back, with no rate limit", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local glass = w.item("SojuGlass", "Glass", "T1", 1)
	w.api.pick(me, glass)
	w.api.forget(me)
	eq(glass.holder, nil)
	eq(w.api.heldOf(me), nil)
end)

test("onAct: listeners hear every act that stands, with the item", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local heard = {}
	w.api.onAct(function(c, act, item)
		table.insert(heard, act .. ":" .. tostring(item))
	end)
	w.api.pick(me, w.item("SojuGlass", "Glass", "T1", 1, { FoodItem = "SOJU" }))
	w.advance(1)
	w.api.sip(me)
	w.api.sip(me) -- too soon: not heard
	eq(table.concat(heard, ","), "pick:SOJU,sip:SOJU")
end)

-- ---------------------------------------------------------------- the Act remote
local ACT, WHY = EatNames.ACT, EatNames.WHY

test("Act remote: only the toast passes; pick, pour, bite, sip and drop are refused", function()
	eq(Eat.REMOTE_ACT[ACT.toast] ~= nil, true, "toast")
	for _, act in { ACT.pick, ACT.pour, ACT.bite, ACT.sip, ACT.drop, "nonsense" } do
		eq(Eat.REMOTE_ACT[act], nil, act)
	end
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	eq(Eat.remoteAct(w.api, me, ACT.toast), true)
	eq(select(2, Eat.remoteAct(w.api, me, 7)), WHY.notRemote, "a non-string act")
end)

test("Act remote: a pour, sip, bite, drop or pick from a client changes nothing", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local friend = w.diner("friend", true, "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 1, { Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 2, { Fill = 0 })
	w.api.pick(me, bottle)
	w.advance(1)
	for _, act in { ACT.pour, ACT.sip, ACT.bite, ACT.drop, ACT.pick } do
		eq(select(2, Eat.remoteAct(w.api, me, act)), WHY.notRemote, act)
		w.advance(1)
	end
	eq(glass.attrs.Fill, 0, "the glass stays empty")
	eq(bottle.attrs.Fill, 1, "the bottle keeps its shot")
	eq(w.api.heldOf(me), EatNames.HELD.Bottle, "the bottle stays in hand")
	eq(friend.HeldKind, nil, "nothing picked for anyone")
end)

-- ---------------------------------------------------------------- the toast
test("toast: everyone seated at the table with a glass joins; an NPC with a free hand picks its glass up", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local npcFree = w.diner("npcFree", false, "T1", 1)
	local npcFood = w.diner("npcFood", false, "T1", 2)
	local friend = w.diner("friend", true, "T1", 3)
	local stranger = w.diner("stranger", true, "T2", 4)
	w.api.pick(me, w.item("SojuGlass", "Glass", "T1", 0))
	w.api.pick(friend, w.item("SojuGlass", "Glass", "T1", 3))
	w.api.pick(npcFood, w.item("Plate", "Plate", "T1", 2, { Level = "full" }))
	w.api.pick(stranger, w.item("SojuGlass", "Glass", "T2", 4))
	local spare = w.item("SojuGlass", "Glass", "T1", 1)
	w.advance(1)
	eq(w.api.toast(me), true)
	eq(#w.fired, 1, "one cue")
	local cue = w.fired[1]
	eq(cue.cue, w.clock + LEAD)
	eq(#cue.members, 3)
	eq(table.find(cue.members, me) ~= nil, true)
	eq(table.find(cue.members, friend) ~= nil, true)
	eq(table.find(cue.members, npcFree) ~= nil, true)
	eq(table.find(cue.members, npcFood), nil, "a full hand stays out")
	eq(table.find(cue.members, stranger), nil, "another table")
	eq(npcFree.HeldKind, "Glass")
	eq(spare.holder, npcFree)
	eq(cue.extra.anim, 42)
	eq(cue.extra.clink, 7)
	-- NPCs play on the cue, players on their own clients
	eq(#w.plays, 0)
	w.advance(LEAD)
	eq(#w.plays, 1)
	eq(w.plays[1][1], npcFree)
	eq(w.plays[1][2], "toast:42")
	eq(#w.done, 1, "the toast is done once, at its cue")
	eq(w.done[1].key, "T1")
	eq(#w.done[1].members, 3)
	eq(w.done[1].kind, "Toast")
end)

test("toast: an empty hand toasts (answers 32, 88), with the table's bottle holders; empty hands stay out", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local pourer = w.diner("pourer", true, "T1", 1)
	local idle = w.diner("idle", true, "T1", 2)
	w.api.pick(pourer, w.item("SojuBottle", "Bottle", "T1", 1, { Fill = 1 }))
	w.advance(1)
	eq(w.api.toast(me), true)
	local members = w.fired[1].members
	eq(#members, 2)
	eq(table.find(members, me) ~= nil, true, "the toaster raises an empty hand")
	eq(table.find(members, pourer) ~= nil, true, "a bottle joins")
	eq(table.find(members, idle), nil, "another empty hand stays out")
end)

test("toast: a member still in a toast can't start another", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local friend = w.diner("friend", true, "T1", 1)
	w.api.pick(friend, w.item("SojuGlass", "Glass", "T1", 1))
	w.advance(1)
	w.api.pick(me, w.item("SojuGlass", "Glass", "T1", 0))
	w.advance(1)
	eq(w.api.toast(me), true)
	eq(select(2, w.api.toast(friend)), "busy")
	w.advance(LEAD + SETTLE)
	eq(w.api.toast(friend), true)
end)

test("toast: standing with a glass, the glass holders within Reach join", function()
	local w = newWorld()
	local me = w.diner("me", true, nil, 0)
	local near = w.diner("near", true, nil, 5)
	local far = w.diner("far", true, nil, 50)
	local key = "T1"
	for _, d in { me, near, far } do
		d.seat = key
		w.api.pick(d, w.item("SojuGlass", "Glass", key, d.pos))
		d.seat = nil
	end
	w.seatsByKey = {}
	w.advance(1)
	eq(w.api.toast(me), true)
	local members = w.fired[1].members
	eq(#members, 2)
	eq(table.find(members, far), nil)
end)

test("toast: seated, the standing players within ToastRange join too (brief 37 answer 96)", function()
	local w = newWorld()
	local me = w.diner("me", true, "T1", 0)
	local near = w.diner("near", true, nil, 5)
	local far = w.diner("far", true, nil, 50)
	local other = w.diner("other", true, "T2", 4)
	for _, d in { near, far, other } do
		local seat = d.seat
		d.seat = "T1"
		w.api.pick(d, w.item("SojuGlass", "Glass", "T1", d.pos))
		d.seat = seat
	end
	w.advance(1)
	eq(w.api.toast(me), true)
	local members = w.fired[1].members
	eq(table.find(members, me) ~= nil, true, "the toaster")
	eq(table.find(members, near) ~= nil, true, "a standing player with a glass within ToastRange")
	eq(table.find(members, far), nil, "one past ToastRange")
	eq(table.find(members, other), nil, "a player seated at another table")
	eq(#members, 2)
end)

test("Toast.new: no members, no toast; busy from the start until settle after the cue", function()
	local w = newWorld()
	eq(w.toast.start("origin", {}), nil)
	local a = { player = true }
	local h = w.toast.start("origin", { a }, { lead = 2, settle = 1, anim = 5 })
	eq(h.cue, w.clock + 2)
	eq(h.centre, "centre of 1")
	eq(w.toast.busy(a), true)
	w.advance(2.5)
	eq(w.toast.busy(a), true)
	eq(#w.plays, 0, "a player's gesture is the client's")
	w.advance(1)
	eq(w.toast.busy(a), false)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eat tests failed: " .. table.concat(failed, ", "))
end
