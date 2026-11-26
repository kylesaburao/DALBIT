--!strict
-- The stadium's laser figures with both pattern-slot flags on (brief 85 round 2; docs/reviews/85-review-hanmadang.md
-- finding 1): the stadium's real client runtime on the harness's fakes (CoordHarnessStadiumWorld) over
-- StadiumPeakTimeTechno, each laser's lit beams judged every frame against the spec (CoordOracle) over a window of each
-- pattern's first spec cycle (CoordHarnessStadiumChecks.figures; the census is that module's header's: Beam
-- instances Enabled, by laser, so CAROUSEL's 32 is beams on 32 lasers). CAROUSEL (three hoops; OPPOSITES on this track)
-- and KICK WAVE (six figures; OUT) put several figures on shared lasers; CANOPY and RUNWAY (one figure each; RUNWAY's
-- last quarter, where its deck fan peaks) are the controls the same check must pass.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_figures.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local Checks = require("./CoordHarnessStadiumChecks")
local CoordOracle = require("./CoordOracle")

local P = CoordOracle.Pattern
local TRACK = "StadiumPeakTimeTechno"
-- the windows, as shares of a pattern's first spec cycle (CoordOracle.cycle): the first half (CAROUSEL's lap, KICK
-- WAVE's two bars of waves, CANOPY's first half), and RUNWAY's last quarter, its last two of eight bars, where the deck
-- fan peaks; each suite file stays inside the test budget
local HALF = { 0, 1 / 2 }
local LAST_QUARTER = { 3 / 4, 1 }

local h = Checks.new({ track = TRACK }, 0, ...)
local results: { boolean } = {}

local function figures(pattern: string, share: { number }, name: string)
	local run = Checks.run(h, pattern)
	local span = Checks.cycleEnd(h, run) - run.startT
	local fromT, toT = run.startT + span * share[1], run.startT + span * share[2]
	table.insert(results, Checks.report(Checks.figures(h, run, fromT, toT, false, name)))
end

figures(P.Carousel, HALF, "CAROUSEL lights its three hoops' beams on their lasers (fault 3)")
figures(P.KickWave, HALF, "KICK WAVE lights every rank's figure on its lasers (fault 3)")
figures(P.Canopy, HALF, "control: CANOPY's one figure as drawn")
figures(P.Runway, LAST_QUARTER, "control: RUNWAY's deck fan as drawn at its peak")

Checks.finish("coord_harness_stadium_figures", results)
