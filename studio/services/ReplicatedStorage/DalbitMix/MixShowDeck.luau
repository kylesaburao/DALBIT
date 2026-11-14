--!strict
-- MixShowDeck: which deck a venue's lights follow through a player's mix, as one state machine (docs/detail-notes/61/venue-dj-prep.md
-- section 3, "Option 4"). Pure Luau, no Roblox API; requires DeckMath, MixAirRule, MixBeat, MixConfig, MixJudge and MixNames. The server feeds
-- it one Sample on the judge's cadence (MixConfig.Judge.SampleSeconds) and publishes the Change it returns as ShowDeck and ShowAt.
-- The rule:
--   - the show deck follows the deck carrying the bassline: each deck is compared by its effective bass (MixJudge.deckLevels: bass
--     curve x LOW gain x the filter's pass at 100 Hz x fader x crossfader gain), or by its full level when neither bass is audible
--     (MixJudge.isAudible, MixConfig.Silence.Audible); a deck that is not on air (MixAirRule: stopped, its fader down or the
--     crossfader cutting it) never leads, however quiet or loud its passage is;
--   - when the other deck passes the show deck and stays above it for Config.HoldBeats of its own beats (a kick-for-kick overlap
--     does not flicker), the switch is set for its next downbeat (MixConfig.Takeback.BeatsPerBar beats a bar, the bar lines on its
--     analysis grid by MixBeat.phrasePosition), in server time at its speed: at most one bar ahead, now when it sits on one;
--   - a set switch is published at once (ShowAt ahead of now) and holds until ShowAt, whatever the bass does meanwhile;
--   - when a deck the lights are on is lost (not on air: the show deck, and while a switch is set the
--     deck still lit as well) the switch is at once, to the leading heard deck, else to none; with no show deck the leading
--     heard deck takes it at once;
--   - nothing reads the show deck's position, so a loop or a cue jump on it is no switch (its own show seeks).
-- Phases: Dark (no show deck), Showing (a show deck, no challenger), Rising (the other deck leads, since a time), Pending (the
-- switch from the lit deck `from` to the published deck lands at `at`). Events: Lead (the deck that leads this sample, with its
-- beat length and next downbeat when it is not the show deck) and Lost (a deck the lights are on is lost, or there is none:
-- `deck` the leading heard deck to take over, or nil).
--   MixShowDeck.new() -> State                                         Dark
--   MixShowDeck.deckInput(id, deck, track, channel, crossfader, now)   the DeckInput of one deck at server time now, its bass and
--       level from MixJudge.deckLevels, its position and speed from DeckMath
--   MixShowDeck.eventOf(state, sample) -> Event                        the one event a sample is
--   MixShowDeck.transition(state, event) -> (State, Change?)           the next state (a new table) and the published values when
--       they change: { showDeck (nil for none), showAt (server time) }
--   MixShowDeck.step(state, sample) -> (State, Change?)                transition(state, eventOf(state, sample))
--   MixShowDeck.handles(phase, kind) -> boolean                        the transition table has the pair (every pair is there)
--   MixShowDeck.litAt(showDeck, showAt, now) -> DeckId?                the deck a show is lit from at server time now by the
--       published values as read off the attributes: before showAt the other deck (a set switch still to land; a switch at
--       once lands at its own now), from showAt (or with no number there) showDeck; nil for none (showDeck nil or no
--       MixNames.Deck id). The one lit rule: the server's stage hold and the clients' rig on-air source both read it
--   MixShowDeck.publishedDeck(showDeck) -> DeckId?                    a ShowDeck as read off its attribute: the deck, nil for none
--       (not a MixNames.Deck id), as litAt reads it
--   MixShowDeck.seeded(showDeck, showAt, now) -> State                 the state a published switch stands for at server time
--       now, read as litAt reads it: Pending (from the other deck) while showAt is a number ahead of now, else Showing; Dark
--       for none. Rising is never published, so a seeded state starts its own hold from its next sample
-- Types: DeckInput, Sample, State, Event, Change. Names: Phase, Kind. Values: Config.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixShowDeck. Tested by tests/mix_show_deck.luau.
local DeckMath = require("./DeckMath")
local MixAirRule = require("./MixAirRule")
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")
local MixJudge = require("./MixJudge")
local MixNames = require("./MixNames")
local MixState = require("./MixState")

local Deck = MixNames.Deck

type DeckId = MixNames.DeckId

local Phase = table.freeze({ Dark = "Dark", Showing = "Showing", Rising = "Rising", Pending = "Pending" })
local Kind = table.freeze({ Lead = "Lead", Lost = "Lost" })
local Config = table.freeze({
	HoldBeats = 1, -- the incoming deck's beats it must lead for before a switch is set (the doc's hysteresis)
})
local BEATS_PER_BAR = MixConfig.Takeback.BeatsPerBar

-- one deck at the sample's time: nil in a Sample's decks for a deck with no track
export type DeckInput = {
	bass: number, -- the effective bass (MixJudge.deckLevels)
	level: number, -- the full level (MixJudge.deckLevels)
	onAir: boolean, -- MixAirRule: playing out, its fader up and the crossfader letting it through
	track: MixBeat.Track, -- its analysis: the beat grid and the bar lines
	pos: number, -- song seconds at now
	speed: number, -- DeckMath.speed: song seconds per server second
}
export type Sample = { now: number, decks: { [string]: DeckInput } }
export type State = {
	phase: string,
	deck: DeckId?, -- the published show deck (Pending: the incoming one)
	since: number?, -- Rising: when the other deck took the lead
	at: number?, -- Pending: when the switch lands
	from: DeckId?, -- Pending: the deck still lit until then
}
export type Event = {
	kind: string,
	now: number,
	deck: DeckId?, -- Lead: the leading deck; Lost: the leading heard deck to take over, nil for none
	beatSeconds: number?, -- Lead by the other deck: its beat in server seconds
	downbeatAt: number?, -- Lead by the other deck: its next downbeat in server time
}
export type Change = { showDeck: DeckId?, showAt: number }

local MixShowDeck = {}
MixShowDeck.Phase = Phase
MixShowDeck.Kind = Kind
MixShowDeck.Config = Config

function MixShowDeck.new(): State
	return { phase = Phase.Dark, deck = nil, since = nil, at = nil, from = nil }
end

function MixShowDeck.deckInput(
	id: DeckId,
	deck: MixState.DeckState,
	track: MixBeat.Track,
	channel: MixState.ChannelState,
	crossfader: number,
	now: number
): DeckInput
	local pos = DeckMath.position(deck, now)
	local levels = MixJudge.deckLevels(id, deck, MixBeat.curvesAt(track, pos), channel, crossfader)
	return {
		bass = levels.bass,
		level = levels.level,
		onAir = MixAirRule.onAir(id, deck, channel, crossfader),
		track = track,
		pos = pos,
		speed = DeckMath.speed(deck),
	}
end

local function otherDeck(id: DeckId): DeckId
	return if id == Deck.A then Deck.B else Deck.A
end

local function heard(input: DeckInput?): boolean
	return input ~= nil and input.onAir
end

-- Whether the sample compares by bass: some heard deck's bass is audible.
local function byBass(sample: Sample): boolean
	for _, id in Deck.Ids do
		local input = sample.decks[id]
		if heard(input) and MixJudge.isAudible((input :: DeckInput).bass) then
			return true
		end
	end
	return false
end

local function measure(input: DeckInput, bass: boolean): number
	return if bass then input.bass else input.level
end

-- The heard deck that leads (deck A first on a tie), nil when none is heard.
local function leaderOf(sample: Sample): DeckId?
	local bass = byBass(sample)
	local best: DeckId? = nil
	local bestValue = -math.huge
	for _, id in Deck.Ids do
		local input = sample.decks[id]
		if heard(input) and measure(input, bass) > bestValue then
			best, bestValue = id, measure(input, bass)
		end
	end
	return best
end

-- The song second of a whole beat number on the grid, extended past either end at the end interval's pace (MixBeat.beatNumberAt's inverse).
local function songTimeOfBeat(track: MixBeat.Track, number: number): number
	local beats = track.beats
	local count = #beats
	local i = number - track.firstBeat + 1
	if i < 1 then
		return beats[1] - (1 - i) * (beats[2] - beats[1])
	elseif i > count then
		return beats[count] + (i - count) * (beats[count] - beats[count - 1])
	end
	return beats[i]
end

-- The deck's beat in server seconds and its next downbeat in server time (now when it sits on one).
local function beatAndDownbeat(input: DeckInput, now: number): (number, number)
	local track = input.track
	local number = MixBeat.beatNumberAt(track, input.pos)
	local whole = math.floor(number)
	local beatSeconds = (songTimeOfBeat(track, whole + 1) - songTimeOfBeat(track, whole)) / input.speed
	local ahead = (BEATS_PER_BAR - MixBeat.phrasePosition(track, input.pos, BEATS_PER_BAR)) % BEATS_PER_BAR
	local downbeat = math.floor(number + ahead + 0.5) -- a whole beat number: the bar line (+0.5 rounds)
	return beatSeconds, now + (songTimeOfBeat(track, downbeat) - input.pos) / input.speed
end

function MixShowDeck.eventOf(state: State, sample: Sample): Event
	local now = sample.now
	local show = state.deck
	-- the deck still lit while a set switch has not landed
	local lit = if state.at ~= nil and now < state.at then state.from else nil
	if show == nil or not heard(sample.decks[show]) or (lit ~= nil and not heard(sample.decks[lit])) then
		return { kind = Kind.Lost, now = now, deck = leaderOf(sample), beatSeconds = nil, downbeatAt = nil }
	end
	local otherId = otherDeck(show)
	local other = sample.decks[otherId]
	local bass = byBass(sample)
	if heard(other) and measure(other, bass) > measure(sample.decks[show], bass) then
		local beatSeconds, downbeatAt = beatAndDownbeat(other, now)
		return { kind = Kind.Lead, now = now, deck = otherId, beatSeconds = beatSeconds, downbeatAt = downbeatAt }
	end
	return { kind = Kind.Lead, now = now, deck = show, beatSeconds = nil, downbeatAt = nil }
end

type Handler = (s: State, e: Event) -> (State, Change?)

local function showing(deck: DeckId): State
	return { phase = Phase.Showing, deck = deck, since = nil, at = nil, from = nil }
end

-- the switch at once: to the event's deck, or to none
local function takeOver(s: State, e: Event): (State, Change?)
	local deck = e.deck
	if deck == nil then
		if s.phase == Phase.Dark then
			return s, nil
		end
		return MixShowDeck.new(), { showDeck = nil, showAt = e.now }
	end
	return showing(deck), { showDeck = deck, showAt = e.now }
end

local function lead(s: State, e: Event): (State, Change?)
	if e.deck == s.deck then
		return showing(s.deck :: DeckId), nil
	end
	local since = if s.phase == Phase.Rising then s.since :: number else e.now
	if e.now - since < Config.HoldBeats * (e.beatSeconds :: number) then
		return { phase = Phase.Rising, deck = s.deck, since = since, at = nil, from = nil }, nil
	end
	local at = e.downbeatAt :: number
	return { phase = Phase.Pending, deck = e.deck, since = nil, at = at, from = s.deck }, {
		showDeck = e.deck,
		showAt = at,
	}
end

-- a set switch holds until it lands, then the deck is Showing and the event is read as such
local function pendingLead(s: State, e: Event): (State, Change?)
	if e.now < (s.at :: number) then
		return s, nil
	end
	return lead(showing(s.deck :: DeckId), e)
end

local TRANSITIONS: { [string]: { [string]: Handler } } = table.freeze({
	[Phase.Dark] = table.freeze({ [Kind.Lead] = takeOver, [Kind.Lost] = takeOver }),
	[Phase.Showing] = table.freeze({ [Kind.Lead] = lead, [Kind.Lost] = takeOver }),
	[Phase.Rising] = table.freeze({ [Kind.Lead] = lead, [Kind.Lost] = takeOver }),
	[Phase.Pending] = table.freeze({ [Kind.Lead] = pendingLead, [Kind.Lost] = takeOver }),
})

function MixShowDeck.transition(state: State, event: Event): (State, Change?)
	return TRANSITIONS[state.phase][event.kind](state, event)
end

function MixShowDeck.step(state: State, sample: Sample): (State, Change?)
	return MixShowDeck.transition(state, MixShowDeck.eventOf(state, sample))
end

function MixShowDeck.publishedDeck(showDeck: unknown): DeckId?
	if type(showDeck) ~= "string" or table.find(Deck.Ids, showDeck) == nil then
		return nil
	end
	return showDeck :: DeckId
end

-- a published switch still to land at server time now
local function ahead(showAt: unknown, now: number): boolean
	return type(showAt) == "number" and now < showAt
end

function MixShowDeck.litAt(showDeck: unknown, showAt: unknown, now: number): DeckId?
	local deck = MixShowDeck.publishedDeck(showDeck)
	if deck == nil then
		return nil
	end
	if ahead(showAt, now) then
		return otherDeck(deck)
	end
	return deck
end

function MixShowDeck.seeded(showDeck: unknown, showAt: unknown, now: number): State
	local deck = MixShowDeck.publishedDeck(showDeck)
	if deck == nil then
		return MixShowDeck.new()
	end
	if ahead(showAt, now) then
		return { phase = Phase.Pending, deck = deck, since = nil, at = showAt :: number, from = otherDeck(deck) }
	end
	return showing(deck)
end

function MixShowDeck.handles(phase: string, kind: string): boolean
	local row = TRANSITIONS[phase]
	return row ~= nil and row[kind] ~= nil
end

return table.freeze(MixShowDeck)
