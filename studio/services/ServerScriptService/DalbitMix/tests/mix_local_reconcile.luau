--!strict
-- Offline test that the DJ's local layer (ReplicatedStorage's DalbitMix/MixLocal.luau) predicts exactly what the hall mixer
-- server publishes (DalbitMix/MixDecks.luau and MixDecksRequests over a fake Env): each press or value goes through
-- MixLocal.press or set and stamp, then the stamped request through the server's own request path, and the state the server
-- publishes equals the local merge at the press, for every deck verb, the channel controls and the crossfader. The server's
-- echo (Attr.ack, MixNames.Echo, at the published Attr.Rev) then settles the press and the merge is the published state. A press older than
-- Press.WindowSeconds at the server takes the receipt time instead; its echo hands the deck back to the published state. Every
-- number is read from MixConfig. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_local_reconcile.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../../../ReplicatedStorage/DalbitMix/DeckMath")
local MixBeat = require("../../../ReplicatedStorage/DalbitMix/MixBeat")
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixDecks = require("../MixDecks")
local MixLocal = require("../../../ReplicatedStorage/DalbitMix/MixLocal")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixPanelInputRules = require("../../../ReplicatedStorage/DalbitMix/MixPanelInputRules")
local MixState = require("../../../ReplicatedStorage/DalbitMix/MixState")

local Attr, Control, Deck, Encoding, Verb =
	MixNames.Attr, MixNames.Control, MixNames.Deck, MixNames.Encoding, MixNames.Verb
local Rules = MixPanelInputRules

type P = { UserId: number }
type Rig = {
	clock: { now: number },
	attrs: { [string]: MixState.AttrValue },
	handler: (P, unknown) -> (),
	l: MixLocal.Local,
	ctx: MixLocal.Context,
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

local DJ: P = { UserId = 11 }
local BEATS, LEVEL = 600, 0.8
local STEP = 0.2 -- between presses: under Rate.TransportPerSecond
local EPS = 1e-9

local function track(spacing: number): MixDecks.TrackInfo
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
local TRACKS: { [string]: MixDecks.TrackInfo } = { t1 = track(0.5), t2 = track(60 / 126), t3 = track(0.5) }

-- the decks taken by DJ, who owns both: deck A plays the handed house track t1 from Takeback.HandLeadSeconds ahead, deck B is
-- empty; the clock is past that lead unless inLead
local function rig(inLead: boolean?): Rig
	local r: Rig = {
		clock = { now = 1000 },
		attrs = {},
		handler = function() end,
		l = MixLocal.new(),
		ctx = {
			userId = DJ.UserId,
			trackOf = function(key: string)
				return TRACKS[key]
			end,
			nextDj = {},
			capEndsAt = nil,
			hype = true,
		},
	}
	local env: MixDecks.Env<P> = {
		now = function()
			return r.clock.now
		end,
		idOf = function(player: P)
			return player.UserId
		end,
		every = function(_seconds: number, _fn: () -> ())
			return function() end
		end,
		publish = function(changed)
			for key, value in changed do
				r.attrs[key] = value
			end
		end,
		unpublish = function(keys)
			for _, key in keys do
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
			return "t3"
		end,
		playlists = {
			hand = function(at: number): (MixDecks.Handed?, boolean)
				return { key = "t1", start = at }, true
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
		onRequest = function() end,
		step = function()
			return nil
		end,
	})
	decks:take(DJ)
	decks:apply({ owners = { [Deck.A] = DJ, [Deck.B] = DJ }, locked = {}, capLocked = {} })
	if inLead ~= true then
		r.clock.now += MixConfig.Takeback.HandLeadSeconds + 1
	end
	return r
end

local function publishedOf(r: Rig): MixState.MixState
	local state, why = MixState.decode(r.attrs)
	expect(state ~= nil, "the published state does not decode: " .. tostring(why))
	return state :: MixState.MixState
end
-- the first attribute where two states differ, or nil when they agree
local function differs(a: MixState.MixState, b: MixState.MixState): string?
	local x, y = MixState.encode(a), MixState.encode(b)
	for key, value in x do
		local other = y[key]
		local same = if type(value) == "number" and type(other) == "number"
			then math.abs(value - other) <= EPS
			else value == other
		if not same then
			return key .. ": " .. tostring(value) .. " locally, " .. tostring(other) .. " on the server"
		end
	end
	return nil
end
local function echo(r: Rig): boolean
	local echoed, rev = MixNames.Echo.decode(r.attrs[Attr.ack(DJ.UserId)]), r.attrs[Attr.Rev]
	expect(echoed ~= nil and type(rev) == "number", "the server published no echo or revision")
	return MixLocal.echo(r.l, echoed :: MixNames.Echo, rev :: number)
end

-- the control key of a continuous value's request
local function keyOf(wire: MixLocal.Wire): string
	local deck, control = wire[MixNames.Field.Deck], wire[MixNames.Field.Control]
	return MixNames.controlKey(
		tostring(wire[MixNames.Field.Verb]),
		if deck ~= nil then tostring(deck) else nil,
		if control ~= nil then tostring(control) else nil
	)
end

-- one press (or a value, stamped at once) at the client's now, received `age` later by the server; the server's state must be
-- the local merge at the press, and the echo must settle it to the published state
local function step(r: Rig, wire: MixLocal.Wire, age: number, continuous: boolean?)
	local at = r.clock.now
	local before = publishedOf(r)
	local sent: MixLocal.Wire?
	if continuous == true then
		local why = MixLocal.set(r.l, wire, before, r.ctx, at)
		expect(why == nil, "the value was refused locally: " .. tostring(why))
		sent = MixLocal.stamp(r.l, keyOf(wire))
	else
		local why
		sent, why = MixLocal.press(r.l, wire, before, r.ctx, at)
		expect(sent ~= nil, tostring(wire[MixNames.Field.Verb]) .. " was refused locally: " .. tostring(why))
	end
	local predicted = MixLocal.merge(r.l, before, r.ctx, at)
	r.clock.now += age
	r.handler(DJ, sent)
	local served = publishedOf(r)
	local diff = differs(predicted, served)
	expect(diff == nil, tostring(wire[MixNames.Field.Verb]) .. " differs: " .. tostring(diff))
	expect(echo(r) and MixLocal.pending(r.l) == 0, "the echo left the press kept")
	expect(
		differs(MixLocal.merge(r.l, served, r.ctx, r.clock.now), served) == nil,
		"the settled merge is not published"
	)
	r.clock.now += STEP
end

local function deckOf(r: Rig, id: string): MixState.DeckState
	return MixLocal.merge(r.l, publishedOf(r), r.ctx, r.clock.now).decks[id]
end

local function script(age: number)
	local r = rig()
	local function at(): number
		return r.clock.now
	end
	step(r, Rules.load(Deck.B, "t2", at()), age)
	step(r, Rules.press(Verb.Play, Deck.B, at()), age)
	step(r, Rules.press(Verb.Sync, Deck.B, at()), age)
	step(r, Rules.tempo(Deck.B, DeckMath.stepTempo(deckOf(r, Deck.B).tempo, 1, MixConfig.Tempo.TouchStep), at()), age)
	step(r, Rules.tempo(Deck.A, MixConfig.Tempo.Range / 4, at()), age, true)
	local nudges: { string } = { Verb.NudgeUp, Verb.NudgeRelease, Verb.NudgeDown, Verb.NudgeRelease }
	for _, verb in nudges do
		step(r, Rules.press(verb, Deck.A, at()), age)
	end
	local sizes: { number } = { MixConfig.Grid.DefaultSize, MixConfig.Grid.Sizes[#MixConfig.Grid.Sizes - 1] }
	for _, size in sizes do
		step(r, Rules.grid(Verb.Loop, Deck.A, { size = size, quantize = true }, at()), age)
		step(r, Rules.press(Verb.LoopExit, Deck.A, at()), age)
	end
	step(r, Rules.pad(Verb.HotCueSet, Deck.A, 1, at()), age)
	r.clock.now += 1
	step(r, Rules.pad(Verb.HotCueJump, Deck.A, 1, at()), age)
	step(r, Rules.press(Verb.Pause, Deck.B, at()), age)
	step(r, Rules.press(Verb.Cue, Deck.B, at()), age)
	step(r, Rules.press(Verb.CueHold, Deck.B, at()), age)
	step(r, Rules.press(Verb.CueRelease, Deck.B, at()), age)
	step(r, Rules.pad(Verb.HotCueSet, Deck.B, 2, at()), age)
	step(r, Rules.pad(Verb.HotCueClear, Deck.B, 2, at()), age)
	r.clock.now += 1
	step(r, Rules.press(Verb.Cue, Deck.A, at()), age)
	step(r, Rules.press(Verb.Play, Deck.A, at()), age)
	-- deck B's strip, so deck A stays audible for LOAD AGAIN below
	for _, control in Control.Ids do
		step(r, Rules.channel(Deck.B, control, 0.3), age, true)
	end
	step(r, Rules.crossfader(0.2), age, true)
	r.clock.now += MixConfig.Load.GapSeconds
	step(r, Rules.load(Deck.A, "t3", at()), age)
	expect(deckOf(r, Deck.A).track == "t1", "LOAD over the audible deck A replaced it")
	step(r, Rules.load(Deck.A, "t3", at()), age)
	expect(deckOf(r, Deck.A).track == "t3", "the second LOAD inside the arm did not load")
	step(r, Rules.plain(Verb.Hype), age)
end

test(
	"every deck verb, channel control and the crossfader publishes what the local merge predicted, received at once",
	function()
		script(0)
	end
)

test(
	"the same presses received inside Press.WindowSeconds keep their press times, so the server matches the merge",
	function()
		script(MixConfig.Press.WindowSeconds / 2)
	end
)

test(
	"a press older than Press.WindowSeconds lands at the receipt time, and its echo hands the deck to the published state",
	function()
		local r = rig()
		local at = r.clock.now
		local sent = MixLocal.press(r.l, Rules.press(Verb.Pause, Deck.A, at), publishedOf(r), r.ctx, at)
		expect(sent ~= nil, "PAUSE was refused locally")
		local predicted = MixLocal.merge(r.l, publishedOf(r), r.ctx, at)
		r.clock.now += MixConfig.Press.WindowSeconds * 2
		r.handler(DJ, sent)
		local served = publishedOf(r)
		expect(served.decks[Deck.A].anchor == r.clock.now, "the server kept a press time past its window")
		expect(differs(predicted, served) ~= nil, "a late press matched the prediction")
		expect(
			differs(MixLocal.merge(r.l, served, r.ctx, r.clock.now), served) == nil,
			"the published PAUSE was replayed"
		)
		echo(r)
		expect(differs(MixLocal.merge(r.l, served, r.ctx, r.clock.now), served) == nil, "the echo did not hand back")
		local echoed = MixNames.Echo.decode(r.attrs[Attr.ack(DJ.UserId)])
		expect(echoed ~= nil and echoed.parked == Encoding.NoSeq, "a press was parked")
	end
)

test("a press inside the take's hand lead lands where the server anchors it, ahead of its press time", function()
	local r = rig(true)
	expect(publishedOf(r).decks[Deck.A].anchor > r.clock.now, "deck A is not anchored ahead of the clock")
	step(r, Rules.press(Verb.Pause, Deck.A, r.clock.now), 0)
	step(r, Rules.press(Verb.Play, Deck.A, r.clock.now), 0)
end)

test(
	"two presses in flight (a jump, then PAUSE) show once over the server's state after the first and after both",
	function()
		local r = rig()
		step(r, Rules.pad(Verb.HotCueSet, Deck.A, 1, r.clock.now), 0)
		r.clock.now += 1
		local first, second = r.clock.now, r.clock.now + STEP
		local jump = MixLocal.press(r.l, Rules.pad(Verb.HotCueJump, Deck.A, 1, first), publishedOf(r), r.ctx, first)
		local pause = MixLocal.press(r.l, Rules.press(Verb.Pause, Deck.A, second), publishedOf(r), r.ctx, second)
		expect(jump ~= nil and pause ~= nil, "a press was refused locally")
		local predicted = MixLocal.merge(r.l, publishedOf(r), r.ctx, second)
		r.handler(DJ, jump)
		local diff = differs(MixLocal.merge(r.l, publishedOf(r), r.ctx, second), predicted)
		expect(diff == nil, "over the state with the jump: " .. tostring(diff))
		r.clock.now = second
		r.handler(DJ, pause)
		local served = publishedOf(r)
		expect(differs(predicted, served) == nil, "the server's state is not the prediction")
		expect(differs(MixLocal.merge(r.l, served, r.ctx, second), served) == nil, "a press was replayed twice")
		expect(echo(r) and MixLocal.pending(r.l) == 0, "the echo left a press kept")
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
