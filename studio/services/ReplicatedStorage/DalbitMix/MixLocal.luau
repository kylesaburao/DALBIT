--!strict
-- MixLocal: the DJ's own presses over the published mix state, so every DJ control takes effect on the DJ's client at once
-- (brief 61 item 193; docs/detail-notes/61/dj-latency-audit.md "Local-first contract"). Pure Luau, no Roblox API; requires
-- DeckMath, MixBeat, MixConfig, MixJudge, MixNames and MixState, and none of them requires it. It keeps what this client has pressed and
-- the server hasn't echoed; it never sends and never reads an Instance. One Local per bound venue session (MixEngine holds it).
-- Requests are wire tables keyed by MixNames.Field, as the panel builds them (MixPanelInputRules' builders) and the server reads
-- them (MixState.parseRequest, which MixLocal runs first, so a value is clamped exactly as the server clamps it).
--   MixLocal.new() -> Local                  nothing kept; the next number is 1 unless an echo has shown a higher Ack
--   MixLocal.press(l, wire, published, ctx, now) -> (Wire?, refusal?)   a discrete press (every MixDecks verb, a fine tempo step
--       among them), checked against merge(l, published, ctx, now): when allowed it is kept under the next sequence number
--       (MixNames.Field.Seq) and returned stamped, for the caller to send; when refused nothing is kept or returned but the reason
--   MixLocal.set(l, wire, published, ctx, now) -> refusal?   a continuous value (Tempo, Channel, Crossfader): it applies at once
--       and is held unsent under its MixNames.controlKey; a newer value of the same control replaces it
--   MixLocal.stamp(l, key) -> Wire?           the throttled send: the control's unsent value under the next number, now kept as
--       sent; nil when nothing of that control is unsent
--   MixLocal.echo(l, echo, rev) -> boolean   the server's echo of this player (MixNames.Echo, read from Attr.ack) beside the
--       published state's revision rev (Attr.Rev): drops every settled press and says whether any was dropped. Nothing settles
--       while rev is behind echo.rev (the echo has replicated ahead of the state it belongs to: every press stays until that
--       state is seen, and a later echo pass settles them). Then a press numbered at or below echo.seq is settled, except a
--       continuous value numbered at or above echo.parked (not Encoding.NoSeq), which waits for parked to pass it; an unsent value
--       never is. A refused press's echo carries the revision already published, so it settles, and rolls back, at once.
--       The counter never falls behind echo.seq, so a fresh Local under an old echo (an earlier session at this venue) numbers
--       above it: the caller echoes once from the published state before the first press
--   MixLocal.merge(l, published, ctx, now) -> MixState   the published state with every kept press replayed in sequence order,
--       then every unsent value, then each held nudge past DeckMath.nudgeEndsAt released at that time (the server's tick rule)
--   MixLocal.flags(l, published) -> Flags     the published per-deck LoadAgainUntil and SyncRefusedAt with the kept presses' own
--       over them (a LOAD that armed LOAD AGAIN or loaded; a SYNC that found no tempo)
--   MixLocal.hypedAt(l) -> number?            the press time of the last HYPE pressed here
--   MixLocal.pending(l) -> number             the presses and values kept, sent or not
--   MixLocal.reset(l)                         drops every press, value, arm and count; the counter keeps rising
-- Each control applies through the server's own function: a deck verb is DeckMath.reanchor at max(at, the deck's anchor) (Brake and Play
-- with DeckMath.brakeSeconds of the merged deck; KeyLock and BrakeLength, MixState.Settings, work on an empty deck), SYNC
-- takes DeckMath.syncTempo, a LOAD loads when MixJudge.levelsAt reads the deck at or under Silence.Audible and otherwise arms
-- LOAD AGAIN TO REPLACE for Load.ReplaceSeconds (the same track inside it loads), a channel control or the crossfader is its
-- absolute value. SYNC's tempo and LOAD's arm-or-load are decided once at the press and kept with it.
-- A replay is idempotent: each deck press keeps the instant it landed locally, max(at, the merged deck's anchor), which is the
-- anchor the server gives it (or later, past Press.WindowSeconds). A published deck anchored strictly past that instant already
-- holds the press (or overtook it), so it is not replayed; one anchored at that instant is replayed there, which changes
-- nothing it already holds; a continuous value is absolute. The state and the echo may therefore replicate in either order.
-- Refusals mirrored (the server's order, MixDecksRequests' run): a release of a deck the player doesn't own, NEXT DJ on the deck
-- (ctx.nextDj), the cap (a Transport verb other than Hype once now >= ctx.capEndsAt), a deck the player doesn't own (the
-- crossfader and HYPE: either deck), HYPE where ctx.hype is false, a deck verb on an empty deck, a LOAD of a key ctx.trackOf
-- doesn't know, Load.GapSeconds per deck, DeckMath's own, and Rate.TransportPerSecond presses in any Rate.TransportWindowSeconds
-- (the server's slot rule; a release of a held CUE or nudge is never counted).
-- Types: Wire, Context, DeckFlags, Flags, Local. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_local.luau and,
-- against the server's own request path, studio/services/ServerScriptService/DalbitMix/tests/mix_local_reconcile.luau.
local DeckMath = require("./DeckMath")
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")
local MixJudge = require("./MixJudge")
local MixNames = require("./MixNames")
local MixState = require("./MixState")

local Verb, Deck, Control, Encoding, Field =
	MixNames.Verb, MixNames.Deck, MixNames.Control, MixNames.Encoding, MixNames.Field
local Act = MixState.Act

export type Wire = { [string]: string | number | boolean }
export type Context = {
	userId: number,
	trackOf: (key: string) -> MixJudge.TrackInfo?, -- the venue's analyses and lengths (MixBound.tracks)
	nextDj: { [string]: boolean }, -- per deck: the published Attr.Flag.NextDj
	capEndsAt: number?, -- the line's CapEndsAt for this player's turn, nil with none
	hype: boolean, -- the bound venue has HYPE (MixVenues)
}
export type DeckFlags = { loadAgainUntil: number, syncRefusedAt: number } -- server times, 0 for none (as published)
export type Flags = { [string]: DeckFlags } -- by MixNames.Deck id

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
type Entry = {
	seq: number, -- 0 while unsent
	flat: Flat,
	wire: Wire,
	act: string,
	tempo: number?, -- a SYNC's tempo; nil when it found none (no state change)
	loads: boolean, -- a LOAD that loads (false: it armed LOAD AGAIN)
	flagUntil: number?, -- the LoadAgainUntil this press leaves on its deck
	flagSync: number?, -- the SyncRefusedAt this press leaves on its deck
	landed: number?, -- a deck press: the server time it landed locally, max(at, the merged deck's anchor)
}
type Arm = { track: string, expires: number }
export type Local = {
	seq: number, -- the highest number given or echoed
	kept: { Entry }, -- sent, in sequence order
	unsent: { [string]: Entry }, -- by MixNames.controlKey
	unsentOrder: { string },
	slots: { number }, -- each transport slot's last press time (Rate.TransportPerSecond of them)
	loadAt: { [string]: number }, -- per deck: the last LOAD that loaded
	armed: { [string]: Arm }, -- per deck: LOAD AGAIN TO REPLACE waiting for its second press
	hypedAt: number?,
}

local NO_TIME = 0 -- a flag timestamp that has not happened (MixDecksCore publishes the same)

local Refusal = table.freeze({
	NotDeckVerb = "not a deck control",
	NotContinuous = "not a continuous control",
	NotOwner = "not the owner of that control",
	NextDj = "the deck is locked for the next DJ",
	Cap = "the turn is at its cap, transport is locked",
	NoHype = "this venue has no HYPE",
	Empty = "nothing is loaded",
	UnknownTrack = "not a track of this venue",
	LoadGap = "one load per deck each Load.GapSeconds",
	Rate = "over Rate.TransportPerSecond",
})

local MixLocal = { Refusal = Refusal }

function MixLocal.new(): Local
	return {
		seq = 0,
		kept = {},
		unsent = {},
		unsentOrder = {},
		slots = {},
		loadAt = {},
		armed = {},
		hypedAt = nil,
	}
end

local function keyOf(flat: Flat): string
	return MixNames.controlKey(flat.verb, flat.deck, flat.control)
end

local function stamped(wire: Wire, seq: number): Wire
	local out = table.clone(wire)
	out[Field.Seq] = seq
	return out
end

local function nextSeq(l: Local): number
	l.seq += 1
	return l.seq
end

local function copyState(published: MixState.MixState): MixState.MixState
	local channels: { [string]: MixState.ChannelState } = {}
	for _, id in Deck.Ids do
		channels[id] = table.clone(published.channels[id])
	end
	return {
		decks = table.clone(published.decks),
		channels = channels,
		crossfader = published.crossfader,
		crossOwner = published.crossOwner,
		louder = published.louder,
	}
end

local function setControl(channel: MixState.ChannelState, control: string?, value: number)
	if control == Control.Low then
		channel.low = value
	elseif control == Control.Mid then
		channel.mid = value
	elseif control == Control.High then
		channel.high = value
	elseif control == Control.Filter then
		channel.filter = value
	elseif control == Control.Fader then
		channel.fader = value
	end
end

local function trackInfo(state: MixState.MixState, id: string, ctx: Context): MixJudge.TrackInfo?
	local key = state.decks[id].track
	if key == Encoding.NoTrack then
		return nil
	end
	return ctx.trackOf(key)
end

-- the DeckMath change a deck verb makes, with the loaded track's beats and length (SYNC's decided tempo as its value)
local function changeOf(entry: Entry, state: MixState.MixState, ctx: Context): DeckMath.Change
	local flat = entry.flat
	local change: DeckMath.Change = {
		verb = flat.verb :: MixNames.VerbName,
		value = if flat.verb == Verb.Sync then entry.tempo else flat.value,
		track = flat.track,
		pad = flat.pad,
		size = flat.size,
		quantize = flat.quantize,
	}
	local info = if flat.deck ~= nil then trackInfo(state, flat.deck, ctx) else nil
	if info ~= nil then
		change.beats, change.duration = info.analysis.beats, info.duration
		change.brakeSeconds = DeckMath.brakeSeconds(state.decks[flat.deck :: string], MixBeat.bpmOf(info.analysis))
	end
	return change
end

-- a held nudge released at nudgeEndsAt when that is at or before t, as the server's tick does
local function releaseDue(state: MixState.MixState, id: string, t: number)
	local deck = state.decks[id]
	local endsAt = DeckMath.nudgeEndsAt(deck)
	if endsAt ~= nil and t >= endsAt then
		state.decks[id] = DeckMath.reanchor(deck, endsAt, { verb = Verb.NudgeRelease })
	end
end

-- whether this kept entry changes a deck when replayed
local function movesDeck(entry: Entry): boolean
	local verb = entry.flat.verb
	if verb == Verb.Hype or verb == Verb.Channel or verb == Verb.Crossfader then
		return false
	elseif verb == Verb.Load then
		return entry.loads
	elseif verb == Verb.Sync then
		return entry.tempo ~= nil
	end
	return true
end

local function replay(state: MixState.MixState, published: MixState.MixState, entry: Entry, ctx: Context)
	local flat = entry.flat
	local id = flat.deck
	if flat.verb == Verb.Crossfader and flat.value ~= nil then
		state.crossfader, state.crossOwner = flat.value, ctx.userId
		return
	elseif flat.verb == Verb.Channel and id ~= nil and flat.value ~= nil then
		setControl(state.channels[id], flat.control, flat.value)
		return
	end
	local at = flat.at
	if id == nil or at == nil or not movesDeck(entry) then
		return
	end
	-- the server anchors an applied press where it landed locally (or later): a deck anchored past that holds it already
	local landed = entry.landed
	if entry.act ~= Act.Continuous and landed ~= nil and published.decks[id].anchor > landed then
		return
	end
	releaseDue(state, id, at)
	local deck = state.decks[id]
	if deck.track == Encoding.NoTrack and flat.verb ~= Verb.Load and MixState.Settings[flat.verb] ~= true then
		return
	end
	local moved, refusal = DeckMath.reanchor(deck, math.max(at, deck.anchor), changeOf(entry, state, ctx))
	if refusal == nil then
		state.decks[id] = moved
	end
end

function MixLocal.merge(l: Local, published: MixState.MixState, ctx: Context, now: number): MixState.MixState
	local state = copyState(published)
	for _, entry in l.kept do
		replay(state, published, entry, ctx)
	end
	for _, key in l.unsentOrder do
		replay(state, published, l.unsent[key], ctx)
	end
	for _, id in Deck.Ids do
		releaseDue(state, id, now)
	end
	return state
end

-- whether the player owns the deck the request names, or for the crossfader and HYPE either deck (the server's mayDo)
local function mayDo(state: MixState.MixState, flat: Flat, userId: number): boolean
	if flat.deck ~= nil then
		local deck = state.decks[flat.deck]
		return deck ~= nil and deck.owner == userId
	end
	for _, id in Deck.Ids do
		if state.decks[id].owner == userId then
			return true
		end
	end
	return false
end

-- the transport slot a press takes now (the server's slot rule: a slot is free a window after its last press), nil with none
local function freeSlot(l: Local, now: number): number?
	local rate = MixConfig.Rate
	for slot = 1, rate.TransportPerSecond do
		local last = l.slots[slot]
		if last == nil or now - last >= rate.TransportWindowSeconds then
			return slot
		end
	end
	return nil
end

-- whether a release lets go of something the deck holds (a CUE preview, a nudge, the jog's top): then it is never counted
local function releasesHeld(state: MixState.MixState, flat: Flat): boolean
	local deck = if flat.deck ~= nil then state.decks[flat.deck] else nil
	if deck == nil then
		return false
	elseif flat.verb == Verb.CueRelease then
		return deck.preview
	elseif flat.verb == Verb.ScrubRelease then
		return deck.held
	end
	return deck.nudge ~= 0
end

-- the refusals before the change itself, in the server's order
local function gateRefusal(flat: Flat, act: string, merged: MixState.MixState, ctx: Context, now: number): string?
	if act == Act.Release and not mayDo(merged, flat, ctx.userId) then
		return Refusal.NotOwner
	elseif flat.deck ~= nil and ctx.nextDj[flat.deck] == true then
		return Refusal.NextDj
	elseif act == Act.Transport and flat.verb ~= Verb.Hype and ctx.capEndsAt ~= nil and now >= ctx.capEndsAt then
		return Refusal.Cap
	elseif not mayDo(merged, flat, ctx.userId) then
		return Refusal.NotOwner
	elseif flat.verb == Verb.Hype and not ctx.hype then
		return Refusal.NoHype
	end
	return nil
end

-- a LOAD's outcome on the merged deck: it loads, or it arms LOAD AGAIN TO REPLACE (an audible deck, no matching arm)
local function decideLoad(l: Local, entry: Entry, merged: MixState.MixState, ctx: Context, now: number): string?
	local flat = entry.flat
	local id, key = flat.deck, flat.track
	if id == nil or key == nil or ctx.trackOf(key) == nil then
		return Refusal.UnknownTrack
	end
	local level = MixJudge.levelsAt(id, merged, trackInfo(merged, id, ctx), now).level
	local arm = l.armed[id]
	if level > MixConfig.Silence.Audible and (arm == nil or arm.track ~= key or now > arm.expires) then
		entry.loads, entry.flagUntil = false, now + MixConfig.Load.ReplaceSeconds
		return nil
	end
	local last = l.loadAt[id]
	if last ~= nil and now - last < MixConfig.Load.GapSeconds then
		return Refusal.LoadGap
	end
	entry.loads, entry.flagUntil = true, NO_TIME
	return nil
end

-- the change's own refusal on the merged deck (an empty deck, DeckMath's), with SYNC's tempo and LOAD's outcome decided
local function decide(l: Local, entry: Entry, merged: MixState.MixState, ctx: Context, now: number): string?
	local flat = entry.flat
	local id, at = flat.deck, flat.at
	if id ~= nil and at ~= nil then
		entry.landed = math.max(at, merged.decks[id].anchor)
	end
	if flat.verb == Verb.Load then
		return decideLoad(l, entry, merged, ctx, now)
	elseif id == nil or at == nil or flat.verb == Verb.Channel then
		return nil
	end
	local deck = merged.decks[id]
	if deck.track == Encoding.NoTrack and MixState.Settings[flat.verb] ~= true then
		return Refusal.Empty
	end
	if flat.verb == Verb.Sync then
		local other = if id == Deck.A then Deck.B else Deck.A
		local own, theirs = trackInfo(merged, id, ctx), trackInfo(merged, other, ctx)
		entry.tempo = DeckMath.syncTempo(
			if own ~= nil then MixBeat.bpmOf(own.analysis) else nil,
			if theirs ~= nil then MixBeat.bpmOf(theirs.analysis) else nil,
			merged.decks[other]
		)
		if entry.tempo == nil then
			entry.flagSync = at
			return nil
		end
	end
	local _, refusal = DeckMath.reanchor(deck, math.max(at, deck.anchor), changeOf(entry, merged, ctx))
	return refusal
end

-- what keeping an allowed press changes in the counts: its transport slot, LOAD's arm and gap, HYPE's time
local function commit(l: Local, entry: Entry, now: number, slot: number?)
	local flat = entry.flat
	if slot ~= nil then
		l.slots[slot] = now
	end
	local id = flat.deck
	if flat.verb == Verb.Load and id ~= nil and flat.track ~= nil and entry.flagUntil ~= nil then
		if entry.loads then
			l.armed[id], l.loadAt[id] = nil, now
		else
			l.armed[id] = { track = flat.track, expires = entry.flagUntil }
		end
	elseif flat.verb == Verb.Hype then
		l.hypedAt = now
	end
	if entry.act == Act.Continuous then
		local key = keyOf(flat)
		if l.unsent[key] ~= nil then
			l.unsent[key] = nil
			table.remove(l.unsentOrder, table.find(l.unsentOrder, key) :: number)
		end
	end
end

local function entryOf(wire: Wire): (Entry?, string?)
	local request, reason = MixState.parseRequest(wire)
	if request == nil then
		return nil, reason
	end
	local flat = request :: Flat
	local act = MixState.actOf(flat.verb)
	if act == nil then
		return nil, Refusal.NotDeckVerb
	end
	return {
		seq = 0,
		flat = flat,
		wire = wire,
		act = act,
		tempo = nil,
		loads = false,
		flagUntil = nil,
		flagSync = nil,
		landed = nil,
	},
		nil
end

function MixLocal.press(l: Local, wire: Wire, published: MixState.MixState, ctx: Context, now: number): (Wire?, string?)
	local entry, reason = entryOf(wire)
	if entry == nil then
		return nil, reason
	end
	local merged = MixLocal.merge(l, published, ctx, now)
	local refusal = gateRefusal(entry.flat, entry.act, merged, ctx, now)
	if refusal == nil then
		refusal = decide(l, entry, merged, ctx, now)
	end
	if refusal ~= nil then
		return nil, refusal
	end
	local counted = entry.act == Act.Transport or (entry.act == Act.Release and not releasesHeld(merged, entry.flat))
	local slot = if counted then freeSlot(l, now) else nil
	if counted and slot == nil then
		return nil, Refusal.Rate
	end
	commit(l, entry, now, slot)
	entry.seq = nextSeq(l)
	table.insert(l.kept, entry)
	return stamped(wire, entry.seq), nil
end

function MixLocal.set(l: Local, wire: Wire, published: MixState.MixState, ctx: Context, now: number): string?
	local entry, reason = entryOf(wire)
	if entry == nil then
		return reason
	elseif entry.act ~= Act.Continuous then
		return Refusal.NotContinuous
	end
	local merged = MixLocal.merge(l, published, ctx, now)
	local refusal = gateRefusal(entry.flat, entry.act, merged, ctx, now)
	if refusal == nil then
		refusal = decide(l, entry, merged, ctx, now)
	end
	if refusal ~= nil then
		return refusal
	end
	local key = keyOf(entry.flat)
	if l.unsent[key] == nil then
		table.insert(l.unsentOrder, key)
	end
	l.unsent[key] = entry
	return nil
end

function MixLocal.stamp(l: Local, key: string): Wire?
	local entry = l.unsent[key]
	if entry == nil then
		return nil
	end
	l.unsent[key] = nil
	table.remove(l.unsentOrder, table.find(l.unsentOrder, key) :: number)
	entry.seq = nextSeq(l)
	table.insert(l.kept, entry)
	return stamped(entry.wire, entry.seq)
end

function MixLocal.echo(l: Local, echo: MixNames.Echo, rev: number): boolean
	l.seq = math.max(l.seq, echo.seq)
	if rev < echo.rev then
		return false
	end
	local kept: { Entry } = {}
	for _, entry in l.kept do
		local waits = entry.act == Act.Continuous and echo.parked ~= Encoding.NoSeq and entry.seq >= echo.parked
		if entry.seq > echo.seq or waits then
			table.insert(kept, entry)
		end
	end
	local dropped = #kept < #l.kept
	l.kept = kept
	return dropped
end

function MixLocal.flags(l: Local, published: Flags): Flags
	local out: Flags = {}
	for id, flags in published do
		out[id] = table.clone(flags)
	end
	for _, entry in l.kept do
		local id = entry.flat.deck
		local flags = if id ~= nil then out[id] else nil
		if flags ~= nil and entry.flagUntil ~= nil then
			flags.loadAgainUntil = entry.flagUntil
		end
		if flags ~= nil and entry.flagSync ~= nil then
			flags.syncRefusedAt = entry.flagSync
		end
	end
	return out
end

function MixLocal.hypedAt(l: Local): number?
	return l.hypedAt
end

function MixLocal.pending(l: Local): number
	return #l.kept + #l.unsentOrder
end

function MixLocal.reset(l: Local)
	table.clear(l.kept)
	table.clear(l.unsent)
	table.clear(l.unsentOrder)
	table.clear(l.slots)
	table.clear(l.loadAt)
	table.clear(l.armed)
	l.hypedAt = nil
end

return table.freeze(MixLocal)
