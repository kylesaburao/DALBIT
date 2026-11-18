--!strict
-- The hand's pick, place, return and cut (part of Eat; phase 6b3-B2, brief 31; contracts C1 to C4): pure Luau on
-- EatHold's act context and a world of functions, no Roblox API, so the offline tests (tests/hand.luau) drive every rule,
-- a contested grab between two diners included. One thing in hand (C3): the held record is EatHold's, with the hand's
-- fields (hand, utensil, from, grill); the utensil follows the item (Hand.UTENSIL_FOR: the auto-swap at the tool rest
-- needs no act), and the scissors are a utensil held with nothing in hand. Before anything is lifted, the kind it
-- would be passes ctx.mayHold (the tools' carry limit, brief 37: refused Hand.REASON.HandsFull at the most). A lift goes into the hand through ctx.hold, so
-- EatFood's hook gives held food its bites (Kit.Food.Eat.Bites); a morsel's portion leaves its dish on the first bite.
--   Pick: an entry (HandRules.lift: whole, or one morsel, spoonful, strip, side or leaf off a dish that stays) or a grill
--     piece (HandRules.grillLift; it leaves the grill as a frozen Piece entry in the hand, HeldFrom its grill ref;
--     within Kit.Food.Eat.Reach of the diner, where the grill's at says it lies, else Reach); a
--     carried lift (a morsel laid on a plate) is the entry itself on the utensil (holdCarried), Held while in hand. A
--     target someone else holds snaps to the nearest free one like it within Kit.Food.Hand.SnapRadius of it, else the
--     grab misses (Missed). The entry must be within Kit.Food.Eat.Reach of the diner (HandRules.reaches), else Reach:
--     a tablet place's key can span a zone (ECLIPSE's booths), so a seat there reaches only what lies near it. A shared
--     dish with no portion left (dishes.portionsLeft 0: a plate after its portions, a stew pot out of spoonfuls) is
--     refused Gone by HandRules.check before anything is lifted (brief 37 answer 142). A strip off a platter goes only
--     on the grill, so its pick is refused Spot (the client ticks, as for a full spot) when the grill has no room for a
--     whole strip (cfg.stripSlots) or there is no grill: nothing is held that no spot takes.
--   Place: onto a spot that accepts the held kind and has room (Spots.room over the entries standing there; the grill's
--     room is its slots, C4: a held grill piece its own, a platter strip cfg.stripSlots, a side its class's, a side laid on a
--     plate and lifted again too, anything else one), at any table, whatever table the item came from (a setting's item, Settings/<key>, at its
--     own table only, else Spot): a whole item moves there (its Pivot the
--     spot's landing, its Spot the spot, its table the spot's); a morsel, side, wrap or leaf is laid there as a new entry
--     (the record's laid, where EatFood keeps its bites left); onto the Grill spot a strip off a platter goes on as a
--     strip, a side as a side, and a held grill piece back on where it is set (it cooks on, brief 74 item 34).
--   Return (right-click): back where it came from: a whole item's entry shows again where it stood, a dish's morsel goes
--     back to the dish, a grill piece back on the grill where it lay; the scissors back on the rest.
--   Settle (C3's standing; death and leaving too, through ctx.settle): a grill piece still in hand goes back on the grill
--     where it lay, as a Return; when the grill has no room for it (filled meanwhile) or is gone, its frozen
--     entry goes (warned), so nothing raw is left to pick. A lift whose held copy can't be made (mintPiece nil) puts
--     the piece back on the grill and misses.
--   Cut: the scissors at `at` (0..1 along the strip) on a grill piece (Grill.cut through FoodGrillHand).
--
--   EatHand.HAND                      the hand dispatch's rows for these acts: { [Hand.ACT] = { call, args } } (Eat.HAND)
--   EatHand.acts(ctx, world, rules, dishes?) -> HandActs   { handPick, handPlace, handReturn, handCut, utensilOf };
--       rules: { Hand, HandRules, Spots, cfg = { lift (HandRules.LiftCfg), snap (Kit.Food.Hand.SnapRadius), sideClass
--       (Kit.Food.Table.SideGrillClass), stripSlots (Kit.Food.Grill.Strip.Pieces: the grill slots a strip takes) }, grill = () -> FoodGrillHand's acts? (EatGrill.get) }; dishes: EatFood's
--       portionsLeft (without it no dish is judged empty at the pick)
-- Every act returns ok and, refused, a Hand.REASON. Types: HandWorld, Rules, Dishes, HandActs.
-- ModuleScript at ServerScriptService.DalbitFood.EatHand. Mirror of
-- studio/services/ServerScriptService/DalbitFood/EatHand.luau.
local EatHold = require("./EatHold")
local EatNames = require("./EatNames")

local HELD = EatNames.HELD

type Diner = any
type Entry = any
type Ctx = EatHold.Ctx
type Rec = EatHold.HeldRecord
-- what a pick makes, as HandRules.lift returns it (HandRules.Lift)
type Lift = { kind: string?, whole: boolean, utensil: string, carried: boolean }

-- a spot as the world reads it (TableItems.spotsOf's SpotInfo)
export type SpotInfo = { id: string, kind: string, capacity: number, pivot: any, size3: any }

export type HandWorld = {
	actor: (char: Diner) -> any,
	entryOf: (key: string, id: string) -> Entry?,
	holderOf: (entry: Entry) -> Diner?,
	isHeld: (entry: Entry) -> boolean,
	liftFacts: (entry: Entry) -> any,
	recipeOf: (entry: Entry) -> string?,
	classOf: (entry: Entry) -> string?, -- the grill Class a laid side entry carries
	item: (entry: Entry) -> string?,
	nearestFree: (entry: Entry, radius: number) -> Entry?,
	spotInfo: (key: string, spotId: string) -> SpotInfo?,
	standing: (key: string, spotId: string) -> number,
	landing: (spot: SpotInfo, at: any) -> any,
	hold: (char: Diner, entry: Entry) -> Entry?,
	holdTool: (char: Diner, source: Entry, utensil: string) -> Entry?,
	holdCarried: (char: Diner, entry: Entry, utensil: string) -> Entry?,
	mintPiece: (char: Diner, key: string, piece: any) -> Entry?,
	pieceOf: (entry: Entry) -> any,
	moveEntry: (key: string, entry: Entry, at: any, spotId: string) -> (), -- to the spot at key's table
	settingKey: (entry: Entry) -> string?, -- the table whose setting it is (a Settings/<key> entry), else nil
	layEntry: (key: string, kind: string, source: Entry, at: any, spotId: string) -> Entry?,
	consume: (entry: Entry) -> (),
	setHeld: (char: Diner, item: string?, kind: string?) -> (),
	setHand: (char: Diner, utensil: string?, from: string?) -> (),
	positionOf: (at: any) -> any,
	distanceTo: (char: Diner, at: any) -> number?, -- studs from the diner's root to a world point, nil without either
	warn: ((message: string) -> ())?, -- the game's warn (EatDrinkWorld's); without it nothing is said
}

export type Rules = {
	Hand: any,
	HandRules: any,
	Spots: any,
	cfg: {
		lift: any,
		snap: number,
		sideClass: { [string]: string },
		stripSlots: number,
		slotsOf: (cls: string) -> number,
	},
	grill: () -> any?,
}

-- the shared dishes' portion count (EatFood's FoodActs.portionsLeft): nil for an entry that is no shared dish
export type Dishes = { portionsLeft: (dish: Entry) -> number? }

export type HandActs = {
	handPick: (char: Diner, key: string, id: string, pieceId: string?) -> (boolean, string?),
	handPlace: (char: Diner, key: string, spotId: string, at: any?) -> (boolean, string?),
	handReturn: (char: Diner) -> (boolean, string?),
	handCut: (char: Diner, key: string, pieceId: string, at: number) -> (boolean, string?),
	utensilOf: (char: Diner) -> string,
}

local EatHand = {}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

-- the dispatch rows (Eat.HAND): the api function each act calls and the shapes of its arguments (HandServer decodes)
local ARG = EatNames.ARG
EatHand.HAND = table.freeze({
	Pick = { call = "handPick", args = { ARG.Key, ARG.Name, ARG.OptName } },
	Place = { call = "handPlace", args = { ARG.Key, ARG.Name, ARG.OptVector } },
	Return = { call = "handReturn", args = {} },
	Cut = { call = "handCut", args = { ARG.Key, ARG.Name, ARG.Number } },
})

function EatHand.acts(ctx: Ctx, world: HandWorld, rules: Rules, dishes: Dishes?): HandActs
	local Hand, HandRules, cfg = rules.Hand, rules.HandRules, rules.cfg
	local A, R, I, U = Hand.ACT, Hand.REASON, Hand.ITEM, Hand.UTENSIL
	local held = ctx.held
	local scissors: { [Diner]: boolean } = {}
	setmetatable(scissors, WEAK) -- weak-keyed, so a gone diner drops out
	local warned: { [string]: boolean } = {}

	local function warnOnce(reason: string, message: string)
		local say = world.warn
		if warned[reason] == nil and say ~= nil then
			warned[reason] = true
			say("EatHand: " .. message)
		end
	end

	local function legacy(kind: string): string
		if kind == I.Glass or kind == I.Cup then
			return HELD.Glass
		elseif kind == I.Bottle or kind == I.Water then
			return HELD.Bottle
		end
		return HELD.Food
	end

	local function utensilOf(char: Diner): string
		local rec = held[char]
		if rec ~= nil and rec.utensil ~= nil then
			return rec.utensil
		end
		return if scissors[char] == true then U.Scissors else U.Chopsticks
	end

	local function facts(char: Diner): any
		local rec = held[char]
		return {
			alive = ctx.world.alive(char),
			holding = if rec ~= nil then rec.hand else nil,
			utensil = utensilOf(char),
			class = nil,
			member = true,
			seatedHere = true,
			inReach = true,
		}
	end

	local function take(char: Diner, rec: Rec)
		scissors[char] = nil
		ctx.hold(char, rec)
		world.setHeld(char, rec.item, rec.hand)
		world.setHand(char, rec.utensil, rec.from)
		ctx.emit(char, A.Pick, rec.item)
	end

	local function grillPick(char: Diner, key: string, pieceId: string): (boolean, string?)
		local g, n = rules.grill(), tonumber(pieceId)
		local f = facts(char)
		local gf = if g ~= nil and n ~= nil then g.facts(key, n) else nil
		f.gone = g == nil or n == nil -- no grill wired (EatGrill unset) or no piece id
		f.taken = gf == nil -- the piece is off the grill: a tablemate took it a moment earlier
		local ok, why = HandRules.check(A.Pick, f)
		if not ok then
			return false, why
		end
		if g == nil or n == nil then
			return false, R.Gone -- HandRules.check refuses this as gone first
		end
		-- the piece within the diner's reach, as an entry's pick is
		if not HandRules.reaches(world.distanceTo(char, g.at(key, n)), ctx.cfg.Reach) then
			return false, R.Reach
		end
		local kind = HandRules.grillLift(gf)
		local mayHold, refused = ctx.mayHold(char, kind)
		if not mayHold then
			return false, refused
		end
		local actor = world.actor(char)
		local piece = g.lift(key, n, actor)
		if piece == nil then
			return false, R.Missed
		end
		local entry = world.mintPiece(char, key, piece)
		if entry == nil then
			-- no held copy (mintPiece warned): the piece goes back on where it lay
			if not g.land(key, piece, nil, actor) then
				warnOnce("mintLand", "a lifted " .. tostring(piece.cut) .. " could not go back on the grill at " .. key)
			end
			return false, R.Missed
		end
		take(char, {
			kind = legacy(kind),
			item = piece.cut,
			recipe = world.recipeOf(entry),
			model = entry,
			source = entry,
			bites = 0,
			hand = kind,
			utensil = Hand.utensilFor(kind),
			from = Hand.ref(key, pieceId),
			whole = true,
			grill = { key = key, piece = piece },
		})
		return true, nil
	end

	-- a strip off a platter (it goes on the grill only): 1 when the grill has room for a whole strip, else 0 (no grill
	-- included); nil for any other lift, which needs no grill room to be held
	local function stripRoom(key: string, lift: Lift): number?
		if lift.kind ~= I.Strip or lift.whole or lift.carried then
			return nil
		end
		local g = rules.grill()
		return if g ~= nil and g.room(key, cfg.stripSlots) then 1 else 0
	end

	local function handPick(char: Diner, key: string, id: string, pieceId: string?): (boolean, string?)
		if pieceId ~= nil then
			return grillPick(char, key, pieceId)
		end
		local f = facts(char)
		local entry = world.entryOf(key, id)
		-- held by another diner, or hidden in a hand (a wrap's contents: Held with no holder of its own)
		if entry ~= nil and world.isHeld(entry) and world.holderOf(entry) ~= char then
			-- contested: the nearest free one like it, else a missed grab
			local other = world.nearestFree(entry, cfg.snap)
			f.taken = other == nil
			entry = other or entry
		end
		f.gone = entry == nil
		f.portionsLeft = if entry ~= nil and dishes ~= nil then dishes.portionsLeft(entry) else nil
		local lift = if entry ~= nil then HandRules.lift(world.liftFacts(entry), cfg.lift) else nil
		f.room = if lift ~= nil then stripRoom(key, lift) else nil
		local ok, why = HandRules.check(A.Pick, f)
		if not ok then
			return false, why
		end
		-- the entry within the diner's reach: one key can span a zone's booths (Eclipse_1), so access alone is not enough
		if not HandRules.reaches(ctx.world.distance(char, entry), ctx.cfg.Reach) then
			return false, R.Reach
		end
		if lift == nil then
			return false, R.Spot
		end
		if lift.kind == nil then
			scissors[char] = true -- the scissors off the tool rest: a utensil, nothing held
			world.setHand(char, U.Scissors, nil)
			ctx.emit(char, A.Pick, nil)
			return true, nil
		end
		local mayHold, refused = ctx.mayHold(char, lift.kind)
		if not mayHold then
			return false, refused
		end
		local inHand
		if lift.carried then
			inHand = world.holdCarried(char, entry, lift.utensil)
		elseif lift.whole then
			inHand = world.hold(char, entry)
		else
			inHand = world.holdTool(char, entry, lift.utensil)
		end
		if inHand == nil then
			return false, R.Gone
		end
		take(char, {
			kind = legacy(lift.kind),
			item = world.item(entry),
			recipe = world.recipeOf(entry),
			model = inHand,
			source = entry,
			bites = 0,
			hand = lift.kind,
			utensil = lift.utensil,
			from = Hand.ref(key, id),
			whole = lift.whole,
		})
		return true, nil
	end

	-- the grill Class of a held side: its dish's (cfg.sideClass by recipe), else the Class a laid slice carries
	local function sideClassOf(rec: Rec): string?
		return cfg.sideClass[world.recipeOf(rec.source) or ""] or world.classOf(rec.source)
	end

	-- the slots a held record takes on the grill: a grill piece its own, a platter strip a whole strip's (as
	-- Grill.placeStrip needs), a side its class's (cfg.slotsOf), anything else one
	local function grillSlots(rec: Rec): number
		if rec.grill ~= nil then
			return rec.grill.piece.slots
		end
		if rec.hand == I.Strip then
			return cfg.stripSlots
		end
		local cls = sideClassOf(rec)
		return if cls ~= nil then cfg.slotsOf(cls) else 1
	end

	-- the room left on a spot for the held record: the grill's slots, else Capacity less what stands there
	local function room(key: string, spot: SpotInfo, rec: Rec): number
		if spot.kind == rules.Spots.KIND.Grill then
			local g = rules.grill()
			local slots = grillSlots(rec)
			return if g ~= nil and g.room(key, slots) then 1 else 0
		end
		return spot.capacity - world.standing(key, spot.id)
	end

	local function done(char: Diner, act: string, item: string?)
		ctx.finish(char)
		ctx.emit(char, act, item)
	end

	-- onto the grill: a held grill piece back on; a taken piece (a plate's) back on; a strip off a platter; a side
	local function onGrill(char: Diner, key: string, rec: Rec, at: any): (boolean, string?)
		local g = rules.grill()
		if g == nil then
			return false, R.Gone
		end
		local actor, pos = world.actor(char), world.positionOf(at)
		local ok, full
		-- a side laid on a plate and lifted again itself is no grill piece (nothing on its entry decodes to one): it goes on
		-- as a side of its class, its entry spent
		local laidSide = rec.grill == nil and rec.whole == true and rec.hand == I.Side
		if rec.grill ~= nil or (rec.whole == true and not laidSide) then
			local piece = if rec.grill ~= nil then rec.grill.piece else world.pieceOf(rec.source)
			if piece == nil then
				return false, R.Spot
			end
			ok, full = g.land(key, piece, pos, actor)
			if ok then
				world.consume(rec.source)
				rec.model, rec.grill = nil, nil
			end
		elseif rec.hand == I.Strip then
			ok, full = g.placeStrip(key, rec.source, pos, actor)
		else
			local cls = sideClassOf(rec)
			if cls == nil then
				return false, R.Spot
			end
			ok, full = g.placeSide(key, rec.source, cls, pos, actor)
			if ok and laidSide then
				world.consume(rec.source)
				rec.model = nil
			end
		end
		if not ok then
			return false, if full then R.Spot else R.Gone
		end
		done(char, A.Place, rec.item)
		return true, nil
	end

	local function handPlace(char: Diner, key: string, spotId: string, at: any?): (boolean, string?)
		local f = facts(char)
		local rec = held[char]
		local spot = world.spotInfo(key, spotId)
		f.spotKind = if spot ~= nil then spot.kind else nil
		f.room = if spot ~= nil and rec ~= nil then room(key, spot, rec) else 0
		local ok, why = HandRules.check(A.Place, f)
		if not ok or rec == nil or spot == nil then
			return false, why or R.Spot
		end
		-- a setting's item (the place glass, the rice bowl) goes down at its own table only: Setting clears it there
		local home = if rec.whole == true then world.settingKey(rec.source) else nil
		if home ~= nil and home ~= key then
			return false, R.Spot
		end
		local landing = world.landing(spot, at)
		if spot.kind == rules.Spots.KIND.Grill then
			return onGrill(char, key, rec, landing)
		end
		if rec.whole == true then
			world.moveEntry(key, rec.source, landing, spot.id)
		else
			local laid = world.layEntry(key, rec.hand :: string, rec.source, landing, spot.id)
			if laid == nil then
				return false, R.Gone
			end
			rec.laid = laid
		end
		rec.grill = nil
		done(char, A.Place, rec.item)
		return true, nil
	end

	-- a held grill piece back on the grill where it lay: its frozen entry goes; false when the grill can't
	-- take it (full, or no grill)
	local function backOnGrill(char: Diner, rec: Rec): boolean
		local grill = rec.grill
		if grill == nil then
			return true
		end
		local g = rules.grill()
		if g == nil or not g.land(grill.key, grill.piece, nil, world.actor(char)) then
			return false
		end
		world.consume(rec.source)
		rec.model, rec.grill = nil, nil
		return true
	end

	-- the hand ends without a place (ctx.settle): a grill piece goes back on the grill, else its entry goes
	table.insert(ctx.onSettle, function(char: Diner, rec: Rec)
		local grill = rec.grill
		if grill == nil or backOnGrill(char, rec) then
			return
		end
		warnOnce(
			"settleFull",
			"a lifted " .. tostring(rec.item) .. " has no room on the grill at " .. grill.key .. ": it goes"
		)
		world.consume(rec.source)
		rec.model, rec.grill = nil, nil
	end)

	local function handReturn(char: Diner): (boolean, string?)
		local rec = held[char]
		if rec == nil then
			if scissors[char] == true then
				scissors[char] = nil
				world.setHand(char, nil, nil)
				ctx.emit(char, A.Return, nil)
				return true, nil
			end
			return false, R.Gone
		end
		if not backOnGrill(char, rec) then
			return false, R.Spot -- the grill filled since: the piece stays in hand
		end
		done(char, A.Return, rec.item)
		return true, nil
	end

	local function handCut(char: Diner, key: string, pieceId: string, at: number): (boolean, string?)
		local f = facts(char)
		local g, n = rules.grill(), tonumber(pieceId)
		f.gone = g == nil or n == nil or g.facts(key, n) == nil
		local ok, why = HandRules.check(A.Cut, f)
		if not ok then
			return false, why
		end
		if g == nil or n == nil then
			return false, R.Gone -- HandRules.check refuses this as gone first
		end
		local cut = g.cut(key, n, at, world.actor(char))
		if not cut then
			return false, R.Spot
		end
		ctx.emit(char, A.Cut, nil)
		return true, nil
	end

	return {
		handPick = handPick,
		handPlace = handPlace,
		handReturn = handReturn,
		handCut = handCut,
		utensilOf = utensilOf,
	}
end

return table.freeze(EatHand)
