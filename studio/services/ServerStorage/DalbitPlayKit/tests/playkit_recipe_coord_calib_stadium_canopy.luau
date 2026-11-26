--!strict
-- The coordinated-firing play recipes calibrated on the stadium's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): CANOPY (a GREEN control) and
-- RISER's black beat, each window of StadiumPeakTimeTechno played by the harness (CoordHarnessStadiumChecks over
-- CoordHarnessStadiumWorld), sampled into the recipe sampler's shape (CoordHarnessStadiumSamples.play) and judged by
-- PlayKitRecipeCoordJudge, the list the Play recipes apply. Calibration (CoordHarnessStadiumSamples.tally), whatever the
-- engine does today:
--   - one way against the harness's figures check over CANOPY's run (sheet_lit and pattern: the rule counts the most beams,
--     the harness every frame's beams per laser);
--   - known good, with no harness counterpart: strobes_pop and landing_lights over CANOPY, strobes_lit, black_beat and
--     white_hit over RISER into BURST;
--   - planted faults: one beam fewer on every state (sheet_lit), the strobes frozen (strobes_pop), one landing light gone
--     (landing_lights), the pattern renamed, one strobe fewer (strobes_lit), one head lit in the middle of the black beat
--     (black_beat names it), one head not white through the hit (white_hit names it).
-- RISER's window ends one beat past the drop (its pattern, strobes, black beat and hit are judged here; BURST's per-frame
-- counts after the hit carry an open harness mismatch). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_canopy.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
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
-- the planted head: its census index; a pattern name no case shows
local PLANT_HEAD = 5
local RENAMED = "planted"

local h = Checks.new({ track = VENUE.track }, 0, ...)
local Kit = h.kit
local VALUES: Judge.Values = {
	barBeats = Kit.ClubLife.BarBeats,
	landingBudget = Kit.ShowCoord.Landing.Budget,
	drawsPools = true,
}
local census = Samples.census(h.census)
local T = Samples.tally("playkit_recipe_coord_calib_stadium_canopy")

local function of(items: { Judge.Item }, name: string): Judge.Item
	for _, it in items do
		if it.check == name then
			return it
		end
	end
	error("no check " .. name)
end

-- CANOPY
local canopy = VENUE.cases[CASE.Canopy]
local fromS, toS = Judge.window(CASE.Canopy, canopy, VALUES)
local got = Samples.play(h, fromS, toS)
local items = Judge.case(CASE.Canopy, canopy, got, census, VALUES)
local figures =
	Checks.figures(h, Checks.run(h, CoordOracle.Pattern.Canopy), canopy.startS, toS, false, "CANOPY figures")
T.oneWay(of(items, CHECK.SheetLit), figures)
T.oneWay(of(items, CHECK.Pattern), figures)
T.known(of(items, CHECK.StrobesPop))
T.known(of(Judge.landing(canopy, got, census, VALUES), CHECK.Landing))
T.planted(
	"one beam fewer",
	of(Judge.case(CASE.Canopy, canopy, Samples.dropOne(got, FAM.Lasers), census, VALUES), CHECK.SheetLit),
	"(the pattern's"
)
T.planted(
	"strobes frozen",
	of(Judge.case(CASE.Canopy, canopy, Samples.freeze(got, FAM.Strobes), census, VALUES), CHECK.StrobesPop),
	"distinct sets"
)
T.planted(
	"one landing light gone",
	of(Judge.landing(canopy, Samples.fewerLights(got), census, VALUES), CHECK.Landing),
	"lights for"
)

-- RISER's black beat
local riser = VENUE.cases[CASE.RiserBurst]
local dropS, beatS = riser.dropS :: number, riser.beatS
local rose = Samples.play(h, riser.seekS, dropS + beatS)
local riserItems = Judge.case(CASE.RiserBurst, riser, rose, census, VALUES)
T.known(of(riserItems, CHECK.StrobesLit))
T.known(of(riserItems, CHECK.BlackBeat))
T.known(of(riserItems, CHECK.WhiteHit))
local plantHead = census.ids[FAM.Heads][PLANT_HEAD]
T.planted(
	"a pattern renamed",
	of(Judge.case(CASE.RiserBurst, riser, Samples.renamed(rose, RENAMED), census, VALUES), CHECK.Pattern),
	RENAMED
)
T.planted(
	"one strobe fewer",
	of(Judge.case(CASE.RiserBurst, riser, Samples.dropOne(rose, FAM.Strobes), census, VALUES), CHECK.StrobesLit),
	"(the pattern's"
)
T.planted(
	string.format("%s not white in the hit", plantHead),
	of(
		Judge.case(
			CASE.RiserBurst,
			riser,
			Samples.recolour(rose, FAM.Heads, PLANT_HEAD, CHAR.Lit, dropS, dropS + beatS),
			census,
			VALUES
		),
		CHECK.WhiteHit
	),
	plantHead
)
local plantT = dropS - beatS / 2
local base = assert(Rules.stateAt(rose, plantT), "a state in the black beat")
local lit = table.clone(base)
lit.fixtures = table.clone(base.fixtures)
lit.t, lit.at = plantT, plantT
local heads = lit.fixtures[FAM.Heads]
lit.fixtures[FAM.Heads] = string.sub(heads, 1, PLANT_HEAD - 1) .. CHAR.Lit .. string.sub(heads, PLANT_HEAD + 1)
local after = table.clone(base)
after.t, after.at = plantT + beatS / 4, plantT + beatS / 4
local planted: { Sample } = table.clone(rose)
table.insert(planted, lit)
table.insert(planted, after)
table.sort(planted, function(a, b)
	return a.t < b.t
end)
T.planted(
	string.format("%s lit at %.3f s", plantHead, plantT),
	of(Judge.case(CASE.RiserBurst, riser, planted, census, VALUES), CHECK.BlackBeat),
	plantHead
)

T.finish()
