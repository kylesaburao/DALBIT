--!strict
-- The coordinated-firing play recipes calibrated on the stadium's offline flags-on harness (brief 85 round 2): RISER then
-- BURST's no_drop_flash over its recipe's whole window of StadiumPeakTimeTechno (PlayKitRecipeCoordJudge.window: the seek
-- to the drop's first bar's end), played by the harness (CoordHarnessStadiumChecks over CoordHarnessStadiumWorld),
-- sampled into the recipe sampler's shape (CoordHarnessStadiumSamples.play) and judged by PlayKitRecipeCoordJudge with
-- the stadium's values, its Beams' MomentPools among them. Brief 85 item 24 gives the peak drop's special moment the heads
-- from the stage after the hit, and the moment's heads show its own look, white among it, so the rule judges the heads the
-- slot owns. Calibration (CoordHarnessStadiumSamples.tally):
--   - known good, no counterpart: no_drop_flash, its evidence naming the moment's heads excluded (MomentPools of them);
--   - planted faults: the rule with no moment heads (the venue values without MomentPools) on the same samples FAILs
--     naming the moment's white heads; a slot head (dark at the hit's end) white PLANT_FRAMES frames past the hit's end;
--     a slot head lit on the first sample past the hit's end, so the moment's heads aren't MomentPools.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_burst.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
-- The runner passes the stadium harness's sources (coord_harness_stadium_figures.luau's) in as `...`. It prints one line
-- per check with its evidence, then the totals; it exits with an error when a check fails.
local Checks = require("../../../../club/tests/show/CoordHarnessStadiumChecks")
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
-- frames past the hit's end the planted white head is stamped
local PLANT_FRAMES = 2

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
local POOLS: number = Kit.ShowVenues.hanmadang.Beams.MomentPools
local VALUES: Judge.Values = {
	barBeats = Kit.ClubLife.BarBeats,
	landingBudget = Kit.ShowCoord.Landing.Budget,
	drawsPools = true,
	momentHeads = POOLS,
}
local UNEXCUSED: Judge.Values = table.clone(VALUES)
UNEXCUSED.momentHeads = nil
local census = Samples.census(h.census)
local T = Samples.tally("playkit_recipe_coord_calib_stadium_burst")

local case = VENUE.cases[CASE.RiserBurst]
local fromS, toS = Judge.window(CASE.RiserBurst, case, VALUES)
local samples = Samples.play(h, fromS, toS)
local hitEnd = case.hitEndS :: number
local function judged(got: { Sample }, values: Judge.Values): Judge.Item
	return of(Judge.case(CASE.RiserBurst, case, got, census, values), CHECK.NoDropFlash)
end

local good = judged(samples, VALUES)
T.known(good)
local excludedText = "moment heads excluded: " .. POOLS
assert(string.find(good.verdict.evidence, excludedText, 1, true), "no_drop_flash's evidence names " .. excludedText)
T.planted("no moment heads excused", judged(samples, UNEXCUSED), "heads white in")

-- a slot head: the first one dark on the first sample past the hit's end
local after: Sample? = nil
for _, s in samples do
	if s.t >= hitEnd and (after == nil or s.t < after.t) then
		after = s
	end
end
local afterSig = (assert(after, "a sample past the hit's end") :: Sample).fixtures[FAM.Heads]
local slot = assert(string.find(afterSig, CHAR.Dark, 1, true), "a slot head dark past the hit's end")
local slotId = census.ids[FAM.Heads][slot]
local flashT = hitEnd + PLANT_FRAMES * Checks.FRAME_DT
T.planted(
	string.format("slot head %s white at %.3f s", slotId, flashT),
	judged(Samples.plant(samples, flashT, FAM.Heads, slot, CHAR.White, case.beatS / 4), VALUES),
	slotId
)
local litAfter = Samples.recolour(samples, FAM.Heads, slot, CHAR.Lit, hitEnd, hitEnd + Checks.FRAME_DT)
T.planted(
	string.format("slot head %s lit at the hit's end", slotId),
	judged(litAfter, VALUES),
	"(its MomentPools " .. POOLS .. ")"
)

T.finish()
