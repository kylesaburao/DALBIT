--!strict
-- Offline tests for the lasers' firing rule (studio/club/client/Show/Laser/LaserFire.luau, brief 76 items 1, 2, 5, 20, 24
-- and 25) on Kit's values (Kit.LaserEngine.Engine.Fire, Kit.ClubLife.Show.Flash.MaxRate), at tempos across the tracks'
-- range. Each check names the failure it catches: an intro, calm, rest or between-tracks stretch that flickers; a main
-- section that doesn't fire on its grid; a burst with no off after it; a burst that fills other than OnShare of its gap;
-- a burst under its hold (HoldFrames, PeakHoldFrames in a drop's first bar); a build whose firing doesn't speed up bar
-- by bar or changes inside a bar; a stretch whose bursts come faster than the flash limit on one laser; a drop that
-- bursts on a coarser grid than the hold and the flash limit allow, or whose first bar is slower than the rest or
-- reaches under 90% of the rate its hold allows; floors that disagree with the record's own hold. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_fire.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserFire = require("../../client/Show/Laser/LaserFire")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

local PHASE = LaserNames.Phase
local TUNING: LaserFire.Tuning = Kit.LaserEngine.Engine.Fire
local MAX_RATE: number = Kit.ClubLife.Show.Flash.MaxRate
local BAR_BEATS: number = Kit.LaserEngine.Sections.BarBeats
-- the tempos checked: a slow and a fast end of the tracks' range, a common one between (samples, not tuning), the club's
-- range ends and every published club tempo
local BPMS: { number } = { 90, 128, 140, 174, Kit.ClubLife.B2B.TempoRange[1], Kit.ClubLife.B2B.TempoRange[2] }
for _, bpm in Kit.ClubLife.Tempo do
	table.insert(BPMS, bpm)
end
table.sort(BPMS)
-- samples per beat: fine enough that a burst of the shortest length the rule makes holds several
local SAMPLES = 512
-- slack on a beat or second compared in floating point
local EPS = 1e-9
-- a burst measured by sampling is within one sample of its true length
local SLACK = 1 / SAMPLES + EPS
-- the share of the rate its peak hold allows that a drop's first bar must reach (item 25: "about 12 a second")
local PEAK_REACH = 0.9

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local function frameAt(bar: number, beat: number): LaserField.Frame
	return {
		bar = bar + beat / BAR_BEATS,
		length = 1,
		beat = beat,
		barBeats = BAR_BEATS,
		turnBars = 1,
		chaseStep = 1,
		meet = { x = 0, y = 0, z = 0 },
		energy = 1,
		hold = 0,
		holdBeats = 1,
		shift = 0,
	}
end

-- the on-edges' beats (from the track's first bar) over bars bars of a record, sampled finely
local function edges(fire: LaserFire.Fire?, bars: number): { number }
	local out: { number } = {}
	local was = false
	for bar = 0, bars - 1 do
		for s = 0, BAR_BEATS * SAMPLES - 1 do
			local beat = s / SAMPLES
			local on = LaserFire.isOn(TUNING, fire, frameAt(bar, beat))
			if on and not was then
				table.insert(out, bar * BAR_BEATS + beat)
			end
			was = on
		end
	end
	return out
end

type Burst = { bar: number, on: number }
-- each burst a record makes over bars bars, its bar and its length in beats, sampled finely; a burst the bar line cuts is
-- left out (the next bar's downbeat burst follows it)
local function bursts(fire: LaserFire.Fire, bars: number): { Burst }
	local out: { Burst } = {}
	for bar = 0, bars - 1 do
		local open: Burst? = nil
		for s = 0, BAR_BEATS * SAMPLES - 1 do
			local on = LaserFire.isOn(TUNING, fire, frameAt(bar, s / SAMPLES))
			if on and open == nil then
				local burst: Burst = { bar = bar, on = 1 / SAMPLES }
				table.insert(out, burst)
				open = burst
			elseif on and open ~= nil then
				open.on += 1 / SAMPLES
			elseif not on then
				open = nil
			end
		end
		if open ~= nil then
			table.remove(out)
		end
	end
	return out
end

-- the gap snapped to the bar: its bar over the whole number of gaps the bar holds, at least as long
local function onBar(every: number): number
	return BAR_BEATS / math.max(1, math.floor(BAR_BEATS / every + EPS))
end

-- a hold of frames frames in seconds, and the least gap that holds it (its share, never under the flash gap)
local function holdSeconds(frames: number): number
	return frames / TUNING.FramesPerSecond
end
local function leastGap(frames: number): number
	return math.max(holdSeconds(frames) / TUNING.OnShare, 1 / MAX_RATE)
end

-- the shortest gap between two on-edges, in beats (math.huge with fewer than two)
local function shortest(list: { number }): number
	local least = math.huge
	for k = 2, #list do
		least = math.min(least, list[k] - list[k - 1])
	end
	return least
end

-- intro, calm, rest and between tracks are steady: no record, and with none every frame is on
do
	local function steadyAt(phase: LaserNames.Phase): boolean
		for _, bpm in BPMS do
			if LaserFire.record(TUNING, phase, 4, 60 / bpm, false, BAR_BEATS) ~= nil then
				return false
			end
		end
		return true
	end
	local steady = steadyAt(PHASE.Intro) and steadyAt(PHASE.Calm) and steadyAt(PHASE.Rest) and steadyAt(PHASE.Between)
	check(steady, "intro, calm, rest and between tracks have no firing record")
	check(#edges(nil, 2) == 1, "a stretch with no record stays lit from its first frame (no chop, no flicker)")
	check(
		LaserFire.record(TUNING, PHASE.Drop, 2, 0, true, BAR_BEATS) == nil,
		"a stretch with no finite beat has no firing record"
	)
end

-- the floors: a hold's seconds in beats, and the gap that holds it, never under the flash gap
for _, bpm in BPMS do
	local spb = 60 / bpm
	local on, gap = LaserFire.floors(TUNING, spb)
	check(
		math.abs(on * spb - holdSeconds(TUNING.HoldFrames)) < EPS
			and gap * spb >= leastGap(TUNING.HoldFrames) - EPS
			and on <= gap * TUNING.OnShare + EPS,
		`the floors at {bpm} bpm are HoldFrames' seconds and the gap that holds them ({on}, {gap} beats)`
	)
	local half = LaserFire.halving(gap)
	check(
		half >= gap - EPS and half / 2 < gap - EPS and (half > 1 or math.log(half, 2) % 1 < EPS),
		`the halving of the gap at {bpm} bpm is the finest halving of a beat at least it ({half} beats)`
	)
end

-- every burst holds, fills OnShare of its gap, and an off follows it; on the grid's own numbers and as sampled. A
-- stretch is a phase, its bars and whether it opens a drop; a drop's first bar holds PeakHoldFrames, every other bar
-- HoldFrames
type Case = { name: string, phase: LaserNames.Phase, bars: number, dropStart: boolean }
local CASES: { Case } = {
	{ name = "main", phase = PHASE.Main, bars = 4, dropStart = false },
	{ name = "build", phase = PHASE.Build, bars = 4, dropStart = false },
	{ name = "an 8-bar build", phase = PHASE.Build, bars = 8, dropStart = false },
	{ name = "a drop's later stretch", phase = PHASE.Drop, bars = 2, dropStart = false },
	{ name = "a drop's opening stretch", phase = PHASE.Drop, bars = 2, dropStart = true },
}
for _, bpm in BPMS do
	local spb = 60 / bpm
	for _, case in CASES do
		local fire = LaserFire.record(TUNING, case.phase, case.bars, spb, case.dropStart, BAR_BEATS)
		if fire == nil then
			check(false, `{case.name} at {bpm} bpm has a firing record`)
			continue
		end
		local gridOk, shareOk, holdOk, rateOk, wholeBar = true, true, true, true, true
		for bar = 0, case.bars - 1 do
			local frames = if case.dropStart and bar == 0 then TUNING.PeakHoldFrames else TUNING.HoldFrames
			local every, on = LaserFire.grid(TUNING, fire, bar)
			gridOk = gridOk and on > 0 and on < every
			shareOk = shareOk and math.abs(on - TUNING.OnShare * every) < EPS
			holdOk = holdOk and on * spb >= holdSeconds(frames) - EPS
			rateOk = rateOk and every * spb >= 1 / MAX_RATE - EPS
			-- the bar line cuts no burst: a whole number of gaps fills the bar
			wholeBar = wholeBar and math.abs(BAR_BEATS / every - math.round(BAR_BEATS / every)) < EPS * 1e3
		end
		local measured = true
		for _, burst in bursts(fire, case.bars) do
			local frames = if case.dropStart and burst.bar == 0 then TUNING.PeakHoldFrames else TUNING.HoldFrames
			local every, on = LaserFire.grid(TUNING, fire, burst.bar)
			local holds = burst.on * spb >= holdSeconds(frames) - SLACK * spb
			measured = measured and holds and math.abs(burst.on - on) <= SLACK and burst.on < every
		end
		check(gridOk, `{case.name} at {bpm} bpm: each burst is on, then off before the next`)
		check(shareOk, `{case.name} at {bpm} bpm: each burst fills OnShare of its gap`)
		check(holdOk, `{case.name} at {bpm} bpm: no burst is under its hold (PeakHoldFrames in a first bar)`)
		check(measured, `{case.name} at {bpm} bpm: every sampled burst is its grid's length, over its hold`)
		check(rateOk, `{case.name} at {bpm} bpm: no gap is under the flash gap`)
		check(wholeBar, `{case.name} at {bpm} bpm: a whole number of bursts fills each bar, so none is cut`)
		local least = shortest(edges(fire, case.bars)) * spb
		check(
			least >= 1 / MAX_RATE - EPS,
			`{case.name} at {bpm} bpm fires one laser at most MaxRate a second ({least} s)`
		)
	end
end

-- main fires on its grid, every EveryBeats.Main beats raised to the least gap
for _, bpm in BPMS do
	local fire = LaserFire.record(TUNING, PHASE.Main, 4, 60 / bpm, false, BAR_BEATS)
	if fire ~= nil then
		local every = onBar(math.max(TUNING.EveryBeats.Main, leastGap(TUNING.HoldFrames) * bpm / 60))
		local list = edges(fire, 2)
		check(
			#list == math.floor(2 * BAR_BEATS / every + EPS),
			`main at {bpm} bpm fires once every {every} beats ({#list} bursts in two bars)`
		)
	end
end

-- a build's firing speeds up bar by bar: one gap per bar, From at its first bar and To at its last (each no finer than
-- the least gap), never slower than the bar before
for _, bpm in BPMS do
	local bars = 4
	local fire = LaserFire.record(TUNING, PHASE.Build, bars, 60 / bpm, false, BAR_BEATS)
	if fire == nil then
		check(false, `a build at {bpm} bpm has a firing record`)
	else
		local gap = leastGap(TUNING.HoldFrames) * bpm / 60
		local ramps, flat = true, true
		local before = math.huge
		for bar = 0, bars - 1 do
			local every = LaserFire.grid(TUNING, fire, bar)
			ramps = ramps and every <= before + EPS
			before = every
			for beat = 0, BAR_BEATS - 1 do
				flat = flat and LaserFire.grid(TUNING, fire, bar + beat / BAR_BEATS) == every
			end
		end
		local first, last = LaserFire.grid(TUNING, fire, 0), LaserFire.grid(TUNING, fire, bars - 1)
		check(ramps, `a build at {bpm} bpm fires no slower in each bar than the bar before`)
		check(flat, `a build at {bpm} bpm keeps one firing gap through each bar (it speeds up per bar)`)
		check(
			math.abs(first - onBar(math.max(TUNING.BuildEveryBeats.From, gap))) < EPS
				and math.abs(last - onBar(math.max(TUNING.BuildEveryBeats.To, gap))) < EPS,
			`a build at {bpm} bpm runs from BuildEveryBeats.From to .To ({first} to {last})`
		)
	end
end

-- a drop's bursts sit on the finest halving of a beat the least gap allows (the next halving would break it); its first
-- bar sits on the finest of the halvings and PeakDivisors' beat divisions the peak hold's least gap allows, never
-- slower than the rest of the drop and never under its hold, and reaches PEAK_REACH of the rate that hold allows
for _, bpm in BPMS do
	local spb = 60 / bpm
	local rest = LaserFire.record(TUNING, PHASE.Drop, 2, spb, false, BAR_BEATS)
	local open = LaserFire.record(TUNING, PHASE.Drop, 2, spb, true, BAR_BEATS)
	if rest == nil or open == nil then
		check(false, `a drop at {bpm} bpm has firing records`)
		continue
	end
	local every = LaserFire.grid(TUNING, rest, 0)
	check(
		every * spb >= leastGap(TUNING.HoldFrames) - EPS and every / 2 * spb < leastGap(TUNING.HoldFrames) - EPS,
		`a drop at {bpm} bpm bursts on the finest beat grid its hold allows ({every} beat)`
	)
	local peak = LaserFire.grid(TUNING, open, 0)
	local later = LaserFire.grid(TUNING, open, 1)
	local least = leastGap(TUNING.PeakHoldFrames)
	local finer = false
	local candidates: { number } = { LaserFire.halving(least / spb) }
	for _, divisor in TUNING.PeakDivisors do
		table.insert(candidates, 1 / divisor)
	end
	for _, length in candidates do
		finer = finer or (length * spb >= least - EPS and length < peak - EPS)
	end
	check(
		peak * spb >= least - EPS and not finer,
		`a drop's first bar at {bpm} bpm bursts on the finest grid its peak hold allows ({peak} beat)`
	)
	check(later == every, `a drop's bars after its first at {bpm} bpm keep the rest's grid`)
	check(
		peak <= every + EPS,
		`a drop's first bar at {bpm} bpm is never slower than the rest ({peak} against {every} beat)`
	)
end

-- a chopped shape that moves its lit place on the chase step shows a burst only in pieces that hold (LaserFire.pieceHolds):
-- at each tempo and each chase step the score gives (Fast at its tempo and over, Slow under it), no lit run of a stepped
-- shape is shorter than its stretch's hold (a drop's first bar's peak hold), and a chase step holds a flash on its own
for _, bpm in BPMS do
	local spb = 60 / bpm
	local steps = Kit.LaserEngine.Score.ChaseStep
	local stepBeats = (if bpm >= steps.FastBpm then steps.Fast else steps.Slow) * BAR_BEATS
	check(
		stepBeats * spb >= holdSeconds(TUNING.HoldFrames) - EPS,
		`at {bpm} bpm a chase step holds a flash ({stepBeats * spb} s)`
	)
	local ok, runs = true, 0
	for _, case in CASES do
		local fire = LaserFire.record(TUNING, case.phase, case.bars, spb, case.dropStart, BAR_BEATS)
		if fire == nil then
			continue
		end
		local run, was = 0, false
		for bar = 0, case.bars - 1 do
			for s = 0, BAR_BEATS * SAMPLES - 1 do
				local frame = frameAt(bar, s / SAMPLES)
				local lit = LaserFire.isOn(TUNING, fire, frame) and LaserFire.pieceHolds(TUNING, fire, frame, stepBeats)
				if lit then
					run += 1 / SAMPLES
				elseif was then
					local peak = fire.peakHoldBeats
					local need = if peak ~= nil and bar == 0 then peak else fire.holdBeats
					ok = ok and run >= need - SLACK
					runs += 1
					run = 0
				end
				was = lit
			end
		end
	end
	check(ok, `at {bpm} bpm no lit piece of a stepped shape is under its hold ({runs} pieces)`)
end

-- at the techno tempos the first bar runs faster than the rest and reaches about the rate its hold allows (item 25)
do
	local spb = 60 / 128
	local rest = LaserFire.record(TUNING, PHASE.Drop, 2, spb, false, BAR_BEATS)
	local open = LaserFire.record(TUNING, PHASE.Drop, 2, spb, true, BAR_BEATS)
	if rest ~= nil and open ~= nil then
		local peak, every = LaserFire.grid(TUNING, open, 0), LaserFire.grid(TUNING, rest, 0)
		check(peak < every, `at 128 bpm a drop's first bar bursts faster than the rest ({peak} against {every} beat)`)
		check(
			1 / (peak * spb) >= PEAK_REACH / leastGap(TUNING.PeakHoldFrames),
			`at 128 bpm a drop's first bar reaches {PEAK_REACH} of the rate its hold allows ({1 / (peak * spb)} a second)`
		)
	end
end

print(string.format("laser_fire: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("laser_fire: failures")
end
