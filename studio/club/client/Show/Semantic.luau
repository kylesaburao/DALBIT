--!strict
-- Semantic: the room's semantic event stream (brief 41 item 19): one track's musical moments (phrase starts, sections,
-- scene changes, drops, energy steps and the room's accent) as ShowEvents with the room's state after each, compiled
-- once per track from its analysis, beat clock (Beat.build), score and cues, so the camera shake, DJs, dancers and
-- club NPCs on server and client all read one history. Deterministic: the same input builds the same stream, ids
-- included. Every event's maxLate is params.maxLate and its recovery Recovery.SkipOnSeek: a join or a seek reads the
-- state from Semantic.at and never replays one-shots.
--
-- The events, each with the beat number it falls on (BeatMap.beatAt of its time):
--   - phrase:  at each phrase start's song time (BeatMap.timeAt), phrase its 1-based index;
--   - section: at each analysis section's start (sections ordered by start beat, a copy), section its label;
--   - scene:   at a score cue's start when its scene differs from the previous cue's (the first cue always), scene its
--              sceneId; none when score is nil. A score's cues are in beat order (ScenePlan.compile);
--   - peak:    at every drop cue (ShowNames.CueKind.Drop), peak the Energy there (Energy.build/at; unknown is 0, I08),
--              major the cue's peak flag, selected true on one major drop: the major drop inside the score's supernova
--              cue (its beat in [startBeat, endBeat) of a score cue whose sceneId is ShowNames.SceneId.Supernova), the
--              largest-energy one, ties to the earliest, when several are; with no score, no supernova cue or no major
--              drop inside one, the largest-energy major drop, ties to the earliest; none with no major drop. None when
--              cues is nil;
--   - energy:  sampled at each downbeat; emits when floor(energy / energyStep) differs from the last emitted bucket (the
--              first downbeat always emits), energy the bucket's value, bucket * energyStep;
--   - accent:  every change of (accent, allAccent) under params.accent (RoomTypes.AccentPolicy; nil: no accent events
--              and the state's accent nil). With alternate, phrase k takes alternate[((k - 1) mod #alternate) + 1] and
--              the start takes alternate[1]; drops don't change it. Otherwise the accent is base, and from every drop
--              cue the drop accent (when set) holds until the first phrase start after the drop that is at least
--              dropMinBeats beats after it, then base again. With peakAllBeats set, every major drop puts the room in
--              one accent (allAccent true) for its first peakAllBeats beats: peakAll, or with peakAll nil the accent
--              current just after that drop. Changes at one instant make one event. With cues nil, drops never move it.
-- Ids are `<kind>:<key>`: phrase, section, scene and energy keyed by their beat number, peak and accent by their song
-- time, a key being an integer's decimal text (KeyedRandom.fromInt) or else fixed six-decimal text. Events sort by
-- (time, kind in the order above, beat, id), so events that clamp to one time at the map's ends keep their beat order.
-- EventCursor fires equal-time events in id order: read the state from Semantic.at, never from firing order.
--
-- API:
--   Semantic.build(input: BuildInput) -> Outcome<SemanticStream>
--       the frozen stream. Reason.InvalidInput for an energyStep not finite and positive, a maxLate negative or
--       non-finite, an accent policy with an empty alternate, a negative or non-finite dropMinBeats or a peakAllBeats
--       not finite and positive, a section or score cue with a non-finite beat, a cue with a non-finite time, or two
--       events with one id
--   Semantic.events(stream) -> { SemanticEvent }          the frozen event list, sorted
--   Semantic.cursorEvents(stream) -> { ShowEvent }        the same events as plain ShowEvents (same ids), built once
--                                                         at build, for EventCursor.new: Luau's table invariance
--                                                         rejects { SemanticEvent } where { ShowEvent } is expected
--   Semantic.byId(stream, id) -> SemanticEvent?           the event with that id, so a fired ShowEvent maps back
--   Semantic.window(stream, fromSec, toSec) -> { SemanticEvent }
--       the events with time in (fromSec, toSec], frozen; one shared frozen empty list when none or when either bound
--       is non-finite. Stateless; it allocates only when it returns events
--   Semantic.newState() -> SemanticState                  a state buffer for at to fill
--   Semantic.at(stream, songTime, out) -> boolean
--       copies the state after the last event with time <= songTime (else stream.initial) into out, with
--       sinceLastPeak = songTime - lastPeakTime when a peak has passed; false with out unchanged on a non-finite time.
--       Allocates nothing, so it is safe per frame
-- stream.initial is the state before every event: section, phrase and scene nil, energy 0, the policy's start accent,
-- allAccent false, no peak. Build allocates freely (once per track). Pure: no Roblox API, no Kit; requires BeatMap,
-- Energy, KeyedRandom, RoomNames, RoomTypes, ShowNames, ShowTypes and TrackCues. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Semantic. Mirror of studio/club/client/Show/Semantic.luau.
local BeatMap = require("./BeatMap")
local Energy = require("./Energy")
local KeyedRandom = require("./KeyedRandom")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")
local TrackCues = require("./TrackCues")

type Outcome<T> = ShowTypes.Outcome<T>
type TrackAnalysis = ShowTypes.TrackAnalysis
type ShowScore = ShowTypes.ShowScore
type ShowEvent = ShowTypes.ShowEvent
type Section = ShowTypes.Section
type BeatClock = RoomTypes.BeatClock
type SemanticParams = RoomTypes.SemanticParams
type SemanticEvent = RoomTypes.SemanticEvent
type SemanticState = RoomTypes.SemanticState
type SemanticStream = RoomTypes.SemanticStream
type SemanticKind = RoomTypes.SemanticKind
type AccentPolicy = RoomTypes.AccentPolicy
type RoomAccent = RoomTypes.RoomAccent
type Cue = TrackCues.Cue
type BeatMap = BeatMap.BeatMap
type EnergyTrack = Energy.EnergyTrack

export type BuildInput = {
	analysis: TrackAnalysis,
	clock: BeatClock,
	score: ShowScore?,
	cues: { Cue }?,
	params: SemanticParams,
}

-- a drop cue as the accent policy reads it
type Drop = { time: number, beat: number, major: boolean }

-- what the collectors share: the map, each event's maxLate, and the list they append to
type Context = { map: BeatMap, maxLate: number, events: { SemanticEvent } }

local Kind = RoomNames.SemanticKind

-- the order of kinds at one song time
local KIND_ORDER: { [SemanticKind]: number } = table.freeze({
	[Kind.Phrase] = 1,
	[Kind.Section] = 2,
	[Kind.Scene] = 3,
	[Kind.Peak] = 4,
	[Kind.Energy] = 5,
	[Kind.Accent] = 6,
})

-- a non-integer key's text: fixed six decimals, the same on every client
local KEY_FORMAT = "%.6f"
-- an id joins its kind and key with this
local ID_SEPARATOR = ":"
-- the largest integer a double holds exactly: keys at or below it are integers' decimal text
local EXACT_INTEGER = 2 ^ 53

local NONE: { SemanticEvent } = table.freeze({})

local Semantic = {}

local function keyOf(x: number): string
	if x == math.floor(x) and math.abs(x) <= EXACT_INTEGER then
		return KeyedRandom.fromInt(x)
	end
	return string.format(KEY_FORMAT, x)
end

local function add(ctx: Context, kind: SemanticKind, key: number, time: number, beat: number): SemanticEvent
	local event: SemanticEvent = {
		id = kind .. ID_SEPARATOR .. keyOf(key),
		time = time,
		maxLate = ctx.maxLate,
		recovery = ShowNames.Recovery.SkipOnSeek,
		kind = kind,
		beat = beat,
	}
	table.insert(ctx.events, event)
	return event
end

-- the song time of a beat; callers pass finite beats, so timeAt answers
local function timeOf(map: BeatMap, beat: number): number
	local t = BeatMap.timeAt(map, beat)
	return if t ~= nil then t else map.times[1]
end

local function beatOf(map: BeatMap, time: number): number
	local b = BeatMap.beatAt(map, time)
	return if b ~= nil then b else map.firstBeat
end

local function phraseEvents(ctx: Context, phrases: { number })
	for k, beat in ipairs(phrases) do
		add(ctx, Kind.Phrase, beat, timeOf(ctx.map, beat), beat).phrase = k
	end
end

local function sectionEvents(ctx: Context, sections: { Section }): boolean
	local ordered = table.clone(sections)
	for _, s in ordered do
		if not BeatMap.isFinite(s.startBeat) then
			return false
		end
	end
	table.sort(ordered, function(a: Section, b: Section): boolean
		return a.startBeat < b.startBeat
	end)
	for _, s in ordered do
		add(ctx, Kind.Section, s.startBeat, timeOf(ctx.map, s.startBeat), s.startBeat).section = s.label
	end
	return true
end

local function sceneEvents(ctx: Context, score: ShowScore?): boolean
	if score == nil then
		return true
	end
	local previous = nil
	for _, cue in score.cues do
		if not BeatMap.isFinite(cue.startBeat) then
			return false
		end
		if cue.sceneId ~= previous then
			add(ctx, Kind.Scene, cue.startBeat, timeOf(ctx.map, cue.startBeat), cue.startBeat).scene = cue.sceneId
			previous = cue.sceneId
		end
	end
	return true
end

-- whether a beat lies in [startBeat, endBeat) of one of the score's supernova cues
local function inSupernova(score: ShowScore?, beat: number): boolean
	if score == nil then
		return false
	end
	for _, cue in score.cues do
		if cue.sceneId == ShowNames.SceneId.Supernova and beat >= cue.startBeat and beat < cue.endBeat then
			return true
		end
	end
	return false
end

-- whether a peak of value at time beats the held one: larger energy, ties to the earlier
local function beats(held: SemanticEvent?, heldValue: number, value: number, time: number): boolean
	return held == nil or value > heldValue or (value == heldValue and time < held.time)
end

-- the drop cues' peak events and the drops in time order, or nil when a cue time is non-finite
local function peakEvents(ctx: Context, cues: { Cue }?, score: ShowScore?, energy: EnergyTrack): { Drop }?
	local drops: { Drop } = {}
	if cues == nil then
		return drops
	end
	local best: SemanticEvent?, bestValue = nil, -math.huge
	local inside: SemanticEvent?, insideValue = nil, -math.huge
	for _, cue in cues do
		if not BeatMap.isFinite(cue.t) then
			return nil
		end
		if cue.kind == ShowNames.CueKind.Drop then
			local beat = beatOf(ctx.map, cue.t)
			local event = add(ctx, Kind.Peak, cue.t, cue.t, beat)
			local value = Energy.at(energy, cue.t)
			event.peak, event.major, event.selected = value, cue.peak, false
			table.insert(drops, { time = cue.t, beat = beat, major = cue.peak })
			if cue.peak and beats(best, bestValue, value, cue.t) then
				best, bestValue = event, value
			end
			if cue.peak and inSupernova(score, beat) and beats(inside, insideValue, value, cue.t) then
				inside, insideValue = event, value
			end
		end
	end
	local selected = if inside ~= nil then inside else best
	if selected ~= nil then
		selected.selected = true
	end
	table.sort(drops, function(a: Drop, b: Drop): boolean
		return a.time < b.time
	end)
	return drops
end

local function energyEvents(ctx: Context, downbeats: { number }, energy: EnergyTrack, step: number)
	local last: number? = nil
	for _, beat in downbeats do
		local t = timeOf(ctx.map, beat)
		local bucket = math.floor(Energy.at(energy, t) / step)
		if bucket ~= last then
			add(ctx, Kind.Energy, beat, t, beat).energy = bucket * step
			last = bucket
		end
	end
end

-- the accent tables the policy reads at build: phrase start times, drop times, and each drop's release time
type AccentTimes = { phrases: { number }, drops: { number }, releases: { number } }

local function startAccent(policy: AccentPolicy): RoomAccent
	local alternate = policy.alternate
	return if alternate ~= nil then alternate[1] else policy.base
end

-- the policy's accent at time, before any all-accent window
local function policyAccent(policy: AccentPolicy, times: AccentTimes, time: number): RoomAccent
	local alternate = policy.alternate
	if alternate ~= nil then
		local p = BeatMap.bisectRight(times.phrases, time)
		return if p == 0 then alternate[1] else alternate[((p - 1) % #alternate) + 1]
	end
	local dropAccent: RoomAccent? = policy.drop
	local j = BeatMap.bisectRight(times.drops, time)
	if dropAccent ~= nil and j > 0 and time < times.releases[j] then
		return dropAccent
	end
	return policy.base
end

-- the song time of the first phrase start after a drop and at least dropMinBeats beats after it; infinite with none
local function releaseOf(map: BeatMap, phrases: { number }, drop: Drop, minBeats: number): number
	for _, beat in phrases do
		if beat > drop.beat and beat >= drop.beat + minBeats then
			return timeOf(map, beat)
		end
	end
	return math.huge
end

local function accentTimes(map: BeatMap, phrases: { number }, drops: { Drop }, minBeats: number): AccentTimes
	local times: AccentTimes = { phrases = table.create(#phrases), drops = table.create(#drops), releases = {} }
	for i, beat in ipairs(phrases) do
		times.phrases[i] = timeOf(map, beat)
	end
	for i, drop in ipairs(drops) do
		times.drops[i] = drop.time
		times.releases[i] = releaseOf(map, phrases, drop, minBeats)
	end
	return times
end

-- the room's (accent, allAccent) at time: inside the last major drop's window the window's accent, else the policy's
local function accentAt(
	policy: AccentPolicy,
	times: AccentTimes,
	majors: { Drop },
	windowEnds: { number },
	time: number
): (RoomAccent, boolean)
	for i = #majors, 1, -1 do
		if majors[i].time <= time then
			if time < windowEnds[i] then
				local peakAll: RoomAccent? = policy.peakAll
				return (if peakAll ~= nil then peakAll else policyAccent(policy, times, majors[i].time)), true
			end
			break
		end
	end
	return policyAccent(policy, times, time), false
end

-- every song time the accent may change at, ascending and without repeats
local function accentCandidates(times: AccentTimes, windowEnds: { number }): { number }
	local all: { number } = {}
	for _, list in { times.phrases, times.drops, windowEnds } do
		for _, t in list do
			if BeatMap.isFinite(t) then
				table.insert(all, t)
			end
		end
	end
	table.sort(all)
	local unique: { number } = {}
	for _, t in all do
		if #unique == 0 or unique[#unique] ~= t then
			table.insert(unique, t)
		end
	end
	return unique
end

local function accentEvents(ctx: Context, policy: AccentPolicy, phrases: { number }, drops: { Drop })
	local times = accentTimes(ctx.map, phrases, drops, policy.dropMinBeats)
	local majors: { Drop }, windowEnds: { number } = {}, {}
	local allBeats = policy.peakAllBeats
	if allBeats ~= nil then
		for _, drop in drops do
			if drop.major then
				table.insert(majors, drop)
				table.insert(windowEnds, timeOf(ctx.map, drop.beat + allBeats))
			end
		end
	end
	local accent: RoomAccent, all: boolean = startAccent(policy), false
	for _, t in accentCandidates(times, windowEnds) do
		local nextAccent: RoomAccent, nextAll: boolean = accentAt(policy, times, majors, windowEnds, t)
		if nextAccent ~= accent or nextAll ~= all then
			local event = add(ctx, Kind.Accent, t, t, beatOf(ctx.map, t))
			event.accent, event.allAccent = nextAccent, nextAll
			accent, all = nextAccent, nextAll
		end
	end
end

local function before(a: SemanticEvent, b: SemanticEvent): boolean
	if a.time ~= b.time then
		return a.time < b.time
	end
	if a.kind ~= b.kind then
		return KIND_ORDER[a.kind] < KIND_ORDER[b.kind]
	end
	if a.beat ~= b.beat then
		return a.beat < b.beat
	end
	return a.id < b.id
end

local function copyState(from: SemanticState, out: SemanticState)
	out.section = from.section
	out.phrase = from.phrase
	out.energy = from.energy
	out.scene = from.scene
	out.accent = from.accent
	out.allAccent = from.allAccent
	out.lastPeakTime = from.lastPeakTime
	out.sinceLastPeak = from.sinceLastPeak
end

-- the state after event, from the state before it
local function applyEvent(state: SemanticState, event: SemanticEvent)
	local kind = event.kind
	if kind == Kind.Phrase then
		state.phrase = event.phrase
	elseif kind == Kind.Section then
		state.section = event.section
	elseif kind == Kind.Scene then
		state.scene = event.scene
	elseif kind == Kind.Peak then
		state.lastPeakTime = event.time
	elseif kind == Kind.Energy then
		local energy = event.energy
		state.energy = if energy ~= nil then energy else state.energy
	elseif kind == Kind.Accent then
		state.accent = event.accent
		state.allAccent = event.allAccent == true
	end
end

function Semantic.newState(): SemanticState
	return { energy = 0, allAccent = false }
end

local function initialState(policy: AccentPolicy?): SemanticState
	local state = Semantic.newState()
	if policy ~= nil then
		state.accent = startAccent(policy)
	end
	return state
end

local function validParams(params: SemanticParams): boolean
	if not (BeatMap.isFinite(params.energyStep) and params.energyStep > 0) then
		return false
	end
	if not (BeatMap.isFinite(params.maxLate) and params.maxLate >= 0) then
		return false
	end
	local policy = params.accent
	if policy == nil then
		return true
	end
	local alternate, allBeats = policy.alternate, policy.peakAllBeats
	if alternate ~= nil and #alternate == 0 then
		return false
	end
	if allBeats ~= nil and not (BeatMap.isFinite(allBeats) and allBeats > 0) then
		return false
	end
	return BeatMap.isFinite(policy.dropMinBeats) and policy.dropMinBeats >= 0
end

-- the events of every kind, unsorted, or nil on an invalid input
local function collect(input: BuildInput): { SemanticEvent }?
	local clock, params = input.clock, input.params
	local ctx: Context = { map = clock.map, maxLate = params.maxLate, events = {} }
	local energy = Energy.build(input.analysis, clock.map)
	phraseEvents(ctx, clock.phrases)
	if not sectionEvents(ctx, input.analysis.sections) or not sceneEvents(ctx, input.score) then
		return nil
	end
	local drops = peakEvents(ctx, input.cues, input.score, energy)
	if drops == nil then
		return nil
	end
	energyEvents(ctx, clock.downbeats, energy, params.energyStep)
	local policy = params.accent
	if policy ~= nil then
		accentEvents(ctx, policy, clock.phrases, drops)
	end
	return ctx.events
end

function Semantic.build(input: BuildInput): Outcome<SemanticStream>
	local events = if validParams(input.params) then collect(input) else nil
	if events == nil then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	table.sort(events, before)
	local ids: { [string]: SemanticEvent } = {}
	local cursorEvents: { ShowEvent } = table.create(#events)
	local initial = initialState(input.params.accent)
	local times: { number }, states: { SemanticState } = table.create(#events), table.create(#events)
	local state = initialState(input.params.accent)
	for i, event in ipairs(events) do
		if ids[event.id] ~= nil then
			return { ok = false, reason = ShowNames.Reason.InvalidInput }
		end
		ids[event.id] = event
		cursorEvents[i] = table.freeze({
			id = event.id,
			time = event.time,
			maxLate = event.maxLate,
			recovery = event.recovery,
		})
		applyEvent(state, event)
		local after = Semantic.newState()
		copyState(state, after)
		times[i], states[i] = event.time, table.freeze(after)
		table.freeze(event)
	end
	local stream: SemanticStream = table.freeze({
		events = table.freeze(events),
		times = table.freeze(times),
		states = table.freeze(states),
		initial = table.freeze(initial),
		clock = input.clock,
		cursorEvents = table.freeze(cursorEvents),
		byId = table.freeze(ids),
	})
	return { ok = true, value = stream }
end

function Semantic.events(stream: SemanticStream): { SemanticEvent }
	return stream.events
end

function Semantic.cursorEvents(stream: SemanticStream): { ShowEvent }
	return stream.cursorEvents
end

function Semantic.byId(stream: SemanticStream, id: string): SemanticEvent?
	return stream.byId[id]
end

function Semantic.window(stream: SemanticStream, fromSec: number, toSec: number): { SemanticEvent }
	if not BeatMap.isFinite(fromSec) or not BeatMap.isFinite(toSec) then
		return NONE
	end
	local first = BeatMap.bisectRight(stream.times, fromSec) + 1
	local last = BeatMap.bisectRight(stream.times, toSec)
	if last < first then
		return NONE
	end
	return table.freeze(table.move(stream.events, first, last, 1, table.create(last - first + 1)))
end

function Semantic.at(stream: SemanticStream, songTime: number, out: SemanticState): boolean
	if not BeatMap.isFinite(songTime) then
		return false
	end
	local k = BeatMap.bisectRight(stream.times, songTime)
	copyState(if k == 0 then stream.initial else stream.states[k], out)
	local lastPeak = out.lastPeakTime
	out.sinceLastPeak = if lastPeak ~= nil then songTime - lastPeak else nil
	return true
end

return table.freeze(Semantic)
