--!strict
-- Offline test of the mix's audio rules (DalbitMix/MixAudioRules.luau). Each test names the failure it catches; every tuning
-- value is read from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_audio_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local MixAudioRules = require("../MixAudioRules")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixState = require("../MixState")

local A, B = MixNames.Deck.A, MixNames.Deck.B
local Action = MixAudioRules.Action
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function near(a: number, b: number, tolerance: number, what: string)
	expect(math.abs(a - b) <= tolerance, what .. ": " .. tostring(a) .. " vs " .. tostring(b))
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

local L = MixConfig.Listener
local function playingState(): MixState.MixState
	local s = MixState.empty()
	s.decks[A].playing, s.decks[A].anchor, s.decks[A].pos = true, 100, 10
	return s
end
local function targetA(s: MixState.MixState, t: number): MixAudioRules.DeckTarget
	return MixAudioRules.targets(s, t, {})[A]
end

test("targets: position follows pos + (t - anchor) x speed", function()
	local s = playingState()
	s.decks[A].tempo = MixConfig.Tempo.Range
	near(targetA(s, 102).position, 10 + 2 * (1 + MixConfig.Tempo.Range), 1e-9, "position")
	-- failure caught: the listener's copy aiming at the un-sped position, drifting away at every tempo
end)

test("targets: a paused deck holds its pos and a duration holds a playing one at the end", function()
	local s = playingState()
	s.decks[B].pos = 7
	expect(MixAudioRules.targets(s, 500, {})[B].position == 7, "paused position")
	expect(MixAudioRules.targets(s, 500, { [A] = 60 })[A].position == 60, "held at duration")
	-- failure caught: a paused deck's target moving, or a finished track's copy seeked past its end
end)

test("targets: EQ dB, filter modes and bypass in the dead zone", function()
	local s = MixState.empty()
	s.channels[A].low, s.channels[A].mid, s.channels[A].high = 0, 1, MixConfig.Eq.CentreKnob
	local t = targetA(s, 0)
	expect(t.eq.lowDb == MixConfig.Eq.MinDb, "kill")
	expect(t.eq.midDb == MixConfig.Eq.MaxDb, "top")
	expect(t.eq.highDb == 0, "centre")
	expect(t.lowpass.bypass and t.highpass.bypass, "both filters bypassed at the default knob")
	s.channels[A].filter = 0.1
	t = targetA(s, 0)
	expect(not t.lowpass.bypass and t.highpass.bypass, "left of centre is the low-pass only")
	near(t.lowpass.hz, DeckMath.filter(0.1).cutoffHz :: number, 1e-9, "low-pass cutoff")
	s.channels[A].filter = 0.9
	t = targetA(s, 0)
	expect(t.lowpass.bypass and not t.highpass.bypass, "right of centre is the high-pass only")
	near(t.highpass.hz, DeckMath.filter(0.9).cutoffHz :: number, 1e-9, "high-pass cutoff")
	s.channels[A].filter = MixConfig.Defaults.Knob + MixConfig.Filter.DeadZone / 2
	t = targetA(s, 0)
	expect(t.lowpass.bypass and t.highpass.bypass, "the dead zone is flat")
	-- failure caught: a filter left engaged at the knob's centre, or the wrong filter engaged on a side
end)

test("targets: fader is the channel volume and crossfader gains are equal power", function()
	local s = MixState.empty()
	s.channels[B].fader, s.crossfader = 0.4, 0.5
	local all = MixAudioRules.targets(s, 0, {})
	expect(all[B].fader == 0.4, "channel fader")
	near(all[A].crossGain ^ 2 + all[B].crossGain ^ 2, 1, 1e-9, "equal power")
	s.crossfader = 0
	all = MixAudioRules.targets(s, 0, {})
	near(all[A].crossGain, 1, 1e-9, "deck A full at the left")
	near(all[B].crossGain, 0, 1e-9, "deck B shut at the left")
	-- failure caught: gains swapped between the decks, or a level dip at the crossfader's middle
end)

local function targetAt(playing: boolean, position: number): MixAudioRules.DeckTarget
	local t = targetA(MixState.empty(), 0)
	t.playing, t.position = playing, position
	return t
end

test("sync: a copy over SeekSeconds off seeks to the target, either way", function()
	local d = MixAudioRules.sync(50 + L.SeekSeconds * 1.5, targetAt(true, 50))
	expect(d.action == Action.Seek and d.seekTo == 50 and d.bend == 1, "ahead")
	d = MixAudioRules.sync(50 - L.SeekSeconds * 1.5, targetAt(true, 50))
	expect(d.action == Action.Seek and d.seekTo == 50, "behind")
	-- failure caught: bending a copy that is a beat adrift, which would take seconds to come back
end)

test("sync: inside the band and the seek limit it bends against the error by BendMax", function()
	local mid = (L.BandSeconds + L.SeekSeconds) / 2
	local d = MixAudioRules.sync(50 + mid, targetAt(true, 50))
	expect(d.action == Action.Bend and d.seekTo == nil, "ahead bends")
	near(d.bend, 1 - L.BendMax, 1e-12, "ahead slows")
	near(d.errorMs, mid * 1000, 1e-9, "error in ms")
	d = MixAudioRules.sync(50 - mid, targetAt(true, 50))
	near(d.bend, 1 + L.BendMax, 1e-12, "behind speeds up")
	-- failure caught: a bend that pushes away from the target
end)

test("sync: within the band holds at speed", function()
	local d = MixAudioRules.sync(50 + L.BandSeconds / 2, targetAt(true, 50))
	expect(d.action == Action.Hold and d.bend == 1, "hold")
	-- failure caught: a copy that is on time still being nudged, which wobbles the pitch for nothing
end)

test("sync: a paused deck seeks past the band and never bends", function()
	local d = MixAudioRules.sync(50 + (L.BandSeconds + L.SeekSeconds) / 2, targetAt(false, 50))
	expect(d.action == Action.Seek, "paused seeks")
	d = MixAudioRules.sync(50 + L.BandSeconds / 2, targetAt(false, 50))
	expect(d.action == Action.Hold, "paused within the band holds")
	-- failure caught: a stopped copy bending its speed (it would never close the gap) or sitting off its cue
end)

local function holdAt(target: MixAudioRules.DeckTarget): MixAudioRules.Decision
	return MixAudioRules.sync(target.position, target)
end

test("playback: at speed 1 the shifter sits at Pitch 1 with no make-up", function()
	local p = MixAudioRules.playback(targetA(MixState.empty(), 0), holdAt(targetAt(true, 5)), 1)
	expect(p.rate == 1 and p.pitch == 1 and p.makeupGain == 1, "transparent")
	-- failure caught: make-up gain applied at speed 1, a +2.4 dB jump when the tempo is centred
end)

test("playback: key lock is 1 over the rate and the make-up is MakeupDb as a gain", function()
	local s = MixState.empty()
	s.decks[A].tempo = MixConfig.Tempo.Range
	s.channels[A].fader = 0.5
	local t = targetA(s, 0)
	local p = MixAudioRules.playback(t, holdAt(t), 0.5)
	near(p.rate, 1 + MixConfig.Tempo.Range, 1e-12, "rate")
	near(p.pitch, 1 / p.rate, 1e-12, "pitch")
	near(p.makeupGain, 10 ^ (MixConfig.KeyLock.MakeupDb / 20), 1e-12, "make-up")
	near(p.volume, 0.5 * p.makeupGain * 0.5, 1e-12, "volume is fader x make-up x level")
	-- failure caught: pitch following tempo (no key lock), or the make-up left out of the level
end)

test("playback: the shifter covers a bend and the make-up stays off at speed 1", function()
	local t = targetAt(true, 50)
	local d = MixAudioRules.sync(50 + L.SeekSeconds / 2, t)
	local p = MixAudioRules.playback(t, d, 1)
	near(p.rate, t.speed * (1 - L.BendMax), 1e-12, "bent rate")
	near(p.pitch, 1 / p.rate, 1e-12, "pitch covers the bend")
	expect(p.makeupGain == 1, "no make-up for a bend alone")
	-- failure caught: a 1% bend audibly detuning the deck, or the level stepping each time a bend starts
end)

test(
	"a load is Loading until ready, Failed for FailedSeconds after a timeout or an unknown asset, then clear",
	function()
		local C, S = MixConfig.Load, MixNames.LoadStatus
		expect(MixAudioRules.loadStatus(nil, nil, true, 100) == nil, "no track set shows nothing")
		expect(MixAudioRules.loadStatus(100, nil, false, 101) == S.Loading, "a set track that is not ready is Loading")
		expect(MixAudioRules.loadStatus(100, nil, true, 101) == nil, "a ready track is not Loading")
		expect(not MixAudioRules.loadFailed(100, true, 100 + C.TimeoutSeconds - 0.1), "not failed before the timeout")
		expect(MixAudioRules.loadFailed(100, true, 100 + C.TimeoutSeconds), "failed at the timeout")
		expect(MixAudioRules.loadFailed(100, false, 100), "an asset Kit does not list fails at once")
		expect(MixAudioRules.loadStatus(nil, 200, false, 200 + C.FailedSeconds - 0.1) == S.Failed, "Failed shows")
		expect(
			MixAudioRules.loadStatus(nil, 200, false, 200 + C.FailedSeconds) == nil,
			"Failed clears after FailedSeconds"
		)
		-- failure caught: LOADING forever on a track that never arrives, or LOAD FAILED that never goes
	end
)

test("routeIntact compares live output identities independent of order", function()
	local a, b, c = {}, {}, {}
	expect(MixAudioRules.routeIntact(true, { a, b }, { b, a }), "a reordering duplicated wires")
	expect(not MixAudioRules.routeIntact(false, { a }, { a }), "a new player kept old wires")
	expect(not MixAudioRules.routeIntact(true, { a, b }, { a, c }), "a parented but replaced output survived")
	expect(not MixAudioRules.routeIntact(true, { a }, {}), "stream-out left a wire")
	expect(not MixAudioRules.routeIntact(true, {}, { a }), "stream-in stayed silent")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
