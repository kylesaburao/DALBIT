--!strict
-- ECLIPSE's bought moment for other server systems (brief 61 item 31): the confetti burst, and who stands in ECLIPSE.
-- A thin layer over ClubLights (the one writer of the cue attributes): nothing here writes an attribute.
--   ClubMoments.confetti() -> boolean   a confetti burst now in ECLIPSE's venue (ClubLights.request with
--                                       ClubLightsNames.Kind.Confetti and no venue id); false, warned by ClubLights,
--                                       while ClubLife's Configuration isn't there. It runs beside the cue running
--   ClubMoments.confettiSeconds         how long a burst lasts: ClubBlastsConfig.Confetti.Seconds
--   ClubMoments.inEclipse(player) -> boolean   the player's root part is inside ECLIPSE's zone (ClubLights.venueOf
--                                       is VenueNames.Default)
-- ModuleScript at ServerScriptService.DalbitClub.ClubMoments. Mirror of studio/club/ClubMoments.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubLights = require("./ClubLights")
local LifeNames = require("./ClubLifeNames")

type ClubLightsNames = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubBlastsConfig = typeof(require(ReplicatedStorage.DalbitClub.ClubBlastsConfig))
type VenueNamesApi = typeof(require(ReplicatedStorage.DalbitClub.VenueNames))

local M = LifeNames.Module
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local Names = require(Shared:WaitForChild(M.ClubLightsNames)) :: ClubLightsNames
local BlastsConfig = require(Shared:WaitForChild(M.ClubBlastsConfig)) :: ClubBlastsConfig
local VenueNames = require(Shared:WaitForChild(M.VenueNames)) :: VenueNamesApi

local ClubMoments = {}

ClubMoments.confettiSeconds = BlastsConfig.Confetti.Seconds

function ClubMoments.confetti(): boolean
	return ClubLights.request(Names.Kind.Confetti, nil)
end

function ClubMoments.inEclipse(player: Player): boolean
	return ClubLights.venueOf(player) == VenueNames.Default
end

return table.freeze(ClubMoments)
