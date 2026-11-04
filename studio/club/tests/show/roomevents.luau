--!strict
-- Offline tests for the special-effect events (studio/club/client/Show/RoomEvents.luau): each permission, cooldown
-- and cap, stable ids and seeds, the (time, id) order, keyed staggered sequencing, EventCursor over the events (a seek
-- never replays, through cursorEvents and byId), and the flash onsets' round trip through accept.
-- Run from the repo root:
--     luau studio/club/tests/show/roomevents.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EventCursor = require("../../client/Show/EventCursor")
local RoomEvents = require("../../client/Show/RoomEvents")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")

type RoomEvent = RoomTypes.RoomEvent
type EventRow = RoomTypes.EventRow
type EventParams = RoomTypes.EventParams
type EventFamilyParams = RoomTypes.EventFamilyParams
type EventSequence = RoomTypes.EventSequence
type PeakMark = RoomTypes.PeakMark
type Onset = RoomTypes.Onset
type CompileInput = RoomEvents.CompileInput
type EventCue = RoomEvents.EventCue

local Family = RoomNames.EventFamily
local Permission = RoomNames.EventPermission
local Sequence = RoomNames.EventSequence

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

-- test fixtures: a 4-nozzle jet line, one confetti box, two spark fountains
local JETS = { "jet1", "jet2", "jet3", "jet4" }
local CONFETTI = { "box" }
local SPARKS = { "sparkL", "sparkR" }
local STAGGER = 0.1
local TRACK = "track-a"

local function familyParams(sequences: { EventSequence }, flash: boolean, priority: number): EventFamilyParams
	return {
		cooldown = 4,
		cap = 8,
		sequences = sequences,
		stagger = STAGGER,
		duration = 1.5,
		minIntensity = 0.5,
		maxLate = 0.25,
		flash = flash,
		priority = priority,
	}
end

local function paramsWith(sequences: { EventSequence }): EventParams
	return {
		[Family.Jets] = familyParams(sequences, true, 1),
		[Family.Confetti] = familyParams(sequences, false, 0),
		[Family.Sparks] = familyParams(sequences, false, 0),
	}
end

local function row(
	jets: RoomTypes.EventPermission,
	confetti: RoomTypes.EventPermission,
	sparks: RoomTypes.EventPermission
): EventRow
	return { jets = jets, confetti = confetti, sparks = sparks }
end

local OFF = row(Permission.Off, Permission.Off, Permission.Off)
local IGNITION = row(Permission.SelectedPeak, Permission.Off, Permission.Off)
local SUPERNOVA = row(Permission.SelectedPeak, Permission.EventPeak, Permission.SelectedPeak)

-- a peak on an integer beat at 0.5 s a beat
local function peak(beat: number, major: boolean, selected: boolean): PeakMark
	return { time = beat * 0.5, beat = beat, energy = 1, major = major, selected = selected }
end

local function input(cues: { EventCue }, peaks: { PeakMark }, params: EventParams?): CompileInput
	return {
		trackKey = TRACK,
		cues = cues,
		peaks = peaks,
		emitters = { [Family.Jets] = JETS, [Family.Confetti] = CONFETTI, [Family.Sparks] = SPARKS },
		params = if params ~= nil then params else paramsWith({ Sequence.AllAtOnce }),
	}
end

local function compiled(i: CompileInput): { RoomEvent }
	local outcome = RoomEvents.compile(i)
	assert(outcome.ok, "compile failed")
	return outcome.value
end

local function ofFamily(events: { RoomEvent }, family: RoomTypes.EventFamily): { RoomEvent }
	local list = {}
	for _, event in events do
		if event.family == family then
			table.insert(list, event)
		end
	end
	return list
end

-- three cues: BASELINE [0, 32), SUPERNOVA [32, 64), IGNITION [64, 96); majors at 40, 56 and 72, the selected at 48
local CUES: { EventCue } = {
	{ startBeat = 0, endBeat = 32, variation = 11 },
	{ startBeat = 32, endBeat = 64, variation = 22, row = SUPERNOVA },
	{ startBeat = 64, endBeat = 96, variation = 33, row = IGNITION },
}
local PEAKS: { PeakMark } = {
	peak(8, true, false),
	peak(40, true, false),
	peak(48, true, true),
	peak(56, true, false),
	peak(72, true, false),
	peak(80, false, false),
}

test("BASELINE and off rows fire nothing", function()
	local baseline = compiled(input({ { startBeat = 0, endBeat = 96, variation = 1 } }, PEAKS))
	assert(#baseline == 0, "BASELINE fired")
	local off = compiled(input({ { startBeat = 0, endBeat = 96, variation = 1, row = OFF } }, PEAKS))
	assert(#off == 0, "off fired")
end)

test("selected_peak fires only on the selected peak; event_peak on every major peak in the cue", function()
	local events = compiled(input(CUES, PEAKS))
	local jets = ofFamily(events, Family.Jets)
	assert(#jets == 1 and jets[1].id == "jets:48:1", "jets: " .. #jets)
	local sparks = ofFamily(events, Family.Sparks)
	assert(#sparks == 1 and sparks[1].id == "sparks:48:1", "sparks: " .. #sparks)
	local confetti = ofFamily(events, Family.Confetti)
	assert(#confetti == 3, "confetti: " .. #confetti)
	assert(confetti[1].id == "confetti:40:1", "confetti 1")
	assert(confetti[2].id == "confetti:48:1" and confetti[3].id == "confetti:56:1", "confetti 2 and 3")
end)

test("selected_peak doesn't fire when the selected peak's cue doesn't permit the family", function()
	local peaks = { peak(40, true, false), peak(72, true, true) }
	local events = compiled(input(CUES, peaks))
	assert(#ofFamily(events, Family.Sparks) == 0, "sparks fired outside SUPERNOVA")
	assert(#ofFamily(events, Family.Confetti) == 1, "confetti on the major peak only")
	local jets = ofFamily(events, Family.Jets)
	assert(#jets == 1 and jets[1].id == "jets:72:1", "IGNITION jets on the selected peak")
end)

test("a peak in no cue and a family with no emitters fire nothing", function()
	local i = input(CUES, { peak(100, true, true) })
	assert(#compiled(i) == 0, "a peak past the cues fired")
	local j = input(CUES, PEAKS)
	j.emitters = { [Family.Confetti] = CONFETTI }
	local events = compiled(j)
	assert(#events == 3 and #ofFamily(events, Family.Confetti) == 3, "only confetti has emitters")
end)

test("cooldown keeps bursts apart and the selected peak wins it", function()
	local params = paramsWith({ Sequence.AllAtOnce })
	params[Family.Confetti].cooldown = 5 -- 10 beats at 0.5 s: 40 and 56 are 8 beats from 48
	local events = ofFamily(compiled(input(CUES, PEAKS, params)), Family.Confetti)
	assert(#events == 1 and events[1].id == "confetti:48:1", "confetti: " .. #events)
	params[Family.Confetti].cooldown = 4 -- exactly 8 beats: all three kept
	assert(#ofFamily(compiled(input(CUES, PEAKS, params)), Family.Confetti) == 3, "cooldown is inclusive")
end)

test("the cap limits bursts per song, the selected peak first", function()
	local params = paramsWith({ Sequence.AllAtOnce })
	params[Family.Confetti].cap = 2
	local events = ofFamily(compiled(input(CUES, PEAKS, params)), Family.Confetti)
	assert(#events == 2 and events[1].id == "confetti:40:1" and events[2].id == "confetti:48:1", "cap 2")
	params[Family.Confetti].cap = 0
	assert(#ofFamily(compiled(input(CUES, PEAKS, params)), Family.Confetti) == 0, "cap 0")
end)

test("ids, seeds and every field are stable across two compiles; output is frozen", function()
	local params = paramsWith({ Sequence.LeftRight, Sequence.Mirrored, Sequence.AllAtOnce })
	local a = compiled(input(CUES, PEAKS, params))
	local b = compiled(input(CUES, PEAKS, params))
	assert(#a == #b and #a > 0, "counts differ")
	assert(table.isfrozen(a), "list not frozen")
	for i, event in a do
		local other = b[i]
		assert(event.id == other.id and event.seed == other.seed and event.time == other.time, "event " .. i)
		assert(event.intensity == other.intensity and #event.emitterIds == #other.emitterIds, "event " .. i)
		assert(table.isfrozen(event) and table.isfrozen(event.emitterIds), "event not frozen")
		assert(event.recovery == ShowNames.Recovery.SkipOnSeek, "recovery")
	end
	local otherTrack = input(CUES, PEAKS, params)
	otherTrack.trackKey = "track-b"
	local c = compiled(otherTrack)
	assert(c[1].id ~= a[1].id or c[1].seed ~= a[1].seed, "the seed ignores the track key")
end)

test("events are sorted by (time, id)", function()
	local events = compiled(input(CUES, PEAKS, paramsWith({ Sequence.LeftRight })))
	for i = 2, #events do
		local p, q = events[i - 1], events[i]
		assert(p.time < q.time or (p.time == q.time and p.id < q.id), "out of order at " .. i)
	end
end)

test("intensity scales with energy from minIntensity", function()
	local quiet = { { time = 24, beat = 48, energy = 0, major = true, selected = true } }
	local events = compiled(input(CUES, quiet))
	assert(events[1].intensity == 0.5, "energy 0 gives the floor")
	local loud = compiled(input(CUES, { peak(48, true, true) }))
	assert(loud[1].intensity == 1, "energy 1 gives 1")
end)

test("left_right, mirrored and all_at_once stagger the emitters in steps", function()
	local only = { peak(48, true, true) }
	local lr = ofFamily(compiled(input(CUES, only, paramsWith({ Sequence.LeftRight }))), Family.Jets)
	assert(#lr == 4, "left_right steps")
	for i, event in lr do
		assert(#event.emitterIds == 1 and event.emitterIds[1] == JETS[i], "left_right emitter " .. i)
		assert(math.abs(event.time - (24 + (i - 1) * STAGGER)) < 1e-9, "left_right time " .. i)
	end
	local mi = ofFamily(compiled(input(CUES, only, paramsWith({ Sequence.Mirrored }))), Family.Jets)
	assert(#mi == 2, "mirrored steps")
	assert(mi[1].emitterIds[1] == "jet1" and mi[1].emitterIds[2] == "jet4", "mirrored outer pair first")
	assert(mi[2].emitterIds[1] == "jet2" and mi[2].emitterIds[2] == "jet3", "mirrored inner pair")
	local all = ofFamily(compiled(input(CUES, only, paramsWith({ Sequence.AllAtOnce }))), Family.Jets)
	assert(#all == 1 and #all[1].emitterIds == 4 and all[1].time == 24, "all_at_once")
end)

test("the sequence is a keyed choice: deterministic, and it varies across peaks", function()
	local params = paramsWith({ Sequence.LeftRight, Sequence.Mirrored, Sequence.AllAtOnce })
	local peaks: { PeakMark } = {}
	for k = 1, 24 do
		table.insert(peaks, peak(k * 16, true, false))
	end
	local stepCounts: { [number]: boolean } = {}
	-- the 4 jets under event_peak: each sequence has its own step count (4, 2 or 1)
	local jetRow = row(Permission.EventPeak, Permission.Off, Permission.Off)
	local jetCues: { EventCue } = { { startBeat = 0, endBeat = 4096, variation = 7, row = jetRow } }
	local jets = compiled(input(jetCues, peaks, params))
	local again = compiled(input(jetCues, peaks, params))
	assert(#jets == #again, "counts differ")
	for i, event in jets do
		assert(event.id == again[i].id and event.time == again[i].time, "the choice is not deterministic")
	end
	local jetSteps: { [string]: number } = {}
	for _, event in jets do
		local key = string.match(event.id, "^jets:(%d+):")
		assert(key ~= nil, "id shape " .. event.id)
		jetSteps[key] = (jetSteps[key] or 0) + 1
	end
	for _, count in jetSteps do
		assert(count == 1 or count == 2 or count == 4, "step count " .. count)
		stepCounts[count] = true
	end
	local kinds = 0
	for _ in stepCounts do
		kinds += 1
	end
	assert(kinds >= 2, "the keyed choice never varied")
end)

test("EventCursor fires each event once forward and never replays after a seek", function()
	local events = compiled(input(CUES, PEAKS, paramsWith({ Sequence.LeftRight })))
	local shows = RoomEvents.cursorEvents(events)
	assert(table.isfrozen(shows) and #shows == #events, "cursorEvents")
	local lookup = RoomEvents.byId(events)
	assert(table.isfrozen(lookup), "byId not frozen")
	for i, event in events do
		local show = shows[i]
		assert(table.isfrozen(show), "a cursor event not frozen")
		assert(show.id == event.id and show.time == event.time and show.maxLate == event.maxLate, "cursor " .. i)
		assert(show.recovery == event.recovery and lookup[event.id] == event, "cursor " .. i)
	end
	local made = EventCursor.new(shows)
	assert(made.ok, "cursor")
	local cursor = made.value
	cursor.reset(1, 0)
	local fired: { [string]: number } = {}
	for frame = 1, 3000 do
		local list = cursor.advance(1, frame / 60, false)
		assert(list ~= nil, "advance")
		for _, event in list do
			assert(lookup[event.id] ~= nil, "a fired event has no RoomEvent")
			fired[event.id] = (fired[event.id] or 0) + 1
		end
	end
	for _, event in events do
		assert(fired[event.id] == 1, "fired " .. event.id .. " " .. tostring(fired[event.id]))
	end
	local back = cursor.advance(1, 10, false)
	assert(back ~= nil and #back == 0, "a backward seek fired")
	local skip = cursor.advance(1, 40, true)
	assert(skip ~= nil and #skip == 0, "a forward seek fired what it crossed")
	local after = cursor.advance(1, 40 + 1 / 60, false)
	assert(after ~= nil and #after == 0, "a seek replayed an old burst")
end)

test("onsets and accept round-trip the flash families only", function()
	local params = paramsWith({ Sequence.LeftRight })
	local events = compiled(input(CUES, PEAKS, params))
	local out: { Onset } = { { id = "other", time = 0, priority = 9 } }
	local count = RoomEvents.onsets(events, params, out)
	local jets = ofFamily(events, Family.Jets)
	assert(count == #jets and #out == 1 + #jets, "one onset per jet event")
	for i, event in jets do
		local onset = out[i + 1]
		assert(onset.id == event.id and onset.time == event.time and onset.priority == 1, "onset " .. i)
	end
	local accepted: { [string]: boolean } = { [jets[1].id] = true }
	local kept = RoomEvents.accept(events, params, accepted)
	assert(table.isfrozen(kept), "accept not frozen")
	assert(#kept == #events - #jets + 1, "accept count")
	for _, event in kept do
		assert(event.family ~= Family.Jets or event.id == jets[1].id, "a refused flash passed")
	end
	local all: { [string]: boolean } = {}
	for _, onset in out do
		all[onset.id] = true
	end
	assert(#RoomEvents.accept(events, params, all) == #events, "accepting every onset keeps every event")
end)

test("two venues' compiles don't affect each other", function()
	local params = paramsWith({ Sequence.LeftRight, Sequence.Mirrored, Sequence.AllAtOnce })
	local first = compiled(input(CUES, PEAKS, params))
	local other = input(CUES, PEAKS, paramsWith({ Sequence.LeftRight }))
	other.trackKey = "track-b"
	other.emitters = { [Family.Jets] = { "n1", "n2", "n3" }, [Family.Sparks] = { "s1" } }
	other.params[Family.Jets].stagger = 0.3
	local venueB = compiled(other)
	local again = compiled(input(CUES, PEAKS, params))
	assert(#first == #again, "a second venue's compile changed the first's count")
	for i, event in first do
		local a = again[i]
		assert(event.id == a.id and event.time == a.time and event.seed == a.seed, "venue A changed at " .. i)
		assert(table.concat(event.emitterIds, ",") == table.concat(a.emitterIds, ","), "venue A emitters " .. i)
	end
	for _, event in venueB do
		for _, id in event.emitterIds do
			assert(string.sub(id, 1, 3) ~= "jet" and id ~= "box", "venue B got venue A's emitters")
		end
	end
	assert(params[Family.Jets].stagger == STAGGER, "a compile changed its params")
end)

test("invalid input fails with InvalidInput", function()
	local function fails(i: CompileInput, what: string)
		local outcome = RoomEvents.compile(i)
		assert(not outcome.ok and outcome.reason == ShowNames.Reason.InvalidInput, what)
	end
	fails(input(CUES, { peak(40, true, true), peak(48, true, true) }), "two selected peaks")
	fails(input({ { startBeat = 4, endBeat = 4, variation = 1 } }, PEAKS), "an empty cue")
	fails(input({ { startBeat = 0, endBeat = 4, variation = 1.5 } }, PEAKS), "a fractional variation")
	fails(input(CUES, { { time = 0 / 0, beat = 1, energy = 1, major = true, selected = false } }), "a NaN time")
	fails(input(CUES, { { time = 1, beat = 2, energy = 2, major = true, selected = false } }), "energy above 1")
	fails(input(CUES, { peak(40, true, false), peak(40, true, false) }), "two peaks on one beat")
	local params = paramsWith({ Sequence.AllAtOnce })
	params[Family.Sparks] = nil
	fails(input(CUES, PEAKS, params), "missing sparks params")
	local badCap = paramsWith({ Sequence.AllAtOnce })
	badCap[Family.Jets].cap = 1.5
	fails(input(CUES, PEAKS, badCap), "a fractional cap")
	local noSequences = paramsWith({})
	fails(input(CUES, PEAKS, noSequences), "no sequences")
	local dup = input(CUES, PEAKS)
	dup.emitters = { [Family.Jets] = { "a", "a" } }
	fails(dup, "a repeated emitter id")
	local outcome: ShowTypes.Outcome<{ RoomEvent }> = RoomEvents.compile(input(CUES, PEAKS))
	assert(outcome.ok, "the valid input compiles")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("roomevents: " .. #failed .. " failed")
end
