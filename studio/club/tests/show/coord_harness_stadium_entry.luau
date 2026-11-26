--!strict
-- The stadium's no-pattern stretch after a seek back into it (brief 85 round 2; the director's HANMADANG twin of
-- coord_harness_eclipse_entry.luau): the stadium harness (CoordHarnessStadiumChecks over CoordHarnessStadiumWorld) on the
-- recipe's no-pattern track (PlayKitRecipeCoordData's hanmadang noPattern: a track opening the slot holds no pattern in,
-- to its toS), its frames sampled into the recipe sampler's shape (CoordHarnessStadiumSamples.play) and judged by
-- PlayKitRecipeCoordJudge.noPattern, the list the Play recipe applies. Each check names the failure it catches:
--   - (precondition) entering the zone one bar into the track's first pattern (toS), the rig shows a pattern;
--   - after the seek to 0 in that same session, a rig attribute naming a pattern in the stretch (no_pattern), or a lit
--     head held one direction throughout (heads_move): the resolver's held frame (a pattern's last frame) shown in the
--     track's held intro;
--   - (control) the same stretch played from 0 in a fresh session.
-- Judged over the stretch's first half (the test budget, as playkit_recipe_coord_calib_stadium_quiet's); the recipe's
-- own window is the whole stretch.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_entry.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
-- The runner passes the stadium harness's sources (coord_harness_stadium_figures.luau's) in as `...`. It prints one line
-- per check with its evidence, then the totals; it exits with an error when a check fails.
local Checks = require("./CoordHarnessStadiumChecks")
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local Judge = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge")
local Rules = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules")
local Samples = require("./CoordHarnessStadiumSamples")

local quiet = Data.Venues.hanmadang.noPattern
-- the stretch's first half: the recipe's data with its end there
local half = table.clone(quiet)
half.toS = quiet.toS / 2

local passed, failed = 0, 0
local function line(ok: boolean, name: string, evidence: string)
	print(string.format("%s %s: %s", if ok then "PASS" else "FAIL", name, evidence))
	if ok then
		passed += 1
	else
		failed += 1
	end
end

-- the stretch's first half from 0 in h's session, judged as the recipe judges it
local function stretch(h: Checks.H, label: string)
	local got = Samples.play(h, 0, half.toS)
	for _, it in Judge.noPattern(half, got, Samples.census(h.census)) do
		line(it.verdict.status == Rules.Status.Pass, label .. " " .. it.check, it.verdict.evidence)
	end
end

-- the entry: one bar into the track's first pattern, played for one bar
local entered = Checks.new({ track = quiet.track }, quiet.toS, ...)
local barS = entered.kit.ClubLife.BarBeats * quiet.beatS
local entryS = quiet.toS + barS
local before = Samples.play(entered, entryS, entryS + barS)
local shown = before[#before].pattern
line(
	shown ~= nil,
	"precondition: entering mid-track",
	string.format("%s at %.3f s shows pattern %s", quiet.track, entryS + barS, tostring(shown))
)
stretch(entered, "after the seek to 0:")

stretch(Checks.new({ track = quiet.track }, 0, ...), "control, a fresh session from 0:")

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_stadium_entry: " .. failed .. " checks failed")
end
