-- Offline tests for the food and drink tools on the server (brief 37: ServerScriptService/DalbitFood ToolActs, ToolHold
-- and ToolStore, through Eat.core with its hand rules and the tools' values), on a stand-in world of plain tables: a pick
-- becoming a tool, the carry limit and HANDS FULL, bites until it vanishes, sips to an empty tool (a water cup's two),
-- the put back with the empties' tag and key, the respawn's reissue, StowFood, the tower's coupe, the servers' collect,
-- one thing in hand, the fold, the mix, the grill, the scrap dish and leaving. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local Eat = require("../Eat")
local EatFood = require("../EatFood")
local EatHandWorld = require("../EatHandWorld")
local Stew = require("../../../ReplicatedStorage/DalbitFood/Stew")
local Rules = require("../../../ReplicatedStorage/DalbitFood/FoodActRules")
local Interact = require("../../../ReplicatedStorage/DalbitFood/Interact")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local HandRules = require("../../../ReplicatedStorage/DalbitFood/HandRules")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")
local ToolRules = require("../../../ReplicatedStorage/DalbitFood/ToolRules")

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

local R, I, K = Hand.REASON, Hand.ITEM, Spots.KIND
local MAX = 3
local CFG = {
	Reach = 10,
	Piece = "Piece",
	Gaps = { pick = 0.5, bite = 1, sip = 1, pour = 1, toast = 5, drop = 0.5, grill = 0.3, pourBegin = 0.5 },
	Sips = { SojuGlass = 1, BeerGlass = 3, WaterCup = 2, ChampagneTower = 3, Default = 3 },
	WaterSips = "WaterCup",
	PourShots = 7,
	Levels = { "full", "half", "little", "empty" },
	ChaserWindow = 5,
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
		Volume = { ByVolume = {}, ShotGlass = "SojuGlass" },
	},
}
local KEY = "G1"
local LAY_NAMES = {
	A = { FoodKind = "FoodKind", FoodItem = "FoodItem", Food = "Food", Class = "Class" },
	spot = Spots.ATTR.Spot,
	item = Hand.ENTRY.Item,
	sideClass = { GarlicDish = "Garlic", Banchan = "Kimchi" },
}
local KIT = {
	Food = {
		Eat = {
			Piece = "Piece",
			Bites = { Default = 2, Wrap = 3, Rice = 5 },
			-- two portions a banchan dish, so one morsel's portion shows on its level
			Portions = { Dish = { Banchan = 2, Plate = 6, Side = 6 } },
		},
		Hand = { Gaps = { Pick = 0.25, Eat = 1, Feed = 1, Dip = 0.4, Wrap = 0.5, Return = 0.25, Place = 0.25 } },
		Stew = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 },
	},
}
local SHARED =
	{ Hand = Hand, Spots = Spots, Stew = Stew, FoodActRules = Rules, FoodModels = { NAME = { Leaf = "Leaf" } } }

-- the stand-in world: an entry { attrs, key, pos, holder, Name, Parent }, key nil once carried (carried = its owner);
-- a spot { id, kind, capacity }; a Tool { carried, attrs }; a player's character { name, player, owner, seat }
local function newWorld()
	local w = {
		clock = 0,
		entries = {},
		spots = {},
		pieces = {},
		slots = 4,
		used = 0,
		nextId = 1,
		tools = {},
		results = {},
		warnings = {},
		drinks = {},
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
	function world.distance()
		return 1
	end
	function world.level(e)
		return e.attrs.Level
	end
	function world.fill(e)
		return e.attrs.Fill or 1
	end
	function world.setFill(e, f)
		e.attrs.Fill = f
	end
	function world.item(e)
		return e.attrs.FoodItem
	end
	function world.setItem(e, item)
		e.attrs.FoodItem = item
	end
	function world.recipeOf(e)
		return e.attrs.Recipe
	end
	function world.refOf(e)
		return e.Name
	end
	function world.ref(a, b)
		return a .. Hand.SEP .. b
	end
	function world.drink(c, info)
		table.insert(w.drinks, info)
		return true
	end
	function world.chaser() end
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
		c.Utensil, c.HeldFrom = utensil, from
	end
	function world.play() end
	function world.seatInfo() end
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
	function world.heldLevel() end
	function world.keepBites(e, left)
		e.attrs[Hand.ATTR.EntryBitesLeft] = left
	end
	function world.keptBites(e)
		return e.attrs[Hand.ATTR.EntryBitesLeft]
	end
	function world.spot(key, id)
		local sp = w.spots[id]
		return if sp ~= nil then { id = id, kind = sp.kind, capacity = sp.capacity } else nil
	end
	function world.atTable(c, key)
		return c.seat == key
	end
	function world.setDipped() end
	function world.setWrap(c, wrap)
		c.Wrap = wrap
	end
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
			kimchi = false,
			laid = e.attrs[Hand.ENTRY.Item],
		}
	end
	function world.nearestFree()
		return nil
	end
	function world.spotInfo(key, id)
		return w.spots[id]
	end
	function world.standing(key, id)
		local n = 0
		for _, e in w.entries do
			if e.key == key and e.attrs.Spot == id and not e.holder and not e.gone then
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
	function world.moveEntry(key, e, at, spotId)
		e.attrs.Spot, e.landed, e.key = spotId, at, key
	end
	function world.layEntry() end
	function world.settingKey(e)
		return e.setting
	end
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
	function world.positionOf(at)
		return at
	end
	function world.distanceTo()
		return 1
	end
	function world.warn(message)
		table.insert(w.warnings, message)
	end
	-- the tools' (ToolWorld's in the game)
	function world.ownerOf(c)
		return if c ~= nil and c.player == true then c.owner else nil
	end
	function world.characterOf(owner)
		return owner.char
	end
	function world.grip(c, carried)
		if c.noHand then
			return false
		end
		carried.entry.holder = c
		c.gripped = carried
		return true
	end
	function world.letGo(c, entry)
		entry.holder = nil
		c.gripped = nil
	end
	function world.holdPose(c, on)
		c.pose = on
	end
	function world.unequip(c)
		c.equipped = nil
	end
	function world.equip(c, tool)
		c.equipped = tool
		return true
	end
	function world.stowFood(c)
		return c.StowFood == true
	end
	function world.syncTool(carried, left, total, fill, empty)
		local tool = carried.tool
		if tool ~= nil then
			tool.attrs = { left = left, total = total, fill = fill, empty = empty }
		end
	end
	function world.result(owner, seq, ok, why)
		table.insert(w.results, { owner = owner, seq = seq, ok = ok, why = why })
	end
	-- the carried folder: a whole entry moved (a setting's copied, its own left hidden); a laid-style entry made
	function world.carry(owner, e)
		if e.setting ~= nil then
			e.attrs.Held = true
			local copy = w.entry(e.attrs.Recipe, e.attrs.FoodKind, table.clone(e.attrs))
			copy.attrs.Held = nil
			copy.key, copy.carried = nil, owner
			return copy
		end
		e.key, e.carried, e.attrs.Spot = nil, owner, nil
		return e
	end
	function world.mint(owner, kind, source)
		local recipe, attrs = EatHandWorld.laidAttrs(ToolRules.laysAs(kind), {
			item = source.attrs.FoodItem,
			food = source.attrs.Food,
			recipe = source.attrs.Recipe,
		}, "", LAY_NAMES)
		if recipe == nil or attrs == nil then
			return nil
		end
		attrs[Spots.ATTR.Spot] = nil
		local e = w.entry(recipe, attrs.FoodKind, attrs)
		e.key, e.carried = nil, owner
		return e
	end
	function world.mintGiven(owner, recipe, attrs)
		local e = w.entry(recipe, attrs.FoodKind, table.clone(attrs))
		e.key, e.carried = nil, owner
		return e
	end
	function world.lay(e, key, at, spotId)
		e.key, e.attrs.Spot, e.landed, e.carried, e.holder = key, spotId, at, nil, nil
		return true
	end
	function world.tagEmpty(e, key)
		e.tagged = key
	end
	function world.isEmptyVessel(e)
		return e.tagged ~= nil and e.Parent ~= nil
	end
	function world.untagEmpty(e)
		e.tagged = nil
	end
	function world.makeTool(carried)
		if w.noTools then
			return nil
		end
		local tool = { carried = carried, attrs = {} }
		table.insert(w.tools, tool)
		return tool
	end
	function world.retool(tool, carried)
		tool.carried = carried
		return true
	end
	function world.dropTool(tool)
		tool.gone = true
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
	local grill = {}
	function grill.facts(key, id)
		local p = w.pieces[id]
		return if p ~= nil then { side = false, needsCut = false, done = p.done == true } else nil
	end
	function grill.at()
		return 0
	end
	function grill.lift(key, id)
		local p = w.pieces[id]
		w.pieces[id] = nil
		return p
	end
	function grill.room(key, slots)
		return w.used + slots <= w.slots
	end
	function grill.land(key, piece, at, flip, actor)
		if w.used + piece.slots > w.slots then
			return false, true
		end
		piece.actor, piece.at = actor, at
		w.pieces[piece.id] = piece
		w.used += piece.slots
		return true, nil
	end
	function w.piece(id, over)
		local p = { id = id, cut = "Brisket", slots = 1, down = 1, done = true }
		for k, v in over or {} do
			p[k] = v
		end
		w.pieces[id] = p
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
		tools = { max = MAX, ToolRules = ToolRules },
		hand = {
			Hand = Hand,
			HandRules = HandRules,
			Spots = Spots,
			cfg = {
				lift = {
					Piece = "Piece",
					SpoonItems = { Bingsu = true },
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
	w.tools = {}
	return w
end

-- a player at the table, its owner the Player
local function player(name)
	local owner = { name = name }
	local c = { name = name, player = true, seat = KEY, owner = owner }
	owner.char = c
	return c
end

local function toolsOf(w)
	return assert(w.api.tools, "Eat.core made no tools")
end

-- the carried items of a character's owner
local function carried(w, c)
	return toolsOf(w).hold.out(c)
end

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
	assert(c.entry ~= dish, "made apart from the dish")
	eq(c.entry.carried, me.owner)
	eq(c.entry.attrs.FoodItem, "Kimchi", "made of the dish's food")
	eq(c.utensil, Hand.UTENSIL.Chopsticks, "it rides on the chopsticks")
	eq(dish.attrs.Level, "half", "the dish shows a portion gone")
	eq(dish.holder, nil, "the dish stays on the table, free")
end)

test("a spoonful off a dish is carried as a morsel entry of its food, on the spoon", function()
	local w = newWorld()
	local me = player("a")
	local bowl = w.entry("Plate", "Plate", { FoodItem = "Bingsu", Level = "full" })
	eq(w.api.handPick(me, KEY, bowl.Name), true)
	local c = carried(w, me)
	eq(c.kind, I.Spoonful)
	eq(c.utensil, Hand.UTENSIL.Spoon)
	eq(c.entry.attrs.FoodKind, "Morsel")
	eq(c.entry.attrs.FoodItem, "Bingsu")
end)

test(
	"at the carry limit a tool pick is refused HANDS FULL before anything is lifted; a bottle is still picked",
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
		local bottle = w.entry("SojuBottle", "Bottle", { FoodItem = "Soju" })
		w.clock += 1
		eq(w.api.handPick(me, KEY, bottle.Name), true, "a bottle is no tool: it is picked at the limit")
		eq(me.HeldKind, I.Bottle)
		eq(carried(w, me), nil, "the tool out was put away for the bottle (answer 61)")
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

test("one thing in hand: equipping a tool sets a held bottle back", function()
	local w = newWorld()
	local me = player("a")
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(w.api.handPick(me, KEY, g.Name), true)
	local tool = carried(w, me).tool
	w.clock += 1
	local bottle = w.entry("SojuBottle", "Bottle", { FoodItem = "Soju" })
	eq(w.api.handPick(me, KEY, bottle.Name), true)
	eq(bottle.holder, me)
	eq(toolsOf(w).equip(me, tool), true)
	eq(bottle.holder, nil, "the bottle went back")
	eq(me.HeldKind, I.Glass)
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
	local water = w.entry("BeerGlass", "Glass", { FoodItem = "Water", Fill = 1 })
	eq(toolsOf(w).mix(me, water), false, "an empty shot mixes nothing")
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

test("drop is refused until the drops land; leaving takes every carried entry and Tool", function()
	local w = newWorld()
	local me = player("a")
	local g = w.entry("SojuGlass", "Glass", { FoodItem = "Soju" })
	eq(w.api.handPick(me, KEY, g.Name), true)
	local tool = carried(w, me).tool
	eq(select(2, toolsOf(w).drop(me)), R.Gone)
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

test("Eat and Feed are no hand rows (answers 7, 8): Remotes.Hand refuses them", function()
	eq(Eat.HAND[Hand.ACT.Eat], nil)
	eq(Eat.HAND[Hand.ACT.Feed], nil)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_acts: " .. table.concat(failed, "; "))
end
