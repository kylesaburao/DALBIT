--!strict
-- The coordinated-firing play recipes calibrated on the stadium's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): the riser_burst recipe window of StadiumPeakTimeTechno with REDUCE MOTION on, played by the harness
-- (CoordHarnessStadiumChecks over CoordHarnessStadiumWorld), sampled into the recipe sampler's shape
-- (CoordHarnessStadiumSamples.play) and judged by PlayKitRecipeCoordJudge, the list the Play recipes apply. Calibration
-- (CoordHarnessStadiumSamples.tally), whatever the engine does today:
--   - agree: no_flash_no_white against the harness's calm check (no strobe on-edge, no white on any family) over the same
--     window;
--   - planted faults: a strobe lit on one sample (an on-edge), a head white on one sample.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_reduce.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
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

local case = VENUE.cases[CASE.RiserBurst]
local h = Checks.new({ track = VENUE.track, reduce = true }, case.seekS, ...)
local Kit = h.kit
local VALUES: Judge.Values = {
	barBeats = Kit.ClubLife.BarBeats,
	landingBudget = Kit.ShowCoord.Landing.Budget,
	stepBeats = Kit.ShowCoord.Grid.StepBeats,
	drawsPools = true,
}
local census = Samples.census(h.census)
local T = Samples.tally("playkit_recipe_coord_calib_stadium_reduce")

local fromS, toS = Judge.window(CASE.RiserBurst, case, VALUES)
local got = Samples.play(h, fromS, toS)
local items = Judge.reduce(case, got, census, VALUES)
local run = Checks.run(h, CoordOracle.Pattern.Riser)
T.agree(of(items, CHECK.NoFlashNoWhite), Checks.calm(h, run, fromS, toS, false, "REDUCE MOTION calm"))
-- one sample in the window's middle with a fixture changed, then back
local function planted(fam: string, char: string): { Sample }
	local t = (fromS + toS) / 2
	local base = assert(Rules.stateAt(got, t), "a state mid-window")
	local one = table.clone(base)
	one.fixtures = table.clone(base.fixtures)
	one.t, one.at = t, t
	local sig = one.fixtures[fam]
	one.fixtures[fam] = char .. string.sub(sig, 2)
	local back = table.clone(base)
	back.t, back.at = t + case.beatS, t + case.beatS
	local out: { Sample } = table.clone(got)
	table.insert(out, one)
	table.insert(out, back)
	table.sort(out, function(a, b)
		return a.t < b.t
	end)
	return out
end
T.planted(
	"a strobe lit",
	of(Judge.reduce(case, planted(FAM.Strobes, CHAR.Lit), census, VALUES), CHECK.NoFlashNoWhite),
	"strobe"
)
T.planted(
	"a head white",
	of(Judge.reduce(case, planted(FAM.Heads, CHAR.White), census, VALUES), CHECK.NoFlashNoWhite),
	"heads white 1"
)

T.finish()
