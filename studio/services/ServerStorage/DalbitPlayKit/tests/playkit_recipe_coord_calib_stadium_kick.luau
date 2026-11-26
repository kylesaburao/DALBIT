--!strict
-- The coordinated-firing play recipes calibrated on the stadium's offline flags-on harness (brief 85 round 2;
-- docs/reviews/85-review-verification.md "Calibrating recipes on known-good behaviour"): KICK WAVE's first two bars of
-- StadiumPeakTimeTechno, played by the harness (CoordHarnessStadiumChecks over CoordHarnessStadiumWorld), sampled into the recipe sampler's shape
-- (CoordHarnessStadiumSamples.play) and judged by PlayKitRecipeCoordJudge, the list the Play recipes apply. Calibration
-- (CoordHarnessStadiumSamples.tally), whatever the engine does today:
--   - agree: aims_still against the harness's still check, ring lasers and the others together;
--   - one way: lasers_peak and the pattern against the figures check;
--   - known good, no counterpart: firing_travels;
--   - planted faults: one beam fewer on every state (lasers_peak), the lasers frozen (firing_travels), one lit beam turned
--     past Rules.AimToleranceDeg (aims_still names it).
-- Judged over the run's first two bars, sampled from two frames before its start (the test budget); the recipe's own
-- window runs from its seek to the run's end.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_calib_stadium_kick.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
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
-- a case cut to its run's first two bars (the test budget): the recipe's data with its end there
local BARS = 2
-- frames sampled before the run's start, so its first frame is read as the rig turns
local LEAD = 2
local function cut(key: string): Data.Case
	local c = table.clone(VENUE.cases[key])
	c.toS = c.startS + BARS * Kit.ClubLife.BarBeats * c.beatS
	return c
end
local T = Samples.tally("playkit_recipe_coord_calib_stadium_kick")

-- KICK WAVE
local kick = cut(CASE.KickWave)
local toS = kick.toS :: number
local ks = Samples.play(h, kick.startS - LEAD * Checks.FRAME_DT, toS)
local kitems = Judge.case(CASE.KickWave, kick, ks, census, VALUES)
local krun = Checks.run(h, CoordOracle.Pattern.KickWave)
local kfig = Checks.figures(h, krun, kick.startS, toS, false, "KICK WAVE figures")
T.oneWay(of(kitems, CHECK.Pattern), kfig)
T.oneWay(of(kitems, CHECK.LasersPeak), kfig)
T.known(of(kitems, CHECK.FiringTravels))
local ring = Checks.still(h, krun, kick.startS, toS, true, "KICK WAVE ring lasers still")
local fixed = Checks.still(h, krun, kick.startS, toS, false, "KICK WAVE fixed lasers still")
T.agree(
	of(kitems, CHECK.AimsStill),
	{ name = "KICK WAVE still", ok = ring.ok and fixed.ok, detail = ring.detail .. " | " .. fixed.detail }
)
T.planted(
	"one beam fewer",
	of(Judge.case(CASE.KickWave, kick, Samples.dropOne(ks, FAM.Lasers), census, VALUES), CHECK.LasersPeak),
	"(the pattern's"
)
T.planted(
	"lasers frozen",
	of(Judge.case(CASE.KickWave, kick, Samples.freeze(ks, FAM.Lasers), census, VALUES), CHECK.FiringTravels),
	"distinct sets"
)
-- one lit beam turned mid-window, across its aim
local midT = (kick.startS + toS) / 2
local mid = table.clone(assert(Rules.stateAt(ks, midT), "a KICK WAVE state mid-window"))
local beam = assert(string.find(mid.fixtures[FAM.Lasers], "[^" .. CHAR.Dark .. "]"), "a lit beam mid-window")
local key = tostring(beam)
local aim: Rules.Dir? = nil
for _, s in ks do
	if s.t <= midT and s.aims[key] ~= nil then
		aim = s.aims[key]
	end
end
local a = assert(aim, "the beam's aim before mid-window")
local axis = if math.abs(a[1]) < 0.5 then { 1, 0, 0 } else { 0, 1, 0 }
local px, py, pz = a[2] * axis[3] - a[3] * axis[2], a[3] * axis[1] - a[1] * axis[3], a[1] * axis[2] - a[2] * axis[1]
local len = math.sqrt(px * px + py * py + pz * pz)
local r = math.rad(Rules.AimToleranceDeg * 4)
local c, sn = math.cos(r), math.sin(r)
mid.t, mid.at = midT, midT
mid.aims = { [key] = { a[1] * c + px / len * sn, a[2] * c + py / len * sn, a[3] * c + pz / len * sn } }
local turned: { Sample } = table.clone(ks)
table.insert(turned, mid)
table.sort(turned, function(x, y)
	return x.t < y.t
end)
T.planted(
	string.format("beam %s turned at %.3f s", key, midT),
	of(Judge.case(CASE.KickWave, kick, turned, census, VALUES), CHECK.AimsStill),
	census.ids[FAM.Lasers][beam]
)

T.finish()
