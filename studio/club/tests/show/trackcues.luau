--!strict
-- Offline tests for TrackCues (studio/club/client/Show/TrackCues.luau), the cue lists derived from a track analysis:
-- each rule on synthetic analyses (drops, peaks and their cap, breaks, builds, bursts from the energy curve), the sort
-- and its stability, no cue for an unknown section, the report's reasons, and ShowNames.CueKind's values against the
-- venue reader's kinds (studio/club/client/ClubCues.luau, KIND), so the two can't drift. Then a run over every track
-- in TrackData that prints each track's cue count by kind, a summary that asserts only that every track has a drop
-- and 1 to peakMax peaks. Run from the repo root:
--     luau studio/club/tests/show/trackcues.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ClubCues = require("../../client/ClubCues")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackCues = require("../../client/Show/TrackCues")
local TrackData = require("../../client/Show/TrackData")
local expected = require("./fixtures/trackkeys")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Section = ShowTypes.Section
type SectionLabel = ShowTypes.SectionLabel
type TimeSpan = ShowTypes.TimeSpan
type CueKind = ShowTypes.CueKind
type Cue = TrackCues.Cue
type CueParams = TrackCues.CueParams

local Kind = ShowNames.CueKind
local Label = ShowNames.SectionLabel

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- the synthetic tracks: one beat every BEAT seconds from 0, energy sampled every HOP seconds (the test's own grid)
local BEAT = 0.5
local HOP = 0.25
local BEATS = 128
-- the comparison tolerance for times: the grid is exact in binary, so only rounding remains
local EPS = 1e-9
-- the curve's units (the synthetic tracks' own label)
local UNITS = "energy"

-- the synthetic tests' params: the burst numbers sit on the test's grid so the expected times are hand-worked
local PARAMS: CueParams = table.freeze({
	peakMargin = 0.02,
	peakMax = 2,
	burstRise = 0.2,
	burstWindow = 1,
	burstGap = 4,
})

local function section(startBeat: number, endBeat: number, label: SectionLabel, energy: number?): Section
	return { startBeat = startBeat, endBeat = endBeat, label = label, energy = energy, confidence = 1 }
end

-- a track over BEATS beats; energyAt (seconds -> share) gives the curve, nil for none
local function track(sections: { Section }, energyAt: ((number) -> number)?, gaps: { TimeSpan }?): TrackAnalysis
	local beats: { number } = {}
	for i = 0, BEATS do
		table.insert(beats, i * BEAT)
	end
	local curves: ShowTypes.Curves = {}
	if energyAt ~= nil then
		local values: { number } = {}
		for i = 0, BEATS * BEAT / HOP - 1 do
			table.insert(values, energyAt(i * HOP))
		end
		curves.energy = { hop = HOP, start = 0, values = values, units = UNITS, gaps = gaps }
	end
	return {
		key = "Synthetic",
		revision = 1,
		duration = BEATS * BEAT,
		beats = beats,
		firstBeat = 0,
		downbeats = {},
		phrases = {},
		sections = sections,
		curves = curves,
		missing = {},
	}
end

local function flat(_t: number): number
	return 0.5
end

-- a step of energy, STEP up from 0 at each of the given times, held after; STEP clears PARAMS.burstRise at the step
-- and a step's neighbouring samples, whose windows straddle it, don't
local STEP = 0.25
local function steps(at: { number }): (number) -> number
	return function(t: number): number
		local level = 0
		for _, s in at do
			if t >= s then
				level += STEP
			end
		end
		return level
	end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= EPS
end

local function ofKind(cues: { Cue }, kind: CueKind): { Cue }
	local out = {}
	for _, c in cues do
		if c.kind == kind then
			table.insert(out, c)
		end
	end
	return out
end

local function times(cues: { Cue }): string
	local parts = {}
	for _, c in cues do
		table.insert(parts, string.format("%.2f %s%s", c.t, c.kind, if c.peak then " peak" else ""))
	end
	return table.concat(parts, ", ")
end

test("CueKind's values are the venue reader's kinds, both ways", function()
	local mine: { [string]: boolean } = {}
	for _, v in pairs(ShowNames.CueKind) do
		mine[v] = true
		check(ClubCues.KINDS[v] == true, "ClubCues lacks " .. v)
	end
	for _, v in pairs(ClubCues.KIND) do
		check(mine[v] == true, "ShowNames.CueKind lacks " .. v)
	end
	check(table.isfrozen(ShowNames.CueKind), "CueKind is frozen")
end)

test("a drop at each drop section's start, a build at each build's", function()
	local cues = TrackCues.fromAnalysis(
		track({
			section(0, 16, Label.Intro, 0.2),
			section(16, 32, Label.Build, 0.3),
			section(32, 64, Label.Drop, 0.5),
			section(64, 96, Label.Drop, 0.5),
		}, flat),
		PARAMS
	)
	check(#cues == 3, "three cues: " .. times(cues))
	check(cues[1].kind == Kind.Build and near(cues[1].t, 16 * BEAT), "build at beat 16: " .. times(cues))
	check(cues[2].kind == Kind.Drop and near(cues[2].t, 32 * BEAT), "drop at beat 32")
	check(cues[3].kind == Kind.Drop and near(cues[3].t, 64 * BEAT), "drop at beat 64")
end)

test("a break at the start of a run of low sections, once per run", function()
	local cues = TrackCues.fromAnalysis(
		track({
			section(0, 8, Label.Breakdown, 0.2),
			section(8, 24, Label.Drop, 0.5),
			section(24, 32, Label.Main, 0.4),
			section(32, 40, Label.Breakdown, 0.2),
			section(40, 48, Label.Breakdown, 0.2),
			section(48, 64, Label.Drop, 0.5),
			section(64, 72, Label.Outro, 0.1),
			section(72, 80, Label.Outro, 0),
		}, flat),
		PARAMS
	)
	local breaks = ofKind(cues, Kind.Break)
	check(#breaks == 3, "three breaks: " .. times(cues))
	check(near(breaks[1].t, 0), "the opening breakdown: " .. times(cues))
	check(near(breaks[2].t, 32 * BEAT), "the breakdown after the main, once for its run: " .. times(cues))
	check(near(breaks[3].t, 64 * BEAT), "the first outro after the last drop: " .. times(cues))
	for _, c in cues do
		check(c.peak == false or c.kind == Kind.Drop, "only a drop is a peak")
	end
end)

test("peaks: the drops within the margin of the highest, at most peakMax", function()
	local cues = TrackCues.fromAnalysis(
		track({
			section(0, 16, Label.Drop, 0.5),
			section(16, 32, Label.Drop, 0.49),
			section(32, 48, Label.Drop, 0.3),
			section(48, 64, Label.Drop, 0.495),
			section(64, 80, Label.Drop, nil),
		}, flat),
		PARAMS
	)
	local peaks = {}
	for _, c in ofKind(cues, Kind.Drop) do
		table.insert(peaks, c.peak)
	end
	-- 0.5 and 0.495 rank first and second; 0.49 is inside the margin but over the cap; 0.3 and unknown are not peaks
	check(#peaks == 5, "five drops")
	check(peaks[1] and not peaks[2] and not peaks[3] and peaks[4] and not peaks[5], "peaks: " .. times(cues))
end)

test("peaks: equal energies take the earlier, and the margin excludes", function()
	local cues = TrackCues.fromAnalysis(
		track({
			section(0, 16, Label.Drop, 0.4),
			section(16, 32, Label.Drop, 0.5),
			section(32, 48, Label.Drop, 0.5),
			section(48, 64, Label.Drop, 0.5),
		}, flat),
		PARAMS
	)
	local drops = ofKind(cues, Kind.Drop)
	check(not drops[1].peak and drops[2].peak and drops[3].peak and not drops[4].peak, "peaks: " .. times(cues))
end)

test("peaks: at least one when there is a drop", function()
	local none = TrackCues.fromAnalysis(
		track({ section(0, 16, Label.Main, 0.4), section(16, 32, Label.Drop, nil), section(32, 48, Label.Drop, nil) }),
		PARAMS
	)
	local drops = ofKind(none, Kind.Drop)
	check(#drops == 2 and drops[1].peak and not drops[2].peak, "unknown energies: the first drop: " .. times(none))
	local capped = table.clone(PARAMS)
	capped.peakMax = 0
	local one =
		TrackCues.fromAnalysis(track({ section(0, 16, Label.Drop, 0.4), section(16, 32, Label.Drop, 0.4) }), capped)
	check(one[1].peak and not one[2].peak, "peakMax 0 still gives one: " .. times(one))
end)

test("no break at a drop-to-main change", function()
	local cues = TrackCues.fromAnalysis(
		track({
			section(0, 16, Label.Drop, 0.5),
			section(16, 32, Label.Main, 0.4),
			section(32, 48, Label.Drop, 0.5),
			section(48, 56, Label.Main, 0.4),
		}, flat),
		PARAMS
	)
	check(#ofKind(cues, Kind.Break) == 0 and #cues == 2, "two drops only: " .. times(cues))
end)

test("a break when a breakdown starts after main, and at an outro after a drop", function()
	local cues = TrackCues.fromAnalysis(
		track({
			section(0, 16, Label.Drop, 0.5),
			section(16, 32, Label.Main, 0.4),
			section(32, 40, Label.Breakdown, 0.2),
			section(40, 56, Label.Drop, 0.5),
			section(56, 64, Label.Outro, 0.1),
		}, flat),
		PARAMS
	)
	local breaks = ofKind(cues, Kind.Break)
	check(#breaks == 2, "two breaks: " .. times(cues))
	check(near(breaks[1].t, 32 * BEAT) and near(breaks[2].t, 56 * BEAT), times(cues))
end)

test("a build after a drop gives its build and no break", function()
	local cues = TrackCues.fromAnalysis(
		track(
			{ section(0, 16, Label.Drop, 0.5), section(16, 24, Label.Build, 0.3), section(24, 40, Label.Drop, 0.5) },
			flat
		),
		PARAMS
	)
	check(#cues == 3, "drop, build, drop: " .. times(cues))
	check(cues[2].kind == Kind.Build and near(cues[2].t, 16 * BEAT) and cues[3].kind == Kind.Drop, times(cues))
end)

test("no cue of their own for unknown, intro or main sections; an unknown after a drop is no break", function()
	local cues = TrackCues.fromAnalysis(
		track({
			section(0, 16, Label.Unknown, nil),
			section(16, 32, Label.Main, 0.4),
			section(32, 48, Label.Drop, 0.5),
			section(48, 64, Label.Unknown, nil),
			section(64, 80, Label.Breakdown, 0.2),
		}, flat),
		PARAMS
	)
	check(#cues == 2, "a drop and the later breakdown's break: " .. times(cues))
	check(cues[1].kind == Kind.Drop and cues[2].kind == Kind.Break and near(cues[2].t, 64 * BEAT), times(cues))
	local unknown = TrackCues.fromAnalysis(track({ section(0, BEATS, Label.Unknown, nil) }, flat), PARAMS)
	check(#unknown == 0, "an unknown track has no cues")
end)

test("sorted by time, with equal times in their sections' order", function()
	-- given out of order; the empty build and the drop start at the same beat
	local forward = TrackCues.fromAnalysis(
		track({
			section(48, 64, Label.Breakdown, 0.2),
			section(16, 16, Label.Build, 0.3),
			section(16, 48, Label.Drop, 0.5),
			section(0, 16, Label.Intro, 0.2),
		}, flat),
		PARAMS
	)
	check(#forward == 3, "three cues: " .. times(forward))
	check(forward[1].kind == Kind.Build and forward[2].kind == Kind.Drop, "build then drop: " .. times(forward))
	check(forward[3].kind == Kind.Break, "then the break")
	local reversed = TrackCues.fromAnalysis(
		track({ section(16, 48, Label.Drop, 0.5), section(16, 16, Label.Build, 0.3) }, flat),
		PARAMS
	)
	-- the drop first, then the empty build after it
	local order = { Kind.Drop, Kind.Build }
	check(#reversed == #order, "two cues: " .. times(reversed))
	for i, kind in order do
		check(reversed[i].kind == kind, "input order kept: " .. times(reversed))
	end
	for i = 2, #forward do
		check(forward[i - 1].t <= forward[i].t, "ascending")
	end
end)

test("a burst at a rise inside a drop section", function()
	-- a drop over beats 32 to 96 (16 s to 48 s); a step up at 30 s
	local cues = TrackCues.fromAnalysis(track({ section(32, 96, Label.Drop, 0.5) }, steps({ 30 })), PARAMS)
	local bursts = ofKind(cues, Kind.Burst)
	check(#bursts == 1 and near(bursts[1].t, 30), "one burst at 30 s: " .. times(cues))
	check(not bursts[1].peak, "a burst is never a peak")
	check(cues[1].kind == Kind.Drop and cues[2].kind == Kind.Burst, "after its drop")
end)

test("bursts keep the gap from the section's start and from each other", function()
	-- 17 s is under burstGap from the section's start (16 s); 30 s counts; 32 s is under burstGap from it; 40 s counts
	local cues = TrackCues.fromAnalysis(track({ section(32, 96, Label.Drop, 0.5) }, steps({ 17, 30, 32, 40 })), PARAMS)
	local bursts = ofKind(cues, Kind.Burst)
	check(#bursts == 2, "two bursts: " .. times(cues))
	check(near(bursts[1].t, 30) and near(bursts[2].t, 40), times(cues))
end)

test("no burst outside a drop, across a gap, under the rise or at the section's edge", function()
	local inMain = TrackCues.fromAnalysis(track({ section(32, 96, Label.Main, 0.5) }, steps({ 30 })), PARAMS)
	check(#inMain == 0, "a main section: " .. times(inMain))
	local gapped = TrackCues.fromAnalysis(
		track({ section(32, 96, Label.Drop, 0.5) }, steps({ 30 }), { { startTime = 29.5, endTime = 29.75 } }),
		PARAMS
	)
	check(#ofKind(gapped, Kind.Burst) == 0, "a gap in the window: " .. times(gapped))
	local afterGap = TrackCues.fromAnalysis(
		track({ section(32, 96, Label.Drop, 0.5) }, function(t: number): number
			return if t >= 25 and t < 26 then 0 else 0.5
		end, { { startTime = 25, endTime = 26 } }),
		PARAMS
	)
	check(#ofKind(afterGap, Kind.Burst) == 0, "a gap's placeholder makes no rise: " .. times(afterGap))
	local small = table.clone(PARAMS)
	small.burstRise = STEP + 0.01
	local under = TrackCues.fromAnalysis(track({ section(32, 96, Label.Drop, 0.5) }, steps({ 30 })), small)
	check(#ofKind(under, Kind.Burst) == 0, "a rise under burstRise")
	-- the next section's step at 48 s lies outside the drop's windows
	local edge = TrackCues.fromAnalysis(
		track({ section(32, 96, Label.Drop, 0.5), section(96, 128, Label.Main, 0.6) }, steps({ 48 })),
		PARAMS
	)
	check(#ofKind(edge, Kind.Burst) == 0, "a step at the section's end: " .. times(edge))
end)

test("no energy curve: no bursts, and the report says why", function()
	local cues, report = TrackCues.fromAnalysis(track({ section(32, 96, Label.Drop, 0.5) }), PARAMS)
	check(#cues == 1 and cues[1].kind == Kind.Drop, "the drop alone")
	check(report.bursts == ShowNames.Reason.Unknown and report.reason == nil, "bursts unknown")
	local _, full = TrackCues.fromAnalysis(track({ section(32, 96, Label.Drop, 0.5) }, flat), PARAMS)
	check(full.bursts == nil and full.reason == nil and full.skipped == 0, "a full report is clean")
end)

test("an invalid beat map or params give no cues, with the reason", function()
	local a = track({ section(0, 16, Label.Drop, 0.5) }, flat)
	a.beats = { 0 }
	local cues, report = TrackCues.fromAnalysis(a, PARAMS)
	check(#cues == 0 and report.reason == ShowNames.Reason.InvalidInput, "one knot")
	local bad: { [string]: (CueParams) -> () } = {
		peakMargin = function(p: CueParams)
			p.peakMargin = -1
		end,
		burstWindow = function(p: CueParams)
			p.burstWindow = 0
		end,
		burstRise = function(p: CueParams)
			p.burstRise = 0 / 0
		end,
		burstGap = function(p: CueParams)
			p.burstGap = math.huge
		end,
	}
	for field, spoil in bad do
		local p = table.clone(PARAMS)
		spoil(p)
		local c, r = TrackCues.fromAnalysis(track({ section(0, 16, Label.Drop, 0.5) }, flat), p)
		check(#c == 0 and r.reason == ShowNames.Reason.InvalidInput, field)
	end
end)

test("a non-finite section beat is skipped and counted, wherever it sits", function()
	local nan = 0 / 0
	local cues, report = TrackCues.fromAnalysis(
		track({
			section(32, 48, Label.Drop, 0.5),
			section(nan, 16, Label.Drop, 0.9),
			section(0, 16, Label.Main, 0.4),
			section(16, 32, Label.Build, 0.3),
			section(48, nan, Label.Breakdown, 0.2),
			section(64, 80, Label.Breakdown, 0.2),
		}, flat),
		PARAMS
	)
	check(report.skipped == 2, "two skipped: " .. report.skipped)
	check(#cues == 3, "build, drop, break: " .. times(cues))
	check(cues[1].kind == Kind.Build and cues[2].kind == Kind.Drop and cues[3].kind == Kind.Break, times(cues))
	check(cues[2].peak, "the skipped drop takes no peak")
end)

-- the summary's params: this test's stand-ins for the adapter's, each the cue-map value TrackCues.CueParams names
-- converted to the analysis's energy scale (b1's Kit values may differ; the summary asserts nothing they set)
local SUMMARY: CueParams = table.freeze({
	-- peaks.py's margin
	peakMargin = 0.02,
	-- Kit.ClubLife.CuePeaks
	peakMax = 2,
	-- pick.py's step ratio in dB over trackanalysis's ENERGY_SPAN_DB
	burstRise = 0.095,
	-- pick.py's step window's far end
	burstWindow = 2.6,
	-- Kit.ClubLife.Client.CuePeakWindow (a burst's hold and cooldown)
	burstGap = 6.5,
})

test("every track in TrackData: a drop and 1 to peakMax peaks (the summary)", function()
	for _, key in expected.keys do
		local a = TrackData[key]
		check(a ~= nil, key .. ": no analysis")
		local cues, report = TrackCues.fromAnalysis(a, SUMMARY)
		local count: { [string]: number } = {}
		local peaks = 0
		for _, c in cues do
			count[c.kind] = (count[c.kind] or 0) + 1
			peaks += if c.peak then 1 else 0
		end
		print(
			string.format(
				"      %-28s drop %2d (peak %d)  burst %2d  break %2d  build %2d%s",
				key,
				count[Kind.Drop] or 0,
				peaks,
				count[Kind.Burst] or 0,
				count[Kind.Break] or 0,
				count[Kind.Build] or 0,
				if report.bursts ~= nil then "  (no energy curve: no bursts)" else ""
			)
		)
		check((count[Kind.Drop] or 0) >= 1, key .. ": no drop")
		check(peaks >= 1 and peaks <= SUMMARY.peakMax, key .. ": peaks " .. peaks)
		check(report.reason == nil and report.skipped == 0, key .. ": report")
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " track cue test(s) failed: " .. table.concat(failed, "; "))
end
