--!strict
-- Offline tests for the lasers' firing rule (studio/club/client/Show/Laser/LaserFire.luau, brief 76 items 1, 2, 5 and
-- 20) on Kit's values (Kit.LaserEngine.Engine.Fire, Kit.ClubLife.Show.Flash.MaxRate), at tempos across the tracks'
-- range. Each check names the failure it catches: an intro, calm, rest or between-tracks stretch that flickers; a main
-- section that doesn't fire on its grid; a burst with no off after it; a build whose firing doesn't speed up bar by bar
-- or changes inside a bar; a drop whose bursts come faster than the flash limit on one laser, or slower than the
-- finest beat grid the limit allows. Run from the repo root:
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
-- the tempos checked: a slow and a fast end of the tracks' range and a common one between (a sample, not tuning)
local BPMS = { 90, 128, 174 }
-- samples per beat: fine enough that a burst of the shortest length the rule makes holds several
local SAMPLES = 512
-- slack on a beat or second compared in floating point
local EPS = 1e-9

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
			if LaserFire.record(TUNING, phase, 4, 60 / bpm) ~= nil then
				return false
			end
		end
		return true
	end
	local steady = steadyAt(PHASE.Intro) and steadyAt(PHASE.Calm) and steadyAt(PHASE.Rest) and steadyAt(PHASE.Between)
	check(steady, "intro, calm, rest and between tracks have no firing record")
	check(#edges(nil, 2) == 1, "a stretch with no record stays lit from its first frame (no chop, no flicker)")
end

-- main fires on its grid, every EveryBeats.Main beats (never under the flash gap), with an off after each burst
for _, bpm in BPMS do
	local fire = LaserFire.record(TUNING, PHASE.Main, 4, 60 / bpm)
	check(fire ~= nil, `main at {bpm} bpm has a firing record`)
	if fire ~= nil then
		local every = math.max(TUNING.EveryBeats.Main, 1 / (TUNING.DropBurstRate * 60 / bpm))
		local list = edges(fire, 2)
		check(
			#list == math.floor(2 * BAR_BEATS / every + EPS),
			`main at {bpm} bpm fires once every {every} beats ({#list} bursts in two bars)`
		)
		local _, on = LaserFire.grid(TUNING, fire, 0)
		check(on > 0 and on <= every / 2 + EPS, `main at {bpm} bpm: each burst is on, then off before the next`)
	end
end

-- a build's firing speeds up bar by bar: one gap per bar, From at its first bar and To at its last (each no finer than
-- the flash gap), never slower than the bar before
for _, bpm in BPMS do
	local bars = 4
	local fire = LaserFire.record(TUNING, PHASE.Build, bars, 60 / bpm)
	if fire == nil then
		check(false, `a build at {bpm} bpm has a firing record`)
	else
		local gap = 1 / (TUNING.DropBurstRate * 60 / bpm)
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
			math.abs(first - math.max(TUNING.BuildEveryBeats.From, gap)) < EPS
				and math.abs(last - math.max(TUNING.BuildEveryBeats.To, gap)) < EPS,
			`a build at {bpm} bpm runs from BuildEveryBeats.From to .To ({first} to {last})`
		)
	end
end

-- a drop's bursts: on one laser never faster than the flash limit (1 / MaxRate seconds apart), and on the finest
-- halving of a beat the limit allows (the next halving would break it)
for _, bpm in BPMS do
	local secondsPerBeat = 60 / bpm
	local fire = LaserFire.record(TUNING, PHASE.Drop, 2, secondsPerBeat)
	if fire == nil then
		check(false, `a drop at {bpm} bpm has a firing record`)
	else
		local least = shortest(edges(fire, 2)) * secondsPerBeat
		check(least >= 1 / MAX_RATE - EPS, `a drop at {bpm} bpm fires one laser at most MaxRate a second ({least} s)`)
		local every = LaserFire.grid(TUNING, fire, 0)
		check(
			every / 2 * secondsPerBeat < 1 / MAX_RATE - EPS,
			`a drop at {bpm} bpm bursts on the finest beat grid the flash limit allows ({every} beat)`
		)
	end
end

print(string.format("laser_fire: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("laser_fire: failures")
end
