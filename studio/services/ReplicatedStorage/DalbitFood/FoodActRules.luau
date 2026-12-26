--!strict
-- The food acts' rules (phase 6b3-B3, brief 31; brief 22 item 43; docs/detail-notes/6b/interfaces.md "6b3" C1, C2, C3
-- and C6): eating to your own mouth and feeding another diner, the lettuce wrap built on a plate, the dip, the jobs
-- the scrap dish and the stew pot post, food back on the table when a diner stands, the bites a held food gives and the
-- portions a shared dish gives. Pure Luau with no Roblox API: facts and values are passed in, so Eat's server side (EatFood) and the offline tests share one set of
-- rules. Item kinds are Hand.ITEM's, reasons Hand.REASON's (and WHY's own); the caller reads spot kinds (Spots.KIND)
-- and a spot's room (Spots.room).
--
-- A wrap's contents are every wrappable entry (WRAPPABLE: a piece, a grill side, a banchan morsel) standing on the same
-- Plate spot as the leaf (C1's Spot attribute), the leaf aside; entries carry no "on the leaf" of their own.
--
--   FoodActRules.WHY                     the reasons beside Hand.REASON: Drink (a drink's Eat is a sip, EatDrinks')
--   FoodActRules.JOB                     the job kinds the food acts post (C6's Service.KIND names): EmptyScrap, ClearPot
--   FoodActRules.FOOD / DIPPABLE / WRAPPABLE   sets of Hand.ITEM kinds: eaten by mouth; dipped; folded into a wrap
--   FoodActRules.WHOLE / VESSEL          sets of Hand.ITEM kinds: always the whole entry in hand (a piece, a wrap: gone
--       on the last bite); eaten from the dish held in hand (a rice bowl: its Level shows the bites, it goes back empty)
--   FoodActRules.BITES                   Kit.Food.Eat.Bites' key beside the kinds: Default
--   FoodActRules.heldKind(recordKind, sourceKind, names) -> ItemKind?   the Hand.ITEM a held record is: its own kind when
--       it is one, else the held kind Eat's hold gives (names.Food, Glass, Bottle) read with the dish it came from
--       (names.Piece a taken grill piece, names.Stew a spoonful, names.Dish the dishes a morsel comes from)
--   FoodActRules.entryKind(entry, names) -> ItemKind?   the Hand.ITEM an entry is when picked whole: a leaf by its
--       recipe, a taken piece, a glass or a bottle; nil for a shared dish (a morsel or a spoonful comes off it)
--   FoodActRules.wrapKind(entry, names, laid) -> ItemKind?   a whole entry or a laid side or morsel, for folding only
--   FoodActRules.checkBites(bites) -> ok, why?          Kit.Food.Eat.Bites is usable: a Default and every count a whole
--       number of at least 1
--   FoodActRules.bitesFor(kind, bites, portions?) -> number   the bites a held food gives: bites[kind], else
--       bites.Default, times portions (a grill strip's piece, Grill.portions: an uncut strip is several bites' worth,
--       brief 74 item 33; nil or any other food 1)
--   FoodActRules.biteStep(f) -> BiteStep                 what one bite does (every bite of every food is one): the bites
--       left, whether the hand is then empty, a portion off the dish (the first bite of a morsel lifted off a shared
--       dish), the whole entry gone (the last bite of a WHOLE or wholly held item), the share eaten a VESSEL shows, or
--       the scale (left / total) the held food shows
--   FoodActRules.keptAfter(total, taken) -> number?     the bites a half-eaten food put back keeps (Hand.ATTR
--       .EntryBitesLeft): nil when none was taken or none is left
--   FoodActRules.takenFrom(total, kept) -> number        the bites already taken of a food picked up with `kept` bites
--       left (0 for a whole one, or a kept count out of range)
--   FoodActRules.dishPortions(foodKind, portions) -> number?   the morsels a shared dish gives (portions.Dish)
--   FoodActRules.levelFor(levels, eaten) -> level       the level a dish shows with that share (0..1) eaten: the last
--       level only when all is gone
--   FoodActRules.eatenAt(levels, level) -> number       the share eaten a level shows at least (a dish seen first)
--   FoodActRules.portionShown(levels, portions, left) -> (level, share)   what a shared dish with `left` of its
--       `portions` shows: its Level, and the share left (0..1, Kit.Food.Eat.Portions.LeftAttribute) that steps its look
--       within that Level, so every portion taken shows (6 portions over the levels' 3 steps of food)
--   FoodActRules.portionsLeft(levels, portions, level, share?) -> number   the portions a dish has left: by its share
--       when the share agrees with its Level, else as its Level shows (a dish seen first, or refilled to another Level)
--   FoodActRules.stepAt(levels, level, share?) -> number?   where a dish's look stands on the levels' scale (1 full ..
--       #levels empty): its Level's index, or between it and the next by a share that agrees with it; nil for no level
--   FoodActRules.checkEat(f) / checkFeed(f) / checkDip(f) / checkWrap(f) / checkSpoon(f) -> ok, reason?
--   FoodActRules.wrapContents(candidates, leaf, spotId) -> { candidate }   what folds into the leaf's wrap, by id
--   FoodActRules.joinWrap(keys) -> string / splitWrap(s) -> { string }    the Wrap attribute (Hand.SEP between keys)
--   FoodActRules.backOnStand(kind) -> boolean           a held item that goes back when its holder stands (food, not a
--       drink, C3)
-- Types: ItemKind, Bites, Portions, BiteFacts, BiteStep, Names, EntryFacts, EatFacts, FeedFacts, DipFacts, WrapFacts,
-- SpoonFacts, Candidate.
-- Values: Kit.Food.Eat.Bites (bites), Kit.Food.Eat.Portions (portions), Kit.Food.Models.Levels (levels).
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodActRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodActRules.luau.

local Hand = require("./Hand")

local FoodActRules = {}

-- a Hand.ITEM value, kept as a string so the type resolves under both requires
export type ItemKind = string
-- Kit.Food.Eat.Bites: bites by held Hand.ITEM kind, and BITES.Default for a kind not named
export type Bites = { [string]: number }
-- Kit.Food.Eat.Portions: morsels by shared dish (FoodKind)
export type Portions = { Dish: { [string]: number } }
-- one bite of a held food: its Hand.ITEM kind, whether its entry itself is in hand (EatHand's whole), the bites taken
-- with this one and the bites it gives
export type BiteFacts = { kind: ItemKind, whole: boolean, taken: number, total: number }
-- left: bites left; done: the hand is empty; portion: take one portion off the dish it came from; consume: the entry is
-- eaten; eaten: the share (0..1) a VESSEL shows, else nil; scale: the held food's size (left / total), nil for a VESSEL
-- or once done
export type BiteStep = {
	left: number,
	done: boolean,
	portion: boolean,
	consume: boolean,
	eaten: number?,
	scale: number?,
}
-- the names the legacy hold and the entries use (Kit.Food.Eat.Piece, EatNames.HELD and KIND, FoodModels.NAME.Leaf)
export type Names = {
	Piece: string,
	Food: string,
	Glass: string,
	Bottle: string,
	Stew: string,
	Leaf: string,
	Dish: { [string]: boolean },
}
export type EntryFacts = { foodKind: string?, recipe: string? }
export type EatFacts = { alive: boolean, held: ItemKind? }
export type FeedFacts = {
	alive: boolean,
	held: ItemKind?,
	isSelf: boolean,
	targetAlive: boolean,
	sameTable: boolean,
	distance: number?,
	reach: number,
}
-- isDip: the spot is a Dip spot; onPlate: the leaf stands on a Plate spot (Spots.KIND, read by the caller)
export type DipFacts = { alive: boolean, held: ItemKind?, isDip: boolean, atTable: boolean }
export type WrapFacts = {
	alive: boolean,
	held: ItemKind?,
	leafKind: ItemKind?,
	leafTaken: boolean,
	onPlate: boolean,
	atTable: boolean,
	contents: number,
}
export type SpoonFacts = { alive: boolean, held: ItemKind?, isPot: boolean, potTaken: boolean, atTable: boolean }
-- an entry as wrapContents reads it: the entry itself (any), its id, Hand.ITEM kind, spot and whether it is taken
export type Candidate = { entry: any, id: string, kind: ItemKind?, spot: string?, taken: boolean }

local I, R = Hand.ITEM, Hand.REASON

FoodActRules.WHY = table.freeze({
	Drink = "Drink",
})

FoodActRules.JOB = table.freeze({
	EmptyScrap = "EmptyScrap",
	ClearPot = "ClearPot",
})

local function set(list: { ItemKind }): { [ItemKind]: boolean }
	local s: { [ItemKind]: boolean } = {}
	for _, kind in list do
		s[kind] = true
	end
	return table.freeze(s)
end

FoodActRules.FOOD = set({ I.Piece, I.Side, I.Morsel, I.Spoonful, I.Wrap, I.Rice, I.Leaf })
FoodActRules.DIPPABLE = set({ I.Piece, I.Wrap })
FoodActRules.WRAPPABLE = set({ I.Piece, I.Side, I.Morsel })
FoodActRules.WHOLE = set({ I.Piece, I.Wrap })
FoodActRules.VESSEL = set({ I.Rice })

FoodActRules.BITES = table.freeze({
	Default = "Default",
})

-- every Hand.ITEM value, by its string
local ITEMS: { [string]: boolean } = {}
for _, item in pairs(I) do
	ITEMS[item] = true
end
table.freeze(ITEMS)
-- Hand.DRINKS' kinds by their strings, typed as Hand's kind for Hand.isDrink
local DRINK_KINDS: { [string]: Hand.ItemKind } = {}
for kind: Hand.ItemKind in Hand.DRINKS do
	DRINK_KINDS[kind] = kind
end
table.freeze(DRINK_KINDS)

local function isItem(kind: string): boolean
	return ITEMS[kind] == true
end

-- whether a kind is one of Hand's drinks (a kind Hand.DRINKS doesn't name is not)
local function isDrink(kind: ItemKind): boolean
	local drink: Hand.ItemKind? = DRINK_KINDS[kind]
	return drink ~= nil and Hand.isDrink(drink)
end

function FoodActRules.heldKind(recordKind: string?, sourceKind: string?, names: Names): ItemKind?
	if recordKind == nil then
		return nil
	elseif recordKind == names.Glass then
		return I.Glass
	elseif recordKind == names.Bottle then
		return I.Bottle
	elseif recordKind == names.Food then
		if sourceKind == names.Piece then
			return I.Piece
		elseif sourceKind == names.Stew then
			return I.Spoonful
		elseif sourceKind ~= nil and names.Dish[sourceKind] == true then
			return I.Morsel
		end
		return nil
	elseif isItem(recordKind) then
		return recordKind
	end
	return nil
end

function FoodActRules.entryKind(entry: EntryFacts, names: Names): ItemKind?
	if entry.recipe == names.Leaf then
		return I.Leaf
	elseif entry.foodKind == names.Piece then
		return I.Piece
	elseif entry.foodKind == names.Glass then
		return I.Glass
	elseif entry.foodKind == names.Bottle then
		return I.Bottle
	end
	return nil
end

function FoodActRules.wrapKind(entry: EntryFacts, names: Names, laid: unknown): ItemKind?
	local whole = FoodActRules.entryKind(entry, names)
	if whole == nil and (laid == I.Side or laid == I.Morsel) then
		return laid :: string
	end
	return whole
end

local function isCount(n: unknown): boolean
	return type(n) == "number" and n >= 1 and n == math.floor(n)
end

function FoodActRules.checkBites(bites: Bites): (boolean, string?)
	if not isCount(bites[FoodActRules.BITES.Default]) then
		return false, "no " .. FoodActRules.BITES.Default .. " count"
	end
	for kind, n in bites do
		if not isCount(n) then
			return false, kind .. " is not a whole number of bites"
		end
	end
	return true, nil
end

function FoodActRules.bitesFor(kind: ItemKind, bites: Bites, portions: number?): number
	local n = bites[kind]
	if n == nil then
		n = bites[FoodActRules.BITES.Default]
	end
	return n * (if portions ~= nil then portions else 1)
end

function FoodActRules.keptAfter(total: number, taken: number): number?
	local left = total - taken
	return if taken > 0 and left > 0 then left else nil
end

function FoodActRules.takenFrom(total: number, kept: number?): number
	if kept == nil or not isCount(kept) or kept >= total then
		return 0
	end
	return total - kept
end

function FoodActRules.biteStep(f: BiteFacts): BiteStep
	local left = math.max(0, f.total - f.taken)
	local done = left == 0
	local vessel = FoodActRules.VESSEL[f.kind] == true
	local whole = f.whole or FoodActRules.WHOLE[f.kind] == true
	return {
		left = left,
		done = done,
		portion = f.taken == 1 and not whole,
		consume = done and whole and not vessel,
		eaten = if vessel then math.min(1, f.taken / f.total) else nil,
		scale = if vessel or done then nil else left / f.total,
	}
end

function FoodActRules.dishPortions(foodKind: string?, portions: Portions): number?
	if foodKind == nil then
		return nil
	end
	local n = portions.Dish[foodKind]
	return if n ~= nil and n >= 1 then n else nil
end

function FoodActRules.levelFor(levels: { string }, eaten: number): string
	local last = #levels
	if eaten >= 1 then
		return levels[last]
	end
	local i = 1 + math.floor(math.max(0, eaten) * (last - 1))
	return levels[math.min(i, last - 1)]
end

-- the Level a share left shows: one expression for the server's write and every reader's check
local function levelLeft(levels: { string }, share: number): string
	return FoodActRules.levelFor(levels, 1 - share)
end

-- a share left (an attribute: anything) that is a number in 0..1 and shows `level`
local function agrees(levels: { string }, level: string, share: any): boolean
	return type(share) == "number" and share >= 0 and share <= 1 and levelLeft(levels, share) == level
end

function FoodActRules.portionShown(levels: { string }, portions: number, left: number): (string, number)
	local share = math.clamp(left, 0, portions) / portions
	return levelLeft(levels, share), share
end

function FoodActRules.portionsLeft(levels: { string }, portions: number, level: string, share: any): number
	if agrees(levels, level, share) then
		return math.floor(share * portions + 0.5)
	end
	return math.floor((1 - FoodActRules.eatenAt(levels, level)) * portions + 0.5)
end

function FoodActRules.stepAt(levels: { string }, level: string, share: any): number?
	local i = table.find(levels, level)
	if i == nil then
		return nil
	elseif agrees(levels, level, share) then
		return 1 + (1 - share) * (#levels - 1)
	end
	return i
end

function FoodActRules.eatenAt(levels: { string }, level: string): number
	local i = table.find(levels, level)
	if i == nil or #levels < 2 then
		return 0
	end
	return (i - 1) / (#levels - 1)
end

-- ---------------------------------------------------------------- the checks

local function isFood(kind: ItemKind?): boolean
	return kind ~= nil and FoodActRules.FOOD[kind] == true
end

local function foodHeld(held: ItemKind?): (boolean, string?)
	if held == nil then
		return false, R.Gone
	elseif isDrink(held) then
		return false, FoodActRules.WHY.Drink
	elseif not isFood(held) then
		return false, R.Spot
	end
	return true, nil
end

function FoodActRules.checkEat(f: EatFacts): (boolean, string?)
	if not f.alive then
		return false, R.Gone
	end
	return foodHeld(f.held)
end

function FoodActRules.checkFeed(f: FeedFacts): (boolean, string?)
	if not f.alive then
		return false, R.Gone
	end
	local ok, why = foodHeld(f.held)
	if not ok then
		return false, why
	elseif f.isSelf then
		return false, R.Spot
	elseif not f.targetAlive then
		return false, R.Gone
	elseif not f.sameTable and (f.distance == nil or f.distance > f.reach) then
		return false, R.Reach
	end
	return true, nil
end

function FoodActRules.checkDip(f: DipFacts): (boolean, string?)
	if not f.alive then
		return false, R.Gone
	elseif f.held == nil then
		return false, R.Gone
	elseif FoodActRules.DIPPABLE[f.held] ~= true or not f.isDip then
		return false, R.Spot
	elseif not f.atTable then
		return false, R.Reach
	end
	return true, nil
end

function FoodActRules.checkWrap(f: WrapFacts): (boolean, string?)
	if not f.alive then
		return false, R.Gone
	elseif f.held ~= nil then
		return false, R.Busy
	elseif f.leafKind ~= I.Leaf or not f.onPlate then
		return false, R.Spot
	elseif f.leafTaken then
		return false, R.Missed
	elseif not f.atTable then
		return false, R.Reach
	elseif f.contents < 1 then
		return false, R.Spot
	end
	return true, nil
end

function FoodActRules.checkSpoon(f: SpoonFacts): (boolean, string?)
	if not f.alive then
		return false, R.Gone
	elseif f.held ~= nil then
		return false, R.Busy
	elseif not f.isPot then
		return false, R.Spot
	elseif f.potTaken then
		return false, R.Missed
	elseif not f.atTable then
		return false, R.Reach
	end
	return true, nil
end

-- ---------------------------------------------------------------- wraps and standing

function FoodActRules.wrapContents(candidates: { Candidate }, leaf: any, spotId: string): { Candidate }
	local out: { Candidate } = {}
	for _, c in candidates do
		local wrappable = c.kind ~= nil and FoodActRules.WRAPPABLE[c.kind] == true
		if c.entry ~= leaf and c.spot == spotId and not c.taken and wrappable then
			table.insert(out, c)
		end
	end
	table.sort(out, function(a: Candidate, b: Candidate): boolean
		return a.id < b.id
	end)
	return out
end

function FoodActRules.joinWrap(keys: { string }): string
	return table.concat(keys, Hand.SEP)
end

function FoodActRules.splitWrap(s: string): { string }
	if s == "" then
		return {}
	end
	return string.split(s, Hand.SEP)
end

function FoodActRules.backOnStand(kind: ItemKind?): boolean
	return kind ~= nil and not isDrink(kind)
end

return table.freeze(FoodActRules)
