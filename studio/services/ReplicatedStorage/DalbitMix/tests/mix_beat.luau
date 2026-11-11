--!strict
-- Offline test of the beat lookup (DalbitMix/MixBeat.luau). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_beat.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The synthetic track has a beat every
-- 0.5 s, a phrase line every 32 beats from beat 12; the real tracks are the club's HallTrackData.
local HallTrackData = require("../../../../club/client/HallTrackData")
local MixBeat = require("../MixBeat")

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

local SPACING = 0.5
local COUNT = 200
local FIRST_BEAT = 3
local FIRST_PHRASE = 12
local UNIT = 32
local HOP = 0.25

local function synthetic(): MixBeat.Track
	local beats = {}
	for i = 1, COUNT do
		beats[i] = 1 + (i - 1) * SPACING
	end
	local values = {}
	for i = 1, 40 do
		values[i] = (i - 1) / 39
	end
	return {
		beats = beats,
		firstBeat = FIRST_BEAT,
		phrases = { FIRST_PHRASE, FIRST_PHRASE + UNIT },
		curves = { rms = { hop = HOP, start = 0, values = values }, bass = nil, mid = nil, high = nil },
	}
end

test("check refuses a track with no grid", function()
	local track = synthetic()
	track.beats = { 1 }
	expect(MixBeat.check(track) ~= nil, "a one-beat track is readable")
	expect(MixBeat.check(synthetic()) == nil, "a good track is refused")
end)

test("bpmOf reads the grid's own tempo", function()
	expect(near(MixBeat.bpmOf(synthetic()), 60 / SPACING), "bpm of a 0.5 s grid")
end)

test("beatNumberAt counts from firstBeat, interpolates and extends past both ends", function()
	local track = synthetic()
	expect(near(MixBeat.beatNumberAt(track, 1), FIRST_BEAT), "first knot")
	expect(near(MixBeat.beatNumberAt(track, 1 + SPACING * 10.25), FIRST_BEAT + 10.25), "inside")
	expect(near(MixBeat.beatNumberAt(track, 1 - SPACING), FIRST_BEAT - 1), "before the first knot")
	local last = track.beats[COUNT]
	expect(near(MixBeat.beatNumberAt(track, last + SPACING * 2), FIRST_BEAT + COUNT - 1 + 2), "after the last knot")
end)

test("beatIndexAt and phaseAt split the beat number", function()
	local track = synthetic()
	local t = 1 + SPACING * 5.75
	expect(MixBeat.beatIndexAt(track, t) == FIRST_BEAT + 5, "whole beat")
	expect(near(MixBeat.phaseAt(track, t), 0.75), "phase to the next beat")
	expect(near(MixBeat.phaseAt(track, 1 + SPACING * 5), 0), "on a beat the phase is 0")
end)

test("phraseStarts lists the unit's lines on the analysis's grid", function()
	local track = synthetic()
	local starts = MixBeat.phraseStarts(track, UNIT)
	local line = (FIRST_PHRASE - FIRST_BEAT) % UNIT
	expect(near(starts[1], track.beats[line + 1]), "first 32-beat line sits on the listed phrase's grid")
	expect(near(starts[2] - starts[1], UNIT * SPACING), "lines are one unit apart")
	local half = MixBeat.phraseStarts(track, UNIT / 2)
	expect(near(half[2] - half[1], UNIT / 2 * SPACING), "16-beat lines are half as far apart")
	expect(#half > #starts, "the shorter unit has more lines")
end)

test("phrasePosition counts beats since the line", function()
	local track = synthetic()
	local lineTime = MixBeat.phraseStarts(track, UNIT)[1]
	expect(near(MixBeat.phrasePosition(track, lineTime, UNIT), 0), "0 on the line")
	expect(near(MixBeat.phrasePosition(track, lineTime + SPACING * 5, UNIT), 5), "5 beats in")
	expect(MixBeat.phrasePosition(track, lineTime - SPACING, UNIT) > UNIT - 1.5, "just before a line is near the unit")
end)

test("curvesAt interpolates the curve and reads 0 for an absent one", function()
	local track = synthetic()
	local c = MixBeat.curvesAt(track, HOP * 2.5)
	expect(near(c.rms, 2.5 / 39), "interpolated rms")
	expect(c.bass == 0 and c.mid == 0 and c.high == 0, "absent curves read 0")
	local late = MixBeat.curvesAt(track, 1e6)
	expect(near(late.rms, 1), "past the end holds the last value")
	expect(near(MixBeat.curvesAt(track, -5).rms, 0), "before the start holds the first value")
end)

test("every hall track reads: a tempo in range, an exact beat lookup, ordered phrase lines, curves in 0..1", function()
	local keys = 0
	for key, analysis in HallTrackData do
		keys += 1
		local curves = analysis.curves
		local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
		expect(MixBeat.check(track) == nil, key .. " unreadable")
		local bpm = MixBeat.bpmOf(track)
		expect(bpm > 60 and bpm < 200, key .. " bpm out of range: " .. bpm)
		for _, k in { 1, 2, #track.beats // 2, #track.beats } do
			expect(
				near(MixBeat.beatNumberAt(track, track.beats[k]), track.firstBeat + k - 1, 1e-6),
				key .. " knot " .. k
			)
		end
		for _, unit in { 32, 16 } do
			local starts = MixBeat.phraseStarts(track, unit)
			expect(#starts > 0, key .. " has no " .. unit .. "-beat lines")
			for i = 2, #starts do
				expect(starts[i] > starts[i - 1], key .. " phrase lines out of order")
			end
		end
		for _, t in { 0, analysis.duration / 3, analysis.duration } do
			local c = MixBeat.curvesAt(track, t)
			for _, v in { c.rms, c.bass, c.mid, c.high } do
				expect(v >= 0 and v <= 1, key .. " curve outside 0..1")
			end
		end
	end
	expect(keys > 0, "HallTrackData is empty")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
