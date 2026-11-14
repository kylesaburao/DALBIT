--!strict
-- MixDecksRequests: what the hall mixer server does with one client request (MixNames.Remote.Request): the check of its
-- shape (MixState.parseRequest), whose it is to send (the deck's owner, the crossfader to either owner, a locked sender
-- nothing), the per-player rate limit (DalbitShared.Limiter, gaps from MixConfig.Rate and Load), then the change itself. The
-- line verbs (join, leave, invite, vote, take) are MixLine's and are ignored here without a warning or a limit spent.
-- Transport (MixState.actOf's classes): at most Rate.TransportPerSecond presses in any rolling Rate.TransportWindowSeconds per
-- player, across both decks and every verb. The limiter holds that count as Rate.TransportPerSecond slot acts with a gap of
-- Rate.TransportWindowSeconds each; a press takes the first free slot. A release (CueRelease, NudgeRelease, ScrubRelease) of something the deck holds (a CUE preview, a nudge) is never limited, so
-- a held CUE or nudge always lets go; each such release follows an allowed press. A release with nothing held counts as a press.
-- A release from a player who does not own its deck (any more) is nothing to do, with no warning: the deck let go of their
-- holds when it changed hands (MixDecks' apply).
-- Continuous values (Tempo, Scrub, Channel, Crossfader): at most Rate.ControlPerSecond per second per player and per control
-- (MixNames.controlKey), so two controls moved at once both apply; a value over its control's limit is parked and applied on
-- the next tick, the latest per control.
-- The echo (docs/detail-notes/61/dj-latency-audit.md "Local-first contract", section 1 "Echo"): a request with a Seq
-- (MixNames.Field.Seq) from a player who owns a deck sets their ack to it at every exit, accepted, refused, parked or refused
-- by its shape when its Seq reads (MixState.seqOf), and is flushed with the state it changed (MixDecksCore.flush publishes the
-- ack and the parked Seq). A request with no Seq, or from a player who owns neither deck, is not echoed: a stranger's requests
-- write no attribute. The drain never moves an ack; it applies a parked value and flushes, which clears
-- its Seq from the parked one.
--   Requests.gaps()                       -- the limiter's gaps: Rate.TransportWindowSeconds per transport slot, 1 / Rate.ControlPerSecond per continuous
--                                            control (act Requests.controlAct), Load.GapSeconds per deck (act Requests.loadAct(deck))
--   Requests.loadAct(deck)                -- the limiter's act of one deck's LOAD
--   Requests.controlAct(verb, deck?, control?)   -- the limiter's act of one continuous control
--   Requests.handle(core, accepted, player, raw)   -- one request as the remote delivers it; an accepted control publishes the
--                                            state and calls accepted(player)
--   Requests.drain(core, accepted)        -- applies each continuous value the limit held back, the latest per control (the tick
--                                            calls it, so "latest value wins" holds when the last of a drag was refused), and
--                                            calls accepted(player) for each one applied
-- Press times go through DeckMath.acceptPress and never before the deck's anchor. A LOAD onto an audible deck arms LOAD AGAIN
-- TO REPLACE for Load.ReplaceSeconds (the Attr.Flag.LoadAgainUntil timestamp); the second press of the same track inside it
-- loads. A BRAKE counts as a PAUSE below. Brake and Play are given DeckMath.brakeSeconds (the deck's brake length at its effective BPM);
-- KeyLock and BrakeLength (MixState.Settings) work on an empty deck. A PAUSE, a ScrubHold, or a CUE that stops a playing deck, of a deck the hall heard within
-- the last Judge.HoldSeconds of song time (MixJudge.heardWithin, so a press between two hits counts) stamps core.pausedAt (the silence rule's
-- Silence.PauseGraceSeconds, MixDecksWatch). A SYNC that finds no tempo stamps Attr.Flag.SyncRefusedAt and changes nothing. A refusal warns once per reason.
-- Types are MixDecksTypes'.
local DeckMath = require("../../ReplicatedStorage/DalbitMix/DeckMath")
local MixBeat = require("../../ReplicatedStorage/DalbitMix/MixBeat")
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixJudge = require("../../ReplicatedStorage/DalbitMix/MixJudge")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../ReplicatedStorage/DalbitMix/MixState")
local Core = require("./MixDecksCore")
local Types = require("./MixDecksTypes")

local Verb, Deck, Encoding = MixNames.Verb, MixNames.Deck, MixNames.Encoding

type Core<P> = Types.Core<P>
type Flat = {
	verb: string,
	deck: string?,
	at: number?,
	track: string?,
	value: number?,
	control: string?,
	pad: number?,
	size: number?,
	quantize: boolean?,
	seq: number?,
}
-- what one run of a request came to: the line's (not this server's), refused, parked for the next tick, or applied
type Outcome = "Ignored" | "Refused" | "Parked" | "Applied"
local Outcome = table.freeze({
	Ignored = "Ignored" :: "Ignored",
	Refused = "Refused" :: "Refused",
	Parked = "Parked" :: "Parked",
	Applied = "Applied" :: "Applied",
})

local MODULE = Core.MODULE
local Act = MixState.Act
-- the limiter's act of a deck's LOAD, beside the MixState.Act classes
local ACT_LOAD = "load"

local Requests = {}

function Requests.loadAct(deck: string): string
	return ACT_LOAD .. MixNames.Attr.Separator .. deck
end

-- the limiter's act of one transport slot (1 .. Rate.TransportPerSecond)
local function slotAct(slot: number): string
	return Act.Transport .. MixNames.Attr.Separator .. slot
end

function Requests.controlAct(verb: string, deck: string?, control: string?): string
	return Act.Continuous .. MixNames.Attr.Separator .. MixNames.controlKey(verb, deck, control)
end

function Requests.gaps(): { [string]: number }
	local controlGap = 1 / MixConfig.Rate.ControlPerSecond
	local gaps: { [string]: number } = {
		[Requests.controlAct(Verb.Crossfader, nil, nil)] = controlGap,
	}
	for slot = 1, MixConfig.Rate.TransportPerSecond do
		gaps[slotAct(slot)] = MixConfig.Rate.TransportWindowSeconds
	end
	for _, id in Deck.Ids do
		gaps[Requests.loadAct(id)] = MixConfig.Load.GapSeconds
		gaps[Requests.controlAct(Verb.Tempo, id, nil)] = controlGap
		gaps[Requests.controlAct(Verb.Scrub, id, nil)] = controlGap
		for _, control in MixNames.Control.Ids do
			gaps[Requests.controlAct(Verb.Channel, id, control)] = controlGap
		end
	end
	return gaps
end

-- whether a transport press fits in the sender's rolling window: it takes the first slot free for Rate.TransportWindowSeconds
local function allowPress<P>(core: Core<P>, player: P, now: number): boolean
	for slot = 1, MixConfig.Rate.TransportPerSecond do
		if core.limiter.allow(player, slotAct(slot), now) then
			return true
		end
	end
	return false
end

-- whether a release lets go of something its deck holds (a CUE preview, a nudge, the jog's top)
local function releasesHeld<P>(core: Core<P>, flat: Flat): boolean
	local deckId = flat.deck
	local deck = if deckId ~= nil then core.state.decks[deckId] else nil
	if deck == nil then
		return false
	elseif flat.verb == Verb.CueRelease then
		return deck.preview
	elseif flat.verb == Verb.ScrubRelease then
		return deck.held
	end
	return deck.nudge ~= 0
end

-- whether the rate limit lets this request through now
local function allowed<P>(core: Core<P>, player: P, act: string, flat: Flat, now: number): boolean
	if act == Act.Release and releasesHeld(core, flat) then
		return true
	elseif act == Act.Continuous then
		return core.limiter.allow(player, Requests.controlAct(flat.verb, flat.deck, flat.control), now)
	end
	return allowPress(core, player, now)
end

-- whether the player owns either deck
local function ownsADeck<P>(core: Core<P>, userId: number): boolean
	for _, id in Deck.Ids do
		if core.state.decks[id].owner == userId then
			return true
		end
	end
	return false
end

-- whether the sender may do this: a deck's own verbs are its owner's, the shared ones (crossfader, HYPE) any owner's
local function mayDo<P>(core: Core<P>, userId: number, flat: Flat): boolean
	local deckId = flat.deck
	if deckId ~= nil then
		local deck = core.state.decks[deckId]
		return deck ~= nil and deck.owner == userId
	end
	return ownsADeck(core, userId)
end

local function performChannel<P>(core: Core<P>, flat: Flat): boolean
	local deckId, control, value = flat.deck, flat.control, flat.value
	if deckId == nil or control == nil or value == nil then
		core.say("channel", MODULE .. "a Channel request without its deck, control or value was dropped")
		return false
	end
	Core.setControl(core.state.channels[deckId], control, value)
	return true
end

local function loadOnto<P>(core: Core<P>, player: P, deckId: string, key: string, at: number): boolean
	local env = core.env
	local now = env.now()
	local deck = core.state.decks[deckId]
	if env.track(key) == nil then
		core.say("load:" .. key, MODULE .. "LOAD of " .. key .. " refused: not a hall track")
		return false
	end
	if Core.levels(core, deckId, now).level > MixConfig.Silence.Audible then
		local arm = core.armed[deckId]
		if arm == nil or arm.track ~= key or now > arm.expires then
			local expires = now + MixConfig.Load.ReplaceSeconds
			core.armed[deckId] = { track = key, expires = expires }
			core.loadAgainUntil[deckId] = expires
			return true
		end
	end
	core.armed[deckId] = nil
	core.loadAgainUntil[deckId] = nil
	if not core.limiter.allow(player, Requests.loadAct(deckId), now) then
		core.say(
			"loadgap:" .. deckId,
			MODULE
				.. "LOAD onto deck "
				.. deckId
				.. " refused: one load per deck each "
				.. MixConfig.Load.GapSeconds
				.. " s"
		)
		return false
	end
	local loaded =
		DeckMath.reanchor(deck, math.max(DeckMath.acceptPress(at, now), deck.anchor), { verb = Verb.Load, track = key })
	core.state.decks[deckId] = loaded
	core.loadSerial[deckId] += 1
	return true
end

-- SYNC: this deck's tempo from the other deck's effective BPM, or the refusal flash when none of x1, x0.5, x2 fits
local function syncTempo<P>(core: Core<P>, deckId: string, now: number): number?
	local other = if deckId == Deck.A then Deck.B else Deck.A
	local own, theirs = Core.trackOf(core, deckId), Core.trackOf(core, other)
	local tempo = DeckMath.syncTempo(
		if own ~= nil then MixBeat.bpmOf(own.analysis) else nil,
		if theirs ~= nil then MixBeat.bpmOf(theirs.analysis) else nil,
		core.state.decks[other]
	)
	if tempo == nil then
		core.syncRefusedAt[deckId] = now
	end
	return tempo
end

local function performTransport<P>(core: Core<P>, flat: Flat, now: number): boolean
	local deckId = flat.deck
	if deckId == nil then
		return false
	end
	local deck = core.state.decks[deckId]
	if deck.track == Encoding.NoTrack and MixState.Settings[flat.verb] ~= true then
		core.say(
			"empty:" .. deckId,
			MODULE .. flat.verb .. " on empty deck " .. deckId .. " refused: nothing is loaded"
		)
		return false
	end
	local at = flat.at
	local t = math.max(if at ~= nil then DeckMath.acceptPress(at, now) else now, deck.anchor)
	local info = Core.trackOf(core, deckId)
	local change: DeckMath.Change = {
		verb = flat.verb :: MixNames.VerbName,
		value = flat.value,
		pad = flat.pad,
		size = flat.size,
		quantize = flat.quantize,
	}
	if info ~= nil then
		change.beats, change.duration = info.analysis.beats, info.duration
		change.brakeSeconds = DeckMath.brakeSeconds(deck, MixBeat.bpmOf(info.analysis))
	end
	if flat.verb == Verb.Sync then
		change.value = syncTempo(core, deckId, now)
		if change.value == nil then
			return true
		end
	end
	-- a PAUSE, or a CUE that stops a playing deck, of a deck the hall heard within the last Judge.HoldSeconds of song time is the
	-- DJ's own silence: the house fill waits Silence.PauseGraceSeconds from it
	local silences = (
		flat.verb == Verb.Pause
		or flat.verb == Verb.Cue
		or flat.verb == Verb.ScrubHold
		or flat.verb == Verb.Brake
	)
		and deck.playing
		and MixJudge.heardWithin(deckId, core.state, Core.trackOf(core, deckId), t, MixConfig.Judge.HoldSeconds)
	local moved, refusal = DeckMath.reanchor(deck, t, change)
	if refusal ~= nil then
		core.say("refusal:" .. refusal, MODULE .. "request refused: " .. refusal)
		return false
	end
	if silences and not moved.playing then
		core.pausedAt = t
	end
	core.state.decks[deckId] = moved
	return true
end

local function perform<P>(core: Core<P>, player: P, userId: number, flat: Flat, now: number): boolean
	local verb = flat.verb
	if verb == Verb.Hype then
		return core.env.hype(player)
	elseif verb == Verb.Crossfader then
		if flat.value == nil then
			return false
		end
		core.state.crossfader, core.state.crossOwner = flat.value, userId
		return true
	elseif verb == Verb.Channel then
		return performChannel(core, flat)
	elseif verb == Verb.Load then
		local deckId, key, at = flat.deck, flat.track, flat.at
		if deckId == nil or key == nil or at == nil then
			return false
		end
		return loadOnto(core, player, deckId, key, at)
	end
	return performTransport(core, flat, now)
end

local function pendingKey(flat: Flat): string
	return MixNames.controlKey(flat.verb, flat.deck, flat.control)
end

-- whether the sender's request is refused before its rate limit: a lock, NEXT DJ, the cap or another owner's control (warned)
local function refusedOutright<P>(core: Core<P>, userId: number, flat: Flat): boolean
	if core.locked[userId] == true then
		core.say(
			"locked:" .. userId,
			MODULE .. "request from " .. userId .. " refused: their panel is read-only for the handover"
		)
		return true
	end
	if flat.deck ~= nil and core.nextDj[flat.deck] == true then
		core.say(
			"nextdj:" .. flat.deck,
			MODULE .. flat.verb .. " on deck " .. flat.deck .. " refused: it is locked for the next DJ"
		)
		return true
	end
	if core.capLocked[userId] == true and MixState.actOf(flat.verb) == Act.Transport and flat.verb ~= Verb.Hype then
		core.say(
			"cap:" .. userId,
			MODULE .. flat.verb .. " from " .. userId .. " refused: the turn is at its cap, transport is locked"
		)
		return true
	end
	if not mayDo(core, userId, flat) then
		core.say(
			"owner:" .. userId .. flat.verb,
			MODULE .. flat.verb .. " from " .. userId .. " refused: not the owner of that control"
		)
		return true
	end
	return false
end

local function run<P>(core: Core<P>, player: P, userId: number, request: MixState.Request, now: number): Outcome
	local flat = request :: Flat
	local act = MixState.actOf(flat.verb)
	if act == nil then
		return Outcome.Ignored
	end
	core.people[userId] = player
	if act == Act.Release and not mayDo(core, userId, flat) then
		return Outcome.Refused
	end
	if refusedOutright(core, userId, flat) then
		return Outcome.Refused
	end
	if not allowed(core, player, act, flat, now) then
		core.say(
			"rate:" .. act,
			MODULE .. act .. " requests over the limit are dropped (continuous ones apply on the next tick)"
		)
		if act ~= Act.Continuous then
			return Outcome.Refused
		end
		core.pending[pendingKey(flat)] = { player = player, userId = userId, request = request, seq = flat.seq }
		return Outcome.Parked
	end
	core.pending[pendingKey(flat)] = nil
	return if perform(core, player, userId, flat, now) then Outcome.Applied else Outcome.Refused
end

function Requests.handle<P>(core: Core<P>, accepted: (P) -> (), player: P, raw: unknown)
	local userId = core.env.idOf(player)
	-- only a deck's owner is echoed, so a stranger's requests write nothing
	local seq = if ownsADeck(core, userId) then MixState.seqOf(raw) else nil
	local request, reason = MixState.parseRequest(raw)
	if request == nil then
		core.say("parse:" .. tostring(reason), MODULE .. "a request was refused: " .. tostring(reason))
		if seq ~= nil then
			core.acks[userId] = seq
			Core.flush(core)
		end
		return
	end
	local outcome = run(core, player, userId, request, core.env.now())
	if outcome == Outcome.Ignored then
		return
	end
	if seq ~= nil then
		core.acks[userId] = seq
	end
	if outcome == Outcome.Applied or seq ~= nil then
		Core.flush(core)
	end
	if outcome == Outcome.Applied then
		accepted(player)
	end
end

function Requests.drain<P>(core: Core<P>, accepted: (P) -> ())
	local now = core.env.now()
	for key, held in table.clone(core.pending) do
		core.pending[key] = nil
		local outcome = run(core, held.player, held.userId, held.request, now)
		Core.flush(core)
		if outcome == Outcome.Applied then
			accepted(held.player)
		end
	end
end

return table.freeze(Requests)
