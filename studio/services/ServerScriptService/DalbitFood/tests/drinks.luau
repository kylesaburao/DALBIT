-- Offline tests for the drinks (brief 31 B1, brief 22 item 43): the pure rules PourRules and EatDrinks' acts through
-- Eat.core (the held pour into your own or another diner's glass, the spill and its WipeSpill job (a carried glass's at
-- the table its holder is by), somaek, the swig,
-- C5's drink ids and the chaser, soju by volume, the water bottle's uses and ReplaceWater, and C6's job ids end to end
-- through FoodWire.poster and the Service queue), on a stand-in world of plain tables with a
-- stand-in clock. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/drinks.luau
-- The values are the tests' own (not Kit's), so the expectations don't move when Kit is tuned. Exits with an error
-- when a test fails.
local Eat = require("../Eat")
local PourRules = require("../PourRules")
local Interact = require("../../../ReplicatedStorage/DalbitFood/Interact")
local EatNames = require("../EatNames")
local FoodWire = require("../FoodWire")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local HandRules = require("../../../ReplicatedStorage/DalbitFood/HandRules")
local Service = require("../../../../npc/Service")
local TableJobs = require("../../../../npc/TableJobs")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local POUR = {
	FillTime = { SojuGlass = 1, BeerGlass = 2, Default = 1.5 },
	SpillAfter = 0.5,
	Tick = 0.1,
	GlassShots = { SojuGlass = 1, BeerGlass = 5, Default = 1 },
	BottleShots = { SojuBottle = 7, WaterBottle = 8, Default = 7 },
	SwigShots = 1,
	WaterBottle = "WaterBottle",
	WaterItem = "Water",
	DouseShots = 1,
	StewShots = 1,
	SomaekFrom = { Soju = true },
	SomaekInto = "Beer",
	SomaekItem = "Somaek",
	SpillRecipe = "Spill",
	SpillKind = "Spill",
	WarnGap = 30,
	Volume = { ShotGlass = "SojuGlass", ByVolume = { Soju = true } },
}
local CFG = {
	Reach = 10,
	ToastRange = 10,
	Piece = "Piece",
	Gaps = {
		pick = 0.5,
		bite = 1,
		sip = 1,
		pour = 1,
		toast = 5,
		drop = 0.5,
		grill = 0.3,
		pourBegin = 0.5,
		pourEnd = 0,
		swig = 1,
		douse = 0.5,
		stewWater = 0.5,
	},
	Bites = { Plate = 3, Stew = 3, Banchan = 2, Piece = 2 },
	Sips = { SojuGlass = 1, BeerGlass = 3, Default = 3 },
	PourShots = 7,
	ChaserWindow = 5,
	Levels = { "full", "half", "little", "empty" },
	Pour = POUR,
}
local ALCOHOL = { Soju = 1, Beer = 2, Somaek = 2 }

-- ---------------------------------------------------------------- the stand-in world
-- a diner { name, player, seat, pos }; an item { attrs, key, id, pos, holder }
local function newWorld()
	local w = {
		clock = 100,
		standBy = nil :: string?,
		flare = false,
		timers = {},
		items = {},
		jobs = {},
		spills = {},
		noted = {},
		drinks = {},
		chasers = {},
		warns = {},
		doused = {},
		nextJob = 0,
	}
	local world: any = {}
	w.world = world
	world.spawn = function(fn, ...)
		fn(...)
	end
	world.now = function()
		return w.clock
	end
	world.alive = function(c)
		return c.alive ~= false
	end
	world.isPlayer = function(c)
		return c.player == true
	end
	world.seatKey = function(c)
		return c.seat
	end
	world.holderOf = function(m)
		return m.holder
	end
	world.tableOf = function(m)
		if m.holder then
			return m.holder.seat
		end
		return m.key
	end
	world.kindOf = function(m)
		return m.attrs.FoodKind
	end
	world.distance = function(c, m)
		local at = if m.holder then m.holder.pos else m.pos
		return math.abs(c.pos - at)
	end
	world.level = function(m)
		return m.attrs.Level
	end
	world.fill = function(m)
		return m.attrs.Fill or 1
	end
	world.setFill = function(m, f)
		m.attrs.Fill = f
	end
	world.item = function(m)
		return m.attrs.FoodItem
	end
	world.recipeOf = function(m)
		return m.attrs.Recipe
	end
	world.hold = function(c, m)
		m.attrs.Held, m.holder = true, c
		return m
	end
	world.holdFood = function(c, source)
		return { chopsticks = true, attrs = {}, holder = c, source = source }
	end
	world.release = function(_c, rec)
		rec.model.attrs.Held, rec.model.holder = nil, nil
	end
	world.setHeld = function(c, item, kind)
		c.HeldItem, c.HeldKind = item, kind
	end
	world.setSipAt = function(c, t)
		c.SipAt = t
	end
	world.play = function() end
	world.seats = function()
		return {}
	end
	world.occupant = function(seat)
		return seat.occupant
	end
	world.glassFor = function()
		return nil
	end
	world.bottleFor = function()
		return nil
	end
	world.near = function()
		return {}
	end
	world.seatInfo = function()
		return nil, nil
	end
	-- the drinks' glue
	world.delay = function(seconds, fn)
		table.insert(w.timers, { at = w.clock + seconds, fn = fn })
	end
	world.warn = function(msg)
		table.insert(w.warns, msg)
	end
	world.setPouring = function(c, ref)
		c.Pouring = ref
	end
	world.setItem = function(m, item)
		m.attrs.FoodItem = item
	end
	world.keyOf = function(m)
		return m.key
	end
	world.refOf = function(m)
		return m.key .. "/" .. m.id
	end
	world.ref = function(a, b)
		return a .. "/" .. b
	end
	world.spotOf = function(m)
		return m.attrs.Spot
	end
	-- a laid glass's spill at its table; a carried glass's (glass.carried) at the table its holder stands by (w.standBy,
	-- nil at none), as EatDrinkWorld lays it
	world.laySpill = function(glass, char)
		local key = if glass.carried then w.standBy else glass.key
		local s =
			{ attrs = { Recipe = POUR.SpillRecipe, FoodKind = POUR.SpillKind }, key = key, pos = glass.pos, by = char }
		table.insert(w.spills, s)
		return s, key
	end
	world.clearSpill = function(s)
		s.cleared = true
	end
	world.postJob = function(kind, key, spot)
		w.nextJob += 1
		local id = w.nextJob -- a number, as Service's job.id (C6)
		table.insert(w.jobs, { kind = kind, key = key, spot = spot, id = id })
		return id
	end
	world.noteSpill = function(c)
		table.insert(w.noted, c)
	end
	world.drink = function(c, info)
		local per = ALCOHOL[info.item]
		if per == nil then
			return false
		end
		table.insert(
			w.drinks,
			{ who = c, item = info.item, shots = per * info.servings, drink = info.drink, kind = info.kind }
		)
		return true
	end
	world.chaser = function(c)
		table.insert(w.chasers, c)
	end
	world.douse = function(key)
		table.insert(w.doused, key)
		return w.flare == true
	end

	w.api = Eat.core(world, CFG, Interact, {
		start = function() end,
		busy = function()
			return false
		end,
	})

	local ids = 0
	function w.item(recipe, kind, key, pos, attrs)
		ids += 1
		local m = { attrs = attrs or {}, key = key, id = "i" .. ids, pos = pos or 0 }
		m.attrs.Recipe = recipe
		m.attrs.FoodKind = kind
		table.insert(w.items, m)
		return m
	end
	function w.diner(name, key, pos)
		return { name = name, player = true, seat = key, pos = pos or 0 }
	end
	function w.advance(seconds)
		local target = w.clock + seconds
		while true do
			table.sort(w.timers, function(a, b)
				return a.at < b.at
			end)
			local t = w.timers[1]
			if t == nil or t.at > target then
				break
			end
			table.remove(w.timers, 1)
			w.clock = math.max(w.clock, t.at)
			t.fn()
		end
		w.clock = target
	end
	return w
end

-- ---------------------------------------------------------------- the pure rules
test("PourRules: a shot glass fills in its FillTime and spills SpillAfter past full", function()
	local p = PourRules.start(0, 0, 1, "SojuGlass", "SojuBottle", POUR)
	near(PourRules.at(p, 0.5, POUR).glassFill, 0.5, "half way")
	local s = PourRules.at(p, 1.2, POUR)
	eq(s.glassFill, 1, "full")
	eq(s.spilled, false, "not yet")
	eq(PourRules.endsAt(p, POUR), 1.5, "ends at the spill")
	s = PourRules.at(p, 2, POUR)
	eq(s.spilled, true, "spilled")
	eq(s.ended, true, "ended")
	near(s.bottleFill, 1 - 1.5 / 7, "the bottle drained through the spill and no further")
end)

test("PourRules: a dry bottle ends the pour with no spill; a beer glass takes twice as long", function()
	local p = PourRules.start(0, 0, 1 / 7, "SojuGlass", "SojuBottle", POUR)
	local s = PourRules.at(p, 5, POUR)
	eq(s.spilled, false)
	eq(s.ended, true)
	near(s.glassFill, 1, "the last shot fills it")
	near(s.bottleFill, 0, "dry")
	local b = PourRules.start(0, 0, 1, "BeerGlass", "SojuBottle", POUR)
	near(PourRules.at(b, 1, POUR).glassFill, 0.5)
end)

test("PourRules: mix, draw, servings and the chaser window", function()
	eq(PourRules.mix("Beer", 0.5, "Soju", POUR), "Somaek")
	eq(PourRules.mix(nil, 0, "Soju", POUR), "Soju")
	eq(PourRules.mix("Beer", 0, "Soju", POUR), "Soju", "an emptied glass takes the bottle's drink")
	eq(PourRules.mix("Beer", 0.5, "Water", POUR), "Beer")
	eq(PourRules.mix("Soju", 0.5, "Beer", POUR), "Somaek", "beer into soju is somaek too")
	eq(PourRules.isStraight(true, nil, 0, "Soju"), true, "an empty glass takes it straight")
	eq(PourRules.isStraight(false, "Soju", 0, "Soju"), true, "an emptied glass starts straight again")
	eq(PourRules.isStraight(true, "Soju", 0.5, "Soju"), true, "more of the same")
	eq(PourRules.isStraight(false, "Soju", 0.5, "Soju"), false, "more of the same keeps a mix mixed")
	eq(PourRules.isStraight(true, "Soju", 0.5, "Water"), false, "anything else mixes it")
	near(PourRules.draw(1, 1, "SojuBottle", POUR) :: number, 6 / 7)
	eq(PourRules.draw(0, 1, "SojuBottle", POUR), nil)
	near(PourRules.servings(1, 2 / 3), 1 / 3)
	eq(PourRules.isChaser(10, 14, 5), true)
	eq(PourRules.isChaser(10, 16, 5), false)
	eq(PourRules.isChaser(nil, 16, 5), false)
end)

-- ---------------------------------------------------------------- the held pour
test("a sip between pours is conserved with two bottles", function()
	local w = newWorld()
	local me, you = w.diner("me", "T1", 0), w.diner("you", "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 2, { Fill = 0, Spot = "drink2" })
	local other = w.diner("other", "T1", 1)
	local second = w.item("SojuBottle", "Bottle", "T1", 1, { FoodItem = "Soju", Fill = 1 })
	eq(w.api.pick(other, second), true)
	eq(w.api.pick(me, bottle), true)
	w.advance(1)
	eq(w.api.pick(you, glass), true)
	w.advance(1)
	eq(w.api.pourBegin(me, you), true)
	eq(me.Pouring, "T1/" .. glass.id, "Pouring names the glass")
	w.advance(0.5)
	near(glass.attrs.Fill, 0.5, "the glass rises while the pour runs")
	eq(w.api.sip(you), true)
	near(glass.attrs.Fill, 0, "sip")
	eq(w.api.pourBegin(other, you), true)
	w.advance(0.3)
	w.api.pourEnd(me)
	w.api.pourEnd(other)
	near(glass.attrs.Fill, 0.6, "only new volume")
	near((2 - bottle.attrs.Fill - second.attrs.Fill) * POUR.BottleShots.SojuBottle, 0.5 + glass.attrs.Fill, "conserved")
end)

test("two diners: a pour into another diner's held glass, held too long, spills and posts WipeSpill", function()
	local w = newWorld()
	local me, you = w.diner("me", "T1", 0), w.diner("you", "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 2, { Fill = 0, Spot = "drink2" })
	eq(w.api.pick(me, bottle), true)
	w.advance(1)
	eq(w.api.pick(you, glass), true)
	w.advance(1)
	eq(w.api.pourBegin(me, you), true)
	eq(me.Pouring, "T1/" .. glass.id, "Pouring names the glass")
	w.advance(0.5)
	near(glass.attrs.Fill, 0.5, "the glass rises while the pour runs")
	w.advance(2)
	eq(glass.attrs.Fill, 1)
	eq(glass.attrs.FoodItem, "Soju", "the empty glass took the bottle's drink")
	near(bottle.attrs.Fill, 1 - 1.5 / 7, "the bottle stopped at the spill")
	eq(me.Pouring, nil, "the pour ended by itself")
	eq(#w.spills, 1, "one spill laid")
	eq(#w.jobs, 1)
	eq(w.jobs[1].kind, PourRules.JOB.WipeSpill)
	eq(w.jobs[1].key, "T1")
	eq(w.noted[1], me, "the pourer's spill goes on the record")
	eq(select(2, w.api.pourEnd(me)), PourRules.WHY.notPouring)
	eq(w.api.jobDone({ kind = PourRules.JOB.WipeSpill, key = "T1", id = w.jobs[1].id }), true)
	eq(w.spills[1].cleared, true, "the wipe clears the spill")
	eq(w.api.jobDone({ kind = PourRules.JOB.WipeSpill, key = "T1", id = w.jobs[1].id }), false, "once")
end)

-- C6 end to end through the pure parts: FoodWire.poster over a FoodBus whose postJob is TableJobs.post on a Service
-- queue (as LifeJobs fills it), and the finished job's TableJobs.payload handed to jobDone (as FoodBus.JobDone fires it)
local function queueHooks(w)
	local q = Service.new()
	local bus = {}
	bus.postJob = function(kind: string, key: string, spot: string?, _opts: any): number?
		local job = TableJobs.post(q, {
			kind = kind,
			key = key,
			spot = spot,
			zone = "Hall",
			now = w.clock,
			onDone = function(done)
				table.insert(w.done, w.api.jobDone(done))
			end,
		})
		return if job ~= nil then job.id else nil
	end
	w.done = {}
	w.api.setHooks({ postJob = FoodWire.poster(bus, function() end) })
	return q
end

test("C6: a WipeSpill and a ReplaceWater posted through FoodWire end on the queue's JobDone", function()
	local w = newWorld()
	local q = queueHooks(w)
	local me, you, them = w.diner("me", "T1", 0), w.diner("you", "T1", 2), w.diner("them", "T1", 1)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 2, { Fill = 0, Spot = "drink2" })
	w.api.pick(me, bottle)
	w.advance(1)
	w.api.pick(you, glass)
	w.advance(1)
	eq(w.api.pourBegin(me, you), true)
	w.advance(3)
	eq(#w.spills, 1, "one spill laid")
	eq(#q.jobs, 1, "the WipeSpill is on the queue")
	Service.finish(q, q.jobs[1])
	eq(w.done[1], true, "the queue's JobDone ends the WipeSpill")
	eq(w.spills[1].cleared, true, "the wipe clears the spill")

	local steel = w.item("WaterBottle", "Bottle", "T1", 1, { Fill = 1 / 8, Spot = "bottles" })
	local cup = w.item("SojuGlass", "Glass", "T1", 1, { Fill = 0 })
	eq(w.api.pick(them, steel), true)
	w.advance(1)
	eq(w.api.pourBegin(them, cup), true)
	w.advance(3)
	eq(steel.attrs.Fill, 0, "the water bottle ran dry")
	eq(#q.jobs, 1, "the ReplaceWater is on the queue")
	Service.finish(q, q.jobs[1])
	eq(w.done[2], true, "the queue's JobDone ends the ReplaceWater")
	eq(steel.attrs.Fill, 1, "the new bottle is full")
end)

-- a pour into a held glass carried as a tool (brief 37): its entry is in the holder's carried folder, so its own key is
-- the player's, never a table's
local function carriedSpill(w, standBy)
	local me, you = w.diner("me", "T1", 0), w.diner("you", "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 2, { Fill = 0 })
	eq(w.api.pick(me, bottle), true)
	w.advance(1)
	eq(w.api.pick(you, glass), true)
	glass.key, glass.carried = "1001", true
	w.standBy = standBy
	w.advance(1)
	eq(w.api.pourBegin(me, you), true)
	w.advance(3)
	eq(#w.spills, 1, "one spill laid")
	eq(w.spills[1].by, you, "laid at the glass holder's feet, not the pourer's")
	eq(w.noted[1], me, "a pour's spill stays on the record")
	return w
end

test("a carried glass's spill posts WipeSpill at the table it is by, not the player's key", function()
	local w = carriedSpill(newWorld(), "T2")
	eq(#w.jobs, 1)
	eq(w.jobs[1].kind, PourRules.JOB.WipeSpill)
	eq(w.jobs[1].key, "T2")
end)

test("a carried glass's spill at no table posts no job (the world clears it)", function()
	local w = carriedSpill(newWorld(), nil)
	eq(#w.jobs, 0)
end)

test("a pour let go before full stops there, with no spill; into your own held bottle is refused", function()
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 1, { Fill = 0 })
	w.api.pick(me, bottle)
	w.advance(1)
	eq(select(2, w.api.pourBegin(me, bottle)), PourRules.WHY.ownGlass)
	eq(w.api.pourBegin(me, glass), true)
	w.advance(0.65)
	eq(w.api.pourEnd(me), true)
	near(glass.attrs.Fill, 0.65)
	w.advance(3)
	near(glass.attrs.Fill, 0.65, "nothing more after the end")
	eq(#w.spills, 0)
	eq(#w.noted, 0)
end)

test("dropping the bottle mid-pour ends the pour where it was", function()
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 1, { Fill = 0 })
	w.api.pick(me, bottle)
	w.advance(1)
	w.api.pourBegin(me, glass)
	w.advance(0.3)
	w.api.forget(me)
	w.advance(2)
	eq(me.Pouring, nil)
	eq(#w.spills, 0)
	eq(glass.attrs.Fill < 0.5, true, "no fill after the drop")
end)

-- ---------------------------------------------------------------- somaek and C5
test("two diners: soju poured into a held beer makes somaek; its sips carry one drink id", function()
	local w = newWorld()
	local me, you = w.diner("me", "T1", 0), w.diner("you", "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local beer = w.item("BeerGlass", "Glass", "T1", 2, { FoodItem = "Beer", Fill = 2 / 3 })
	w.api.pick(me, bottle)
	w.api.pick(you, beer)
	w.advance(1)
	w.api.pourBegin(me, beer)
	w.advance(0.2)
	w.api.pourEnd(me)
	eq(beer.attrs.FoodItem, "Somaek")
	eq(#w.spills, 0)
	w.advance(1)
	eq(w.api.sip(you), true)
	w.advance(1)
	eq(w.api.sip(you), true)
	eq(#w.drinks, 2)
	eq(w.drinks[1].item, "Somaek")
	eq(w.drinks[1].drink, "T1/" .. beer.id .. "/1", "the ref and the glass's pour count")
	eq(w.drinks[2].drink, w.drinks[1].drink, "the sips of one fill share the id")
end)

test("a swig is one whole shot with no id; a water sip within the window is a chaser", function()
	local w = newWorld()
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local you = w.diner("you", "T1", 0)
	w.api.pick(you, bottle)
	w.advance(1)
	you.seat = nil -- stood up with it: a drink works off the table
	eq(w.api.swig(you), true)
	near(bottle.attrs.Fill, 6 / 7)
	eq(w.drinks[1].shots, 1)
	eq(w.drinks[1].drink, nil)
	eq(w.drinks[1].kind, "Bottle")
	w.api.drop(you)
	you.seat = "T1"
	w.advance(1)
	local water = w.item("SojuGlass", "Glass", "T1", 1, { FoodItem = "Water", Fill = 1 })
	w.api.pick(you, water)
	w.advance(1)
	eq(w.api.sip(you), true)
	eq(#w.chasers, 1, "within the window")
	eq(#w.drinks, 1, "water never reaches the tracker")
end)

-- ---------------------------------------------------------------- soju by volume
test("PourRules.measure: soju counts its glass's volume in shots; other drinks their share", function()
	local ratio = POUR.GlassShots.BeerGlass / POUR.GlassShots[POUR.Volume.ShotGlass]
	near(PourRules.measure("Soju", "BeerGlass", 1, true, POUR), ratio, "a full beer glass of soju")
	near(PourRules.measure("Soju", "BeerGlass", 1 / 3, true, POUR), ratio / 3, "a third of one")
	near(PourRules.measure("Soju", POUR.Volume.ShotGlass, 1, true, POUR), 1, "a shot glass of soju")
	near(PourRules.measure("Soju", "BeerGlass", 1, false, POUR), 1, "a mixed glass is not straight soju")
	near(PourRules.measure("Somaek", "BeerGlass", 1, true, POUR), 1, "somaek keeps its serving")
	near(PourRules.measure("Beer", "BeerGlass", 0.5, true, POUR), 0.5, "beer keeps its serving")
	near(PourRules.measure(nil, "BeerGlass", 1, true, POUR), 1, "no item")
end)

-- each sip of a full glass of `item` in a `recipe` glass, the shots the tracker got in all and how many drinks fired
local function sipAll(recipe: string, item: string): (number, number)
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local glass = w.item(recipe, "Glass", "T1", 0, { FoodItem = item, Fill = 1 })
	w.api.pick(me, glass)
	for _ = 1, CFG.Sips[recipe] or CFG.Sips.Default do
		w.advance(1)
		eq(w.api.sip(me), true)
	end
	local total = 0
	for _, d in w.drinks do
		total += d.shots
	end
	return total, #w.drinks
end

test("soju poured into an empty beer glass: its sips sum to the glass's volume in shots", function()
	local w = newWorld()
	local me, you = w.diner("me", "T1", 0), w.diner("you", "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("BeerGlass", "Glass", "T1", 2, { Fill = 0 })
	w.api.pick(me, bottle)
	w.api.pick(you, glass)
	w.advance(1)
	eq(w.api.pourBegin(me, glass), true)
	w.advance(POUR.FillTime.BeerGlass)
	w.api.pourEnd(me)
	eq(glass.attrs.FoodItem, "Soju")
	eq(glass.attrs.Fill, 1)
	for _ = 1, CFG.Sips.BeerGlass do
		w.advance(1)
		eq(w.api.sip(you), true)
	end
	eq(#w.drinks, CFG.Sips.BeerGlass)
	local total = 0
	for _, d in w.drinks do
		total += d.shots
	end
	near(total, ALCOHOL.Soju * POUR.GlassShots.BeerGlass / POUR.GlassShots[POUR.Volume.ShotGlass], "by volume")
	eq(w.drinks[CFG.Sips.BeerGlass].drink, w.drinks[1].drink, "one drink")
end)

test("a shot glass of soju is 1 shot; a beer glass of somaek or beer keeps its weight; water never fires", function()
	local shots, n = sipAll(POUR.Volume.ShotGlass, "Soju")
	near(shots, ALCOHOL.Soju, "a shot glass of soju")
	eq(n, 1)
	near((sipAll("BeerGlass", "Somaek")), ALCOHOL.Somaek, "a beer glass of somaek")
	near((sipAll("BeerGlass", "Beer")), ALCOHOL.Beer, "a beer glass of beer")
	local _, fired = sipAll("BeerGlass", POUR.WaterItem)
	eq(fired, 0, "water")
end)

-- a beer glass half full of soju topped up to full from a bottle of `top`, sipped empty: its item and the shots in all
local function topUp(top: string): (string, number)
	local w = newWorld()
	local me, you = w.diner("me", "T1", 0), w.diner("you", "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = top, Fill = 1 })
	local glass = w.item("BeerGlass", "Glass", "T1", 2, { FoodItem = "Soju", Fill = 0.5 })
	w.api.pick(me, bottle)
	w.api.pick(you, glass)
	w.advance(1)
	eq(w.api.pourBegin(me, glass), true)
	w.advance(POUR.FillTime.BeerGlass / 2)
	w.api.pourEnd(me)
	eq(glass.attrs.Fill, 1)
	for _ = 1, CFG.Sips.BeerGlass do
		w.advance(1)
		eq(w.api.sip(you), true)
	end
	local total = 0
	for _, d in w.drinks do
		total += d.shots
	end
	return glass.attrs.FoodItem, total
end

test("a soju-first somaek counts as somaek; soju topped with anything else is not straight", function()
	local item, shots = topUp("Beer")
	eq(item, "Somaek", "beer into soju")
	near(shots, ALCOHOL.Somaek, "somaek's weight, not by volume")
	item, shots = topUp("Water")
	eq(item, "Soju", "the glass keeps its name")
	near(shots, ALCOHOL.Soju, "a full glass at its share")
	item, shots = topUp("Soju")
	near(shots, ALCOHOL.Soju * POUR.GlassShots.BeerGlass / POUR.GlassShots[POUR.Volume.ShotGlass], "still straight")
end)

test("a water sip outside the window is no chaser", function()
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	w.api.pick(me, bottle)
	w.advance(1)
	w.api.swig(me)
	w.api.drop(me)
	w.advance(6)
	w.api.pick(me, w.item("SojuGlass", "Glass", "T1", 1, { FoodItem = "Water", Fill = 1 }))
	w.advance(1)
	w.api.sip(me)
	eq(#w.chasers, 0)
end)

-- ---------------------------------------------------------------- the water bottle
test("the water bottle fills a cup with water, douses a flare, and posts ReplaceWater once at empty", function()
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local steel = w.item("WaterBottle", "Bottle", "T1", 0, { Fill = 2 / 8, Spot = "bottles" })
	local cup = w.item("SojuGlass", "Glass", "T1", 1, { Fill = 0 })
	w.api.pick(me, steel)
	w.advance(1)
	eq(select(2, w.api.douse(me)), PourRules.WHY.noFlare, "no flare: the water stays in the bottle")
	near(steel.attrs.Fill, 2 / 8)
	w.flare = true
	w.advance(1)
	eq(w.api.douse(me), true)
	eq(w.doused[#w.doused], "T1")
	near(steel.attrs.Fill, 1 / 8)
	w.advance(1)
	eq(select(2, w.api.douse(me, "T9")), PourRules.WHY.otherTable)
	eq(w.api.pourBegin(me, cup), true)
	w.advance(3)
	eq(cup.attrs.FoodItem, "Water")
	eq(steel.attrs.Fill, 0)
	eq(#w.spills, 0, "the bottle ran dry before the spill")
	eq(#w.jobs, 1)
	eq(w.jobs[1].kind, PourRules.JOB.ReplaceWater)
	eq(w.jobs[1].spot, "bottles")
	w.advance(1)
	eq(select(2, w.api.douse(me)), "emptyBottle")
	eq(#w.jobs, 1, "posted once")
	eq(w.api.jobDone({ kind = PourRules.JOB.ReplaceWater, key = "T1", id = w.jobs[1].id }), true)
	eq(steel.attrs.Fill, 1, "the new bottle is full")
end)

test("only the water bottle splashes; a missing stew hook warns and refuses", function()
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local soju = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	w.api.pick(me, soju)
	w.advance(1)
	eq(select(2, w.api.douse(me)), PourRules.WHY.notWater)
	w.api.drop(me)
	w.advance(1)
	w.api.pick(me, w.item("WaterBottle", "Bottle", "T1", 0, { Fill = 1 }))
	w.advance(1)
	eq(select(2, w.api.stewWater(me)), PourRules.WHY.unwired)
	eq(#w.warns, 1)
	local took = 0
	w.api.setHooks({
		stewWater = function(key)
			took += 1
			return key == "T1"
		end,
	})
	w.advance(1)
	eq(w.api.stewWater(me), true)
	eq(took, 1)
end)

-- what HandServer does with a row: its call on the character, then the decoded arguments
local function dispatch(w: any, act: string, who: any, ...: any): (boolean, string?)
	local row = Eat.HAND[act]
	return (w.api :: any)[row.call](who, ...)
end

test("Douse and StewWater are Eat.HAND rows taking the table key, judged as table acts", function()
	for _, act in { Hand.ACT.Douse, Hand.ACT.StewWater } do
		local row = Eat.HAND[act]
		eq(#row.args, 1, act .. ": one argument")
		eq(row.args[1], EatNames.ARG.Key, act .. ": the table key")
		eq(HandRules.TABLE_ACTS[act], true, act .. " needs the table's access")
	end
end)

test("the Douse row puts out a flare at the diner's table and is paced by its gap", function()
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	w.api.pick(me, w.item("WaterBottle", "Bottle", "T1", 0, { Fill = 1 }))
	w.advance(1)
	eq(
		select(2, dispatch(w, Hand.ACT.Douse, me, "T1")),
		PourRules.WHY.noFlare,
		"no flare: the water stays in the bottle"
	)
	w.flare = true
	w.advance(1)
	eq(dispatch(w, Hand.ACT.Douse, me, "T1"), true)
	eq(w.doused[#w.doused], "T1")
	eq(select(2, dispatch(w, Hand.ACT.Douse, me, "T1")), "rate", "again at once: paced by Gaps.douse")
	w.advance(1)
	eq(select(2, dispatch(w, Hand.ACT.Douse, me, "T9")), PourRules.WHY.otherTable, "another table's grill")
end)

test("the StewWater row thins the table's own stew only, through the wired hook, and is paced by its gap", function()
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local steel = w.item("WaterBottle", "Bottle", "T1", 0, { Fill = 1 })
	w.api.pick(me, steel)
	local thinned = {}
	w.api.setHooks({
		stewWater = function(key)
			table.insert(thinned, key)
			return true
		end,
	})
	w.advance(1)
	local before = steel.attrs.Fill
	eq(dispatch(w, Hand.ACT.StewWater, me, "T1"), true)
	eq(thinned[1], "T1")
	eq(steel.attrs.Fill < before, true, "the splash took water from the bottle")
	eq(select(2, dispatch(w, Hand.ACT.StewWater, me, "T1")), "rate", "paced by Gaps.stewWater")
	w.advance(1)
	eq(select(2, dispatch(w, Hand.ACT.StewWater, me, "T2")), PourRules.WHY.otherTable)
	eq(#thinned, 1, "the other table's pot was not touched")
end)

local function pourFixture(fill: number)
	local w = newWorld()
	local me = w.diner("me", "T1", 0)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local glass = w.item("SojuGlass", "Glass", "T1", 1, { FoodItem = "Soju", Fill = fill })
	eq(w.api.pick(me, bottle), true)
	local calls = {}
	w.api.setHooks({
		poured = function(_, target)
			table.insert(calls, target)
		end,
	})
	return w, me, bottle, glass, calls
end

test("zero transfer never calls poured, including overflow", function()
	for _, elapsed in { 0, POUR.SpillAfter / 2, POUR.SpillAfter } do
		local w, me, bottle, glass, calls = pourFixture(if elapsed == 0 then 0 else 1)
		eq(w.api.pourBegin(me, glass), true)
		w.advance(elapsed)
		if elapsed < POUR.SpillAfter then
			eq(w.api.pourEnd(me), true)
			eq(#w.spills, 0)
			eq(#w.jobs, 0)
		else
			w.advance(POUR.Tick)
			eq(#w.spills, 1)
			eq(#w.jobs, 1)
			eq(w.jobs[1].kind, PourRules.JOB.WipeSpill)
		end
		near(
			bottle.attrs.Fill,
			1 - elapsed / POUR.FillTime.SojuGlass * POUR.GlassShots.SojuGlass / POUR.BottleShots.SojuBottle
		)
		eq(#calls, 0, "no transfer")
	end
end)

test("instant pours notify only for a positive top-up", function()
	for _, start in { 1, 0.5 } do
		local w, me, _, glass, calls = pourFixture(start)
		eq(w.api.pour(me, glass), true)
		eq(glass.attrs.Fill, 1)
		eq(#calls, if start < 1 then 1 else 0)
	end
end)

test("a pour's end calls the poured hook once with the holder or the glass; an unset hook is safe", function()
	local w = newWorld()
	local me, you = w.diner("me", "T1", 0), w.diner("you", "T1", 2)
	local bottle = w.item("SojuBottle", "Bottle", "T1", 0, { FoodItem = "Soju", Fill = 1 })
	local beer = w.item("BeerGlass", "Glass", "T1", 2, { FoodItem = "Beer", Fill = 2 / 3 })
	local laid = w.item("BeerGlass", "Glass", "T1", 1, { FoodItem = "Beer", Fill = 0 })
	w.api.pick(me, bottle)
	w.api.pick(you, beer)
	w.advance(1)
	eq(w.api.pourBegin(me, beer), true)
	w.advance(2 * POUR.Tick)
	eq(w.api.pourEnd(me), true) -- no hook set: nothing breaks
	local calls = {}
	w.api.setHooks({
		poured = function(c, target)
			table.insert(calls, { c, target })
		end,
	})
	w.advance(1)
	eq(w.api.pourBegin(me, beer), true)
	eq(#calls, 0, "a pour's start is not its end")
	w.advance(2 * POUR.Tick)
	eq(w.api.pourEnd(me), true)
	eq(#calls, 1)
	eq(calls[1][1], me)
	eq(calls[1][2], you, "a held glass: its holder")
	w.advance(1)
	eq(w.api.pourBegin(me, laid), true)
	w.advance(2 * POUR.Tick)
	eq(w.api.pourEnd(me), true)
	eq(#calls, 2)
	eq(calls[2][2], laid, "a laid glass: its entry")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("drinks: " .. table.concat(failed, ", "))
end
