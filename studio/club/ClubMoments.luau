--!strict
-- ECLIPSE's bought moment for other server systems (brief 61 item 31): the confetti burst, and who stands in ECLIPSE.
-- A thin layer over ClubLights (the one writer of the cue attributes): nothing here writes an attribute.
--   ClubMoments.confetti() -> boolean   a confetti burst now in ECLIPSE's venue (ClubLights.request with
--                                       ClubLightsNames.Kind.Confetti and no venue id); false, warned by ClubLights,
--                                       while ClubLife's Configuration isn't there. It runs beside the cue running
--   ClubMoments.confettiSeconds         how long a burst lasts: ClubBlastsConfig.Confetti.Seconds
--   ClubMoments.inEclipse(player) -> boolean   the player's root part is inside ECLIPSE with its vestibule
--                                       (ClubZone.inside over Kit.clubPlate, the plate box VipBooths and the profile's
--                                       Eclipse area read, the root taken into the plate through the building frame,
--                                       Kit.Building); false with no character
-- ModuleScript at ServerScriptService.DalbitClub.ClubMoments. Mirror of studio/club/ClubMoments.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ClubLights = require("./ClubLights")
local LifeNames = require("./ClubLifeNames")

type ClubLightsNames = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubBlastsConfig = typeof(require(ReplicatedStorage.DalbitClub.ClubBlastsConfig))
type ClubClientNames = typeof(require(ReplicatedStorage.DalbitClub.ClubClientNames))
type ClubZoneApi = typeof(require(ReplicatedStorage.DalbitClub.ClubZone))
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))

local M = LifeNames.Module
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local Names = require(Shared:WaitForChild(M.ClubLightsNames)) :: ClubLightsNames
local BlastsConfig = require(Shared:WaitForChild(M.ClubBlastsConfig)) :: ClubBlastsConfig
local ClientNames = require(Shared:WaitForChild(Names.Module.ClubClientNames)) :: ClubClientNames
local ClubZone = require(Shared:WaitForChild(M.ClubZone)) :: ClubZoneApi
local DalbitBuild = ServerStorage:WaitForChild(M.DalbitBuild)
local Kit = require(DalbitBuild:WaitForChild(M.Kit)) :: KitApi
local BuildingFrame = require(DalbitBuild:WaitForChild(M.BuildingFrame)) :: BuildingFrameApi

-- ECLIPSE with its vestibule, fixed by the build, as a plate box
local CLUB_MIN, CLUB_MAX = Kit.clubPlate()

local ClubMoments = {}

ClubMoments.confettiSeconds = BlastsConfig.Confetti.Seconds

function ClubMoments.confetti(): boolean
	return ClubLights.request(Names.Kind.Confetti, nil)
end

function ClubMoments.inEclipse(player: Player): boolean
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(ClientNames.Character.RootPart) else nil
	if root == nil or not root:IsA(Names.Class.BasePart) then
		return false
	end
	local x, y, z = BuildingFrame.toPlate(Kit.Building, (root :: BasePart).Position)
	return ClubZone.insideAt(x, y, z, CLUB_MIN, CLUB_MAX)
end

return table.freeze(ClubMoments)
