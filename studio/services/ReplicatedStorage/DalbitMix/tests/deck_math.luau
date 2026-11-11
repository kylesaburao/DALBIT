--!strict
-- Offline test of the deck arithmetic (DalbitMix/DeckMath.luau). Each test names the failure it catches; every tuning value
-- is read from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/deck_math.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixState = require("../MixState")

local Verb, Filter = MixNames.Verb, MixNames.Filter
type DeckState = MixState.DeckState
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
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
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-9)
end

local function deck(patch: { [string]: any }?): DeckState
	local d: { [string]: any } = table.clone(MixState.empty().decks.A :: any)
	if patch ~= nil then
		for k, v in patch do
			d[k] = v
		end
	end
	return d :: any
end
local function change(verb: MixNames.VerbName, extra: { [string]: any }?): DeckMath.Change
	local c: { [string]: any } = { verb = verb }
	if extra ~= nil then
		for k, v in extra do
			c[k] = v
		end
	end
	return c :: any
end
local BEATS = { 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 5.5, 6.0, 6.5, 7.0 }

test(
	"position advances by elapsed x speed while playing and holds while paused (a stopped deck must not drift)",
	function()
		local d = deck({ playing = true, anchor = 10, pos = 5, tempo = 0.04 })
		expect(near(DeckMath.position(d, 12), 5 + 2 * 1.04))
		expect(DeckMath.position(deck({ playing = false, anchor = 10, pos = 5 }), 99) == 5)
	end
)

test("a held nudge bends the speed by Nudge.Bend and a release restores it (the bend would stick)", function()
	local d = deck({ nudge = 1, tempo = 0.02 })
	expect(near(DeckMath.speed(d), 1.02 + MixConfig.Nudge.Bend))
	expect(near(DeckMath.speed(deck({ nudge = -1 })), 1 - MixConfig.Nudge.Bend))
end)

test(
	"position wraps inside a loop and passes the track on after exit (a loop that leaks would never repeat)",
	function()
		local length = 2
		local d = deck({ playing = true, anchor = 0, pos = 10, loop = { start = 10, length = length } })
		expect(near(DeckMath.position(d, 1.5), 11.5))
		expect(near(DeckMath.position(d, 2.5), 10.5))
		expect(near(DeckMath.position(d, 7.25), 11.25))
		local out, why = DeckMath.reanchor(d, 2.5, change(Verb.LoopExit))
		expect(why == nil and out.loop == nil and near(out.pos, 10.5))
		expect(near(DeckMath.position(out, 4.5), 12.5))
	end
)

test("position holds at the track's duration when one is given (a deck must not run past its end)", function()
	local d = deck({ playing = true, anchor = 0, pos = 0 })
	expect(DeckMath.position(d, 500, 100) == 100)
end)

test(
	"a press stamp inside the window is kept and otherwise the receipt time is used (a stale or future stamp must not rewrite the beat)",
	function()
		local now = 100
		local window = MixConfig.Press.WindowSeconds
		expect(DeckMath.acceptPress(now - window / 2, now) == now - window / 2)
		expect(DeckMath.acceptPress(now - window, now) == now - window)
		expect(DeckMath.acceptPress(now - window - 0.01, now) == now)
		expect(DeckMath.acceptPress(now + 1, now) == now)
	end
)

test("PLAY and PAUSE re-anchor at the press time and keep the song position continuous", function()
	local d = deck({ playing = true, anchor = 0, pos = 0 })
	local paused = DeckMath.reanchor(d, 3, change(Verb.Pause))
	expect(not paused.playing and near(paused.pos, 3) and paused.anchor == 3)
	local resumed = DeckMath.reanchor(paused, 50, change(Verb.Play))
	expect(resumed.playing and near(DeckMath.position(resumed, 51), 4))
end)

test("CUE: paused it sets the cue, playing it jumps back and pauses, held it previews and returns", function()
	local paused = deck({ pos = 7 })
	local set = DeckMath.reanchor(paused, 1, change(Verb.Cue))
	expect(set.cue == 7 and not set.playing)
	local playing = DeckMath.reanchor(set, 2, change(Verb.Play))
	local back = DeckMath.reanchor(playing, 6, change(Verb.Cue))
	expect(not back.playing and back.pos == 7 and back.cue == 7)
	local held = DeckMath.reanchor(back, 10, change(Verb.CueHold))
	expect(held.playing and held.preview and near(DeckMath.position(held, 11), 8))
	local released = DeckMath.reanchor(held, 11, change(Verb.CueRelease))
	expect(not released.playing and not released.preview and released.pos == 7)
end)

test(
	"a CUE release with no preview and a hold while playing are refused with a reason (a stray release must not stop a playing deck)",
	function()
		local playing = deck({ playing = true })
		local same, why = DeckMath.reanchor(playing, 5, change(Verb.CueRelease))
		expect(same == playing and why ~= nil)
		local same2, why2 = DeckMath.reanchor(playing, 5, change(Verb.CueHold))
		expect(same2 == playing and why2 ~= nil)
	end
)

test("a tempo move keeps the position continuous across the speed change (the playhead would jump)", function()
	local d = deck({ playing = true, anchor = 0, pos = 0 })
	local faster = DeckMath.reanchor(d, 10, change(Verb.Tempo, { value = 0.05 }))
	expect(near(faster.pos, 10) and near(DeckMath.position(faster, 20), 10 + 10 * 1.05))
end)

test("a tempo past the range is clamped to it (the fader cannot exceed the CDJ range)", function()
	local d = DeckMath.reanchor(deck(), 0, change(Verb.Tempo, { value = 0.5 }))
	expect(d.tempo == MixConfig.Tempo.Range)
	expect(DeckMath.reanchor(deck(), 0, change(Verb.Tempo, { value = -0.5 })).tempo == -MixConfig.Tempo.Range)
end)

test("nudge press and release re-anchor, so only the held span runs at the bent speed", function()
	local d = deck({ playing = true, anchor = 0, pos = 0 })
	local down = DeckMath.reanchor(d, 4, change(Verb.NudgeDown))
	local up = DeckMath.reanchor(down, 5, change(Verb.NudgeRelease))
	expect(near(up.pos, 4 + (1 - MixConfig.Nudge.Bend)) and up.nudge == 0)
	expect(DeckMath.nudgeEndsAt(down) == 4 + MixConfig.Nudge.MaxSeconds and DeckMath.nudgeEndsAt(up) == nil)
end)

test(
	"LOAD empties the transport at 0:00 and drops the loop (a loaded deck must not keep the old cue, loop or play state)",
	function()
		local d = deck({ playing = true, pos = 90, cue = 12, loop = { start = 1, length = 2 }, track = "Old" })
		local loaded = DeckMath.reanchor(d, 3, change(Verb.Load, { track = "New" }))
		expect(
			loaded.track == "New" and not loaded.playing and loaded.pos == 0 and loaded.cue == 0 and loaded.loop == nil
		)
		local _, why = DeckMath.reanchor(d, 3, change(Verb.Load))
		expect(why ~= nil)
	end
)

test(
	"LOOP 4 and LOOP 8 start on the nearest beat and span that many beats (a loop off the grid would stutter)",
	function()
		local d = deck({ playing = true, anchor = 0, pos = 1.2 })
		local short = DeckMath.reanchor(d, 0, change(Verb.Loop4, { beats = BEATS }))
		expect(short.loop ~= nil and near(short.loop.start, 1.0) and near(short.loop.length, 2.0))
		local long = DeckMath.reanchor(deck({ pos = 1.3, playing = true }), 0, change(Verb.Loop8, { beats = BEATS }))
		expect(long.loop ~= nil and near(long.loop.start, 1.5) and near(long.loop.length, 4.0))
	end
)

test("a loop past the beat list extends by the track's beat spacing, and with no beats it is refused", function()
	local d = deck({ playing = true, pos = 6.9 })
	local loop = DeckMath.reanchor(d, 0, change(Verb.Loop4, { beats = BEATS })).loop
	expect(loop ~= nil and near(loop.start, 7.0) and near(loop.length, 2.0))
	local same, why = DeckMath.reanchor(d, 0, change(Verb.Loop4, { beats = {} }))
	expect(same == d and why ~= nil)
end)

test(
	"nearestBeat picks the closer neighbour and handles the ends (a binary-search slip would grid to the wrong beat)",
	function()
		local i, t = DeckMath.nearestBeat(BEATS, 1.24)
		expect(i == 2 and t == 1.0)
		i, t = DeckMath.nearestBeat(BEATS, 1.26)
		expect(i == 3 and t == 1.5)
		expect(DeckMath.nearestBeat(BEATS, -5) == 1 and DeckMath.nearestBeat(BEATS, 99) == #BEATS)
		expect(DeckMath.nearestBeat({}, 1) == nil)
	end
)

test("a transport verb the math does not own is refused (a Hype must not reach a deck)", function()
	local d = deck()
	local same, why = DeckMath.reanchor(d, 0, change(Verb.Hype))
	expect(same == d and why ~= nil)
end)

test("effective BPM follows tempo and nudge", function()
	expect(near(DeckMath.effectiveBpm(100, 0.05, 0.04), 109))
end)

test(
	"SYNC matches at x1 first, then x0.5, then x2, and returns nil past the range (a wrong multiple would run the deck out of range)",
	function()
		local range = MixConfig.Tempo.Range
		expect(near(DeckMath.sync(120, 123, range) :: number, 0.025))
		expect(near(DeckMath.sync(120, 250, range) :: number, 250 / 2 / 120 - 1))
		expect(near(DeckMath.sync(120, 61, range) :: number, 61 * 2 / 120 - 1))
		expect(DeckMath.sync(120, 135, range) == nil)
		expect(DeckMath.sync(0, 120, range) == nil)
	end
)

test(
	"SYNC of 135 to 122 BPM fails and 125 to 122 and 124.7 to 122 land inside the range (the hall's real pairs)",
	function()
		local range = MixConfig.Tempo.Range
		expect(DeckMath.sync(122, 135, range) == nil)
		expect(DeckMath.sync(122, 125, range) ~= nil and DeckMath.sync(122, 124.7, range) ~= nil)
	end
)

test(
	"tempo steps stay on the grid and inside the range, fine steps are smaller (a drifting step would never return to zero)",
	function()
		local step, fine = MixConfig.Tempo.Step, MixConfig.Tempo.FineStep
		local t = 0.0
		for _ = 1, 3 do
			t = DeckMath.stepTempo(t, 1, step)
		end
		expect(near(t, 3 * step))
		for _ = 1, 3 do
			t = DeckMath.stepTempo(t, -1, step)
		end
		expect(near(t, 0))
		expect(near(DeckMath.stepTempo(0, 1, fine), fine))
		expect(DeckMath.stepTempo(MixConfig.Tempo.Range, 1, step) == MixConfig.Tempo.Range)
	end
)

test("key lock pitch is the reciprocal of the speed (the key would follow the tempo)", function()
	expect(near(DeckMath.keyLockPitch(1.08) * 1.08, 1) and DeckMath.keyLockPitch(1) == 1)
end)

test(
	"crossfader gains are equal power: full at the ends, silent at the far end, constant power between (a dip at the middle)",
	function()
		local a0, b0 = DeckMath.crossfaderGains(0)
		local a1, b1 = DeckMath.crossfaderGains(1)
		expect(near(a0, 1) and near(b0, 0) and near(a1, 0, 1e-12) and near(b1, 1))
		for i = 0, 16 do
			local a, b = DeckMath.crossfaderGains(i / 16)
			expect(near(a * a + b * b, 1))
		end
		local am, bm = DeckMath.crossfaderGains(MixConfig.Defaults.Crossfader)
		expect(near(am, bm))
		local lo, _ = DeckMath.crossfaderGains(-3)
		expect(near(lo, 1))
	end
)

test(
	"the filter knob is flat in the dead zone, low-pass left, high-pass right, sweeping from open to closed (a dead zone leak would colour the sound)",
	function()
		local centre, dead = MixConfig.Defaults.Knob, MixConfig.Filter.DeadZone
		expect(
			DeckMath.filter(centre).mode == Filter.Flat and DeckMath.filter(centre + dead * 0.99).mode == Filter.Flat
		)
		expect(DeckMath.filter(centre - dead * 0.99).mode == Filter.Flat)
		local left, right = DeckMath.filter(0), DeckMath.filter(1)
		expect(left.mode == Filter.Lowpass and near(left.cutoffHz :: number, MixConfig.Filter.Lowpass.ClosedHz, 1e-6))
		expect(
			right.mode == Filter.Highpass and near(right.cutoffHz :: number, MixConfig.Filter.Highpass.ClosedHz, 1e-6)
		)
		local justOut = DeckMath.filter(centre - dead - 1e-6)
		expect(justOut.mode == Filter.Lowpass and near(justOut.cutoffHz :: number, MixConfig.Filter.Lowpass.OpenHz, 1))
		local half = DeckMath.filter(centre - dead - (centre - dead) / 2).cutoffHz :: number
		expect(half < MixConfig.Filter.Lowpass.OpenHz and half > MixConfig.Filter.Lowpass.ClosedHz)
	end
)

test(
	"the EQ knob runs MinDb to MaxDb through 0 dB at the centre, the kill is exactly silent, and it never falls with the knob up (a wrong curve would boost the cut half)",
	function()
		local eq = MixConfig.Eq
		expect(
			near(DeckMath.eqDb(1), eq.MaxDb)
				and near(DeckMath.eqDb(eq.CentreKnob), 0)
				and near(DeckMath.eqDb(0), eq.MinDb)
		)
		expect(DeckMath.eqGain(0) == 0 and near(DeckMath.eqGain(eq.CentreKnob), 1))
		expect(near(DeckMath.eqGain(1), 10 ^ (eq.MaxDb / 20)))
		local last = -1.0
		for i = 0, 20 do
			local g = DeckMath.eqGain(i / 20)
			expect(g >= last)
			last = g
		end
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
