--!strict
-- The offline flags-on harness's whole-track pass for ECLIPSE, segment 1 of CoordHarnessEclipseCases.SEGMENTS (brief 85
-- round 2; docs/reviews/85-review-verification.md "Structural": "Whole-track invariants: zero 'made dark' head-move
-- warnings, beams within 24 and 40, flashes within 20 a second per emitter, and the rig attributes equal to the pattern
-- playing"): the harness of coord_harness_eclipse.luau (CoordHarnessEclipseWorld) with motion on over this segment of
-- ECLIPSE's recipe track (CoordHarnessEclipseCases.segment: cut on SongGrid run lines, played from a bar's lead-in that
-- is not judged). Each check names the failure it catches:
--   - a "made dark" head-move warning, lit laser beams over the engine's BeamCap, or an emitter of any family flashing
--     more than Kit.Detail.FLASH_CAP_RATE times in a second;
--   - the rig's CoordPattern attribute naming another pattern than the run's (SongGrid's run, PatternSlot.pick's
--     pattern), or a run with a pattern the rig never shows (held runs hold the look before them and aren't judged);
--   - (planted controls, must fail; this segment only) the same checks given each run's pattern as the next run with
--     another one's, and given a Kit whose BeamCap and FLASH_CAP_RATE are one: a reader blind to the attribute, the
--     beams or the flashes passes them.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse_track1.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes rave.sh's sources (ClubRig's twice: today's as RaveSuite's base) and the harness's extra modules
-- (CoordHarnessEclipseWorld.EXTRAS) in as `...`. It prints one line per check with its evidence, then the totals; it
-- exits with an error when a check fails.
local Cases = require("./CoordHarnessEclipseCases")
local Checks = require("./CoordHarnessEclipseChecks")
local World = require("./CoordHarnessEclipseWorld")

-- this suite's segment of the track
local SEGMENT = 1
-- the planted caps: one lit beam, one flash a second
local PLANTED_CAP = 1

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

-- the planted faults: each run's pattern the next different one's, and the caps at one beam and one flash a second
local shifted: { Cases.SongSpan } = {}
for i, r in runs do
	local other: string? = nil
	for j = i + 1, #runs do
		if runs[j].pattern ~= nil and runs[j].pattern ~= r.pattern then
			other = runs[j].pattern
			break
		end
	end
	local planted = table.clone(r)
	planted.pattern = if r.pattern ~= nil then other else nil
	shifted[i] = planted
end
local Kit = h.Kit
local venue = Kit.ShowVenues.eclipse.Id
local engine = setmetatable(
	{ BeamCap = setmetatable({ [venue] = PLANTED_CAP }, { __index = Kit.LaserEngine.Engine.BeamCap }) },
	{ __index = Kit.LaserEngine.Engine }
)
local tight = setmetatable({
	Detail = setmetatable({ FLASH_CAP_RATE = PLANTED_CAP }, { __index = Kit.Detail }),
	LaserEngine = setmetatable({ Engine = engine }, { __index = Kit.LaserEngine }),
}, { __index = Kit })
tally(Cases.control(Checks.playing(run, shifted, seg.fromS, seg.toS, "planted: each run's pattern another's")))
tally(
	Cases.control(Checks.invariants(run, tight, "planted: caps of one beam and one flash a second", seg.fromS, seg.toS))
)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse_track1: " .. failed .. " checks failed")
end
