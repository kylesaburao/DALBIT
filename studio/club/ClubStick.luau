--!strict
-- One glowstick's look (the held sticks' and the thrown ones'): a Neon stick of Kit.ClubLife's StickName, StickWidth
-- and StickLength in StickFinish, with, when asked, the small shadowless PointLight (StickLightColor, StickLightRange,
-- StickLightBrightness). The caller sets how it hangs (welded in a hand by ClubDance.sticks; loose on the floor by
-- ClubThrow) and parents it. Owns no state.
--
--   ClubStick.new(Kit, lit) -> Part   the stick, unparented and anchored (Kit.finish's), with no collision or touch
--   ClubStick.light(stick) -> PointLight?   the stick's light, if it has one
--   ClubStick.HANDS                   the rig's hands, R15's then R6's, and the grip attachment in each (Roblox's
--                                     names): [1] the right, [2] the left
-- ModuleScript at ServerScriptService.DalbitClub.ClubStick. Mirror of studio/club/ClubStick.luau in the project folder.
local ClubStick = {}

-- Kit's type from its fixed location (a type only, never run, so the offline tests that load ClubDance need no game):
-- the caller passes the Kit it required
export type Kit = typeof(require(game:GetService("ServerStorage").DalbitBuild.Kit))
export type Hand = { hand: string, arm: string, grip: string }

local POINT_LIGHT = "PointLight" -- the class of the stick's light
local PART = "Part" -- the stick's class

ClubStick.HANDS = table.freeze({
	table.freeze({ hand = "RightHand", arm = "Right Arm", grip = "RightGripAttachment" }) :: Hand,
	table.freeze({ hand = "LeftHand", arm = "Left Arm", grip = "LeftGripAttachment" }) :: Hand,
})

function ClubStick.new(Kit: Kit, lit: boolean): Part
	local C = Kit.ClubLife
	local stick = Instance.new(PART) :: Part
	stick.Name = C.StickName
	stick.Size = Vector3.new(C.StickWidth, C.StickWidth, C.StickLength)
	Kit.finish(stick, C.StickFinish, { decor = true, CastShadow = false })
	if lit then
		local light = Instance.new(POINT_LIGHT) :: PointLight
		light.Color = C.StickLightColor
		light.Range = C.StickLightRange
		light.Brightness = C.StickLightBrightness
		light.Shadows = false
		light.Parent = stick
	end
	return stick
end

function ClubStick.light(stick: BasePart): PointLight?
	return stick:FindFirstChildOfClass(POINT_LIGHT) :: PointLight?
end

return table.freeze(ClubStick)
