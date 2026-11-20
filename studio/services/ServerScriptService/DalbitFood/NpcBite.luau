--!strict
-- An NPC diner's bite or sip at its seat (brief 72 item 17: "Yes, NPC food empties"): the nearest unfinished dish or
-- glass within reach goes down the stages a player's bite or sip takes it down, so an NPC table shows dishes eaten
-- down and glasses emptied like any other. Pure Luau on injected seams, no Roblox API: the choice, the stages and the
-- writes are here, the table's entries and their Instances are FoodNpcBite's.
--
--   NpcBite.new(deps) -> (character, seat, kind) -> boolean   kind is deps.kinds.Bite or deps.kinds.Sip
--       (FoodBus.BiteKinds). True when something was eaten or drunk, and for a seat that belongs to no table (the
--       candidates seam answers nil: a party's seat group has no food laid, so there is nothing to take down); false
--       when nothing unfinished is within deps.values.Reach of the seat, or the kind is none of the two (warned).
--   NpcBite.choose(candidates, reach, wanted) -> Candidate?   the pick: of the candidates that are not held, within
--       reach and wanted(candidate), the one at the diner's own place first (its Seat), then the nearest, then by id
--
-- What a bite does by what it lands on (a candidate's FoodKind):
--   a shared dish (a kind of values.Portions.Dish: banchan, a plate, a side, the stew pot) with a portion left: the
--       first bite of a morsel takes one portion through seams.takePortion (EatFood's, the one path a player's morsel
--       takes it by, which shows it by the dish's Level and share left), and the next bites of that morsel
--       (Rules.bitesFor of the morsel's Hand.ITEM kind, the spoonful's at the stew pot) are the same diner's and take
--       none; a diner with a morsel in progress goes on with it while its dish is within reach
--   a taken piece (names.Piece): Rules.biteStep as a held-whole item's, its bites left kept on the entry (names.Kept,
--       Rules.keptAfter), the entry gone on the last
--   a rice bowl (names.Rice): Rules.biteStep as a vessel's, its Level the share eaten, its bites left kept on the entry
--       until the last leaves it empty (the entry stays, an empty to clear)
-- A sip lands on a glass (names.Glass) with Fill left: Interact.sip over its sips (Interact.sipsFor, PourRules.sipsKey)
-- written to its Fill. Everything not a glass is not drunk, everything not named above is not eaten.
-- Types: Candidate, Names, Values, Seams, Deps.
-- Values: passed in (Kit.Food.Eat Reach, Bites, Sips, Portions and WaterSips; Kit.Food.Pour WaterItem; Kit.Food.Models
-- Levels) and the attribute names (Kit.Food.Detail.Attr).
local PourRules = require("./PourRules")

type Rules = typeof(require("../../ReplicatedStorage/DalbitFood/FoodActRules"))
type InteractT = typeof(require("../../ReplicatedStorage/DalbitFood/Interact"))
type HandT = typeof(require("../../ReplicatedStorage/DalbitFood/Hand"))

-- an entry at the diner's table as the glue reads it: its FoodKind, its attributes, whether a diner holds it, whether
-- it lies at the diner's own place, its studs from the seat and its id (the tie-break)
export type Candidate = {
	entry: any,
	id: string,
	kind: string,
	held: boolean,
	own: boolean,
	distance: number,
	attrs: { [string]: any },
}
-- the attribute names (Kit.Food.Detail.Attr's, and Hand.ATTR.EntryBitesLeft's as Kept) and the FoodKind values
export type Names = {
	Level: string,
	Fill: string,
	Recipe: string,
	Item: string,
	Kept: string,
	Piece: string,
	Glass: string,
	Rice: string,
}
export type Values = {
	Levels: { string },
	Bites: { [string]: number },
	Sips: { [string]: number },
	Portions: { Dish: { [string]: number } },
	Reach: number,
	WaterItem: string,
	WaterSips: string?,
}
export type Seams = {
	-- the entries at the seat's table, nil for a seat that belongs to no table
	candidates: (seat: any) -> { Candidate }?,
	-- EatFood's: one portion of a shared dish taken now, and the portions it has left (nil: no shared dish)
	takePortion: (dish: any) -> boolean,
	portionsLeft: (dish: any) -> number?,
	write: (entry: any, attrs: { [string]: any }) -> (),
	remove: (entry: any) -> (),
}
export type Deps = {
	Rules: Rules,
	Interact: InteractT,
	Hand: HandT,
	names: Names,
	values: Values,
	kinds: { Bite: string, Sip: string },
	stewKind: string, -- the FoodKind of the stew pot: its morsel is a spoonful
	none: any, -- TableItems.NONE: written to clear an attribute
	seams: Seams,
	say: (message: string) -> (),
}

local NpcBite = {}

-- a morsel in progress: the dish it came off and the bites taken of its total
type Morsel = { dish: any, taken: number, total: number }

local WEAK = table.freeze({ __mode = "k" })

function NpcBite.choose(candidates: { Candidate }, reach: number, wanted: (candidate: Candidate) -> boolean): Candidate?
	local best: Candidate? = nil
	for _, c in candidates do
		if not c.held and c.distance <= reach and wanted(c) then
			local b = best
			if
				b == nil
				or (c.own and not b.own)
				or (c.own == b.own and (c.distance < b.distance or (c.distance == b.distance and c.id < b.id)))
			then
				best = c
			end
		end
	end
	return best
end

function NpcBite.new(deps: Deps): (character: any, seat: any, kind: string) -> boolean
	local Rules, Hand, names, values, seams = deps.Rules, deps.Hand, deps.names, deps.values, deps.seams
	local levels, I = values.Levels, Hand.ITEM
	local morsels: { [any]: Morsel } = {}
	setmetatable(morsels, WEAK)

	local function unfinishedDish(c: Candidate): boolean
		local left = seams.portionsLeft(c.entry)
		return left ~= nil and left > 0
	end
	local function eatable(c: Candidate): boolean
		if values.Portions.Dish[c.kind] ~= nil then
			return unfinishedDish(c)
		elseif c.kind == names.Piece then
			return true
		end
		return c.kind == names.Rice and c.attrs[names.Level] ~= levels[#levels]
	end
	local function drinkable(c: Candidate): boolean
		local fill = c.attrs[names.Fill]
		return c.kind == names.Glass and (if type(fill) == "number" then fill else 1) > 0
	end

	-- a whole item's bite (a piece, a rice bowl): FoodActRules.biteStep over the bites its entry has left
	local function biteWhole(c: Candidate): boolean
		local item = if c.kind == names.Rice then I.Rice else I.Piece
		local total = Rules.bitesFor(item, values.Bites)
		local kept = c.attrs[names.Kept]
		local taken = Rules.takenFrom(total, if type(kept) == "number" then kept else nil) + 1
		local step = Rules.biteStep({ kind = item, whole = true, taken = taken, total = total })
		if step.consume then
			seams.remove(c.entry)
			return true
		end
		local attrs: { [string]: any } = {}
		if step.eaten ~= nil then
			attrs[names.Level] = Rules.levelFor(levels, step.eaten)
		end
		attrs[names.Kept] = Rules.keptAfter(total, taken) or deps.none
		seams.write(c.entry, attrs)
		return true
	end

	-- a shared dish's bite: the morsel in progress goes on, else a new one takes its portion
	local function biteDish(character: any, c: Candidate, here: { Candidate }): boolean
		local m = morsels[character]
		if m ~= nil then
			local stillHere = false
			for _, other in here do
				stillHere = stillHere or other.entry == m.dish
			end
			if stillHere then
				m.taken += 1
				if m.taken >= m.total then
					morsels[character] = nil
				end
				return true
			end
			morsels[character] = nil
		end
		if not seams.takePortion(c.entry) then
			return false
		end
		local item = if c.kind == deps.stewKind then I.Spoonful else I.Morsel
		local total = Rules.bitesFor(item, values.Bites)
		if total > 1 then
			morsels[character] = { dish = c.entry, taken = 1, total = total }
		end
		return true
	end

	local function bite(character: any, here: { Candidate }): boolean
		-- a morsel in progress goes on with no new choice
		local m = morsels[character]
		local chosen: Candidate? = nil
		if m ~= nil then
			for _, c in here do
				if c.entry == m.dish then
					chosen = c
				end
			end
		end
		chosen = chosen or NpcBite.choose(here, values.Reach, eatable)
		if chosen == nil then
			return false
		elseif values.Portions.Dish[chosen.kind] ~= nil then
			return biteDish(character, chosen, here)
		end
		return biteWhole(chosen)
	end

	local function sip(here: { Candidate }): boolean
		local c = NpcBite.choose(here, values.Reach, drinkable)
		if c == nil then
			return false
		end
		local fill = c.attrs[names.Fill]
		local before = if type(fill) == "number" then fill else 1
		local key = PourRules.sipsKey(c.attrs[names.Recipe], c.attrs[names.Item], values.WaterItem, values.WaterSips)
		seams.write(c.entry, { [names.Fill] = deps.Interact.sip(before, deps.Interact.sipsFor(key, values)) })
		return true
	end

	return function(character: any, seat: any, kind: string): boolean
		local here = seams.candidates(seat)
		if here == nil then
			return true
		elseif kind == deps.kinds.Bite then
			return bite(character, here)
		elseif kind == deps.kinds.Sip then
			return sip(here)
		end
		deps.say("NpcBite: no bite kind " .. tostring(kind) .. ": nothing eaten")
		return false
	end
end

return NpcBite
