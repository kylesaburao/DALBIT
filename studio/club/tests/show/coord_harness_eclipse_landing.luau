--!strict
-- The offline flags-on harness for ECLIPSE's real landing light (brief 85 round 2; brief 85 item 6;
-- docs/detail-notes/85-coordinated-firing/INDEX.md "Landing light": "ECLIPSE: 12 head spots and the 4 pars' own lights,
-- 16 in all", each a shadowed SpotLight of Kit.ShowCoord.Landing.Angle; the builder's ruling of 2026-11-25: a light
-- counts only in that form, wherever it lives under the rig or in the landing Folder): the harness of
-- coord_harness_eclipse.luau (CoordHarnessEclipseWorld, whose frames turn, so each head's landing spot is cast) over the
-- Canopy case's section of ECLIPSE's recipe track, whose heads and pars are lit. Each check names the failure it catches:
--   - fewer (or more) lit lights in the landing form than lit heads plus lit pars, up to Landing.Budget;
--   - (control) a lit head whose landing spot holds no real light, or a lit landing Folder light out of the form;
--   - a spot with two lights: a landing Folder light whose head or par keeps its own light on (one light a spot).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse_landing.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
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
local canopy = Cases.data(Cases.Case.Canopy)
-- the beats after a seek before the rig is judged (the session's first frames after it starts)
local SETTLE_BEATS = 1

local run = Cases.run(h, canopy.seekS, canopy.endS, { calm = false })
local fromS = canopy.seekS + SETTLE_BEATS * canopy.beatS
tally(Cases.report(Checks.landing(run, fromS, canopy.endS, h.Kit, "a real landing light for every lit head and par")))
tally(
	Cases.report(
		Checks.headLandings(run, fromS, canopy.endS, "control: each lit head's landing a real light in the form")
	)
)

tally(Cases.report(Checks.oneLight(run, fromS, canopy.endS, "one light a spot: no fixture lit under a landing light")))

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse_landing: " .. failed .. " checks failed")
end
