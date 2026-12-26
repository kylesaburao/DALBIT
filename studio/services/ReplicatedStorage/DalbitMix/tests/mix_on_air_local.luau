--!strict
-- Offline test of a rig's on-air view on one client (DalbitMix/MixOnAirLocal.luau, brief 61 item 193.5, "Instant for the DJ"),
-- driven by a fake engine (MixOnAirLocal.Engine: the merged state, the presses pending, the venue's analyses). The DJ's own
-- press moves the predicted show deck with no published change, by the server's own rule (a second MixShowDeckFeed seeded
-- alike, sampled at the same times, as the server's); the lit deck lost switches on the press itself; the hand-back at pending
-- 0 keeps an agreeing pick and lets the published one land at its ShowAt; a client with nothing pending never predicts; a LOAD
-- pressed here is prepared at once and once. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_on_air_local.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixJudge = require("../MixJudge")
local MixNames = require("../MixNames")
local MixOnAirLocal = require("../MixOnAirLocal")
local MixShowDeck = require("../MixShowDeck")
local MixShowDeckFeed = require("../MixShowDeckFeed")
local MixState = require("../MixState")

local Deck = MixNames.Deck
local A, B = Deck.A, Deck.B

local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local DT = MixConfig.Judge.SampleSeconds
local SPACING = 0.5 -- seconds a beat of the synthetic track
local BAR_SECONDS = MixConfig.Takeback.BeatsPerBar * SPACING
local HOLD_SECONDS = MixShowDeck.Config.HoldBeats * SPACING
local BEATS = 400
local LEVEL = 0.8 -- every curve's value: loud enough to be heard (above MixConfig.Silence.Audible)
local KNOB, KILL = MixConfig.Defaults.Knob, 0
local QUIET_FADER = 0.5 -- deck B's fader at the start: heard, under deck A
local LOW_FADER = 0.3 -- deck A's fader after the fader move: still heard, under deck B
local CROSS_TO_B = 0.8 -- the crossfader after the crossfader move: deck A still heard, under deck B
local KEY_A, KEY_B, KEY_C = "SyntheticA", "SyntheticB", "SyntheticC"
local CONTAINER = "MixTestAudio"
local T0 = 10.125 -- the press, between beats (a binary fraction, so the judge's interval adds exactly)

local function flat(value: number): MixBeat.Curve
	return { hop = 1, start = 0, values = { value, value } }
end
local TRACK: MixBeat.Track = (function()
	local beats = {}
	for i = 1, BEATS do
		beats[i] = (i - 1) * SPACING
	end
	return MixBeat.track(
		{ beats = beats, firstBeat = 0, phrases = { 0 } },
		flat(LEVEL),
		flat(LEVEL),
		flat(LEVEL),
		flat(LEVEL)
	)
end)()
local INFO: MixJudge.TrackInfo = { analysis = TRACK, duration = BEATS * SPACING }
local function analysed(key: string): MixBeat.Track?
	return if key == KEY_A or key == KEY_B or key == KEY_C then TRACK else nil
end

type Fake = { mix: MixState.MixState?, pending: number }
local function fakeEngine(): (Fake, MixOnAirLocal.Engine)
	local fake: Fake = { mix = nil, pending = 0 }
	local engine: MixOnAirLocal.Engine = {
		state = function(container: string): MixState.MixState?
			return if container == CONTAINER then fake.mix else nil
		end,
		pending = function(container: string): number
			return if container == CONTAINER then fake.pending else 0
		end,
		trackOf = function(_container: string, key: string): MixJudge.TrackInfo?
			return if analysed(key) ~= nil then INFO else nil
		end,
	}
	return fake, engine
end

-- both decks playing from server time 0, deck A leading deck B on the bass (B's fader lower)
local function base(): MixState.MixState
	local mix = MixState.empty()
	local a, b = mix.decks[A], mix.decks[B]
	a.track, a.playing, a.anchor = KEY_A, true, 0
	b.track, b.playing, b.anchor = KEY_B, true, 0
	mix.channels[A].low, mix.channels[B].low = KNOB, KNOB
	mix.channels[B].fader = QUIET_FADER
	return mix
end

local function published(showDeck: unknown, showAt: unknown, mix: MixState.MixState?): MixOnAirLocal.Published
	local tracks: { [string]: unknown } = {}
	if mix ~= nil then
		for _, id in Deck.Ids do
			tracks[id] = mix.decks[id].track
		end
	end
	return { showDeck = showDeck, showAt = showAt, tracks = tracks }
end

-- the DJ presses at T0 (the merged state is `pressed`, one press pending) over a published Showing A; the local view is read
-- on the judge's interval while the server's feed, seeded alike, is sampled at the same times. Returns the view, the fake and
-- the time the predicted switch was set (nil: none within the bars given)
local function predict(pressed: MixState.MixState, bars: number): (MixOnAirLocal.Local, Fake, number?)
	local fake, engine = fakeEngine()
	local view = MixOnAirLocal.new(engine, CONTAINER)
	local server = MixShowDeckFeed.new()
	MixShowDeckFeed.seed(server, A, 0, T0)
	fake.mix, fake.pending = pressed, 1
	MixOnAirLocal.update(view, published(A, 0, base()), T0, nil)
	expect(MixOnAirLocal.predicting(view), "predicting once a press is pending")
	local serverDeck: unknown, serverAt: unknown = A, 0
	local setAt: number? = nil
	for i = 0, math.floor(bars * BAR_SECONDS / DT) do
		local t = T0 + i * DT
		local lit = MixOnAirLocal.lit(view, A, 0, t) -- the published pair never changes: no server reply
		local change = MixShowDeckFeed.sample(server, pressed, t, analysed)
		if change ~= nil then
			serverDeck, serverAt = change.showDeck, change.showAt
			if setAt == nil then
				setAt = t
			end
		end
		expect(view.showDeck == serverDeck and view.showAt == serverAt, "the prediction is the server's rule at " .. t)
		expect(lit == MixShowDeck.litAt(serverDeck, serverAt, t), "the lit deck is the predicted switch's at " .. t)
	end
	return view, fake, setAt
end

local function expectSwitchToB(view: MixOnAirLocal.Local, setAt: number?, what: string)
	assert(setAt ~= nil, what .. ": a switch is set with no published change")
	expect(setAt >= T0 + HOLD_SECONDS, what .. ": held for the incoming deck's beats first")
	expect(setAt < T0 + HOLD_SECONDS + 2 * DT, what .. ": set once the hold is over")
	local at = view.showAt :: number
	expect(view.showDeck == B, what .. ": deck B is predicted")
	expect(at >= setAt and at <= setAt + BAR_SECONDS, what .. ": landing on B's next downbeat")
	expect(MixOnAirLocal.lit(view, A, 0, at - DT / 2) == A, what .. ": A lit until then")
	expect(MixOnAirLocal.lit(view, A, 0, at) == B, what .. ": B lit from it")
end

test(
	"a bass swap predicts B by the server's rule with no reply (catches lights waiting on the server's tick)",
	function()
		local pressed = base()
		pressed.channels[A].low, pressed.channels[B].fader = KILL, 1
		local view, _, setAt = predict(pressed, 2)
		expectSwitchToB(view, setAt, "bass swap")
	end
)

test("a fader move predicts B with no reply (catches the fader's lights waiting on the server)", function()
	local pressed = base()
	pressed.channels[A].fader = LOW_FADER
	local view, _, setAt = predict(pressed, 2)
	expectSwitchToB(view, setAt, "fader")
end)

test("a crossfader move predicts B with no reply (catches the crossfader's lights waiting on the server)", function()
	local pressed = base()
	pressed.crossfader = CROSS_TO_B
	local view, _, setAt = predict(pressed, 2)
	expectSwitchToB(view, setAt, "crossfader")
end)

test("the lit deck lost here switches on the press itself (catches a lost deck kept lit until a tick)", function()
	local fake, engine = fakeEngine()
	local view = MixOnAirLocal.new(engine, CONTAINER)
	local pressed = base()
	pressed.decks[A].playing = false
	fake.mix, fake.pending = pressed, 1
	MixOnAirLocal.update(view, published(A, 0, base()), T0, nil)
	expect(view.showDeck == B and view.showAt == T0, "B at once, at the press")
	expect(MixOnAirLocal.lit(view, A, 0, T0) == B, "B lit at the press, the published pair unchanged")
end)

test("a seed agrees with the published switch until the mix moves (catches a local feed starting Dark)", function()
	local fake, engine = fakeEngine()
	local view = MixOnAirLocal.new(engine, CONTAINER)
	local landsAt = T0 + 1
	-- a pending switch to A published, the mix unchanged from the server's: the local view keeps it as published
	fake.mix, fake.pending = base(), 1
	MixOnAirLocal.update(view, published(A, landsAt, base()), T0, nil)
	expect(view.showDeck == A and view.showAt == landsAt, "the published switch kept")
	for _, t in { T0, landsAt - DT, landsAt, landsAt + BAR_SECONDS } do
		expect(
			MixOnAirLocal.lit(view, A, landsAt, t) == MixShowDeck.litAt(A, landsAt, t),
			"lit as the published pair at " .. t
		)
	end
	local showing = MixOnAirLocal.new(engine, CONTAINER)
	MixOnAirLocal.update(showing, published(A, 0, base()), T0, nil)
	expect(showing.showDeck == A and showing.showAt == 0, "a published Showing A kept")
	expect(MixOnAirLocal.lit(showing, A, 0, T0 + DT) == A, "A lit")
end)

test("the hand-back keeps an agreeing pick (catches the lights swapping B, A, B at the echo)", function()
	local pressed = base()
	pressed.channels[A].low, pressed.channels[B].fader = KILL, 1
	local view, fake, _ = predict(pressed, 2)
	local localAt = view.showAt :: number
	-- the server's hold crossed a bar line later: the same deck, a bar later
	local serverAt = localAt + BAR_SECONDS
	local now = localAt + DT
	expect(MixOnAirLocal.lit(view, A, 0, now) == B, "B lit here before the echo")
	fake.pending = 0
	MixOnAirLocal.update(view, published(B, serverAt, pressed), now, nil)
	expect(not MixOnAirLocal.predicting(view), "the feed goes at pending 0")
	expect(MixOnAirLocal.lit(view, B, serverAt, now) == B, "B still lit after the echo")
	expect(MixOnAirLocal.lit(view, B, serverAt, serverAt) == B, "and when the server's switch lands")
	-- the published pair moves on: it rules
	local later = serverAt + BAR_SECONDS
	expect(MixOnAirLocal.lit(view, A, later, serverAt + DT) == B, "a new published switch: B until it lands")
	expect(MixOnAirLocal.lit(view, A, later, later) == A, "then the published A")
end)

test(
	"the hand-back on an agreeing pick the server landed first takes its time (catches the DJ behind the listeners)",
	function()
		local pressed = base()
		pressed.channels[A].low, pressed.channels[B].fader = KILL, 1
		local view, fake, _ = predict(pressed, 2)
		local localAt = view.showAt :: number
		-- the server's hold ended a beat sooner: the same deck, a beat earlier
		local serverAt = localAt - SPACING
		local now = serverAt + DT / 2
		expect(MixOnAirLocal.lit(view, A, 0, now) == A, "A still lit here before the echo, the local switch to come")
		fake.pending = 0
		MixOnAirLocal.update(view, published(B, serverAt, pressed), now, nil)
		expect(MixOnAirLocal.lit(view, B, serverAt, now) == B, "B lit at once, as the listeners already are")
		expect(MixOnAirLocal.lit(view, B, serverAt, serverAt - DT) == A, "A before the server's switch")
		expect(MixOnAirLocal.lit(view, B, serverAt, localAt) == B, "B at the local switch too")
	end
)

test("the hand-back on a disagreement lands the server's pick at its ShowAt (catches the DJ's pick kept)", function()
	local fake, engine = fakeEngine()
	local view = MixOnAirLocal.new(engine, CONTAINER)
	local pressed = base()
	pressed.decks[A].playing = false
	fake.mix, fake.pending = pressed, 1
	MixOnAirLocal.update(view, published(A, 0, base()), T0, nil)
	expect(MixOnAirLocal.lit(view, A, 0, T0) == B, "B lit here")
	local serverAt = T0 + 2
	local now = T0 + DT
	fake.pending = 0
	MixOnAirLocal.update(view, published(A, serverAt, base()), now, nil)
	for _, t in { now, serverAt - DT, serverAt, serverAt + DT } do
		expect(
			MixOnAirLocal.lit(view, A, serverAt, t) == MixShowDeck.litAt(A, serverAt, t),
			"the published pair at " .. t
		)
	end
	expect(MixOnAirLocal.lit(view, A, serverAt, serverAt) == A, "the server's A lands at its ShowAt")
end)

test("a client with nothing pending never predicts (catches a listener's lights leaving the server's)", function()
	local fake, engine = fakeEngine()
	local listener = MixOnAirLocal.new(engine, CONTAINER)
	local none = MixOnAirLocal.new(nil, CONTAINER)
	local pressed = base()
	pressed.decks[A].playing = false
	fake.mix, fake.pending = pressed, 0
	for _, view in { listener, none } do
		MixOnAirLocal.update(view, published(A, 0, base()), T0, nil)
		expect(not MixOnAirLocal.predicting(view), "no feed")
		for i = 0, 8 do
			local t = T0 + i * DT
			expect(MixOnAirLocal.lit(view, A, 0, t) == A, "the published A at " .. t)
		end
		expect(MixOnAirLocal.lit(view, B, T0 + 1, T0) == A, "a published switch lands at its own ShowAt")
		expect(MixOnAirLocal.lit(view, nil, nil, T0) == nil, "nothing published, nothing lit")
	end
end)

test("the published Track hands each new key to prepare once (catches a listener's prepare changed)", function()
	local fake, engine = fakeEngine()
	local view = MixOnAirLocal.new(engine, CONTAINER)
	local calls: { string } = {}
	local function prepare(key: string): boolean
		table.insert(calls, key)
		return true
	end
	fake.mix, fake.pending = base(), 0
	MixOnAirLocal.loadPublished(view, A, KEY_A, prepare)
	MixOnAirLocal.loadPublished(view, A, KEY_A, prepare)
	MixOnAirLocal.loadPublished(view, B, MixNames.Encoding.NoTrack, prepare)
	MixOnAirLocal.update(view, published(A, 0, base()), T0, prepare)
	expect(#calls == 1 and calls[1] == KEY_A, "A's key once, an empty deck none, an update with nothing pending none")
	expect(MixOnAirLocal.key(view, A) == KEY_A and MixOnAirLocal.key(view, B) == nil, "the keys")
end)

test("a LOAD pressed here is prepared at once and once (catches the show compiling on the server's Track)", function()
	for _, burstFirst in { true, false } do
		local fake, engine = fakeEngine()
		local view = MixOnAirLocal.new(engine, CONTAINER)
		local count: { [string]: number } = {}
		local function prepare(key: string): boolean
			count[key] = (count[key] or 0) + 1
			return true
		end
		local before = base()
		MixOnAirLocal.loadPublished(view, A, KEY_A, prepare)
		local loaded = base()
		loaded.decks[A].track = KEY_C
		fake.mix, fake.pending = loaded, 1
		MixOnAirLocal.update(view, published(A, 0, before), T0, prepare)
		expect(count[KEY_C] == 1 and MixOnAirLocal.key(view, A) == KEY_C, "prepared at the press")
		if burstFirst then
			-- the server's Track lands while the press is still pending, then the echo
			MixOnAirLocal.loadPublished(view, A, KEY_C, prepare)
		end
		fake.mix, fake.pending = loaded, 0
		MixOnAirLocal.update(view, published(A, 0, loaded), T0 + DT, prepare)
		if not burstFirst then
			-- the echo first, the Track read in the same burst: then its own signal
			MixOnAirLocal.loadPublished(view, A, KEY_C, prepare)
		end
		expect(count[KEY_C] == 1, "still once after the server's Track")
		expect(count[KEY_A] == 1 and MixOnAirLocal.key(view, A) == KEY_C, "the key stays the loaded one")
	end
end)

test(
	"a LOAD the server refuses rolls the key back at the echo (catches the rig reading a track never loaded)",
	function()
		local fake, engine = fakeEngine()
		local view = MixOnAirLocal.new(engine, CONTAINER)
		local count: { [string]: number } = {}
		local function prepare(key: string): boolean
			count[key] = (count[key] or 0) + 1
			return true
		end
		MixOnAirLocal.loadPublished(view, A, KEY_A, prepare)
		local loaded = base()
		loaded.decks[A].track = KEY_C
		fake.mix, fake.pending = loaded, 1
		MixOnAirLocal.update(view, published(A, 0, base()), T0, prepare)
		expect(MixOnAirLocal.key(view, A) == KEY_C, "loaded here")
		fake.mix, fake.pending = base(), 0
		MixOnAirLocal.update(view, published(A, 0, base()), T0 + DT, prepare)
		expect(MixOnAirLocal.key(view, A) == KEY_A, "the published key again")
		expect(count[KEY_C] == 1, "the refused key prepared once")
	end
)

test("a LOAD that only arms LOAD AGAIN prepares nothing (catches a prepare on the press verb)", function()
	local fake, engine = fakeEngine()
	local view = MixOnAirLocal.new(engine, CONTAINER)
	local calls = 0
	local function prepare(_key: string): boolean
		calls += 1
		return true
	end
	MixOnAirLocal.loadPublished(view, A, KEY_A, prepare)
	MixOnAirLocal.loadPublished(view, B, KEY_B, prepare)
	fake.mix, fake.pending = base(), 1 -- the press kept, the merged deck's track unchanged
	MixOnAirLocal.update(view, published(A, 0, base()), T0, prepare)
	expect(calls == 2 and MixOnAirLocal.key(view, A) == KEY_A, "only the published keys' prepares")
end)

test("a reset forgets the session (catches a key or a feed outliving the venue)", function()
	local fake, engine = fakeEngine()
	local view = MixOnAirLocal.new(engine, CONTAINER)
	local pressed = base()
	pressed.decks[A].playing = false
	fake.mix, fake.pending = pressed, 1
	MixOnAirLocal.update(view, published(A, 0, base()), T0, nil)
	MixOnAirLocal.reset(view)
	expect(not MixOnAirLocal.predicting(view), "no feed")
	expect(MixOnAirLocal.key(view, A) == nil and next(MixOnAirLocal.keys(view)) == nil, "no keys")
	expect(MixOnAirLocal.lit(view, A, 0, T0) == A, "the published pair")
end)

test("a background rig follows its own published deck while the control venue predicts", function()
	local fake, engine = fakeEngine()
	fake.mix, fake.pending = base(), 1
	local view = MixOnAirLocal.new(engine, CONTAINER .. "Other")
	MixOnAirLocal.loadPublished(view, B, KEY_C, nil)
	MixOnAirLocal.update(view, published(B, 0, base()), T0, nil)
	expect(not MixOnAirLocal.predicting(view), "other venue predicted")
	expect(
		MixOnAirLocal.lit(view, B, 0, T0) == B and MixOnAirLocal.key(view, B) == KEY_C,
		"background rig lost public state"
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_on_air_local: " .. table.concat(failed, ", "))
end
