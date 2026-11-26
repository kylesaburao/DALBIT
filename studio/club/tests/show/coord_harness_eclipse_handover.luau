--!strict
-- The offline flags-on harness's head handovers in ECLIPSE (brief 85 round 2; items 24 and 25: the lasers may cut at a
-- handover, the heads may not): the harness of coord_harness_eclipse.luau (CoordHarnessEclipseWorld) over ECLIPSE's
-- recipe track, read on what a player sees (each head's lens light: its level and its beam's direction in the world),
-- judged by CoordHarnessHandover against the spec's rule (INDEX.md item 6): "A change every head makes together by one
-- rule is a lit sweep timed in beats that lands on the bar line, with no dark time ... Only a change between unrelated
-- looks at a section line is made dark, in the time that move needs." Each check names the failure it catches:
--   - a head lit on two frames turning more than Rules.AimToleranceDeg between them, from a pattern or stage line (or a
--     session's start: a fresh join and a mid-track entry) to WINDOW_BEATS beats after it, before the incoming pattern
--     draws any move of its own. From BURST's second stage the drop moment holds the heads (item 24: the pattern owns
--     them through the hit, CoordVenueHeads.overMoment) and the pools fly out lit, so those lines are judged at the
--     heads' caps (CoordHarnessHandover.rate) instead;
--   - KICK WAVE to CANOPY (its last look COLUMNS to CANOPY's CROWN, whose looks no rule joins from KICK WAVE's SPREAD):
--     the heads go dark for the move after the line (some head dark within WINDOW_BEATS beats);
--   - CANOPY to RISER (CROWN to COLUMNS, CAROUSEL's crown opening: one rule): a lit sweep in CANOPY's last beat that
--     lands on the line: every head lit through it, no frame over the caps, the heads turned, and none turning after;
--   - (control, must fail) the AimToleranceDeg judge over CAROUSEL's own lit crown sweeps (beat 4 of each bar): a reader
--     blind to head motion passes it; (control) the same sweeps judged at the caps pass (the drawn lit move is legal).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse_handover.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes rave.sh's sources and the harness's extra modules (CoordHarnessEclipseWorld.EXTRAS) in as `...`.
-- It prints one line per check with its evidence, then the totals; it exits with an error when a check fails.
local BeatMap = require("../../client/Show/BeatMap")
local CoordOracle = require("./CoordOracle")
local Rules = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules")
local TrackData = require("../../client/Show/TrackData")
local Cases = require("./CoordHarnessEclipseCases")
local Handover = require("./CoordHarnessHandover")
local Read = require("./CoordHarnessEclipseRead")
local World = require("./CoordHarnessEclipseWorld")

type Sample = Handover.Sample
type Line = Handover.Line

local P = CoordOracle.Pattern
-- from a line, the beats judged: past the slowest dark move the caps give (RISER's 68 degrees need 0.55 s), before any
-- pattern's first drawn move (CAROUSEL's crown sweep starts on beat 4)
local WINDOW_BEATS = 2
-- BURST's stages after its hit (Burst.luau's first stage), which the drop moment's heads hold (item 24)
local BURST_HIT_STAGE = 1
-- the stretches played, song seconds: a fresh join at the track's start through CAROUSEL into KICK WAVE; a mid-track
-- entry early in a CAROUSEL bar (fix-ec's EclipseTechnoPulse join, here on the recipe track), its judged beats before
-- the bar's crown sweep; and from inside KICK WAVE through CANOPY, RISER and BURST into CAROUSEL
local FRESH = { 0, 31 }
local ENTRY = { 45.3, 47 }
local LATER = { 70, 118.5 }
-- the line names of the two judged kinds of handover (the rig's pattern names)
local KICK_WAVE, CANOPY, RISER, CAROUSEL = "kick_wave", "canopy", "riser", "carousel"
-- CAROUSEL's crown sweeps, judged inside its first run: from its second bar to its last beat
local CAROUSEL_FROM_BARS = 1

local h = World.new(...)
local Kit = h.Kit
local beatMap = BeatMap.fromAnalysis(TrackData[Cases.TRACK])
assert(beatMap.ok, "the recipe track's beat map")
local beats = beatMap.value
local dt = h.mock.DT
local tight = Rules.AimToleranceDeg
local capRate = Handover.rate(h.manifest.fixtures[1].limits)

local function after(t: number, n: number): number
	return assert(BeatMap.timeAt(beats, (BeatMap.beatAt(beats, t) :: number) + n), "a beat on the map")
end

local function play(span: { number }): { Sample }
	local world = World.world(h, { track = Cases.TRACK, calm = false })
	local census = Read.census(world, Kit)
	local out: { Sample } = {}
	for _, s in Read.run(h, world, math.floor(span[1] / dt), math.ceil(span[2] / dt), census) do
		local dir: { [number]: { number } } = {}
		for k, a in s.headAims do
			dir[k] = { a.X, a.Y, a.Z }
		end
		table.insert(
			out,
			{ t = s.t, pattern = s.attrs.pattern, stage = s.attrs.stage, level = s.headLevels, dir = dir }
		)
	end
	return out
end

-- the session's start and every pattern or stage line in samples, each judged to WINDOW_BEATS beats after it
local function linesOf(samples: { Sample }): { Line }
	local out: { Line } = {}
	local function add(t: number, name: string, tol: number)
		table.insert(out, { t = t, toT = after(t, WINDOW_BEATS), tolDeg = tol, name = name })
	end
	if samples[1].pattern ~= nil then
		add(samples[1].t, "session start", tight)
	end
	local at: { [number]: Sample } = {}
	for _, s in samples do
		at[s.t] = s
	end
	for _, t in Handover.changes(samples) do
		local s = at[t]
		local wave = s.pattern == P.Burst and s.stage > BURST_HIT_STAGE
		add(t, string.format("%s stage %d", tostring(s.pattern), s.stage), if wave then capRate * dt else tight)
	end
	return out
end

local passed, failed = 0, 0
local function tally(ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
	end
end

local function judged(name: string, samples: { Sample }): { Handover.LineResult }
	local results = Handover.judge(samples, linesOf(samples))
	local ok = Handover.ok(results)
	print((if ok then "PASS " else "FAIL ") .. name)
	for _, r in results do
		print("  " .. (if #r.moves == 0 then "info " else "evidence ") .. Handover.text(r))
	end
	tally(ok)
	return results
end

-- the first line from pattern a to pattern b
local function lineOf(samples: { Sample }, a: string, b: string): number
	for i = 2, #samples do
		if samples[i - 1].pattern == a and samples[i].pattern == b then
			return samples[i].t
		end
	end
	error("no " .. a .. " to " .. b .. " line")
end

local fresh, entry, later = play(FRESH), play(ENTRY), play(LATER)
judged("a fresh join, RUNWAY to CAROUSEL to KICK WAVE: lit heads hold from each line", fresh)
judged("a mid-track entry inside CAROUSEL: lit heads hold from the session's start", entry)
judged("KICK WAVE to CANOPY to RISER to BURST to CAROUSEL: lit heads hold from each line", later)

-- KICK WAVE to CANOPY: unrelated looks, the move made dark after the line
local kickLine = lineOf(later, KICK_WAVE, CANOPY)
local darkFrames = 0
for _, s in later do
	if s.t >= kickLine and s.t < after(kickLine, WINDOW_BEATS) then
		for _, l in s.level do
			if l <= 0 then
				darkFrames += 1
				break
			end
		end
	end
end
local darkOk = darkFrames > 0
print(
	string.format(
		"%s KICK WAVE to CANOPY at %.3f s: the move to CROWN is made dark after the line (%d frames with a dark head)",
		if darkOk then "PASS" else "FAIL",
		kickLine,
		darkFrames
	)
)
tally(darkOk)

-- CANOPY to RISER: one rule, a lit sweep in CANOPY's last beat landing on the line
local riserLine = lineOf(later, CANOPY, RISER)
local sweepFrom = after(riserLine, -1)
local unlit, overCap = 0, 0
for i = 2, #later do
	local a, b = later[i - 1], later[i]
	if b.t >= sweepFrom and b.t < riserLine then
		for k, la in a.level do
			if la <= 0 or b.level[k] <= 0 then
				unlit += 1
			end
		end
	end
end
local turned = Handover.litTurn(later, sweepFrom, riserLine)
overCap = if turned > capRate * dt then 1 else 0
local sweepOk = unlit == 0 and overCap == 0 and turned > tight
print(
	string.format(
		"%s CANOPY to RISER at %.3f s: a lit sweep in CANOPY's last beat lands on the line (unlit head frames %d, largest turn %.2f degrees a frame, cap %.2f, still %.2f)",
		if sweepOk then "PASS" else "FAIL",
		riserLine,
		unlit,
		turned,
		capRate * dt,
		tight
	)
)
tally(sweepOk)

-- the controls on CAROUSEL's own crown sweeps
local carouselLine = lineOf(fresh, "runway", CAROUSEL)
local kickStart = lineOf(fresh, CAROUSEL, KICK_WAVE)
local sweeps: { Line } = {
	{
		t = after(carouselLine, CAROUSEL_FROM_BARS * Kit.ClubLife.BarBeats),
		toT = after(kickStart, -1),
		tolDeg = tight,
		name = "CAROUSEL's crown sweeps",
	},
}
local blind = Handover.ok(Handover.judge(fresh, sweeps))
local seen = Handover.litTurn(fresh, sweeps[1].t, sweeps[1].toT)
print(
	string.format(
		"%s control, CAROUSEL's lit crown sweeps turn the heads past the still tolerance (largest %.2f degrees a frame)",
		if blind then "FAIL" else "PASS",
		seen
	)
)
tally(not blind)
sweeps[1].tolDeg = capRate * dt
local legal = Handover.ok(Handover.judge(fresh, sweeps))
print(
	string.format(
		"%s control, CAROUSEL's lit crown sweeps stay within the heads' caps (%.2f degrees a frame)",
		if legal then "PASS" else "FAIL",
		capRate * dt
	)
)
tally(legal)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse_handover: " .. failed .. " checks failed")
end
