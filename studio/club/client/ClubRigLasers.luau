--!strict
-- ECLIPSE's light rig: the lasers, while they are ClubRig's (under the rave's Rave_OwnAll they are RaveRig's). The Build
-- file ClubRig.client.luau requires this module; the lasers themselves are LaserSystem's, on LaserAims' club sweep.
--   ClubRigLasers.step(s)  -- this frame's sweep on the rig's lasers (s.fx.lasers, s.fx.laserAim): s.fan and the frame's
--       looks through LaserAims.clubFrame, the rays excluding the lasers and every character; nothing while s.raving,
--       and nothing at all on ECLIPSE's rig while the laser engine draws ECLIPSE's lasers (LaserVenueInput.eclipseLive of
--       Kit's ShowVenues[EclipseShowNames.Venue].Rig: brief 55 item 12, the stacks leave the sweep for the engine). The
--       rig's venue is its VenueNames.Attr.Venue (unset: VenueNames.Default); another venue's ClubRig keeps its sweep
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLasers. Mirror of studio/club/client/ClubRigLasers.luau in the
-- project folder.
local ClubRigState = require("./ClubRigState")
local EclipseShowNames = require("./EclipseShowNames")
local LaserAims = require("./LaserAims")
local LaserSystem = require("./LaserSystem")
local LaserVenueInput = require("./Show/Laser/LaserVenueInput")
local VenueNames = require("./VenueNames")
local BuildNames = require("../DalbitShared/BuildNames")
local Kit = require("../DalbitShared/Kit")

type State = ClubRigState.State

-- the engine draws ECLIPSE's lasers: Kit's switch, read once
local ENGINE = LaserVenueInput.eclipseLive(Kit.ShowVenues[EclipseShowNames.Venue].Rig, Kit.LaserRigNames)

local ClubRigLasers = {}

-- whether the rig is ECLIPSE's (its venue attribute, unset the default venue)
local function isEclipse(rig: Instance): boolean
	local venue = rig:GetAttribute(VenueNames.Attr.Venue)
	return (if venue ~= nil then venue else VenueNames.Default) == EclipseShowNames.Venue
end

function ClubRigLasers.step(s: State)
	if s.raving or (ENGINE and isEclipse(s.rig)) then
		s.fanT = nil
		return
	end
	local aim = s.fx.laserAim
	s.fanT = LaserAims.clubFrame(aim, s.t, s.fan, s.spread, s.glow, s.hold, s.rays, s.fanT)
	LaserAims.exclude(s.rays, s.exclude, s.rig:FindFirstChild(BuildNames.Rig.Lasers) or s.script)
	LaserSystem.drive(s.fx.lasers, aim.aim, aim.drive)
end

return table.freeze(ClubRigLasers)
