--!strict
-- Offline test of the hall mixer server's press echo, per-control limit and show deck sample (DalbitMix/MixDecks.luau and
-- MixDecksRequests, docs/detail-notes/61/dj-latency-audit.md "Local-first contract" sections 1 and 4) over a fake Env: every
-- exit of a request with a Seq publishes the sender's echo (Ack_<userId>, MixNames.Echo) after what it changed, carrying the
-- state's revision Attr.Rev, which rises only with a state change, a parked continuous value sets the echo's parked until the
-- drain applies it, two controls moved at once both apply, an accepted press is sampled before the next tick, and a player who
-- leaves has their echo unpublished. Each test names the failure it catches; every number is read from
-- MixConfig. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_decks_echo.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixBeat = require("../../../ReplicatedStorage/DalbitMix/MixBeat")
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixDecks = require("../MixDecks")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../../ReplicatedStorage/DalbitMix/MixState")

local Attr, Control, Deck, Encoding, Field, Lock, Verb =
	MixNames.Attr, MixNames.Control, MixNames.Deck, MixNames.Encoding, MixNames.Field, MixNames.Lock, MixNames.Verb

type P = { UserId: number }
type Changed = { [string]: MixState.AttrValue }
type Rig = {
	decks: MixDecks.Decks<P>?, -- set once the rig's decks are made
	clock: { now: number },
	attrs: Changed,
	published: { Changed }, -- every publish call, in order
	unpublished: { string },
	handler: (P, unknown) -> (),
	tick: () -> (),
	calls: { string }, -- "sampled" and "request", in the order the server made them
	samples: { MixState.MixState },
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
local SAMPLED, REQUEST = "sampled", "request"
local TRACK = "t1"
local PAST = 0.001 -- a step past a limiter gap, so the float sum of the clock lands after it
local BEATS, SPACING, LEVEL = 600, 0.5, 0.8

local function track(): MixDecks.TrackInfo
	local beats: { number } = {}
	for i = 1, BEATS do
		beats[i] = (i - 1) * SPACING
	end
	local function flat(): MixBeat.Curve
		return { hop = 1, start = 0, values = { LEVEL, LEVEL } }
	end
	local grid = { beats = beats, firstBeat = 0, phrases = { 0 } }
	return { analysis = MixBeat.track(grid, flat(), flat(), flat(), flat()), duration = (BEATS - 1) * SPACING }
end
local TRACKS: { [string]: MixDecks.TrackInfo } = { [TRACK] = track() }

-- the decks taken by DJ, who owns both: deck A plays the handed house track, deck B is empty
local function rig(): Rig
	local r: Rig = {
		decks = nil,
		clock = { now = 1000 },
		attrs = {},
		published = {},
		unpublished = {},
		handler = function() end,
		tick = function() end,
		calls = {},
		samples = {},
	}
	local env: MixDecks.Env<P> = {
		now = function()
			return r.clock.now
		end,
		idOf = function(player: P)
			return player.UserId
		end,
		every = function(_seconds: number, fn: () -> ())
			r.tick = fn
			return function()
				r.tick = function() end
			end
		end,
		publish = function(changed)
			table.insert(r.published, table.clone(changed))
			for key, value in changed do
				r.attrs[key] = value
			end
		end,
		unpublish = function(keys)
			for _, key in keys do
				table.insert(r.unpublished, key)
				r.attrs[key] = nil
			end
		end,
		connect = function(handler)
			r.handler = handler
			return function() end
		end,
		tell = function() end,
		track = function(key: string)
			return TRACKS[key]
		end,
		nextTrack = function()
			return TRACK
		end,
		playlists = {
			hand = function(at: number): (MixDecks.Handed?, boolean)
				return { key = TRACK, start = at }, true
			end,
			release = function() end,
		},
		claimHall = function()
			return function() end
		end,
		hype = function()
			return true
		end,
		warn = function() end,
		close = function() end,
	}
	local decks = MixDecks.new({
		env = env,
		onRated = function() end,
		onLouder = function() end,
		onFilled = function() end,
		onRequest = function()
			table.insert(r.calls, REQUEST)
		end,
		step = function()
			return nil
		end,
		sampled = function(mix: MixState.MixState)
			table.insert(r.calls, SAMPLED)
			table.insert(r.samples, mix)
		end,
	})
	r.decks = decks
	decks:take(DJ)
	r.clock.now += MixConfig.Takeback.HandLeadSeconds
	return r
end
local function decksOf(r: Rig): MixDecks.Decks<P>
	local decks = r.decks
	assert(decks ~= nil, "the rig has no decks")
	return decks
end

local function hold(r: Rig, locked: { [P]: MixNames.LockName }?, capped: boolean?)
	decksOf(r):apply({
		owners = { [Deck.A] = DJ, [Deck.B] = DJ },
		locked = if locked ~= nil then locked else {},
		capLocked = if capped == true then { [DJ] = true } else {},
	})
end
local function send(r: Rig, player: P, request: { [string]: unknown })
	if request[Field.At] == nil then
		request[Field.At] = r.clock.now
	end
	r.handler(player, request)
end
local function press(r: Rig, player: P, verb: string, deck: string, seq: number?)
	send(r, player, { [Field.Verb] = verb, [Field.Deck] = deck, [Field.Seq] = seq })
end
local function crossfader(r: Rig, value: number, seq: number?)
	send(r, DJ, { [Field.Verb] = Verb.Crossfader, [Field.Value] = value, [Field.Seq] = seq })
end
local function channel(r: Rig, control: string, value: number, seq: number?)
	local request: { [string]: unknown } =
		{ [Field.Verb] = Verb.Channel, [Field.Deck] = Deck.A, [Field.Control] = control, [Field.Value] = value }
	request[Field.Seq] = seq
	send(r, DJ, request)
end
local function last(r: Rig): Changed
	return r.published[#r.published]
end
local function playing(r: Rig): MixState.AttrValue?
	return r.attrs[Attr.key(Deck.A, Attr.Deck.Playing)]
end
-- the publish call made since `count` calls holds only the sender's echo, at the revision already published
local function echoOnly(r: Rig, count: number, userId: number): boolean
	if #r.published ~= count + 1 then
		return false
	end
	for key in last(r) do
		if key ~= Attr.ack(userId) then
			return false
		end
	end
	local echo = MixNames.Echo.decode(r.attrs[Attr.ack(userId)])
	return echo ~= nil and echo.rev == r.attrs[Attr.Rev]
end
-- a player's published echo (nil: none)
local function echoOf(r: Rig, userId: number): MixNames.Echo?
	return MixNames.Echo.decode(r.attrs[Attr.ack(userId)])
end
local function seqOf(r: Rig, userId: number): number?
	local echo = echoOf(r, userId)
	return if echo ~= nil then echo.seq else nil
end
local function parkedOf(r: Rig): number?
	local echo = echoOf(r, DJ.UserId)
	return if echo ~= nil then echo.parked else nil
end

test(
	"an accepted press publishes its state, then the raised Rev and the sender's echo at it (an echo ahead of its state would roll the DJ's press back)",
	function()
		local r = rig()
		hold(r)
		local count, rev = #r.published, r.attrs[Attr.Rev] :: number
		press(r, DJ, Verb.Pause, Deck.A, 1)
		expect(#r.published == count + 2, "the press was not two publish calls, the state then the echo")
		local state, echo = r.published[count + 1], last(r)
		expect(state[Attr.key(Deck.A, Attr.Deck.Playing)] == false, "the pause was not in the first call")
		expect(state[Attr.Rev] == nil and state[Attr.ack(DJ.UserId)] == nil, "Rev or the echo went with the state")
		expect(echo[Attr.Rev] == rev + 1, "Rev did not rise with the state it covers")
		local read = MixNames.Echo.decode(echo[Attr.ack(DJ.UserId)])
		expect(
			read ~= nil and read.seq == 1 and read.rev == rev + 1,
			"the echo does not name the press at its state's Rev"
		)
		expect(read ~= nil and read.parked == Encoding.NoSeq, "parked was not NoSeq with nothing parked")
		press(r, DJ, Verb.Play, Deck.A, 2)
		expect(seqOf(r, DJ.UserId) == 2 and playing(r) == true, "the next press's echo did not follow it")
	end
)

test(
	"each refusal in run publishes the sender's echo alone, at the Rev already published (a refused press the client applied would never roll back)",
	function()
		local r = rig()
		decksOf(r):apply({ owners = { [Deck.A] = DJ, [Deck.B] = GUEST }, locked = {}, capLocked = {} })
		local count = #r.published
		press(r, DJ, Verb.NudgeRelease, Deck.B, 4)
		expect(echoOnly(r, count, DJ.UserId), "a release of the other owner's deck was not echoed alone")
		count = #r.published
		press(r, DJ, Verb.Play, Deck.B, 5)
		expect(echoOnly(r, count, DJ.UserId), "a press on the other owner's deck was not echoed alone")
		hold(r)
		count = #r.published
		press(r, DJ, Verb.Play, Deck.B, 6)
		expect(echoOnly(r, count, DJ.UserId), "a press on an empty deck was not echoed alone")
		expect(seqOf(r, DJ.UserId) == 6, "the empty deck's Ack is not its seq")
		hold(r, { [DJ] = Lock.ReadOnly })
		count = #r.published
		press(r, DJ, Verb.Pause, Deck.A, 7)
		expect(echoOnly(r, count, DJ.UserId) and playing(r) == true, "a read-only press was not echoed alone")
		hold(r, nil, true)
		count = #r.published
		press(r, DJ, Verb.Pause, Deck.A, 8)
		expect(echoOnly(r, count, DJ.UserId) and playing(r) == true, "a capped press was not echoed alone")
	end
)

test(
	"a player who owns neither deck writes no attribute, whatever they send (a stranger could drive replicated writes)",
	function()
		local r = rig()
		hold(r)
		local count = #r.published
		press(r, STRANGER, Verb.NudgeRelease, Deck.A, 1)
		press(r, STRANGER, Verb.Pause, Deck.A, 2)
		send(r, STRANGER, { [Field.Verb] = Verb.Crossfader, [Field.Value] = 0.4, [Field.Seq] = 4 })
		send(r, STRANGER, { [Field.Verb] = Verb.Play, [Field.Deck] = "C", [Field.Seq] = 5 })
		send(r, STRANGER, { [Field.Verb] = Verb.Hype, [Field.Seq] = 6 })
		expect(#r.published == count, "a stranger's request wrote an attribute")
		expect(
			r.attrs[Attr.ack(STRANGER.UserId)] == nil and playing(r) == true,
			"a stranger was echoed or moved a deck"
		)
	end
)

test("a press on a deck locked for the next DJ is echoed alone (the outgoing DJ's press would stay applied)", function()
	local r = rig()
	hold(r)
	send(r, DJ, { [Field.Verb] = Verb.Load, [Field.Deck] = Deck.B, [Field.Track] = TRACK, [Field.Seq] = 1 })
	r.tick()
	hold(r, { [DJ] = Lock.Idle })
	r.tick()
	expect(r.attrs[Attr.key(Deck.B, Attr.Flag.NextDj)] == true, "deck B was not locked for the next DJ")
	local count = #r.published
	press(r, DJ, Verb.Play, Deck.B, 2)
	expect(echoOnly(r, count, DJ.UserId), "the locked deck's press was not echoed alone")
	expect(seqOf(r, DJ.UserId) == 2, "the locked deck's Ack is not its seq")
end)

test(
	"a press over the transport limit is echoed though it is dropped (the client's ninth press would stay applied)",
	function()
		local r = rig()
		hold(r)
		local seq = 0
		for _ = 1, MixConfig.Rate.TransportPerSecond do
			seq += 1
			press(r, DJ, if playing(r) == true then Verb.Pause else Verb.Play, Deck.A, seq)
		end
		local before, count = playing(r), #r.published
		press(r, DJ, if before == true then Verb.Pause else Verb.Play, Deck.A, seq + 1)
		expect(echoOnly(r, count, DJ.UserId), "the dropped press was not echoed alone")
		expect(seqOf(r, DJ.UserId) == seq + 1 and playing(r) == before, "the dropped press changed the deck")
	end
)

test(
	"a request its shape refuses is echoed when its Seq reads, and not when it doesn't (the client's press must roll back)",
	function()
		local r = rig()
		hold(r)
		local count = #r.published
		send(r, DJ, { [Field.Verb] = Verb.Play, [Field.Deck] = "C", [Field.Seq] = 5 })
		expect(echoOnly(r, count, DJ.UserId), "a parse refusal was not echoed alone")
		expect(seqOf(r, DJ.UserId) == 5, "the parse refusal's Ack is not its seq")
		count = #r.published
		send(r, DJ, { [Field.Verb] = Verb.Play, [Field.Deck] = "C", [Field.Seq] = 0 })
		expect(#r.published == count, "a request with no readable Seq was echoed")
	end
)

test("a request with no Seq still applies and echoes nothing (a client that numbers nothing keeps working)", function()
	local r = rig()
	hold(r)
	press(r, DJ, Verb.Pause, Deck.A, nil)
	expect(playing(r) == false, "a press with no seq was not applied")
	expect(r.attrs[Attr.ack(DJ.UserId)] == nil, "a press with no seq was echoed")
	local count = #r.published
	press(r, DJ, Verb.Play, Deck.B, nil)
	expect(#r.published == count, "a refused press with no seq published something")
end)

test(
	"a parked value sets the echo's parked to its seq, a newer value of its control replaces it, and the drain clears it without moving its seq (the client would drop a value still waiting)",
	function()
		local r = rig()
		hold(r)
		crossfader(r, 0.2, 1)
		crossfader(r, 0.9, 2)
		expect(r.attrs[Attr.Shared.Crossfader] == 0.2, "the second value inside the gap was applied")
		expect(seqOf(r, DJ.UserId) == 2 and parkedOf(r) == 2, "the parked value's echo")
		crossfader(r, 0.5, 3)
		expect(parkedOf(r) == 3, "a newer value of the control did not replace the parked seq")
		r.clock.now += 1 / MixConfig.Rate.ControlPerSecond + PAST
		r.tick()
		expect(r.attrs[Attr.Shared.Crossfader] == 0.5, "the drain did not apply the latest value")
		expect(parkedOf(r) == Encoding.NoSeq, "the drain did not clear parked")
		expect(seqOf(r, DJ.UserId) == 3, "the drain moved the echo's seq")
	end
)

test(
	"the echo's parked is the lowest seq among the player's parked controls (a later control's echo would drop an earlier one)",
	function()
		local r = rig()
		hold(r)
		crossfader(r, 0.2, 1)
		channel(r, Control.Low, 0.3, 2)
		crossfader(r, 0.9, 3)
		channel(r, Control.Low, 0.4, 4)
		expect(parkedOf(r) == 3, "parked is not the lowest parked seq")
		crossfader(r, 0.7, 5)
		expect(parkedOf(r) == 4, "parked did not move to the remaining lowest")
	end
)

test(
	"two controls moved at once both apply with no tick (one limit for every control parked the second for the drain)",
	function()
		local r = rig()
		hold(r)
		crossfader(r, 0.3, 1)
		channel(r, Control.Low, 0.25, 2)
		channel(r, Control.Fader, 0.6, 3)
		send(r, DJ, { [Field.Verb] = Verb.Tempo, [Field.Deck] = Deck.A, [Field.Value] = 0.02, [Field.Seq] = 4 })
		expect(r.attrs[Attr.Shared.Crossfader] == 0.3, "the crossfader did not apply")
		expect(r.attrs[Attr.key(Deck.A, Control.Low)] == 0.25, "the second control waited for the drain")
		expect(r.attrs[Attr.key(Deck.A, Control.Fader)] == 0.6, "the third control waited for the drain")
		expect(r.attrs[Attr.key(Deck.A, Attr.Deck.Tempo)] == 0.02, "the tempo waited for the drain")
		expect(parkedOf(r) == Encoding.NoSeq, "a control was parked")
	end
)

test(
	"an accepted press is sampled with its state before the line hears of it and before the next tick (the show deck waited a tick)",
	function()
		local r = rig()
		hold(r)
		table.clear(r.calls)
		press(r, DJ, Verb.Pause, Deck.A, 1)
		expect(r.calls[1] == SAMPLED and r.calls[2] == REQUEST, "the press was not sampled, then sent to the line")
		expect(r.samples[#r.samples].decks[Deck.A].playing == false, "the sample did not hold the press")
		table.clear(r.calls)
		press(r, STRANGER, Verb.Play, Deck.A, 2)
		expect(#r.calls == 0, "a refused press was sampled")
	end
)

test("a player who leaves has their echo unpublished (a stale echo would settle the next holder's presses)", function()
	local r = rig()
	hold(r)
	crossfader(r, 0.2, 1)
	crossfader(r, 0.9, 2)
	decksOf(r):forget(DJ)
	expect(r.attrs[Attr.ack(DJ.UserId)] == nil, "the echo stayed")
	expect(table.find(r.unpublished, Attr.ack(DJ.UserId)) ~= nil, "the echo key was not unpublished")
	expect(r.attrs[Attr.Shared.Crossfader] == 0.2, "forget unpublished the state")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
