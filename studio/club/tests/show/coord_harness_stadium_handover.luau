--!strict
-- The stadium's head handovers with both pattern-slot flags on (brief 85 round 2; items 24 and 25: the lasers may cut at
-- a handover, the heads may not), on CoordHarnessStadiumWorld over StadiumPeakTimeTechno, read on what a player sees
-- (each head's drawn cone: lit, its opacity and its beam's direction in the world) and judged by CoordHarnessHandover
-- against the spec's rule (INDEX.md item 6): "A change every head makes together by one rule is a lit sweep timed in
-- beats that lands on the bar line, with no dark time ... Only a change between unrelated looks at a section line is
-- made dark, in the time that move needs." The world, the windows and the lines are CoordHarnessStadiumChecks.handover's;
-- the suites coord_harness_stadium_handover, coord_harness_stadium_late_handover and
-- coord_harness_stadium_midtrack_handover split the track's handovers between them.
-- This suite's checks, each naming the failure it catches:
--   - a head lit on two frames turning more than Rules.AimToleranceDeg between them, from a pattern or stage line (or
--     the session's start inside a pattern; a fresh join before the first pattern shows the session's own heads, and its
--     first pattern's line is the slot taking them) to HANDOVER_WINDOW_BEATS beats after it, before the incoming pattern
--     draws any move of its own, over a fresh join through RUNWAY's first line and window 1 at CAROUSEL's line (from a
--     seek, through CAROUSEL's first lap); the heads slew (FixturePose), so a lit change shows as a lit turn over several
--     frames;
--   - RUNWAY to CAROUSEL (RINGS to ONE RING, looks no rule of the venue's patterns joins): the heads go dark for the move
--     after the line (some head dark within HANDOVER_WINDOW_BEATS beats);
--   - (control, must fail) the AimToleranceDeg judge over CAROUSEL's own lit ring sweep (the lap's last beat): a reader
--     blind to head motion passes it; (control) the same sweep judged at the caps passes (the drawn lit move is legal).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_handover.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local Checks = require("./CoordHarnessStadiumChecks")
local Handover = require("./CoordHarnessHandover")

type Line = Handover.Line

-- after window 1's line, CAROUSEL's first lap's bars played (and HANDOVER_WINDOW_BEATS), for the controls
local CAROUSEL_LAP_BARS = 2
local WINDOW_BEATS = Checks.HANDOVER_WINDOW_BEATS

local results: { boolean } = {}
local o = Checks.handover(0, ...)
local after = o.after

-- a fresh join at the track's start, through RUNWAY's first line
local first = o.h.schedule.runs[1].startT
local fresh = o.play(0, after(first, WINDOW_BEATS), false)
Checks.judged(results, "a fresh join into RUNWAY: lit heads hold from each line", fresh, o.lines(fresh, true))

-- window 1: CAROUSEL's line, from a seek, through its first lap
local carousel = o.startOf("carousel")
local carouselSamples =
	Checks.handoverWindow(o, results, 1, carousel, after(carousel, CAROUSEL_LAP_BARS * o.bar + WINDOW_BEATS))

-- RUNWAY to CAROUSEL: unrelated looks, the move made dark after the line
local darkFrames = 0
for _, s in carouselSamples do
	if s.t >= carousel and s.t < after(carousel, WINDOW_BEATS) then
		for _, l in s.level do
			if l <= 0 then
				darkFrames += 1
				break
			end
		end
	end
end
Checks.mark(
	results,
	darkFrames > 0,
	string.format(
		"RUNWAY to CAROUSEL at %.3f s: the move to ONE RING is made dark after the line (%d frames with a dark head)",
		carousel,
		darkFrames
	)
)

-- the controls on CAROUSEL's first lap's lit sweep (its last beat, landing on the lap's line)
local lap = after(carousel, CAROUSEL_LAP_BARS * o.bar)
local sweep: { Line } = { { t = after(lap, -1), toT = lap, tolDeg = o.tight, name = "CAROUSEL's ring sweep" } }
local seen = Handover.litTurn(carouselSamples, sweep[1].t, sweep[1].toT)
Checks.mark(
	results,
	not Handover.ok(Handover.judge(carouselSamples, sweep)),
	string.format(
		"control, CAROUSEL's lit ring sweep turns the heads past the still tolerance (largest %.2f degrees a frame)",
		seen
	)
)
sweep[1].tolDeg = o.wave
Checks.mark(
	results,
	Handover.ok(Handover.judge(carouselSamples, sweep)),
	string.format("control, CAROUSEL's lit ring sweep stays within the heads' caps (%.2f degrees a frame)", o.wave)
)

Checks.finish("coord_harness_stadium_handover", results)
