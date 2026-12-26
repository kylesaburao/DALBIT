--!strict
-- MixLocalSession: one active venue's mix as the DJ's client holds it (brief 61 item 193; docs/detail-notes/61/dj-latency-audit.md
-- "Local-first contract" section 2): the venue's published state decoded from its attributes, this player's echo applied to a
-- MixLocal, and the merged state every reader plays, draws and chooses verbs from. Pure Luau, no Roblox API; requires
-- MixAudioRules, MixJudge, MixLocal, MixNames and MixState. MixEngine holds one per built venue chain and is its only
-- writer; this module keeps nothing between sessions.
--   MixLocalSession.new(userId, trackOf, hype) -> Session   nothing published yet: state is nil and every press is refused
--   MixLocalSession.publish(s, attributes, now) -> string?   one burst of the venue's state Configuration (its GetAttributes()):
--       decodes it (an unreadable one keeps the last state and returns why), reads the per-deck flags, echoes this player's
--       MixNames.Echo (Attr.ack) at the published Attr.Rev into the MixLocal (the first publish is the echo before the first
--       press), resets the MixLocal when the published state shows the player owns neither deck, then merges
--   MixLocalSession.setCap(s, capEndsAt, now)   the line strip's CapEndsAt for the running turn (nil: none)
--   MixLocalSession.release(s, now)   drop private predictions on loss of control, keeping published transport
--   MixLocalSession.press(s, wire, now) -> (Wire?, string?)   MixLocal.press over the published state, then merges: the stamped
--       request to send, or nil and why (Refusal.NoState before any publish)
--   MixLocalSession.set(s, wire, now) -> string?             MixLocal.set, then merges: nil when the value applies, else why
--   MixLocalSession.stamp(s, key, now) -> Wire?              MixLocal.stamp, then merges
--   MixLocalSession.state(s) -> MixState?        the merged state at the last merge: the published state itself while nothing
--       is kept, nil before any publish. Each call above merges, and so does refresh
--   MixLocalSession.refresh(s, now)              merges again at now (a held nudge released at DeckMath.nudgeEndsAt)
--   MixLocalSession.flags(s) -> PanelFlags       per deck: MixLocal.flags over the published LoadAgainUntil and SyncRefusedAt,
--       with the published NextDj
--   MixLocalSession.pending(s) -> number         the presses and values kept, sent or not
--   MixLocalSession.targets(s, now, durations, listener?, handAt?) -> { [deck]: DeckTarget }?   refresh, then MixAudioRules.targets of the merged
--       state: what the engine plays (nil before any publish). transport holds each audible deck until the next
--       anchor on listener time. wakeAt is the earliest outstanding anchor, superseded on each pass.
--   MixLocalSession.controls(s, bound, deck?) -> boolean   local DJ for this venue or this particular PHONES branch
--   MixLocalSession.owns(state, userId) -> boolean   the player owns a deck of the state
--   MixLocalSession.lights(merged, published, userId) -> MixState?   the state a venue's lights follow on this client: the
--       merged state while it shows the player owning a deck (the DJ's own lights at once, item 193.5), else the published one
-- Types: Session, PanelFlags, DeckFlags. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_local_session.luau.
local DeckMath = require("./DeckMath")
local MixAudioRules = require("./MixAudioRules")
local MixJudge = require("./MixJudge")
local MixLocal = require("./MixLocal")
local MixNames = require("./MixNames")
local MixState = require("./MixState")

local Attr, Deck = MixNames.Attr, MixNames.Deck

export type DeckFlags = { loadAgainUntil: number, syncRefusedAt: number, nextDj: boolean }
export type PanelFlags = { [string]: DeckFlags } -- by MixNames.Deck id
export type Session = {
	l: MixLocal.Local,
	ctx: MixLocal.Context,
	published: MixState.MixState?,
	publishedFlags: MixLocal.Flags,
	merged: MixState.MixState?,
	flags: PanelFlags,
	transport: { [string]: MixState.DeckState },
	wakeAt: number?,
}

local NO_TIME = 0 -- a flag timestamp that has not happened (MixDecksCore publishes the same)

local Refusal = table.freeze({ NoState = "the venue's state isn't read yet" })

local MixLocalSession = { Refusal = Refusal }

function MixLocalSession.new(userId: number, trackOf: (key: string) -> MixJudge.TrackInfo?, hype: boolean): Session
	local flags: MixLocal.Flags = {}
	for _, id in Deck.Ids do
		flags[id] = { loadAgainUntil = NO_TIME, syncRefusedAt = NO_TIME }
	end
	return {
		l = MixLocal.new(),
		ctx = { userId = userId, trackOf = trackOf, nextDj = {}, capEndsAt = nil, hype = hype },
		published = nil,
		publishedFlags = flags,
		merged = nil,
		flags = {},
		transport = {},
		wakeAt = nil,
	}
end

function MixLocalSession.owns(state: MixState.MixState, userId: number): boolean
	for _, id in Deck.Ids do
		if state.decks[id].owner == userId then
			return true
		end
	end
	return false
end

function MixLocalSession.controls(s: Session, bound: boolean, deck: string?): boolean
	local state = s.published
	if not bound or state == nil then
		return false
	end
	return if deck ~= nil then state.decks[deck].owner == s.ctx.userId else MixLocalSession.owns(state, s.ctx.userId)
end

function MixLocalSession.lights(
	merged: MixState.MixState?,
	published: MixState.MixState?,
	userId: number
): MixState.MixState?
	if merged ~= nil and MixLocalSession.owns(merged, userId) then
		return merged
	end
	return published
end

local function timeOf(value: unknown): number
	return if type(value) == "number" then value else NO_TIME
end

function MixLocalSession.refresh(s: Session, now: number)
	local published = s.published
	if published == nil then
		s.merged = nil
		return
	end
	s.merged = if MixLocal.pending(s.l) > 0 then MixLocal.merge(s.l, published, s.ctx, now) else published
	local local_ = MixLocal.flags(s.l, s.publishedFlags)
	local flags: PanelFlags = {}
	for _, id in Deck.Ids do
		local deck = local_[id]
		flags[id] = {
			loadAgainUntil = deck.loadAgainUntil,
			syncRefusedAt = deck.syncRefusedAt,
			nextDj = s.ctx.nextDj[id] == true,
		}
	end
	s.flags = flags
end

function MixLocalSession.publish(s: Session, attributes: { [string]: unknown }, now: number): string?
	local decoded, problem = MixState.decode(attributes)
	if decoded == nil then
		return problem
	end
	s.published = decoded
	local nextDj: { [string]: boolean } = {}
	for _, id in Deck.Ids do
		s.publishedFlags[id] = {
			loadAgainUntil = timeOf(attributes[Attr.key(id, Attr.Flag.LoadAgainUntil)]),
			syncRefusedAt = timeOf(attributes[Attr.key(id, Attr.Flag.SyncRefusedAt)]),
		}
		nextDj[id] = attributes[Attr.key(id, Attr.Flag.NextDj)] == true
	end
	s.ctx.nextDj = nextDj
	local echo, rev = MixNames.Echo.decode(attributes[Attr.ack(s.ctx.userId)]), attributes[Attr.Rev]
	if echo ~= nil then
		MixLocal.echo(s.l, echo, if type(rev) == "number" then rev else NO_TIME)
	end
	if not MixLocalSession.owns(decoded, s.ctx.userId) then
		MixLocal.reset(s.l)
	end
	MixLocalSession.refresh(s, now)
	return nil
end

function MixLocalSession.setCap(s: Session, capEndsAt: number?, now: number)
	s.ctx.capEndsAt = capEndsAt
	MixLocalSession.refresh(s, now)
end

function MixLocalSession.release(s: Session, now: number)
	MixLocal.reset(s.l)
	table.clear(s.transport)
	MixLocalSession.refresh(s, now)
end

function MixLocalSession.press(s: Session, wire: MixLocal.Wire, now: number): (MixLocal.Wire?, string?)
	local published = s.published
	if published == nil then
		return nil, Refusal.NoState
	end
	local stamped, refusal = MixLocal.press(s.l, wire, published, s.ctx, now)
	MixLocalSession.refresh(s, now)
	return stamped, refusal
end

function MixLocalSession.set(s: Session, wire: MixLocal.Wire, now: number): string?
	local published = s.published
	if published == nil then
		return Refusal.NoState
	end
	local refusal = MixLocal.set(s.l, wire, published, s.ctx, now)
	MixLocalSession.refresh(s, now)
	return refusal
end

function MixLocalSession.stamp(s: Session, key: string, now: number): MixLocal.Wire?
	local stamped = MixLocal.stamp(s.l, key)
	MixLocalSession.refresh(s, now)
	return stamped
end

function MixLocalSession.state(s: Session): MixState.MixState?
	return s.merged
end

function MixLocalSession.flags(s: Session): PanelFlags
	return s.flags
end

function MixLocalSession.pending(s: Session): number
	return MixLocal.pending(s.l)
end

function MixLocalSession.targets(
	s: Session,
	now: number,
	durations: { [string]: number },
	listener: boolean?,
	handAt: number?
): { [string]: MixAudioRules.DeckTarget }?
	MixLocalSession.refresh(s, now)
	local merged = s.merged
	if merged == nil then
		return nil
	end
	s.wakeAt = nil
	-- Even a new DJ press during the lead belongs to the incoming mix, never over the house.
	if listener and handAt ~= nil and now < handAt then
		table.clear(s.transport)
		s.wakeAt = handAt
		local waiting = MixAudioRules.targets(merged, now, durations, true)
		for _, target in waiting do
			target.playing, target.ramping = false, false
		end
		return waiting
	end
	local playback = merged
	for _, id in Deck.Ids do
		local incoming, old = merged.decks[id], s.transport[id]
		if listener and incoming.anchor > now then
			s.wakeAt = math.min(s.wakeAt or incoming.anchor, incoming.anchor)
			-- A silent channel can load the incoming asset ahead of time. A running one keeps its old clock.
			if old ~= nil and DeckMath.audible(old, now) then
				if playback == merged then
					playback = table.clone(merged)
					playback.decks = table.clone(merged.decks)
				end
				playback.decks[id] = old
			end
		else
			s.transport[id] = incoming
		end
	end
	return MixAudioRules.targets(playback, now, durations, listener)
end

return table.freeze(MixLocalSession)
