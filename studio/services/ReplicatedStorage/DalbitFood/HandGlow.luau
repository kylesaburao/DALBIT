--!strict
-- HandGlow: what glows and how brightly (phase 6b3-A, sub-task A2; brief 22 item 43's hand round). Pure Luau with no
-- Roblox API: values are passed in, so the offline tests drive it. The glows are only the diner's own; a phone shows
-- none.
--   With an empty hand only the pick target glows (GlowBright): the table never lights up at once. With something held,
-- every spot that accepts it and has room glows GlowDim (a full spot stops glowing), the spot under the hand GlowBright
-- (its ghost at the landing), the glass under the cursor GlowBright while a pourer (HandTarget.POURS) is held, and your
-- head GlowBright while the hand is at your mouth. An outline's opacity moves
-- toward its level at GlowBright per GlowFade seconds (fading in over about GlowFade), then holds: no pulse.
--
--   HandGlow.spots(out, heldKind, spots, hovered, entries, t)   fills out[spotId] = level (cleared first; none empty-handed)
--   HandGlow.ring(heldKind, preview) -> boolean             a food or drink in hand with no visible ghost
--   HandGlow.pickLevel(heldKind, hasPick, t) -> number          the pick target's level (0 holding a non-pourer)
--   HandGlow.mouthLevel(held, atMouth, t) -> number             your head's level
--   HandGlow.fade(current, target, dt, t) -> number             one step of an outline's opacity toward its level
--   HandGlow.transparency(level) -> number                      an outline's Transparency for a level
-- t is Kit.Food.Hand (GlowDim, GlowBright, GlowFade).
-- ModuleScript at ReplicatedStorage.DalbitFood.HandGlow. Mirror of studio/services/ReplicatedStorage/DalbitFood/HandGlow.luau.

local Spots = require("./Spots")
local HandRules = require("./HandRules")
local HandTarget = require("./HandTarget")

local HandGlow = {}

export type Tuning = { GlowDim: number, GlowBright: number, GlowFade: number }

export type Levels = { [string]: number }

function HandGlow.spots(
	out: Levels,
	heldKind: string?,
	spots: { Spots.Spot },
	hovered: Spots.Spot?,
	entries: { Spots.Standing },
	t: Tuning
)
	table.clear(out)
	if heldKind == nil then
		return
	end
	for _, spot in spots do
		if Spots.accepts(spot.kind, heldKind) and Spots.room(spot, entries) > 0 then
			out[spot.id] = t.GlowDim
		end
	end
	if hovered ~= nil and out[hovered.id] ~= nil then
		out[hovered.id] = t.GlowBright
	end
end

function HandGlow.ring(heldKind: string?, preview: boolean): boolean
	return not preview and HandRules.holdsFood(heldKind)
end

function HandGlow.pickLevel(heldKind: string?, hasPick: boolean, t: Tuning): number
	if not hasPick then
		return 0
	end
	if heldKind ~= nil and HandTarget.POURS[heldKind] ~= true then
		return 0
	end
	return t.GlowBright
end

function HandGlow.mouthLevel(held: boolean, atMouth: boolean, t: Tuning): number
	return if held and atMouth then t.GlowBright else 0
end

function HandGlow.fade(current: number, target: number, dt: number, t: Tuning): number
	if t.GlowFade <= 0 then
		return target
	end
	local step = t.GlowBright / t.GlowFade * dt
	if current < target then
		return math.min(target, current + step)
	end
	return math.max(target, current - step)
end

function HandGlow.transparency(level: number): number
	return 1 - math.clamp(level, 0, 1)
end

return table.freeze(HandGlow)
