--!strict
-- The stadium coordination harness's checks (brief 85 round 2; not a suite): the coord_harness_stadium_* suites' windows
-- and judgements, each played on CoordHarnessStadiumWorld at 60 frames a second, read on what a player sees
-- (CoordHarnessStadiumRead) and judged against the accepted spec (CoordOracle over CoordOracleRig.hanmadang).
-- The spec's tick of a frame: floor((the song's beat at the frame's time - the run's start beat) * TICKS_PER_BEAT), the
-- run's own clock (BeatMap.beatAt over the track's beat map); a frame is judged only from the run's startT, so the
-- pattern before it never counts.
-- The laser census: a lit beam is one Beam instance Enabled under a laser model's Lens; a laser's lit beams are compared to
-- the spec's beams for that laser id (the model's name), so a figure on shared lasers that isn't drawn shows as missing
-- lasers, not only a short count.
--   CoordHarnessStadiumChecks.new(opts, at, ...) -> H: the world (opts, the suite's `...`), one frame at song time at, then
--     the schedule and the census. H: { world, schedule, census, kit }
--   CoordHarnessStadiumChecks.run(h, pattern) -> Run: the first run of a spec pattern (CoordOracle.Pattern), matched on
--     the runtime's name with its underscores taken out (kick_wave is the spec's kickwave)
--   CoordHarnessStadiumChecks.cycleEnd(h, run) -> number: the song time of the end of the run's first spec cycle
--     (CoordOracle.cycle), within the run
--   CoordHarnessStadiumChecks.timeAt(h, run, tick) -> number: the song time of a spec tick of the run
--   CoordHarnessStadiumChecks.walk(h, run, fromT, toT, reduced, each): seeks to fromT, then one frame each FRAME_DT while
--     t < toT, calling each(frame, want, tick) with the spec's State at the frame's tick (run's variant)
--   Checks, each -> Check { name, ok, detail }:
--     figures(h, run, fromT, toT, reduced, name)  every frame: the rig names the run's pattern and each laser lights the
--                                                  spec's beams (no more, no fewer). Reduced, a frame within
--                                                  Kit.ShowCoord.Grid.ReduceFadeBeats of the run's start may instead show
--                                                  the fade ramp (the director's ruling (a)): the spec's lasers whose level
--                                                  times sinceStart / ReduceFadeBeats (CoordResolve's fade) the renderer
--                                                  shows (FixturePose.level at Kit.Detail.BEAM_FADE_STEPS, RigStadiumSetup's
--                                                  laser steps, above 0); from ReduceFadeBeats on, the spec's beams only
--     heads(h, run, fromT, toT, name)             on every frame where the spec lights every head: the lit heads are the
--                                                  spec's, every ring head lit
--     capped(h, fromT, toT, name)                 a stretch with no pattern: no frame names a pattern and the ring heads
--                                                  lit reach the cap (floor of the ring heads times Kit's HeadLitShare) and
--                                                  never pass it
--     calm(h, run, fromT, toT, flashing, name)    flashing false: zero strobe on-edges and zero white on every family;
--                                                  flashing true (the reader's calibration): at least one of each, and
--                                                  white on lasers, heads, strobes and LED
--     still(h, run, fromT, toT, ring, name)       the lasers on rings (ring true) or off them: each lit beam's aim in its
--                                                  lens's frame within Rules.AimToleranceDeg of its first lit aim in the
--                                                  window; judged beam-frames must be above 0 where the spec lights them
--   CoordHarnessStadiumChecks.report(check) -> boolean prints the check's PASS or FAIL line
--   CoordHarnessStadiumChecks.finish(suite, results) prints the totals and errors when a check failed
local BeatMap = require("../../client/Show/BeatMap")
local FixturePose = require("../../client/FixturePose")
local Carousel = require("../../client/Show/Coord/Patterns/Carousel")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local KickWave = require("../../client/Show/Coord/Patterns/KickWave")
local Rules = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules")
local CoordHarnessStadiumRead = require("./CoordHarnessStadiumRead")
local CoordHarnessStadiumSchedule = require("./CoordHarnessStadiumSchedule")
local CoordHarnessStadiumWorld = require("./CoordHarnessStadiumWorld")
local CoordOracle = require("./CoordOracle")
local CoordOracleRig = require("./CoordOracleRig")

type Run = CoordHarnessStadiumSchedule.Run
type Frame = CoordHarnessStadiumRead.Frame
type State = CoordOracle.State

export type H = {
	world: CoordHarnessStadiumWorld.World,
	schedule: CoordHarnessStadiumSchedule.Schedule,
	census: CoordHarnessStadiumRead.Census,
	kit: any,
}
export type Check = { name: string, ok: boolean, detail: string }

local LAYER = CoordNames.Layer
local FAM = CoordHarnessStadiumRead.Family
local Read = CoordHarnessStadiumRead
local RIG = CoordOracleRig.hanmadang
local TPB = CoordOracle.TICKS_PER_BEAT
-- the harness's frame: 60 frames a second, the ECLIPSE harness's (RaveMock's DT)
local FRAME_DT = 1 / 60
-- the spec's variant modes (CoordOracle.state's header: CAROUSEL 0 ROUND, 1 MIRROR, 2 OPPOSITES; KICK WAVE 0 OUT,
-- 1 BOUNCE, 2 SIDES)
local MODE: { [string]: number } = {
	[Carousel.Variant.Round] = 0,
	[Carousel.Variant.Mirror] = 1,
	[Carousel.Variant.Opposites] = 2,
	[KickWave.Variant.Out] = 0,
	[KickWave.Variant.Bounce] = 1,
	[KickWave.Variant.Sides] = 2,
}
local UNDERSCORE = "_"

local CoordHarnessStadiumChecks = {}
CoordHarnessStadiumChecks.FRAME_DT = FRAME_DT

function CoordHarnessStadiumChecks.new(opts: CoordHarnessStadiumWorld.Opts, at: number, ...: string): H
	local world = CoordHarnessStadiumWorld.new(opts, ...)
	world.frame(at, FRAME_DT)
	return {
		world = world,
		schedule = CoordHarnessStadiumSchedule.of(world),
		census = Read.census(world),
		kit = world.kit,
	}
end

local function specName(runtime: string): string
	return (string.gsub(runtime, UNDERSCORE, ""))
end

function CoordHarnessStadiumChecks.run(h: H, pattern: string): Run
	for _, run in h.schedule.runs do
		if specName(run.pattern) == pattern then
			return run
		end
	end
	error("CoordHarnessStadiumChecks: the track plays no " .. pattern)
end

function CoordHarnessStadiumChecks.timeAt(h: H, run: Run, tick: number): number
	return h.schedule.timeAt(run.startBeat + tick / TPB)
end

function CoordHarnessStadiumChecks.cycleEnd(h: H, run: Run): number
	local ticks = CoordOracle.cycle(specName(run.pattern), RIG)
	return math.min(CoordHarnessStadiumChecks.timeAt(h, run, ticks), run.endT)
end

local function variantOf(run: Run): CoordOracle.Variant?
	local mode = if run.variant ~= nil then MODE[run.variant] else nil
	return if mode ~= nil then { mode = mode, reverse = run.reversed } else nil
end

function CoordHarnessStadiumChecks.walk(
	h: H,
	run: Run,
	fromT: number,
	toT: number,
	reduced: boolean,
	each: (f: Frame, want: State, tick: number) -> ()
)
	local w = h.world
	local pattern, variant = specName(run.pattern), variantOf(run)
	local t = math.max(fromT, run.startT)
	w.seek(t - FRAME_DT)
	while t < toT do
		w.frame(t, FRAME_DT)
		local f = Read.frame(h.census, w, t)
		local tick = math.floor(((BeatMap.beatAt(h.schedule.map, t) :: number) - run.startBeat) * TPB)
		each(f, CoordOracle.state(RIG, pattern, math.max(tick, 0), reduced, variant), tick)
		t += FRAME_DT
	end
end

-- each laser's lit beams, and their sum
local function litLasers(census: CoordHarnessStadiumRead.Census, f: Frame): ({ [string]: number }, number)
	local out: { [string]: number } = {}
	local n = 0
	for i, on in f.lit[FAM.Lasers] do
		if on then
			local id = census.lasers[i].laser
			out[id] = (out[id] or 0) + 1
			n += 1
		end
	end
	return out, n
end

local function wantLasers(want: State): ({ [string]: number }, number)
	local out: { [string]: number } = {}
	local n = 0
	local lit: { [string]: CoordOracle.Light } = want[LAYER.Lasers] or {}
	for id, l in lit do
		out[id] = l.beams
		n += l.beams
	end
	return out, n
end

-- the spec's lasers the renderer shows on the REDUCE MOTION fade ramp at share of the fade (the header): each whose level
-- times share is above the renderer's lowest step
local function rampLasers(want: State, share: number, steps: number): { [string]: number }
	local out: { [string]: number } = {}
	local lit: { [string]: CoordOracle.Light } = want[LAYER.Lasers] or {}
	for id, l in lit do
		if FixturePose.level(l.level * share, steps) > 0 then
			out[id] = l.beams
		end
	end
	return out
end

-- the lasers whose lit beams differ from the spec's
local function differ(a: { [string]: number }, b: { [string]: number }): number
	local n = 0
	for id, k in a do
		n += if b[id] ~= k then 1 else 0
	end
	for id in b do
		n += if a[id] == nil then 1 else 0
	end
	return n
end

local function size(t: { [string]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function window(fromT: number, toT: number): string
	return string.format("%.2f-%.2f s", fromT, toT)
end

function CoordHarnessStadiumChecks.figures(
	h: H,
	run: Run,
	fromT: number,
	toT: number,
	reduced: boolean,
	name: string
): Check
	local frames, bad, attr, ramp = 0, 0, 0, 0
	local peak, peakWant, firstBad = 0, 0, nil :: number?
	local seen, seenWant = {} :: { [string]: boolean }, {} :: { [string]: boolean }
	local fade, steps = h.kit.ShowCoord.Grid.ReduceFadeBeats, h.kit.Detail.BEAM_FADE_STEPS
	-- whether the frame shows the fade ramp at its share (the header): reduced, inside the fade, the ramp's lasers
	local function onRamp(f: Frame, want: State, lit: { [string]: number }, n: number): boolean
		local since = (BeatMap.beatAt(h.schedule.map, f.t) :: number) - run.startBeat
		if not reduced or since >= fade then
			return false
		end
		local ramped = rampLasers(want, math.clamp(since / fade, 0, 1), steps)
		local m = 0
		for _, k in ramped do
			m += k
		end
		return n == m and differ(lit, ramped) == 0
	end
	CoordHarnessStadiumChecks.walk(h, run, fromT, toT, reduced, function(f: Frame, want: State)
		frames += 1
		local lit, n = litLasers(h.census, f)
		local spec, m = wantLasers(want)
		for id in lit do
			seen[id] = true
		end
		for id in spec do
			seenWant[id] = true
		end
		peak, peakWant = math.max(peak, n), math.max(peakWant, m)
		local named = f.pattern == run.pattern
		attr += if named then 0 else 1
		if named and (n ~= m or differ(lit, spec) > 0) and onRamp(f, want, lit, n) then
			ramp += 1
		elseif not named or n ~= m or differ(lit, spec) > 0 then
			bad += 1
			firstBad = firstBad or f.t
		end
	end)
	return {
		name = name,
		ok = frames > 0 and bad == 0,
		detail = string.format(
			"%s %s: %d of %d frames off the spec (%d not naming the pattern), first %s; %d on the fade ramp; lit beams peak %d (spec %d); lasers lit %d (spec %d)",
			run.pattern,
			window(fromT, toT),
			bad,
			frames,
			attr,
			if firstBad ~= nil then string.format("%.3f s", firstBad) else "none",
			ramp,
			peak,
			peakWant,
			size(seen),
			size(seenWant)
		),
	}
end

function CoordHarnessStadiumChecks.heads(h: H, run: Run, fromT: number, toT: number, name: string): Check
	local heads = h.census.heads
	local rings = 0
	for _, head in heads do
		rings += if head.ring then 1 else 0
	end
	local judged, bad, fewest, fewestRing = 0, 0, #heads, rings
	CoordHarnessStadiumChecks.walk(h, run, fromT, toT, false, function(f: Frame, want: State)
		local spec = want[LAYER.Heads] or {}
		if size(spec) < #heads then
			return
		end
		judged += 1
		local lit, ringLit, off = 0, 0, 0
		for i, on in f.lit[FAM.Heads] do
			if on then
				lit += 1
				ringLit += if heads[i].ring then 1 else 0
			end
			off += if on ~= (spec[heads[i].fixture] ~= nil) then 1 else 0
		end
		fewest, fewestRing = math.min(fewest, lit), math.min(fewestRing, ringLit)
		bad += if off > 0 then 1 else 0
	end)
	return {
		name = name,
		ok = judged > 0 and bad == 0,
		detail = string.format(
			"%s %s: %d of %d frames with every head in the spec off it; fewest lit %d of %d heads, %d of %d ring heads",
			run.pattern,
			window(fromT, toT),
			bad,
			judged,
			fewest,
			#heads,
			fewestRing,
			rings
		),
	}
end

function CoordHarnessStadiumChecks.capped(h: H, fromT: number, toT: number, name: string): Check
	local w = h.world
	local share = h.kit.ShowVenues[w.venueId].Beams.HeadLitShare
	local rings = 0
	for _, head in h.census.heads do
		rings += if head.ring then 1 else 0
	end
	local cap = math.floor(rings * share)
	local frames, named, over, peak, atCap = 0, 0, 0, 0, 0
	local t = fromT
	w.seek(t - FRAME_DT)
	while t < toT do
		w.frame(t, FRAME_DT)
		local f = Read.frame(h.census, w, t)
		frames += 1
		named += if f.pattern ~= nil then 1 else 0
		local n = 0
		for i, on in f.lit[FAM.Heads] do
			n += if on and h.census.heads[i].ring then 1 else 0
		end
		peak = math.max(peak, n)
		over += if n > cap then 1 else 0
		atCap += if n == cap then 1 else 0
		t += FRAME_DT
	end
	return {
		name = name,
		ok = frames > 0 and named == 0 and over == 0 and peak == cap,
		detail = string.format(
			"%s: %d frames, %d naming a pattern; ring heads lit peak %d, cap %d of %d (HeadLitShare %.3f), %d frames over, %d at the cap",
			window(fromT, toT),
			frames,
			named,
			peak,
			cap,
			rings,
			share,
			over,
			atCap
		),
	}
end

function CoordHarnessStadiumChecks.calm(
	h: H,
	run: Run,
	fromT: number,
	toT: number,
	flashing: boolean,
	name: string
): Check
	local edges, frames = 0, 0
	local white: { [string]: number } = { [FAM.Lasers] = 0, [FAM.Heads] = 0, [FAM.Strobes] = 0, [FAM.Led] = 0 }
	local prev: { boolean } = {}
	CoordHarnessStadiumChecks.walk(h, run, fromT, toT, not flashing, function(f: Frame)
		frames += 1
		for fam, list in f.white do
			white[fam] = math.max(white[fam], Read.count(list))
		end
		for i, on in f.lit[FAM.Strobes] do
			edges += if on and prev[i] ~= true then 1 else 0
			prev[i] = on
		end
	end)
	local any = white[FAM.Lasers] + white[FAM.Heads] + white[FAM.Strobes] + white[FAM.Led]
	local ok = if flashing
		then edges > 0 and white[FAM.Lasers] > 0 and white[FAM.Heads] > 0 and white[FAM.Strobes] > 0 and white[FAM.Led] > 0
		else edges == 0 and any == 0
	return {
		name = name,
		ok = frames > 0 and ok,
		detail = string.format(
			"%s %s, %d frames: strobe on-edges %d; most white at once lasers %d, heads %d, strobes %d, led %d",
			run.pattern,
			window(fromT, toT),
			frames,
			edges,
			white[FAM.Lasers],
			white[FAM.Heads],
			white[FAM.Strobes],
			white[FAM.Led]
		),
	}
end

function CoordHarnessStadiumChecks.still(h: H, run: Run, fromT: number, toT: number, ring: boolean, name: string): Check
	local lasers = h.census.lasers
	local first: { [number]: { number } } = {}
	local judged, moved, specFrames = 0, 0, 0
	local worst, low, high = 0, math.huge, -math.huge
	CoordHarnessStadiumChecks.walk(h, run, fromT, toT, false, function(f: Frame, want: State)
		local spec = want[LAYER.Lasers] or {}
		for i, l in lasers do
			if l.ring == ring then
				specFrames += if spec[l.laser] ~= nil then 1 else 0
				local aim = f.aims[i]
				if f.lit[FAM.Lasers][i] and aim ~= nil then
					local at = f.lensAt[i]
					low, high = math.min(low, at[2]), math.max(high, at[2])
					local ref = first[i]
					if ref == nil then
						first[i] = aim
					else
						judged += 1
						local deg = Rules.angleDeg(ref, aim)
						worst = math.max(worst, deg)
						moved += if deg > Rules.AimToleranceDeg then 1 else 0
					end
				end
			end
		end
	end)
	local seen = specFrames == 0 or judged > 0
	return {
		name = name,
		ok = seen and moved == 0,
		detail = string.format(
			"%s %s, %s lasers: %d beam-frames judged (%d beam-frames on lasers the spec lights); %d turned past %.2f deg, worst %.3f deg; lens height range %.3f studs",
			run.pattern,
			window(fromT, toT),
			if ring then "ring" else "fixed",
			judged,
			specFrames,
			moved,
			Rules.AimToleranceDeg,
			worst,
			if high >= low then high - low else 0
		),
	}
end

function CoordHarnessStadiumChecks.report(check: Check): boolean
	print((if check.ok then "PASS " else "FAIL ") .. check.name .. ": " .. check.detail)
	return check.ok
end

function CoordHarnessStadiumChecks.finish(suite: string, results: { boolean })
	local failed = 0
	for _, ok in results do
		failed += if ok then 0 else 1
	end
	print(string.format("%d passed, %d failed", #results - failed, failed))
	if failed > 0 then
		error(suite .. ": " .. failed .. " checks failed")
	end
end

return table.freeze(CoordHarnessStadiumChecks)
