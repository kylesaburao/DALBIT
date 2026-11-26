--!strict
-- The coordinated-firing play recipes calibrated on the stadium's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): the first half of the no-pattern stretch (Data's noPattern: StadiumTribalTechno's opening, a GREEN control), played by the harness
-- (CoordHarnessStadiumChecks over CoordHarnessStadiumWorld), sampled into the recipe sampler's shape
-- (CoordHarnessStadiumSamples.play) and judged by PlayKitRecipeCoordJudge, the list the Play recipes apply. Calibration
-- (CoordHarnessStadiumSamples.tally), whatever the engine does today:
--   - one way: no_pattern against the harness's capped check (no frame names a pattern, the ring heads at their cap);
--   - known good, no counterpart: heads_move (today's heads turn and none holds one direction throughout);
--   - planted faults: a pattern shown on one sample (no_pattern), every head's heading written once and never again
--     (heads_move: a held head).
-- Judged over the stretch's first half (the test budget); the recipe's own window is the whole stretch.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_quiet.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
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
local CHAR = Rules.Char

local function of(items: { Judge.Item }, name: string): Judge.Item
	for _, it in items do
		if it.check == name then
			return it
		end
	end
	error("no check " .. name)
end

local quiet = VENUE.noPattern
local h = Checks.new({ track = quiet.track }, 0, ...)
local census = Samples.census(h.census)
local T = Samples.tally("playkit_recipe_coord_calib_stadium_quiet")

-- the stretch's first half: the recipe's data with its end there
local half = table.clone(quiet)
half.toS = quiet.toS / 2
local got = Samples.play(h, 0, half.toS)
local items = Judge.noPattern(half, got, census)
T.oneWay(of(items, CHECK.NoPattern), Checks.capped(h, 0, half.toS, "Tribal intro: no pattern, ring heads at their cap"))
T.known(of(items, CHECK.HeadsMove))
local shown: { Sample } = table.clone(got)
local mid = table.clone(assert(Rules.stateAt(got, half.toS / 2), "a state mid-stretch"))
mid.t, mid.at = half.toS / 2, half.toS / 2
mid.pattern = CoordOracle.Pattern.Canopy
table.insert(shown, mid)
table.sort(shown, function(a, b)
	return a.t < b.t
end)
T.planted("a pattern shown", of(Judge.noPattern(half, shown, census), CHECK.NoPattern), CoordOracle.Pattern.Canopy)
-- each head's heading written on its first sample only: held one direction throughout
local held: { Sample } = {}
for i, s in got do
	local c = table.clone(s)
	c.heading = if i == 1 then s.heading else {}
	held[i] = c
end
T.planted("headings held", of(Judge.noPattern(half, held, census), CHECK.HeadsMove), "held one direction")

T.finish()
