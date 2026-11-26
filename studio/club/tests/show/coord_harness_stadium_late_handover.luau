--!strict
-- The stadium's head handovers with both pattern-slot flags on (brief 85 round 2; items 24 and 25: the lasers may cut at
-- a handover, the heads may not), on CoordHarnessStadiumWorld over StadiumPeakTimeTechno, read on what a player sees
-- (each head's drawn cone: lit, its opacity and its beam's direction in the world) and judged by CoordHarnessHandover
-- against the spec's rule (INDEX.md item 6): "A change every head makes together by one rule is a lit sweep timed in
-- beats that lands on the bar line, with no dark time ... Only a change between unrelated looks at a section line is
-- made dark, in the time that move needs." The world, the windows and the lines are CoordHarnessStadiumChecks.handover's;
-- the suites coord_harness_stadium_handover, coord_harness_stadium_late_handover and
-- coord_harness_stadium_midtrack_handover split the track's handovers between them.
-- This suite's check, naming the failure it catches, in windows 2 to 5 (KICK WAVE's, CANOPY's, RISER's and BURST's lines
-- through its first bar), each from a seek:
--   - a head lit on two frames turning more than Rules.AimToleranceDeg between them, from a pattern or stage line to
--     HANDOVER_WINDOW_BEATS beats after it, before the incoming pattern draws any move of its own; the heads slew
--     (FixturePose), so a lit change shows as a lit turn over several frames. From BURST's second stage the drop moment
--     holds the heads (item 24: the pattern owns them through the hit, CoordVenueHeads.overMoment) and the ring heads'
--     pools fly out lit, so those lines are judged at the heads' caps (CoordHarnessHandover.rate) instead.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_late_handover.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local CoordOracle = require("./CoordOracle")
local Checks = require("./CoordHarnessStadiumChecks")

local P = CoordOracle.Pattern
local FRAME_DT = Checks.FRAME_DT

local results: { boolean } = {}
local o = Checks.handover(0, ...)

-- the windows after CAROUSEL's (coord_harness_stadium_handover's window 1), numbered on from it: each line and the
-- window's end (0: HANDOVER_WINDOW_BEATS beats after the line)
local FIRST_WINDOW = 2
local windows: { { number } } = {
	{ o.startOf("kick_wave"), 0 },
	{ o.startOf(P.Canopy), 0 },
	{ o.startOf(P.Riser), 0 },
	{ o.startOf(P.Burst) - FRAME_DT, o.after(o.startOf(P.Burst), o.bar) },
}
for k, win in windows do
	Checks.handoverWindow(o, results, FIRST_WINDOW + k - 1, win[1], win[2])
end

Checks.finish("coord_harness_stadium_late_handover", results)
