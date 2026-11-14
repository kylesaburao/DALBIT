--!strict
-- Offline test of the hall mixer's authoritative server (DalbitMix/MixDecks.luau and its helpers) over a fake Env: the owner
-- checks, the rate limits, LOAD AGAIN TO REPLACE, the silence fill, and take and release through the
-- Playlists seam. Each test names the failure it catches; every number is read from MixConfig. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_decks.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The judge's own ratings are tested in
-- mix_judge.luau, so the scripted judge step here feeds this server events and checks what it does with them.
local MixBeat = require("../../../ReplicatedStorage/DalbitMix/MixBeat")
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixDecks = require("../MixDecks")
local MixJudge = require("../../../ReplicatedStorage/DalbitMix/MixJudge")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../../ReplicatedStorage/DalbitMix/MixState")

local Attr, Control, Deck, Field, Lock, Rating, Verb =
	MixNames.Attr, MixNames.Control, MixNames.Deck, MixNames.Field, MixNames.Lock, MixNames.Rating, MixNames.Verb

type P = { UserId: number }
type Rated = { deck: string, rating: MixNames.RatingName, owners: number }
type Harness = {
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

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local DJ: P, GUEST: P, STRANGER: P = { UserId = 11 }, { UserId = 22 }, { UserId = 33 }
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
-- a DJ's PAUSE silences the hall: the house fills after the silence rule's own wait and the pause's grace, whichever is longer
local PAUSE_FILL = math.max(MixConfig.Silence.FillSeconds, MixConfig.Silence.PauseGraceSeconds)
-- a PAUSE pressed before the taken deck A starts lands at its start, Takeback.HandLeadSeconds ahead, and the grace runs from there
local FIRST_PAUSE_FILL = PAUSE_FILL + MixConfig.Takeback.HandLeadSeconds
local BLIP_KNOT = 3
local OFF_PHASE = KNOT * 1.2 -- a tick step off the curve's knots, as a live server's ticks are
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

local function harness(withPlaylists: boolean): Harness
	local h: Harness = {
		decks = nil :: any,
		clock = { now = 1000 },
		attrs = {},
		handler = function() end,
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
				h.attrs[key] = value
			end
		end,
		unpublish = function(keys)
			for _, key in keys do
				h.attrs[key] = nil
			end
		end,
		connect = function(handler)
			h.handler = handler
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
	h.decks = MixDecks.new({
		env = env,
		onRated = function(deck, rating, owners)
			table.insert(h.rated, { deck = deck, rating = rating, owners = #owners })
		end,
		onLouder = function(deck)
			table.insert(h.louder, if deck ~= nil then deck else "none")
		end,
		onFilled = function(deck)
			table.insert(h.filled, deck)
		end,
		onRequest = function(player: P)
			table.insert(h.accepted, player.UserId)
		end,
		step = function(_judge, _sample)
			return table.remove(h.events, 1)
		end,
	})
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
-- LOOP at a size, as the panel's LOOP pad sends it (the shared SIZE and QUANTIZE)
local function loopPress(h: Harness, player: P, deck: string, size: number)
	send(h, player, {
		[Field.Verb] = Verb.Loop,
		[Field.Deck] = deck,
		[Field.Size] = size,
		[Field.Quantize] = true,
		[Field.At] = h.clock.now,
	})
end
local LOOP_SHORT = MixConfig.Grid.DefaultSize
local LOOP_LONG = MixConfig.Grid.Sizes[#MixConfig.Grid.Sizes - 1] -- a size longer than the default
local function load(h: Harness, player: P, deck: string, track: string)
	send(h, player, { [Field.Verb] = Verb.Load, [Field.Deck] = deck, [Field.Track] = track })
end
local function attr(h: Harness, deck: string, field: string): MixState.AttrValue?
	return h.attrs[Attr.key(deck, field)]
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
local function tickEvery(h: Harness, step: number, seconds: number)
	local stop = h.clock.now + seconds
	while h.clock.now < stop do
		advance(h, step)
		h.tick()
	end
end
local function started(): Harness
	local h = harness(true)
	h.decks:take(DJ)
	return h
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
local function event(rating: MixNames.RatingName, incoming: string): MixJudge.Event
	return {
		kind = "Blend",
		rating = rating,
		incoming = incoming,
		outgoing = if incoming == Deck.A then Deck.B else Deck.A,
		time = 0,
	}
end

test(
	"only a deck's owner moves it, a guest owns the other deck and the crossfader is any owner's (else anyone could pause a DJ)",
	function()
		local h = started()
		own(h, DJ, GUEST)
		press(h, GUEST, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "a guest paused the host's deck")
		press(h, STRANGER, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "a stranger paused a deck")
		press(h, DJ, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "the owner could not pause")
		load(h, GUEST, Deck.B, "t2")
		expect(attr(h, Deck.B, Attr.Deck.Track) == "t2", "the guest could not load their own deck")
		send(
			h,
			DJ,
			{ [Field.Verb] = Verb.Channel, [Field.Deck] = Deck.B, [Field.Control] = Control.Low, [Field.Value] = 0 }
		)
		expect(attr(h, Deck.B, Control.Low) == MixConfig.Defaults.Knob, "the host moved the guest's channel strip")
		send(
			h,
			GUEST,
			{ [Field.Verb] = Verb.Channel, [Field.Deck] = Deck.B, [Field.Control] = Control.Low, [Field.Value] = 0 }
		)
		expect(attr(h, Deck.B, Control.Low) == 0, "the guest could not move their strip")
		advance(h, 1)
		send(h, GUEST, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 1 })
		expect(
			h.attrs[Attr.Shared.Crossfader] == 1 and h.attrs[Attr.Shared.CrossOwner] == GUEST.UserId,
			"the crossfader's last mover was not recorded"
		)
		advance(h, 1)
		send(h, STRANGER, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 0 })
		expect(h.attrs[Attr.Shared.Crossfader] == 1, "a stranger moved the crossfader")
	end
)

-- a press that flips deck A's play state, so every press that lands shows
local function toggle(h: Harness)
	press(h, DJ, if attr(h, Deck.A, Attr.Deck.Playing) == true then Verb.Pause else Verb.Play, Deck.A)
end
-- the rolling second of the transport limit has passed since every earlier press
local function clearWindow(h: Harness)
	advance(h, 1 + 0.001)
end
-- deck B loaded (paused) under the DJ, with the transport window clear
local function bothDecks(): Harness
	local h = started()
	own(h, DJ, DJ)
	load(h, DJ, Deck.B, "t2")
	clearWindow(h)
	return h
end

test(
	"two transport presses on both decks inside one second both land (a dropped PLAY B after PAUSE A silences the hall)",
	function()
		local h = bothDecks()
		expect(attr(h, Deck.B, Attr.Deck.Track) == "t2", "deck B did not load")
		press(h, DJ, Verb.Pause, Deck.A)
		advance(h, 0.08)
		press(h, DJ, Verb.Play, Deck.B)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "PAUSE A did not land")
		expect(attr(h, Deck.B, Attr.Deck.Playing) == true, "PLAY B 80 ms after PAUSE A was dropped")
		press(h, DJ, Verb.Play, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "a third press at the same instant was dropped")
	end
)

test(
	"transport allows Rate.TransportPerSecond presses in any rolling second per player and drops the next (a spam would flood the state)",
	function()
		local h = bothDecks()
		local step = 1 / (MixConfig.Rate.TransportPerSecond * 2)
		local first = h.clock.now
		for _ = 1, MixConfig.Rate.TransportPerSecond do
			local before = attr(h, Deck.A, Attr.Deck.Playing)
			toggle(h)
			expect(attr(h, Deck.A, Attr.Deck.Playing) ~= before, "a press within the per-second count was dropped")
			advance(h, step)
		end
		local before = attr(h, Deck.A, Attr.Deck.Playing)
		toggle(h)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == before, "a press over the per-second count went through")
		h.clock.now = first + 1 + 0.001
		toggle(h)
		expect(
			attr(h, Deck.A, Attr.Deck.Playing) ~= before,
			"a press once the first left the rolling second was refused"
		)
		before = attr(h, Deck.A, Attr.Deck.Playing)
		toggle(h)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == before, "the window reset whole instead of rolling")
	end
)

test(
	"a release always follows its press, even with the transport count spent, and two releases on both decks land together (a dropped release leaves a CUE or nudge held)",
	function()
		local h = bothDecks()
		press(h, DJ, Verb.CueHold, Deck.B)
		press(h, DJ, Verb.CueRelease, Deck.B)
		expect(attr(h, Deck.B, Attr.Deck.Preview) == false, "a CUE release right after its hold was dropped")
		press(h, DJ, Verb.CueHold, Deck.B)
		press(h, DJ, Verb.NudgeUp, Deck.A)
		expect(
			attr(h, Deck.B, Attr.Deck.Preview) == true and attr(h, Deck.A, Attr.Deck.Nudge) == 1,
			"a CUE hold and a nudge inside one second did not both land"
		)
		local spent = 3 -- the two CUE holds and the nudge; the paired release is not counted
		for _ = spent + 1, MixConfig.Rate.TransportPerSecond do
			press(h, DJ, Verb.NudgeUp, Deck.A)
		end
		press(h, DJ, Verb.CueRelease, Deck.B)
		press(h, DJ, Verb.NudgeRelease, Deck.A)
		expect(attr(h, Deck.B, Attr.Deck.Preview) == false, "a CUE release with the count spent was dropped")
		expect(attr(h, Deck.A, Attr.Deck.Nudge) == 0, "a nudge release with the count spent was dropped")
		press(h, DJ, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "the releases opened room over the per-second count")
	end
)

test(
	"a release with nothing held is a transport press, and the latest continuous value lands on the next tick (release spam would flood the state; a dropped last drag value would stick)",
	function()
		local h = bothDecks()
		for _ = 1, MixConfig.Rate.TransportPerSecond do
			press(h, DJ, Verb.NudgeRelease, Deck.A)
		end
		press(h, DJ, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "releases with nothing held were not counted")
		send(h, DJ, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 0.2 })
		send(h, DJ, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 0.9 })
		expect(h.attrs[Attr.Shared.Crossfader] == 0.2, "the first continuous value was not applied at once")
		advance(h, 1 / MixConfig.Rate.ControlPerSecond + 0.001)
		h.tick()
		expect(h.attrs[Attr.Shared.Crossfader] == 0.9, "the held-back latest continuous value was lost")
	end
)

test(
	"a LOAD onto an audible deck needs a second press inside Load.ReplaceSeconds, and a load gap of Load.GapSeconds holds per deck (an accidental double click would replace the track on air)",
	function()
		local h = started()
		own(h, DJ, DJ)
		load(h, DJ, Deck.A, "t2")
		expect(attr(h, Deck.A, Attr.Deck.Track) == "t1", "the first press replaced an audible deck")
		local until_ = attr(h, Deck.A, Attr.Flag.LoadAgainUntil)
		expect(
			until_ == h.clock.now + MixConfig.Load.ReplaceSeconds,
			"LOAD AGAIN was not published until the window's end"
		)
		advance(h, MixConfig.Load.ReplaceSeconds / 2)
		load(h, DJ, Deck.A, "t2")
		expect(attr(h, Deck.A, Attr.Deck.Track) == "t2", "the second press did not load")
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "a loaded deck was not left paused")
		expect(attr(h, Deck.A, Attr.Flag.LoadAgainUntil) == 0, "the LOAD AGAIN flag was left up after the load")
		advance(h, MixConfig.Load.GapSeconds + 0.1)
		press(h, DJ, Verb.Play, Deck.A)
		advance(h, MixConfig.Load.GapSeconds + 0.1)
		load(h, DJ, Deck.A, "t1")
		advance(h, MixConfig.Load.ReplaceSeconds + 0.5)
		load(h, DJ, Deck.A, "t1")
		expect(
			attr(h, Deck.A, Attr.Deck.Track) == "t2",
			"a second press after the window loaded instead of arming again"
		)
		advance(h, 0.2)
		load(h, DJ, Deck.B, "t1")
		advance(h, 0.2)
		load(h, DJ, Deck.B, "t3")
		expect(attr(h, Deck.B, Attr.Deck.Track) == "t1", "a second load of the same deck inside the gap went through")
		advance(h, 0.2)
		load(h, DJ, Deck.B, "not a track")
		expect(attr(h, Deck.B, Attr.Deck.Track) == "t1", "a key that is no hall track loaded")
	end
)

test(
	"a blend's rating goes to both owners and onRated, and CLEAN starts one HYPE; MixDecks pays no JOB (MixLine pays, once)",
	function()
		local h = started()
		own(h, DJ, GUEST)
		load(h, GUEST, Deck.B, "t2")
		table.insert(h.events, event(Rating.Clean, Deck.B))
		h.tick()
		expect(#h.hypes == 1, "CLEAN did not start exactly one HYPE for the pair")
		expect(#h.told == 2, "the rating word did not go to both owners")
		expect(
			#h.rated == 1 and h.rated[1].owners == 2 and h.rated[1].rating == Rating.Clean,
			"onRated was not given the rating and both owners"
		)
		advance(h, MixConfig.Load.GapSeconds + 0.1)
		load(h, GUEST, Deck.B, "t3")
		table.insert(h.events, event(Rating.Smooth, Deck.B))
		h.tick()
		expect(#h.rated == 2 and #h.hypes == 1, "SMOOTH of a new load was not rated, or it started a HYPE")
	end
)

test(
	"a blend is rated once per loaded song: a re-blend of the same two loads is neither told, hyped nor reported, and a new load is rated again (crossfader flips of one pair paid a JOB each)",
	function()
		local h = started()
		load(h, DJ, Deck.B, "t2")
		table.insert(h.events, event(Rating.Clean, Deck.B))
		h.tick()
		expect(#h.rated == 1 and #h.hypes == 1 and #h.told == 1, "the first blend into the new load was not rated")
		for _, back in { Deck.A, Deck.B, Deck.A } do
			table.insert(h.events, event(Rating.Clean, back))
			h.tick()
		end
		expect(
			#h.rated == 1 and #h.hypes == 1 and #h.told == 1,
			"a re-blend of the same loads was rated " .. #h.rated .. " times in all"
		)
		advance(h, MixConfig.Load.GapSeconds + 0.1)
		load(h, DJ, Deck.A, "t3")
		advance(h, MixConfig.Load.ReplaceSeconds / 2)
		load(h, DJ, Deck.A, "t3")
		expect(attr(h, Deck.A, Attr.Deck.Track) == "t3", "deck A was not loaded again")
		table.insert(h.events, event(Rating.Clean, Deck.A))
		h.tick()
		expect(#h.rated == 2, "the blend into a new load was not rated")
	end
)

test(
	"a rated blend spends the outgoing load as well as the incoming one: blending back into the handed house track or into a song that just faded out unrated is not rated (the house track is not the DJ's song; a fade back paid a second JOB)",
	function()
		local h = started()
		load(h, DJ, Deck.B, "t2")
		table.insert(h.events, event(Rating.Clean, Deck.B))
		h.tick()
		expect(#h.rated == 1, "the blend out of the house track was not rated")
		table.insert(h.events, event(Rating.Clean, Deck.A))
		h.tick()
		expect(#h.rated == 1, "the blend back into the handed house track was rated")

		local faded = started()
		load(faded, DJ, Deck.B, "t2") -- deck B comes on air with no rated blend into it
		advance(faded, MixConfig.Load.GapSeconds + 0.1)
		load(faded, DJ, Deck.A, "t3")
		advance(faded, MixConfig.Load.ReplaceSeconds / 2)
		load(faded, DJ, Deck.A, "t3")
		expect(attr(faded, Deck.A, Attr.Deck.Track) == "t3", "deck A was not loaded again")
		table.insert(faded.events, event(Rating.Clean, Deck.A))
		faded.tick()
		expect(#faded.rated == 1, "the blend into the new load was not rated")
		table.insert(faded.events, event(Rating.Clean, Deck.B))
		faded.tick()
		expect(#faded.rated == 1, "the blend back into the song that just faded out was rated")
	end
)

test(
	"the published Louder is the server's held louder deck: it follows onLouder, the house's held deck while the house holds the decks, and none after the release (the panel and the lights read their own louder deck)",
	function()
		local h = started()
		expect(h.attrs[Attr.Shared.Louder] == MixNames.Encoding.NoDeck, "a louder deck was published before any tick")
		tickFor(h, MixConfig.Takeback.HandLeadSeconds + MixConfig.Judge.SampleSeconds * 2)
		expect(#h.louder >= 1 and h.louder[#h.louder] == Deck.A, "deck A did not become the louder deck")
		expect(h.attrs[Attr.Shared.Louder] == Deck.A, "the louder deck the server holds was not published")

		local early = started() -- deck A plays but no tick has read a louder deck yet
		early.decks:fadeToHouse()
		expect(early.decks:heldDeck() == Deck.A, "the house does not hold the playing deck A")
		expect(
			early.attrs[Attr.Shared.Louder] == Deck.A,
			"the held deck was not published as the louder one while the house holds it"
		)
		early.decks:release(early.clock.now)
		expect(
			early.attrs[Attr.Shared.Louder] == MixNames.Encoding.NoDeck,
			"a louder deck was left published after the release"
		)
	end
)

test(
	"summed level under Silence.Audible for Silence.FillSeconds fills the stopped deck with the next shuffle track, once (silence would stall the hall)",
	function()
		local h = started()
		press(h, DJ, Verb.Pause, Deck.A)
		tickFor(h, FIRST_PAUSE_FILL - MixConfig.Judge.SampleSeconds * 2)
		expect(#h.filled == 0, "filled before the silence had lasted long enough")
		tickFor(h, MixConfig.Judge.SampleSeconds * 3)
		expect(#h.filled == 1 and h.filled[1] == Deck.A, "the silent deck was not filled")
		expect(
			attr(h, Deck.A, Attr.Deck.Track) == "t3" and attr(h, Deck.A, Attr.Deck.Playing) == true,
			"the fill track did not play"
		)
		expect(h.attrs[Attr.Shared.Crossfader] == 0, "the crossfader was not put at the filled deck")
		tickFor(h, MixConfig.Silence.FillSeconds)
		expect(#h.filled == 1, "a deck playing at full was filled again")
	end
)

test("a fill with no next track warns and changes nothing (a silent skip would hide a broken playlist)", function()
	local h = started()
	h.nextTrack.key = nil
	press(h, DJ, Verb.Pause, Deck.A)
	tickFor(h, FIRST_PAUSE_FILL + MixConfig.Judge.SampleSeconds * 2)
	expect(#h.filled == 0 and #h.warns > 0, "no warning and no fill was expected")
end)

test(
	"take hands the hall over through Playlists.hand and claims it once, release gives the music back and stops the tick (the house must not stay silent)",
	function()
		local h = harness(true)
		h.decks:take(DJ)
		expect(
			#h.hands == 1 and h.hands[1] == h.clock.now + MixConfig.Takeback.HandLeadSeconds,
			"hand was not asked for the lead time ahead"
		)
		expect(
			attr(h, Deck.A, Attr.Deck.Track) == "t1" and attr(h, Deck.A, Attr.Deck.Playing) == true,
			"deck A did not take the house track"
		)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == 12, "deck A did not start where the house track had reached")
		expect(
			attr(h, Deck.A, Attr.Deck.Owner) == DJ.UserId and #h.claims == 1,
			"the first owner or the claim is missing"
		)
		h.decks:take(GUEST)
		expect(#h.hands == 1 and #h.claims == 1, "a second take handed or claimed again")
		h.decks:release(h.clock.now + 30)
		expect(#h.releases == 1 and h.releases[1] == h.clock.now + 30, "release did not reach Playlists.release")
		expect(#h.ticksStopped == 1, "the tick kept running after release")
		expect(attr(h, Deck.A, Attr.Deck.Owner) == 0, "a deck kept its owner after the house took the music back")
		press(h, DJ, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "a former owner paused a house deck")
	end
)

test(
	"without the playlists seam take and release warn once and change nothing (the missing seam must be heard)",
	function()
		local h = harness(false)
		h.decks:take(DJ)
		h.decks:take(DJ)
		expect(
			attr(h, Deck.A, Attr.Deck.Track) == MixNames.Encoding.NoTrack and #h.claims == 0,
			"a take without a seam changed the state"
		)
		expect(#h.warns == 1, "expected one warning, got " .. #h.warns)
	end
)

test(
	"a held nudge is released after Nudge.MaxSeconds, a hot cue is set at the playhead and a load clears it (a stuck nudge would drift the deck away)",
	function()
		local h = started()
		press(h, DJ, Verb.NudgeUp, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Nudge) == 1, "the nudge was not applied")
		advance(h, MixConfig.Takeback.HandLeadSeconds + MixConfig.Nudge.MaxSeconds + 0.1)
		h.tick()
		expect(attr(h, Deck.A, Attr.Deck.Nudge) == 0, "the nudge was not released")
		send(h, DJ, { [Field.Verb] = Verb.HotCueSet, [Field.Deck] = Deck.A, [Field.Pad] = 2 })
		local cue = h.attrs[Attr.hotCue(Deck.A, 2)]
		expect(type(cue) == "number" and cue > 0, "the hot cue was not stored at the playhead")
		advance(h, 0.2)
		press(h, DJ, Verb.Pause, Deck.A)
		advance(h, 0.2)
		load(h, DJ, Deck.A, "t2")
		expect(h.attrs[Attr.hotCue(Deck.A, 2)] == MixNames.Encoding.NoHotCue, "a load kept the old track's hot cue")
	end
)

test(
	"SYNC sets the tempo that matches the other deck, and flashes with no change when none fits (a silent refusal would look broken)",
	function()
		local h = started()
		own(h, DJ, DJ)
		load(h, DJ, Deck.B, "t2")
		advance(h, 0.2)
		press(h, DJ, Verb.Sync, Deck.B)
		local tempo = attr(h, Deck.B, Attr.Deck.Tempo)
		expect(type(tempo) == "number" and math.abs(tempo - (120 / 126 - 1)) < 1e-9, "SYNC did not match 120 BPM")
		expect(attr(h, Deck.B, Attr.Flag.SyncRefusedAt) == 0, "a fitting SYNC flashed")
		advance(h, MixConfig.Load.GapSeconds + 0.1)
		load(h, DJ, Deck.B, "t4")
		advance(h, 0.2)
		local before = attr(h, Deck.B, Attr.Deck.Tempo)
		press(h, DJ, Verb.Sync, Deck.B)
		expect(attr(h, Deck.B, Attr.Flag.SyncRefusedAt) == h.clock.now, "a SYNC that fits no tempo did not flash")
		expect(attr(h, Deck.B, Attr.Deck.Tempo) == before, "a refused SYNC changed the tempo")
	end
)

test(
	"a locked outgoing DJ's panel is read-only, and the fade to the house flattens the louder deck and drops the other (a leaving DJ must not be able to sabotage; case 1)",
	function()
		local h = started()
		own(h, DJ, GUEST)
		send(
			h,
			DJ,
			{ [Field.Verb] = Verb.Channel, [Field.Deck] = Deck.A, [Field.Control] = Control.Low, [Field.Value] = 0.1 }
		)
		h.tick()
		expect(h.decks:louder() == Deck.A, "deck A was not the louder deck")
		own(h, DJ, GUEST, { [DJ] = Lock.ReadOnly })
		press(h, DJ, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "a locked DJ paused")
		h.decks:fadeToHouse()
		expect(
			attr(h, Deck.A, Attr.Deck.Owner) == 0 and attr(h, Deck.B, Attr.Deck.Owner) == 0,
			"the decks kept owners while handed back"
		)
		tickFor(
			h,
			MixConfig.Takeback.FlatBars * MixConfig.Takeback.BeatsPerBar * 0.5 + MixConfig.Takeback.ChannelSeconds + 1
		)
		expect(attr(h, Deck.A, Control.Low) == MixConfig.Defaults.Knob, "the louder deck's EQ did not go flat")
		expect(
			attr(h, Deck.A, Control.Fader) == MixConfig.Defaults.Fader and attr(h, Deck.B, Control.Fader) == 0,
			"the faders did not come to the louder deck"
		)
		expect(h.attrs[Attr.Shared.Crossfader] == 0, "the crossfader did not come to deck A")
		table.insert(h.events, event(Rating.Clean, Deck.B))
		h.tick()
		expect(#h.rated == 0 and #h.filled == 0, "a handed-back blend was rated, or a fill was told to the line")
	end
)

test(
	"an Idle lock locks the outgoing DJ's inaudible non-air deck and flags it NEXT DJ, until the incoming DJ is set (the handover must not let the outgoing DJ cue the next deck)",
	function()
		local h = started()
		own(h, DJ, DJ)
		advance(h, 0.2)
		load(h, DJ, Deck.B, "t2")
		h.tick()
		own(h, DJ, DJ, { [DJ] = Lock.Idle })
		h.tick()
		expect(attr(h, Deck.B, Attr.Flag.NextDj) == true, "the idle deck was not flagged NEXT DJ")
		expect(attr(h, Deck.A, Attr.Flag.NextDj) == false, "the on-air deck was flagged")
		advance(h, 0.2)
		press(h, DJ, Verb.Play, Deck.B)
		expect(attr(h, Deck.B, Attr.Deck.Playing) == false, "the locked deck played")
		advance(h, 0.2)
		press(h, DJ, Verb.Cue, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "the on-air deck was locked too")
		own(h, DJ, DJ, { [DJ] = Lock.Idle })
		expect(attr(h, Deck.B, Attr.Flag.NextDj) == true, "the same hold applied again dropped the flag")
		own(h, GUEST, nil)
		expect(attr(h, Deck.B, Attr.Flag.NextDj) == false, "the flag outlived the handover")
	end
)

test(
	"the grid verbs reach the deck with their size and Quantize (a size or a Quantize dropped on the way would loop or jump the wrong length)",
	function()
		local h = started()
		local size = MixConfig.Grid.Sizes[2]
		send(h, DJ, {
			[Field.Verb] = Verb.Loop,
			[Field.Deck] = Deck.A,
			[Field.Size] = size,
			[Field.Quantize] = true,
			[Field.At] = h.clock.now,
		})
		local length = attr(h, Deck.A, Attr.Deck.LoopLength)
		expect(type(length) == "number" and math.abs((length :: number) - size * SPACING) < 1e-6, "the loop length")
		advance(h, 0.2)
		press(h, DJ, Verb.LoopHalve, Deck.A)
		local halved = attr(h, Deck.A, Attr.Deck.LoopLength)
		expect(type(halved) == "number" and math.abs((halved :: number) - size * SPACING / 2) < 1e-6, "HALVE")
		advance(h, 0.2)
		press(h, DJ, Verb.LoopExit, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.LoopLength) == MixNames.Encoding.NoLoop, "the loop was not left")
	end
)

test(
	"a cap lock refuses an owner's transport and loop-in, keeps the mixer and HYPE, and frees a held loop at its end (an endless loop would hold the room while the line waits)",
	function()
		local h = started()
		loopPress(h, DJ, Deck.A, LOOP_SHORT)
		expect(
			type(attr(h, Deck.A, Attr.Deck.LoopLength)) == "number"
				and attr(h, Deck.A, Attr.Deck.LoopLength) ~= MixNames.Encoding.NoLoop,
			"the loop was not set"
		)
		own(h, DJ, DJ, nil, { DJ })
		advance(h, 0.2)
		loopPress(h, DJ, Deck.B, LOOP_LONG)
		press(h, DJ, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "a capped owner paused")
		send(
			h,
			DJ,
			{ [Field.Verb] = Verb.Channel, [Field.Deck] = Deck.A, [Field.Control] = Control.Low, [Field.Value] = 0.3 }
		)
		expect(attr(h, Deck.A, Control.Low) == 0.3, "the mixer was locked with the transport")
		advance(h, 0.2)
		press(h, DJ, Verb.Hype, "")
		tickFor(h, MixConfig.Takeback.HandLeadSeconds + LOOP_SHORT * SPACING + 1)
		expect(
			attr(h, Deck.A, Attr.Deck.LoopLength) == MixNames.Encoding.NoLoop,
			"the held loop was not released at its end"
		)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "releasing the loop stopped the deck")
	end
)

test(
	"endsAt is the server time the loaded track reaches its end at its speed, nil for an empty or a paused deck (the house must not take the hall back early)",
	function()
		local h = started()
		local at = h.clock.now + MixConfig.Takeback.HandLeadSeconds
		local duration = TRACKS.t1.duration
		local handedPos = 12 -- the hall's hand-back stub: the track started 12 s before the takeover
		local ends = h.decks:endsAt(Deck.A)
		expect(
			ends ~= nil and math.abs(ends - (at + duration - handedPos)) < 1e-6,
			"the end of the playing deck was " .. tostring(ends)
		)
		expect(h.decks:endsAt(Deck.B) == nil, "an empty deck had an end")
		advance(h, 0.2)
		press(h, DJ, Verb.Pause, Deck.A)
		expect(h.decks:endsAt(Deck.A) == nil, "a paused deck had an end")
	end
)

test(
	"a solo take gives the DJ both decks and the crossfader (every deck B and channel B request was refused as not the owner)",
	function()
		local h = started()
		expect(
			attr(h, Deck.A, Attr.Deck.Owner) == DJ.UserId and attr(h, Deck.B, Attr.Deck.Owner) == DJ.UserId,
			"the solo DJ does not own both decks"
		)
		expect(h.attrs[Attr.Shared.CrossOwner] == DJ.UserId, "the solo DJ does not own the crossfader")
		load(h, DJ, Deck.B, "t2")
		expect(attr(h, Deck.B, Attr.Deck.Track) == "t2", "the solo DJ could not load deck B")
		send(
			h,
			DJ,
			{ [Field.Verb] = Verb.Channel, [Field.Deck] = Deck.B, [Field.Control] = Control.Low, [Field.Value] = 0 }
		)
		expect(attr(h, Deck.B, Control.Low) == 0, "the solo DJ could not move channel B")
	end
)

test(
	"a take while the house holds the decks gives them to the new DJ, stops the hand-back fade and turns the judge and the silence fill back on (the next DJ owned nothing and the hall could fall silent)",
	function()
		local h = started()
		tickFor(h, MixConfig.Takeback.HandLeadSeconds + MixConfig.Judge.SampleSeconds)
		h.decks:fadeToHouse()
		tickFor(h, MixConfig.Judge.SampleSeconds * 2)
		h.decks:take(GUEST)
		expect(#h.hands == 1 and #h.claims == 1, "the take handed the hall over or claimed it again")
		expect(
			attr(h, Deck.A, Attr.Deck.Owner) == GUEST.UserId and attr(h, Deck.B, Attr.Deck.Owner) == GUEST.UserId,
			"the new DJ does not own both decks"
		)
		local crossfader = h.attrs[Attr.Shared.Crossfader]
		tickFor(h, MixConfig.Takeback.ChannelSeconds)
		expect(h.attrs[Attr.Shared.Crossfader] == crossfader, "the hand-back fade kept moving the crossfader")
		press(h, GUEST, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "the new DJ's press was refused")
		tickFor(h, PAUSE_FILL + MixConfig.Judge.SampleSeconds * 2)
		expect(#h.filled == 1, "the silence rule stayed off after the take")
	end
)

test(
	"a take while another DJ holds the decks (the handover) passes both to the incoming DJ and leaves the locked outgoing DJ read-only (else nobody could mix)",
	function()
		local h = started()
		own(h, DJ, DJ, { [DJ] = Lock.ReadOnly })
		h.decks:take(GUEST)
		expect(#h.hands == 1, "the handover handed the hall over again")
		press(h, DJ, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "the outgoing DJ paused during the handover")
		press(h, GUEST, Verb.Pause, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "the incoming DJ's press was refused")
	end
)

test(
	"after a take, no request of the outgoing pair acts: every control, HYPE and the crossfader are refused for the locked DJ and their deckless guest (brief 61 item 153.3: no sabotage while the incoming DJ mixes)",
	function()
		local h = started()
		own(h, DJ, GUEST)
		advance(h, 1)
		h.decks:take(STRANGER)
		own(h, STRANGER, STRANGER, { [DJ] = Lock.ReadOnly, [GUEST] = Lock.ReadOnly })
		local before = h.attrs[Attr.Shared.Crossfader]
		local accepted, hyped = #h.accepted, #h.hypes
		for _, who in { DJ, GUEST } do
			for _, deck in Deck.Ids do
				advance(h, 1)
				local verbs: { string } = { Verb.Pause, Verb.Cue, Verb.Sync, Verb.NudgeUp }
				for _, verb in verbs do
					press(h, who, verb, deck)
				end
				loopPress(h, who, deck, LOOP_SHORT)
				load(h, who, deck, "t2")
				send(h, who, { [Field.Verb] = Verb.HotCueSet, [Field.Deck] = deck, [Field.Pad] = 1 })
				send(h, who, { [Field.Verb] = Verb.Tempo, [Field.Deck] = deck, [Field.Value] = 0.05 })
				send(h, who, {
					[Field.Verb] = Verb.Channel,
					[Field.Deck] = deck,
					[Field.Control] = Control.Fader,
					[Field.Value] = 0,
				})
			end
			send(h, who, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 1 })
			press(h, who, Verb.Hype, "")
		end
		h.tick()
		expect(
			#h.accepted == accepted,
			"an outgoing request was accepted: " .. table.concat(h.accepted, ",", accepted + 1)
		)
		expect(#h.hypes == hyped, "the outgoing pair raised a HYPE")
		expect(h.attrs[Attr.Shared.Crossfader] == before, "the outgoing pair moved the crossfader")
		expect(attr(h, Deck.A, Attr.Deck.Playing) == true, "the outgoing pair paused the on-air deck")
		expect(attr(h, Deck.B, Attr.Deck.Track) ~= "t2", "the outgoing pair loaded a deck")
		advance(h, 1)
		press(h, STRANGER, Verb.Hype, "")
		expect(#h.hypes == hyped + 1, "the incoming DJ's HYPE was refused, so the test proves nothing")
	end
)

test(
	"a house fill starts where its track's level holds at or above Silence.Audible, so its quiet intro is not a second silence (a second fill ends the turn)",
	function()
		local h = started()
		h.nextTrack.key = "t5"
		press(h, DJ, Verb.Pause, Deck.A)
		tickEvery(h, OFF_PHASE, FIRST_PAUSE_FILL + OFF_PHASE * 2)
		expect(#h.filled == 1, "the silence was not filled")
		local pos = attr(h, Deck.A, Attr.Deck.Pos)
		expect(pos == QUIET_SECONDS, "the fill started at " .. tostring(pos) .. ", not where its level holds")
		expect(#h.warns == 0, "a fill with an audible place to start warned")
		tickEvery(h, OFF_PHASE, MixConfig.Silence.FillSeconds * 3)
		expect(#h.filled == 1, "the fill's own intro was read as silence and filled again")
	end
)

test(
	"a fill whose track never holds over Silence.Audible starts at 0 and warns (the odd start must be heard)",
	function()
		local h = started()
		h.nextTrack.key = "t6"
		press(h, DJ, Verb.Pause, Deck.A)
		tickFor(h, FIRST_PAUSE_FILL + MixConfig.Judge.SampleSeconds * 2)
		expect(#h.filled == 1 and attr(h, Deck.A, Attr.Deck.Pos) == 0, "the fill did not start at 0")
		expect(#h.warns == 1, "expected one warning, got " .. #h.warns)
	end
)

test(
	"the same hold applied again changes nothing: the crossfader's last mover stays (an apply each tick would hand it back)",
	function()
		local h = started()
		own(h, DJ, GUEST)
		advance(h, 1)
		send(h, GUEST, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 1 })
		expect(h.attrs[Attr.Shared.CrossOwner] == GUEST.UserId, "the guest's crossfader move was not recorded")
		own(h, DJ, GUEST)
		expect(h.attrs[Attr.Shared.CrossOwner] == GUEST.UserId, "the same hold reset the crossfader's last mover")
	end
)

-- a deck changing hands lets go of what its old owner held, and their late release is nothing, warned of by nobody: `holder`
-- holds with `hold` on `deck` (read back as `field`), `change` moves the deck on, then `holder` sends `release`
local function letsGo(
	h: Harness,
	holder: P,
	deck: string,
	hold: string,
	release: string,
	field: string,
	change: () -> ()
): string?
	press(h, holder, hold, deck)
	local held = attr(h, deck, field)
	if held ~= true and held ~= 1 then
		return "the hold did not land"
	end
	change()
	local after = attr(h, deck, field)
	if after ~= false and after ~= 0 then
		return "the hold outlived the change of owner"
	end
	local warns, accepted = #h.warns, #h.accepted
	press(h, holder, release, deck)
	if #h.warns ~= warns then
		return "the late release warned: " .. h.warns[#h.warns]
	elseif #h.accepted ~= accepted then
		return "the late release was taken as a request"
	end
	return nil
end

test(
	"a nudge held as the incoming DJ takes over ends with the take, and the outgoing DJ's late release is nothing (no warning)",
	function()
		local h = started()
		own(h, DJ, DJ)
		local why = letsGo(h, DJ, Deck.A, Verb.NudgeUp, Verb.NudgeRelease, Attr.Deck.Nudge, function()
			h.decks:take(GUEST)
			own(h, GUEST, GUEST, { [DJ] = Lock.ReadOnly })
		end)
		expect(why == nil, tostring(why))
	end
)

test(
	"a nudge held as the turn ends to the house ends with the fade, and the late release is nothing (no warning)",
	function()
		local h = started()
		own(h, DJ, DJ)
		local why = letsGo(h, DJ, Deck.A, Verb.NudgeUp, Verb.NudgeRelease, Attr.Deck.Nudge, function()
			h.decks:fadeToHouse()
		end)
		expect(why == nil, tostring(why))
	end
)

test(
	"a back to back guest's CUE preview ends as their deck goes back to the host, and their late release is nothing (no warning)",
	function()
		local h = started()
		own(h, DJ, GUEST)
		load(h, GUEST, Deck.B, "t2")
		advance(h, 1.1)
		local why = letsGo(h, GUEST, Deck.B, Verb.CueHold, Verb.CueRelease, Attr.Deck.Preview, function()
			own(h, DJ, DJ)
		end)
		expect(why == nil, tostring(why))
	end
)

test(
	"an outgoing DJ's hold during the handover stays theirs while they own the deck (Idle locks no release)",
	function()
		local h = started()
		own(h, DJ, DJ)
		press(h, DJ, Verb.NudgeUp, Deck.A)
		own(h, DJ, DJ, { [DJ] = Lock.Idle })
		expect(attr(h, Deck.A, Attr.Deck.Nudge) == 1, "the handover let go of a hold its owner still has")
		press(h, DJ, Verb.NudgeRelease, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Nudge) == 0, "the owner's release was refused")
	end
)

-- the jog top's scrub through the server (brief 61 items 205 and 206): the DJ's deck A plays track t1
local function scrubTo(h: Harness, player: P, deck: string, seconds: number)
	send(h, player, { [Field.Verb] = Verb.Scrub, [Field.Deck] = deck, [Field.Value] = seconds })
end
local function heldDeck(): Harness
	local h = started()
	load(h, DJ, Deck.A, "t1")
	press(h, DJ, Verb.Play, Deck.A)
	advance(h, 3)
	press(h, DJ, Verb.ScrubHold, Deck.A)
	return h
end

test(
	"a held jog pauses the deck where it is, the scrub moves it inside the track and the release plays on from there (a hold that kept playing would fight the hand)",
	function()
		local h = heldDeck()
		expect(
			attr(h, Deck.A, Attr.Deck.Held) == true and attr(h, Deck.A, Attr.Deck.Playing) == false,
			"the hold did not pause"
		)
		expect(attr(h, Deck.A, Attr.Deck.Resume) == true, "a playing deck did not mark its resume")
		local held = attr(h, Deck.A, Attr.Deck.Pos) :: number
		advance(h, 1)
		tickFor(h, 1)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == held, "a held deck moved on its own")
		advance(h, 1)
		scrubTo(h, DJ, Deck.A, held + 5)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == held + 5, "the scrub did not move the deck to the target")
		scrubTo(h, DJ, Deck.A, -50)
		advance(h, 1)
		scrubTo(h, DJ, Deck.A, TRACKS.t1.duration * 3)
		expect(
			attr(h, Deck.A, Attr.Deck.Pos) == TRACKS.t1.duration,
			"a scrub past the end was not held inside the track"
		)
		advance(h, 1)
		scrubTo(h, DJ, Deck.A, 20)
		press(h, DJ, Verb.ScrubRelease, Deck.A)
		expect(
			attr(h, Deck.A, Attr.Deck.Held) == false and attr(h, Deck.A, Attr.Deck.Playing) == true,
			"the release did not play on"
		)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == 20, "the release did not resume from the scrubbed position")
	end
)

test(
	"a scrub needs the owner and a hold, and a deck paused before the hold stays paused at the release (a stranger or an unheld scrub would move a deck nobody grabbed)",
	function()
		local h = started()
		load(h, DJ, Deck.A, "t1")
		press(h, DJ, Verb.Pause, Deck.A)
		local pos = attr(h, Deck.A, Attr.Deck.Pos)
		scrubTo(h, DJ, Deck.A, 30)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == pos, "a scrub with no hold moved the deck")
		press(h, STRANGER, Verb.ScrubHold, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Held) == false, "a stranger held the jog")
		press(h, DJ, Verb.ScrubHold, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Resume) == false, "a paused deck marked a resume")
		scrubTo(h, STRANGER, Deck.A, 30)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == pos, "a stranger scrubbed the deck")
		press(h, DJ, Verb.Play, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "PLAY started a held deck")
		press(h, DJ, Verb.ScrubRelease, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Playing) == false, "the release played a deck that was paused")
	end
)

test(
	"a fast backward scrub step counts a backspin, a slow one a chop and a forward one nothing, and every client reads the counter (the listeners' one-shots come from it)",
	function()
		local h = heldDeck()
		local pos = attr(h, Deck.A, Attr.Deck.Pos) :: number
		local serial = attr(h, Deck.A, Attr.Deck.ScrubSerial) :: number
		local dt = 1.1 / MixConfig.Rate.ControlPerSecond -- a step a little over the control gap, so each applies at once
		advance(h, dt)
		scrubTo(h, DJ, Deck.A, pos + 1)
		expect(attr(h, Deck.A, Attr.Deck.ScrubSerial) == serial, "a forward step counted an event")
		advance(h, dt)
		scrubTo(h, DJ, Deck.A, pos + 1 - MixConfig.Scrub.BackspinSpeed * dt * 1.01)
		expect(attr(h, Deck.A, Attr.Deck.ScrubSerial) == serial + 1, "a fast backward step did not count")
		expect(
			attr(h, Deck.A, Attr.Deck.ScrubKind) == MixNames.ScrubKind.Backspin,
			"a fast backward step was not a backspin"
		)
		local at = attr(h, Deck.A, Attr.Deck.Pos) :: number
		advance(h, dt)
		scrubTo(h, DJ, Deck.A, at - MixConfig.Scrub.ChopSpeed * dt * 1.01)
		expect(attr(h, Deck.A, Attr.Deck.ScrubSerial) == serial + 2, "a slow backward step did not count")
		expect(attr(h, Deck.A, Attr.Deck.ScrubKind) == MixNames.ScrubKind.Chop, "a slow backward step was not a chop")
		local slow = attr(h, Deck.A, Attr.Deck.Pos) :: number
		advance(h, dt)
		scrubTo(h, DJ, Deck.A, slow - MixConfig.Scrub.ChopSpeed * dt * 0.5)
		expect(attr(h, Deck.A, Attr.Deck.ScrubSerial) == serial + 2, "a very slow drag counted an event")
	end
)

test(
	"a scrub over the control limit parks and the latest value applies on the next tick, and the hold's release is never counted (a dropped release would leave the deck held)",
	function()
		local h = heldDeck()
		local pos = attr(h, Deck.A, Attr.Deck.Pos) :: number
		scrubTo(h, DJ, Deck.A, pos + 1)
		scrubTo(h, DJ, Deck.A, pos + 2)
		scrubTo(h, DJ, Deck.A, pos + 3)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == pos + 1, "the first scrub did not apply at once")
		tickFor(h, 1 / MixConfig.Rate.ControlPerSecond * 2)
		expect(attr(h, Deck.A, Attr.Deck.Pos) == pos + 3, "the parked scrub was not the latest")
		for _ = 1, MixConfig.Rate.TransportPerSecond do
			press(h, DJ, Verb.Sync, Deck.A)
		end
		press(h, DJ, Verb.ScrubRelease, Deck.A)
		expect(attr(h, Deck.A, Attr.Deck.Held) == false, "the release was dropped by the transport count")
	end
)

test(
	"a deck that changes hands lets go of a held jog and plays on if it was playing (the new owner would otherwise start on a frozen deck)",
	function()
		local h = heldDeck()
		own(h, GUEST, DJ, { [DJ] = Lock.Idle })
		expect(
			attr(h, Deck.A, Attr.Deck.Held) == false and attr(h, Deck.A, Attr.Deck.Playing) == true,
			"the hold outlived its owner"
		)
	end
)

test(
	"CueClear sets the main cue back to the start and HotCueErase empties a pad on a playing deck without recalling it (the cues a DJ sets must be unsettable)",
	function()
		local h = started()
		load(h, DJ, Deck.A, "t1")
		press(h, DJ, Verb.Cue, Deck.A)
		advance(h, 1)
		send(h, DJ, { [Field.Verb] = Verb.HotCueSet, [Field.Deck] = Deck.A, [Field.Pad] = 1 })
		advance(h, 1)
		press(h, DJ, Verb.Play, Deck.A)
		advance(h, 2)
		expect(h.attrs[Attr.hotCue(Deck.A, 1)] ~= MixNames.Encoding.NoHotCue, "the pad was never set")
		send(h, DJ, { [Field.Verb] = Verb.CueClear, [Field.Deck] = Deck.A })
		expect(attr(h, Deck.A, Attr.Deck.Cue) == 0, "the main cue was not cleared")
		local pos = attr(h, Deck.A, Attr.Deck.Pos)
		send(h, DJ, { [Field.Verb] = Verb.HotCueErase, [Field.Deck] = Deck.A, [Field.Pad] = 1 })
		expect(h.attrs[Attr.hotCue(Deck.A, 1)] == MixNames.Encoding.NoHotCue, "the pad was not erased")
		expect(
			attr(h, Deck.A, Attr.Deck.Pos) == pos and attr(h, Deck.A, Attr.Deck.Playing) == true,
			"the erase moved or stopped the deck"
		)
		send(h, STRANGER, { [Field.Verb] = Verb.CueClear, [Field.Deck] = Deck.B })
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
