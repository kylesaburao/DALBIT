--!strict
-- The stadium's head handovers with both pattern-slot flags on (brief 85 round 2; items 24 and 25: the lasers may cut at
-- a handover, the heads may not), on CoordHarnessStadiumWorld over StadiumPeakTimeTechno, read on what a player sees
-- (each head's drawn cone: lit, its opacity and its beam's direction in the world) and judged by CoordHarnessHandover
-- against the spec's rule (INDEX.md item 6): "A change every head makes together by one rule is a lit sweep timed in
-- beats that lands on the bar line, with no dark time ... Only a change between unrelated looks at a section line is
-- made dark, in the time that move needs." Each check names the failure it catches:
--   - a head lit on two frames turning more than Rules.AimToleranceDeg between them, from a pattern or stage line (or
--     the session's start inside a pattern: a mid-track entry; a fresh join before the first pattern shows the
--     session's own heads, and its first pattern's line is the slot taking them) to WINDOW_BEATS beats after it, before the incoming
--     pattern draws any move of its own; the heads slew (FixturePose), so a lit change shows as a lit turn over several
--     frames. From BURST's second stage the drop moment holds the heads (item 24: the pattern owns them through the
--     hit, CoordVenueHeads.overMoment) and the ring heads' pools fly out lit, so those lines are judged at the heads'
--     caps (CoordHarnessHandover.rate) instead;
--   - RUNWAY to CAROUSEL (RINGS to ONE RING, looks no rule of the venue's patterns joins): the heads go dark for the move
--     after the line (some head dark within WINDOW_BEATS beats);
--   - (control, must fail) the AimToleranceDeg judge over CAROUSEL's own lit ring sweep (the lap's last beat): a reader
--     blind to head motion passes it; (control) the same sweep judged at the caps passes (the drawn lit move is legal).
-- Each window after a seek starts LEAD_BEATS beats before its first line, unjudged (a seek is a jump, VenueStep.jumped).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_stadium_handover.luau kit studio/npc/tests/kit.luau studio/club/client/BeamCast.luau studio/club/client/ClubBeatPlace.luau studio/club/client/ClubBlasts.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigState.luau studio/club/client/CoordVenue.luau studio/club/client/DjLight.luau studio/club/client/LandingRig.luau studio/club/client/LaserAims.luau studio/club/client/LaserFan.luau studio/club/client/LaserSystem.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigVenue.luau studio/club/client/RigCache.luau studio/club/client/RigSession.luau studio/club/client/RigStadium.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumBlasts.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumHaze.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumLaserStops.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/StadiumRig.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/VenueEvent.luau studio/club/client/VenueHere.luau studio/club/client/VenuePlans.luau studio/club/client/VenueStickWash.luau
local BeatMap = require("../../client/Show/BeatMap")
local CoordOracle = require("./CoordOracle")
local Rules = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules")
local SeoulManifest = require("../../client/SeoulManifest")
local Checks = require("./CoordHarnessStadiumChecks")
local Handover = require("./CoordHarnessHandover")
local Read = require("./CoordHarnessStadiumRead")

type Sample = Handover.Sample
type Line = Handover.Line

local P = CoordOracle.Pattern
local TRACK = "StadiumPeakTimeTechno"
-- from a line, the beats judged: past the slowest dark move at the caps, before any pattern's first drawn move
local WINDOW_BEATS = 2
-- BURST's stages after its hit (Burst.luau's first stage), which the drop moment's heads hold (item 24)
local BURST_HIT_STAGE = 1
-- each seek's unjudged lead-in before its window's first line, in beats (past the heads' settling after the jump)
local LEAD_BEATS = 2
-- the mid-track entry: the session joins inside RUNWAY's second run, this many bars before CAROUSEL's line
local ENTRY_BARS = 1
-- after each window's last line, the beats played (WINDOW_BEATS, and CAROUSEL's first lap's sweep for the controls)
local CAROUSEL_LAP_BARS = 2
local FRAME_DT = Checks.FRAME_DT

-- the session's start and every pattern or stage line in samples, each judged to WINDOW_BEATS beats after it
local function linesOf(
	samples: { Sample },
	session: boolean,
	after: (t: number, n: number) -> number,
	tight: number,
	wave: number
): { Line }
	local out: { Line } = {}
	local function add(t: number, name: string, tol: number)
		table.insert(out, { t = t, toT = after(t, WINDOW_BEATS), tolDeg = tol, name = name })
	end
	if session and samples[1].pattern ~= nil then
		add(samples[1].t, "session start", tight)
	end
	local at: { [number]: Sample } = {}
	for _, s in samples do
		at[s.t] = s
	end
	for _, t in Handover.changes(samples) do
		local s = at[t]
		local isWave = s.pattern == P.Burst and s.stage > BURST_HIT_STAGE
		add(t, string.format("%s stage %d", tostring(s.pattern), s.stage), if isWave then wave else tight)
	end
	return out
end

local results: { boolean } = {}
local function report(ok: boolean, line: string)
	print((if ok then "PASS " else "FAIL ") .. line)
	table.insert(results, ok)
end

local function judged(name: string, samples: { Sample }, lines: { Line })
	local res = Handover.judge(samples, lines)
	local ok = Handover.ok(res)
	report(ok, name)
	for _, r in res do
		print("  " .. (if #r.moves == 0 then "info " else "evidence ") .. Handover.text(r))
	end
end

-- one world, joined at song time at (Checks.new's first frame: the session's start)
local function world(at: number, ...: string)
	local h = Checks.new({ track = TRACK }, at, ...)
	local map = h.schedule.map
	local function after(t: number, n: number): number
		return assert(BeatMap.timeAt(map, (BeatMap.beatAt(map, t) :: number) + n), "a beat on the map")
	end
	-- frames from..to, after a seek to from unless it continues the session's first frame
	local function play(from: number, to: number, seek: boolean): { Sample }
		local w = h.world
		local out: { Sample } = {}
		if seek then
			w.seek(from - FRAME_DT)
		end
		local t = from
		while t < to do
			w.frame(t, FRAME_DT)
			local f = Read.frame(h.census, w, t)
			local level: { number }, dir: { [number]: { number } } = {}, {}
			for k, on in f.lit[Read.Family.Heads] do
				level[k] = if on then f.opacity[k] or 0 else 0
				dir[k] = f.heading[k]
			end
			table.insert(out, { t = t, pattern = f.pattern, stage = f.stage, level = level, dir = dir })
			t += FRAME_DT
		end
		return out
	end
	return h, after, play
end

local h, after, play = world(0, ...)
local tight = Rules.AimToleranceDeg
local limits = SeoulManifest.build(h.world.plan, h.kit).fixtures[1].limits
assert(limits ~= nil, "the heads' limits")
local wave = Handover.rate(limits) * FRAME_DT
local bar = h.kit.ClubLife.BarBeats
local function startOf(pattern: string): number
	for _, r in h.schedule.runs do
		if r.pattern == pattern then
			return r.startT
		end
	end
	error("the track plays no " .. pattern)
end

-- a fresh join at the track's start, through RUNWAY's first line
local first = h.schedule.runs[1].startT
local fresh = play(0, after(first, WINDOW_BEATS), false)
judged("a fresh join into RUNWAY: lit heads hold from each line", fresh, linesOf(fresh, true, after, tight, wave))

-- the later lines, each window from a seek LEAD_BEATS beats before its line
local carousel = startOf("carousel")
local windows: { { number } } = {
	{ carousel, after(carousel, CAROUSEL_LAP_BARS * bar + WINDOW_BEATS) },
	{ startOf("kick_wave"), 0 },
	{ startOf(P.Canopy), 0 },
	{ startOf(P.Riser), 0 },
	{ startOf(P.Burst) - FRAME_DT, after(startOf(P.Burst), bar) },
}
local carouselSamples: { Sample } = {}
for i, win in windows do
	local line = win[1]
	local to = if win[2] > 0 then win[2] else after(line, WINDOW_BEATS)
	local samples = play(after(line, -LEAD_BEATS), to, true)
	local lines = linesOf(samples, false, after, tight, wave)
	judged(string.format("window %d at %.3f s: lit heads hold from each line", i, line), samples, lines)
	if i == 1 then
		carouselSamples = samples
	end
end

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
report(
	darkFrames > 0,
	string.format(
		"RUNWAY to CAROUSEL at %.3f s: the move to ONE RING is made dark after the line (%d frames with a dark head)",
		carousel,
		darkFrames
	)
)

-- the controls on CAROUSEL's first lap's lit sweep (its last beat, landing on the lap's line)
local lap = after(carousel, CAROUSEL_LAP_BARS * bar)
local sweep: { Line } = { { t = after(lap, -1), toT = lap, tolDeg = tight, name = "CAROUSEL's ring sweep" } }
local seen = Handover.litTurn(carouselSamples, sweep[1].t, sweep[1].toT)
report(
	not Handover.ok(Handover.judge(carouselSamples, sweep)),
	string.format(
		"control, CAROUSEL's lit ring sweep turns the heads past the still tolerance (largest %.2f degrees a frame)",
		seen
	)
)
sweep[1].tolDeg = wave
report(
	Handover.ok(Handover.judge(carouselSamples, sweep)),
	string.format("control, CAROUSEL's lit ring sweep stays within the heads' caps (%.2f degrees a frame)", wave)
)

-- a mid-track entry: a second session joined ENTRY_BARS bars before CAROUSEL's line
local h2, after2, play2 = world(after(carousel, -ENTRY_BARS * bar), ...)
local entryAt = after(carousel, -ENTRY_BARS * bar)
local entry = play2(entryAt + FRAME_DT, after2(carousel, WINDOW_BEATS), false)
local _ = h2
judged(
	"a mid-track entry inside RUNWAY: lit heads hold from the session's start",
	entry,
	linesOf(entry, true, after2, tight, wave)
)

Checks.finish("coord_harness_stadium_handover", results)
