--!strict
-- Offline tests for DropFallback (studio/club/client/Show/DropFallback.luau), a track with no detected drop using its
-- loudest section as the drop: on a synthetic track with no drop, its loudest section (the highest Section.energy)
-- becomes the one drop that TrackCues' cues, SceneRules' drop phrases and Semantic's section and peak events all see;
-- a track with a drop is returned unchanged; ties go to the earlier section; unknown energies and Unknown sections
-- never become the drop; the input is never changed. Then TrackData: every track has a drop, and the four tracks with
-- no detected drop (brief 42 answer 143) each have exactly one, at their loudest section. Run from the repo root:
--     luau studio/club/tests/show/dropfallback.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The synthetic track
-- and the params are the tests' own small values, so the expectations don't move when a venue is tuned.
local Beat = require("../../client/Show/Beat")
local BeatMap = require("../../client/Show/BeatMap")
local DropFallback = require("../../client/Show/DropFallback")
local RoomNames = require("../../client/Show/RoomNames")
local SceneRules = require("../../client/Show/SceneRules")
local Semantic = require("../../client/Show/Semantic")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackCues = require("../../client/Show/TrackCues")
local TrackData = require("../../client/Show/TrackData")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Section = ShowTypes.Section
type SectionLabel = ShowTypes.SectionLabel
type SetKind = ShowTypes.SetKind
type Cue = TrackCues.Cue
type CueParams = TrackCues.CueParams

local Label = ShowNames.SectionLabel
local Kind = ShowNames.CueKind
local SemanticKind = RoomNames.SemanticKind

-- the synthetic track: one beat every BEAT seconds from 0 to LAST_BEAT, bars of PER_BAR beats, phrases every PHRASE
local BEAT = 0.5
local LAST_BEAT = 64
local PER_BAR = 4
local PHRASE = 16
-- the comparison tolerance for times: the grid is exact in binary, so only rounding remains
local EPS = 1e-9

-- the tests' cue params: a wide margin so the lone drop is a peak; no energy curve, so the burst values are unused
local PARAMS: CueParams = table.freeze({
	peakMargin = 0.1,
	peakMax = 2,
	burstRise = 0.1,
	burstWindow = 1,
	burstGap = 4,
})

-- the tests' Semantic params
local SEMANTIC_PARAMS = table.freeze({ energyStep = 0.25, maxLate = 0.5 })

-- the four logged tracks with no detected drop (brief 42 answer 143)
local NO_DROP_KEYS = { "StadiumCelestialDance", "StadiumLegendaryHardstyle", "StadiumRave", "StadiumUndergroundRave" }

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

local function sec(startBeat: number, endBeat: number, label: SectionLabel, energy: number?): Section
	return { startBeat = startBeat, endBeat = endBeat, label = label, energy = energy, confidence = 1 }
end

-- no drop: the loudest is beats [24, 40) at 0.6, tied with [40, 56), so the earlier wins
local function noDropSections(): { Section }
	return {
		sec(0, 8, Label.Intro, 0.2),
		sec(8, 24, Label.Main, 0.4),
		sec(24, 40, Label.Main, 0.6),
		sec(40, 56, Label.Main, 0.6),
		sec(56, 64, Label.Outro, 0.1),
	}
end
local LOUDEST = 3

local function analysisOf(sections: { Section }): TrackAnalysis
	local beats, bars, phrases = {}, {}, {}
	for b = 0, LAST_BEAT do
		table.insert(beats, b * BEAT)
	end
	for b = PER_BAR, LAST_BEAT, PER_BAR do
		table.insert(bars, b)
	end
	for b = 0, LAST_BEAT - 1, PHRASE do
		table.insert(phrases, b)
	end
	return {
		key = "dropfallback-test",
		revision = 1,
		duration = LAST_BEAT * BEAT,
		beats = beats,
		firstBeat = 0,
		downbeats = bars,
		phrases = phrases,
		sections = sections,
		curves = {},
		missing = {},
	}
end

-- the synthetic track with no drop, the fallback applied as TrackData's add applies it
local function fallbackTrack(): TrackAnalysis
	local a = analysisOf(noDropSections())
	a.sections = DropFallback.apply(a.sections)
	return a
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= EPS
end

test("no drop: the loudest section becomes the drop, the earlier on a tie, the rest the input's own", function()
	local input = noDropSections()
	table.freeze(input)
	local out, index = DropFallback.apply(input)
	check(index == LOUDEST, "index " .. tostring(index))
	check(out ~= input, "a new array")
	check(#out == #input, "same length")
	for i, s in out do
		if i == LOUDEST then
			check(s.label == Label.Drop, "loudest labelled drop")
			check(s.startBeat == 24 and s.endBeat == 40 and s.energy == 0.6, "bounds and energy kept")
			check(s.confidence == input[i].confidence and s.reason == input[i].reason, "confidence and reason kept")
			check(table.isfrozen(s), "the copy is frozen")
		else
			check(s == input[i], "entry " .. i .. " is the input's own")
		end
	end
	check(input[LOUDEST].label == Label.Main, "the input unchanged")
end)

test("a track with a drop is returned unchanged", function()
	local input = noDropSections()
	input[2] = sec(8, 24, Label.Drop, 0.4)
	local out, index = DropFallback.apply(input)
	check(out == input and index == nil, "the input itself and nil")
	check(input[LOUDEST].label == Label.Main, "the loudest stays main")
end)

test("unknown energy, non-finite energy and Unknown sections never become the drop", function()
	local input = {
		sec(0, 16, Label.Main, nil),
		sec(16, 32, Label.Unknown, 0.9),
		sec(32, 48, Label.Main, 0 / 0),
		sec(48, 64, Label.Main, 0.3),
	}
	local out, index = DropFallback.apply(input)
	check(index == 4 and out[4].label == Label.Drop, "the only known section is the drop")
	local none, noIndex = DropFallback.apply({ sec(0, 32, Label.Main, nil), sec(32, 64, Label.Unknown, 0.9) })
	check(noIndex == nil and none[1].label == Label.Main and none[2].label == Label.Unknown, "nothing to choose")
	local empty, emptyIndex = DropFallback.apply({})
	check(emptyIndex == nil and #empty == 0, "no sections")
end)

test("TrackCues: one drop cue at the loudest section, a peak, then its break", function()
	local cues, report = TrackCues.fromAnalysis(fallbackTrack(), PARAMS)
	check(report.reason == nil and report.skipped == 0, "report")
	local drops, breaks = {}, {}
	for _, c in cues do
		if c.kind == Kind.Drop then
			table.insert(drops, c)
		elseif c.kind == Kind.Break then
			table.insert(breaks, c)
		end
	end
	check(#drops == 1 and near(drops[1].t, 24 * BEAT) and drops[1].peak, "one peak drop at beat 24")
	check(#breaks == 1 and near(breaks[1].t, 40 * BEAT), "one break at beat 40")
	local plain = TrackCues.fromAnalysis(analysisOf(noDropSections()), PARAMS)
	for _, c in plain do
		check(c.kind ~= Kind.Drop, "without the fallback the track has no drop")
	end
end)

test("SceneRules: the loudest section's phrase is the one drop phrase", function()
	local a = fallbackTrack()
	local mapped = BeatMap.fromAnalysis(a)
	check(mapped.ok, "beat map")
	if not mapped.ok then
		return
	end
	local spans = { { 0, 8 }, { 8, 24 }, { 24, 40 }, { 40, 56 }, { 56, 64 } }
	local set: SetKind = ShowNames.SetKind.Club
	local sets, isDrop = SceneRules.labelSets(a, spans, mapped.value, set)
	for k in spans do
		check(isDrop[k] == (k == LOUDEST), "span " .. k .. " drop " .. tostring(isDrop[k]))
	end
	check(sets[LOUDEST] == SceneRules.DROPS[set], "the drop phrase plays the drop set")
	check(sets[LOUDEST + 1] == SceneRules.BREAKS, "the phrase after it is a break")
end)

test("Semantic: the drop section event and one selected major peak at the loudest section", function()
	local a = fallbackTrack()
	local clock = Beat.build(a, PER_BAR)
	check(clock.ok, "clock")
	if not clock.ok then
		return
	end
	local cues: { Cue } = TrackCues.fromAnalysis(a, PARAMS)
	local outcome = Semantic.build({ analysis = a, clock = clock.value, cues = cues, params = SEMANTIC_PARAMS })
	check(outcome.ok, "build")
	if not outcome.ok then
		return
	end
	local dropSections, peaks = 0, {}
	for _, e in Semantic.events(outcome.value) do
		if e.kind == SemanticKind.Section and e.section == Label.Drop then
			dropSections += 1
			check(e.beat == 24, "drop section at beat 24")
		elseif e.kind == SemanticKind.Peak then
			table.insert(peaks, e)
		end
	end
	check(dropSections == 1, "one drop section event")
	check(#peaks == 1 and peaks[1].major == true and peaks[1].selected == true, "one selected major peak")
	check(near(peaks[1].time, 24 * BEAT), "the peak at beat 24")
end)

-- the index of the highest-energy section, the earlier on a tie (the test's own reading of the rule)
local function loudestOf(sections: { Section }): number?
	local best: number? = nil
	for i, s in sections do
		local e = s.energy
		if e ~= nil and s.label ~= Label.Unknown then
			local b = if best ~= nil then sections[best] else nil
			if b == nil or e > (b.energy :: number) or (e == b.energy and s.startBeat < b.startBeat) then
				best = i
			end
		end
	end
	return best
end

test("TrackData: every track has a drop; the four with none detected have one, at their loudest section", function()
	for key, a in TrackData do
		local drops = 0
		for _, s in a.sections do
			drops += if s.label == Label.Drop then 1 else 0
		end
		check(drops >= 1, key .. ": no drop")
	end
	for _, key in NO_DROP_KEYS do
		local a = TrackData[key]
		check(a ~= nil, key .. ": no analysis")
		local best = loudestOf(a.sections)
		check(best ~= nil, key .. ": no known energy")
		for i, s in a.sections do
			check((s.label == Label.Drop) == (i == best), key .. ": section " .. i .. " is " .. s.label)
		end
		local s = a.sections[best :: number]
		print(
			string.format(
				"      %-28s drop beats [%d, %d) energy %.3f",
				key,
				s.startBeat,
				s.endBeat,
				s.energy :: number
			)
		)
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " drop fallback test(s) failed: " .. table.concat(failed, "; "))
end
