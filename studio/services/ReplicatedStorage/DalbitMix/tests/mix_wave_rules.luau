--!strict
-- Offline test of the waveform arithmetic (DalbitMix/MixWaveRules.luau). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_wave_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The synthetic track has a beat every
-- 0.5 s and flat curves; the real tracks are the club's HallTrackData.
local HallTrackData = require("../../../../club/client/HallTrackData")
local ShowTrackData = require("../../../../club/client/Show/TrackData")
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixJudge = require("../MixJudge")
local MixPanelConfig = require("../MixPanelConfig")
local MixStripAxis = require("../MixStripAxis")
local MixWaveRules = require("../MixWaveRules")

local Wave = MixConfig.Wave
local Look = MixWaveRules.Look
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

-- the song time at a lane's left edge at speed 1: the playhead sits PlayheadShare in
local function windowStart(pos: number): number
	return pos - Wave.PlayheadShare * Wave.WindowSeconds
end

local SPACING = 0.5
local BEATS = 400
local DURATION = (BEATS - 1) * SPACING

local HOP = 0.25 -- the synthetic tracks' curve hop unless a test names another
local function flat(value: number, hop: number): MixBeat.Curve
	return { hop = hop, start = 0, values = table.create(math.ceil(DURATION / hop) + 2, value) }
end
local function trackOf(
	rms: number,
	bass: number,
	mid: number,
	high: number,
	offset: number?,
	hop: number?
): MixBeat.Track
	local beats = {}
	for i = 1, BEATS do
		beats[i] = (i - 1) * SPACING + (offset or 0)
	end
	return MixBeat.track(
		{ beats = beats, firstBeat = 0, phrases = { 0 } },
		flat(rms, hop or HOP),
		flat(bass, hop or HOP),
		flat(mid, hop or HOP),
		flat(high, hop or HOP)
	)
end

test("one retained mount draws current state once per reopen and disconnects while hidden", function()
	local source, latest, reads, draws = 1, 0, 0, 0
	local signal: { frame: ((number) -> ())? } = {}
	local show = MixWaveRules.playback(function()
		reads += 1
		latest = source
	end, function()
		draws += 1
		expect(latest == source)
	end, function(frame)
		expect(signal.frame == nil)
		signal.frame = frame
		return function()
			signal.frame = nil
		end
	end)
	show(true)
	show(true)
	expect(reads == 1 and draws == 1)
	assert(signal.frame, "visible wave has no frame callback")(1 / Wave.StateHz)
	show(false)
	source += 1
	expect(signal.frame == nil and reads == 2 and draws == 2)
	show(true)
	expect(reads == 3 and draws == 3)
	show(false)
	show(false)
	expect(signal.frame == nil)
end)

test(
	"enterRange makes only the entering bins when moving forward, and every bin after a jump or a move back",
	function()
		local from, to = MixWaveRules.enterRange(10, 74, 11, 75)
		expect(from == 75 and to == 75, "forward step drew more than the entering bin")
		from, to = MixWaveRules.enterRange(10, 74, 10, 74)
		expect(from > to, "an unchanged window drew bars")
		from, to = MixWaveRules.enterRange(10, 74, 200, 264)
		expect(from == 200 and to == 264, "a seek did not redraw the window")
		from, to = MixWaveRules.enterRange(10, 74, 5, 69)
		expect(from == 5 and to == 69, "a loop jump back did not redraw the window")
		from, to = MixWaveRules.enterRange(nil, nil, 3, 67)
		expect(from == 3 and to == 67, "a fresh strip did not draw the window")
		from, to = MixWaveRules.enterRange(10, 74, 14, 78)
		expect(from == 75 and to == 78, "a four bin step skipped or repeated bins")
	end
)

test(
	"a bar is three centred layers: LOW the whole height over the track's peak, MID inside it, HIGH on top (the Main board)",
	function()
		local profile = MixWaveRules.profile(trackOf(0.4, 0.5, 0.3, 0.2), DURATION)
		expect(near(profile.peak, 0.4, 1e-6), "the peak is not the loudest bin's rms")
		local low, mid, high = MixWaveRules.binLayers(profile, 4)
		expect(near(low, 1, 1e-6), "the loudest bin does not fill the lane: " .. low)
		expect(near(mid, 0.5, 1e-6) and near(high, 0.2, 1e-6), "band layers wrong: " .. mid .. " " .. high)
		expect(low >= mid and mid >= high, "a later layer is taller than the one under it, hiding it")
		low, mid, high = MixWaveRules.binLayers(profile, -1)
		expect(low == 0 and mid == 0 and high == 0, "a bin before the track has height")
		low, mid, high = MixWaveRules.binLayers(profile, profile.count)
		expect(low == 0 and mid == 0 and high == 0, "a bin after the track has height")
	end
)

test("on a real track the bars use the lane: the loudest fills it and the mean is well over half", function()
	for key, analysis in HallTrackData do
		local curves = analysis.curves
		local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
		local profile = MixWaveRules.profile(track, analysis.duration)
		local tallest, sum = 0, 0
		for bin = 0, profile.count - 1 do
			local low, mid, high = MixWaveRules.binLayers(profile, bin)
			expect(low <= 1 + 1e-9 and mid <= low + 1e-9 and high <= mid + 1e-9, key .. " layers out of order")
			tallest = math.max(tallest, low)
			sum += low
		end
		expect(near(tallest, 1, 1e-9), key .. " the loudest bar does not fill the lane")
		expect(sum / profile.count > 0.5, key .. " the bars are a sliver of the lane: " .. sum / profile.count)
	end
end)

test("the bars follow the curve's own hop: a 0.125 s curve draws 128 bars a window and the pool covers them", function()
	local fastest = 1 + MixConfig.Tempo.Range + MixConfig.Nudge.Bend
	for _, hop in { 0.25, 0.125 } do
		local profile = MixWaveRules.profile(trackOf(0.4, 0.5, 0.3, 0.2, nil, hop), DURATION)
		expect(profile.hop == hop, `profile hop {profile.hop} is not the curve's {hop}`)
		expect(profile.count == math.ceil(DURATION / hop), `{hop} s curve: bin count {profile.count}`)
		local from, to = MixStripAxis.window(100, 1)
		local lo, hi = MixStripAxis.binRange(from, to, hop)
		expect(hi - lo == Wave.WindowSeconds / hop, `{hop} s curve: {hi - lo + 1} bars in a window`)
		from, to = MixStripAxis.window(100, fastest)
		lo, hi = MixStripAxis.binRange(from, to, hop)
		expect(hi - lo + 1 <= MixStripAxis.poolBins(hop), `{hop} s curve: the pool is short at the fastest speed`)
	end
	expect(Wave.WindowSeconds / 0.125 == 128, "a 0.125 s hop is not 128 bars a 16 s window")
	expect(MixStripAxis.poolBins(0.125) >= math.ceil(128 * fastest), "the fine pool is below 128 x the fastest speed")
end)

test("a track with no rms curve has no bins", function()
	local track = trackOf(0.4, 0.5, 0.3, 0.2)
	track.curves.rms = nil
	local profile = MixWaveRules.profile(track, DURATION)
	expect(profile.count == 0 and profile.hop == 0, "bins without an rms curve")
end)

test("a silent bin draws no bar, not a divide by zero", function()
	local profile = MixWaveRules.profile(trackOf(0, 0, 0, 0), DURATION)
	local low, mid, high = MixWaveRules.binLayers(profile, 3)
	expect(low == 0 and mid == 0 and high == 0, "silence has height")
	expect(low == low and mid == mid and high == high, "NaN from silence")
end)

test(
	"the overview has the requested bar count, each the mean of its stretch over the peak, and the played part counts the bars passed",
	function()
		local profile = MixWaveRules.profile(trackOf(0.6, 1, 0, 0), DURATION)
		local view = MixWaveRules.overview(profile, Wave.OverviewBars)
		expect(#view.height == Wave.OverviewBars and #view.mid == Wave.OverviewBars, "wrong bar count")
		for i = 1, Wave.OverviewBars do
			expect(near(view.height[i], 1, 1e-6), "bar " .. i .. " is not the mean rms over the peak")
			expect(near(view.mid[i], 0, 1e-6) and near(view.high[i], 0, 1e-6), "bar " .. i .. " of pure bass has bands")
		end
		-- BC-DJ-20: three stacked bands as the lanes' (binLayers): LOW the bar's height, MID the MID and HIGH shares of it
		local mixed = MixWaveRules.overview(MixWaveRules.profile(trackOf(0.6, 0, 1, 1), DURATION), Wave.OverviewBars)
		expect(near(mixed.mid[1], 1, 1e-6) and near(mixed.high[1], 0.5, 1e-6), "an even MID and HIGH bar's layers")
		local bars = Wave.OverviewBars
		expect(MixWaveRules.playedBars(0, DURATION, bars) == 0, "nothing played at 0")
		expect(MixWaveRules.playedBars(DURATION / 2, DURATION, bars) == bars / 2, "half the track is not half the bars")
		expect(MixWaveRules.playedBars(DURATION * 2, DURATION, bars) == bars, "past the end is not all played")
		expect(MixWaveRules.playedBars(-5, DURATION, bars) == 0, "before the start is not none played")
		expect(MixWaveRules.playedBars(10, 0, bars) == 0, "a zero length track divides by zero")
	end
)

test("a track shorter than the overview has bars all the same, never an out of range read", function()
	local profile = MixWaveRules.profile(trackOf(0.5, 1, 1, 1), 2)
	local view = MixWaveRules.overview(profile, Wave.OverviewBars)
	expect(#view.height == Wave.OverviewBars, "short track dropped bars")
	for i = 1, #view.height do
		expect(view.height[i] == view.height[i], "NaN bar " .. i)
	end
end)

test("markRange finds exactly the beats inside the window, edges included, and none off the ends", function()
	local times = { 0, 0.5, 1, 1.5, 2, 2.5 }
	local first, last = MixWaveRules.markRange(times, 0.5, 2)
	expect(first == 2 and last == 5, "edges not included: " .. first .. " " .. last)
	first, last = MixWaveRules.markRange(times, 0.6, 1.9)
	expect(first == 3 and last == 4, "interior wrong: " .. first .. " " .. last)
	first, last = MixWaveRules.markRange(times, 9, 12)
	expect(first > last, "beats found past the end")
	first, last = MixWaveRules.markRange(times, -5, -1)
	expect(first > last, "beats found before the start")
	first, last = MixWaveRules.markRange(times, -5, 99)
	expect(first == 1 and last == 6, "whole track not found")
end)

-- The glue's mark pool as visibility flags: applies one range move the way MixWave does, returns the flips (a Visible that
-- changed) and the marks that entered or left.
local function applyMarks(
	visible: { boolean },
	oldFirst: number,
	oldLast: number,
	first: number,
	last: number
): (number, number)
	local size = #visible
	local hide, draw = MixWaveRules.markChanges(oldFirst, oldLast, first, last, size)
	local flips = 0
	for _, slot in hide do
		flips += if visible[slot] then 1 else 0
		visible[slot] = false
	end
	for _, index in draw do
		local slot = MixWaveRules.poolSlot(index, size)
		flips += if visible[slot] then 0 else 1
		visible[slot] = true
	end
	local moved = 0
	for index = first, last do
		moved += if index < oldFirst or index > oldLast then 1 else 0
	end
	for index = oldFirst, oldLast do
		moved += if index < first or index > last then 1 else 0
	end
	return flips, moved
end

-- Every slot of a mark in the range is shown and every other slot hidden.
local function poolMatches(visible: { boolean }, first: number, last: number): boolean
	local want = {}
	for index = first, last do
		want[MixWaveRules.poolSlot(index, #visible)] = true
	end
	for slot, shown in visible do
		if shown ~= (want[slot] == true) then
			return false
		end
	end
	return true
end

test(
	"at a steady play rate bars and marks change only as bins and beats enter or leave the window, never per frame",
	function()
		local track = trackOf(0.5, 0.4, 0.3, 0.3)
		local fps, seconds, start = 60, 12, 40
		local visible = table.create(Look.MaxMarks, false)
		local first, last = 1, 0
		local lo: number?, hi: number? = nil, nil
		local flips, moved, bins = 0, 0, 0
		for frame = 0, fps * seconds do
			local ws = windowStart(start + frame / fps)
			local f, l = MixWaveRules.markRange(track.beats, ws, ws + Wave.WindowSeconds)
			local frameFlips, frameMoved = applyMarks(visible, first, last, f, l)
			flips += frameFlips
			moved += frameMoved
			first, last = f, l
			expect(poolMatches(visible, first, last), `frame {frame}: the shown ticks are not the window's beats`)
			local newLo, newHi = MixStripAxis.binRange(ws, ws + Wave.WindowSeconds, HOP)
			local from, to = MixWaveRules.enterRange(lo, hi, newLo, newHi)
			bins += math.max(to - from + 1, 0)
			lo, hi = newLo, newHi
		end
		-- the first frame fills the window; after it one beat enters and one leaves per beat, one bin enters per bin
		local fill = math.floor(Wave.WindowSeconds / SPACING) + 1
		expect(flips <= moved, `{flips} tick flips for {moved} ticks entering or leaving`)
		expect(flips <= fill + 2 * seconds / SPACING + 2, `{flips} tick flips in {seconds} s`)
		local binBound = Wave.WindowSeconds / HOP + 1 + seconds / HOP + 1
		expect(bins <= binBound, `{bins} bars drawn in {seconds} s, over {binBound}`)
	end
)

test("a seek or a move back redraws only the marks that changed, and a reused slot stays shown", function()
	local size = Look.MaxMarks
	local visible = table.create(size, false)
	applyMarks(visible, 1, 0, 1, 10)
	-- a jump of one pool length: every new mark lands in a slot an old one held, so nothing is hidden
	local flips = applyMarks(visible, 1, 10, 1 + size, 10 + size)
	expect(flips == 0, `{flips} flips when every slot was reused`)
	expect(poolMatches(visible, 1 + size, 10 + size), "the reused slots are not the new marks")
	flips = applyMarks(visible, 1 + size, 10 + size, 3, 12)
	expect(poolMatches(visible, 3, 12), "a move back left the wrong ticks shown")
	flips = applyMarks(visible, 3, 12, 3, 12)
	expect(flips == 0, "an unchanged range flipped ticks")
	flips = applyMarks(visible, 3, 12, 1, 0)
	expect(flips == 10 and poolMatches(visible, 1, 0), "an empty range left ticks shown")
end)

test("a window never holds more beat ticks or phrase marks than the pools, on any real track", function()
	local worst = 0
	for key, analysis in HallTrackData do
		local curves = analysis.curves
		local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
		local starts = MixBeat.phraseStarts(track, MixConfig.Judge.Phrase.Units[1])
		local t = 0
		while t < analysis.duration do
			local ws = windowStart(t)
			local first, last = MixWaveRules.markRange(track.beats, ws, ws + Wave.WindowSeconds)
			worst = math.max(worst, last - first + 1)
			local pf, pl = MixWaveRules.markRange(starts, ws, ws + Wave.WindowSeconds)
			expect(pl - pf + 1 <= MixWaveRules.Look.MaxPhraseMarks, key .. " phrase marks exceed the pool")
			t += 1
		end
	end
	expect(worst > 0, "no beats found in any window")
	expect(worst <= MixWaveRules.Look.MaxMarks, "beat ticks exceed the pool: " .. worst)
end)

test("every real track's profile is finite and in range, with an overview of the right size", function()
	local keys = 0
	for key, analysis in HallTrackData do
		keys += 1
		local curves = analysis.curves
		local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
		local profile = MixWaveRules.profile(track, analysis.duration)
		local rms = curves.rms
		expect(rms ~= nil, key .. " has no rms curve")
		local hop = if rms ~= nil then rms.hop else 0
		expect(profile.hop == hop, key .. " bins are not the rms curve's hop")
		expect(profile.count == math.ceil(analysis.duration / hop), key .. " bin count")
		for i = 1, profile.count do
			local sum = profile.low[i] + profile.mid[i] + profile.high[i]
			expect(profile.rms[i] >= 0 and profile.rms[i] <= 1, key .. " rms out of range at " .. i)
			expect(sum == 0 or near(sum, 1, 1e-6), key .. " band shares do not sum to 1 at " .. i)
		end
		expect(#MixWaveRules.overview(profile, Wave.OverviewBars).height == Wave.OverviewBars, key .. " overview")
	end
	expect(keys > 0, "HallTrackData is empty")
end)

test("a level lights cells from the bottom: none at silence, all at full, never past the count, monotone", function()
	local cells = MixPanelConfig.Count.MeterCells
	expect(MixWaveRules.litCells(0, cells) == 0, "silence lit a cell")
	expect(MixWaveRules.litCells(1, cells) == cells, "full level did not light every cell")
	expect(MixWaveRules.litCells(5, cells) == cells, "an over range level lit past the meter")
	expect(MixWaveRules.litCells(-1, cells) == 0, "a negative level lit a cell")
	local previous = 0
	for i = 0, 100 do
		local lit = MixWaveRules.litCells(i / 100, cells)
		expect(lit >= previous, "lit count fell as the level rose at " .. i)
		previous = lit
	end
	expect(MixWaveRules.litCells(0.5, cells) == math.floor(cells / 2 + 0.5), "half level is not the middle cell")
end)

test("the phase offset is the judge's: the same gap in ms as a cut's gapMs, same tempo or half or double", function()
	local base = trackOf(0.5, 0.5, 0.5, 0.5)
	local cases = {
		{ posOut = 100.0, posIn = 100.03, bpmOut = 120, bpmIn = 120 },
		{ posOut = 100.0, posIn = 99.95, bpmOut = 120, bpmIn = 120 },
		{ posOut = 100.0, posIn = 100.02, bpmOut = 120, bpmIn = 240 },
		{ posOut = 100.1, posIn = 100.0, bpmOut = 240, bpmIn = 120 },
	}
	for _, case in cases do
		local judge = MixJudge.new()
		local function sample(time: number, levelA: number, levelB: number): MixJudge.Sample
			return {
				time = time,
				decks = {
					A = { track = base, pos = case.posOut, bpm = case.bpmOut, level = levelA, bass = 0 },
					B = { track = base, pos = case.posIn, bpm = case.bpmIn, level = levelB, bass = 0 },
				},
			}
		end
		MixJudge.step(judge, sample(0, 1, 0))
		MixJudge.step(judge, sample(0.25, 0, 0))
		-- the cut lands at 0.5 s and is raised once it has held Judge.HoldSeconds
		local event: MixJudge.Event? = nil
		local t = 0.5
		while event == nil and t <= 0.5 + MixConfig.Judge.HoldSeconds + MixConfig.Judge.SampleSeconds do
			event = MixJudge.step(judge, sample(t, 0, 1))
			t += MixConfig.Judge.SampleSeconds
		end
		expect(event ~= nil and event.gapMs ~= nil, "no cut event to compare")
		local offset = MixWaveRules.phaseOffset(
			{ track = base, pos = case.posIn, bpm = case.bpmIn },
			{ track = base, pos = case.posOut, bpm = case.bpmOut }
		)
		local judged = (event :: MixJudge.Event).gapMs :: number
		expect(
			near(math.abs(offset.ms), judged, 1e-6),
			`meter {offset.ms} ms against the judge's {judged} ms at {case.bpmOut}/{case.bpmIn}`
		)
	end
end)

test(
	"the phase offset sign: a later incoming beat reads positive, an earlier one negative, locked reads zero",
	function()
		local a = trackOf(0.5, 0.5, 0.5, 0.5)
		local b = trackOf(0.5, 0.5, 0.5, 0.5, 0.05)
		local bpm = MixBeat.bpmOf(a)
		local locked = MixWaveRules.phaseOffset({ track = a, pos = 10, bpm = bpm }, { track = a, pos = 10, bpm = bpm })
		expect(near(locked.ms, 0, 1e-9) and near(locked.beats, 0, 1e-12), "locked decks are not zero")
		-- the grid of b is 50 ms after a's, so at the same song time b's next beat is 50 ms later than a's
		local late = MixWaveRules.phaseOffset({ track = b, pos = 10, bpm = bpm }, { track = a, pos = 10, bpm = bpm })
		expect(near(late.ms, 50, 1e-6), "a late grid is not +50 ms: " .. late.ms)
		local early = MixWaveRules.phaseOffset({ track = a, pos = 10, bpm = bpm }, { track = b, pos = 10, bpm = bpm })
		expect(near(early.ms, -50, 1e-6), "an early grid is not -50 ms: " .. early.ms)
		expect(math.abs(late.beats) <= 0.5, "the gap left -0.5..0.5")
	end
)

-- BC-DJ-6: the lane's marks as shares of the strip (song seconds over the track's length): the cue point, the loop's span
-- and each set hot cue, numbered; a mark outside the track is not drawn
test("lane marks: the cue, the loop span and the hot cues as shares of the track, none outside it", function()
	local marks =
		MixWaveRules.laneMarks({ cue = 50, hotCues = { [1] = 20, [3] = 150 }, loop = { start = 100, length = 4 } }, 200)
	expect(marks.cue ~= nil and near(marks.cue, 0.25), "the cue is not a quarter in")
	local loop = marks.loop
	expect(loop ~= nil and near(loop.x, 0.5) and near(loop.w, 0.02), "the loop span is not 100 to 104 of 200")
	expect(#marks.hots == 2, `{#marks.hots} hot cues, not 2`)
	expect(marks.hots[1].index == 1 and near(marks.hots[1].x, 0.1), "hot cue 1 is not at 0.1")
	expect(marks.hots[2].index == 3 and near(marks.hots[2].x, 0.75), "hot cue 3 is not at 0.75 (pads in order)")
	local none = MixWaveRules.laneMarks({ cue = 0, hotCues = { [2] = 300 }, loop = nil }, 200)
	expect(none.cue ~= nil and near(none.cue, 0) and none.loop == nil and #none.hots == 0, "outside marks drawn")
	expect(MixWaveRules.laneMarks({ cue = 5, hotCues = {}, loop = nil }, 0).cue == nil, "a track with no length marks")
end)

test(
	"every analysed track of the hall and the shows loads in MixWave: readable, with a profile and phrase starts",
	function()
		for _, data in { HallTrackData, ShowTrackData } do
			for key, analysis in data :: { [string]: any } do
				local curves = analysis.curves
				local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
				expect(MixBeat.check(track) == nil, `track {key} is unreadable`)
				expect(MixWaveRules.profile(track, analysis.duration).hop > 0, `track {key} has no hop`)
				expect(#MixBeat.phraseStarts(track, 4) > 0, `track {key} has no phrase starts`)
			end
		end
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
