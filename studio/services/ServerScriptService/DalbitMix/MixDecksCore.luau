--!strict
-- MixDecksCore: the state one hall mixer server owns and what every helper reads of it (MixDecks, MixDecksRequests,
-- MixDecksWatch, MixDecksFade). Requires the pure DalbitMix modules, DalbitShared.Limiter and SayOnce; no Roblox API.
--   Core.new(env, gaps)               -- a core with both decks empty, nothing taken; gaps are the limiter's (act -> seconds)
--   Core.flush(core)                  -- publishes every attribute that changed since the last flush (all of them the first time):
--                                        MixState.encode and the per-deck flags (MixNames.Attr.Flag) in one publish; then, in a
--                                        second publish after them, the state's revision (Attr.Rev: core.rev, raised when any of
--                                        those changed) and each player's press echo (Attr.ack, MixNames.Echo: core.acks, core.rev,
--                                        and the lowest seq of their values in core.pending, else Encoding.NoSeq); and unpublishes
--                                        (Env.unpublish) every key it published before that is gone
--   Core.trackOf(core, deck)          -- the loaded track's TrackInfo, nil when the deck is empty or the key has no analysis
--   Core.levels(core, deck, t)        -- { level, bass } of the deck at server time t: MixJudge.levelsAt over the loaded track's
--                                        analysis (a playing deck with no analysis reads as heard)
--   Core.bpmOf(core, deck)            -- the deck's effective BPM (its track's own, with tempo and nudge), nil without an analysis
--   Core.setControl(channel, control, value) / Core.getControl(channel, control)   -- one knob of a channel by MixNames.Control name
--   Core.ownerIds(core)               -- the distinct nonzero owners of both decks, deck A's first
--   Core.playersOf(core)              -- those owners as players (an owner never seen as a player is warned of and left out)
--   Core.airDeck(core)                -- the held-deck rule: the louder deck; with none, A when it plays, else B
--   Core.reset(core, state)           -- a fresh turn on `state`: serials, arms, locks, pending, judge, louder, silence and pause cleared
--   Core.MODULE                       -- the prefix every warning of the mixer server starts with
-- Types are MixDecksTypes'. Tested by tests/mix_decks.luau through MixDecks.
local DeckMath = require("../../ReplicatedStorage/DalbitMix/DeckMath")
local MixBeat = require("../../ReplicatedStorage/DalbitMix/MixBeat")
local MixJudge = require("../../ReplicatedStorage/DalbitMix/MixJudge")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../ReplicatedStorage/DalbitMix/MixState")
local Limiter = require("../../ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local Types = require("./MixDecksTypes")

local Attr, Control, Deck, Encoding = MixNames.Attr, MixNames.Control, MixNames.Deck, MixNames.Encoding

type Env<P> = Types.Env<P>
type Core<P> = Types.Core<P>
type TrackInfo = Types.TrackInfo

local MODULE = "DalbitMix.MixDecks: "
local NO_TIME = 0 -- a timestamp attribute that has not happened

local MixDecksCore = {}
MixDecksCore.MODULE = MODULE

function MixDecksCore.new<P>(env: Env<P>, gaps: Limiter.Gaps): Core<P>
	local say = SayOnce.new(env.warn)
	return {
		env = env,
		say = say,
		limiter = Limiter.new(gaps, say),
		state = MixState.empty(),
		sent = {},
		armed = {},
		loadAgainUntil = {},
		syncRefusedAt = {},
		loadSerial = { [Deck.A] = 0, [Deck.B] = 0 },
		blendedLoad = {},
		people = {},
		locked = {},
		pending = {},
		acks = {},
		rev = 0,
		judge = MixJudge.new(),
		louderNext = nil,
		louderSince = nil,
		silentSince = nil,
		pausedAt = nil,
		active = false,
		houseHeld = false,
		heldDeck = nil,
		unclaim = nil,
		stopTick = nil,
		fade = nil,
		warnedHand = false,
		idleOwners = {},
		nextDj = {},
		capLocked = {},
	}
end

-- each player's press echo (MixNames.Echo): the Seq of the latest request handled, the state's revision now, and the lowest Seq
-- of their parked values (NoSeq: none)
local function encodeEcho<P>(core: Core<P>, attrs: { [string]: MixState.AttrValue })
	local parked: { [number]: number } = {}
	for _, held in core.pending do
		local seq, lowest = held.seq, parked[held.userId]
		if seq ~= nil and (lowest == nil or seq < lowest) then
			parked[held.userId] = seq
		end
	end
	for userId, ack in core.acks do
		local lowest = parked[userId]
		attrs[Attr.ack(userId)] = MixNames.Echo.encode({
			seq = ack,
			rev = core.rev,
			parked = if lowest ~= nil then lowest else Encoding.NoSeq,
		})
	end
end

-- the keys of attrs whose value differs from what was published last
local function changedOf<P>(
	core: Core<P>,
	attrs: { [string]: MixState.AttrValue }
): ({ [string]: MixState.AttrValue }, boolean)
	local changed: { [string]: MixState.AttrValue } = {}
	local any = false
	for key, value in attrs do
		if core.sent[key] ~= value then
			changed[key] = value
			any = true
		end
	end
	return changed, any
end

function MixDecksCore.flush<P>(core: Core<P>)
	local state = MixState.encode(core.state)
	for _, id in Deck.Ids do
		local loadUntil, refusedAt = core.loadAgainUntil[id], core.syncRefusedAt[id]
		state[Attr.key(id, Attr.Flag.LoadAgainUntil)] = if loadUntil ~= nil then loadUntil else NO_TIME
		state[Attr.key(id, Attr.Flag.NextDj)] = core.nextDj[id] == true
		state[Attr.key(id, Attr.Flag.SyncRefusedAt)] = if refusedAt ~= nil then refusedAt else NO_TIME
	end
	local stateChanged, anyState = changedOf(core, state)
	if anyState then
		core.rev += 1
	end
	-- the revision and the echoes go after every key they cover, so a client that reads an echo's rev has its state
	local echo: { [string]: MixState.AttrValue } = { [Attr.Rev] = core.rev }
	encodeEcho(core, echo)
	local echoChanged, anyEcho = changedOf(core, echo)
	local all = state
	for key, value in echo do
		all[key] = value
	end
	local gone: { string } = {}
	for key in core.sent do
		if all[key] == nil then
			table.insert(gone, key)
		end
	end
	if anyState or anyEcho or #gone > 0 then
		core.sent = all
	end
	if anyState then
		core.env.publish(stateChanged)
	end
	if anyEcho then
		core.env.publish(echoChanged)
	end
	if #gone > 0 then
		core.env.unpublish(gone)
	end
end

function MixDecksCore.trackOf<P>(core: Core<P>, id: MixNames.DeckId): TrackInfo?
	local key = core.state.decks[id].track
	if key == Encoding.NoTrack then
		return nil
	end
	local info = core.env.track(key)
	if info == nil then
		core.say("analysis:" .. key, MODULE .. "track " .. key .. " has no analysis, so its deck is not judged")
	end
	return info
end

function MixDecksCore.levels<P>(core: Core<P>, id: MixNames.DeckId, t: number): MixJudge.DeckLevels
	return MixJudge.levelsAt(id, core.state, MixDecksCore.trackOf(core, id), t)
end

function MixDecksCore.bpmOf<P>(core: Core<P>, id: MixNames.DeckId): number?
	local info = MixDecksCore.trackOf(core, id)
	if info == nil then
		return nil
	end
	local deck = core.state.decks[id]
	return DeckMath.effectiveBpm(MixBeat.bpmOf(info.analysis), deck.tempo, deck.nudge)
end

function MixDecksCore.setControl(channel: MixState.ChannelState, control: string, value: number)
	if control == Control.Low then
		channel.low = value
	elseif control == Control.Mid then
		channel.mid = value
	elseif control == Control.High then
		channel.high = value
	elseif control == Control.Filter then
		channel.filter = value
	else
		channel.fader = value
	end
end

function MixDecksCore.getControl(channel: MixState.ChannelState, control: string): number
	if control == Control.Low then
		return channel.low
	elseif control == Control.Mid then
		return channel.mid
	elseif control == Control.High then
		return channel.high
	elseif control == Control.Filter then
		return channel.filter
	end
	return channel.fader
end

function MixDecksCore.ownerIds<P>(core: Core<P>): { number }
	local ids: { number } = {}
	for _, id in Deck.Ids do
		local owner = core.state.decks[id].owner
		if owner ~= 0 and table.find(ids, owner) == nil then
			table.insert(ids, owner)
		end
	end
	return ids
end

function MixDecksCore.playersOf<P>(core: Core<P>): { P }
	local players: { P } = {}
	for _, owner in MixDecksCore.ownerIds(core) do
		local player = core.people[owner]
		if player ~= nil then
			table.insert(players, player)
		else
			core.say(
				"unseen:" .. owner,
				MODULE .. "owner " .. owner .. " was never seen as a player, so they hear no rating"
			)
		end
	end
	return players
end

-- the held-deck rule: the louder deck; with none, A when it plays, else B
function MixDecksCore.airDeck<P>(core: Core<P>): MixNames.DeckId
	local louder = core.state.louder
	if louder ~= nil then
		return louder
	end
	return if core.state.decks[Deck.A].playing then Deck.A else Deck.B
end

function MixDecksCore.reset<P>(core: Core<P>, state: MixState.MixState)
	core.state = state
	table.clear(core.armed)
	table.clear(core.loadAgainUntil)
	table.clear(core.syncRefusedAt)
	table.clear(core.locked)
	table.clear(core.nextDj)
	table.clear(core.capLocked)
	table.clear(core.idleOwners)
	table.clear(core.pending)
	core.loadSerial = { [Deck.A] = 0, [Deck.B] = 0 }
	table.clear(core.blendedLoad)
	core.state.louder = nil
	core.louderNext, core.louderSince = nil, nil
	core.silentSince = nil
	core.pausedAt = nil
	core.fade = nil
	core.houseHeld = false
	core.heldDeck = nil
	MixJudge.reset(core.judge)
end

return table.freeze(MixDecksCore)
