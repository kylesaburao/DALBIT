--!strict
-- The LIGHTS cues (README "ECLIPSE LIGHTS", b4 features design item 1; brief 46 item 37), on the server: the one writer of
-- the cue every client shows. The staff's LIGHTS row (the sky panel's, which checks the staff and rate-limits the player)
-- calls request with a kind and the venue the player stands in; this module publishes it on the venue's Configuration
-- (ReplicatedStorage.ClubLife, or a stadium's own) and owns nothing else.
--   ClubLights.venueOf(player) -> string?
--       the Kit.ShowVenues id whose plan's Zone (VenueAt.of) holds the player's root part; nil anywhere else, or with no
--       character. A venue with a Plan whose module can't be found warns once and is taken as not there
--   ClubLights.request(kind, venueId?) -> boolean
--       kind one of ClubLightsNames.KINDS; venueId nil is ECLIPSE (VenueNames.Default). CONFETTI and FOG BLAST go to
--       venueId's Configuration (VenueAt.configOf); every other kind has no stadium receiver and goes to ClubLife whatever
--       venueId says. AUTO clears the cue (the show is the music's again); CONFETTI writes only
--       ConfettiAt and FOG BLAST only FogAt (workspace:GetServerTimeNow()), each its own channel, so a burst or a puff
--       runs beside the cue running and never ends it; any other kind replaces the cue now running: ClubLightsNames.Attr's Until (At + ClubLightsConfig.Span[kind]), Kind and At
--       (workspace:GetServerTimeNow(), written last, so a client that sees a new At reads the cue whole). Works on
--       event nights too. Returns false, with no warning, for a kind that isn't one (the panel shows its own refusal);
--       false, with a warning, while the Configuration isn't there (ClubLife.server makes them), or for a venue
--       Kit.ShowVenues doesn't hold.
-- The names and values are ReplicatedStorage.DalbitClub's ClubNames (ClubLife's folder), ClubLightsNames,
-- ClubLightsConfig, ClubClientNames, VenueAt and VenuePlans, and ServerStorage.DalbitBuild's Kit, each found by name and typed from
-- its fixed location (a type only, never run); the first require of this module yields until all are there.
-- ModuleScript at ServerScriptService.DalbitClub.ClubLights. Mirror of studio/club/ClubLights.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local LifeNames = require("./ClubLifeNames")

type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type ClubLightsNames = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubLightsConfig = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsConfig))
type VenueAtApi = typeof(require(ReplicatedStorage.DalbitClub.VenueAt))
type VenuePlansApi = typeof(require(ReplicatedStorage.DalbitClub.VenuePlans))
type ClubClientNames = typeof(require(ReplicatedStorage.DalbitClub.ClubClientNames))
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))

local M = LifeNames.Module
local Shared = ReplicatedStorage:WaitForChild(M.DalbitClub)
local ClubNames = require(Shared:WaitForChild(M.ClubNames)) :: ClubNames
local Names = require(Shared:WaitForChild(M.ClubLightsNames)) :: ClubLightsNames
local Config = require(Shared:WaitForChild(M.ClubLightsConfig)) :: ClubLightsConfig
local VenueAt = require(Shared:WaitForChild(Names.Module.VenueAt)) :: VenueAtApi
local VenuePlans = require(Shared:WaitForChild(Names.Module.VenuePlans)) :: VenuePlansApi
local ClientNames = require(Shared:WaitForChild(Names.Module.ClubClientNames)) :: ClubClientNames
local Kit = require(ServerStorage:WaitForChild(M.DalbitBuild):WaitForChild(M.Kit)) :: KitApi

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

-- the Configurations warned missing since each was last there (one warning per absence)
local missingWarned: { [string]: boolean } = {}
-- the venues' plans that couldn't be read, warned once each
local planWarned: { [string]: boolean } = {}

function ClubLights.venueOf(player: Player): string?
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(ClientNames.Character.RootPart) else nil
	if root == nil or not root:IsA(Names.Class.BasePart) then
		return nil
	end
	local at = (root :: BasePart).Position
	return VenueAt.find(
		{ X = at.X, Y = at.Y, Z = at.Z },
		Kit.ShowVenues,
		VenuePlans.find,
		function(id: string, why: string?)
			if planWarned[id] == nil then
				planWarned[id] = true
				warn(
					WARN_PREFIX
						.. id
						.. "'s plan isn't readable ("
						.. tostring(why)
						.. "); a press there fires at ECLIPSE"
				)
			end
		end
	)
end

-- the Configuration's name for a kind pressed in a venue: only the kinds with their own channel follow the venue
local function configName(kind: string, venueId: string?): string?
	if venueId == nil or CHANNEL[kind] == nil then
		return ClubNames.Inst.ClubLife
	end
	local name = VenueAt.configFor(Kit.ShowVenues, venueId, ClubNames.Inst.ClubLife)
	if name == nil then
		warn(WARN_PREFIX .. kind .. " not shown: no show venue " .. venueId)
	end
	return name
end

function ClubLights.request(kind: string, venueId: string?): boolean
	if isKind[kind] ~= true then
		return false
	end
	local name = configName(kind, venueId)
	if name == nil then
		return false
	end
	local life = ReplicatedStorage:FindFirstChild(name)
	if life == nil then
		if missingWarned[name] == nil then
			missingWarned[name] = true
			warn(WARN_PREFIX .. kind .. " not shown: ReplicatedStorage." .. name .. " is missing")
		end
		return false
	end
	missingWarned[name] = nil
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
