--!strict
-- The stadium under REDUCE MOTION with both pattern-slot flags on (brief 85 round 2; docs/reviews/85-review-hanmadang.md
-- finding 2): with the local player's reduce motion on, each laser's lit beams judged every frame against the spec's
-- reduced form (CoordOracle with reduced true; CoordHarnessStadiumChecks.figures) over the first half of the first spec
-- cycle of KICK WAVE (the rim, lower pylon and inner hoops), CAROUSEL (the three hoops) and CANOPY (the tent), not the
-- engine's still ceiling. The control: over BURST's first quarter cycle (the white hit and the held look's flashes), zero
-- strobe on-edges and zero white on lasers, heads, strobes and LED (CoordHarnessStadiumChecks.calm), with the reader's
-- calibration first: the same window with reduce motion off shows white on every family and strobe edges, so a zero is
-- read, not blind.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_reduce.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local Checks = require("./CoordHarnessStadiumChecks")
local CoordOracle = require("./CoordOracle")

local P = CoordOracle.Pattern
local TRACK = "StadiumPeakTimeTechno"
-- the windows' shares of a pattern's first spec cycle: the first half for the figures, the first quarter at BURST
local HALF = 1 / 2
local QUARTER = 1 / 4

local results: { boolean } = {}
local function window(h: Checks.H, pattern: string, share: number)
	local run = Checks.run(h, pattern)
	return run, run.startT + (Checks.cycleEnd(h, run) - run.startT) * share
end

local flashing = Checks.new({ track = TRACK }, 0, ...)
local burst, burstTo = window(flashing, P.Burst, QUARTER)
table.insert(
	results,
	Checks.report(
		Checks.calm(
			flashing,
			burst,
			burst.startT,
			burstTo,
			true,
			"calibration: reduce motion off, the reader sees white and strobe edges"
		)
	)
)

local h = Checks.new({ track = TRACK, reduce = true }, 0, ...)
for _, pattern in { P.KickWave, P.Carousel, P.Canopy } do
	local run, toT = window(h, pattern, HALF)
	local name = string.upper((string.gsub(run.pattern, "_", " ")))
		.. ": REDUCE MOTION draws the reduced figures (fault 2)"
	table.insert(results, Checks.report(Checks.figures(h, run, run.startT, toT, true, name)))
end
burst, burstTo = window(h, P.Burst, QUARTER)
table.insert(
	results,
	Checks.report(
		Checks.calm(h, burst, burst.startT, burstTo, false, "control: REDUCE MOTION, no strobe edge and no white")
	)
)

Checks.finish("coord_harness_stadium_reduce", results)
