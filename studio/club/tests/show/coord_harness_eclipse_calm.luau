--!strict
-- The offline flags-on harness for ECLIPSE under REDUCE MOTION (brief 85 round 2; docs/reviews/85-review-eclipse.md
-- findings 1 and 5; docs/reviews/85-review-verification.md "Structural"): the harness of coord_harness_eclipse.luau
-- (CoordHarnessEclipseWorld) with the local player's reduce motion on as the rig reads it (the player attribute ClubLife's
-- ReduceMotion names), over two windows of ECLIPSE's recipe track: RISER into BURST (the RiserBurst case's seek to two
-- beats past the drop) and KICK WAVE's first phrase (the KickWave case's seek to its end). Each check names the failure
-- it catches:
--   - the rig not showing the pattern playing (its CoordPattern attribute unset) under REDUCE MOTION;
--   - a strobe edge or a white fixture on any family under REDUCE MOTION;
--   - heads, strobes or pars off the pattern's reduced form (CoordOracle with reduced on), on every settled frame;
--   - lasers not drawing the pattern's reduced figures (each laser's lit beams against CoordOracle's reduced beams; the
--     laser engine's own still ceiling fails here);
--   - (control) the same shown and form checks over KICK WAVE with motion on, where the rig shows the pattern and every
--     family takes its full form: a reader or fake blind to the pattern fails them.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse_calm.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes rave.sh's sources (ClubRig's twice: today's as RaveSuite's base) and the harness's extra modules
-- (CoordHarnessEclipseWorld.EXTRAS) in as `...`. It prints one line per check with its evidence, then the totals; it
-- exits with an error when a check fails.
local Cases = require("./CoordHarnessEclipseCases")
local Checks = require("./CoordHarnessEclipseChecks")
local World = require("./CoordHarnessEclipseWorld")

local h = World.new(...)
local CASE = Cases.Case
local riser = Cases.data(CASE.RiserBurst)
local dropS = assert(riser.dropS, "RiserBurst has a drop")
local kick = Cases.data(CASE.KickWave)
-- the beats after a seek before the rig is judged (the session's first frames after it starts, with the slot taking
-- the heads dark for the farthest move at their caps, CoordVenueHeads)
local SETTLE_BEATS = 2
-- RISER into BURST runs this many beats past the drop
local PAST_DROP_BEATS = 2

type Window = { name: string, seekS: number, toS: number, phases: { Checks.Phase } }
local windows: { Window } = {
	{
		name = "RISER into BURST",
		seekS = riser.seekS,
		toS = dropS + PAST_DROP_BEATS * riser.beatS,
		phases = {
			{
				pattern = riser.pattern,
				startS = Cases.startBefore(dropS, riser.pattern),
				fromS = riser.seekS + SETTLE_BEATS * riser.beatS,
				toS = dropS,
			},
			{
				pattern = assert(riser.thenPattern, "RiserBurst's next pattern"),
				startS = dropS,
				fromS = dropS,
				toS = dropS + PAST_DROP_BEATS * riser.beatS,
			},
		},
	},
	{
		name = "KICK WAVE",
		seekS = kick.seekS,
		toS = kick.endS,
		phases = {
			{
				pattern = kick.pattern,
				startS = kick.startS,
				fromS = kick.startS,
				toS = kick.endS,
				variant = kick.variant,
			},
		},
	},
}

local passed, failed = 0, 0
local function tally(ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
	end
end

for _, win in windows do
	local run = Cases.run(h, win.seekS, win.toS, { calm = true })
	local ids = Cases.oracleIds(run.census, h.Plan)
	local first, last = win.phases[1], win.phases[#win.phases]
	tally(
		Cases.report(
			Checks.shown(run, first.fromS, last.toS, "REDUCE MOTION: the rig shows the pattern (" .. win.name .. ")")
		)
	)
	tally(Cases.report(Checks.calm(run, "REDUCE MOTION: no strobe edge, no white (" .. win.name .. ")")))
	tally(
		Cases.report(
			Checks.form(
				run,
				ids,
				win.phases,
				h.Kit,
				true,
				"REDUCE MOTION: every family in the reduced form (" .. win.name .. ")"
			)
		)
	)
end

local motion = Cases.run(h, kick.seekS, kick.endS, { calm = false })
local motionIds = Cases.oracleIds(motion.census, h.Plan)
local kickPhase = windows[#windows].phases[1]
tally(
	Cases.report(
		Checks.shown(
			motion,
			kickPhase.fromS,
			kickPhase.toS,
			"control, motion on: the rig shows the pattern (KICK WAVE)"
		)
	)
)
tally(
	Cases.report(
		Checks.form(
			motion,
			motionIds,
			{ kickPhase },
			h.Kit,
			false,
			"control, motion on: every family in the full form (KICK WAVE)"
		)
	)
)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse_calm: " .. failed .. " checks failed")
end
