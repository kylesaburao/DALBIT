--!strict
-- The show core's intensity envelopes (brief 41 item 15; archive docs/12 "Intensity envelope vocabulary"): the nine
-- envelopes a SceneSpec names, each a pure function of the beat over Patterns, so a seek or a late join agrees with
-- every frame (A04, A11), and none changes the beat map (I04). In a cue [b0, b1) with levels floor and peak
-- (SceneSpec.floor, .peak), at beat b, for a fixture's GroupSlot, under the frame's subdivision e (every, below):
--   - steady: peak, constant (the entry and exit fades are the transitions');
--   - breathing: Patterns.breathing over periodBeats from b0, floor to peak and back;
--   - soft_pulse: Patterns.pulse every e beats from b0, pulseWidth wide, floor to peak, every fixture together;
--   - alternating: the groups take turns: group g of G pulses on the subdivisions n = g - 1 (mod G) of e from b0, so
--     the rig as a whole pulses once per e;
--   - paired_pulse: Patterns.pairedPulse every e from b0 by the slot's side (Groupings.side: odd groups A on the even
--     subdivisions, even groups B on the odd), as HAMMER's pairs;
--   - event_pulse: a pulse pulseWidth wide at each fired event: the cue's events are the config's event beats inside
--     [b0, b1), or every beat b0, b0 + 1, ... when the config has none; at compile they are thinned for each
--     subdivision pulseEvery 2^k (k >= 0) greedily from b0, an event firing only at least that many beats after the
--     last fired one, so the fired events never come closer than e;
--   - rising: floor + (peak - floor) x, x = (b - b0) / (b1 - b0) clamped to [0, 1], monotone up over the cue;
--   - falling: peak - (peak - floor) x, monotone down;
--   - impact: a high-contrast hit on each subdivision: floor + (peak - floor) Patterns.decayPulse(b, e, pulseWidth,
--     b0), at peak on the subdivision and decaying with pulseWidth beats' constant.
-- Pulsing envelopes (soft_pulse, alternating, paired_pulse, event_pulse, impact) take e from every: the frame's
-- Comfort.subdivision of pulseEvery at the beat's length under the player's flash cap (never faster than flashMaxRate),
-- nil under reduced motion or a cap or beat length that isn't finite and positive, and with e nil they hold at floor.
-- The others ignore e.
--
-- API:
--   Envelopes.pulsing(envelope) -> boolean                      whether the envelope takes every
--   Envelopes.valid(spec) -> boolean                            0 <= floor <= peak <= 1, periodBeats, pulseEvery finite
--                                                                and positive, 0 < pulseWidth <= pulseEvery
--   Envelopes.subdivision(every, beatSeconds, comfort) -> number?   a pulse of every beats' frame subdivision (the
--                                                                flash cap's), nil holding at floor
--   Envelopes.every(spec, beatSeconds, comfort) -> number?      subdivision(spec.pulseEvery, ...)
--   Envelopes.compile(spec, cue, eventBeats?) -> EnvelopeCue    compile time, frozen
--   Envelopes.fired(envelope, every) -> { number }              event_pulse's fired events at subdivision every: the
--                                                                first level whose spacing reaches every, else the
--                                                                last (empty for the other envelopes); allocates nothing
--   Envelopes.light(envelope, slot, beat, every) -> number      allocates nothing
-- Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, SceneTypes, BeatMap, Comfort, Groupings, Patterns and
-- Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.Envelopes. Mirror of studio/club/client/Show/Envelopes.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local BeatMap = require("./BeatMap")
local Comfort = require("./Comfort")
local Groupings = require("./Groupings")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type ScoreCue = ShowTypes.ScoreCue
type ComfortPolicy = ShowTypes.ComfortPolicy
type Envelope = ShowTypes.Envelope
type GroupSlot = SceneTypes.GroupSlot

-- one cue's envelope: its spec and span, and for event_pulse the fired events per subdivision level (fired[k + 1]
-- at pulseEvery 2^k, the last level holding the cue's first event alone); empty for the other envelopes
export type EnvelopeCue = {
	spec: SceneSpec,
	startBeat: number,
	endBeat: number,
	fired: { { number } },
}

local ENVELOPE = ShowNames.Envelope
-- shares and intensities are in [0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1
-- the subdivision steps by doubling, as Comfort's
local SUBDIVISION_STEP = 2
-- the share of a subdivision a level match may be off by float error
local LEVEL_TOLERANCE = 1e-9
-- an absent event mask's step: every beat
local BEAT = 1
-- the fired events of an envelope that fires none
local NO_EVENTS: { number } = table.freeze({})

local Envelopes = {}

function Envelopes.pulsing(kind: Envelope): boolean
	return kind == ENVELOPE.SoftPulse
		or kind == ENVELOPE.Alternating
		or kind == ENVELOPE.PairedPulse
		or kind == ENVELOPE.EventPulse
		or kind == ENVELOPE.Impact
end

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

function Envelopes.valid(spec: SceneSpec): boolean
	return spec.floor >= SHARE_MIN
		and spec.floor <= spec.peak
		and spec.peak <= SHARE_MAX
		and positive(spec.periodBeats)
		and positive(spec.pulseEvery)
		and spec.pulseWidth > 0
		and spec.pulseWidth <= spec.pulseEvery
end

function Envelopes.subdivision(every: number, beatSeconds: number, comfort: ComfortPolicy): number?
	local rate = comfort.flashMaxRate
	if not Comfort.allowsPulse(comfort) or not positive(rate) or not positive(beatSeconds) then
		return nil
	end
	return Comfort.subdivision(beatSeconds, every, rate)
end

function Envelopes.every(spec: SceneSpec, beatSeconds: number, comfort: ComfortPolicy): number?
	return Envelopes.subdivision(spec.pulseEvery, beatSeconds, comfort)
end

-- the cue's events, in order
local function eventsOf(cue: ScoreCue, eventBeats: { number }?): { number }
	local out: { number } = {}
	if eventBeats == nil then
		local beat = cue.startBeat
		while beat < cue.endBeat do
			table.insert(out, beat)
			beat += BEAT
		end
		return out
	end
	for _, beat in eventBeats do
		if beat >= cue.startBeat and beat < cue.endBeat then
			table.insert(out, beat)
		end
	end
	return out
end

-- the events fired at each subdivision level, greedily from the cue's start
local function thinned(events: { number }, pulseEvery: number, span: number): { { number } }
	local levels: { { number } } = {}
	local spacing = pulseEvery
	repeat
		local fired: { number } = {}
		for _, beat in events do
			if #fired == 0 or beat - fired[#fired] >= spacing then
				table.insert(fired, beat)
			end
		end
		table.insert(levels, table.freeze(fired))
		spacing *= SUBDIVISION_STEP
	until #fired <= 1 or spacing > span
	return levels
end

function Envelopes.compile(spec: SceneSpec, cue: ScoreCue, eventBeats: { number }?): EnvelopeCue
	local fired: { { number } } = {}
	if spec.envelope == ENVELOPE.EventPulse then
		fired = thinned(eventsOf(cue, eventBeats), spec.pulseEvery, cue.endBeat - cue.startBeat)
	end
	return table.freeze({
		spec = spec,
		startBeat = cue.startBeat,
		endBeat = cue.endBeat,
		fired = table.freeze(fired),
	})
end

-- the cue's share elapsed, clamped to [0, 1]
local function progress(envelope: EnvelopeCue, beat: number): number
	local span = envelope.endBeat - envelope.startBeat
	return math.clamp((beat - envelope.startBeat) / span, 0, 1)
end

function Envelopes.fired(envelope: EnvelopeCue, every: number): { number }
	local levels = envelope.fired
	if #levels == 0 then
		return NO_EVENTS
	end
	local level, spacing = 1, envelope.spec.pulseEvery
	while level < #levels and spacing < every * (1 - LEVEL_TOLERANCE) do
		level += 1
		spacing *= SUBDIVISION_STEP
	end
	return levels[level]
end

local function eventPulse(envelope: EnvelopeCue, beat: number, every: number): number
	local spec = envelope.spec
	local fired = Envelopes.fired(envelope, every)
	local k = BeatMap.bisectRight(fired, beat)
	if k == 0 or beat - fired[k] >= spec.pulseWidth then
		return spec.floor
	end
	return Patterns.pulse(beat, spec.pulseWidth, spec.pulseWidth, fired[k], spec.floor, spec.peak)
end

-- a pulsing envelope's level at the subdivision every
local function pulsed(envelope: EnvelopeCue, slot: GroupSlot, beat: number, every: number): number
	local spec = envelope.spec
	local kind, b0, floor, peak, width = spec.envelope, envelope.startBeat, spec.floor, spec.peak, spec.pulseWidth
	if kind == ENVELOPE.SoftPulse then
		return Patterns.pulse(beat, every, width, b0, floor, peak)
	elseif kind == ENVELOPE.Alternating then
		return Patterns.pulse(beat, slot.groupCount * every, width, b0 + (slot.group - 1) * every, floor, peak)
	elseif kind == ENVELOPE.PairedPulse then
		return Patterns.pairedPulse(beat, Groupings.side(slot), every, width, b0, floor, peak)
	elseif kind == ENVELOPE.EventPulse then
		return eventPulse(envelope, beat, every)
	end
	return floor + (peak - floor) * Patterns.decayPulse(beat, every, width, b0)
end

function Envelopes.light(envelope: EnvelopeCue, slot: GroupSlot, beat: number, every: number?): number
	local spec = envelope.spec
	local kind: Envelope = spec.envelope
	if Envelopes.pulsing(kind) then
		return if every ~= nil then pulsed(envelope, slot, beat, every) else spec.floor
	elseif kind == ENVELOPE.Steady then
		return spec.peak
	elseif kind == ENVELOPE.Breathing then
		return Patterns.breathing(beat, spec.periodBeats, envelope.startBeat, spec.floor, spec.peak)
	elseif kind == ENVELOPE.Rising then
		return spec.floor + (spec.peak - spec.floor) * progress(envelope, beat)
	end
	return spec.peak - (spec.peak - spec.floor) * progress(envelope, beat)
end

return table.freeze(Envelopes)
