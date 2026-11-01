--!strict
-- ECLIPSE's LIGHTS cues (README "ECLIPSE LIGHTS", b4 features design item 1), on the server: the one writer of the cue
-- every client's ClubLightsRig shows. The staff's LIGHTS row (the sky panel's, which checks the staff and rate-limits
-- the player) calls request with a kind; this module publishes it on ReplicatedStorage.ClubLife and owns nothing else.
--   ClubLights.request(kind) -> boolean
--       kind one of ClubLightsNames.KINDS. AUTO clears the cue (the show is the music's again); CONFETTI writes only
--       ConfettiAt and FOG BLAST only FogAt (workspace:GetServerTimeNow()), each its own channel, so a burst or a puff
--       runs beside the cue running and never ends it; any other kind replaces the cue now running: ClubLightsNames.Attr's Until (At + ClubLightsConfig.Span[kind]), Kind and At
--       (workspace:GetServerTimeNow(), written last, so a client that sees a new At reads the cue whole). Works on
--       event nights too. Returns false, with no warning, for a kind that isn't one (the panel shows its own refusal);
--       false, with a warning, while ReplicatedStorage.ClubLife isn't there (ClubLife.server makes it).
-- The names and values are ReplicatedStorage.DalbitClub's ClubNames (ClubLife's folder), ClubLightsNames and
-- ClubLightsConfig, each found by ClubLifeNames.Module's name and typed from its fixed location (a type only, never
-- run); the first require of this module yields until all three are there.
-- ModuleScript at ServerScriptService.DalbitClub.ClubLights. Mirror of studio/club/ClubLights.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeNames = require("./ClubLifeNames")

type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type ClubLightsNames = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubLightsConfig = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsConfig))

local M = LifeNames.Module
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local ClubNames = require(Shared:WaitForChild(M.ClubNames)) :: ClubNames
local Names = require(Shared:WaitForChild(M.ClubLightsNames)) :: ClubLightsNames
local Config = require(Shared:WaitForChild(M.ClubLightsConfig)) :: ClubLightsConfig

local A = Names.Attr
local WARN_PREFIX = "ClubLights: "

-- the kinds, as a set
local isKind: { [string]: boolean } = {}
for _, kind in Names.KINDS do
	isKind[kind] = true
end
table.freeze(isKind)

-- the kinds with their own channel (a time stamp beside the running cue), by kind
local CHANNEL: { [string]: string } = table.freeze({
	[Names.Kind.Confetti] = A.ConfettiAt,
	[Names.Kind.Fog] = A.FogAt,
})

local ClubLights = {}

-- whether the missing ClubLife has been warned of since it was last there (one warning per absence)
local missingWarned = false

function ClubLights.request(kind: string): boolean
	if isKind[kind] ~= true then
		return false
	end
	local life = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
	if life == nil then
		if not missingWarned then
			missingWarned = true
			warn(WARN_PREFIX .. kind .. " not shown: ReplicatedStorage." .. ClubNames.Inst.ClubLife .. " is missing")
		end
		return false
	end
	missingWarned = false
	if kind == Names.Kind.Auto then
		life:SetAttribute(A.Kind, nil)
		life:SetAttribute(A.Until, nil)
		life:SetAttribute(A.At, nil)
		return true
	end
	local at = workspace:GetServerTimeNow()
	local channel = CHANNEL[kind]
	if channel ~= nil then
		life:SetAttribute(channel, at)
		return true
	end
	life:SetAttribute(A.Until, at + Config.Span[kind])
	life:SetAttribute(A.Kind, kind)
	life:SetAttribute(A.At, at)
	return true
end

return table.freeze(ClubLights)
