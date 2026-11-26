--!strict
-- The offline flags-on harness's whole-track pass for ECLIPSE, segment 4 of CoordHarnessEclipseCases.SEGMENTS (brief 85
-- round 2; docs/reviews/85-review-verification.md "Structural": "Whole-track invariants: zero 'made dark' head-move
-- warnings, beams within 24 and 40, flashes within 20 a second per emitter, and the rig attributes equal to the pattern
-- playing"): the harness of coord_harness_eclipse.luau (CoordHarnessEclipseWorld) with motion on over this segment of
-- ECLIPSE's recipe track (CoordHarnessEclipseCases.segment: cut on SongGrid run lines, played from a bar's lead-in that
-- is not judged). Each check names the failure it catches:
--   - a "made dark" head-move warning, lit laser beams over the engine's BeamCap, or an emitter of any family flashing
--     more than Kit.Detail.FLASH_CAP_RATE times in a second;
--   - the rig's CoordPattern attribute naming another pattern than the run's (SongGrid's run, PatternSlot.pick's
--     pattern), or a run with a pattern the rig never shows (held runs hold the look before them and aren't judged).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse_track4.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes rave.sh's sources (ClubRig's twice: today's as RaveSuite's base) and the harness's extra modules
-- (CoordHarnessEclipseWorld.EXTRAS) in as `...`. It prints one line per check with its evidence, then the totals; it
-- exits with an error when a check fails.
local Cases = require("./CoordHarnessEclipseCases")
local Checks = require("./CoordHarnessEclipseChecks")
local World = require("./CoordHarnessEclipseWorld")

-- this suite's segment of the track
local SEGMENT = 4

local h = World.new(...)
local runs = Cases.songRuns(h.Kit)
local seg = Cases.segment(runs, SEGMENT, h.Kit)
local run = Cases.run(h, seg.seekS, seg.toS, { calm = false })
local span = string.format("segment %d, [%.3f, %.3f)", SEGMENT, seg.fromS, seg.toS)

local passed, failed = 0, 0
local function tally(ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
	end
end

tally(
	Cases.report(
		Checks.invariants(
			run,
			h.Kit,
			"no made-dark move, beams within the cap, flashes within the cap (" .. span .. ")",
			seg.fromS,
			seg.toS
		)
	)
)
tally(Cases.report(Checks.playing(run, runs, seg.fromS, seg.toS, "the rig shows the pattern playing (" .. span .. ")")))

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse_track4: " .. failed .. " checks failed")
end
