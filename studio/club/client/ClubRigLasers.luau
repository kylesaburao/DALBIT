--!strict
-- ECLIPSE's light rig: the lasers, while they are ClubRig's (under the rave's Rave_OwnAll they are RaveRig's). The Build
-- file ClubRig.client.luau requires this module; the lasers themselves are LaserSystem's, on LaserAims' club sweep.
--   ClubRigLasers.step(s)  -- this frame's sweep on the rig's lasers (s.fx.lasers, s.fx.laserAim): s.fan and the frame's
--       looks through LaserAims.clubFrame, the rays excluding the lasers and every character; nothing while s.raving.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLasers. Mirror of studio/club/client/ClubRigLasers.luau in the
-- project folder.
local ClubRigState = require("./ClubRigState")
local LaserAims = require("./LaserAims")
local LaserSystem = require("./LaserSystem")
local BuildNames = require("../DalbitShared/BuildNames")

type State = ClubRigState.State

local ClubRigLasers = {}

function ClubRigLasers.step(s: State)
	if s.raving then
		s.fanT = nil
		return
	end
	local aim = s.fx.laserAim
	s.fanT = LaserAims.clubFrame(aim, s.t, s.fan, s.spread, s.glow, s.hold, s.rays, s.fanT)
	LaserAims.exclude(s.rays, s.exclude, s.rig:FindFirstChild(BuildNames.Rig.Lasers) or s.script)
	LaserSystem.drive(s.fx.lasers, aim.aim, aim.drive)
end

return table.freeze(ClubRigLasers)
