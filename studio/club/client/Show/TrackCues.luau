--!strict
-- TrackCues: a track's cue list derived from its analysis (brief 41, the user's answer 9: under the new show the heads
-- take their drops, breaks and extra rises from the track analysis, not from the venue's hand-made cue maps). A Cue
-- has the shape of a venue cue-map cue, so an adapter hands it on with no conversion beyond the kind's type.
--
--   TrackCues.fromAnalysis(analysis: TrackAnalysis, params: CueParams) -> ({ Cue }, CueReport)
--       the track's cues in song seconds (BeatMap.timeAt over the analysis's beat map), sorted by time; cues at equal
--       times keep the order they are made in (sections by start beat, each section's start cue before its bursts),
--       by an explicit (time, sequence) comparator. The report says what the list lacks and why, for the adapter
--       to warn: reason when no cue could be made at all, bursts when no burst could be looked for, skipped the
--       sections left out for a non-finite beat (whatever their label).
--
-- The rules, over the sections ordered by start beat (a copy; the input is never changed):
--   - Drop: at the start of each drop section.
--   - Peak: a drop's peak flag is true on the drops whose section energy is within peakMargin of the track's highest
--     drop energy, the highest first (equal energies: the earlier first), at most peakMax of them. A track with any
--     drop has at least one peak: when no drop's energy is known, the first drop is the peak. Every other cue's flag
--     is false.
--   - Break: at the start of a low section (a breakdown or an outro) whose previous section, by start beat, isn't
--     low, so one break starts each run of low sections. A drop followed by a main, build or unknown section gives no
--     break: the groove after a drop is not a low point.
--   - Build: at the start of each build section.
--   - Burst: an extra rise inside a drop section, read from the analysis's energy curve (ShowNames.Curve.Energy). The
--     rise at a curve sample is the mean of the burstWindow seconds from it minus the mean of the burstWindow seconds
--     before it (each window a whole number of samples, at least one), with both windows inside the section and
--     every sample in them known (finite and outside the curve's gaps; values clamped to [0, 1] as Energy reads them).
--     A run of samples whose rise is at least burstRise gives one burst, at its largest rise (the earlier sample on
--     a tie), among the samples at least burstGap seconds after the section's start and after the previous burst.
--     With no energy curve, or one without a finite positive hop, there are no bursts and report.bursts is
--     Reason.Unknown.
--   - Otherwise an intro, main or unknown section gives no cue of its own (I08: unknown stays unknown).
--   Bursts are rare by design: the analysis already labels a track's strong rises as drop sections, so they arrive
--   as drops; a burst is only a rise left inside one.
--
--   TrackCues.sectionStarts(sections: { Section }, map: BeatMap) -> ({ SectionStart }, number)
--       the rules' walk over the sections in beats, before any cue is timed: each section that starts a cue, ordered by
--       start beat, with the kinds it starts in the order fromAnalysis makes them (Break before the section's own Drop
--       or Build, which a low section never has) and its place among the drop sections (dropIndex, counting every drop section ordered by start beat;
--       0 before the first), and how many sections were left out for a non-finite beat or a beat the map can't time.
--       fromAnalysis makes its cues from it, so a reader of the sections' kinds (the scene rule) and the cues agree.
-- An analysis whose beats make no valid beat map gives no cues, report.reason Reason.InvalidInput; so do params that
-- are non-finite, a negative peakMargin, burstRise, burstGap or peakMax, or a burstWindow of 0 or less.
-- Pure Luau: no Roblox API, no Kit and no venue names; every value comes in through CueParams. Allocates per call,
-- so an adapter derives a track's cues once when the track starts, never per frame.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.TrackCues. Mirror of studio/club/client/Show/TrackCues.luau.
local BeatMap = require("./BeatMap")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Section = ShowTypes.Section
type SectionLabel = ShowTypes.SectionLabel
type Curve = ShowTypes.Curve
type CueKind = ShowTypes.CueKind
type Reason = ShowTypes.Reason
type BeatMap = BeatMap.BeatMap

-- one cue: t in song seconds, its kind, and peak true only on a peak drop
export type Cue = { t: number, kind: CueKind, peak: boolean }

-- the derivation's values, which the venue adapter passes in from its own config; each mirrors a value of the venue's
-- cue-map rules (docs/detail-notes/eclipse-cues/README.md and the cue-map tools beside it)
export type CueParams = {
	-- energy share (the curve's units) a drop may sit under the highest drop and still be a peak: the cue maps'
	-- peak margin (tools/peaks.py MARGIN, there a share of the highest drop's level)
	peakMargin: number,
	-- the most peak drops a track has: the cue maps' peak count (Kit.ClubLife.CuePeaks)
	peakMax: number,
	-- energy share a burst's rise reaches at least: the cue-map picker's step (tools/pick.py STEP, a level ratio,
	-- converted to the energy curve's dB scale as trackanalysis's consts::step_db() over its ENERGY_SPAN_DB)
	burstRise: number,
	-- seconds each side of a burst the rise compares: the picker's step windows (tools/pick.py WIN, its far end)
	burstWindow: number,
	-- seconds a burst keeps from its drop section's start and from the previous burst: the reader's peak window
	-- (Kit.ClubLife.Client.CuePeakWindow, a burst's hold and cooldown)
	burstGap: number,
}

-- what a cue list lacks: reason when no cue could be made, bursts when no burst could be looked for, skipped how many
-- sections were left out for a non-finite beat
export type CueReport = { reason: Reason?, bursts: Reason?, skipped: number }

-- a section that starts cues: the kinds it starts, in order, and its place among the drop sections
export type SectionStart = { section: Section, kinds: { CueKind }, dropIndex: number }

-- a cue with the order it was made in, for the stable sort
type Made = { cue: Cue, seq: number }

-- a section's span in song seconds
type Span = { t0: number, t1: number }

-- the energy curve read for bursts: its sampling, its sample count, and the prefix sums of the known values and of the
-- unknown samples (non-finite or in a gap), so a window's mean is two lookups
type Samples = { start: number, hop: number, n: number, sum: { number }, unknown: { number } }

local Kind = ShowNames.CueKind
local Label = ShowNames.SectionLabel

-- energy is a share in [0, 1], as Energy reads the curve
local CALM = 0
local FULL = 1
-- every window spans at least one sample, so a burstWindow shorter than the hop still compares neighbours
local MIN_WINDOW_SAMPLES = 1
-- a track with any drop has at least this many peaks (the cue maps' rule)
local MIN_PEAKS = 1

local TrackCues = {}

local function validParams(p: CueParams): boolean
	for _, v in { p.peakMargin, p.peakMax, p.burstRise, p.burstWindow, p.burstGap } do
		if not BeatMap.isFinite(v) then
			return false
		end
	end
	return p.peakMargin >= 0 and p.peakMax >= 0 and p.burstRise >= 0 and p.burstGap >= 0 and p.burstWindow > 0
end

local function inGap(curve: Curve, time: number): boolean
	local gaps = curve.gaps
	if gaps == nil then
		return false
	end
	for _, gap in gaps do
		if time >= gap.startTime and time < gap.endTime then
			return true
		end
	end
	return false
end

-- the curve's prefix sums; nil when the curve is absent or its sampling isn't finite and positive
local function samplesOf(curve: Curve?): Samples?
	if curve == nil or not BeatMap.isFinite(curve.hop) or curve.hop <= 0 or not BeatMap.isFinite(curve.start) then
		return nil
	end
	local n = #curve.values
	local sum, unknown = table.create(n + 1, 0), table.create(n + 1, 0)
	for i, v in curve.values do
		local isKnown = BeatMap.isFinite(v) and not inGap(curve, curve.start + (i - 1) * curve.hop)
		sum[i + 1] = sum[i] + (if isKnown then math.clamp(v, CALM, FULL) else 0)
		unknown[i + 1] = unknown[i] + (if isKnown then 0 else 1)
	end
	return { start = curve.start, hop = curve.hop, n = n, sum = sum, unknown = unknown }
end

-- the mean of samples [a, b] (1-based, inclusive), nil when any is unknown
local function windowMean(s: Samples, a: number, b: number): number?
	if s.unknown[b + 1] - s.unknown[a] > 0 then
		return nil
	end
	return (s.sum[b + 1] - s.sum[a]) / (b - a + 1)
end

-- the rise at sample i over w samples each side, nil when a window leaves the curve or holds an unknown sample
local function riseAt(s: Samples, i: number, w: number): number?
	if i - w < 1 or i + w - 1 > s.n then
		return nil
	end
	local before, after = windowMean(s, i - w, i - 1), windowMean(s, i, i + w - 1)
	if before == nil or after == nil then
		return nil
	end
	return after - before
end

-- the burst times inside one drop section's span, appended to out
local function sectionBursts(s: Samples, span: Span, p: CueParams, out: { number })
	local w = math.max(MIN_WINDOW_SAMPLES, math.floor(p.burstWindow / s.hop))
	-- the samples whose two windows lie inside the span
	local first = math.ceil((span.t0 - s.start) / s.hop) + 1 + w
	local last = math.ceil((span.t1 - s.start) / s.hop) - w + 1
	local earliest = span.t0 + p.burstGap
	local bestTime: number?, bestRise = nil, -math.huge
	for i = math.max(first, 1), math.min(last, s.n) do
		local t = s.start + (i - 1) * s.hop
		local rise = riseAt(s, i, w)
		if rise ~= nil and rise >= p.burstRise and t >= earliest then
			if rise > bestRise then
				bestTime, bestRise = t, rise
			end
		elseif bestTime ~= nil then
			-- the run ended: its best sample is the burst, and the next must keep the gap from it
			table.insert(out, bestTime)
			earliest = bestTime + p.burstGap
			bestTime, bestRise = nil, -math.huge
		end
	end
	if bestTime ~= nil then
		table.insert(out, bestTime)
	end
end

-- the indices into drops of the peak drops: within the margin of the highest known energy, the cap kept
local function peakDrops(drops: { Section }, p: CueParams): { [number]: boolean }
	local peaks: { [number]: boolean } = {}
	if #drops == 0 then
		return peaks
	end
	local ranked: { number } = {}
	for i, s in drops do
		if s.energy ~= nil and BeatMap.isFinite(s.energy) then
			table.insert(ranked, i)
		end
	end
	if #ranked == 0 then
		peaks[1] = true
		return peaks
	end
	table.sort(ranked, function(a: number, b: number): boolean
		local ea, eb = drops[a].energy :: number, drops[b].energy :: number
		if ea ~= eb then
			return ea > eb
		end
		return a < b
	end)
	local highest = drops[ranked[1]].energy :: number
	local cap = math.max(MIN_PEAKS, math.floor(p.peakMax))
	for rank, i in ranked do
		if rank > cap or highest - (drops[i].energy :: number) > p.peakMargin then
			break
		end
		peaks[i] = true
	end
	return peaks
end

local function spanOf(map: BeatMap, s: Section): Span?
	local t0, t1 = BeatMap.timeAt(map, s.startBeat), BeatMap.timeAt(map, s.endBeat)
	if t0 == nil or t1 == nil then
		return nil
	end
	return { t0 = t0, t1 = t1 }
end

-- the sections with finite beats, ordered by start beat (equal starts in input order), and how many were left out for a
-- non-finite beat: they are dropped before the sort, so its comparator is a total order
local function sortedSections(sections: { Section }): ({ Section }, number)
	local order: { number } = {}
	for i, s in sections do
		if BeatMap.isFinite(s.startBeat) and BeatMap.isFinite(s.endBeat) then
			table.insert(order, i)
		end
	end
	table.sort(order, function(a: number, b: number): boolean
		local sa, sb = sections[a].startBeat, sections[b].startBeat
		if sa ~= sb then
			return sa < sb
		end
		return a < b
	end)
	local out: { Section } = table.create(#order)
	for i, k in order do
		out[i] = sections[k]
	end
	return out, #sections - #order
end

local function isLow(label: SectionLabel): boolean
	return label == Label.Breakdown or label == Label.Outro
end

-- the cue a section starts of its own, if any (a break comes from the low section's place in its run, not here)
local function ownKind(label: SectionLabel): CueKind?
	if label == Label.Drop then
		return Kind.Drop
	elseif label == Label.Build then
		return Kind.Build
	end
	return nil
end

local function sortMade(made: { Made }): { Cue }
	table.sort(made, function(a: Made, b: Made): boolean
		if a.cue.t ~= b.cue.t then
			return a.cue.t < b.cue.t
		end
		return a.seq < b.seq
	end)
	local cues: { Cue } = table.create(#made)
	for i, m in made do
		cues[i] = m.cue
	end
	return cues
end

function TrackCues.sectionStarts(sections: { Section }, map: BeatMap): ({ SectionStart }, number)
	local sorted, skipped = sortedSections(sections)
	local out: { SectionStart } = {}
	-- prevLow: the previous section is low; dropIndex: the section's place among the drops
	local prevLow, dropIndex = false, 0
	for _, s in sorted do
		local isDrop = s.label == Label.Drop
		dropIndex += if isDrop then 1 else 0
		local kind: CueKind? = ownKind(s.label)
		local ends = isLow(s.label) and not prevLow
		prevLow = isLow(s.label)
		if kind == nil and not ends then
			continue
		end
		if spanOf(map, s) == nil then
			skipped += 1
			continue
		end
		local kinds: { CueKind } = {}
		if ends then
			table.insert(kinds, Kind.Break)
		end
		if kind ~= nil then
			table.insert(kinds, kind)
		end
		table.insert(out, { section = s, kinds = kinds, dropIndex = dropIndex })
	end
	return out, skipped
end

function TrackCues.fromAnalysis(analysis: TrackAnalysis, params: CueParams): ({ Cue }, CueReport)
	local mapped = BeatMap.fromAnalysis(analysis)
	if not mapped.ok or mapped.value == nil or not validParams(params) then
		return {}, { reason = ShowNames.Reason.InvalidInput, bursts = nil, skipped = 0 }
	end
	local map = mapped.value
	local samples = samplesOf(analysis.curves[ShowNames.Curve.Energy])
	local sections = sortedSections(analysis.sections)
	local drops: { Section } = {}
	for _, s in sections do
		if s.label == Label.Drop then
			table.insert(drops, s)
		end
	end
	local peaks = peakDrops(drops, params)
	local made: { Made } = {}
	local function add(t: number, kind: CueKind, peak: boolean)
		table.insert(made, { cue = { t = t, kind = kind, peak = peak }, seq = #made + 1 })
	end
	local starts, skipped = TrackCues.sectionStarts(analysis.sections, map)
	for _, start in starts do
		local s = start.section
		-- sectionStarts keeps only the sections the map times, so this is never nil
		local span = spanOf(map, s)
		if span == nil then
			continue
		end
		for _, kind: CueKind in start.kinds do
			add(span.t0, kind, kind == Kind.Drop and peaks[start.dropIndex] == true)
		end
		if s.label == Label.Drop and samples ~= nil then
			local times: { number } = {}
			sectionBursts(samples, span, params, times)
			for _, t in times do
				add(t, Kind.Burst, false)
			end
		end
	end
	local report: CueReport =
		{ reason = nil, bursts = if samples == nil then ShowNames.Reason.Unknown else nil, skipped = skipped }
	return sortMade(made), report
end

return table.freeze(TrackCues)
