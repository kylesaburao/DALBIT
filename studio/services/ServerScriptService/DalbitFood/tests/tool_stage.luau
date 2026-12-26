-- The stand-in world the food and drink tools' offline tests share (tool_acts, tool_drops): Eat.core on a world of
-- plain tables with the hand's rules and the tools' values, a player at the table, and the tools it made. Not a suite
-- itself (no run line); each test file requires it. The values are the tests' own (not Kit's).
local Eat = require("../Eat")
local EatFood = require("../EatFood")
local EatHandWorld = require("../EatHandWorld")
local PourRules = require("../PourRules")
local Stew = require("../../../ReplicatedStorage/DalbitFood/Stew")
local Rules = require("../../../ReplicatedStorage/DalbitFood/FoodActRules")
local GrillModel = require("../../../ReplicatedStorage/DalbitFood/Grill")
local Interact = require("../../../ReplicatedStorage/DalbitFood/Interact")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local HandRules = require("../../../ReplicatedStorage/DalbitFood/HandRules")
local Spots = require("../../../ReplicatedStorage/DalbitFood/Spots")
local ToolRules = require("../../../ReplicatedStorage/DalbitFood/ToolRules")
local BiteRules = require("../../../ReplicatedStorage/DalbitFood/BiteRules")
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local WrapRules = require("../../../ReplicatedStorage/DalbitFood/WrapRules")
local MAX = 3
-- the hands a stand-in grip and pose take (the stand-in owner's leftHanded flag picks)
local SIDE = table.freeze({ Right = "Right", Left = "Left" })
local CFG = {
	Reach = 10,
	ToastRange = 10,
	Piece = "Piece",
	Gaps = { pick = 0.5, bite = 1, sip = 1, pour = 1, toast = 5, drop = 0.5, grill = 0.3, pourBegin = 0.5, swig = 1 },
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
-- eating with depth (brief 74): the wrap's ingredient map, the dipping dish (its wells' centres at -1 and +1 along the
-- Dip spot, each 1 across); a stand-in entry is PERFECT by its own Perfect flag
local DEPTH = {
	Ingredients = {
		Items = { Brisket = "Brisket", Samgyeopsal = "PorkBelly" },
		Sides = { Garlic = "Garlic" },
		Banchan = { "Kimchi", "Spinach" },
	},
	Dish = { R = 1, Bridge = 1, OilR = 0.5, MoundR = { 0.5 } },
	-- the grill's classes as BiteRules.grade reads them: a cut done at 10 s, perfect for 5 s more, burnt 20 s on
	Grill = {
		Classes = { Cut = { Kind = "Cut", DoneAt = 10, DoneWindow = 5 } },
		CharDelay = 20,
	},
}
local LAY_NAMES = {
	A = { FoodKind = "FoodKind", FoodItem = "FoodItem", Food = "Food", Class = "Class" },
	spot = Spots.ATTR.Spot,
	item = Hand.ENTRY.Item,
	sideClass = { GarlicDish = "Garlic", MushroomPlate = "Mushroom", Banchan = "Kimchi" },
}
local KIT = {
	Food = {
		Eat = {
			Piece = "Piece",
			Bites = { Default = 2, Wrap = 3, Rice = 5 },
			-- two portions a banchan dish, so one morsel's portion shows on its level
			Portions = { Dish = { Banchan = 2, Plate = 6, Side = 6, Stew = 8 }, LeftAttribute = "DishLeft" },
		},
		Hand = { Gaps = { Pick = 0.25, Eat = 1, Feed = 1, Dip = 0.4, Wrap = 0.5, Return = 0.25, Place = 0.25 } },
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

-- the stand-in world: an entry { attrs, key, pos, holder, Name, Parent }, key nil once carried (carried = its owner);
-- a spot { id, kind, capacity }; a Tool { carried, attrs }; a player's character { name, player, owner, seat }
local function newWorld(grillOverride)
	local w = {
		clock = 0,
		noTools = false,
		carryFails = false,
		noPark = false,
		noDrop = false,
		landing = nil,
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
		seated = {},
		toasts = {},
	}
	local world: any = {}
	function world.spawn(fn, ...)
		fn(...)
	end
	-- a held pour's ticks: queued until w.tick runs the ones due by w.clock
	w.timers = {}
	function world.delay(seconds, fn)
		table.insert(w.timers, { at = w.clock + seconds, fn = fn })
	end
	function w.tick()
		local due = w.timers
		w.timers = {}
		for _, t in due do
			if t.at <= w.clock then
				t.fn()
			else
				table.insert(w.timers, t)
			end
		end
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
	-- ToolWorld's: the sips a full glass of the entry's drink gives, or a bottle tool's swigs from full
	function world.sipsOf(e, kind)
		if ToolRules.isBottle(kind) then
			return ToolRules.swigsFor(PourRules.byRecipe(CFG.Pour.BottleShots, e.attrs.Recipe), CFG.Pour.SwigShots)
		end
		local key = PourRules.sipsKey(e.attrs.Recipe, e.attrs.FoodItem, CFG.Pour.WaterItem, CFG.WaterSips)
		return ToolRules.sipsFor(key, CFG.Sips)
	end
	function world.refOf(e)
		return e.Name
	end
	function world.ref(a, b)
		return a .. Hand.SEP .. b
	end
	function world.drink(_c, info)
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
	-- the toast's seats at a table (w.seated[key], each seat its occupant) and the diners near a standing toaster
	function world.seats(key)
		return w.seated[key] or {}
	end
	function world.occupant(seat)
		return seat
	end
	function world.near()
		return {}
	end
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
	function world.spot(_key, id)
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
			kimchi = e.attrs.Kimchi == true,
			laid = e.attrs[Hand.ENTRY.Item],
		}
	end
	function world.nearestFree()
		return nil
	end
	function world.spotInfo(_key, id)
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
	function world.mintPiece(c, _key, piece)
		local e = w.entry("Piece", "Piece", { Frozen = true, FoodItem = piece.cut })
		e.piece = piece
		e.holder = c
		return e
	end
	function world.classOf(e)
		return e.attrs.Class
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
	-- the hand a grip or the hold pose takes, read from the owner at each call as ToolWorld reads LEFT-HANDED
	local function side(c)
		return if c.owner ~= nil and c.owner.leftHanded == true then SIDE.Left else SIDE.Right
	end
	-- a grip: the copy's one weld (c.weld, replaced as gripModel replaces its weld) at that hand, counted (c.grips)
	function world.grip(c, carried)
		if c.noHand then
			return false
		end
		carried.entry.holder = c
		c.gripped = carried
		c.weld = side(c)
		c.grips = (c.grips or 0) + 1
		return true
	end
	function world.letGo(c, entry)
		entry.holder = nil
		c.gripped = nil
		c.weld = nil
	end
	-- the pose on or off, and the side's pose playing (c.poseSide), each start counted (c.poseStarts)
	function world.holdPose(c, on)
		c.pose = on
		c.poseSide = if on then side(c) else nil
		c.poseStarts = (c.poseStarts or 0) + (if on then 1 else 0)
	end
	function world.unequip(c)
		c.equipped = nil
	end
	function world.equip(c, tool)
		c.equipped = tool
		return true
	end
	-- a Tool out on the character: equipped there and not destroyed; a destroyed one is gone
	function world.toolOut(c, tool)
		return c.equipped == tool and tool.gone ~= true
	end
	function world.backpackOf(owner)
		return owner.char
	end
	function world.currentTool(owner, tool)
		return tool.gone ~= true and tool.character == owner.char
	end
	function world.retryTool(callback)
		world.delay(0, callback)
	end
	function world.toolAlive(tool)
		return tool.gone ~= true
	end
	-- the seated tools (ToolWorld's in the game): a seat Tool a plain table named its gear; its model at the hand is
	-- c.seatGripped (the Tool gripped), let go to nil
	function world.makeSeat(owner, gear)
		return { Name = gear, gear = gear, owner = owner, attrs = {} }
	end
	function world.dressSeat()
		return true
	end
	function world.takeSeat(tool)
		tool.gone = true
	end
	function world.gripSeatTool(c, tool)
		c.seatGripped = tool
		return true
	end
	function world.letGoSeatTool(c, tool)
		if c.seatGripped == tool then
			c.seatGripped = nil
		end
	end
	function world.stowFood(c)
		return c.StowFood == true
	end
	function world.syncTool(carried, left, total, fill, empty)
		local tool = carried.tool
		if tool ~= nil then
			tool.attrs.left, tool.attrs.total, tool.attrs.fill, tool.attrs.empty = left, total, fill, empty
		end
	end
	function world.result(owner, seq, ok, why)
		table.insert(w.results, { owner = owner, seq = seq, ok = ok, why = why })
	end
	-- the carried folder: a whole entry moved (a setting's copied, its own left hidden); a laid-style entry made.
	-- w.carryFails: the move fails (CarriedItems.carry's nil: no parent, or the rehome failed)
	function world.carry(owner, e)
		if w.carryFails == true then
			return nil
		end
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
	function world.mint(owner, kind, source, wrapped)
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
		-- CarriedItems' wrap write: each content's facts read off the stand-in entry
		if wrapped ~= nil then
			local items = {}
			for _, c in wrapped do
				local frozen = c.attrs.Frozen == true
				table.insert(items, {
					src = {
						kind = if frozen then Hand.ITEM.Piece else c.attrs[Hand.ENTRY.Item],
						item = c.attrs.FoodItem,
						class = c.attrs.Class,
						food = c.attrs.Food,
					},
					sauce = c.attrs[EatDepthNames.ATTR.Sauce],
					perfect = c.attrs.Perfect == true,
				})
			end
			local made = WrapRules.wrapAttrs(items, DEPTH.Ingredients)
			for k, v in made do
				e.attrs[k] = v
			end
		end
		return e
	end
	-- CarriedItems' depth: the well under a point (at: studs along the Dip spot) and a piece's grade (its Class and
	-- CookSecs, judged on DEPTH.Grill)
	local function bitePiece(e)
		return {
			class = e.attrs.Class or "",
			secs = e.attrs.CookSecs or 0,
		}
	end
	world.depth = {
		sauceAt = function(_spot, at)
			return WrapRules.sauceAt(at, DEPTH.Dish)
		end,
		grade = function(e)
			local piece = if e.attrs.Frozen == true then bitePiece(e) else nil
			return BiteRules.toolGrade(piece, DEPTH.Grill)
		end,
	}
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
	-- ToolWorld's dress: a piece's Tool shows its grade (Grade), any other item's none
	local function dressGrade(tool, carried)
		tool.attrs.Grade = nil
		if carried.kind == Hand.ITEM.Piece then
			tool.attrs.Grade = world.depth.grade(carried.entry)
		end
	end
	function world.makeTool(carried)
		if w.noTools then
			return nil
		end
		local tool = { carried = carried, attrs = {}, character = carried.owner.char }
		dressGrade(tool, carried)
		table.insert(w.tools, tool)
		return tool
	end
	function world.retool(tool, carried)
		tool.carried = carried
		tool.dressed = (tool.dressed or 0) + 1
		dressGrade(tool, carried)
		return true
	end
	function world.dropTool(tool)
		tool.gone = true
	end
	-- the drops' (ToolDrop's and CarriedItems' in the game): a parked entry is out of its carried folder; a loose item
	-- lands at w.landing (a point { key }: the table it is at, or none), unless w.noDrop; a spill lies where spillAt
	-- is given, its key the point's
	w.loose, w.spills, w.jobs, w.noted, w.spilled = {}, {}, {}, {}, {}
	function world.park(e)
		if w.noPark then
			return false
		end
		e.carried, e.dropped = nil, true
		return true
	end
	function world.dropItem(c, carried, spills)
		if w.noDrop then
			return false, nil
		end
		if spills then
			carried.entry.attrs.Fill = 0
		end
		table.insert(w.loose, { by = c, carried = carried, spills = spills })
		return true, w.landing
	end
	-- where a spilled bottle would land: w.landing, as a loose item's
	function world.spillPoint(c, carried)
		table.insert(w.spilled, { by = c, carried = carried })
		return w.landing
	end
	function world.spillAt(at)
		local s = { at = at, attrs = {} }
		table.insert(w.spills, s)
		return s, at.key
	end
	function world.postJob(kind, key, spot)
		local id = "job" .. (#w.jobs + 1)
		table.insert(w.jobs, { kind = kind, key = key, spot = spot, id = id })
		return id
	end
	function world.noteSpill(c)
		table.insert(w.noted, c)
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
	function grill.facts(_key, id)
		local p = w.pieces[id]
		return if p ~= nil then { side = false, done = p.done == true } else nil
	end
	-- the seated tools' grill check (ToolSeats' hasGrill): no grill room, so a seat gives the CHOPSTICKS alone
	function grill.capacity()
		return 0
	end
	function grill.at()
		return 0
	end
	function grill.lift(_key, id)
		local p = w.pieces[id]
		w.pieces[id] = nil
		return p
	end
	function grill.room(_key, slots)
		return w.used + slots <= w.slots
	end
	function grill.land(_key, piece, at, actor)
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
		start = function(_, members)
			table.insert(w.toasts, members)
		end,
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
				stripSlots = w.slots,
				slotsOf = function()
					return 1
				end,
				sideClass = LAY_NAMES.sideClass,
			},
			grill = function()
				return grillOverride or grill
			end,
		},
	})
	w.tools = {}
	w.world = world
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

return {
	sideClass = LAY_NAMES.sideClass,
	newWorld = newWorld,
	player = player,
	toolsOf = toolsOf,
	carried = carried,
	KEY = KEY,
	MAX = MAX,
	CFG = CFG,
	SIDE = SIDE,
	DEPTH = DEPTH,
}
