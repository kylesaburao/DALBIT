--!strict
-- The offline flags-on harness for ECLIPSE, RISER into BURST (brief 85 round 2; docs/reviews/85-review-eclipse.md
-- findings 2, 6 and 7, and "Structural" 4; docs/reviews/85-review-verification.md "Structural"): ECLIPSE's real client
-- scripts (RaveRig.client over RigSession, RigClub, RaveRigCones, CoordVenue and the laser engine's EclipseLasers; the
-- Build's ClubRig.client over the ClubRig* parts and LandingRig) on RaveMock's fake Instances with both pattern-slot flags
-- on (CoordHarnessEclipseWorld), over ECLIPSE's recipe track from the RiserBurst case's seek to ClubRig's drop flash's end
-- (Kit.Detail.DROP_TIME past the drop) and a beat on, at 60 frames a second, judged on what a player sees
-- (CoordHarnessEclipseRead) against the spec (CoordOracle). Each check names the failure it catches:
--   - RISER's black beat not black on every family, every frame of the beat before the drop's downbeat, with the
--     scripts' handlers in their connection order and reversed (Roblox doesn't promise their order);
--   - BURST's hit not white on every head and strobe, and on the hit's lasers, in the downbeat's first frame (both
--     orders);
--   - a head flashing white through BURST where the pattern's Heads role isn't white (ClubRig's own drop flash);
--   - ClubRig's heads trailing the planned head moves by more than the frame;
--   - a "made dark" head move, lit beams over the engine's cap, or an emitter flashing over the flash cap.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes rave.sh's sources (ClubRig's twice: today's as RaveSuite's base) and the harness's extra modules
-- (CoordHarnessEclipseWorld.EXTRAS) in as `...`. It prints one line per check with its evidence, then the totals; it
-- exits with an error when a check fails.
local Cases = require("./CoordHarnessEclipseCases")
local Checks = require("./CoordHarnessEclipseChecks")
local World = require("./CoordHarnessEclipseWorld")

local h = World.new(...)
local Kit = h.Kit
local case = Cases.data(Cases.Case.RiserBurst)
local dropS = assert(case.dropS, "RiserBurst has a drop")
local beatS = case.beatS
-- the window's end: ClubRig's drop flash (DROP_TIME) past the drop, and a beat on
local toS = dropS + Kit.Detail.DROP_TIME + beatS

local passed, failed = 0, 0
local function tally(ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
	end
end

for _, reversed in { false, true } do
	local order = if reversed then "reversed order" else "connection order"
	local run = Cases.run(h, case.seekS, toS, { calm = false, reversed = reversed })
	local ids = Cases.oracleIds(run.census, h.Plan)
	tally(
		Cases.report(
			Checks.blackBeat(run, dropS - beatS, dropS, "RISER's black beat dark on every family (" .. order .. ")")
		)
	)
	tally(
		Cases.report(Checks.hit(run, dropS, ids, "BURST's hit white in the downbeat's first frame (" .. order .. ")"))
	)
	if not reversed then
		tally(Cases.report(Checks.flashes(run, dropS, toS, ids, "no head drop flash where BURST's heads aren't white")))
		tally(
			Cases.report(Checks.lag(run, h.manifest, "heads follow the planned moves within the frame (RISER, BURST)"))
		)
		tally(
			Cases.report(Checks.invariants(run, Kit, "no made-dark move, beams within the cap, flashes within the cap"))
		)
		tally(Cases.report(Checks.form(run, ids, {
			{
				pattern = case.pattern,
				startS = Cases.startBefore(dropS, case.pattern),
				fromS = case.seekS + beatS,
				toS = dropS,
			},
			{ pattern = assert(case.thenPattern, "the drop's pattern"), startS = dropS, fromS = dropS, toS = toS },
		}, Kit, false, "every family in the pattern's form (RISER, BURST)")))
	end
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse: " .. failed .. " checks failed")
end
