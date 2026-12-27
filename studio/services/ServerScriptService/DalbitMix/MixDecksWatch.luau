--!strict
-- MixDecksWatch: what the hall mixer server does on each tick of MixConfig.Judge.SampleSeconds while the players hold the
-- hall: the clock-driven changes (a nudge released after Nudge.MaxSeconds, a LOAD AGAIN window closed, a track that has
-- played out paused at its end, the hand-back fade stepped), then the judge (MixJudge over both decks' state and the hall
-- analysis), which deck is the louder one, and the silence rule. Requires the pure DalbitMix modules; no Roblox API.
--   Watch.tick(core, deps)   -- one tick. Released (core.active false): only a hand-back fade still running steps. Hands back
--                               (core.houseHeld): the fade steps and nothing is judged, but the silence rule runs: its fill is the
--                               house's (it becomes the held deck, the hand-back fade starts again toward it, and neither
--                               deps.onFilled nor deps.onLouder is called). Otherwise: a Blend or Cut event is told to the owners of both decks (the pair, B2B
--                               included), starts a HYPE on CLEAN, and calls deps.onRated(deck, rating, owners) (MixLine pays
--                               the JOB). A coincident incoming louder change settles first and only owners still on the decks
--                               score. Feedback and scoring run once per loaded song: a rated blend spends both decks' loads (their load serials), so a blend into
--                               a load a rated blend already went into or out of (the handed house track, a song just faded
--                               out) is a re-blend and none of this happens; a change of the louder deck
--                               that holds Judge.HoldSeconds (at once from none) calls deps.onLouder; Silence.FillSeconds of
--                               summed level under
--                               Silence.Audible (after a DJ's PAUSE or stopping CUE of a deck the hall heard, Silence.PauseGraceSeconds from the
--                               pause at the earliest; an audible sample or a fill ends that grace) loads Env.nextTrack onto the
--                               stopped or quieter deck, plays it with its strip flat
--                               and the crossfader at it from where its level holds (MixJudge.heldFrom; from 0, warned once per
--                               track, when it never holds), makes it the louder deck and calls deps.onFilled(deck) only.
-- Types are MixDecksTypes'.
local DeckMath = require("../../ReplicatedStorage/DalbitMix/DeckMath")
local MixBeat = require("../../ReplicatedStorage/DalbitMix/MixBeat")
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixJudge = require("../../ReplicatedStorage/DalbitMix/MixJudge")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../ReplicatedStorage/DalbitMix/MixState")
local Core = require("./MixDecksCore")
local Fade = require("./MixDecksFade")
local Types = require("./MixDecksTypes")

local Deck, Rating, Verb = MixNames.Deck, MixNames.Rating, MixNames.Verb

type Core<P> = Types.Core<P>
type Deps<P> = Types.Deps<P>

local EMPTY_TRACK = MixBeat.track({ beats = {}, firstBeat = 0, phrases = {} }, nil, nil, nil, nil) -- an empty deck's judge input: never audible, so never read

local Watch = {}

local function releaseNudges<P>(core: Core<P>, now: number)
	for _, id in Deck.Ids do
		local deck = core.state.decks[id]
		local endsAt = DeckMath.nudgeEndsAt(deck)
		if endsAt ~= nil and now >= endsAt then
			core.state.decks[id] = DeckMath.reanchor(deck, endsAt, { verb = Verb.NudgeRelease })
		end
	end
end

local function expireArms<P>(core: Core<P>, now: number)
	for id, arm in table.clone(core.armed) do
		if now > arm.expires then
			core.armed[id] = nil
			core.loadAgainUntil[id] = nil
		end
	end
end

-- A deck that has played to its track's end stops there, so its level is 0 and the silence rule can see it.
local function pauseEnded<P>(core: Core<P>, now: number)
	for _, id in Deck.Ids do
		local deck = core.state.decks[id]
		local info = if deck.playing then Core.trackOf(core, id) else nil
		if info ~= nil and DeckMath.position(deck, now) >= info.duration then
			local ended = table.clone(DeckMath.reanchor(deck, now, { verb = Verb.Pause }))
			ended.pos = info.duration
			core.state.decks[id] = ended
		end
	end
end

-- The outgoing DJ's (or pair's) deck that is not on air locks once it is inaudible.
local function lockIdleDeck<P>(core: Core<P>, now: number)
	local louder = core.state.louder
	if louder == nil then
		return
	end
	local id = if louder == Deck.A then Deck.B else Deck.A
	if
		core.idleOwners[core.state.decks[id].owner] == true
		and Core.levels(core, id, now).level <= MixConfig.Silence.Audible
	then
		core.nextDj[id] = true
	end
end

-- A capped owner's held loop is released as it reaches its end, and the deck plays on past it.
local function releaseCappedLoops<P>(core: Core<P>, now: number)
	for _, id in Deck.Ids do
		local deck = core.state.decks[id]
		local loop = deck.loop
		if loop ~= nil and deck.playing and core.capLocked[deck.owner] == true then
			local loopEnd = loop.start + loop.length
			local speed = DeckMath.speed(deck)
			local reachedAt = deck.anchor + (loopEnd - deck.pos) / speed
			if now >= reachedAt then
				local freed = table.clone(DeckMath.reanchor(deck, reachedAt, { verb = Verb.LoopExit }))
				freed.pos = loopEnd
				core.state.decks[id] = freed
			end
		end
	end
end

local function sampleOf<P>(core: Core<P>, now: number): (MixJudge.Sample, { [string]: MixJudge.DeckLevels })
	local decks: { [string]: MixJudge.DeckInput } = {}
	local levels: { [string]: MixJudge.DeckLevels } = {}
	for _, id in Deck.Ids do
		local info = Core.trackOf(core, id)
		local level = Core.levels(core, id, now)
		levels[id] = level
		local bpm = Core.bpmOf(core, id)
		if info ~= nil and bpm ~= nil then
			local pos = DeckMath.position(core.state.decks[id], now, info.duration)
			decks[id] = { track = info.analysis, pos = pos, bpm = bpm, level = level.level, bass = level.bass }
		else
			decks[id] = { track = EMPTY_TRACK, pos = 0, bpm = 0, level = level.level, bass = level.bass }
		end
	end
	return { time = now, decks = decks }, levels
end

-- a blend is rated once per loaded song: a rated blend spends both the incoming and the outgoing load, so one into a load a
-- rated blend already went into or out of (the handed house track, a song just faded out) is a re-blend, and is neither told,
-- hyped nor reported
local function rateLoad<P>(core: Core<P>, event: MixJudge.Event): { P }?
	local env = core.env
	local id: MixNames.DeckId = event.incoming
	local rating: MixNames.RatingName = event.rating
	if core.blendedLoad[id] == core.loadSerial[id] then
		return nil
	end
	core.blendedLoad[id] = core.loadSerial[id]
	core.blendedLoad[event.outgoing] = core.loadSerial[event.outgoing]
	local owners = Core.playersOf(core)
	for _, player in owners do
		env.tell(player, id, rating)
	end
	if rating == Rating.Clean then
		for _, player in owners do
			if env.hype(player) then
				break
			end
		end
	end
	return owners
end

-- the deck the house fill goes onto: a stopped one (A first), else the quieter
local function fillDeck<P>(core: Core<P>, levels: { [string]: MixJudge.DeckLevels }): MixNames.DeckId
	for _, id in Deck.Ids do
		if not core.state.decks[id].playing then
			return id
		end
	end
	return if levels[Deck.A].level <= levels[Deck.B].level then Deck.A else Deck.B
end

-- the fill's deck plays from where its level holds (MixJudge.heldFrom through its flat strip at full), so it is not silence itself
local function heldStart<P>(core: Core<P>, id: MixNames.DeckId, key: string, info: Types.TrackInfo): number
	local state = core.state
	local at = MixJudge.heldFrom(id, state.decks[id], info.analysis, state.channels[id], state.crossfader)
	if at == nil or at >= info.duration then
		core.say(
			"fillstart:" .. key,
			Core.MODULE .. "fill track " .. key .. " never holds an audible level, so it plays from its start"
		)
		return 0
	end
	return at
end

local function fill<P>(core: Core<P>, deps: Deps<P>, now: number, levels: { [string]: MixJudge.DeckLevels })
	core.silentSince, core.pausedAt = nil, nil
	local key = core.env.nextTrack()
	local info = if key ~= nil then core.env.track(key) else nil
	if key == nil or info == nil then
		core.say(
			"fill",
			Core.MODULE
				.. "silence for "
				.. MixConfig.Silence.FillSeconds
				.. " s but the house has no next track to fill with"
		)
		return
	end
	local id = fillDeck(core, levels)
	local loaded = DeckMath.reanchor(core.state.decks[id], now, { verb = Verb.Load, track = key })
	core.state.decks[id] = DeckMath.reanchor(loaded, now, { verb = Verb.Play })
	core.state.channels[id] = MixState.empty().channels[id]
	core.state.crossfader = Fade.crossfaderToward(id)
	local played = table.clone(core.state.decks[id])
	played.pos = heldStart(core, id, key, info)
	core.state.decks[id] = played
	core.loadSerial[id] += 1
	core.armed[id], core.loadAgainUntil[id] = nil, nil
	-- the fill is the louder deck from its start, so a turn the fill ends holds it (and is released at its end)
	core.state.louder = id
	core.louderNext, core.louderSince = nil, nil
	if core.houseHeld then
		-- nobody's song: the house holds the fill, and the hand-back fade starts again toward it
		core.heldDeck = id
		core.fade = Fade.plan(core, id, now)
		return
	end
	deps.onFilled(id)
end

-- Silence.FillSeconds of summed level under Silence.Audible fills (after a DJ's PAUSE or stopping CUE, not before its grace is over)
local function watchSilence<P>(core: Core<P>, deps: Deps<P>, now: number, levels: { [string]: MixJudge.DeckLevels })
	local a, b = levels[Deck.A].level, levels[Deck.B].level
	if a + b >= MixConfig.Silence.Audible then
		core.silentSince, core.pausedAt = nil, nil
		return
	end
	if core.silentSince == nil then
		core.silentSince = now
	end
	local since, pausedAt = core.silentSince, core.pausedAt
	local graceOver = pausedAt == nil or now - pausedAt >= MixConfig.Silence.PauseGraceSeconds
	if since ~= nil and now - since >= MixConfig.Silence.FillSeconds and graceOver then
		fill(core, deps, now, levels)
	end
end

-- the louder deck changes once the levels have read the new one for Judge.HoldSeconds (at once from none), so a level wobbling
-- at Silence.Audible through a moving crossfader does not flip it
local function watchLouder<P>(
	core: Core<P>,
	now: number,
	levels: { [string]: MixJudge.DeckLevels }
): (boolean, MixNames.DeckId?)
	local reading: MixNames.DeckId? = MixJudge.louderOf(levels[Deck.A].level, levels[Deck.B].level)
	if reading == core.state.louder then
		core.louderNext, core.louderSince = nil, nil
		return false, nil
	end
	if core.louderSince == nil or reading ~= core.louderNext then
		core.louderNext, core.louderSince = reading, now
	end
	local since = core.louderSince :: number
	if core.state.louder ~= nil and now - since < MixConfig.Judge.HoldSeconds then
		return false, nil
	end
	return true, reading
end

local function changeLouder<P>(core: Core<P>, deps: Deps<P>, reading: MixNames.DeckId?)
	core.state.louder = reading
	core.louderNext, core.louderSince = nil, nil
	deps.onLouder(reading)
end

local function judgeAndWatch<P>(core: Core<P>, deps: Deps<P>, now: number)
	local sample, levels = sampleOf(core, now)
	local step: (MixJudge.Judge, MixJudge.Sample) -> MixJudge.Event? = if deps.step ~= nil
		then deps.step
		else MixJudge.step
	local event = step(core.judge, sample)
	local owners = if event ~= nil then rateLoad(core, event) else nil
	local changed, reading = watchLouder(core, now, levels)
	if event ~= nil and owners ~= nil and changed and reading == event.incoming then
		-- The line can renew or close the turn here. Keep only sampled players still holding the decks.
		changeLouder(core, deps, reading)
		local projected = Core.playersOf(core)
		for i = #owners, 1, -1 do
			if table.find(projected, owners[i]) == nil then
				table.remove(owners, i)
			end
		end
		if #owners > 0 then
			deps.onRated(event.incoming, event.rating, owners)
		end
	else
		if event ~= nil and owners ~= nil then
			deps.onRated(event.incoming, event.rating, owners)
		end
		if changed then
			changeLouder(core, deps, reading)
		end
	end
	watchSilence(core, deps, now, levels)
end

-- the house holds the decks: nothing is judged, but a held track that runs out is filled
local function holdSilence<P>(core: Core<P>, deps: Deps<P>, now: number)
	local levels: { [string]: MixJudge.DeckLevels } = {}
	for _, id in Deck.Ids do
		levels[id] = Core.levels(core, id, now)
	end
	watchSilence(core, deps, now, levels)
end

local function stepFade<P>(core: Core<P>, now: number)
	local plan = core.fade
	if plan ~= nil and Fade.step(core, plan, now) then
		core.fade = nil
	end
end

function Watch.tick<P>(core: Core<P>, deps: Deps<P>)
	local now = core.env.now()
	if not core.active then
		if core.fade ~= nil then
			stepFade(core, now)
			Core.flush(core)
		end
		return
	end
	expireArms(core, now)
	releaseNudges(core, now)
	pauseEnded(core, now)
	releaseCappedLoops(core, now)
	lockIdleDeck(core, now)
	stepFade(core, now)
	if core.houseHeld then
		holdSilence(core, deps, now)
	else
		judgeAndWatch(core, deps, now)
	end
	Core.flush(core)
end

return table.freeze(Watch)
