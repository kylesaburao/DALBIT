--!strict
-- Fake deck environment and a timed transition driven by the real judge.
-- Run from root: luau studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau
local MixBeat = require("../../../../ReplicatedStorage/DalbitMix/MixBeat")
local MixConfig = require("../../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixDecks = require("../../MixDecks")
local MixJudge = require("../../../../ReplicatedStorage/DalbitMix/MixJudge")
local MixNames = require("../../../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../../../ReplicatedStorage/DalbitMix/MixState")

local Deck, Field, Verb = MixNames.Deck, MixNames.Field, MixNames.Verb
export type P = { UserId: number }
type Rated = { deck: string, rating: MixNames.RatingName, owners: number }
export type Harness = {
	decks: MixDecks.Decks<P>,
	clock: { now: number },
	attrs: { [string]: MixState.AttrValue },
	handler: (P, unknown) -> (),
	tick: () -> (),
	hypes: { number },
	told: { string },
	rated: { Rated },
	louder: { string },
	filled: { string },
	accepted: { number },
	warns: { string },
	hands: { number },
	releases: { number },
	claims: { number },
	ticksStopped: { number },
	events: { MixJudge.Event },
	nextTrack: { key: string? },
}

local SPACING, BEATS, LEVEL = 0.5, 600, 0.8
local FAST_SPACING = 60 / 126 -- track t2 runs 126 BPM; t1 and t3 run 120
local FAST_BEAT = 0.4 -- track t4 runs 150 BPM: too far from 120 for any SYNC multiplier

local function trackOf(spacing: number): MixDecks.TrackInfo
	local beats: { number } = {}
	for i = 1, BEATS do
		beats[i] = (i - 1) * spacing
	end
	local function flat(): MixBeat.Curve
		return { hop = 1, start = 0, values = { LEVEL, LEVEL } }
	end
	local grid = { beats = beats, firstBeat = 0, phrases = { 0 } }
	return { analysis = MixBeat.track(grid, flat(), flat(), flat(), flat()), duration = (BEATS - 1) * spacing }
end
-- Track t5's level: a quiet intro of QUIET_SECONDS under Silence.Audible, one knot of it over (a blip a tick may or may not read),
-- then LEVEL. A fill that starts it from 0 is silence itself.
local KNOT = MixConfig.Judge.SampleSeconds -- the analysis's curve spacing
local QUIET, BLIP = MixConfig.Silence.Audible / 2, MixConfig.Silence.Audible * 1.4
local QUIET_SECONDS = MixConfig.Silence.FillSeconds * 2
local BLIP_KNOT = 3
local function quietIntro(): MixDecks.TrackInfo
	local info = trackOf(SPACING)
	local values: { number } = {}
	for i = 1, math.floor(info.duration / KNOT) + 1 do
		local t = (i - 1) * KNOT
		values[i] = if t >= QUIET_SECONDS then LEVEL elseif i == BLIP_KNOT then BLIP else QUIET
	end
	info.analysis.curves.rms = { hop = KNOT, start = 0, values = values }
	return info
end
-- Track t6 never holds over Silence.Audible: a fill has no audible place to start from
local function quietThroughout(): MixDecks.TrackInfo
	local info = trackOf(SPACING)
	info.analysis.curves.rms = { hop = KNOT, start = 0, values = { QUIET, QUIET } }
	return info
end
local TRACKS: { [string]: MixDecks.TrackInfo } = {
	t1 = trackOf(SPACING),
	t2 = trackOf(FAST_SPACING),
	t3 = trackOf(SPACING),
	t4 = trackOf(FAST_BEAT),
	t5 = quietIntro(),
	t6 = quietThroughout(),
}

type Transition = {
	louder: (Harness) -> (),
	rated: (MixNames.RatingName, { P }, number) -> (),
	grade: MixNames.RatingName?,
}
local function harness(withPlaylists: boolean, transition: Transition?): Harness
	local h: Harness
	local attrs: { [string]: MixState.AttrValue } = {}
	local connected: ((P, unknown) -> ())? = nil
	local playlists: MixDecks.Playlists? = nil
	if withPlaylists then
		playlists = {
			hand = function(at: number): (MixDecks.Handed?, boolean)
				table.insert(h.hands, at)
				return { key = "t1", start = at - 12 }, true
			end,
			release = function(endsAt: number)
				table.insert(h.releases, endsAt)
			end,
		}
	end
	local env: MixDecks.Env<P> = {
		now = function()
			return h.clock.now
		end,
		idOf = function(player: P)
			return player.UserId
		end,
		every = function(_seconds: number, fn: () -> ())
			h.tick = fn
			return function()
				table.insert(h.ticksStopped, h.clock.now)
				h.tick = function() end
			end
		end,
		publish = function(changed)
			for key, value in changed do
				attrs[key] = value
			end
		end,
		unpublish = function(keys)
			for _, key in keys do
				attrs[key] = nil
			end
		end,
		connect = function(handler)
			connected = handler
			return function() end
		end,
		tell = function(player: P, deck: string, rating: string)
			table.insert(h.told, player.UserId .. deck .. rating)
		end,
		track = function(key: string)
			return TRACKS[key]
		end,
		nextTrack = function()
			return h.nextTrack.key
		end,
		playlists = playlists,
		claimHall = function()
			table.insert(h.claims, h.clock.now)
			return function() end
		end,
		hype = function(player: P)
			table.insert(h.hypes, player.UserId)
			return true
		end,
		warn = function(message: string)
			table.insert(h.warns, message)
		end,
		close = function() end,
	}
	local decks = MixDecks.new({
		env = env,
		onRated = function(deck, rating, owners)
			table.insert(h.rated, { deck = deck, rating = rating, owners = #owners })
			if transition ~= nil then
				assert(deck == Deck.B, "expected the incoming deck")
				transition.rated(rating, owners, h.clock.now)
			end
		end,
		onLouder = function(deck)
			table.insert(h.louder, if deck ~= nil then deck else "none")
			if transition ~= nil and deck == Deck.B then
				transition.louder(h)
			end
		end,
		onFilled = function(deck)
			table.insert(h.filled, deck)
		end,
		onRequest = function(player: P)
			table.insert(h.accepted, player.UserId)
		end,
		step = function(judge, sample)
			if transition == nil then
				return table.remove(h.events, 1)
			end
			local event = MixJudge.step(judge, sample)
			if event ~= nil and transition.grade ~= nil then
				event.rating = transition.grade
			end
			return event
		end,
	})
	h = {
		decks = decks,
		handler = assert(connected, "missing deck connection"),
		clock = { now = 1000 },
		attrs = attrs,
		tick = function() end,
		hypes = {},
		told = {},
		rated = {},
		louder = {},
		filled = {},
		accepted = {},
		warns = {},
		hands = {},
		releases = {},
		claims = {},
		ticksStopped = {},
		events = {},
		nextTrack = { key = "t3" },
	}
	return h
end

local function send(h: Harness, player: P, request: { [string]: unknown })
	if request[Field.At] == nil then
		request[Field.At] = h.clock.now
	end
	h.handler(player, request)
end
local function press(h: Harness, player: P, verb: string, deck: string)
	send(h, player, { [Field.Verb] = verb, [Field.Deck] = deck })
end
local function load(h: Harness, player: P, deck: string, track: string)
	send(h, player, { [Field.Verb] = Verb.Load, [Field.Deck] = deck, [Field.Track] = track })
end
local function advance(h: Harness, seconds: number)
	h.clock.now += seconds
end
local function tickFor(h: Harness, seconds: number)
	local step = MixConfig.Judge.SampleSeconds
	local elapsed = 0
	while elapsed < seconds - 1e-9 do
		advance(h, step)
		elapsed += step
		h.tick()
	end
end
-- the line's hold applied: deck A's and deck B's owners, the players locked (MixNames.Lock) and the players cap locked
local function own(h: Harness, a: P?, b: P?, locked: { [P]: MixNames.LockName }?, capped: { P }?)
	local owners: { [string]: P } = {}
	if a ~= nil then
		owners[Deck.A] = a
	end
	if b ~= nil then
		owners[Deck.B] = b
	end
	local capLocked: { [P]: boolean } = {}
	if capped ~= nil then
		for _, player in capped do
			capLocked[player] = true
		end
	end
	h.decks:apply({ owners = owners, locked = if locked ~= nil then locked else {}, capLocked = capLocked })
end

local function crossfade(host: P, guest: P?, transition: Transition, slow: boolean?): Harness
	local h = harness(true, transition)
	h.decks:take(host)
	local incoming = guest or host
	own(h, host, incoming)
	load(h, incoming, Deck.B, "t3")
	local settle = MixConfig.Judge.HoldSeconds * 2
	tickFor(h, settle)
	press(h, incoming, Verb.Play, Deck.B)
	if slow then
		send(h, host, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 0.65 })
		tickFor(h, settle)
	end
	send(h, host, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 1 })
	tickFor(h, settle)
	return h
end
return table.freeze({
	harness = harness,
	send = send,
	press = press,
	load = load,
	advance = advance,
	tickFor = tickFor,
	own = own,
	crossfade = crossfade,
	spacing = SPACING,
	tracks = TRACKS,
	quietSeconds = QUIET_SECONDS,
	knot = KNOT,
})
