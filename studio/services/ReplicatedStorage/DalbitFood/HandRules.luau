--!strict
-- HandRules: the server's rules for the hand's acts, and the client's pickable resolver (phase 6b3-B2, brief 31;
-- contract C2 and C3 in docs/detail-notes/6b/interfaces.md "6b3"). Pure Luau with no Roblox API: facts are passed in, so the offline tests
-- (tests/hand_rules.luau) drive every rule, two diners at one table included. The server (HandServer, EatHand) builds
-- the facts from the world; nothing here trusts a client value.
--
--   HandRules.TABLE_ACTS[act]          true for the acts that need the table (C8's access): Pick, Place, Cut, Dip, Wrap,
--                                      PourBegin, Feed, Douse and StewWater; Eat, Toast, Return and PourEnd go anywhere
--   HandRules.access(class, member, seatedHere, inReach) -> ok, reason?   an Assigned table: a member (Member) seated at
--                                      it (Reach); an Open table: within reach (Reach)
--   HandRules.presence(seated, itemsInReach, holding) -> on, key?   C2's HandOn and HandKey: seated at any table (a
--                                      grill's or a tablet place's key, spots or none) the hand is on at that key; on
--                                      foot it is on by standingOn with no key (the standing hand reads every table in
--                                      reach, so no one key names it, and a key that followed you would restart the hand
--                                      at every table you pass)
--   HandRules.standingOn(itemsInReach, holding) -> boolean   on foot (the user, 2026-11-01): on while at least one item
--                                      you may pick lies within Kit.Food.Eat.Reach, or while you hold something (an item
--                                      or the scissors: holdsFood); no button and no standing still
--   HandRules.holdsFood(heldKind, utensil) -> boolean   whether the hand holds something of its own (the on-foot hand's
--                                      holding, and HandStand's raised arm): a HeldKind that is a Hand.ITEM kind other
--                                      than Card (a held photocard is the celebrity system's, not the hand's), or the
--                                      Scissors utensil with nothing in hand; nil or any other kind does not hold
--   HandRules.standingReach(wasOn, reach, offMargin) -> number   the reach an on-foot presence pass counts items within:
--                                      reach to turn on, reach + offMargin (Kit.Food.Hand.StandOffMargin) to stay on, so
--                                      the hand doesn't flicker at the reach's edge
--   HandRules.mayUse(class, member) -> ok, reason?   a table whose spots you may place on standing: an Open one, or one
--                                      you are a member of (your group); any other is Member. A class of nil counts as
--                                      Assigned
--   HandRules.mayMixHeld(isHolder, mixerKey, holderKey) -> ok, reason?   a shot mixed into a glass a diner holds out (brief
--                                      37 answer 63, narrowed by the user, 2026-11-16: tablemates only): the holder's own, or
--                                      by a diner seated at the same table key as the holder (the same sameness Feed
--                                      judges); a stranger, or a holder seated nowhere, is Member
--   HandRules.extentNear(dx, dz, sizeX, sizeZ, reach) -> boolean   whether a table top's extent (its Spots folder's
--                                      Size, centred on its Pivot; dx, dz the flat offset to it) may hold a point within
--                                      reach: false only when the whole top is farther, so a scan may skip that table
--   HandRules.mayPick(group, class, member) -> ok, reason?   what a diner may pick (the user, 2026-11-01: everything
--                                      except items not part of your table group): an item in no group (group nil), an
--                                      Open table's (class Open), or one at a table you are a member of (member:
--                                      Tables.isMember on the server; your HandKey or your Dine place's key on the
--                                      client); any other is Member. A class of nil counts as Assigned
--   HandRules.reaches(distance, reach) -> boolean   whether a picked entry is within reach (Kit.Food.Eat.Reach) of the
--                                      diner: a table key can span a zone (Eclipse_1, a lounge), so its access alone
--                                      doesn't bound the pick; an unknown distance does not reach
--   HandRules.check(act, facts) -> ok, reason?   the order every act is judged in: alive, the table's access (TABLE_ACTS,
--                                      when facts.class is given; HandServer judges it before dispatch, an NPC is trusted),
--                                      the hand (Pick and the scissors need it empty: Busy; the others need it full:
--                                      Gone), the target (gone: Gone; held by someone else: Missed; a Pick off a shared
--                                      dish with no portion left, plate or stew alike: Gone, so nothing is lifted or
--                                      carried, brief 37 answer 142; a Pick whose lift needs room on the grill, a strip
--                                      off a platter, with room 0 there: Spot, so no strip is held that nothing takes),
--                                      the spot (accepts the held kind and has room: Spot)
--   HandRules.lift(target, cfg) -> Lift?        what picking an entry makes: the held kind, whether the entry lifts whole
--                                      (your rice bowl, a drink, a taken piece, a leaf on a plate, a morsel laid on a
--                                      plate) or one morsel, spoonful, strip or side comes off it (the dish stays), and the
--                                      utensil (C3: the tool rest's scissors make Utensil Scissors with nothing held);
--                                      carried: a whole entry held on its utensil (what the hand laid on a plate, FoodKind
--                                      Morsel: it has no model of its own to hold; a laid wrap or side as its own kind,
--                                      target.laid); nil: not pickable
--   HandRules.grillLift(piece) -> ItemKind      a grill piece in the hand: a side is a Side; a piece not yet done is a
--                                      Strip (tongs: it goes back only to the grill); a done piece, a strip's piece cut
--                                      or not, is a Piece (eaten, set on a plate: cutting never blocks eating, brief 74
--                                      item 33)
--   HandRules.pickableOf(chain, at, slabOf) -> P?   the hand client's pickable under a ray's hit (HandScene.pickableOf):
--                                      chain is the hit and its ancestors, nearest first; each is looked up in `at` (the
--                                      scene's read pickables by Model or slab), else through slabOf (a near grill piece's
--                                      meat model to its slab, TableDetail.live.slabOf) in `at`; nil when none is
-- Types: Facts, Target, Lift, LiftCfg, GrillFacts.
-- ModuleScript at ReplicatedStorage.DalbitFood.HandRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandRules.luau.

local Hand = require("./Hand")
local Spots = require("./Spots")

local HandRules = {}

local A, R, I, U = Hand.ACT, Hand.REASON, Hand.ITEM, Hand.UTENSIL

export type Facts = {
	alive: boolean,
	holding: string?, -- the held Hand.ITEM kind, nil for an empty hand
	utensil: string?, -- the Utensil now
	class: string?, -- the target table's Spots.CLASS, nil when the act names no table
	member: boolean,
	seatedHere: boolean,
	inReach: boolean,
	gone: boolean?, -- the target names nothing there
	taken: boolean?, -- the target is in someone else's hand (a contested grab: the first click won)
	portionsLeft: number?, -- a Pick's target's portions left when it is a shared dish (EatFood's count), else nil
	spotKind: string?, -- a Place's spot kind
	room: number?, -- a Place's room left on that spot; a Pick's room for its lift on the grill (a platter strip), else nil
}

-- an entry as the server reads it for a pick
export type Target = {
	foodKind: string?,
	recipe: string?,
	item: string?,
	frozenPiece: boolean, -- a taken grill piece (Grill-encoded, Frozen)
	kimchi: boolean, -- a banchan dish of kimchi: its morsel is a grill side (item 43)
	laid: string?, -- a laid entry's own Hand.ITEM kind (Hand.ENTRY.Item), nil for any other
}

export type LiftCfg = {
	Piece: string, -- Kit.Food.Eat.Piece
	SpoonItems: { [string]: boolean }, -- Kit.Food.Hand.SpoonItems
	Kind: { [string]: string }, -- the FoodKind values: Glass, Bottle, Meat, Banchan, Stew, Plate, Side, Rice, Morsel
	Recipe: { [string]: string }, -- the recipes: ToolRest, Basket, LettuceLeaf, WaterBottle
}

export type Lift = { kind: string?, whole: boolean, utensil: string, carried: boolean }

export type GrillFacts = { side: boolean, done: boolean }

HandRules.TABLE_ACTS = table.freeze({
	[A.Pick] = true,
	[A.Place] = true,
	[A.Cut] = true,
	[A.Dip] = true,
	[A.Wrap] = true,
	[A.PourBegin] = true,
	[A.Feed] = true,
	[A.Douse] = true,
	[A.StewWater] = true,
} :: { [string]: boolean })

-- the acts made with an empty hand (Cut holds the scissors, which are a utensil, not an item)
local EMPTY_HAND = table.freeze({ [A.Pick] = true, [A.Wrap] = true, [A.Cut] = true } :: { [string]: boolean })
-- the acts that need nothing in hand to stand (Toast raises an empty hand; Return puts the scissors back)
local ANY_HAND = table.freeze({ [A.Toast] = true, [A.Return] = true, [A.PourEnd] = true } :: { [string]: boolean })

function HandRules.access(class: string?, member: boolean, seatedHere: boolean, inReach: boolean): (boolean, string?)
	if class == Spots.CLASS.Open then
		return inReach, if inReach then nil else R.Reach
	end
	if not member then
		return false, R.Member
	end
	if not seatedHere then
		return false, R.Reach
	end
	return true, nil
end

-- the kinds the hand itself holds are every Hand.ITEM kind but Card: the celebrity photocard's (Kit.Celeb.Held), which
-- shares the HeldKind attribute but is never lifted by the hand
function HandRules.holdsFood(heldKind: string?, utensil: string?): boolean
	if utensil == U.Scissors then
		return true
	end
	return heldKind ~= nil and heldKind ~= I.Card and Hand.itemKind(heldKind) ~= nil
end

function HandRules.standingOn(itemsInReach: number, holding: boolean): boolean
	return holding or itemsInReach > 0
end

function HandRules.standingReach(wasOn: boolean, reach: number, offMargin: number): number
	return if wasOn then reach + offMargin else reach
end

function HandRules.presence(seated: string?, itemsInReach: number, holding: boolean): (boolean, string?)
	if seated ~= nil then
		return true, seated
	end
	return HandRules.standingOn(itemsInReach, holding), nil
end

function HandRules.mayUse(class: string?, member: boolean): (boolean, string?)
	if class == Spots.CLASS.Open or member then
		return true, nil
	end
	return false, R.Member
end

function HandRules.mayMixHeld(isHolder: boolean, mixerKey: string?, holderKey: string?): (boolean, string?)
	if isHolder or (mixerKey ~= nil and mixerKey == holderKey) then
		return true, nil
	end
	return false, R.Member
end

function HandRules.extentNear(dx: number, dz: number, sizeX: number, sizeZ: number, reach: number): boolean
	local halfDiagonal = math.sqrt(sizeX * sizeX + sizeZ * sizeZ) / 2
	return math.sqrt(dx * dx + dz * dz) - halfDiagonal <= reach
end

function HandRules.mayPick(group: string?, class: string?, member: boolean): (boolean, string?)
	if group == nil or class == Spots.CLASS.Open or member then
		return true, nil
	end
	return false, R.Member
end

function HandRules.reaches(distance: number?, reach: number): boolean
	return distance ~= nil and distance <= reach
end

function HandRules.check(act: string, f: Facts): (boolean, string?)
	if not f.alive then
		return false, R.Gone
	end
	if HandRules.TABLE_ACTS[act] == true and f.class ~= nil then
		local ok, why = HandRules.access(f.class, f.member, f.seatedHere, f.inReach)
		if not ok then
			return false, why
		end
	end
	if EMPTY_HAND[act] == true then
		if f.holding ~= nil then
			return false, R.Busy
		end
		if act == A.Cut and f.utensil ~= U.Scissors then
			return false, R.Busy
		end
	elseif ANY_HAND[act] ~= true and f.holding == nil then
		return false, R.Gone
	end
	if f.gone == true then
		return false, R.Gone
	end
	if f.taken == true then
		return false, R.Missed
	end
	if act == A.Pick and f.portionsLeft ~= nil and f.portionsLeft <= 0 then
		return false, R.Gone
	end
	if act == A.Pick and f.room ~= nil and f.room <= 0 then
		return false, R.Spot
	end
	if act == A.Place then
		local kind, holding = f.spotKind, f.holding
		if kind == nil or holding == nil or not Spots.accepts(kind :: Spots.Kind, holding) then
			return false, R.Spot
		end
		if (f.room or 0) <= 0 then
			return false, R.Spot
		end
	end
	return true, nil
end

local function lift(kind: string?, whole: boolean, utensil: string?, carried: boolean?): Lift
	return {
		kind = kind,
		whole = whole,
		utensil = if utensil ~= nil then utensil else Hand.utensilFor((kind or I.Piece) :: Hand.ItemKind),
		carried = carried == true,
	}
end

function HandRules.lift(t: Target, cfg: LiftCfg): Lift?
	local K, RC = cfg.Kind, cfg.Recipe
	if t.frozenPiece then
		return lift(I.Piece, true)
	end
	local recipe, fk = t.recipe, t.foodKind
	if recipe == RC.ToolRest then
		return lift(nil, false, U.Scissors)
	elseif recipe == RC.Basket then
		return lift(I.Leaf, false)
	elseif recipe == RC.LettuceLeaf then
		return lift(I.Leaf, true)
	elseif fk == K.Glass then
		return lift(I.Glass, true)
	elseif fk == K.Bottle then
		return lift(if recipe == RC.WaterBottle then I.Water else I.Bottle, true)
	elseif fk == K.Rice then
		return lift(I.Rice, true)
	elseif fk == K.Morsel then
		-- what the hand laid on a plate: carried whole as itself (a wrap or a side keeps its kind, its bites and its dip)
		local laid = if t.laid == I.Wrap or t.laid == I.Side then t.laid else I.Morsel
		return lift(laid, true, nil, true)
	elseif fk == K.Meat then
		return lift(I.Strip, false)
	elseif fk == K.Banchan then
		return lift(if t.kimchi then I.Side else I.Morsel, false)
	elseif fk == K.Stew then
		return lift(I.Spoonful, false)
	elseif fk == K.Side then
		return lift(I.Side, false)
	elseif fk == K.Plate then
		local spoon = t.item ~= nil and cfg.SpoonItems[t.item] == true
		return lift(if spoon then I.Spoonful else I.Morsel, false)
	end
	return nil
end

function HandRules.grillLift(p: GrillFacts): string
	if p.side then
		return I.Side
	end
	if not p.done then
		return I.Strip
	end
	return I.Piece
end

function HandRules.pickableOf<K, P>(chain: { K }, at: { [K]: P }, slabOf: (K) -> K?): P?
	for _, node in chain do
		local p = at[node]
		if p ~= nil then
			return p
		end
		local slab = slabOf(node)
		local viaSlab = if slab ~= nil then at[slab] else nil
		if viaSlab ~= nil then
			return viaSlab
		end
	end
	return nil
end

return table.freeze(HandRules)
