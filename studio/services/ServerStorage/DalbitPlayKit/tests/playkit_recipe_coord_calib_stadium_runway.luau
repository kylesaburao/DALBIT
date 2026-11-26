--!strict
-- The coordinated-firing play recipes calibrated on the stadium's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): RUNWAY's recipe window of StadiumPeakTimeTechno, played by the harness
-- (CoordHarnessStadiumChecks over CoordHarnessStadiumWorld), sampled into the recipe sampler's shape
-- (CoordHarnessStadiumSamples.play) and judged by PlayKitRecipeCoordJudge, the list the Play recipes apply. Calibration
-- (CoordHarnessStadiumSamples.tally), whatever the engine does today:
--   - one way, on the stretch that decides the rules (two beats before the lasers open to the window's end, RUNWAY's last
--     bars, a GREEN control): heads_lay_rows against the harness's heads check, lasers_open and the pattern against its
--     figures check;
--   - planted faults: one head fewer on every state (heads_lay_rows), a beam lit a bar after the run starts (lasers_open
--     names the second).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_runway.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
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

local h = Checks.new({ track = VENUE.track }, 0, ...)
local Kit = h.kit
local VALUES: Judge.Values = {
	barBeats = Kit.ClubLife.BarBeats,
	landingBudget = Kit.ShowCoord.Landing.Budget,
	stepBeats = Kit.ShowCoord.Grid.StepBeats,
	drawsPools = true,
}
local census = Samples.census(h.census)
local T = Samples.tally("playkit_recipe_coord_calib_stadium_runway")

local case = VENUE.cases[CASE.Runway]
local want = case.want :: Data.Want
local fromS, toS = Judge.window(CASE.Runway, case, VALUES)
local got = Samples.play(h, fromS, toS)
local items = Judge.case(CASE.Runway, case, got, census, VALUES)
-- the deciding stretch: two beats before the lasers open, to the window's end
local stretchS = want.opensS - 2 * case.beatS
local run = Checks.run(h, CoordOracle.Pattern.Runway)
local figures = Checks.figures(h, run, stretchS, toS, false, "RUNWAY figures, its last bars")
T.oneWay(of(items, CHECK.Pattern), figures)
T.oneWay(of(items, CHECK.LasersOpen), figures)
T.oneWay(of(items, CHECK.HeadsLayRows), Checks.heads(h, run, stretchS, toS, "RUNWAY heads, its last bars"))
T.planted(
	"one head fewer",
	of(Judge.case(CASE.Runway, case, Samples.dropOne(got, FAM.Heads), census, VALUES), CHECK.HeadsLayRows),
	"(the pattern's"
)
-- a beam lit a bar after the run starts, for one sample
local earlyT = case.startS + Kit.ClubLife.BarBeats * case.beatS
local base = assert(Rules.stateAt(got, earlyT), "a RUNWAY state a bar in")
local early = table.clone(base)
early.fixtures = table.clone(base.fixtures)
early.t, early.at = earlyT, earlyT
local sig = early.fixtures[FAM.Lasers]
early.fixtures[FAM.Lasers] = CHAR.Lit .. string.sub(sig, 2)
local back = table.clone(base)
back.t, back.at = earlyT + case.beatS, earlyT + case.beatS
local planted: { Sample } = table.clone(got)
table.insert(planted, early)
table.insert(planted, back)
table.sort(planted, function(a, b)
	return a.t < b.t
end)
T.planted(
	string.format("a beam lit at %.3f s", earlyT),
	of(Judge.case(CASE.Runway, case, planted, census, VALUES), CHECK.LasersOpen),
	string.format("first lit %.3f s", earlyT)
)

T.finish()
