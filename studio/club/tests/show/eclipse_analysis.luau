--!strict
-- Offline tests for ECLIPSE's interim track analysis (studio/club/client/EclipseAnalysis.luau) on Kit's real cue maps
-- and tempos: a hard track (EclipseHardstyle), two club tracks (EclipseTechnoPulse, with bursts, and MusicEclipse,
-- ending on two breaks), each track's beat spacing and coverage, the anchor as beat 0, a downbeat and a phrase start,
-- RaveRig's own beat numbers, the sections tiling the beats in Hardstyle's expected order, every section's label and
-- energy against ClubRave.section (the module RaveRig reads its sections from) at sampled times, the unknowns' Reasons,
-- and b2's validator (Show/BeatMap.fromAnalysis); and the same tracks with no map and with no tempo. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/eclipse_analysis.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs. It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
local EclipseAnalysis = require("../../client/EclipseAnalysis")
local ClubRave = require("../../client/ClubRave")
local ClubCues = require("../../client/ClubCues")
local BeatMap = require("../../client/Show/BeatMap")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type TrackAnalysis = ShowTypes.TrackAnalysis
type Section = ShowTypes.Section

-- the tracks' lengths, the AudioPlayer's TimeLength as docs/detail-notes/eclipse-cues/cues.md records each (Kit holds
-- no lengths: at runtime the adapter passes the playing track's)
local HARD, CLUB, CLUB_ENDING = "EclipseHardstyle", "EclipseTechnoPulse", "MusicEclipse"
local LENGTH: { [string]: number } = { [HARD] = 127.56, [CLUB] = 300.36, [CLUB_ENDING] = 227.88 }
-- seconds between the label checks' samples: finer than any section (the shortest runs are a few tenths)
local SAMPLE_STEP = 0.05
-- seconds inside a section's edge at which its first and last moments are checked
local EDGE = 1e-4
-- seconds between the beat-number checks' samples: off the beat grid, so they land all through each beat
local BEAT_SAMPLE_STEP = 0.35
local TOL = 1e-9
-- seconds: a time computed back from beat numbers against a cue's own time (a few hundred beats' rounding)
local TOL_TIME = 1e-6
local SECONDS_PER_MINUTE = 60

local cfg: EclipseAnalysis.Config = {
	barBeats = Kit.ClubLife.Rave.BarBeats,
	phraseBeats = Kit.ClubLife.Rave.PhraseBeats,
	rampBeats = Kit.ClubLife.Rave.RampBeats,
	energy = Kit.ClubLife.Show.Energy,
	confidence = Kit.ClubLife.Show.CueConfidence,
	revision = Kit.ClubLife.Show.AnalysisRevision,
}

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

local function near(a: number, b: number, tol: number, what: string)
	if math.abs(a - b) > tol then
		error(string.format("%s: expected %.9f, got %.9f", what, b, a), 2)
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function analysis(key: string, withMap: boolean, withTempo: boolean): (TrackAnalysis, { string })
	local tempo: number? = if withTempo then Kit.ClubLife.Tempo[key] else nil
	local map: string? = if withMap then Kit.ClubLife.Cues[key] else nil
	return EclipseAnalysis.fromCues(key, tempo, map, LENGTH[key], cfg)
end

-- RaveRig's beat length (RaveClock.tempoBeat at the flash cap) and its anchor, from Kit and the map
local function raveClock(key: string): (number, number, { ClubRave.Cue })
	local cues = ClubCues.parse(Kit.ClubLife.Cues[key])
	return ClubRave.tempoBeat(Kit.ClubLife.Tempo[key], Kit.Detail.FLASH_MAX_RATE), ClubRave.anchor(cues), cues
end

-- the section holding beat b ([startBeat, endBeat), the last one closed)
local function sectionAt(a: TrackAnalysis, b: number): Section?
	for i, s in a.sections do
		if b >= s.startBeat and (b < s.endBeat or (i == #a.sections and b <= s.endBeat)) then
			return s
		end
	end
	return nil
end

-- what today's RaveRig reads at pos: the label and the energy its section maps to
local function expected(cues: { ClubRave.Cue }, pos: number, beatLen: number): (string, number)
	local sec = ClubRave.newSection()
	ClubRave.section(sec, cues, pos, beatLen, Kit.ClubLife.Rave.RampBeats)
	local e = Kit.ClubLife.Show.Energy
	if sec.section == ClubRave.DROP then
		return ShowNames.SectionLabel.Drop, if sec.peak then e.Peak else e.Drop
	elseif sec.section == ClubRave.BUILD then
		return ShowNames.SectionLabel.Build, e.Build
	elseif sec.section == ClubRave.BREAK then
		return ShowNames.SectionLabel.Breakdown, e.Break
	end
	return ShowNames.SectionLabel.Intro, e.Main
end

local function checkLabelAt(a: TrackAnalysis, cues: { ClubRave.Cue }, pos: number, beatLen: number, anchor: number)
	local s = sectionAt(a, (pos - anchor) / beatLen)
	assert(s ~= nil, a.key .. ": no section at " .. pos)
	local label, energy = expected(cues, pos, beatLen)
	eq(s.label, label, a.key .. " label at " .. pos)
	eq(s.energy, energy, a.key .. " energy at " .. pos)
	eq(s.confidence, Kit.ClubLife.Show.CueConfidence, a.key .. " confidence at " .. pos)
	eq(s.reason, nil, a.key .. " reason at " .. pos)
end

-- beat numbers on the knots, every `every` from the anchor, from the first to the last that fit
local function checkGrid(a: TrackAnalysis, name: string, beats: { number }, every: number)
	local lastBeat = a.firstBeat + #a.beats - 1
	local what = a.key .. " " .. name
	assert(#beats > 0, what .. ": none")
	assert(beats[1] - every < a.firstBeat and beats[#beats] + every > lastBeat, what .. ": ends")
	for i, b in beats do
		eq(b % every, 0, what .. " " .. i .. " not on the grid")
		assert(b >= a.firstBeat and b <= lastBeat, what .. " " .. i .. ": off the knots")
		if i > 1 then
			eq(b - beats[i - 1], every, what .. " " .. i .. " spacing")
		end
	end
end

local function missingAllUnknown(a: TrackAnalysis)
	eq(a.curves.rms, nil, a.key .. " rms curve")
	eq(a.curves.bass, nil, a.key .. " bass curve")
	eq(a.curves.mid, nil, a.key .. " mid curve")
	eq(a.curves.high, nil, a.key .. " high curve")
	eq(a.missing[ShowNames.Curve.Rms], ShowNames.Reason.Unknown, a.key .. " rms's reason")
	eq(a.missing[ShowNames.Curve.Bass], ShowNames.Reason.Unknown, a.key .. " bass's reason")
	eq(a.missing[ShowNames.Curve.Mid], ShowNames.Reason.Unknown, a.key .. " mid's reason")
	eq(a.missing[ShowNames.Curve.High], ShowNames.Reason.Unknown, a.key .. " high's reason")
end

test("the tracks: one hard, two club, each with a cue map and a tempo", function()
	assert(table.find(Kit.Sound.Party.Eclipse, HARD) ~= nil, HARD .. ": not a hard track")
	assert(table.find(Kit.Sound.Playlists.Eclipse, CLUB) ~= nil, CLUB .. ": not a club track")
	assert(table.find(Kit.Sound.Playlists.Eclipse, CLUB_ENDING) ~= nil, CLUB_ENDING .. ": not a club track")
	for key in LENGTH do
		assert(Kit.Sound.Assets[key] ~= nil, key .. ": not a Kit.Sound.Assets key")
		assert(Kit.ClubLife.Cues[key] ~= nil and Kit.ClubLife.Tempo[key] ~= nil, key .. ": no cue map or tempo")
	end
end)

for key in LENGTH do
	test(key .. ": reads every entry, key, revision, duration, confidence; b2's BeatMap accepts it", function()
		local a, bad = analysis(key, true, true)
		eq(#bad, 0, key .. " unread entries")
		eq(a.key, key, "key")
		eq(a.revision, Kit.ClubLife.Show.AnalysisRevision, "revision")
		eq(a.duration, LENGTH[key], "duration")
		eq(a.confidence, Kit.ClubLife.Show.CueConfidence, "confidence")
		eq(a.reason, nil, "reason")
		assert(BeatMap.fromAnalysis(a).ok, key .. ": BeatMap.fromAnalysis refused it")
		assert(table.isfrozen(a) and table.isfrozen(a.beats) and table.isfrozen(a.sections), key .. ": not frozen")
	end)

	test(key .. ": a beat every 60/BPM (RaveRig's beat), covering 0..duration", function()
		local a = analysis(key, true, true)
		local beatLen = SECONDS_PER_MINUTE / Kit.ClubLife.Tempo[key]
		local raveLen = raveClock(key)
		near(raveLen, beatLen, TOL, key .. " RaveRig's beat at today's tempo")
		for i = 2, #a.beats do
			near(a.beats[i] - a.beats[i - 1], beatLen, TOL, key .. " beat " .. i)
		end
		assert(a.beats[1] <= 0 and a.beats[1] > -beatLen, key .. ": first knot not the last at or before 0")
		local lastT = a.beats[#a.beats]
		assert(lastT >= a.duration and lastT < a.duration + beatLen, key .. ": last knot not the first past the end")
		assert(a.firstBeat <= 0 and a.firstBeat % 1 == 0, key .. ": firstBeat not a whole beat at or under 0")
	end)

	test(key .. ": the anchor (first drop) is beat 0, a downbeat and a phrase start; RaveRig's beat numbers", function()
		local a = analysis(key, true, true)
		local raveLen, anchor, cues = raveClock(key)
		local firstDrop: number? = nil
		for _, c in cues do
			if firstDrop == nil and c.kind == ClubCues.KIND.drop then
				firstDrop = c.t
			end
		end
		eq(anchor, firstDrop, key .. " anchor")
		near(a.beats[1 - a.firstBeat], anchor, TOL, key .. " beat 0's time")
		assert(table.find(a.downbeats, 0) ~= nil, key .. ": beat 0 not a downbeat")
		assert(table.find(a.phrases, 0) ~= nil, key .. ": beat 0 not a phrase start")
		local map = BeatMap.fromAnalysis(a)
		assert(map.ok, key .. ": no beat map")
		local t = 0
		while t <= a.duration do
			local b = BeatMap.beatAt(map.value, t)
			assert(b ~= nil, "beatAt nil")
			near(b, (t - anchor) / raveLen, TOL_TIME / raveLen, key .. " beat at " .. t)
			t += BEAT_SAMPLE_STEP
		end
	end)

	test(key .. ": downbeats every bar, phrases every phrase, counted from the anchor", function()
		local a = analysis(key, true, true)
		checkGrid(a, "downbeats", a.downbeats, cfg.barBeats)
		checkGrid(a, "phrases", a.phrases, cfg.phraseBeats)
	end)

	test(key .. ": sections tile the beats, each a run of one section", function()
		local a = analysis(key, true, true)
		assert(#a.sections > 1, key .. ": one section")
		eq(a.sections[1].startBeat, a.firstBeat, key .. " first section's start")
		eq(a.sections[#a.sections].endBeat, a.firstBeat + #a.beats - 1, key .. " last section's end")
		for i, s in a.sections do
			assert(s.endBeat > s.startBeat, key .. " section " .. i .. ": empty")
			assert(table.isfrozen(s), key .. " section " .. i .. ": not frozen")
			if i > 1 then
				eq(s.startBeat, a.sections[i - 1].endBeat, key .. " section " .. i .. " start")
			end
		end
	end)

	test(key .. ": every section's label and energy are RaveRig's section's at sampled times", function()
		local a = analysis(key, true, true)
		local raveLen, anchor, cues = raveClock(key)
		local t = 0
		while t <= a.duration do
			checkLabelAt(a, cues, t, raveLen, anchor)
			t += SAMPLE_STEP
		end
		for _, s in a.sections do
			local from = math.max(anchor + s.startBeat * raveLen, 0)
			local to = math.min(anchor + s.endBeat * raveLen, a.duration)
			if to - from > 2 * EDGE then
				checkLabelAt(a, cues, from + EDGE, raveLen, anchor)
				checkLabelAt(a, cues, to - EDGE, raveLen, anchor)
			end
		end
	end)

	test(key .. ": no map: one Unknown section, no energy, Reasons; beats as with the map", function()
		local a, bad = analysis(key, false, true)
		eq(#bad, 0, "unread entries")
		eq(#a.sections, 1, "sections")
		local s = a.sections[1]
		eq(s.label, ShowNames.SectionLabel.Unknown, "label")
		eq(s.energy, nil, "energy")
		eq(s.reason, ShowNames.Reason.Unknown, "section reason")
		eq(s.confidence, EclipseAnalysis.NoConfidence, "section confidence")
		eq(s.startBeat, a.firstBeat, "start")
		eq(s.endBeat, a.firstBeat + #a.beats - 1, "end")
		eq(a.confidence, nil, "confidence")
		eq(a.reason, ShowNames.Reason.Unknown, "reason")
		eq(a.firstBeat, 0, "firstBeat: the anchor is the track's start")
		eq(a.beats[1], 0, "first knot")
		assert(BeatMap.fromAnalysis(a).ok, "BeatMap.fromAnalysis refused it")
		missingAllUnknown(a)
		-- an unmapped track's published map is the empty string: the same as none
		local empty = EclipseAnalysis.fromCues(key, Kit.ClubLife.Tempo[key], "", LENGTH[key], cfg)
		eq(#empty.sections, 1, "empty map's sections")
		eq(empty.sections[1].label, ShowNames.SectionLabel.Unknown, "empty map's label")
		eq(empty.reason, ShowNames.Reason.Unknown, "empty map's reason")
	end)

	test(key .. ": no tempo: no beats, no sections, Reason Unknown; BeatMap refuses it", function()
		local a = analysis(key, true, false)
		eq(#a.beats, 0, "beats")
		eq(#a.downbeats + #a.phrases + #a.sections, 0, "beat numbers")
		eq(a.firstBeat, 0, "firstBeat")
		eq(a.confidence, nil, "confidence")
		eq(a.reason, ShowNames.Reason.Unknown, "reason")
		local map = BeatMap.fromAnalysis(a)
		assert(not map.ok and map.reason == ShowNames.Reason.InvalidInput, "BeatMap accepted no beats")
		missingAllUnknown(a)
	end)

	test(key .. ": curves are unknown with their Reasons", function()
		missingAllUnknown((analysis(key, true, true)))
	end)
end

test(HARD .. ": the sections' order, labels and energy", function()
	local a = analysis(HARD, true, true)
	local L, E = ShowNames.SectionLabel, Kit.ClubLife.Show.Energy
	-- 8.30 break, 9.90 drop, 22.50 break, 29.00 drop, 41.45 break, 54.45 drop, 78.35 break, 92.60 drop peak,
	-- 118.10 break; each drop's build its RampBeats before it, cut short by the break before it (the first restarts
	-- on the 8.30 break: RaveSection's build runs from the break)
	local want = {
		{ L.Intro, E.Main },
		{ L.Build, E.Build },
		{ L.Build, E.Build },
		{ L.Drop, E.Drop },
		{ L.Breakdown, E.Break },
		{ L.Build, E.Build },
		{ L.Drop, E.Drop },
		{ L.Breakdown, E.Break },
		{ L.Build, E.Build },
		{ L.Drop, E.Drop },
		{ L.Breakdown, E.Break },
		{ L.Build, E.Build },
		{ L.Drop, E.Peak },
		{ L.Breakdown, E.Break },
	}
	eq(#a.sections, #want, "sections")
	for i, w in want do
		eq(a.sections[i].label, w[1], "section " .. i .. " label")
		eq(a.sections[i].energy, w[2], "section " .. i .. " energy")
	end
	local raveLen, anchor = raveClock(HARD)
	-- the peak drop runs from its cue to the last break
	near(anchor + a.sections[13].startBeat * raveLen, 92.60, TOL_TIME, "peak drop's start")
	near(anchor + a.sections[14].startBeat * raveLen, 118.10, TOL_TIME, "last break's start")
	near(anchor + a.sections[12].startBeat * raveLen, 92.60 - cfg.rampBeats * raveLen, TOL_TIME, "last build's start")
end)

test(CLUB .. ": a burst inside a drop starts a new drop; one in a break or a build continues it", function()
	local a = analysis(CLUB, true, true)
	local raveLen, anchor = raveClock(CLUB)
	local function startsAt(t: number): Section?
		for _, s in a.sections do
			if math.abs(anchor + s.startBeat * raveLen - t) < TOL_TIME then
				return s
			end
		end
		return nil
	end
	-- 60.95 drop, 76.10 burst, 83.80 burst: two restarts of the drop
	local burst = startsAt(76.10)
	assert(burst ~= nil and burst.label == ShowNames.SectionLabel.Drop, "76.10 burst: no new drop")
	assert(startsAt(83.80) ~= nil, "83.80 burst: no new drop")
	-- 137.70 break, 144.50 burst, 152.05 drop peak: the burst falls in the build into the peak drop
	eq(startsAt(144.50), nil, "144.50 burst in a build: a new section")
end)

test("Kit.ClubLife.Show: energy order and the alternate blend", function()
	local E = Kit.ClubLife.Show.Energy
	assert(E.Peak > E.Drop and E.Drop > E.Build and E.Build > E.Main and E.Main > E.Break, "energy order")
	eq(Kit.ClubLife.Show.AlternateBlend, Kit.Detail.HEAD_EASE, "AlternateBlend")
end)

test("a tempo or duration that isn't a positive finite number: Reason InvalidInput", function()
	local map = Kit.ClubLife.Cues[HARD]
	for _, case in { { 0, LENGTH[HARD] }, { 0 / 0, LENGTH[HARD] }, { Kit.ClubLife.Tempo[HARD], 0 } } do
		local a = EclipseAnalysis.fromCues(HARD, case[1], map, case[2], cfg)
		eq(a.reason, ShowNames.Reason.InvalidInput, "reason")
		eq(#a.beats, 0, "beats")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eclipse_analysis: " .. table.concat(failed, ", "))
end
