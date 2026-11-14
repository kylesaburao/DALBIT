--!strict
-- Offline test of the deck arithmetic (DalbitMix/DeckMath.luau). Each test names the failure it catches; every tuning value
-- is read from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/deck_math.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local MixAudioRules = require("../MixAudioRules")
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

test("effective BPM follows tempo and a held nudge bent by Nudge.Bend, at the deck's own speed", function()
	expect(near(DeckMath.effectiveBpm(100, 0.05, 0), 105))
	expect(near(DeckMath.effectiveBpm(100, 0.05, 1), 100 * (1.05 + MixConfig.Nudge.Bend)))
	expect(near(DeckMath.effectiveBpm(100, 0.05, -1), 100 * DeckMath.speed(deck({ tempo = 0.05, nudge = -1 }))))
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
	"syncTempo matches the other deck as it plays (tempo and nudge) and is nil without either BPM (the server and the DJ's client agree)",
	function()
		local range = MixConfig.Tempo.Range
		local other = deck({ tempo = 0.01, nudge = -1 })
		local playing = DeckMath.effectiveBpm(123, other.tempo, other.nudge)
		expect(near(DeckMath.syncTempo(120, 123, other) :: number, DeckMath.sync(120, playing, range) :: number))
		expect(near(DeckMath.syncTempo(120, 123, deck()) :: number, 0.025), "a still other deck syncs to its own BPM")
		expect(DeckMath.syncTempo(122, 135, deck()) == nil, "a pair no multiplier fits synced")
		expect(DeckMath.syncTempo(nil, 123, deck()) == nil and DeckMath.syncTempo(120, nil, deck()) == nil)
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

test("PHONES with the hall copy stays at or under the hall path's level x 2 per deck, never the +9 dB tap", function()
	-- the hall path's gain for a deck: its Channel (fader x key-lock makeup x the track's asset volume) x its crossfader gain,
	-- with the channel full and the crossfader at its centre, read through the runtime's own rules
	local function hallPath(level: number, tempo: number, fader: number, crossfader: number): (number, number)
		local state = MixState.empty()
		state.crossfader = crossfader
		state.decks.A.tempo = tempo
		state.channels.A.fader = fader
		local target = MixAudioRules.targets(state, 0, {}).A
		local playback = MixAudioRules.playback(target, MixAudioRules.sync(target.position, target), level)
		return playback.volume * target.crossGain, playback.makeupGain
	end
	local top, steps = MixConfig.Audio.HeadphoneLevel, 8
	for quarter = 1, 4 do
		local level = quarter / 4 -- sample asset volumes across 0..1
		for _, tempo in { MixConfig.Defaults.Tempo, MixConfig.Tempo.Range } do
			local hall, makeup = hallPath(level, tempo, MixConfig.Defaults.Fader, MixConfig.Defaults.Crossfader)
			for i = 0, steps do
				local phones = DeckMath.phonesGain(level, makeup, top * i / steps)
				expect(
					phones <= hall * MixConfig.Audio.PhonesShare + 1e-9,
					`PHONES {phones} over the hall path {hall} at asset volume {level}`
				)
			end
			local full = DeckMath.phonesGain(level, makeup, top)
			expect(
				near(full, hall * MixConfig.Audio.PhonesShare),
				`PHONES at the knob's top {full} is not the hall share`
			)
			expect(DeckMath.phonesGain(level, makeup, top * 2) == full, "the knob past its top raised PHONES")
			-- a pre-fader cue: the channel fader down or the crossfader across changes the hall path, never PHONES
			local _, closedMakeup = hallPath(level, tempo, 0, MixConfig.Defaults.Crossfader)
			local _, acrossMakeup = hallPath(level, tempo, MixConfig.Defaults.Fader, 1)
			expect(DeckMath.phonesGain(level, closedMakeup, top) == full, "the channel fader moved PHONES")
			expect(DeckMath.phonesGain(level, acrossMakeup, top) == full, "the crossfader moved PHONES")
		end
	end
	-- failure caught: the PHONES branch tapped at the knob's level alone (before the asset volume and the crossfader), so it
	-- passes the hall path's share and, adding to the hall copy at the device, takes a HEADPHONE mix over full scale
end)

test(
	"the DJ's hall copy ducks under PHONES: two cued decks on one track in phase never pass the hall alone's peak",
	function()
		-- both decks at full channel on one track (coherent), read through the runtime's rules: per deck the hall copy's gain
		-- (Channel x crossfader gain) and its key-lock makeup
		local function decks(level: number, tempo: number, crossfader: number): ({ number }, { number })
			local state = MixState.empty()
			state.crossfader = crossfader
			local halls, makeups = {}, {}
			for _, id in MixNames.Deck.Ids do
				state.decks[id].tempo = tempo
				state.channels[id].fader = MixConfig.Defaults.Fader
			end
			local targets = MixAudioRules.targets(state, 0, {})
			for _, id in MixNames.Deck.Ids do
				local target = targets[id]
				local playback = MixAudioRules.playback(target, MixAudioRules.sync(target.position, target), level)
				table.insert(halls, playback.volume * target.crossGain)
				table.insert(makeups, playback.makeupGain)
			end
			return halls, makeups
		end
		expect(
			DeckMath.hallDuck(nil) == 1,
			"a copy with PHONES off was ducked: every listener but the DJ would lose the mix"
		)
		local top, steps = MixConfig.Audio.HeadphoneLevel, 8
		for quarter = 1, 4 do
			local level = quarter / 4 -- sample asset volumes across 0..1
			for _, tempo in { MixConfig.Defaults.Tempo, MixConfig.Tempo.Range } do
				local centreHalls, centreMakeups = decks(level, tempo, MixConfig.Defaults.Crossfader)
				for k = 0, steps do -- per deck at the centre: the ducked hall copy plus the cue stay at the hall alone
					local knob = top * k / steps
					for i, hall in centreHalls do
						local both = hall * DeckMath.hallDuck(knob) + DeckMath.phonesGain(level, centreMakeups[i], knob)
						expect(both <= hall + 1e-9, `deck {i}: cue and hall {both} over the hall alone {hall}`)
					end
				end
				local peak = 0 -- the hall alone's loudest coherent sum across the crossfader's travel
				for x = 0, steps do
					local halls = decks(level, tempo, x / steps)
					peak = math.max(peak, halls[1] + halls[2])
				end
				for x = 0, steps do
					local halls, makeups = decks(level, tempo, x / steps)
					for k = 0, steps do
						local knob = top * k / steps
						local duck = DeckMath.hallDuck(knob)
						local sum = 0
						for i = 1, #halls do
							local cue = DeckMath.phonesGain(level, makeups[i], knob)
							sum += halls[i] * duck + cue
						end
						expect(
							sum <= peak + 1e-9,
							`two cued decks {sum} over the hall alone's peak {peak} at knob {knob}`
						)
					end
				end
			end
		end
		-- failure caught: PHONES on top of an unducked hall copy, the two adding at the device, so two cued decks on one track
		-- in phase pass the hall alone's peak by the cue's share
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

local PAD = 2
local function cueSet(d: DeckState, t: number, pad: number): DeckState
	local out, why = DeckMath.reanchor(d, t, change(Verb.HotCueSet, { pad = pad }))
	expect(why == nil, tostring(why))
	return out
end

test(
	"HotCueSet stores the playhead playing or paused, re-anchors, and touches no other pad or the cue (a wrong position would jump to the wrong bar)",
	function()
		local playing = deck({ track = "T", playing = true, anchor = 10, pos = 5, hotCues = { [1] = 1.5 } })
		local a = cueSet(playing, 12, PAD)
		expect(near(a.hotCues[PAD], 7) and a.hotCues[1] == 1.5 and a.playing and a.anchor == 12 and near(a.pos, 7))
		expect(playing.hotCues[PAD] == nil, "the input deck was mutated")
		local paused = deck({ track = "T", playing = false, anchor = 10, pos = 5 })
		local b = cueSet(paused, 12, 4)
		expect(near(b.hotCues[4], 5) and not b.playing and a.cue == playing.cue)
		expect(near(cueSet(a, 13, PAD).hotCues[PAD], 8), "an occupied pad must be overwritten")
	end
)

test("HotCueSet is refused on an empty deck and on a bad pad (a cue on no track would jump into silence)", function()
	local d, why = DeckMath.reanchor(deck(), 0, change(Verb.HotCueSet, { pad = 1 }))
	expect(why ~= nil and next(d.hotCues) == nil)
	local loaded = deck({ track = "T" })
	for _, pad in { 0, MixConfig.HotCue.Count + 1, 1.5 } do
		local _, bad = DeckMath.reanchor(loaded, 0, change(Verb.HotCueSet, { pad = pad }))
		expect(bad ~= nil, "pad " .. pad)
	end
	local _, none = DeckMath.reanchor(loaded, 0, change(Verb.HotCueSet))
	expect(none ~= nil)
end)

test(
	"HotCueJump moves the playhead and keeps playing or paused, re-anchoring at the press (a stale anchor would jump from the old position)",
	function()
		local playing = deck({ track = "T", playing = true, anchor = 10, pos = 5, hotCues = { [PAD] = 30 } })
		local a, why = DeckMath.reanchor(playing, 12, change(Verb.HotCueJump, { pad = PAD }))
		expect(why == nil and a.playing and a.anchor == 12 and a.pos == 30 and not a.preview)
		expect(near(DeckMath.position(a, 14), 32))
		local paused = deck({ track = "T", playing = false, pos = 5, hotCues = { [PAD] = 30 } })
		local b = DeckMath.reanchor(paused, 12, change(Verb.HotCueJump, { pad = PAD }))
		expect(not b.playing and b.pos == 30 and near(DeckMath.position(b, 99), 30))
		expect(b.hotCues[PAD] == 30 and b.cue == paused.cue)
	end
)

test(
	"HotCueJump leaves a loop and is refused on an empty pad or during a CUE preview (a kept loop would trap the playhead; a jump in a preview would turn it into play)",
	function()
		local looped = deck({
			track = "T",
			playing = true,
			anchor = 0,
			pos = 5,
			loop = { start = 4, length = 2 },
			hotCues = { [PAD] = 30 },
		})
		local a = DeckMath.reanchor(looped, 1, change(Verb.HotCueJump, { pad = PAD }))
		expect(a.loop == nil and near(DeckMath.position(a, 11), 40))
		local empty, why = DeckMath.reanchor(looped, 1, change(Verb.HotCueJump, { pad = 1 }))
		expect(why ~= nil and empty.pos == looped.pos and empty.loop ~= nil)
		local previewing = deck({ track = "T", playing = true, preview = true, hotCues = { [PAD] = 30 } })
		local _, refused = DeckMath.reanchor(previewing, 1, change(Verb.HotCueJump, { pad = PAD }))
		expect(refused ~= nil)
	end
)

test(
	"HotCueClear on a paused deck empties only its pad and never moves the deck (a clear that seeked would glitch the audio)",
	function()
		local d = deck({ track = "T", playing = false, anchor = 10, pos = 5, hotCues = { [1] = 1, [PAD] = 2 } })
		local a, why = DeckMath.reanchor(d, 12, change(Verb.HotCueClear, { pad = PAD }))
		expect(why == nil and a.hotCues[PAD] == nil and a.hotCues[1] == 1 and d.hotCues[PAD] == 2)
		expect(not a.playing and a.pos == 5)
	end
)

test(
	"HotCueClear on a playing deck recalls the pad and keeps it, and on an empty pad changes nothing (a mid-mix clear would lose a cue)",
	function()
		local d = deck({ track = "T", playing = true, anchor = 10, pos = 5, hotCues = { [1] = 1, [PAD] = 20 } })
		local a, why = DeckMath.reanchor(d, 12, change(Verb.HotCueClear, { pad = PAD }))
		expect(why == nil and a.hotCues[PAD] == 20 and a.playing and a.pos == 20 and a.anchor == 12)
		local b, bWhy = DeckMath.reanchor(d, 12, change(Verb.HotCueClear, { pad = 3 }))
		expect(bWhy == nil and b == d, "clearing an empty pad must leave the deck as it was")
		local paused = deck({ track = "T", pos = 5 })
		local c, cWhy = DeckMath.reanchor(paused, 12, change(Verb.HotCueClear, { pad = 3 }))
		expect(cWhy == nil and c == paused)
	end
)

test("HotCueSet is clamped to the track length when it is given (a cue past the end could not be played)", function()
	local d = deck({ track = "T", playing = true, anchor = 0, pos = 5 })
	local a = DeckMath.reanchor(d, 100, change(Verb.HotCueSet, { pad = 1, duration = 60 }))
	expect(a.hotCues[1] == 60)
end)

test(
	"LOAD clears every hot cue and the other transport verbs keep them (cues of the old song must not carry over)",
	function()
		local d = deck({ track = "T", playing = true, pos = 5, hotCues = { [1] = 1, [3] = 3 } })
		local loaded = DeckMath.reanchor(d, 1, change(Verb.Load, { track = "U" }))
		expect(next(loaded.hotCues) == nil)
		local others: { DeckMath.Change } =
			{ change(Verb.Pause), change(Verb.Play), change(Verb.Cue), change(Verb.NudgeUp), change(Verb.LoopExit) }
		for _, other in others do
			local out = DeckMath.reanchor(d, 1, other)
			expect(out.hotCues[1] == 1 and out.hotCues[3] == 3, other.verb .. " dropped a hot cue")
		end
	end
)

test(
	"ScrubHold pauses a playing deck at its playhead, keeps its resume, drops nudge and loop, and a paused deck holds without a resume (the hold must freeze the audio where the hand is)",
	function()
		local playing =
			deck({ track = "T", playing = true, anchor = 10, pos = 5, nudge = 1, loop = { start = 1, length = 2 } })
		local held = DeckMath.reanchor(playing, 12, change(Verb.ScrubHold))
		expect(held.held and held.resume and not held.playing and held.nudge == 0 and held.loop == nil)
		expect(held.pos == DeckMath.position(playing, 12) and held.anchor == 12)
		expect(DeckMath.position(held, 99) == held.pos, "a held deck moved")
		local paused = DeckMath.reanchor(deck({ track = "T", pos = 5 }), 12, change(Verb.ScrubHold))
		expect(paused.held and not paused.resume)
		expect(DeckMath.reanchor(held, 13, change(Verb.ScrubHold)) == held, "a second hold changed the deck")
	end
)

test(
	"Scrub moves a held deck to its target inside the track and refuses an unheld one (a scrub of a deck nobody grabbed is a stray request)",
	function()
		local held = DeckMath.reanchor(deck({ track = "T", pos = 5 }), 12, change(Verb.ScrubHold))
		local moved = DeckMath.reanchor(held, 13, change(Verb.Scrub, { value = 40, duration = 100 }))
		expect(moved.pos == 40 and moved.anchor == 13 and moved.held)
		expect(DeckMath.reanchor(held, 13, change(Verb.Scrub, { value = 400, duration = 100 })).pos == 100)
		expect(DeckMath.reanchor(held, 13, change(Verb.Scrub, { value = -4, duration = 100 })).pos == 0)
		local out, why = DeckMath.reanchor(deck({ track = "T", pos = 5 }), 13, change(Verb.Scrub, { value = 40 }))
		expect(why ~= nil and out.pos == 5, "an unheld scrub moved the deck")
		local _, noValue = DeckMath.reanchor(held, 13, change(Verb.Scrub))
		expect(noValue ~= nil, "a scrub without a value moved the deck")
	end
)

test(
	"a backward step counts a backspin or chop from its speed over the time since the anchor, a forward one counts nothing (the counter drives every client's one-shot)",
	function()
		local held = DeckMath.reanchor(deck({ track = "T", pos = 50 }), 100, change(Verb.ScrubHold))
		local dt = 0.1
		local fast = DeckMath.reanchor(
			held,
			100 + dt,
			change(Verb.Scrub, { value = 50 - MixConfig.Scrub.BackspinSpeed * dt * 1.01 })
		)
		expect(fast.scrubSerial == 1 and fast.scrubKind == MixNames.ScrubKind.Backspin)
		local slow = DeckMath.reanchor(
			fast,
			100 + dt * 2,
			change(Verb.Scrub, { value = fast.pos - MixConfig.Scrub.ChopSpeed * dt * 1.01 })
		)
		expect(slow.scrubSerial == 2 and slow.scrubKind == MixNames.ScrubKind.Chop)
		local forward = DeckMath.reanchor(slow, 100 + dt * 3, change(Verb.Scrub, { value = slow.pos + 3 }))
		expect(
			forward.scrubSerial == 2 and forward.scrubKind == MixNames.ScrubKind.Chop,
			"a forward step changed the last event"
		)
	end
)

test(
	"ScrubRelease plays on from the scrubbed position only when the deck played at the hold, and a held deck refuses the verbs that would play it (the hold's resume is the only way back)",
	function()
		local playing =
			DeckMath.reanchor(deck({ track = "T", playing = true, anchor = 10, pos = 5 }), 12, change(Verb.ScrubHold))
		local scrubbed = DeckMath.reanchor(playing, 13, change(Verb.Scrub, { value = 30 }))
		local released = DeckMath.reanchor(scrubbed, 14, change(Verb.ScrubRelease))
		expect(
			released.playing
				and not released.held
				and not released.resume
				and released.pos == 30
				and released.anchor == 14
		)
		local paused = DeckMath.reanchor(
			DeckMath.reanchor(deck({ track = "T", pos = 5 }), 12, change(Verb.ScrubHold)),
			13,
			change(Verb.ScrubRelease)
		)
		expect(not paused.playing and not paused.held)
		local _, noHold = DeckMath.reanchor(deck({ track = "T" }), 13, change(Verb.ScrubRelease))
		expect(noHold ~= nil, "a release with no hold was accepted")
		local extra = { pad = 1, beats = BEATS }
		local refused: { DeckMath.Change } = {
			change(Verb.Play, extra),
			change(Verb.Pause, extra),
			change(Verb.Cue, extra),
			change(Verb.CueHold, extra),
			change(Verb.CueRelease, extra),
			change(Verb.NudgeDown, extra),
			change(Verb.NudgeUp, extra),
			change(Verb.Loop4, extra),
			change(Verb.Loop8, extra),
			change(Verb.HotCueJump, extra),
		}
		for _, refusedChange in refused do
			local out, why = DeckMath.reanchor(scrubbed, 14, refusedChange)
			expect(why ~= nil and out == scrubbed, refusedChange.verb .. " changed a held deck")
		end
		local loaded = DeckMath.reanchor(scrubbed, 14, change(Verb.Load, { track = "U" }))
		expect(
			not loaded.held and not loaded.resume and loaded.scrubSerial == scrubbed.scrubSerial,
			"a load kept the hold or reset the serial"
		)
	end
)

test(
	"CueClear sets the main cue back to the start and HotCueErase empties a pad playing or paused without recalling it (a cue set by mistake must be unsettable)",
	function()
		local playing = deck({ track = "T", playing = true, anchor = 10, pos = 5, cue = 8, hotCues = { [2] = 30 } })
		local cleared = DeckMath.reanchor(playing, 12, change(Verb.CueClear))
		expect(cleared.cue == 0 and cleared.playing and cleared.pos == DeckMath.position(playing, 12))
		local erased = DeckMath.reanchor(playing, 12, change(Verb.HotCueErase, { pad = 2 }))
		expect(
			erased.hotCues[2] == nil and erased.playing and erased.pos == DeckMath.position(playing, 12),
			"the erase recalled or kept the pad"
		)
		local recalled = DeckMath.reanchor(playing, 12, change(Verb.HotCueClear, { pad = 2 }))
		expect(recalled.pos == 30 and recalled.hotCues[2] == 30, "HotCueClear on a playing deck changed meaning")
		local same = DeckMath.reanchor(playing, 12, change(Verb.HotCueErase, { pad = 3 }))
		expect(same == playing, "erasing an empty pad changed the deck")
		local _, why = DeckMath.reanchor(playing, 12, change(Verb.HotCueErase, { pad = 0 }))
		expect(why ~= nil, "a pad out of range was accepted")
	end
)

test(
	"Loop takes the picked size from the nearest beat when quantized and from the playhead when not (a free loop must start where the DJ pressed)",
	function()
		local d = deck({ playing = false, pos = 1.3 })
		local snapped = DeckMath.reanchor(d, 0, change(Verb.Loop, { beats = BEATS, size = 2, quantize = true })).loop
		local free = DeckMath.reanchor(d, 0, change(Verb.Loop, { beats = BEATS, size = 2 })).loop
		expect(snapped ~= nil and near(snapped.start, 1.5) and near(snapped.length, 1.0))
		expect(free ~= nil and near(free.start, 1.3) and near(free.length, 1.0))
		local same, why = DeckMath.reanchor(d, 0, change(Verb.Loop, { beats = BEATS, size = 3 }))
		expect(same == d and why ~= nil, "a size off the picker is refused")
		local _, noBeats = DeckMath.reanchor(d, 0, change(Verb.Loop, { size = 4 }))
		expect(noBeats ~= nil, "no beat list is refused")
	end
)

test(
	"LoopHalve and LoopDouble resize the active loop in place and change nothing without one or at a limit (a no-op must not warn)",
	function()
		local d = deck({ pos = 2, loop = { start = 2, length = 2.0 } })
		local half = DeckMath.reanchor(d, 0, change(Verb.LoopHalve, { beats = BEATS })).loop
		local double = DeckMath.reanchor(d, 0, change(Verb.LoopDouble, { beats = BEATS })).loop
		expect(half ~= nil and near(half.length, 1.0) and half.start == 2)
		expect(double ~= nil and near(double.length, 4.0))
		local bare, why = DeckMath.reanchor(deck({ pos = 2 }), 0, change(Verb.LoopHalve, { beats = BEATS }))
		expect(bare.loop == nil and why == nil)
		local spacing = 0.5
		local tiny = deck({ loop = { start = 2, length = MixConfig.Grid.MinLoopBeats * spacing } })
		local same, tinyWhy = DeckMath.reanchor(tiny, 0, change(Verb.LoopHalve, { beats = BEATS }))
		expect(same == tiny and tinyWhy == nil)
	end
)

test(
	"JumpBack and JumpFwd move the playhead a picked size, keep playing or paused, leave the loop and clamp to the track",
	function()
		local playing = deck({ playing = true, anchor = 0, pos = 3.2, loop = { start = 3, length = 1 } })
		local fwd = DeckMath.reanchor(
			playing,
			0,
			change(Verb.JumpFwd, { beats = BEATS, size = 4, quantize = true, duration = 100 })
		)
		expect(fwd.playing and fwd.loop == nil and near(fwd.pos, 5.0), "a quantized jump lands on a beat")
		local free = DeckMath.reanchor(
			deck({ pos = 3.2 }),
			0,
			change(Verb.JumpBack, { beats = BEATS, size = 2, duration = 100 })
		)
		expect(not free.playing and near(free.pos, 2.2), "a free jump keeps its place in the beat")
		local start = DeckMath.reanchor(
			deck({ pos = 1.0 }),
			0,
			change(Verb.JumpBack, { beats = BEATS, size = 16, quantize = true })
		)
		expect(start.pos == 0, "clamped at the start")
		local past = DeckMath.reanchor(
			deck({ pos = 6.0 }),
			0,
			change(Verb.JumpFwd, { beats = BEATS, size = 16, quantize = true, duration = 7.2 })
		)
		expect(past.pos == 7.2, "clamped at the track's end")
		local preview = deck({ preview = true, playing = true })
		local same, why = DeckMath.reanchor(preview, 0, change(Verb.JumpFwd, { beats = BEATS, size = 1 }))
		expect(same == preview and why ~= nil, "refused during a CUE preview")
	end
)

test(
	"a beat jump during a brake ramp ends the ramp and braked, as a hot cue recall does (the deck would keep winding down from a new place)",
	function()
		local playing = deck({ playing = true, anchor = 0, pos = 3.2 })
		local braked = DeckMath.reanchor(playing, 0, change(Verb.Brake, { brakeSeconds = 1 }))
		expect(braked.braked == true, "the brake did not start")
		local jumped = DeckMath.reanchor(
			braked,
			0.2,
			change(Verb.JumpFwd, { beats = BEATS, size = 2, quantize = true, duration = 100 })
		)
		expect(jumped.braked == false and not jumped.playing, "the jump left the deck braked")
	end
)

test("a held jog refuses the grid verbs (a loop or a jump would leave the hold)", function()
	local held = deck({ held = true })
	local verbs: { MixNames.VerbName } = { Verb.Loop, Verb.LoopHalve, Verb.LoopDouble, Verb.JumpBack, Verb.JumpFwd }
	for _, verb in verbs do
		local same, why = DeckMath.reanchor(held, 0, change(verb, { beats = BEATS, size = 4 }))
		expect(same == held and why ~= nil, verb)
	end
end)

test("a quantized hot cue recall lands on the beat nearest the pad; an unquantized one lands on the pad", function()
	local d = deck({ hotCues = { [1] = 2.3 } })
	local snapped = DeckMath.reanchor(d, 0, change(Verb.HotCueJump, { pad = 1, beats = BEATS, quantize = true }))
	local exact = DeckMath.reanchor(d, 0, change(Verb.HotCueJump, { pad = 1, beats = BEATS }))
	expect(near(snapped.pos, 2.5) and near(exact.pos, 2.3))
end)

test("loopCount names the loop pad an active loop belongs to, and nothing for no loop or a foreign one", function()
	local short = DeckMath.reanchor(
		deck({ playing = true, anchor = 0, pos = 1.2 }),
		0,
		change(Verb.Loop4, { beats = BEATS })
	).loop
	local long = DeckMath.reanchor(deck({ pos = 1.3, playing = true }), 0, change(Verb.Loop8, { beats = BEATS })).loop
	expect(DeckMath.loopCount(short, BEATS) == MixConfig.Loop.Short, "a LOOP 4 loop is not Short")
	expect(DeckMath.loopCount(long, BEATS) == MixConfig.Loop.Long, "a LOOP 8 loop is not Long")
	expect(DeckMath.loopCount(nil, BEATS) == nil, "no loop lit a pad")
	expect(DeckMath.loopCount({ start = 1, length = 0.3 }, BEATS) == nil, "a loop of neither length lit a pad")
	-- failure caught: both loop pads lit at once, or a pad lit with no loop
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
