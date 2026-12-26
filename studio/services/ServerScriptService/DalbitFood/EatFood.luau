--!strict
-- Eating (part of Eat; phase 6b1, brief 31 B0 and B3; brief 22 item 43; docs/detail-notes/6b/interfaces.md "6b3" C2,
-- C3 and C6): pure Luau on EatHold's act context, no Roblox API. The legacy bite of the Act remote, and the hand's food
-- acts, each with the rules of FoodActRules and the rate of Kit.Food.Hand.Gaps by Hand.ACT (the legacy bite's is
-- Interact's):
-- - every food is several bites (brief 31, the user: "I want all food to support multi bite"): a held food gives
--   Kit.Food.Eat.Bites by its Hand.ITEM kind (a grill strip's piece that many times its Grill.portions: an uncut strip
--   takes more bites, brief 74 item 33), set as it goes into the hand (EatHold's ctx.hold) and shown as
--   Hand.ATTR.BitesLeft. Each bite (FoodActRules.biteStep) is one SipAt on the eater, so one MEAL bite, lowers
--   BitesLeft and trims the held food to its bites left (EatHeldModel's trimHeld) until the last empties the hand. A
--   piece, a side or a leaf held whole, and a wrap with all it holds, are gone on the last bite; a morsel off a shared
--   dish takes one portion of it on its first bite (once a hold, however it goes back), which the dish shows by its
--   Level and its share left (FoodActRules.portionShown, Kit.Food.Eat.Portions.LeftAttribute), a step every portion; a
--   rice bowl is lifted whole, shows its bites by its Level, then goes back to its spot empty (an empty stays on the
--   table for the next visit to take). Each bite's act goes to Eat.onAct's listeners with an EatHold.ActInfo (infoOf):
--   the kind, whether it is the item's first bite, a frozen piece's grade (world.depth, CarriedItems' read) and a
--   wrap's contents, sauce and PERFECT flag, read before the last bite consumes the source.
-- - bite: the legacy Act remote's bite (Interact's check and rate), the same bite as eat.
-- - eat: the held food to your own mouth, one bite. A drink is refused with FoodActRules.WHY.Drink: its Eat is a sip.
-- - feed: the same bite into another diner's mouth, at your table or within Kit.Food.Eat.Reach; it just happens.
-- - half-eaten: a food put back with bites left (Place, Return, drop, standing) keeps them on the entry it lands as
--   (Hand.ATTR.EntryBitesLeft: a laid entry, or its own when held whole); the next pick resumes from them, trimmed.
-- - dip: the held piece or wrap touched to a Dip spot is Dipped (Hand.ATTR.Dipped) until it is eaten or goes back
--   (a drop, Return or Place clears it, and a wrap).
-- - wrap: a leaf on a Plate spot clicked with an empty hand folds with what stands on that spot (FoodActRules
--   .wrapContents) into a held Wrap (Hand.ATTR.Wrap, the contents' item keys; its hand kind Hand.ITEM.Wrap); the leaf
--   and its contents are hidden while held and show again if the wrap goes back without being eaten (restore), or go
--   when the hand's Place lays it on a plate as one Wrap entry.
-- - spoon: a spoonful off the table's stew pot (Stew, Kit.Food.Stew), taken as it is spooned and held on the spoon
--   (world.holdFood with Hand.utensilFor(Hand.ITEM.Spoonful), as the hand's pick holds it); a spoonful lifted off
--   the pot any other way takes one as a morsel takes its portion. A pot that needs clearing posts ClearPot once.
-- - stand: the held food goes back to its spot as its holder stands; a drink stays in the hand (C3), and so does a
--   carried tool (brief 37 answer 76).
-- - scrapped: after a place onto a Scrap spot, a full dish (no room, Spots.room) posts EmptyScrap.
-- - jobDone: FoodBus.JobDone's job: EmptyScrap removes the scrap dish's entries, ClearPot the pot.
-- Jobs go to FoodBus.postJob (C6) when the bus has it; until then each post warns once per kind and table.
--
--   EatFood.SHARED                       the ReplicatedStorage.DalbitFood modules EatFood.deps loads
--   EatFood.deps(load, Kit, bus?, warn) -> Deps   load(name) requires a SHARED module; bus is FoodBus (postJob, C6)
--   EatFood.acts(ctx, world, deps?) -> FoodActs   world is the FoodWorld (Eat.core's world); deps is EatFood.deps'
--       (every bite needs them and asserts them; without them nothing held gets bites)
--   FoodActs: bite(char), eat(char), feed(char, diner), dip(char, key, spotId), wrap(char, leaf), spoon(char, pot),
--       stand(char), restore(char), scrapped(key, spotId) -> posted, stewStep(pot) -> posted, jobDone(job) -> removed;
--       the acts return ok, why? (why a Hand.REASON, FoodActRules.WHY or EatNames.WHY); and for the tools (brief 37):
--       takeWrap(char) -> { Entry }? (the held wrap's hidden contents, given up: a carried wrap is made of them, so
--       restore no longer shows them) and takePortion(dish) -> boolean (one portion of a shared dish taken now, as a
--       morsel's first bite takes it: a stew pot's spoonful, a mushroom plate's piece (Pieces), else one of the dish's
--       Kit.Food.Eat.Portions; false only when the dish has none left or is gone, true for an entry that is no shared
--       dish) and portionsLeft(dish) -> number? (what takePortion would count, read only: a pot's whole spoonfuls, none
--       once scorched; nil for an entry that is no shared dish, a dish counted in pieces that shows none, or a gone one;
--       EatHand's pick refuses a dish at 0, HandRules.check). A wrap or a spoonful passes ctx.mayHold before anything is
--       taken.
-- Types: FoodWorld, FoodActs, Deps, Bus, Job, Spot.
-- Values: cfg (Kit.Food.Eat) Piece and Reach, and Levels (Kit.Food.Models.Levels); Kit.Food.Eat Bites and Portions
-- (with its LeftAttribute); Kit.Food.Table.PiecesAttribute; Kit.Food.Hand.Gaps; Kit.Food.Stew; Kit.Food.Grill (Grill.portions).
local EatHold = require("./EatHold")
local EatNames = require("./EatNames")
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")

local ACT, HELD, KIND, WHY = EatNames.ACT, EatNames.HELD, EatNames.KIND, EatNames.WHY
-- the warnOnce key of a bite with no held model to trim (once a server: it is the world's fault, not a diner's)
local TRIM_WARNING = "trimHeld"

type Diner = EatHold.Diner
type Entry = EatHold.Entry
type Ctx = EatHold.Ctx
type HeldRecord = EatHold.HeldRecord

-- the shared modules (ReplicatedStorage.DalbitFood), typed from their files
type Rules = typeof(require("../../ReplicatedStorage/DalbitFood/FoodActRules"))
type HandNames = typeof(require("../../ReplicatedStorage/DalbitFood/Hand"))
type StewModel = typeof(require("../../ReplicatedStorage/DalbitFood/Stew"))
type GrillModel = typeof(require("../../ReplicatedStorage/DalbitFood/Grill"))
type Portions = { Dish: { [string]: number } }
type Names = {
	Piece: string,
	Food: string,
	Glass: string,
	Bottle: string,
	Stew: string,
	Leaf: string,
	Dish: { [string]: boolean },
}
type Act = (char: Diner) -> (boolean, string?)

-- a spot record (Spots.Spot)
export type Spot = {
	id: string,
	kind: string,
	centre: { x: number, z: number },
	size: { x: number, z: number },
	capacity: number,
}
-- FoodBus' side the acts use (C6)
export type Bus = { postJob: ((kind: string, key: string, spotId: string?) -> number?)? }
-- FoodBus.JobDone's payload
export type Job = { kind: string, key: string, spot: string?, id: number? }
export type Deps = {
	Hand: HandNames,
	Rules: Rules,
	Spots: any, -- Spots (KIND, room); any: its typeof pulls its own analyze diagnostics in
	Stew: StewModel,
	gaps: { [string]: number },
	bites: { [string]: number },
	-- a grill piece entry's bite-sized pieces (Grill.portions of its decoded attributes), nil for any other entry
	portionsOf: (attrs: { [string]: any }) -> number?,
	portions: Portions,
	leftAttr: string, -- Kit.Food.Eat.Portions.LeftAttribute: a dish's share left
	piecesAttr: string, -- Kit.Food.Table.PiecesAttribute: a mushroom plate's slices left
	stew: { Spoonfuls: number, LossEvery: number, WaterAdds: number },
	names: Names,
	bus: Bus?,
	warn: (message: string) -> (),
}

-- the world functions eating reads, beside EatHold's
export type FoodWorld = {
	now: () -> number,
	alive: (char: Diner) -> boolean,
	seatKey: (char: Diner) -> string?,
	tableOf: (entry: Entry) -> string?,
	kindOf: (entry: Entry) -> string?,
	holderOf: (entry: Entry) -> Diner?,
	item: (entry: Entry) -> string?,
	recipeOf: (entry: Entry) -> string?,
	level: (entry: Entry) -> string?,
	setLevel: (entry: Entry, level: string) -> (),
	setSipAt: (char: Diner, t: number, source: Entry) -> (),
	consume: (entry: Entry) -> (),
	holdFood: (char: Diner, source: Entry, utensil: string?, kind: string?) -> Entry?, -- a Hand.UTENSIL; its Hand.ITEM
	setHeld: (char: Diner, item: string?, kind: string?) -> (),
	-- the bites (EatHeldModel's in the game): C3's BitesLeft, the held food trimmed to a scale of its full size and its
	-- bites left (a meshed food shows that bite stage), a held dish's copy at a level
	setBitesLeft: (char: Diner, left: number?) -> (),
	trimHeld: (char: Diner, scale: number, left: number) -> boolean,
	heldLevel: (entry: Entry, level: string) -> (),
	keepBites: (entry: Entry, left: number?) -> (),
	keptBites: (entry: Entry) -> number?,
	-- the hand's (EatFoodWorld's in the game)
	apart: (a: Diner, b: Diner) -> number?,
	atTable: (char: Diner, key: string) -> boolean,
	spot: (key: string, spotId: string) -> Spot?,
	spotOf: (entry: Entry) -> string?,
	entriesOf: (key: string) -> { Entry },
	idOf: (entry: Entry) -> string,
	hide: (entry: Entry, hidden: boolean) -> (),
	hidden: (entry: Entry) -> boolean,
	attrs: (entry: Entry) -> { [string]: any },
	setAttrs: (entry: Entry, attrs: { [string]: any }) -> (),
	setDipped: (char: Diner, dipped: boolean) -> (),
	setWrap: (char: Diner, wrap: string?) -> (),
	-- a carried piece's grade (CarriedItems.depth, set by ToolWorld): nil until set, then a bite's ActInfo has no grade
	depth: {
		grade: (entry: Entry) -> string?,
	}?,
}
export type FoodActs = {
	bite: Act,
	eat: Act,
	feed: (char: Diner, diner: Diner) -> (boolean, string?),
	dip: (char: Diner, key: string, spotId: string) -> (boolean, string?),
	wrap: (char: Diner, leaf: Entry) -> (boolean, string?),
	spoon: (char: Diner, pot: Entry) -> (boolean, string?),
	stand: Act,
	restore: (char: Diner) -> (),
	scrapped: (key: string, spotId: string) -> boolean,
	stewStep: (pot: Entry) -> boolean,
	jobDone: (job: Job) -> number,
	takeWrap: (char: Diner) -> { Entry }?,
	takePortion: (dish: Entry) -> boolean,
	portionsLeft: (dish: Entry) -> number?,
}

-- what the wrap adds to a held record: its hidden contents
type Extra = { rec: HeldRecord, wrap: { Entry } }
-- the state and helpers one EatFood.acts shares with its act builders
type Shared = {
	ctx: Ctx,
	world: FoodWorld,
	need: () -> Deps,
	cfg: EatHold.Cfg,
	portioned: { [HeldRecord]: boolean }, -- the holds whose portion is taken: one portion a hold
	extras: { [Diner]: Extra },
	potPosted: { [Entry]: boolean },
	rate: (char: Diner, act: string) -> boolean,
	kindOf: (rec: HeldRecord?) -> string?,
	extraOf: (char: Diner) -> Extra?,
	restore: (char: Diner) -> (),
	clearHand: (char: Diner) -> (),
	post: (kind: string, key: string, spotId: string?) -> boolean,
	warnOnce: (key: string, message: string) -> (),
}

local EatFood = {}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

EatFood.SHARED = table.freeze({
	Hand = "Hand",
	Spots = "Spots",
	Stew = "Stew",
	Rules = "FoodActRules",
	FoodModels = "FoodModels",
	Grill = "Grill",
})

function EatFood.deps(load: (name: string) -> any, Kit: any, bus: Bus?, warnFn: (message: string) -> ()): Deps
	local E = Kit.Food.Eat
	local Rules = load(EatFood.SHARED.Rules)
	local bitesOk, bitesWhy = Rules.checkBites(E.Bites)
	assert(bitesOk, "EatFood: Kit.Food.Eat.Bites: " .. tostring(bitesWhy))
	local leftAttr, piecesAttr = E.Portions.LeftAttribute, Kit.Food.Table.PiecesAttribute
	assert(type(leftAttr) == "string", "EatFood: Kit.Food.Eat.Portions.LeftAttribute is not a name")
	assert(type(piecesAttr) == "string", "EatFood: Kit.Food.Table.PiecesAttribute is not a name")
	local Grill: GrillModel = load(EatFood.SHARED.Grill)
	local grillCfg = Kit.Food.Grill
	local dish: { [string]: boolean } = {}
	for kind in E.Portions.Dish do
		dish[kind] = true
	end
	return {
		Hand = load(EatFood.SHARED.Hand),
		Rules = Rules,
		Spots = load(EatFood.SHARED.Spots),
		Stew = load(EatFood.SHARED.Stew),
		gaps = Kit.Food.Hand.Gaps,
		bites = E.Bites,
		portionsOf = function(attrs: { [string]: any }): number?
			local piece = Grill.decode(attrs)
			return if piece ~= nil then Grill.portions(piece, grillCfg) else nil
		end,
		portions = E.Portions,
		leftAttr = leftAttr,
		piecesAttr = piecesAttr,
		stew = Kit.Food.Stew,
		names = {
			Piece = E.Piece,
			Food = HELD.Food,
			Glass = HELD.Glass,
			Bottle = HELD.Bottle,
			Stew = KIND.Stew,
			Leaf = load(EatFood.SHARED.FoodModels).NAME.Leaf,
			Dish = table.freeze(dish),
		},
		bus = bus,
		warn = warnFn,
	}
end

-- ---------------------------------------------------------------- portions

-- the pot's Stew state from its attributes; a pot with a Level only (as laid) is as full as its Level shows, as of now
local function potOf(s: Shared, d: Deps, pot: Entry): any
	local decoded = d.Stew.decode(s.world.attrs(pot))
	if decoded ~= nil then
		return decoded
	end
	local p = d.Stew.new(s.world.now(), d.stew)
	local level = s.world.level(pot)
	if level ~= nil then
		p.level = (1 - d.Rules.eatenAt(s.cfg.Levels, level)) * d.stew.Spoonfuls
	end
	return p
end

-- the pot's state written back, and its ClearPot posted once when it is due
local function potCheck(s: Shared, d: Deps, pot: Entry, p: any): boolean
	local world, now = s.world, s.world.now()
	local events = d.Stew.step(p, now, d.stew)
	world.setAttrs(pot, d.Stew.encode(p))
	local due = #events > 0 or d.Stew.needsClear(p, now, d.stew)
	local key = world.tableOf(pot)
	if not due or s.potPosted[pot] == true or key == nil then
		return false
	end
	local posted = s.post(d.Rules.JOB.ClearPot, key, world.spotOf(pot))
	s.potPosted[pot] = posted
	return posted
end

-- one spoonful off the pot (the Stew model's count): its level and Level written back, its ClearPot posted when due;
-- false when it has none to give (empty or scorched)
local function spoonOff(s: Shared, d: Deps, pot: Entry): boolean
	local world, now = s.world, s.world.now()
	local p = potOf(s, d, pot)
	if not d.Stew.spoon(p, now, d.stew) then
		potCheck(s, d, pot, p)
		return false
	end
	world.setLevel(pot, d.Rules.levelFor(s.cfg.Levels, 1 - d.Stew.fill(p, now, d.stew)))
	potCheck(s, d, pot, p)
	return true
end

-- a dish counted in pieces (a mushroom plate: Pieces, no Level) gives one; false when none is left
local function takePiece(s: Shared, d: Deps, dish: Entry, pieces: any): boolean
	if type(pieces) ~= "number" then
		s.warnOnce("noPortions", "a shared dish shows no Level or Pieces: a portion is taken without showing")
		return true
	elseif pieces <= 0 then
		return false
	end
	s.world.setAttrs(dish, { [d.piecesAttr] = pieces - 1 })
	return true
end

-- one portion of a shared dish: a stew pot's spoonful, a mushroom plate's piece, else one of its Portions, shown by
-- its Level and its share left; the last leaves it empty, an empty to clear. False when it has none left; true for an
-- entry that is no shared dish (a basket's leaf), which gives without counting
local function takePortion(s: Shared, d: Deps, source: Entry): boolean
	local world = s.world
	local kind = world.kindOf(source)
	if kind == d.names.Stew then
		return spoonOff(s, d, source)
	end
	local portions = d.Rules.dishPortions(kind, d.portions)
	if portions == nil then
		return true
	end
	local attrs = world.attrs(source)
	local level = world.level(source)
	if level == nil then
		return takePiece(s, d, source, attrs[d.piecesAttr])
	end
	-- a share that disagrees with the Level (a dish seen first, a refill) counts from the Level
	local left = d.Rules.portionsLeft(s.cfg.Levels, portions, level, attrs[d.leftAttr])
	if left <= 0 then
		return false
	end
	local after, share = d.Rules.portionShown(s.cfg.Levels, portions, left - 1)
	world.setAttrs(source, { [d.leftAttr] = share })
	if after ~= level then
		world.setLevel(source, after)
	end
	return true
end

-- the portions a shared dish has left as of now, read only (takePortion's count): a stew pot's whole spoonfuls (none
-- once scorched), a mushroom plate's Pieces, else its Portions by its Level and share left; nil for an entry that is no
-- shared dish (a basket's leaf) and for a dish counted in pieces that shows none (takePortion gives from it, warned)
local function portionsLeft(s: Shared, d: Deps, source: Entry): number?
	local world = s.world
	local kind = world.kindOf(source)
	if kind == d.names.Stew then
		return d.Stew.spoons(potOf(s, d, source), world.now(), d.stew)
	end
	local portions = d.Rules.dishPortions(kind, d.portions)
	if portions == nil then
		return nil
	end
	local attrs = world.attrs(source)
	local level = world.level(source)
	if level == nil then
		local pieces = attrs[d.piecesAttr]
		return if type(pieces) == "number" then pieces else nil
	end
	return d.Rules.portionsLeft(s.cfg.Levels, portions, level, attrs[d.leftAttr])
end

-- a hold's portion, taken once however the hold goes (its first bite, laid unbitten): a spooned spoonful's is taken
local function takeOnce(s: Shared, d: Deps, rec: HeldRecord, source: Entry)
	if s.portioned[rec] == true then
		return
	end
	s.portioned[rec] = true
	takePortion(s, d, source)
end

-- ---------------------------------------------------------------- eat and feed

-- the bites the held food gives in all: set as it went into the hand (the hold hook), else from its kind and, a grill
-- piece, its portions now
local function totalOf(s: Shared, d: Deps, rec: HeldRecord, kind: string): number
	local set = rec.bitesTotal
	if set ~= nil then
		return set
	end
	local source = rec.source
	local portions = if source ~= nil then d.portionsOf(s.world.attrs(source)) else nil
	local total = d.Rules.bitesFor(kind, d.bites, portions)
	rec.bitesTotal = total
	return total
end

-- the last bite: a wrap's hidden contents go with its leaf; a whole item's entry goes
local function eatenUp(s: Shared, d: Deps, holder: Diner, kind: string, source: Entry, live: boolean)
	if kind == d.Hand.ITEM.Wrap then
		local x = s.extraOf(holder)
		if x ~= nil then
			for _, e in x.wrap do
				s.world.consume(e)
			end
		end
	end
	if live then
		s.world.consume(source)
	end
end

-- what a bite tells its listeners (EatHold.ActInfo), read from the source before the last bite consumes it: the kind, whether
-- it is the item's first bite, a frozen piece's grade (world.depth, CarriedItems' read), a wrap's contents,
-- sauce and PERFECT flag
local function infoOf(s: Shared, rec: HeldRecord, kind: string, source: Entry, live: boolean): EatHold.ActInfo
	-- a resumed half-eaten item counts on from the bites its entry kept, so only the item's first bite ever is 1
	local info: EatHold.ActInfo = { kind = kind, first = rec.bites == 1 }
	if not live then
		return info
	end
	local world = s.world
	local depth = world.depth
	if depth ~= nil then
		info.grade = depth.grade(source)
	end
	local attrs = world.attrs(source)
	local ATTR = EatDepthNames.ATTR
	local contents, sauce, perfect = attrs[ATTR.WrapOf], attrs[ATTR.Sauce], attrs[ATTR.WrapPerfect]
	info.contents = if type(contents) == "string" then contents else nil
	info.sauce = if type(sauce) == "string" then sauce else nil
	info.perfect = if type(perfect) == "boolean" then perfect else nil
	return info
end

-- one bite of the holder's food, into the eater's mouth (the holder's own for eat and bite, another diner's for feed)
local function biteInto(s: Shared, d: Deps, holder: Diner, eater: Diner, act: string)
	local ctx, world = s.ctx, s.world
	local rec = ctx.held[holder]
	local kind = s.kindOf(rec) :: string
	local source = rec.source
	local live = source ~= nil and source.Parent ~= nil
	ctx.gesture(eater, ACT.bite)
	world.setSipAt(eater, world.now(), source)
	rec.bites += 1
	local step = d.Rules.biteStep({
		kind = kind,
		whole = rec.whole == true,
		taken = rec.bites,
		total = totalOf(s, d, rec, kind),
	})
	if step.portion and live then
		takeOnce(s, d, rec, source)
	end
	local eaten = step.eaten
	if eaten ~= nil and live then
		local level = d.Rules.levelFor(s.cfg.Levels, eaten)
		world.setLevel(source, level)
		world.heldLevel(source, level)
	end
	local item = rec.item
	local info = infoOf(s, rec, kind, source, live)
	if step.done then
		if step.consume then
			eatenUp(s, d, holder, kind, source, live)
		end
		-- a rice bowl goes back to its spot, empty; the chopsticks or the spoon go
		s.clearHand(holder)
		s.extras[holder] = nil
	else
		world.setBitesLeft(holder, step.left)
		local scale = step.scale
		if scale ~= nil and not world.trimHeld(holder, scale, step.left) then
			s.warnOnce(TRIM_WARNING, "a bite of " .. tostring(item) .. " has no held model to show on")
		end
	end
	ctx.emit(holder, act, item, info)
end

local function eatActs(s: Shared): (Act, (char: Diner, diner: Diner) -> (boolean, string?))
	local ctx, world = s.ctx, s.world

	local function eat(char: Diner): (boolean, string?)
		local d = s.need()
		local ok, why = d.Rules.checkEat({ alive = world.alive(char), held = s.kindOf(ctx.held[char]) })
		if not ok then
			return false, why
		elseif not s.rate(char, d.Hand.ACT.Eat) then
			return false, d.Hand.REASON.Rate
		end
		biteInto(s, d, char, char, d.Hand.ACT.Eat)
		return true, nil
	end

	local function feed(char: Diner, diner: Diner): (boolean, string?)
		local d = s.need()
		local key = world.seatKey(char)
		local ok, why = d.Rules.checkFeed({
			alive = world.alive(char),
			held = s.kindOf(ctx.held[char]),
			isSelf = diner == char,
			targetAlive = diner ~= nil and world.alive(diner),
			sameTable = key ~= nil and diner ~= nil and world.seatKey(diner) == key,
			distance = if diner ~= nil then world.apart(char, diner) else nil,
			reach = s.cfg.Reach,
		})
		if not ok then
			return false, why
		elseif not s.rate(char, d.Hand.ACT.Feed) then
			return false, d.Hand.REASON.Rate
		end
		biteInto(s, d, char, diner, d.Hand.ACT.Feed)
		return true, nil
	end

	return eat, feed
end

-- the Act remote's bite: Interact's check and rate (held Food), then the same bite as eat
local function legacyBiteAct(s: Shared): Act
	local ctx, world = s.ctx, s.world
	return function(char: Diner): (boolean, string?)
		local ok, why = ctx.allowed(char, ACT.bite, nil)
		if not ok then
			return false, why
		end
		local d = s.need()
		local rec = ctx.held[char]
		ok, why = d.Rules.checkEat({ alive = world.alive(char), held = s.kindOf(rec) })
		if not ok then
			d.warn("EatFood: bite: held food " .. tostring(rec.item) .. " is not a food kind (" .. tostring(why) .. ")")
			return false, why
		end
		biteInto(s, d, char, char, ACT.bite)
		return true, nil
	end
end

-- ---------------------------------------------------------------- dip and wrap

local function dipAct(s: Shared): (char: Diner, key: string, spotId: string) -> (boolean, string?)
	local ctx, world = s.ctx, s.world
	return function(char: Diner, key: string, spotId: string): (boolean, string?)
		local d = s.need()
		local spot = if type(key) == "string" and type(spotId) == "string" then world.spot(key, spotId) else nil
		local ok, why = d.Rules.checkDip({
			alive = world.alive(char),
			held = s.kindOf(ctx.held[char]),
			isDip = spot ~= nil and spot.kind == d.Spots.KIND.Dip,
			atTable = spot ~= nil and world.atTable(char, key),
		})
		if not ok then
			return false, why
		elseif not s.rate(char, d.Hand.ACT.Dip) then
			return false, d.Hand.REASON.Rate
		end
		local rec = ctx.held[char]
		world.setDipped(char, true)
		ctx.emit(char, d.Hand.ACT.Dip, rec.item)
		return true, nil
	end
end

-- the wrap's contents: what stands on the leaf's Plate spot (FoodActRules.wrapContents)
local function contentsOf(s: Shared, d: Deps, leaf: Entry, key: string?, spotId: string?): { Entry }
	local world = s.world
	if key == nil or spotId == nil then
		return {}
	end
	local candidates = {}
	for _, e in world.entriesOf(key) do
		local foodKind = world.kindOf(e)
		local laid = if foodKind == KIND.Morsel then world.attrs(e)[d.Hand.ENTRY.Item] else nil
		table.insert(candidates, {
			entry = e,
			id = world.idOf(e),
			kind = d.Rules.wrapKind({ foodKind = foodKind, recipe = world.recipeOf(e) }, d.names, laid),
			spot = world.spotOf(e),
			taken = world.holderOf(e) ~= nil or world.hidden(e),
		})
	end
	local out = {}
	for _, c in d.Rules.wrapContents(candidates, leaf, spotId) do
		table.insert(out, c.entry)
	end
	return out
end

-- the wrap's facts for FoodActRules.checkWrap, and its table and contents
local function wrapFacts(s: Shared, d: Deps, char: Diner, leaf: Entry): (any, { Entry })
	local world = s.world
	local key = if leaf ~= nil then world.tableOf(leaf) else nil
	local spotId = if leaf ~= nil then world.spotOf(leaf) else nil
	local spot = if key ~= nil and spotId ~= nil then world.spot(key, spotId) else nil
	local contents = contentsOf(s, d, leaf, key, spotId)
	local leafKind = if leaf ~= nil
		then d.Rules.entryKind({ foodKind = world.kindOf(leaf), recipe = world.recipeOf(leaf) }, d.names)
		else nil
	return {
		alive = world.alive(char),
		held = s.kindOf(s.ctx.held[char]),
		leafKind = leafKind,
		leafTaken = leaf ~= nil and (world.holderOf(leaf) ~= nil or world.hidden(leaf)),
		onPlate = spot ~= nil and spot.kind == d.Spots.KIND.Plate,
		atTable = key ~= nil and world.atTable(char, key),
		contents = #contents,
	},
		contents
end

local function wrapAct(s: Shared): (char: Diner, leaf: Entry) -> (boolean, string?)
	local ctx, world = s.ctx, s.world
	return function(char: Diner, leaf: Entry): (boolean, string?)
		local d = s.need()
		local facts, contents = wrapFacts(s, d, char, leaf)
		local ok, why = d.Rules.checkWrap(facts)
		if not ok then
			return false, why
		end
		ok, why = ctx.mayHold(char, d.Hand.ITEM.Wrap)
		if not ok then
			return false, why
		elseif not s.rate(char, d.Hand.ACT.Wrap) then
			return false, d.Hand.REASON.Rate
		end
		local W = d.Hand.ITEM.Wrap
		local inHand = world.holdFood(char, leaf, nil, W)
		if inHand == nil then
			return false, WHY.noHand
		end
		local keys: { string } = {}
		for _, e in contents do
			world.hide(e, true)
			table.insert(keys, world.item(e) or world.idOf(e))
		end
		world.hide(leaf, true)
		local item = world.item(leaf) or W
		-- the hand's kind too, so the hand's Place takes it (a Wrap entry on a plate, EatHand)
		local rec: HeldRecord = {
			kind = W,
			item = item,
			recipe = world.recipeOf(leaf),
			model = inHand,
			source = leaf,
			bites = 0,
			hand = W,
		}
		s.extras[char] = { rec = rec, wrap = contents }
		ctx.hold(char, rec)
		world.setHeld(char, item, W)
		world.setWrap(char, d.Rules.joinWrap(keys))
		ctx.emit(char, d.Hand.ACT.Wrap, item)
		return true, nil
	end
end

-- ---------------------------------------------------------------- the stew

local function stewActs(s: Shared): ((char: Diner, pot: Entry) -> (boolean, string?), (pot: Entry) -> boolean)
	local ctx, world = s.ctx, s.world

	local function spoon(char: Diner, pot: Entry): (boolean, string?)
		local d = s.need()
		local key = if pot ~= nil then world.tableOf(pot) else nil
		local ok, why = d.Rules.checkSpoon({
			alive = world.alive(char),
			held = s.kindOf(ctx.held[char]),
			isPot = pot ~= nil and world.kindOf(pot) == d.names.Stew,
			potTaken = pot ~= nil and world.holderOf(pot) ~= nil,
			atTable = key ~= nil and world.atTable(char, key),
		})
		if not ok then
			return false, why
		end
		ok, why = ctx.mayHold(char, d.Hand.ITEM.Spoonful)
		if not ok then
			return false, why
		elseif not s.rate(char, d.Hand.ACT.Pick) then
			return false, d.Hand.REASON.Rate
		end
		if not spoonOff(s, d, pot) then
			return false, d.Hand.REASON.Gone
		end
		local S = d.Hand.ITEM.Spoonful
		local inHand = world.holdFood(char, pot, d.Hand.utensilFor(d.Hand.ITEM.Spoonful), S)
		if inHand == nil then
			return false, WHY.noHand
		end
		local item = world.item(pot)
		local rec: HeldRecord =
			{ kind = S, item = item, recipe = world.recipeOf(pot), model = inHand, source = pot, bites = 0 }
		s.portioned[rec] = true -- spooned: its spoonful is taken
		ctx.hold(char, rec)
		world.setHeld(char, item, S)
		ctx.emit(char, d.Hand.ACT.Pick, item)
		return true, nil
	end

	local function stewStep(pot: Entry): boolean
		local d = s.need()
		if pot == nil or pot.Parent == nil or world.kindOf(pot) ~= d.names.Stew then
			return false
		end
		return potCheck(s, d, pot, potOf(s, d, pot))
	end

	return spoon, stewStep
end

-- ---------------------------------------------------------------- standing, the scrap dish and the jobs

local function standAct(s: Shared): Act
	local ctx = s.ctx
	return function(char: Diner): (boolean, string?)
		local d = s.need()
		local rec = ctx.held[char]
		-- a carried tool comes along (brief 37 answer 76); hand-held food goes back
		if rec == nil or rec.tool == true or not d.Rules.backOnStand(s.kindOf(rec)) then
			return true, nil
		end
		local item = rec.item
		ctx.settle(char) -- a piece lifted off a grill goes back on it (EatHand's settle hook)
		s.clearHand(char)
		s.restore(char)
		ctx.emit(char, d.Hand.ACT.Return, item)
		return true, nil
	end
end

-- the entries standing on a spot of a table, and every entry's spot (Spots.count's)
local function standingOn(world: FoodWorld, key: string, spotId: string?): ({ Entry }, { { spot: string? } })
	local on, all = {}, {}
	for _, e in world.entriesOf(key) do
		local at = world.spotOf(e)
		table.insert(all, { spot = at })
		if spotId ~= nil and at == spotId then
			table.insert(on, e)
		end
	end
	return on, all
end

local function scrapAct(s: Shared): (key: string, spotId: string) -> boolean
	return function(key: string, spotId: string): boolean
		local d = s.need()
		local spot = if type(key) == "string" and type(spotId) == "string" then s.world.spot(key, spotId) else nil
		if spot == nil or spot.kind ~= d.Spots.KIND.Scrap then
			d.warn("EatFood: scrapped: " .. tostring(key) .. d.Hand.SEP .. tostring(spotId) .. " is not a Scrap spot")
			return false
		end
		local _, all = standingOn(s.world, key, spotId)
		if d.Spots.room(spot, all) > 0 then
			return false
		end
		return s.post(d.Rules.JOB.EmptyScrap, key, spotId)
	end
end

local function jobAct(s: Shared): (job: Job) -> number
	local world = s.world
	return function(job: Job): number
		local d = s.need()
		if type(job) ~= "table" or type(job.kind) ~= "string" or type(job.key) ~= "string" then
			d.warn("EatFood: jobDone: a job with no kind or key")
			return 0
		end
		local removed = 0
		if job.kind == d.Rules.JOB.EmptyScrap then
			for _, e in (standingOn(world, job.key, job.spot)) do
				world.consume(e)
				removed += 1
			end
		elseif job.kind == d.Rules.JOB.ClearPot then
			for _, e in world.entriesOf(job.key) do
				local onSpot = job.spot == nil or world.spotOf(e) == job.spot
				if onSpot and world.kindOf(e) == d.names.Stew and world.holderOf(e) == nil then
					if d.Stew.needsClear(potOf(s, d, e), world.now(), d.stew) then
						s.potPosted[e] = nil
						world.consume(e)
						removed += 1
					end
				end
			end
		end
		return removed
	end
end

-- ---------------------------------------------------------------- the bites going into the hand and back

-- whether a held food's bites live on its own entry: one held whole (a rice bowl, a leaf, a laid morsel) or a taken
-- piece (a legacy hold's too); a wrap's leaf and a morsel off a dish keep none
local function keepsOnSource(d: Deps, rec: HeldRecord, kind: string): boolean
	return rec.whole == true or kind == d.Hand.ITEM.Piece
end

-- into the hand: its bites in all, resumed from what its entry kept (Hand.ATTR.EntryBitesLeft), shown on the holder
-- and, half-eaten, on the held model
local function holdBites(s: Shared, d: Deps, char: Diner, rec: HeldRecord)
	local kind = s.kindOf(rec)
	if kind == nil or d.Rules.FOOD[kind] ~= true then
		return
	end
	local total = totalOf(s, d, rec, kind)
	if rec.source ~= nil and keepsOnSource(d, rec, kind) then
		rec.bites = d.Rules.takenFrom(total, s.world.keptBites(rec.source))
	end
	local left = total - rec.bites
	s.world.setBitesLeft(char, left)
	if left < total and d.Rules.VESSEL[kind] ~= true and not s.world.trimHeld(char, left / total, left) then
		s.warnOnce(TRIM_WARNING, "a half-eaten " .. tostring(rec.item) .. " has no held model to show on")
	end
end

-- back out of the hand: the bites left stay on the entry it lands as (a laid entry, or its own); an unbitten morsel
-- laid off a dish takes its portion now (a bitten one took it on its first bite)
local function releaseBites(s: Shared, d: Deps, rec: HeldRecord)
	local kind = s.kindOf(rec)
	local total = rec.bitesTotal
	if kind == nil or total == nil or d.Rules.FOOD[kind] ~= true then
		return
	end
	local laid, source = rec.laid, rec.source
	local sourceLive = source ~= nil and source.Parent ~= nil
	if laid ~= nil and rec.bites == 0 and rec.whole ~= true and sourceLive then
		takeOnce(s, d, rec, source)
	end
	local target = if laid ~= nil then laid elseif keepsOnSource(d, rec, kind) then source else nil
	if target ~= nil then
		s.world.keepBites(target, d.Rules.keptAfter(total, rec.bites))
	end
end

-- ---------------------------------------------------------------- the acts

-- the shared state of one EatFood.acts: the rate limiter, the dish shares, the held extras, the job posting
local function shared(ctx: Ctx, world: FoodWorld, deps: Deps?): Shared
	local held = ctx.held
	local extras: { [Diner]: Extra } = {}
	local warned: { [string]: boolean } = {}
	local limiter: EatHold.Limiter? = nil

	local function need(): Deps
		assert(deps ~= nil, "EatFood: the hand's acts need EatFood.deps (Eat.connect passes them)")
		return deps
	end
	local function warnOnce(key: string, message: string)
		if warned[key] ~= true then
			warned[key] = true
			need().warn("EatFood: " .. message)
		end
	end
	local function restore(char: Diner)
		local x = extras[char]
		if x == nil or x.rec == held[char] then
			return
		end
		extras[char] = nil
		-- laid on a plate as one Wrap entry (the hand's Place): its leaf and contents are in it, and go
		local laid = x.rec.laid ~= nil
		for _, e in x.wrap do
			if laid then
				world.consume(e)
			else
				world.hide(e, false)
			end
		end
		if laid then
			world.consume(x.rec.source)
		else
			world.hide(x.rec.source, false)
		end
	end
	local s: Shared
	s = {
		ctx = ctx,
		world = world,
		need = need,
		cfg = ctx.cfg,
		portioned = {},
		extras = extras,
		potPosted = {},
		rate = function(char: Diner, act: string): boolean
			local l = limiter
			if l == nil then
				local made = ctx.Interact.limiter(need().gaps)
				limiter = made
				return made.allow(char, act, world.now())
			end
			return l.allow(char, act, world.now())
		end,
		kindOf = function(rec: HeldRecord?): string?
			if rec == nil then
				return nil
			end
			-- the hand's own Hand.ITEM kind first (EatHand's lifts), else the legacy hold read with its dish
			local source = rec.source
			local sourceKind = if source ~= nil then world.kindOf(source) else nil
			local recordKind = if rec.hand ~= nil then rec.hand else rec.kind
			return need().Rules.heldKind(recordKind, sourceKind, need().names)
		end,
		extraOf = function(char: Diner): Extra?
			local x = extras[char]
			return if x ~= nil and x.rec == held[char] then x else nil
		end,
		restore = restore,
		warnOnce = warnOnce,
		-- the held item goes (Eat's finish), with the hand's attributes; a wrap's extra stays for restore to read
		clearHand = function(char: Diner)
			ctx.finish(char)
			world.setDipped(char, false)
			world.setWrap(char, nil)
		end,
		post = function(kind: string, key: string, spotId: string?): boolean
			local bus = need().bus
			local postJob = if bus ~= nil then bus.postJob else nil
			if postJob == nil then
				warnOnce(kind .. key, "FoodBus.postJob is not there: " .. kind .. " at " .. key .. " is not posted")
				return false
			end
			local ok, id = pcall(postJob, kind, key, spotId)
			if not ok then
				need().warn("EatFood: " .. kind .. " at " .. key .. ": " .. tostring(id))
				return false
			elseif id == nil then
				warnOnce(kind .. key, "nobody covers " .. key .. ": " .. kind .. " is not posted")
				return false
			end
			return true
		end,
	}
	-- weak-keyed, so a gone diner or entry drops out
	setmetatable(s.extras, WEAK)
	setmetatable(s.portioned, WEAK)
	setmetatable(s.potPosted, WEAK)
	return s
end

function EatFood.acts(ctx: Ctx, world: FoodWorld, deps: Deps?): FoodActs
	local s = shared(ctx, world, deps)
	-- held food gets its bites as it goes into the hand and keeps what is left as it goes back (a drink neither);
	-- without deps (a drinks-only core) nothing does
	table.insert(ctx.onHold, function(char: Diner, rec: HeldRecord)
		if deps ~= nil then
			holdBites(s, deps, char, rec)
		end
	end)
	table.insert(ctx.onRelease, function(_char: Diner, rec: HeldRecord)
		if deps ~= nil then
			releaseBites(s, deps, rec)
		end
	end)
	-- the put-backs (drop, a Return, a Place) end a dip and a wrap: a wrap's leaf and contents show again
	table.insert(ctx.listeners, function(char: Diner, act: string)
		local putBack = deps ~= nil and (act == ACT.drop or act == deps.Hand.ACT.Return or act == deps.Hand.ACT.Place)
		if putBack and ctx.held[char] == nil then
			world.setDipped(char, false)
			world.setWrap(char, nil)
			s.restore(char)
		end
	end)
	local eat, feed = eatActs(s)
	local spoon, stewStep = stewActs(s)
	return {
		bite = legacyBiteAct(s),
		eat = eat,
		feed = feed,
		dip = dipAct(s),
		wrap = wrapAct(s),
		spoon = spoon,
		stand = standAct(s),
		restore = s.restore,
		scrapped = scrapAct(s),
		stewStep = stewStep,
		jobDone = jobAct(s),
		takeWrap = function(char: Diner): { Entry }?
			local x = s.extraOf(char)
			if x == nil then
				return nil
			end
			s.extras[char] = nil
			return x.wrap
		end,
		takePortion = function(dish: Entry): boolean
			if dish == nil or dish.Parent == nil then
				return false
			end
			return takePortion(s, s.need(), dish)
		end,
		portionsLeft = function(dish: Entry): number?
			if dish == nil or dish.Parent == nil then
				return nil
			end
			return portionsLeft(s, s.need(), dish)
		end,
	}
end

return EatFood
