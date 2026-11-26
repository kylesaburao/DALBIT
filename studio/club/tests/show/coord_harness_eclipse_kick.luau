--!strict
-- The offline flags-on harness for ECLIPSE's KICK WAVE with motion on (brief 85 round 2; docs/reviews/85-review-eclipse.md
-- finding 4; docs/reviews/85-review-verification.md "Structural": "KICK WAVE's aims constant in each laser's own frame
-- while the lit set changes each eighth"): the harness of coord_harness_eclipse.luau (CoordHarnessEclipseWorld) over the
-- KickWave case's phrase of ECLIPSE's recipe track, and CANOPY's for the control. Each check names the failure it catches:
--   - a lit laser beam turning in its laser's frame while KICK WAVE plays (its aims are still);
--   - the lasers' lit set not changing on an eighth the spec's changes on, or changing on one the spec's doesn't (the
--     pattern's first eighth is its handover, item 25, and not judged);
--   - (control, must fail) the same still check over CANOPY, whose wave turns its beams: a reader blind to turns fails it;
--   - (control) each head's lens light pointing where its pose's pan and tilt send it (the fake's turning frames).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse_kick.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes rave.sh's sources (ClubRig's twice: today's as RaveSuite's base) and the harness's extra modules
-- (CoordHarnessEclipseWorld.EXTRAS) in as `...`. It prints one line per check with its evidence, then the totals; it
-- exits with an error when a check fails.
local Cases = require("./CoordHarnessEclipseCases")
local Checks = require("./CoordHarnessEclipseChecks")
local World = require("./CoordHarnessEclipseWorld")

local h = World.new(...)
local passed, failed = 0, 0
local function tally(ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
	end
end
local kick = Cases.data(Cases.Case.KickWave)
local canopy = Cases.data(Cases.Case.Canopy)

local run = Cases.run(h, kick.seekS, kick.endS, { calm = false })
local ids = Cases.oracleIds(run.census, h.Plan)
local phase: Checks.Phase =
	{ pattern = kick.pattern, startS = kick.startS, fromS = kick.startS, toS = kick.endS, variant = kick.variant }
tally(Cases.report(Checks.still(run, kick.startS, kick.endS, "KICK WAVE: lit laser aims still in each laser's frame")))
tally(Cases.report(Checks.perEighth(run, ids, phase, "KICK WAVE: the lasers' lit set changes on the spec's eighths")))
tally(Cases.report(Checks.headAims(run, "control: each head's lens light points along its pose (KICK WAVE)")))

local waveToS = assert(canopy.toS, "the Canopy case's window end")
local wave = Cases.run(h, canopy.seekS, waveToS, { calm = false })
tally(Cases.control(Checks.still(wave, canopy.startS, waveToS, "CANOPY's wave: lit laser aims still")))

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse_kick: " .. failed .. " checks failed")
end
