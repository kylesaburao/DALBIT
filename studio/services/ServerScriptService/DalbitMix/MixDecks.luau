--!strict
-- MixDecks: the hall player DJ's authoritative deck server (docs/detail-notes/61/dj-workflow.md sections 1, 3 and 4). A module,
-- not a script: MixLine's Mix.server builds it with an Env (MixDecksEnv.runtime at runtime, fakes in tests) and callbacks.
-- It holds both decks and the mixer as one MixState, publishes it (only the keys that changed) through Env.publish, takes the
-- client's requests from Env.connect (owner checks, rate limits, press times, every DeckMath transition: MixDecksRequests),
-- ticks every MixConfig.Judge.SampleSeconds (the judge, the louder deck, the silence fill, nudge release, track end, the
-- hand-back fade: MixDecksWatch, MixDecksFade) while the players hold the hall, and gives the house its music back.
--   MixDecks.new(deps) -> decks              deps: env, onRated(deck, rating, owners), onLouder(deck?), onFilled(deck),
--                                            onRequest(player) (each accepted control), an optional judge step (tests) and an
--                                            optional sampled(mix, now), called each tick after the judge until a release (the
--                                            house's hold included)
--   decks:take(owner)       the players take the hall over: Env.playlists.hand(now + Takeback.HandLeadSeconds) stops the house music
--                           and returns its track and start; deck A plays it from there at speed 1, from the lead on; `owner` owns
--                           both decks and the crossfader, which sits at A; the hall is claimed (Env.claimHall); the tick starts.
--                           Already taken: nothing is handed, and `owner` is given both decks and the crossfader as they are (a
--                           handover: the outgoing DJ stays locked); while the house holds the decks (fadeToHouse) its fade stops
--                           where it is and the judge and the silence rule start afresh. Released but the zone still handed (its
--                           release pending, which Playlists.hand calls off): `owner` is given both decks and the crossfader as
--                           the house left them, the house's fade stops, the judge and the silence rule start afresh, the hall is
--                           claimed again and the tick starts again (the take wins over the release). No playlists seam or nothing handed: warned once, nothing taken.
--                           Returns true when `owner` holds the decks after it, false when nothing was taken
--   decks:setOwners(a, b)   who owns deck A and deck B (nil: nobody); the crossfader's last mover is a's, else b's; a player set an
--                           owner is no longer locked
--   decks:lockHandover(outgoing)   that player's every request is refused (a read-only panel) until they are set an owner or a new
--                           take starts
--   decks:lockIdle(outgoing)   (each of an outgoing pair in turn) once that player's non-air deck (the one that is not the louder) is inaudible it locks for them: its
--                           requests are refused and Attr.Flag.NextDj is published for it (until the next setOwners)
--   decks:capLock(owner)    that player's transport and loop-in verbs are refused (Hype and the releases stay); a held loop of
--                           theirs is released when it next reaches its end
--   decks:fadeToHouse()     case 1: nobody owns either deck; the held deck (decks:airDeck) is the house's (decks:heldDeck) and the
--                           louder one; its EQ, filter and loop go flat over Takeback.FlatBars bars, its fader and the crossfader
--                           come to it over Takeback.ChannelSeconds and the other deck fades out; nothing
--                           is rated after, a held track that runs out is filled for the house (MixDecksWatch; the fill becomes
--                           the held deck), and a DJ's pause grace ends. Not taken: warned, nothing
--   decks:release(endsAt)   the house takes the music back: Env.playlists.release(endsAt) (no seam: warned once), the owners are cleared,
--                           the hall claim is given back (DROP and the house's music rules return until the next take claims it)
--                           and the tick stops (with a hand-back fade running, once it is done). Not taken: warned, nothing
--   decks:louder() -> deck?   the louder deck as the server holds it (MixDecksWatch: a change holds Judge.HoldSeconds; nil while
--                           neither is audible; while the house holds the decks, its held deck), published as the state's louder
--                           (Attr.Shared.Louder), which the panel's ON AIR and the hall lights read
--   decks:airDeck() -> deck   the held-deck rule now: the louder deck; with none, A when it plays, else B (fadeToHouse holds it, and a
--                           back to back guest takes the other one)
--   decks:heldDeck() -> deck?   the deck the house holds since fadeToHouse (or its fill since), whose end a release waits for; nil when the house
--                           holds none (taken again, released or never faded)
--   decks:trackOf(deck) -> string?   the hall track key loaded on that deck; nil when it is empty
--   decks:endsAt(deck) -> number?   the server time that deck's loaded track reaches its end at its current speed; nil when the deck is
--                           paused, empty, looping (unless the hand-back fade releases its loop: then its end after that release) or
--                           its track has no analysis
--   decks:forget(player)    drops the player's rate-limit record (call it when they leave)
--   decks:destroy()         stops the tick, disconnects the remote, drops the hall claim (when held), closes the Env
-- Rating and HYPE: a Blend or Cut event goes to every owner's client (Env.tell) and to onRated; CLEAN starts Env.hype; once per
-- loaded song: a rated blend spends both the incoming and the outgoing deck's load, so a re-blend into a load already blended
-- (the handed house track, or a song a rated blend faded out) is none of these (MixDecksWatch). JOBs and greatSets are MixLine's (MixLine
-- pays through onRated, at most one per song a turn).
-- Types are MixDecksTypes'. Tested by tests/mix_decks.luau.
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local DeckMath = require("../../ReplicatedStorage/DalbitMix/DeckMath")
local MixJudge = require("../../ReplicatedStorage/DalbitMix/MixJudge")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../ReplicatedStorage/DalbitMix/MixState")
local Core = require("./MixDecksCore")
local Fade = require("./MixDecksFade")
local Requests = require("./MixDecksRequests")
local Types = require("./MixDecksTypes")
local Watch = require("./MixDecksWatch")

local Deck = MixNames.Deck

export type Decks<P> = Types.Decks<P>
export type Deps<P> = Types.Deps<P>
export type Env<P> = Types.Env<P>
export type Playlists = Types.Playlists
export type Handed = Types.Handed
export type TrackInfo = Types.TrackInfo

local MODULE = Core.MODULE

local MixDecks = {}

local function owned<P>(core: Types.Core<P>, player: P?): number
	if player == nil then
		return 0
	end
	local userId = core.env.idOf(player)
	core.people[userId] = player
	core.locked[userId] = nil
	core.capLocked[userId] = nil
	return userId
end

local function setOwnerIds<P>(core: Types.Core<P>, a: P?, b: P?)
	local idA, idB = owned(core, a), owned(core, b)
	core.state.decks[Deck.A].owner, core.state.decks[Deck.B].owner = idA, idB
	core.state.crossOwner = if idA ~= 0 then idA else idB
	table.clear(core.idleOwners)
	table.clear(core.nextDj)
end

function MixDecks.new<P>(deps: Deps<P>): Decks<P>
	local env = deps.env
	local core = Core.new(env, Requests.gaps())
	local function stopTick()
		local stop = core.stopTick
		if stop ~= nil then
			core.stopTick = nil
			stop()
		end
	end
	-- after a release the tick runs on until the hand-back fade is done
	local function tick()
		Requests.drain(core, deps.onRequest)
		Watch.tick(core, deps)
		local sampled = deps.sampled
		if sampled ~= nil and core.active then
			sampled(core.state, env.now())
		end
		if not core.active and core.fade == nil then
			stopTick()
		end
	end
	local disconnect = env.connect(function(player: P, raw: unknown)
		Requests.handle(core, deps.onRequest, player, raw)
	end)

	local decks = {} :: Decks<P>

	-- the house's hold ends: its fade stops where it is, and the judge and the silence rule start afresh
	local function unhold()
		core.fade = nil
		core.houseHeld = false
		core.heldDeck = nil
		core.silentSince = nil
		MixJudge.reset(core.judge)
	end

	-- the players already hold the hall: the new DJ is given both decks where they stand (a handover, or the house's hold)
	local function retake(owner: P)
		if core.houseHeld then
			unhold()
		end
		setOwnerIds(core, owner, owner)
		Core.flush(core)
	end

	-- the hall claim is given back (DROP and the house's music rules return); nothing when it is not held
	local function unclaim()
		local give = core.unclaim
		if give ~= nil then
			core.unclaim = nil
			give()
		end
	end

	-- the players hold the hall from now: claimed (until the release) and ticking
	local function hold()
		core.active = true
		if core.unclaim == nil then
			core.unclaim = env.claimHall()
		end
		stopTick()
		core.stopTick = env.every(MixConfig.Judge.SampleSeconds, tick)
	end

	function decks.take(_self: Decks<P>, owner: P): boolean
		local playlists = env.playlists
		if core.active then
			retake(owner)
			return true
		end
		if playlists == nil then
			core.say("nohand", MODULE .. "no Playlists.hand seam, so the players cannot take the hall over")
			return false
		end
		local at = env.now() + MixConfig.Takeback.HandLeadSeconds
		local handed, held = playlists.hand(at)
		if handed == nil then
			if held then
				-- still the decks' (the release it had pending is called off): they carry on as the house left them
				unhold()
				setOwnerIds(core, owner, owner)
				hold()
				Core.flush(core)
				return true
			end
			core.say("handnone", MODULE .. "Playlists.hand returned no track, so the players cannot take the hall over")
			return false
		end
		local state = MixState.empty()
		local deckA = state.decks[Deck.A]
		deckA.track, deckA.anchor, deckA.pos, deckA.playing = handed.key, at, math.max(at - handed.start, 0), true
		state.crossfader = Fade.crossfaderToward(Deck.A)
		Core.reset(core, state)
		setOwnerIds(core, owner, owner)
		hold()
		Core.flush(core)
		return true
	end

	function decks.setOwners(_self: Decks<P>, a: P?, b: P?)
		setOwnerIds(core, a, b)
		Core.flush(core)
	end

	function decks.lockHandover(_self: Decks<P>, outgoing: P)
		local userId = env.idOf(outgoing)
		core.people[userId] = outgoing
		core.locked[userId] = true
	end

	function decks.lockIdle(_self: Decks<P>, outgoing: P)
		local userId = env.idOf(outgoing)
		core.people[userId] = outgoing
		core.idleOwners[userId] = true
	end

	function decks.capLock(_self: Decks<P>, owner: P)
		local userId = env.idOf(owner)
		core.people[userId] = owner
		core.capLocked[userId] = true
	end

	function decks.fadeToHouse(_self: Decks<P>)
		if not core.active then
			core.say("fadeidle", MODULE .. "fadeToHouse asked while the players do not hold the hall; nothing changed")
			return
		end
		local target = Core.airDeck(core)
		core.heldDeck = target
		-- the held deck is the louder one while the house holds the decks (the panel and the lights read it)
		core.state.louder = target
		core.louderNext, core.louderSince = nil, nil
		setOwnerIds(core, nil, nil)
		core.state.crossOwner = 0
		core.pausedAt = nil
		core.fade = Fade.plan(core, target, env.now())
		core.houseHeld = true
		Core.flush(core)
	end

	function decks.release(_self: Decks<P>, endsAt: number)
		if not core.active then
			core.say("releaseidle", MODULE .. "release asked while the players do not hold the hall; nothing changed")
			return
		end
		local playlists = env.playlists
		if playlists == nil then
			core.say("norelease", MODULE .. "no Playlists.release seam, so the house is not handed its music back")
		else
			playlists.release(endsAt)
		end
		core.active = false
		core.state.louder = nil
		core.heldDeck = nil
		if core.fade == nil then
			stopTick()
		end
		setOwnerIds(core, nil, nil)
		table.clear(core.locked)
		unclaim()
		Core.flush(core)
	end

	function decks.trackOf(_self: Decks<P>, deck: MixNames.DeckId): string?
		local track = core.state.decks[deck].track
		if track == MixNames.Encoding.NoTrack then
			return nil
		end
		return track
	end

	function decks.louder(_self: Decks<P>): MixNames.DeckId?
		return core.state.louder
	end

	function decks.heldDeck(_self: Decks<P>): MixNames.DeckId?
		return core.heldDeck
	end

	function decks.airDeck(_self: Decks<P>): MixNames.DeckId
		return Core.airDeck(core)
	end

	function decks.endsAt(_self: Decks<P>, deck: MixNames.DeckId): number?
		local state = core.state.decks[deck]
		local info = Core.trackOf(core, deck)
		if state == nil or info == nil or not state.playing then
			return nil
		end
		-- a loop the hand-back fade releases: the deck plays on from that release
		local plan = core.fade
		local loopExitAt = if plan ~= nil and plan.loopDeck == deck then plan.loopExitAt else nil
		if state.loop ~= nil and loopExitAt == nil then
			return nil
		end
		local speed = DeckMath.speed(state)
		if speed <= 0 then
			return nil
		end
		local from = env.now()
		if state.loop ~= nil and loopExitAt ~= nil then
			from = math.max(loopExitAt, from)
		end
		return from + (info.duration - DeckMath.position(state, from, info.duration)) / speed
	end

	function decks.forget(_self: Decks<P>, player: P)
		core.limiter.forget(player)
	end

	function decks.destroy(_self: Decks<P>)
		stopTick()
		disconnect()
		unclaim()
		core.active = false
		env.close()
	end

	Core.flush(core)
	return decks
end

return table.freeze(MixDecks)
