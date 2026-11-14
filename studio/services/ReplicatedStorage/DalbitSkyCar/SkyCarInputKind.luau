--!strict
-- The input a sky car screen reads its key caps by (brief 68 R3; brief 69 items 44 and 45): the last input type as the
-- house prompts' Input (HousePromptRules.Input: Keyboard, Gamepad, Touch), shared by the ride panel and the flying
-- screens so one rule decides it. Roblox API only for the enum.
--   SkyCarInputKind.isPad(kind) -> boolean       a gamepad's input type
--   SkyCarInputKind.of(kind) -> Input             Gamepad for a gamepad's, Touch where the screen is touch first
--                                                (HudViewport.touch: the Studio override included), else Keyboard
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarInputKind. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarInputKind.luau.
local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudViewport = require("../DalbitPlayer/HudViewport")

local Input = HousePromptRules.Input

local PAD: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

local SkyCarInputKind = {}

function SkyCarInputKind.isPad(kind: Enum.UserInputType): boolean
	return PAD[kind] == true
end

function SkyCarInputKind.of(kind: Enum.UserInputType): HousePromptRules.Input
	if PAD[kind] == true then
		return Input.Gamepad
	end
	return if HudViewport.touch(kind == Enum.UserInputType.Touch) then Input.Touch else Input.Keyboard
end

return table.freeze(SkyCarInputKind)
