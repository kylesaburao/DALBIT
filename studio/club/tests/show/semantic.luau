--!strict
-- Offline tests for the room's semantic event stream (studio/club/client/Show/Semantic.luau) over a hand-built track
-- (non-uniform knots, downbeats every 4 beats, phrases at 8 and 40, three sections, a four-cue score and two drop
-- cues): event order, kinds and ids stable across two builds, window boundaries (from, to], at() before, between
-- and after the events, score nil and cues nil, energy buckets, the accent policies (alternate, base with a drop
-- hold, peakAll), no accent policy, the selected peak inside a supernova cue and its fallback, and seek safety through
-- the real EventCursor. Run from the repo root:
--     luau studio/club/tests/show/semantic.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The track and the
-- params are the tests' own small values, so the expectations don't move when a venue is tuned.
local Beat = require("../../client/Show/Beat")
local EventCursor = require("../../client/Show/EventCursor")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local Semantic = require("../../client/Show/Semantic")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackCues = require("../../client/Show/TrackCues")

type TrackAnalysis = ShowTypes.TrackAnalysis
type ShowScore = ShowTypes.ShowScore
type SemanticStream = RoomTypes.SemanticStream
type SemanticEvent = RoomTypes.SemanticEvent
type AccentPolicy = RoomTypes.AccentPolicy
type Cue = TrackCues.Cue

local Kind = RoomNames.SemanticKind
local A: RoomTypes.RoomAccent = RoomNames.Accent.AccentA
local B: RoomTypes.RoomAccent = RoomNames.Accent.AccentB
local Label = ShowNames.SectionLabel
local Scene = ShowNames.SceneId

local TOLERANCE = 1e-9
-- the test track: beats 0 to LAST_BEAT, SLOW seconds a beat up to beat SWITCH, FAST after
local LAST_BEAT = 64
local SWITCH = 16
local SLOW = 0.5
local FAST = 0.6
local PER_BAR = 4
local STEP = 0.25
local MAX_LATE = 0.5
-- the cursor's playback step in seconds, under MAX_LATE so nothing is crossed late
local PLAY_STEP = 0.1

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

local function near(a: number?, b: number, what: string)
	if a == nil or not (math.abs(a - b) <= TOLERANCE) then
		error(string.format("%s: expected %.17g, got %s", what, b, tostring(a)), 2)
	end
end

local function equal(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function timeOfBeat(b: number): number
	if b <= SWITCH then
		return SLOW * b
	end
	return SLOW * SWITCH + FAST * (b - SWITCH)
end

local function analysis(): TrackAnalysis
	local beats, bars = {}, {}
	for b = 0, LAST_BEAT do
		table.insert(beats, timeOfBeat(b))
	end
	for b = PER_BAR, LAST_BEAT, PER_BAR do
		table.insert(bars, b)
	end
	return {
		key = "semantic-test",
		revision = 1,
		duration = timeOfBeat(LAST_BEAT),
		beats = beats,
		firstBeat = 0,
		downbeats = bars,
		phrases = { 8, 40 },
		sections = {
			{ startBeat = 40, endBeat = 64, label = Label.Main, energy = 0.4, confidence = 1 },
			{ startBeat = 0, endBeat = 8, label = Label.Intro, energy = 0.2, confidence = 1 },
			{ startBeat = 8, endBeat = 40, label = Label.Drop, energy = 0.9, confidence = 1 },
		},
		curves = {},
		missing = {},
	}
end

local function scoreCue(index: number, scene: ShowTypes.SceneId, from: number, to: number): ShowTypes.ScoreCue
	local id = tostring(index)
	return { id = id, sceneId = scene, startBeat = from, endBeat = to, variation = 0, variationKey = id }
end

local function score(): ShowScore
	return {
		trackKey = "semantic-test",
		seed = 1,
		analysisRevision = 1,
		venueRevision = 1,
		presetRevision = 1,
		compilerVersion = 1,
		cues = {
			scoreCue(1, Scene.Baseline, 0, 8),
			scoreCue(2, Scene.Orbit, 8, 24),
			scoreCue(3, Scene.Orbit, 24, 40),
			scoreCue(4, Scene.Hammer, 40, 64),
		},
	}
end

local function cues(): { Cue }
	return {
		{ t = timeOfBeat(8), kind = ShowNames.CueKind.Drop, peak = true },
		{ t = timeOfBeat(20), kind = ShowNames.CueKind.Drop, peak = false },
		{ t = timeOfBeat(40), kind = ShowNames.CueKind.Break, peak = false },
	}
end

local BASE_DROP: AccentPolicy = { base = A, drop = B, dropMinBeats = 16 }

local function build(policy: AccentPolicy?, withScore: boolean?, withCues: boolean?): SemanticStream
	local a = analysis()
	local clockOutcome = Beat.build(a, PER_BAR)
	if not clockOutcome.ok then
		error("clock failed")
	end
	local outcome = Semantic.build({
		analysis = a,
		clock = clockOutcome.value,
		score = if withScore == false then nil else score(),
		cues = if withCues == false then nil else cues(),
		params = { energyStep = STEP, maxLate = MAX_LATE, accent = policy },
	})
	if not outcome.ok then
		error("build failed: " .. outcome.reason)
	end
	return outcome.value
end

local function ofKind(stream: SemanticStream, kind: RoomTypes.SemanticKind): { SemanticEvent }
	local list = {}
	for _, e in Semantic.events(stream) do
		if e.kind == kind then
			table.insert(list, e)
		end
	end
	return list
end

local function ids(list: { SemanticEvent }): string
	local out = {}
	for _, e in list do
		table.insert(out, e.id)
	end
	return table.concat(out, ",")
end

test("events sort by time then kind, with stable and unique ids", function()
	local first, second = build(BASE_DROP), build(BASE_DROP)
	equal(ids(Semantic.events(first)), ids(Semantic.events(second)), "ids across builds")
	local seen: { [string]: boolean } = {}
	local rank: { [string]: number } = {}
	for i, k in { Kind.Phrase, Kind.Section, Kind.Scene, Kind.Peak, Kind.Energy, Kind.Accent } do
		rank[k] = i
	end
	local events = Semantic.events(first)
	for i, e in events do
		if seen[e.id] ~= nil then
			error("duplicate id " .. e.id)
		end
		seen[e.id] = true
		equal(e.recovery, ShowNames.Recovery.SkipOnSeek, "recovery")
		near(e.maxLate, MAX_LATE, "maxLate")
		equal(first.times[i], e.time, "times mirror events")
		local prev = events[i - 1]
		if prev ~= nil and (prev.time > e.time or (prev.time == e.time and rank[prev.kind] > rank[e.kind])) then
			error("out of order at " .. e.id)
		end
	end
	-- at the drop: phrase, section, scene, peak, energy, accent in that order
	local atDrop = Semantic.window(first, timeOfBeat(8) - TOLERANCE, timeOfBeat(8))
	equal(ids(atDrop), "phrase:8,section:8,scene:8,peak:4,energy:8,accent:4", "kinds at the drop")
	if not table.isfrozen(events) or not table.isfrozen(events[1]) or not table.isfrozen(first) then
		error("not frozen")
	end
end)

test("phrase, section and scene events carry their fields", function()
	local s = build(BASE_DROP)
	equal(ids(ofKind(s, Kind.Phrase)), "phrase:8,phrase:40", "phrases")
	equal(ofKind(s, Kind.Phrase)[2].phrase, 2, "phrase index")
	local sections = ofKind(s, Kind.Section)
	equal(ids(sections), "section:0,section:8,section:40", "sections in beat order")
	equal(sections[2].section, Label.Drop, "drop section label")
	local scenes = ofKind(s, Kind.Scene)
	equal(ids(scenes), "scene:0,scene:8,scene:40", "scenes only on a change")
	equal(scenes[3].scene, Scene.Hammer, "scene id")
	near(scenes[3].time, timeOfBeat(40), "scene time")
end)

test("every drop cue is a peak event; the largest major drop is selected", function()
	local peaks = ofKind(build(BASE_DROP), Kind.Peak)
	equal(#peaks, 2, "drop cues")
	equal(peaks[1].major, true, "first major")
	equal(peaks[1].selected, true, "first selected")
	equal(peaks[2].major, false, "second not major")
	equal(peaks[2].selected, false, "second not selected")
	near(peaks[1].peak, 0.9, "peak energy")
	near(peaks[2].beat, 20, "peak beat")
end)

-- a build with the given score and two major drops: beat 20 inside the high-energy drop section, beat 48 in the
-- lower-energy main section
local function buildTwoMajors(withScore: ShowScore?): SemanticStream
	local a = analysis()
	local clockOutcome = Beat.build(a, PER_BAR)
	if not clockOutcome.ok then
		error("clock failed")
	end
	local outcome = Semantic.build({
		analysis = a,
		clock = clockOutcome.value,
		score = withScore,
		cues = {
			{ t = timeOfBeat(20), kind = ShowNames.CueKind.Drop, peak = true },
			{ t = timeOfBeat(48), kind = ShowNames.CueKind.Drop, peak = true },
		},
		params = { energyStep = STEP, maxLate = MAX_LATE },
	})
	if not outcome.ok then
		error("build failed: " .. outcome.reason)
	end
	return outcome.value
end

-- the beat of the one selected peak, erroring unless exactly one is selected
local function selectedBeat(stream: SemanticStream): number
	local found: number? = nil
	for _, e in ofKind(stream, Kind.Peak) do
		if e.selected == true then
			if found ~= nil then
				error("more than one selected peak")
			end
			found = e.beat
		end
	end
	if found == nil then
		error("no selected peak")
	end
	return found
end

-- the test score with its cues replaced
local function scoreWith(list: { ShowTypes.ScoreCue }): ShowScore
	local s = score()
	s.cues = list
	return s
end

test("the selected peak is the major drop inside the supernova cue, over a larger one outside", function()
	local supernova = scoreWith({
		scoreCue(1, Scene.Baseline, 0, 8),
		scoreCue(2, Scene.Orbit, 8, 40),
		scoreCue(3, Scene.Supernova, 40, 64),
	})
	near(selectedBeat(buildTwoMajors(supernova)), 48, "the drop inside supernova")
	local wide = scoreWith({ scoreCue(1, Scene.Baseline, 0, 8), scoreCue(2, Scene.Supernova, 8, 64) })
	near(selectedBeat(buildTwoMajors(wide)), 20, "the larger of two drops inside supernova")
end)

test("with no score, no supernova cue or none holding a major drop, the largest major drop is selected", function()
	near(selectedBeat(buildTwoMajors(nil)), 20, "no score")
	near(selectedBeat(buildTwoMajors(score())), 20, "no supernova cue")
	local empty = scoreWith({
		scoreCue(1, Scene.Supernova, 0, 8),
		scoreCue(2, Scene.Orbit, 8, 40),
		scoreCue(3, Scene.Hammer, 40, 64),
	})
	near(selectedBeat(buildTwoMajors(empty)), 20, "a supernova cue with no major drop")
end)

test("energy steps emit on a bucket change only", function()
	local energy = ofKind(build(BASE_DROP), Kind.Energy)
	equal(ids(energy), "energy:4,energy:8,energy:40,energy:64", "energy events")
	near(energy[1].energy, 0, "intro bucket")
	near(energy[2].energy, 0.75, "drop bucket")
	near(energy[3].energy, 0.25, "main bucket")
	near(energy[4].energy, 0, "past the sections")
end)

test("window takes (from, to] and shares one frozen empty list", function()
	local s = build(BASE_DROP)
	local t8, t40 = timeOfBeat(8), timeOfBeat(40)
	local w = Semantic.window(s, t8, t40)
	for _, e in w do
		if not (e.time > t8 and e.time <= t40) then
			error("outside the window: " .. e.id)
		end
	end
	equal(w[1].id, "peak:10.400000", "from is exclusive")
	equal(w[#w].id, "accent:22.400000", "to is inclusive")
	local none = Semantic.window(s, t40, t40)
	equal(#none, 0, "empty span")
	equal(rawequal(none, Semantic.window(s, t8 + 0.01, t8 + 0.02)), true, "one shared empty list")
	equal(table.isfrozen(none) and table.isfrozen(w), true, "frozen results")
	equal(#Semantic.window(s, 0 / 0, t40), 0, "NaN from")
	equal(#Semantic.window(s, t8, math.huge), 0, "infinite to")
end)

test("at reads the initial state, a state between events and the last state", function()
	local s = build(BASE_DROP)
	local state = Semantic.newState()
	equal(Semantic.at(s, -1, state), true, "finite time")
	equal(state.section, nil, "initial section")
	equal(state.phrase, nil, "initial phrase")
	equal(state.scene, nil, "initial scene")
	near(state.energy, 0, "initial energy")
	equal(state.accent, A, "initial accent")
	equal(state.allAccent, false, "initial allAccent")
	equal(state.lastPeakTime, nil, "no peak yet")
	equal(state.sinceLastPeak, nil, "no time since a peak")
	Semantic.at(s, timeOfBeat(8) + 0.1, state)
	equal(state.phrase, 1, "phrase between")
	equal(state.section, Label.Drop, "section between")
	equal(state.scene, Scene.Orbit, "scene between")
	near(state.energy, 0.75, "energy between")
	equal(state.accent, B, "drop accent between")
	near(state.lastPeakTime, timeOfBeat(8), "last peak")
	near(state.sinceLastPeak, 0.1, "since the peak")
	Semantic.at(s, 1000, state)
	equal(state.phrase, 2, "last phrase")
	equal(state.section, Label.Main, "last section")
	equal(state.scene, Scene.Hammer, "last scene")
	near(state.energy, 0, "last energy")
	equal(state.accent, A, "accent released")
	near(state.sinceLastPeak, 1000 - timeOfBeat(20), "since the last peak")
	equal(Semantic.at(s, 0 / 0, state), false, "NaN time")
	near(state.sinceLastPeak, 1000 - timeOfBeat(20), "unchanged on NaN")
end)

test("score nil gives no scene events; cues nil gives no peaks and no drop accent", function()
	local noScore = build(BASE_DROP, false, true)
	equal(#ofKind(noScore, Kind.Scene), 0, "scene events")
	local state = Semantic.newState()
	Semantic.at(noScore, 1000, state)
	equal(state.scene, nil, "scene state")
	local noCues = build(BASE_DROP, true, false)
	equal(#ofKind(noCues, Kind.Peak), 0, "peak events")
	equal(#ofKind(noCues, Kind.Accent), 0, "accent events")
	Semantic.at(noCues, 1000, state)
	equal(state.accent, A, "base accent")
	equal(state.lastPeakTime, nil, "no peak")
end)

test("alternate steps one phrase each and ignores drops", function()
	local s = build({ alternate = { A, B }, base = A, drop = B, dropMinBeats = 0 })
	local accents = ofKind(s, Kind.Accent)
	equal(ids(accents), "accent:22.400000", "one change, at phrase 2")
	equal(accents[1].accent, B, "phrase 2 takes the second entry")
	equal(s.initial.accent, A, "start takes the first entry")
end)

test("the drop accent holds to the first phrase start dropMinBeats after the drop", function()
	local held = ofKind(build({ base = A, drop = B, dropMinBeats = 40 }), Kind.Accent)
	equal(ids(held), "accent:4", "no phrase far enough: held to the end")
	local zero = ofKind(build({ base = A, drop = B, dropMinBeats = 0 }), Kind.Accent)
	-- the drop at beat 8 is itself a phrase start, so its release is the next phrase, after it
	equal(ids(zero), "accent:4,accent:22.400000", "released at the next phrase")
	equal(zero[2].accent, A, "back to base")
end)

test("peakAll puts the room in one accent for the major drop's first beats", function()
	local s = build({ base = A, dropMinBeats = 16, peakAllBeats = 4, peakAll = B })
	local accents = ofKind(s, Kind.Accent)
	equal(ids(accents), "accent:4,accent:6", "window on and off")
	equal(accents[1].accent, B, "peakAll accent")
	equal(accents[1].allAccent, true, "all accent on")
	equal(accents[2].accent, A, "base after")
	equal(accents[2].allAccent, false, "all accent off")
	local current = ofKind(build({ base = A, drop = B, dropMinBeats = 16, peakAllBeats = 4 }), Kind.Accent)
	equal(ids(current), "accent:4,accent:6,accent:22.400000", "current accent window")
	equal(current[1].accent, B, "the accent current at the drop")
	equal(current[2].accent, B, "drop hold after the window")
	equal(current[2].allAccent, false, "window over")
end)

test("no accent policy: no accent events and a nil accent", function()
	local s = build(nil)
	equal(#ofKind(s, Kind.Accent), 0, "accent events")
	equal(s.initial.accent, nil, "initial accent")
	local state = Semantic.newState()
	Semantic.at(s, 1000, state)
	equal(state.accent, nil, "accent state")
	equal(state.allAccent, false, "allAccent state")
end)

test("build rejects invalid params", function()
	local a = analysis()
	local clockOutcome = Beat.build(a, PER_BAR)
	if not clockOutcome.ok then
		error("clock failed")
	end
	local bad: { RoomTypes.SemanticParams } = {
		{ energyStep = 0, maxLate = MAX_LATE },
		{ energyStep = STEP, maxLate = -1 },
		{ energyStep = STEP, maxLate = MAX_LATE, accent = { alternate = {}, base = A, dropMinBeats = 0 } },
		{ energyStep = STEP, maxLate = MAX_LATE, accent = { base = A, dropMinBeats = 0 / 0 } },
		{ energyStep = STEP, maxLate = MAX_LATE, accent = { base = A, dropMinBeats = 0, peakAllBeats = 0 } },
	}
	for i, params in bad do
		local outcome = Semantic.build({ analysis = a, clock = clockOutcome.value, params = params })
		if outcome.ok or outcome.reason ~= ShowNames.Reason.InvalidInput then
			error("case " .. i .. " was not rejected as invalid input")
		end
	end
end)

-- one forward step of the cursor in epoch 1; a finite position always gets a list
local function step(cursor: EventCursor.EventCursor, position: number): { ShowTypes.ShowEvent }
	local fired = cursor.advance(1, position, false)
	if fired == nil then
		error("advance refused a finite position")
	end
	return fired
end

test("the cursor fires each event once going forward and nothing on a backward seek", function()
	local s = build(BASE_DROP)
	local outcome = EventCursor.new(Semantic.cursorEvents(s))
	if not outcome.ok then
		error("cursor rejected the stream: " .. outcome.reason)
	end
	local cursor = outcome.value
	local fired: { [string]: number } = {}
	local count = 0
	local position = -PLAY_STEP / 2
	cursor.reset(1, position)
	while position < timeOfBeat(LAST_BEAT) + PLAY_STEP do
		position += PLAY_STEP
		for _, e in step(cursor, position) do
			local n = fired[e.id]
			fired[e.id] = if n ~= nil then n + 1 else 1
			count += 1
			local back = Semantic.byId(s, e.id)
			if back == nil or back.time ~= e.time then
				error("byId lost " .. e.id)
			end
		end
	end
	equal(count, #Semantic.events(s), "every event fired")
	for id, n in fired do
		equal(n, 1, "fired once: " .. id)
	end
	equal(#step(cursor, timeOfBeat(8) - PLAY_STEP / 2), 0, "backward seek")
	local again = step(cursor, timeOfBeat(8) + PLAY_STEP / 2)
	for _, e in again do
		if not (e.time > timeOfBeat(8) - PLAY_STEP / 2) then
			error("replayed an event before the seek: " .. e.id)
		end
	end
	equal(#again, 6, "the drop's events after the seek")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " semantic test(s) failed: " .. table.concat(failed, "; "))
end
