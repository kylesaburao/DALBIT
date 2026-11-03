--!strict
-- RoomEvents: the special-effect events (brief 41 item 19), the jets, confetti and virtual sparks bursts a track's
-- peaks fire under each cue's event row (archive docs/10 "Event scheduling" and "Scarcity, pause and interruption",
-- docs/12's per-scene permissions). Compiled once per track into a frozen list of RoomEvents the venue's renderer plays
-- through EventCursor: each is a one-shot with recovery skip_on_seek, so a join or a seek never replays a burst (I06).
-- Puffs are the atmosphere's bursts and are not an event-row family here.
--
-- Rules, per event-row family (jets, confetti, sparks, in that order):
--   - a peak's cue is the first cue whose [startBeat, endBeat) holds the peak's beat; a peak in no cue fires nothing;
--   - the cue's row (nil: BASELINE, nothing) permits the family: off never fires; selected_peak fires only on the
--     track's selected peak; event_peak, the wider permission, fires on every major peak and on the selected peak;
--   - a family with no emitters in input.emitters has no renderer and fires nothing;
--   - scarcity: the selected peak is taken first, then the other permitted peaks in (time, beat) order; a peak is kept
--     while the family has fewer than params.cap bursts and it is at least params.cooldown seconds from every kept
--     burst of the family (cooldown and cap count peaks, not the steps below);
--   - sequencing: a kept burst picks one of params.sequences by KeyedRandom.unit(track key, family, the cue's
--     variation, the beat key), and steps over the family's emitters in their passed (left-to-right) order: left_right
--     one emitter a step, mirrored the pair from both ends inward a step, all_at_once one step. Step k is one RoomEvent
--     at the peak's time plus (k - 1) * params.stagger, carrying that step's emitter ids;
--   - each event: id `<family>:<beat key>:<step>`, the beat key being the beat's integer text (KeyedRandom.fromInt)
--     for an integer beat, else BEAT_KEY_FORMAT; duration, maxLate from params; intensity minIntensity +
--     (1 - minIntensity) * the peak's energy; seed KeyedRandom.hash(track key, id); recovery
--     ShowNames.Recovery.SkipOnSeek;
--   - the output is sorted by (time, id), the order EventCursor uses, and frozen with each event and its emitter list.
-- Flash: a family whose params set flash (the jets, by the venue's params) sends one onset per event to the
-- aggregate flash guard; RoomEvents.accept keeps the guard's accepted ones and passes every non-flash event through.
-- Reduce motion changes nothing here: the guard drops flash onsets under it.
--
--   RoomEvents.compile(input: CompileInput) -> Outcome<{ RoomEvent }>
--       fails with Reason.InvalidInput for: a cue with a non-finite or empty beat span or a variation that is not a
--       finite integer; a peak with a non-finite time or beat or an energy outside [0, 1]; more than one selected
--       peak; a missing or invalid family params entry (negative or non-finite cooldown, stagger or maxLate, a cap
--       that is not a finite integer >= 0, a duration <= 0, minIntensity outside [0, 1], no sequences, a non-finite
--       priority); an empty or repeated emitter id within a family; two peaks with one beat key (so every event id
--       is unique)
--   RoomEvents.onsets(events: { RoomEvent }, params: EventParams, out: { Onset }) -> number
--       appends to out one onset (the event's id and time, its family's priority) per event of a flash family, in the
--       events' order, and returns how many it appended
--   RoomEvents.accept(events: { RoomEvent }, params: EventParams, acceptedIds: { [string]: boolean }) -> { RoomEvent }
--       a frozen list of the events in order, a flash family's only when acceptedIds[id] is true
--   RoomEvents.cursorEvents(events: { RoomEvent }) -> { ShowEvent }
--       a frozen list of frozen ShowEvents with each event's id, time, maxLate and recovery, in the events' order, for
--       EventCursor.new (strict Luau won't take a { RoomEvent } as a { ShowEvent }). Build it once per compiled list,
--       never per frame. Every RoomEvent list (jets, confetti, sparks and the atmosphere's puffs) goes to EventCursor
--       through it
--   RoomEvents.byId(events: { RoomEvent }) -> { [string]: RoomEvent }
--       a frozen map from each event's id to the event, so a fired ShowEvent finds its RoomEvent; ids are unique in a
--       compiled list (EventCursor.new fails on a repeat), and a repeated id keeps its first event
--   RoomEvents.Sequence: the EventSequence names (LeftRight, Mirrored, AllAtOnce)
--   RoomEvents.FAMILIES: the event-row families in compile order
-- Pure Luau: no Roblox API, no Kit, no venue names; no module-level mutable state (only frozen constants), so two
-- venues' compiles share nothing; every value is passed in and everything compile builds is in what it returns.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.RoomEvents. Mirror of studio/club/client/Show/RoomEvents.luau.
local BeatMap = require("./BeatMap")
local KeyedRandom = require("./KeyedRandom")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type RoomEvent = RoomTypes.RoomEvent
type EventRow = RoomTypes.EventRow
type EventFamily = RoomTypes.EventFamily
type EventPermission = RoomTypes.EventPermission
type EventSequence = RoomTypes.EventSequence
type EventParams = RoomTypes.EventParams
type EventFamilyParams = RoomTypes.EventFamilyParams
type EventEmitters = RoomTypes.EventEmitters
type PeakMark = RoomTypes.PeakMark
type Onset = RoomTypes.Onset
type ShowEvent = ShowTypes.ShowEvent

-- one cue as the composer passes it: its beat span, its variation (an integer) and its event row (nil: BASELINE)
export type EventCue = { startBeat: number, endBeat: number, variation: number, row: EventRow? }

export type CompileInput = {
	trackKey: string,
	cues: { EventCue },
	peaks: { PeakMark },
	emitters: EventEmitters,
	params: EventParams,
}

-- a permitted peak and the cue it lies in
type Candidate = { peak: PeakMark, cue: EventCue, key: string }

local SEQUENCE: { LeftRight: EventSequence, Mirrored: EventSequence, AllAtOnce: EventSequence } = {
	LeftRight = "left_right",
	Mirrored = "mirrored",
	AllAtOnce = "all_at_once",
}

local FAMILIES: { EventFamily } =
	{ RoomNames.EventFamily.Jets, RoomNames.EventFamily.Confetti, RoomNames.EventFamily.Sparks }

-- the parts of an event id are joined by this
local ID_SEPARATOR = ":"
-- a non-integer beat's key: six decimals, finer than any beat the analysis places
local BEAT_KEY_FORMAT = "%.6f"

local RoomEvents = {}
RoomEvents.Sequence = table.freeze(SEQUENCE)
RoomEvents.FAMILIES = table.freeze(FAMILIES)

local function invalid<T>(): Outcome<T>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function isUnit(x: number): boolean
	return BeatMap.isFinite(x) and x >= 0 and x <= 1
end

local function isNonNegative(x: number): boolean
	return BeatMap.isFinite(x) and x >= 0
end

local function isInteger(x: number): boolean
	return BeatMap.isFinite(x) and x == math.floor(x)
end

local function isSequence(s: EventSequence): boolean
	return s == SEQUENCE.LeftRight or s == SEQUENCE.Mirrored or s == SEQUENCE.AllAtOnce
end

local function validFamilyParams(p: EventFamilyParams?): boolean
	if p == nil then
		return false
	end
	if not (isNonNegative(p.cooldown) and isNonNegative(p.stagger) and isNonNegative(p.maxLate)) then
		return false
	end
	if not (isInteger(p.cap) and p.cap >= 0 and BeatMap.isFinite(p.duration) and p.duration > 0) then
		return false
	end
	if not (isUnit(p.minIntensity) and BeatMap.isFinite(p.priority) and #p.sequences > 0) then
		return false
	end
	for _, s: EventSequence in p.sequences do
		if not isSequence(s) then
			return false
		end
	end
	return true
end

local function validEmitters(emitters: EventEmitters): boolean
	for _, ids in emitters do
		local seen: { [string]: boolean } = {}
		for _, id in ids do
			if id == "" or seen[id] ~= nil then
				return false
			end
			seen[id] = true
		end
	end
	return true
end

local function validCues(cues: { EventCue }): boolean
	for _, cue in cues do
		if not (BeatMap.isFinite(cue.startBeat) and BeatMap.isFinite(cue.endBeat) and cue.startBeat < cue.endBeat) then
			return false
		end
		if not isInteger(cue.variation) then
			return false
		end
	end
	return true
end

local function beatKey(beat: number): string
	if isInteger(beat) then
		return KeyedRandom.fromInt(beat)
	end
	return string.format(BEAT_KEY_FORMAT, beat)
end

local function validPeaks(peaks: { PeakMark }): boolean
	local selected = 0
	local keys: { [string]: boolean } = {}
	for _, peak in peaks do
		if not (BeatMap.isFinite(peak.time) and BeatMap.isFinite(peak.beat) and isUnit(peak.energy)) then
			return false
		end
		local key = beatKey(peak.beat)
		if keys[key] ~= nil then
			return false
		end
		keys[key] = true
		if peak.selected then
			selected += 1
		end
	end
	return selected <= 1
end

local function validInput(input: CompileInput): boolean
	for _, family: EventFamily in FAMILIES do
		if not validFamilyParams(input.params[family]) then
			return false
		end
	end
	return validCues(input.cues) and validPeaks(input.peaks) and validEmitters(input.emitters)
end

-- the row's permission for an event-row family; nil for a family the row has no field for
local function permissionOf(row: EventRow, family: EventFamily): EventPermission?
	if family == RoomNames.EventFamily.Jets then
		return row.jets
	elseif family == RoomNames.EventFamily.Confetti then
		return row.confetti
	elseif family == RoomNames.EventFamily.Sparks then
		return row.sparks
	end
	return nil
end

local function permits(permission: EventPermission?, peak: PeakMark): boolean
	if permission == RoomNames.EventPermission.SelectedPeak then
		return peak.selected
	elseif permission == RoomNames.EventPermission.EventPeak then
		return peak.major or peak.selected
	end
	return false
end

local function cueOf(cues: { EventCue }, beat: number): EventCue?
	for _, cue in cues do
		if beat >= cue.startBeat and beat < cue.endBeat then
			return cue
		end
	end
	return nil
end

-- the family's permitted peaks, the selected one first, then by (time, beat)
local function candidatesOf(input: CompileInput, family: EventFamily): { Candidate }
	local list: { Candidate } = {}
	for _, peak in input.peaks do
		local cue = cueOf(input.cues, peak.beat)
		if cue ~= nil and cue.row ~= nil and permits(permissionOf(cue.row, family), peak) then
			table.insert(list, { peak = peak, cue = cue, key = beatKey(peak.beat) })
		end
	end
	table.sort(list, function(a: Candidate, b: Candidate): boolean
		if a.peak.selected ~= b.peak.selected then
			return a.peak.selected
		end
		if a.peak.time ~= b.peak.time then
			return a.peak.time < b.peak.time
		end
		return a.peak.beat < b.peak.beat
	end)
	return list
end

-- the candidates the family's cap and cooldown keep
local function scarce(candidates: { Candidate }, params: EventFamilyParams): { Candidate }
	local kept: { Candidate } = {}
	for _, candidate in candidates do
		if #kept >= params.cap then
			break
		end
		local clear = true
		for _, other in kept do
			if math.abs(candidate.peak.time - other.peak.time) < params.cooldown then
				clear = false
				break
			end
		end
		if clear then
			table.insert(kept, candidate)
		end
	end
	return kept
end

-- the emitter ids of each step of a sequence over ids
local function stepsOf(sequence: EventSequence, ids: { string }): { { string } }
	local n = #ids
	if sequence == SEQUENCE.AllAtOnce then
		return { table.clone(ids) }
	end
	local steps: { { string } } = {}
	if sequence == SEQUENCE.LeftRight then
		for i = 1, n do
			table.insert(steps, { ids[i] })
		end
		return steps
	end
	for i = 1, math.ceil(n / 2) do
		local mirror = n + 1 - i
		table.insert(steps, if mirror == i then { ids[i] } else { ids[i], ids[mirror] })
	end
	return steps
end

local function sequenceOf(
	trackKey: string,
	family: EventFamily,
	candidate: Candidate,
	params: EventFamilyParams
): EventSequence
	local unit = KeyedRandom.unit({ trackKey, family, KeyedRandom.fromInt(candidate.cue.variation), candidate.key })
	return params.sequences[math.min(#params.sequences, math.floor(unit * #params.sequences) + 1)]
end

-- appends the kept candidates' events to out
local function appendEvents(
	input: CompileInput,
	family: EventFamily,
	ids: { string },
	kept: { Candidate },
	out: { RoomEvent }
)
	local params = input.params[family]
	for _, candidate in kept do
		local peak = candidate.peak
		local steps = stepsOf(sequenceOf(input.trackKey, family, candidate, params), ids)
		local intensity = params.minIntensity + (1 - params.minIntensity) * peak.energy
		for step, emitterIds in steps do
			local id = table.concat({ family, candidate.key, KeyedRandom.fromInt(step) }, ID_SEPARATOR)
			table.insert(
				out,
				table.freeze({
					id = id,
					time = peak.time + (step - 1) * params.stagger,
					maxLate = params.maxLate,
					recovery = ShowNames.Recovery.SkipOnSeek,
					family = family,
					emitterIds = table.freeze(emitterIds),
					duration = params.duration,
					intensity = intensity,
					seed = KeyedRandom.hash({ input.trackKey, id }),
				})
			)
		end
	end
end

local function before(a: RoomEvent, b: RoomEvent): boolean
	if a.time ~= b.time then
		return a.time < b.time
	end
	return a.id < b.id
end

function RoomEvents.compile(input: CompileInput): Outcome<{ RoomEvent }>
	if not validInput(input) then
		return invalid()
	end
	local events: { RoomEvent } = {}
	for _, family: EventFamily in FAMILIES do
		local ids = input.emitters[family]
		if ids ~= nil and #ids > 0 then
			appendEvents(input, family, ids, scarce(candidatesOf(input, family), input.params[family]), events)
		end
	end
	table.sort(events, before)
	return { ok = true, value = table.freeze(events) }
end

local function isFlash(params: EventParams, family: EventFamily): boolean
	local p = params[family]
	return p ~= nil and p.flash
end

function RoomEvents.onsets(events: { RoomEvent }, params: EventParams, out: { Onset }): number
	local count = 0
	for _, event in events do
		if isFlash(params, event.family) then
			table.insert(out, { id = event.id, time = event.time, priority = params[event.family].priority })
			count += 1
		end
	end
	return count
end

function RoomEvents.accept(
	events: { RoomEvent },
	params: EventParams,
	acceptedIds: { [string]: boolean }
): { RoomEvent }
	local kept: { RoomEvent } = {}
	for _, event in events do
		if not isFlash(params, event.family) or acceptedIds[event.id] == true then
			table.insert(kept, event)
		end
	end
	return table.freeze(kept)
end

function RoomEvents.cursorEvents(events: { RoomEvent }): { ShowEvent }
	local list: { ShowEvent } = table.create(#events)
	for i, event in events do
		list[i] = table.freeze({ id = event.id, time = event.time, maxLate = event.maxLate, recovery = event.recovery })
	end
	return table.freeze(list)
end

function RoomEvents.byId(events: { RoomEvent }): { [string]: RoomEvent }
	local map: { [string]: RoomEvent } = {}
	for _, event in events do
		if map[event.id] == nil then
			map[event.id] = event
		end
	end
	return table.freeze(map)
end

return table.freeze(RoomEvents)
