--!strict
-- The stadium's still aims in the ring's frame with both pattern-slot flags on (brief 85 item 28, "Ride with the
-- rings"; docs/reviews/85-review-hanmadang.md finding 6): in a still-aim pattern each lit laser beam's aim stays within
-- PlayKitRecipeCoordRules.AimToleranceDeg of its first lit aim in the window, read in its lens's frame, which rides with
-- its ring (CoordHarnessStadiumRead: the rings drop without turning and the lens never turns), while the rings ride
-- (the lens heights' range is the evidence). KICK WAVE's ring lasers (the inner and outer hoops) must be lit where the
-- spec lights them, so the check is never passed on no beams (CoordHarnessStadiumChecks.still); CAROUSEL's outer hoop is
-- on a ring too. The control: KICK WAVE's lasers off the rings (the deck fan, the pylon and rim hoops) hold their aims.
-- Each over the first half of the pattern's first spec cycle on StadiumPeakTimeTechno.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_aims.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local Checks = require("./CoordHarnessStadiumChecks")
local CoordOracle = require("./CoordOracle")

local P = CoordOracle.Pattern
local TRACK = "StadiumPeakTimeTechno"
-- the windows' share of a pattern's first spec cycle: the first half
local HALF = 1 / 2

local results: { boolean } = {}
local h = Checks.new({ track = TRACK }, 0, ...)
local function still(pattern: string, ring: boolean, name: string)
	local run = Checks.run(h, pattern)
	local toT = run.startT + (Checks.cycleEnd(h, run) - run.startT) * HALF
	table.insert(results, Checks.report(Checks.still(h, run, run.startT, toT, ring, name)))
end

still(P.KickWave, true, "KICK WAVE: ring lasers lit and their aims still in the ring's frame (item 28)")
still(P.Carousel, true, "CAROUSEL: the outer hoop's aims still in the ring's frame (item 28)")
still(P.KickWave, false, "control: KICK WAVE's lasers off the rings hold their aims")

Checks.finish("coord_harness_stadium_aims", results)
