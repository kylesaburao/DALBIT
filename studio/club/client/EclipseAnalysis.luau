--!strict
-- ECLIPSE's interim track analysis (brief 41 item 14: "before the analysis lands, use today's cue maps and tempo
-- through the same contract"): one track's ShowTypes.TrackAnalysis from its cue map (Kit.ClubLife.Cues) and its tempo
-- (Kit.ClubLife.Tempo), read by today's rules, for the shadow run and BASELINE's scan energy until the logged analysis
-- (Show/TrackData) replaces it. Pure Luau, no Roblox API and no Kit: the caller passes the values in.
--   EclipseAnalysis.fromCues(key, tempo, cueMap, duration, cfg) -> (TrackAnalysis, { string })
--     key        the track's Kit.Sound.Assets key, the analysis's key
--     tempo      its BPM, nil when it has none
--     cueMap     its cue map string (ClubCues' form), nil or "" for none
--     duration   its length in seconds (the AudioPlayer's TimeLength)
--     cfg        the Config below, from Kit.ClubLife.Rave (BarBeats, PhraseBeats, RampBeats: RaveRig's own) and
--                Kit.ClubLife.Show (Energy, CueConfidence, AnalysisRevision)
--   It returns the analysis and the map's entries ClubCues.parse could not read (the caller warns on them).
--   - beats: a knot every 60/tempo seconds (the musical beat, never halved for the flash cap: I04), placed so beat 0
--     lands on RaveClock.anchor (the map's first drop, else 0), as RaveRig's grid b = (pos - anchor) / beatLen. The
--     knots run from the last at or before 0 to the first at or after duration, so firstBeat is 0 or negative.
--   - downbeats and phrases: every beat number on the knots that is a whole multiple of barBeats and of phraseBeats,
--     counted from the anchor (negatives too) as RaveRig counts its phrases.
--   - sections: RaveSection.section's own section, tiling [firstBeat, last knot's beat). It is read between
--     consecutive boundaries (every cue's time, and RampBeats before each drop, where a build may start), and each
--     run of one section (the same section, drop and peak, and for a build the same ramp) is one Section. So a burst
--     inside a drop starts a new drop section, as it restarts the drop today; a break or a build cue that moves a
--     build's start starts a new build; a second break or a burst RaveSection leaves out (one in a break) continues
--     the section it falls in. drop -> Drop (energy Peak when RaveSection's peak is set, else Drop), build -> Build,
--     break -> Breakdown, main (only before the first drop or break) -> Main (energy Main). Boundaries sit at the
--     cues' own times, so a section's beats may be fractional.
--   - unknowns (I08): curves are all nil with missing[curve] = Reason.Unknown. A track with no map has one Unknown
--     section with nil energy (calm), confidence EclipseAnalysis.NoConfidence and Reason.Unknown, and the analysis's
--     confidence is nil with Reason.Unknown. A track with no tempo has no beats, so no beat numbers either: beats,
--     downbeats, phrases and sections are empty, firstBeat 0 and the reason Unknown (BeatMap.fromAnalysis refuses
--     it). A tempo or duration that isn't a positive finite number is the same with Reason.InvalidInput, and
--     duration 0 when it isn't finite.
--   EclipseAnalysis.steady(key, tempo, duration, cfg) -> TrackAnalysis
--     the analysis of a track with no logged analysis (brief 41 item 18): fromCues' grid for no cue map (beat 0 at
--     0) at tempo, under one Unknown section over the whole grid whose energy is cfg.energy.Main (the default
--     energy), confidence EclipseAnalysis.NoConfidence and Reason.Unknown; the analysis's confidence nil with
--     Reason.Unknown. A tempo or duration that isn't a positive finite number gives fromCues' beatless analysis with
--     Reason.InvalidInput.
--   EclipseAnalysis.NoConfidence: the confidence an Unknown section carries (Section.confidence is required)
-- Requires ClubCues, RaveClock, RaveSection and RaveNames (pure) and Show/ShowTypes and Show/ShowNames.
-- Test: studio/club/tests/show/eclipse_analysis.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.EclipseAnalysis. Mirror of studio/club/client/EclipseAnalysis.luau.
local ShowTypes = require("./Show/ShowTypes")
local ShowNames = require("./Show/ShowNames")
local ClubCues = require("./ClubCues")
local RaveClock = require("./RaveClock")
local RaveSection = require("./RaveSection")
local N = require("./RaveNames")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Section = ShowTypes.Section
type SectionLabel = ShowTypes.SectionLabel
type CurveName = ShowTypes.CurveName
type Reason = ShowTypes.Reason
type Cue = RaveClock.Cue

-- each section's energy by RaveSection's section (Kit.ClubLife.Show.Energy)
export type Energy = { Peak: number, Drop: number, Build: number, Main: number, Break: number }

export type Config = {
	barBeats: number,
	phraseBeats: number,
	rampBeats: number,
	energy: Energy,
	confidence: number,
	revision: number,
}

-- a section's confidence when nothing about it is known (Section.confidence is a required number)
local NO_CONFIDENCE = 0
-- seconds: two boundaries closer than this are one (a drop's ramp start can land on a cue's time within
-- rounding), and two builds whose lengths differ by under this (in seconds) are one ramp
local TIME_EPS = 1e-6
-- RaveClock.tempoBeat's rate cap that never halves the beat, so it gives 60/BPM exactly
local NO_RATE_CAP = math.huge

local EclipseAnalysis = {}

-- the confidence an Unknown section carries
EclipseAnalysis.NoConfidence = NO_CONFIDENCE

local function isFinite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

local function missingCurves(): { [CurveName]: Reason }
	local unknown: Reason = ShowNames.Reason.Unknown
	local missing: { [CurveName]: Reason } = {}
	missing[ShowNames.Curve.Rms] = unknown
	missing[ShowNames.Curve.Bass] = unknown
	missing[ShowNames.Curve.Mid] = unknown
	missing[ShowNames.Curve.High] = unknown
	return table.freeze(missing)
end

-- an analysis with no beats: reason says why
local function beatless(key: string, duration: number, cfg: Config, reason: Reason): TrackAnalysis
	return table.freeze({
		key = key,
		revision = cfg.revision,
		duration = if isFinite(duration) then duration else 0,
		beats = table.freeze({}),
		firstBeat = 0,
		downbeats = table.freeze({}),
		phrases = table.freeze({}),
		sections = table.freeze({}),
		curves = table.freeze({}),
		missing = missingCurves(),
		confidence = nil,
		reason = reason,
	})
end

-- the beat numbers k in [first, last] with k a whole multiple of every
local function multiples(first: number, last: number, every: number): { number }
	local out = {}
	for k = first, last do
		if k % every == 0 then
			table.insert(out, k)
		end
	end
	return table.freeze(out)
end

-- the grid's first and last beat numbers: the last knot at or before 0 and the first at or after duration, at least
-- one beat apart
local function gridSpan(anchor: number, beatLen: number, duration: number): (number, number)
	local first = -math.ceil(anchor / beatLen)
	while anchor + first * beatLen > 0 do
		first -= 1
	end
	local last = math.max(math.ceil((duration - anchor) / beatLen), first + 1)
	while anchor + last * beatLen < duration do
		last += 1
	end
	return first, last
end

-- the times strictly inside (from, to) where RaveSection's section can change, sorted and merged within TIME_EPS:
-- every cue's time and rampBeats beats before each drop (a build starts at one of them: a build cue, the break or
-- drop before it, or its ramp before the drop). Not every one is a change; mappedSections merges the runs.
local function boundaries(cues: { Cue }, beatLen: number, rampBeats: number, from: number, to: number): { number }
	local times: { number } = {}
	for _, c in cues do
		table.insert(times, c.t)
		if c.kind == N.CUE.DROP then
			table.insert(times, c.t - rampBeats * beatLen)
		end
	end
	table.sort(times)
	local out: { number } = {}
	local prev = from
	for _, t in times do
		if t - prev >= TIME_EPS and to - t >= TIME_EPS then
			table.insert(out, t)
			prev = t
		end
	end
	return out
end

-- a section the analysis can't tell: no label, no confidence, and energy (nil: none, calm)
local function unknownSection(startBeat: number, endBeat: number, energy: number?): Section
	local s: Section = {
		startBeat = startBeat,
		endBeat = endBeat,
		label = ShowNames.SectionLabel.Unknown,
		energy = energy,
		confidence = NO_CONFIDENCE,
		reason = ShowNames.Reason.Unknown,
	}
	return table.freeze(s)
end

-- a section read from the cue map: its label, its energy and the map's confidence
local function known(startBeat: number, endBeat: number, label: SectionLabel, energy: number, cfg: Config): Section
	local s: Section = {
		startBeat = startBeat,
		endBeat = endBeat,
		label = label,
		energy = energy,
		confidence = cfg.confidence,
		reason = nil,
	}
	return table.freeze(s)
end

-- sec as a Section over [startBeat, endBeat): its label and its energy (cfg.energy); Unknown for a section name
-- RaveSection doesn't give
local function asSection(sec: RaveSection.Section, startBeat: number, endBeat: number, cfg: Config): Section
	local e = cfg.energy
	if sec.section == N.DROP then
		return known(startBeat, endBeat, ShowNames.SectionLabel.Drop, if sec.peak then e.Peak else e.Drop, cfg)
	elseif sec.section == N.BUILD then
		return known(startBeat, endBeat, ShowNames.SectionLabel.Build, e.Build, cfg)
	elseif sec.section == N.BREAK then
		return known(startBeat, endBeat, ShowNames.SectionLabel.Breakdown, e.Break, cfg)
	elseif sec.section == N.MAIN then
		return known(startBeat, endBeat, ShowNames.SectionLabel.Main, e.Main, cfg)
	end
	return unknownSection(startBeat, endBeat, nil)
end

-- a and b are one run of a section: the same section, drop and peak, and for a build the same ramp (a build cue or a
-- break moves its start, so the ramp restarts); a second break, or a burst RaveSection leaves out, continues it
local function sameRun(a: RaveSection.Section, b: RaveSection.Section, beatLen: number): boolean
	return a.section == b.section
		and a.dropAt == b.dropAt
		and a.peak == b.peak
		and (a.section ~= N.BUILD or math.abs(a.buildBeats - b.buildBeats) * beatLen < TIME_EPS)
end

-- the sections tiling [first, last] beats from the cues (beat b at time anchor + b * beatLen): RaveSection's section
-- read at the middle of each interval between boundaries (it holds across one), each run of one section a Section
local function mappedSections(cues: { Cue }, anchor: number, beatLen: number, first: number, last: number, cfg: Config)
	local fromT, toT = anchor + first * beatLen, anchor + last * beatLen
	local starts = { fromT }
	for _, t in boundaries(cues, beatLen, cfg.rampBeats, fromT, toT) do
		table.insert(starts, t)
	end
	local runs: { RaveSection.Section }, runStarts: { number } = {}, {}
	for i, t in starts do
		local sec = RaveSection.newSection()
		local nextT = if i < #starts then starts[i + 1] else toT
		RaveSection.section(sec, cues, (t + nextT) / 2, beatLen, cfg.rampBeats)
		if #runs == 0 or not sameRun(runs[#runs], sec, beatLen) then
			table.insert(runs, sec)
			table.insert(runStarts, t)
		end
	end
	local sections: { Section } = {}
	for i, sec in runs do
		local startBeat = if i == 1 then first else (runStarts[i] - anchor) / beatLen
		local endBeat = if i == #runs then last else (runStarts[i + 1] - anchor) / beatLen
		table.insert(sections, asSection(sec, startBeat, endBeat, cfg))
	end
	return sections
end

-- the analysis on a tempo grid from the cues (none: one Unknown section at unmapped energy); tempo and duration
-- positive and finite
local function gridded(
	key: string,
	tempo: number,
	cues: { Cue },
	duration: number,
	cfg: Config,
	unmapped: number?
): TrackAnalysis
	local beatLen = RaveClock.tempoBeat(tempo, NO_RATE_CAP)
	local anchor = RaveClock.anchor(cues)
	local first, last = gridSpan(anchor, beatLen, duration)
	local beats = table.create(last - first + 1)
	for k = first, last do
		table.insert(beats, anchor + k * beatLen)
	end
	local mapped = #cues > 0
	local sections: { Section }
	if mapped then
		sections = mappedSections(cues, anchor, beatLen, first, last, cfg)
	else
		sections = { unknownSection(first, last, unmapped) }
	end
	local analysis: TrackAnalysis = {
		key = key,
		revision = cfg.revision,
		duration = duration,
		beats = table.freeze(beats),
		firstBeat = first,
		downbeats = multiples(first, last, cfg.barBeats),
		phrases = multiples(first, last, cfg.phraseBeats),
		sections = table.freeze(sections),
		curves = table.freeze({}),
		missing = missingCurves(),
		confidence = if mapped then cfg.confidence else nil,
		reason = if mapped then nil else ShowNames.Reason.Unknown,
	}
	return table.freeze(analysis)
end

local function positive(x: number): boolean
	return isFinite(x) and x > 0
end

function EclipseAnalysis.fromCues(
	key: string,
	tempo: number?,
	cueMap: string?,
	duration: number,
	cfg: Config
): (TrackAnalysis, { string })
	local cues, bad = ClubCues.parse(cueMap)
	if tempo == nil then
		return beatless(key, duration, cfg, ShowNames.Reason.Unknown), bad
	end
	if not positive(tempo) or not positive(duration) then
		return beatless(key, duration, cfg, ShowNames.Reason.InvalidInput), bad
	end
	return gridded(key, tempo, cues, duration, cfg, nil), bad
end

function EclipseAnalysis.steady(key: string, tempo: number, duration: number, cfg: Config): TrackAnalysis
	if not positive(tempo) or not positive(duration) then
		return beatless(key, duration, cfg, ShowNames.Reason.InvalidInput)
	end
	return gridded(key, tempo, {}, duration, cfg, cfg.energy.Main)
end

return table.freeze(EclipseAnalysis)
