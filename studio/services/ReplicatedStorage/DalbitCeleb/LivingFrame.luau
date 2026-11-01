--!strict
-- The living photocard's arithmetic (docs/DIRECTOR-HANDOFF.md "Next session's scope", answers 2, 5, 9, 13, 14, 15):
-- pure Luau on plain numbers, so the offline test (studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau)
-- drives it. `L` is Kit.Celeb.Living. The framing is MenuCardLayout's (the MENU cards' camera), read with L's
-- FieldOfView, Fill and Pitch. A tilt is degrees, positive with the camera round to the person's +X (the card's
-- +X: the camera stands in front of the person's -Z face, as MenuCardLayout.offset's yaw 0).
--
--   LivingFrame.crop(headTop, torsoTop, torsoH, torsoW, torsoD, aspect, L) -> (number, number)
--       the head-and-shoulders crop on a rig's heights in its own frame (studs): the box from the head's top to
--       L.foot of the UpperTorso's height under its top, torsoW by torsoD across; returns the box's middle height and
--       the camera's distance from it for a screen `aspect` (width over height) wide
--   LivingFrame.yaw(starId, tilt, still, L) -> number   the camera's yaw round the person: the star's still view
--       (L.yaw, 0 where absent) plus the tilt held within L.tilt each way; the still view alone when still (reduce
--       motion)
--   LivingFrame.shimmer(tilt, L) -> number   the shimmer band's offset across the screen (a UIGradient's Offset.X):
--       half of L.shimmer.travel at either end of the tilt
--   LivingFrame.viewTilt(x, z, L) -> number   the tilt for a viewer at (x, z) in the card's own frame (its front faces
--       -Z): the angle round the card's up from its front's normal to the viewer, held within L.tilt
--   LivingFrame.pointerTilt(u, L) -> number   the tilt for a cursor `u` across an album card (0 its left edge, 1 its
--       right): the view swings to the side the cursor is on, L.tilt at either edge
--   LivingFrame.blinkGap(u, L) -> number   seconds to the next blink for a draw `u` in 0..1 (L.blink.every's range)
--   LivingFrame.resized(painted, width) -> boolean   whether a painted side laid out `painted` px wide (0: not painted
--       yet) paints or rescales for its holder's new `width`: only a real width (> 0) that differs
-- ModuleScript at ReplicatedStorage.DalbitCeleb.LivingFrame. Mirror of
-- studio/services/ReplicatedStorage/DalbitCeleb/LivingFrame.luau in the project folder.
local MenuCardLayout = require("../DalbitFood/MenuCardLayout")

local LivingFrame = {}

local function within(tilt: number, L: any): number
	local range: number = L.tilt
	return math.clamp(tilt, -range, range)
end

function LivingFrame.crop(
	headTop: number,
	torsoTop: number,
	torsoH: number,
	torsoW: number,
	torsoD: number,
	aspect: number,
	L: any
): (number, number)
	local foot = torsoTop - L.foot * torsoH
	local height = headTop - foot
	return (headTop + foot) / 2, MenuCardLayout.distance(torsoW, height, torsoD, aspect, L)
end

function LivingFrame.yaw(starId: string, tilt: number, still: boolean, L: any): number
	local base: number? = L.yaw[starId]
	local at = if base ~= nil then base else 0
	if still then
		return at
	end
	return at + within(tilt, L)
end

function LivingFrame.shimmer(tilt: number, L: any): number
	return within(tilt, L) / L.tilt * L.shimmer.travel / 2
end

function LivingFrame.viewTilt(x: number, z: number, L: any): number
	return within(math.deg(math.atan2(x, -z)), L)
end

function LivingFrame.pointerTilt(u: number, L: any): number
	-- the screen's right is the person's -X (the camera faces +Z), so a cursor on the right swings the camera to -X
	return within((0.5 - math.clamp(u, 0, 1)) * 2 * L.tilt, L)
end

function LivingFrame.blinkGap(u: number, L: any): number
	local every = L.blink.every
	return every[1] + math.clamp(u, 0, 1) * (every[2] - every[1])
end

function LivingFrame.resized(painted: number, width: number): boolean
	return width > 0 and width ~= painted
end

return table.freeze(LivingFrame)
