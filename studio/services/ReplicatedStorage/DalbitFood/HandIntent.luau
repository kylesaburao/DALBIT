--!strict
-- HandIntent: the act a click or a tap makes (phase 6b3-A, sub-tasks A2 and A3; contract C2's acts). Pure Luau with no
-- Roblox API: the hit (what the hand or tap is on) and the held state are passed in, so the offline tests drive it.
-- The server checks every act; this only picks which one to ask for.
--   Holding something: at your mouth, Eat (the head is no target, brief 37 answer 8, so the mouth hit is set by no
-- client); the hand-held pourer (HandTarget.POURS: the steel water bottle) on a glass entry (one standing on the table)
-- or on a diner holding a glass begins a pour (PourBegin; the release is PourEnd), and on the grill or the stew pot
-- (hit.splash, your own table's) splashes it (Douse, StewWater: one act, no release); food on another diner feeds them; a
-- Piece or a Wrap on a dipping dish's spot is a Dip; on a spot that takes it, Place (with the landing for an area spot).
-- A drink (Hand.isDrink) onto a spot that takes it but is full (hit.full) is no act and silent: nothing is sent and
-- nothing sounds (answer 138); other kinds still send the Place, and the server's Spot refusal ticks. A spot that won't
-- take it, or a diner it can't go to, is no act and the soft tick. A click on nothing is no act and silent: a soju or
-- beer bottle's swig is its tool's (ToolIntent, answers 147, 148).
-- Empty-handed (brief 74 item 35; docs/detail-notes/74/two-tools-contract.md section 3): with the seated SCISSORS out,
-- a grill piece is cut where the hand is (Cut; the server refuses a piece too short to cut); any other pickable, with
-- the SCISSORS, the CHOPSTICKS or no seated tool out, is a Pick, which loads it into the chopsticks (raw meat, cooked
-- food, banchan, rice and stew alike; a drink becomes its own tool), except that a leaf on your own plate with the
-- CHOPSTICKS or nothing out folds into a Wrap; nothing is nothing. A right click (Return) sends a held item back; with
-- nothing held it is nothing.
--
--   HandIntent.SEAT                              the seated tools' gear values (Kit.Food.Tools.GearAttribute): Chopsticks,
--                                                Scissors
--   HandIntent.emptyHit() -> Hit                 a hit on nothing, for the caller to fill
--   HandIntent.press(held, hit) -> Intent        held { kind: Hand.ITEM?, tool: a HandIntent.SEAT value? }: kind the
--                                                HeldKind attribute, tool the seated Tool out (HandTools.seated)
--   HandIntent.release(pouring) -> Intent        the press's end: PourEnd while a pour runs
--   HandIntent.back(held) -> Intent              a right click
--   HandIntent.toast() -> Intent                 the Toast act (raise what you hold); the toast key is FoodClient's
-- An Intent's act is nil for no act (tick: the soft tick for something under the cursor that refused it); its fields are the act's arguments in C2's order:
-- key, id (an entry, a spot, a glass, a leaf; for a held glass Hand.TARGET.Held's diner's name), pieceId, at (a
-- landing in the table's frame, the client converts it), cut (0..1), diner.
-- ModuleScript at ReplicatedStorage.DalbitFood.HandIntent. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandIntent.luau.

local Hand = require("./Hand")
local Spots = require("./Spots")
local HandTarget = require("./HandTarget")

local HandIntent = {}

local A, I = Hand.ACT, Hand.ITEM

export type HeldState = { kind: string?, tool: string? }

HandIntent.SEAT = table.freeze({
	Chopsticks = Hand.UTENSIL.Chopsticks :: string,
	Scissors = "Scissors" :: string,
})

-- What the hand or the tap is on. diner is another diner's character (any: a Model on the client); dinerGlass is true
-- when that diner holds a glass; glass is true when the pickable is a glass entry; cut is 0..1 along a grill piece;
-- full is true when the spot has no room left (Spots.room on what stands there); splash is the act the water bottle
-- makes over what the cursor is on (HandTarget.splashAt: Douse on the grill, StewWater on the stew pot).
export type Hit = {
	key: string?,
	item: HandTarget.Pickable?,
	glass: boolean,
	spot: Spots.Spot?,
	at: Spots.Point?,
	mouth: boolean,
	full: boolean,
	diner: any?,
	dinerName: string?,
	dinerGlass: boolean,
	cut: number,
	splash: Hand.Act?,
}

export type Intent = {
	act: Hand.Act?,
	tick: boolean,
	pour: boolean,
	key: string?,
	id: string?,
	pieceId: string?,
	at: Spots.Point?,
	cut: number?,
	diner: any?,
}

local function none(tick: boolean): Intent
	return { act = nil, tick = tick, pour = false }
end

local function act(a: Hand.Act): Intent
	return { act = a, tick = false, pour = false }
end

-- the held kinds a pour comes from
local POURS = HandTarget.POURS
-- the held kinds a dip takes
local DIPS = table.freeze({ [I.Piece] = true, [I.Wrap] = true } :: { [string]: boolean })

function HandIntent.emptyHit(): Hit
	return { glass = false, mouth = false, full = false, dinerGlass = false, cut = 0.5 }
end

local function holding(kind: string, hit: Hit): Intent
	if hit.mouth then
		return act(A.Eat)
	end
	if POURS[kind] == true then
		local item = hit.item
		if hit.glass and item ~= nil then
			local i = act(A.PourBegin)
			i.key, i.id, i.pour = item.key, item.id, true
			return i
		elseif hit.diner ~= nil and hit.dinerGlass and hit.dinerName ~= nil then
			local i = act(A.PourBegin)
			i.key, i.id, i.pour = Hand.TARGET.Held, hit.dinerName, true
			return i
		elseif hit.splash ~= nil then
			local i = act(hit.splash)
			i.key = hit.key
			return i
		end
	end
	if hit.diner ~= nil and not Hand.isDrink(kind :: Hand.ItemKind) then
		local i = act(A.Feed)
		i.diner = hit.diner
		return i
	end
	local spot = hit.spot
	if spot ~= nil and spot.kind == Spots.KIND.Dip and DIPS[kind] == true then
		local i = act(A.Dip)
		i.key, i.id = hit.key, spot.id
		return i
	end
	if spot ~= nil and Spots.accepts(spot.kind, kind) then
		if hit.full and Hand.isDrink(kind :: Hand.ItemKind) then
			return none(false) -- a drink onto a full spot: nothing happens (answer 138)
		end
		local i = act(A.Place)
		i.key, i.id = hit.key, spot.id
		if Spots.AREA[spot.kind] == true then
			i.at = hit.at
		end
		return i
	end
	-- the tick only for something there that refused it; a click on nothing is silent
	return none(spot ~= nil or hit.diner ~= nil)
end

local function empty(tool: string?, hit: Hit): Intent
	local item = hit.item
	if item == nil then
		return none(false)
	end
	local scissors = tool == HandIntent.SEAT.Scissors
	if scissors and item.pieceId ~= nil then
		local i = act(A.Cut)
		i.key, i.pieceId, i.cut = item.key, item.pieceId, hit.cut
		return i
	end
	if not scissors and item.kind == I.Leaf and item.ownPlate then
		local i = act(A.Wrap)
		i.key, i.id = item.key, item.id
		return i
	end
	local i = act(A.Pick)
	i.key, i.id, i.pieceId = item.key, item.id, item.pieceId
	return i
end

function HandIntent.press(held: HeldState, hit: Hit): Intent
	local kind = held.kind
	if kind ~= nil then
		return holding(kind, hit)
	end
	return empty(held.tool, hit)
end

function HandIntent.release(pouring: boolean): Intent
	return if pouring then act(A.PourEnd) else none(false)
end

function HandIntent.toast(): Intent
	return act(A.Toast)
end

function HandIntent.back(held: HeldState): Intent
	if held.kind ~= nil then
		return act(A.Return)
	end
	return none(false)
end

return table.freeze(HandIntent)
