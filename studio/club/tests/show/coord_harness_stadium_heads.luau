--!strict
-- The stadium's heads under patterns with both pattern-slot flags on (brief 85 item 27, "Patterns own all heads";
-- docs/reviews/85-review-hanmadang.md finding 4): on every frame where the spec (CoordOracle) lights every head, the lit
-- heads are the spec's (by manifest fixture id), every ring head lit, so the ring-head cap (Kit's HeadLitShare,
-- StadiumHeadCap) cuts none of them (CoordHarnessStadiumChecks.heads), over the first half of CAROUSEL's and KICK WAVE's
-- first spec cycle on StadiumPeakTimeTechno. The control: outside patterns the cap still applies, in the no-pattern
-- intro of StadiumTribalTechno (from its first beat, before its first run) over one round of the cap's selection
-- (HeadRestStepBeats times HeadRestGroups beats): no frame names a pattern, and the ring heads lit reach the cap and
-- never pass it (CoordHarnessStadiumChecks.capped).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_heads.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local BeatMap = require("../../client/Show/BeatMap")
local Checks = require("./CoordHarnessStadiumChecks")
local CoordOracle = require("./CoordOracle")

local P = CoordOracle.Pattern
local TRACK = "StadiumPeakTimeTechno"
-- the track whose intro plays no pattern (the director's ruling for the no-pattern stretch)
local INTRO_TRACK = "StadiumTribalTechno"
-- the windows' share of a pattern's first spec cycle: the first half
local HALF = 1 / 2

local results: { boolean } = {}
local h = Checks.new({ track = TRACK }, 0, ...)
for _, pattern in { P.Carousel, P.KickWave } do
	local run = Checks.run(h, pattern)
	local toT = run.startT + (Checks.cycleEnd(h, run) - run.startT) * HALF
	local name = string.upper((string.gsub(run.pattern, "_", " ")))
		.. ": every head the spec lights is lit, the ring heads uncut (fault 4, item 27)"
	table.insert(results, Checks.report(Checks.heads(h, run, run.startT, toT, name)))
end

local intro = Checks.new({ track = INTRO_TRACK }, 0, ...)
local beams = intro.kit.ShowVenues[intro.world.venueId].Beams
local map = intro.schedule.map
local fromT = BeatMap.timeAt(map, map.firstBeat) :: number
local toT = BeatMap.timeAt(map, map.firstBeat + beams.HeadRestStepBeats * beams.HeadRestGroups) :: number
local first = intro.schedule.runs[1]
assert(first == nil or first.startT >= toT, "the control's window ends before the intro track's first pattern")
table.insert(
	results,
	Checks.report(Checks.capped(intro, fromT, toT, "control: outside patterns the ring heads stay within HeadLitShare"))
)

Checks.finish("coord_harness_stadium_heads", results)
