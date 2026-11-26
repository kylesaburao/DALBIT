--!strict
-- The coordinated-firing play recipes calibrated on the stadium's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): CAROUSEL's recipe window of
-- StadiumPeakTimeTechno, played by the harness (CoordHarnessStadiumChecks over CoordHarnessStadiumWorld), sampled into
-- the recipe sampler's shape (CoordHarnessStadiumSamples.play) and judged by PlayKitRecipeCoordJudge, the list the Play
-- recipes apply. Calibration (CoordHarnessStadiumSamples.tally), whatever the engine does today:
--   - one way: heads_lit against the heads check, fence_lit and the pattern against the figures check;
--   - known good, no counterpart: pointer_walks;
--   - planted faults: one beam fewer on every state (fence_lit), the pointer frozen (pointer_walks);
--   - a viewer on the floor (World.viewer at each of VIEWER_R, the Play's distances from the bowl's centre): the
--     pointer read from the heads' lens opacity walks (known good), and the same frames read from the cones' beam opacity,
--     which StadiumCones dims by the viewer's closeness to each beam's axis, hold still (planted: pointer_walks FAILs).
-- Judged over the recipe's window (Data's toS: one beat past the last count reached), sampled from LEAD frames before
-- the run's start rather than from the seek (the test budget). The lead-in plays the case's seek (Data's seekS) up to
-- the first sample, unsampled, as the Play run does: the session already holds the heads, so CAROUSEL's line is a dark
-- handover (MovePlan's dark time), not the slot taking the heads at a session's start (the farthest move's time).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_carousel.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
-- The runner passes the stadium harness's sources (coord_harness_stadium_figures.luau's) in as `...`. It prints one line
-- per check with its evidence, then the totals; it exits with an error when a check fails.
local Checks = require("../../../../club/tests/show/CoordHarnessStadiumChecks")
local CoordOracle = require("../../../../club/tests/show/CoordOracle")
local Data = require("../PlayKitRecipeCoordData")
local Judge = require("../PlayKitRecipeCoordJudge")
local Rules = require("../PlayKitRecipeCoordRules")
local Samples = require("../../../../club/tests/show/CoordHarnessStadiumSamples")

type Sample = Rules.Sample

local VENUE = Data.Venues.hanmadang
local CASE = Data.Case
local CHECK = Judge.Check
local FAM = Rules.Fam

local function of(items: { Judge.Item }, name: string): Judge.Item
	for _, it in items do
		if it.check == name then
			return it
		end
	end
	error("no check " .. name)
end

local h = Checks.new({ track = VENUE.track }, 0, ...)
local Kit = h.kit
local VALUES: Judge.Values = {
	barBeats = Kit.ClubLife.BarBeats,
	landingBudget = Kit.ShowCoord.Landing.Budget,
	drawsPools = true,
}
local census = Samples.census(h.census)
-- frames sampled before the run's start, so its first frame is read as the rig turns
local LEAD = 2
-- the viewer's distances east of the bowl's centre, studs: the range a player stands at on the floor in a Play run
local VIEWER_R = { 90, 130 }
local T = Samples.tally("playkit_recipe_coord_calib_stadium_carousel")

-- CAROUSEL
local carousel = VENUE.cases[CASE.Carousel]
local fromS = carousel.startS - LEAD * Checks.FRAME_DT
local lead = carousel.seekS
h.world.seek(lead - Checks.FRAME_DT)
while lead < fromS do
	h.world.frame(lead, Checks.FRAME_DT)
	lead += Checks.FRAME_DT
end
local cs = Samples.play(h, fromS, carousel.toS :: number)
local citems = Judge.case(CASE.Carousel, carousel, cs, census, VALUES)
local crun = Checks.run(h, CoordOracle.Pattern.Carousel)
local cfig = Checks.figures(h, crun, carousel.startS, carousel.toS :: number, false, "CAROUSEL figures")
T.oneWay(of(citems, CHECK.Pattern), cfig)
T.oneWay(of(citems, CHECK.FenceLit), cfig)
T.oneWay(of(citems, CHECK.HeadsLit), Checks.heads(h, crun, carousel.startS, carousel.toS :: number, "CAROUSEL heads"))
T.known(of(citems, CHECK.PointerWalks))
T.planted(
	"one beam fewer",
	of(Judge.case(CASE.Carousel, carousel, Samples.dropOne(cs, FAM.Lasers), census, VALUES), CHECK.FenceLit),
	"(the pattern's"
)
T.planted(
	"pointer frozen",
	of(Judge.case(CASE.Carousel, carousel, Samples.freezePeaks(cs), census, VALUES), CHECK.PointerWalks),
	"distinct sets"
)

for _, r in VIEWER_R do
	h.world.viewer(r)
	local seen, beamPeaks = Samples.play(h, fromS, carousel.toS :: number)
	T.known(of(Judge.case(CASE.Carousel, carousel, seen, census, VALUES), CHECK.PointerWalks))
	T.planted(
		"beam opacity read by a viewer at " .. r,
		of(Judge.case(CASE.Carousel, carousel, Samples.repeaked(seen, beamPeaks), census, VALUES), CHECK.PointerWalks),
		"distinct sets"
	)
end
h.world.viewer(nil)

T.finish()
