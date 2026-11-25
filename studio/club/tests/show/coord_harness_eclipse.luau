--!strict
-- smoke
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
local World = require("./CoordHarnessEclipseWorld")
local RaveRoblox = require("../RaveRoblox")
local t0 = os.clock()
local h = World.new(...)
print("harness", os.clock() - t0)
local wd = World.world(h, { track = "EclipseIndustrialHeartbeat", calm = false })
print("world", os.clock() - t0)
local from = math.floor(99.344 * 60)
local data = RaveRoblox.data
h.mock.play(wd.w, from, 600, false, function(f)
	if f % 60 == 0 then
		local a = data[wd.rig].attrs
		local lit = 0
		for _, head in wd.heads do
			local spot = head.Pan.Tilt.Lens.SpotLight
			if spot.Brightness > 0 then lit += 1 end
		end
		local beams = 0
		for _, l in wd.lasers do for _, b in l.beams do if b.Enabled then beams += 1 end end end
		print(f / 60, a.CoordPattern, a.CoordStage, "heads", lit, "beams", beams)
	end
end)
print("played", os.clock() - t0)
for _, m in wd.w.warns do print("WARN", m) end
