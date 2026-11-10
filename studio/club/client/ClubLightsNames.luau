--!strict
-- ECLIPSE's LIGHTS cues (README "ECLIPSE LIGHTS", b4 features design item 1): every name the LIGHTS cues own, in one
-- frozen table. Pure Luau, no Roblox API, so the offline test (studio/club/tests/clublights.luau) reads it.
--   ClubLightsNames.Kind.<k>    -- the cues the staff's LIGHTS row asks for: Blackout, Strobe, Sweep, Fog, Auto, Confetti
--   ClubLightsNames.KINDS       -- the same kinds in the row's order
--   ClubLightsNames.Label[kind] -- each kind's chip text (screen text: upper case)
--   ClubLightsNames.Attr.<a>    -- the attributes ClubLights publishes on a venue's Configuration: the cue's Kind,
--                               -- its start At and its end Until (both workspace:GetServerTimeNow() seconds; none
--                               -- while the show is the music's, AUTO); ConfettiAt, CONFETTI's own channel (the
--                               -- server time of the last burst asked for), and FogAt, FOG BLAST's own channel (the
--                               -- server time of the last puff asked for), each beside the running cue, never ending it;
--                               -- LaserLevel and LaserAt, the STAFF LASERS row's last press (brief 51 item 82): the level
--                               -- forced (one of Laser.LEVELS) and the server time of the press, LaserAt written last
--   ClubLightsNames.Laser.Level.<l> -- the levels the LASERS row forces: LaserNames.Level's values (Fan, Group, Venue), so
--                               -- the request, the attribute and the laser engine's level are one value
--   ClubLightsNames.Laser.LEVELS -- the same levels in the row's order
--   ClubLightsNames.Laser.Label[level] -- each level's chip text (screen text: upper case)
--   ClubLightsNames.Module.<m>  -- modules found by name: ClubLights (ServerScriptService.DalbitClub, the server's
--                               -- request API); ClubBlasts (the confetti burst), VenueAt, VenuePlans and
--                               -- ClubClientNames (ReplicatedStorage.DalbitClub; the venue a press stands in)
--   ClubLightsNames.Class.<c>   -- class names checked with IsA
--   ClubLightsNames.RigCue.<c>  -- the rig's Cue values the LIGHTS cues set (ClubRig's, Build/ClubRig.client.luau):
--                               -- Strobe and Off are ClubNames.Cue's, Music is RaveNames'
--   ClubLightsNames.Player.<p>  -- the local player's attributes on its own client: Sweep (ClubLightsRig's, true while
--                               -- ECLIPSE's LASER SWEEP runs; RaveRig reads it) and Running (ClubLightsRig's and
--                               -- StadiumLightsCues': the kind of the cue shown while one runs, unset otherwise; the
--                               -- STAFF panel's LIGHTS row reads it) and LaserForce (StadiumLasers': the laser level
--                               -- a staff force plays, LaserForce.running, while it runs; unset otherwise)
--   ClubLightsNames.Life.<l>    -- ReplicatedStorage.ClubLife's attributes ClubLightsRig reads (Kit.ClubLife.Client's
--                               -- CueLead, ClubNames.Config's)
-- export type Kind: one of Kind's values. Laser's levels are plain strings here; LaserForce narrows them to
-- LaserNames.Level.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubLightsNames. Mirror of studio/club/client/ClubLightsNames.luau in
-- the project folder.
local ClubNames = require("./ClubNames")
local RaveNames = require("./RaveNames")
local LaserNames = require("./Show/Laser/LaserNames")

export type Kind = string

local Kind = table.freeze({
	Blackout = "Blackout",
	Strobe = "Strobe",
	Sweep = "Sweep",
	Fog = "Fog",
	Auto = "Auto",
	Confetti = "Confetti",
})

local LaserLevel = LaserNames.Level -- the levels' values, as strings
-- each level's chip text, keyed by plain string so a level read as a string looks it up
local LASER_LABEL: { [string]: string } = {}
LASER_LABEL[LaserLevel.Fan] = "FAN"
LASER_LABEL[LaserLevel.Group] = "GROUP"
LASER_LABEL[LaserLevel.Venue] = "VENUE"
local LASER_LEVELS: { string } = { LaserLevel.Fan, LaserLevel.Group, LaserLevel.Venue }

local ClubLightsNames = table.freeze({
	Kind = Kind,
	KINDS = table.freeze({ Kind.Blackout, Kind.Strobe, Kind.Sweep, Kind.Fog, Kind.Auto, Kind.Confetti }) :: { Kind },
	Label = table.freeze({
		[Kind.Blackout] = "BLACKOUT DROP",
		[Kind.Strobe] = "STROBE BURST",
		[Kind.Sweep] = "LASER SWEEP",
		[Kind.Fog] = "FOG BLAST",
		[Kind.Auto] = "AUTO",
		[Kind.Confetti] = "CONFETTI",
	}) :: { [Kind]: string },
	Attr = table.freeze({
		Kind = "LightsKind",
		At = "LightsAt",
		Until = "LightsUntil",
		ConfettiAt = "LightsConfettiAt",
		FogAt = "LightsFogAt",
		LaserLevel = "LaserLevel",
		LaserAt = "LaserAt",
	}),
	Laser = table.freeze({
		Level = LaserLevel,
		LEVELS = table.freeze(LASER_LEVELS),
		Label = table.freeze(LASER_LABEL),
	}),
	Module = table.freeze({
		ClubLights = "ClubLights",
		ClubBlasts = "ClubBlasts",
		VenueAt = "VenueAt",
		VenuePlans = "VenuePlans",
		ClubClientNames = "ClubClientNames",
	}),
	Class = table.freeze({ BasePart = "BasePart" }),
	RigCue = table.freeze({ Music = RaveNames.MUSIC, Strobe = ClubNames.Cue.Strobe, Off = ClubNames.Cue.Off }),
	Player = table.freeze({
		Sweep = "ClubLightsSweep",
		Running = "ClubLightsRunning",
		LaserForce = "ClubLightsLaserForce",
	}),
	Life = table.freeze({ CueLead = ClubNames.Config.CueLead }),
})

return ClubLightsNames
