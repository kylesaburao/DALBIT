--!strict
-- Offline test of the wave strip's time axis and phase meter (DalbitMix/MixStripAxis.luau, MixStripPhase.luau). Each test
-- names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_axis.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The synthetic tracks have flat beat
-- grids at the tempos each test names.
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixStripAxis = require("../MixStripAxis")
local MixStripConfig = require("../MixStripConfig")
local MixStripPhase = require("../MixStripPhase")
local MixWaveRules = require("../MixWaveRules")

local Wave, Cfg = MixConfig.Wave, MixStripConfig.Phase
local Deck = MixNames.Deck
local MINUTE = 60
local BEATS = 600
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-9)
end

-- a track of BEATS beats at bpm, its first beat number 1 at second `offset`, a phrase line at beat 1
local function track(bpm: number, offset: number): MixBeat.Track
	local beats: { number } = {}
	for i = 1, BEATS do
		beats[i] = offset + (i - 1) * MINUTE / bpm
	end
	return MixBeat.track({ beats = beats, firstBeat = 1, phrases = { 1 } })
end

-- the share of the lane a song time sits at on a deck playing at speed
local function xOf(time: number, pos: number, speed: number): number
	return MixStripAxis.laneShare(time, pos, speed)
end

-- the shares of the lane the track's beats take inside the window
local function lines(t: MixBeat.Track, pos: number, speed: number): { number }
	local from, to = MixStripAxis.window(pos, speed)
	local out: { number } = {}
	for _, time in t.beats do
		if time >= from and time <= to then
			table.insert(out, xOf(time, pos, speed))
		end
	end
	return out
end

local function nearestGap(x: number, others: { number }): number
	local best = math.huge
	for _, other in others do
		best = math.min(best, math.abs(other - x))
	end
	return best
end

test("axis: the playhead sits PlayheadShare in and the window spans WindowSeconds of played time", function()
	local pos, speed = 100, 1.03
	local from, to = MixStripAxis.window(pos, speed)
	expect(near(to - from, Wave.WindowSeconds * speed), "the window is not WindowSeconds x speed song seconds")
	expect(near(xOf(pos, pos, speed), Wave.PlayheadShare), "the playing position is not at the playhead")
	expect(near(xOf(from, pos, speed), 0) and near(xOf(to, pos, speed), 1), "the window's ends are not the lane's ends")
end)

test("axis: the scrolling strip's offset and size put a song time where laneShare does", function()
	local duration, pos, speed, time = 200, 80, 1.04, 91
	local share = MixStripAxis.stripOffset(pos, speed) + (time / duration) * MixStripAxis.stripSize(duration, speed)
	expect(near(share, xOf(time, pos, speed), 1e-9), "the strip's placement and the lane's share disagree")
end)

test(
	"axis: synced decks of different native tempos keep their beat lines on one x (a song-seconds axis would drift them apart)",
	function()
		local a, b = track(122, 0.1), track(120, 0.37)
		local speedA, speedB = MixStripAxis.speed(1), MixStripAxis.speed(122 / 120)
		-- both on a beat at the same instant: each deck's position is on one of its beats
		local posA, posB = a.beats[200], b.beats[300]
		local la, lb = lines(a, posA, speedA), lines(b, posB, speedB)
		expect(#la > 20 and #lb > 20, "the window holds too few beats to compare")
		for _, x in lb do
			expect(nearestGap(x, la) < 1e-6, "a B beat line is not on an A beat line at phase 0 with a tempo offset")
		end
	end
)

test("axis: the pool holds the widest window (a speed at the top of the tempo range and a nudge)", function()
	local fastest = 1 + MixConfig.Tempo.Range + MixConfig.Nudge.Bend
	local from, to = MixStripAxis.window(100, fastest)
	for _, hop in { 0.25, 0.125 } do
		local lo, hi = MixStripAxis.binRange(from, to, hop)
		expect(hi - lo + 1 <= MixStripAxis.poolBins(hop), `a bar would share a pool slot at a {hop} s hop`)
	end
end)

test(
	"axis: a line is a phrase line every 32 beats from the grid, a bar line every 4 and a beat line between",
	function()
		local t = track(120, 0)
		local K = MixStripAxis.Kind
		expect(MixStripAxis.lineKind(t, t.beats[1]) == K.Phrase, "the first beat is not a phrase line")
		expect(MixStripAxis.lineKind(t, t.beats[33]) == K.Phrase, "beat 33 is not a phrase line")
		expect(MixStripAxis.lineKind(t, t.beats[5]) == K.Bar, "beat 5 is not a bar line")
		expect(MixStripAxis.lineKind(t, t.beats[6]) == K.Beat, "beat 6 is not a plain beat")
		expect(MixStripAxis.lineKind(t, t.beats[17]) == K.Bar, "beat 17 (16 beats on) is not a bar line")
	end
)

-- A at phase `pa`, B at phase `pb` of their beats, on tracks of the given tempos; the sides the meter reads
local function sides(bpmA: number, pa: number, bpmB: number, pb: number): (MixWaveRules.Side, MixWaveRules.Side)
	local ta, tb = track(bpmA, 0), track(bpmB, 0)
	local a = { track = ta, pos = ta.beats[100] + pa * MINUTE / bpmA, bpm = bpmA }
	local b = { track = tb, pos = tb.beats[100] + pb * MINUTE / bpmB, bpm = bpmB }
	return a, b
end

-- the x of deck B's nearest beat line to the playhead minus deck A's, in lane shares: positive when B's lands later
local function lineGap(a: MixWaveRules.Side, b: MixWaveRules.Side): number
	local function nearest(s: MixWaveRules.Side): number
		local best = math.huge
		for _, x in lines(s.track, s.pos, MixStripAxis.speed(1)) do
			if math.abs(x - Wave.PlayheadShare) < math.abs(best - Wave.PlayheadShare) then
				best = x
			end
		end
		return best
	end
	return nearest(b) - nearest(a)
end

test("phase: deck A ahead lights the cells toward A, names A and agrees with where the lines are drawn", function()
	local a, b = sides(122, 0.1, 122, 0)
	local phase = MixStripPhase.read(a, b)
	expect(phase.lead == Deck.A, "deck A, whose beat landed first, is not the lead: " .. tostring(phase.lead))
	expect(phase.cells == 4, "a tenth of a beat is not 4 cells: " .. phase.cells)
	expect(phase.text == "A +49 MS", "readout " .. phase.text)
	expect(lineGap(a, b) > 0, "B's lines are not later than A's when A leads")
	expect(MixStripPhase.cellInk(phase, 11) == MixStripPhase.Ink.Lit, "the centre cell is not lit")
	expect(
		MixStripPhase.cellInk(phase, 7) == MixStripPhase.Ink.Lit and MixStripPhase.cellInk(phase, 6) == "Off",
		"run wrong"
	)
	expect(MixStripPhase.cellInk(phase, 12) == "Off", "a cell toward the trailing deck is lit")
end)

test("phase: deck B ahead is the mirror: cells toward B, B named, B's lines earlier", function()
	local a, b = sides(122, 0, 122, 0.17)
	local phase = MixStripPhase.read(a, b)
	expect(phase.lead == Deck.B and phase.cells == 7, "B ahead by 0.17 beat is not B and 7 cells")
	expect(string.sub(phase.text, 1, 3) == "B +", "readout " .. phase.text)
	expect(lineGap(a, b) < 0, "B's lines are not earlier than A's when B leads")
	expect(MixStripPhase.cellInk(phase, 18) == "Lit" and MixStripPhase.cellInk(phase, 19) == "Off", "run wrong")
end)

test("phase: the sign holds across a half-tempo pairing (the judge's multiplier branch)", function()
	local a, b = sides(122, 0.1, 61, 0)
	local phase = MixStripPhase.read(a, b)
	expect(phase.lead == Deck.A and phase.cells == 4, "half tempo B: A is not the lead by 4 cells")
	local c, d = sides(61, 0, 122, 0.1)
	local reverse = MixStripPhase.read(c, d)
	expect(reverse.lead == Deck.B and reverse.cells == 4, "half tempo A: B is not the lead by 4 cells")
end)

test("phase: a lead past the meter keeps the run full, flags the open end and keeps the true readout", function()
	local a, b = sides(122, 0.4, 122, 0)
	local phase = MixStripPhase.read(a, b)
	expect(phase.pegged and phase.cells == Cfg.PerSide, "a 0.4 beat lead is not a full pegged run")
	expect(string.find(phase.text, "197", 1, true) ~= nil, "the readout rounds to the meter: " .. phase.text)
end)

test("phase: in phase lights the centre cell alone and reads 0 MS with no deck named", function()
	local a, b = sides(122, 0.25, 122, 0.25)
	local phase = MixStripPhase.read(a, b)
	expect(
		phase.lead == nil and phase.cells == 0 and not phase.pegged and phase.text == "0 MS",
		"in phase: " .. phase.text
	)
	for index = 1, Cfg.Cells do
		local lit = MixStripPhase.cellInk(phase, index) == MixStripPhase.Ink.Lit
		expect(lit == (index == Cfg.PerSide + 1), "a cell other than the centre is lit in phase")
	end
end)

test("phase: a deck with no phase rests the meter: cells off, the centre cell at rest, the readout --", function()
	local a, b = sides(122, 0.1, 122, 0)
	for _, phase in { MixStripPhase.read(nil, b), MixStripPhase.read(a, nil), MixStripPhase.rest() } do
		expect(phase.rest and phase.text == "--" and phase.lead == nil, "the meter does not rest")
		for index = 1, Cfg.Cells do
			local want = if index == Cfg.PerSide + 1 then MixStripPhase.Ink.Centre else MixStripPhase.Ink.Off
			expect(MixStripPhase.cellInk(phase, index) == want, "a resting cell is inked wrong")
		end
	end
end)

if #failed > 0 then
	error(`{#failed} failed: {table.concat(failed, "; ")}`)
end
print(`{passed} passed`)
