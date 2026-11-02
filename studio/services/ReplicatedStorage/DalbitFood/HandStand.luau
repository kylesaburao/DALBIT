--!strict
-- HandStand: the hand on foot (the user, 2026-11-01; contract C2 in docs/detail-notes/6b/interfaces.md "6b3"). Pure Luau
-- with no Roblox API: values are passed in, in the world's frame (studs, x and z flat), so the offline tests
-- (tests/hand_stand.luau) drive every rule. HandClient and HandScene wire it; seated, none of it applies.
--   On foot there is no table frame: the hover is the cursor's ray alone. Empty-handed, exactly the pickable the ray hits
-- (HandScene lists only those you may pick, within reach), else nothing: no footprint or seat-table fallback. Holding a
-- pourer (HandTarget.POURS), a glass the ray hits; else, holding anything, the spot nearest the ray's hit point
-- (HandTarget.spotUnder) among the spots HandScene lists (the free ones of a table you may use, within reach).
--   A right click puts the held item on the free spot nearest you that takes it, among those same spots, else back where
-- it came from (HandIntent.back's Return). The water bottle (HandTarget.POURS) always goes back where it came from: no
-- table has a spot of its own for it, and a drink spot is a place glass's. When the server refuses that put back's
-- Place, the client sends the Return instead (HandStand.retry), so nothing stays in hand.
--   The arm: empty-handed it keeps the walk's swing (the IK's weight 0) and reaches only on a click, out to what was
-- clicked and back over StandReachTime; holding something it carries it at chest height (Kit.Food.Hand.Carry) and the
-- click's reach goes out from there. Another diner's standing arm plays the same reach from what its client sends: the
-- reach point as the target and the reach's share as the lean, judged spent once StandReachTime and Delay have passed
-- since its last sample (an unreliable send may be lost).
--
--   HandStand.listed(class, member, distance, reach) -> boolean   whether a spot is one the standing hand lists (glows,
--                                          places on): its table's HandRules.mayUse (Open, or your group's) and its
--                                          Pivot within reach (HandRules.reaches)
--   HandStand.target(heldKind, rayPick, rayAt, spots, standing, radius) -> Pickable?, Spot?, Point?
--   HandStand.putBack(held, spots, standing, at, keyOf, idOf) -> Intent   at: your root's flat point; keyOf and idOf map
--                                          a listed spot's id to its table key and its own spot id; Place (with the
--                                          landing for an area spot) or HandIntent.back's; a bottle always the latter
--   HandStand.retry(pending, seq, ok, held) -> Intent?   pending: the seq of the put back's Place waiting on its
--                                          answer; seq and ok: a HandResult's. HandIntent.back's when that Place was
--                                          refused and something is still held, else nil
--   HandStand.pulse(left, t) -> number     0..1: the click's reach with `left` seconds of it to go (out and back)
--   HandStand.arm(holding, pulse) -> weight, toward   the IK's weight, and the share from the chest carry point toward
--                                          the reach point
--   HandStand.otherPulse(lean, age, t) -> number   another diner's reach from its sampled lean and its newest sample's
--                                          age in seconds
--   HandStand.carrySide(leftHanded) -> number      +1 right of the chest, -1 left (LEFT-HANDED)
-- t is Kit.Food.Hand (StandReachTime, Delay).
-- ModuleScript at ReplicatedStorage.DalbitFood.HandStand. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandStand.luau.

local Hand = require("./Hand")
local HandRules = require("./HandRules")
local Spots = require("./Spots")
local HandTarget = require("./HandTarget")
local HandIntent = require("./HandIntent")

local HandStand = {}

export type Tuning = { StandReachTime: number, Delay: number }

function HandStand.listed(class: string?, member: boolean, distance: number?, reach: number): boolean
	return (HandRules.mayUse(class, member)) and HandRules.reaches(distance, reach)
end

function HandStand.target(
	heldKind: string?,
	rayPick: HandTarget.Pickable?,
	rayAt: Spots.Point?,
	spots: { Spots.Spot },
	standing: { Spots.Standing },
	radius: number
): (HandTarget.Pickable?, Spots.Spot?, Spots.Point?)
	if heldKind == nil then
		return rayPick, nil, nil
	end
	local rayKind = if rayPick ~= nil then rayPick.kind else nil
	if HandTarget.POURS[heldKind] == true and rayKind ~= nil and HandTarget.GLASSES[rayKind] == true then
		return rayPick, nil, nil
	end
	if rayAt == nil then
		return nil, nil, nil
	end
	local spot, landing = HandTarget.spotUnder(spots, rayAt, heldKind, standing, radius)
	return nil, spot, landing
end

function HandStand.putBack(
	held: HandIntent.HeldState,
	spots: { Spots.Spot },
	standing: { Spots.Standing },
	at: Spots.Point,
	keyOf: { [string]: string },
	idOf: { [string]: string }
): HandIntent.Intent
	local kind = held.kind
	if kind ~= nil and HandTarget.POURS[kind] == true then
		return HandIntent.back(held)
	end
	local spot = if kind ~= nil then Spots.nearest(spots, at, kind, standing) else nil
	local key = if spot ~= nil then keyOf[spot.id] else nil
	local id = if spot ~= nil then idOf[spot.id] else nil
	if spot == nil or key == nil or id == nil then
		return HandIntent.back(held)
	end
	return {
		act = Hand.ACT.Place,
		tick = false,
		pour = false,
		key = key,
		id = id,
		at = if Spots.AREA[spot.kind] == true then Spots.landing(spot, at) else nil,
	}
end

function HandStand.retry(pending: number?, seq: any, ok: any, held: HandIntent.HeldState): HandIntent.Intent?
	if pending == nil or type(seq) ~= "number" or seq ~= pending or ok == true then
		return nil
	end
	local intent = HandIntent.back(held)
	return if intent.act ~= nil then intent else nil
end

function HandStand.pulse(left: number, t: Tuning): number
	local span = t.StandReachTime
	if span <= 0 or left <= 0 or left >= span then
		return 0
	end
	return math.sin(math.pi * (1 - left / span))
end

function HandStand.arm(holding: boolean, pulse: number): (number, number)
	local p = math.clamp(pulse, 0, 1)
	if holding then
		return 1, p
	end
	return p, 1
end

function HandStand.otherPulse(lean: number, age: number, t: Tuning): number
	if age > t.StandReachTime + t.Delay then
		return 0
	end
	return math.clamp(lean, 0, 1)
end

function HandStand.carrySide(leftHanded: any): number
	return if leftHanded == true then -1 else 1
end

return table.freeze(HandStand)
