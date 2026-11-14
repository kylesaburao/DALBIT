--!strict
-- Offline test of the show deck rule (DalbitMix/MixShowDeck.luau). Each test names the failure it catches; every threshold is read
-- from MixConfig or MixShowDeck.Config. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_deck.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. Two decks play a synthetic track (a beat
-- every half second, a bar line every MixConfig.Takeback.BeatsPerBar beats from beat 0) as real DeckStates and ChannelStates
-- through MixShowDeck.deckInput, so the bass, the EQ, the faders, the crossfader, the loop and the tempo are the real ones; a
-- scenario sets the mix at each sample on the judge's own interval.
local DeckMath = require("../DeckMath")
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixShowDeck = require("../MixShowDeck")
local MixState = require("../MixState")

local Deck, Verb = MixNames.Deck, MixNames.Verb
local Phase, Kind = MixShowDeck.Phase, MixShowDeck.Kind
type DeckState = MixState.DeckState
type ChannelState = MixState.ChannelState
type Change = MixShowDeck.Change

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

local EPS = 1e-6
local SPACING = 0.5 -- seconds a beat
local BEATS = 400
local BAR = MixConfig.Takeback.BeatsPerBar
local DT = MixConfig.Judge.SampleSeconds
local HOLD = MixShowDeck.Config.HoldBeats
local RANGE = MixConfig.Tempo.Range
local RMS, BASS, MID, HIGH = 0.8, 0.8, 0.5, 0.5
local KICK, GAP = 0.9, 0.3 -- the kick-for-kick curves' loud and quiet samples
local FLAT = MixConfig.Defaults.Knob
local OPEN = MixConfig.Defaults.Fader
local CENTRE = MixConfig.Defaults.Crossfader
local KILL = 0
local OFF_GRID = 37.3 -- song seconds: a start between beats, so a downbeat is found and not assumed

local function flat(value: number): MixBeat.Curve
	return { hop = 1, start = 0, values = { value, value } }
end
-- a track with a beat every SPACING from song second 0, the first knot beat number firstBeat and a bar line on beat firstBar
local function trackOf(bass: MixBeat.Curve, firstBeat: number, firstBar: number): MixBeat.Track
	local beats = {}
	for i = 1, BEATS do
		beats[i] = (i - 1) * SPACING
	end
	return {
		beats = beats,
		firstBeat = firstBeat,
		phrases = { firstBar },
		curves = { rms = flat(RMS), bass = bass, mid = flat(MID), high = flat(HIGH) },
	}
end
-- a bass curve that alternates loud and quiet every sample, starting loud when `first`
local function kicks(first: boolean): MixBeat.Curve
	local values = {}
	for i = 1, BEATS * 2 do
		values[i] = if (i % 2 == 1) == first then KICK else GAP
	end
	return { hop = DT, start = 0, values = values }
end
local TRACK = trackOf(flat(BASS), 0, 0)
-- the grid numbered from beat 3 with bar lines on beat 5 (song seconds 1, 3, 5 ...): bar lines read from the grid, not song zero
local SHIFTED = trackOf(flat(BASS), 3, 5)

local function deck(pos: number, tempo: number): DeckState
	local d = table.clone(MixState.empty().decks[Deck.A])
	d.playing, d.pos, d.anchor, d.tempo = true, pos, 0, tempo
	return d
end
local function channel(low: number, fader: number): ChannelState
	return { low = low, mid = FLAT, high = FLAT, filter = FLAT, fader = fader }
end
local function sweep(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

type Mix = {
	a: DeckState,
	b: DeckState,
	chA: ChannelState,
	chB: ChannelState,
	cross: number,
	trackA: MixBeat.Track,
	trackB: MixBeat.Track,
}
local function mix(a: DeckState, b: DeckState, chA: ChannelState, chB: ChannelState, cross: number): Mix
	return { a = a, b = b, chA = chA, chB = chB, cross = cross, trackA = TRACK, trackB = TRACK }
end
type Logged = { t: number, change: Change }

-- Runs the scenario from 0 to `last` seconds on the judge's interval; returns every change with its sample time.
local function run(scenario: (number) -> Mix, last: number): { Logged }
	local state = MixShowDeck.new()
	local log: { Logged } = {}
	for i = 0, math.floor(last / DT) do
		local t = i * DT
		local m = scenario(t)
		local decks = {
			[Deck.A] = MixShowDeck.deckInput(Deck.A, m.a, m.trackA, m.chA, m.cross, t),
			[Deck.B] = MixShowDeck.deckInput(Deck.B, m.b, m.trackB, m.chB, m.cross, t),
		}
		local change
		state, change = MixShowDeck.step(state, { now = t, decks = decks })
		if change ~= nil then
			table.insert(log, { t = t, change = change })
		end
	end
	return log
end

-- The log is A at once at 0, then one switch to B; returns that switch.
local function oneSwitchToB(log: { Logged }): Logged
	expect(#log == 2, "expected 2 changes, got " .. #log)
	expect(
		log[1].t == 0 and log[1].change.showDeck == Deck.A and log[1].change.showAt == 0,
		"A is the show deck at once"
	)
	expect(log[2].change.showDeck == Deck.B, "the switch is to B")
	return log[2]
end

-- The switch was set at the incoming deck's next bar line: ahead of the sample by at most one bar at its speed, on its grid.
local function onNextDownbeat(switch: Logged, incoming: DeckState, track: MixBeat.Track)
	local speed = DeckMath.speed(incoming)
	local ahead = switch.change.showAt - switch.t
	expect(ahead >= -EPS and ahead <= BAR * SPACING / speed + EPS, "ShowAt is within one bar: " .. ahead)
	local bar = MixBeat.phrasePosition(track, DeckMath.position(incoming, switch.change.showAt), BAR)
	expect(bar < EPS or BAR - bar < EPS, "ShowAt lands on the incoming deck's bar line: " .. bar)
end

-- The switch waited HOLD of the incoming deck's beats after it took the bass at `from`, and no more than one sample longer.
local function heldFrom(switch: Logged, from: number, incoming: DeckState)
	local hold = HOLD * SPACING / DeckMath.speed(incoming)
	local waited = switch.t - from
	expect(waited >= hold - EPS and waited < hold + 2 * DT, "the switch waited one beat: " .. waited)
end

test("every phase handles every event kind (a missing pair errors at run time)", function()
	local phases: { [string]: string }, kinds: { [string]: string } = Phase, Kind
	for _, phase in phases do
		for _, kind in kinds do
			expect(MixShowDeck.handles(phase, kind), phase .. " " .. kind)
		end
	end
end)

test("a channel-fader blend switches to B once (catches the fader left out of the bass)", function()
	local a, b = deck(0, 0), deck(OFF_GRID, 0)
	local log = run(function(t)
		return mix(a, b, channel(FLAT, OPEN * (1 - sweep(t, 8, 16))), channel(FLAT, OPEN * sweep(t, 4, 12)), CENTRE)
	end, 20)
	local switch = oneSwitchToB(log)
	heldFrom(switch, 10, b) -- the faders cross at 10 s
	onNextDownbeat(switch, b, TRACK)
end)

test("a crossfader blend switches to B once (catches the crossfader gain left out of the bass)", function()
	local a, b = deck(0, 0), deck(OFF_GRID, 0)
	local log = run(function(t)
		return mix(a, b, channel(FLAT, OPEN), channel(FLAT, OPEN), sweep(t, 4, 12))
	end, 16)
	local switch = oneSwitchToB(log)
	heldFrom(switch, 8, b) -- the equal-power gains cross at the centre, 8 s
	onNextDownbeat(switch, b, TRACK)
end)

test(
	"an EQ bass swap switches at the swap, not at the louder full level (catches comparing levels over bass)",
	function()
		local a, b = deck(0, 0), deck(OFF_GRID, 0)
		local swap = 8
		local log = run(function(t)
			local swapped = t >= swap
			-- B is the louder deck in full level all along (fader open, A's at half) but has no bass until the swap
			return mix(
				a,
				b,
				channel(if swapped then KILL else FLAT, 0.5),
				channel(if swapped then FLAT else KILL, OPEN),
				CENTRE
			)
		end, 14)
		local switch = oneSwitchToB(log)
		heldFrom(switch, swap, b)
		onNextDownbeat(switch, b, TRACK)
	end
)

test("with the bass killed on both decks the full level decides (catches no deck leading without bass)", function()
	local a, b = deck(0, 0), deck(OFF_GRID, 0)
	local cross = 8
	local scenario = function(t: number): Mix
		local later = t >= cross
		return mix(a, b, channel(KILL, if later then 0.6 else OPEN), channel(KILL, if later then OPEN else 0.6), CENTRE)
	end
	local probe = MixShowDeck.deckInput(Deck.B, b, TRACK, scenario(0).chB, CENTRE, 0)
	expect(probe.bass == 0 and probe.level > MixConfig.Silence.Audible, "the scenario kills the bass and stays audible")
	local switch = oneSwitchToB(run(scenario, 14))
	heldFrom(switch, cross, b)
	onNextDownbeat(switch, b, TRACK)
end)

test("a loop on the show deck is no switch (catches a position jump read as a stop or a track change)", function()
	local a, b = deck(0, 0), deck(OFF_GRID, 0)
	local loopAt = 5.1
	local looped = DeckMath.reanchor(
		a,
		loopAt,
		{ verb = Verb.Loop, beats = TRACK.beats, size = MixConfig.Grid.DefaultSize, quantize = true }
	)
	expect(looped.loop ~= nil, "the loop is set")
	local log = run(function(t)
		return mix(if t >= loopAt then looped else a, b, channel(FLAT, OPEN), channel(FLAT, 0.5), CENTRE)
	end, 20)
	expect(#log == 1 and log[1].change.showDeck == Deck.A, "A only, at once")
end)

test(
	"a stop of the show deck switches at once, and a stop of both to none (catches waiting for a beat on a lost deck)",
	function()
		local a, b = deck(0, 0), deck(OFF_GRID, 0)
		local stopA, stopB = 6, 10
		local pausedA = DeckMath.reanchor(a, stopA, { verb = Verb.Pause })
		local pausedB = DeckMath.reanchor(b, stopB, { verb = Verb.Pause })
		local log = run(function(t)
			return mix(
				if t >= stopA then pausedA else a,
				if t >= stopB then pausedB else b,
				channel(FLAT, OPEN),
				channel(FLAT, 0.5),
				CENTRE
			)
		end, 12)
		expect(#log == 3, "A, then B, then none: " .. #log)
		expect(log[2].t == stopA and log[2].change.showDeck == Deck.B and log[2].change.showAt == stopA, "B at once")
		expect(log[3].t == stopB and log[3].change.showDeck == nil and log[3].change.showAt == stopB, "none at once")
	end
)

test("a kick-for-kick overlap does not flicker (catches a switch without the one-beat hold)", function()
	local a, b = deck(0, 0), deck(0, 0)
	local m = mix(a, b, channel(FLAT, OPEN), channel(FLAT, OPEN), CENTRE)
	m.trackA, m.trackB = trackOf(kicks(true), 0, 0), trackOf(kicks(false), 0, 0)
	local log = run(function()
		return m
	end, 16)
	expect(#log == 1 and log[1].change.showDeck == Deck.A, "A only, at once: " .. #log)
end)

test("no show deck takes the leading deck at once (catches Dark ignoring a Lead)", function()
	local state, change = MixShowDeck.transition(
		MixShowDeck.new(),
		{ kind = Kind.Lead, now = 1, deck = Deck.B, beatSeconds = nil, downbeatAt = nil }
	)
	expect(state.phase == Phase.Showing and state.deck == Deck.B, "Showing B")
	expect(change ~= nil and change.showDeck == Deck.B and change.showAt == 1, "B at once")
end)

-- An EQ swap to B at SWAP, B's bar line just behind it when the switch is set (so ShowAt is most of a bar ahead), and deck
-- `stopped` paused at `stopAt`.
local SWAP = 8
local function swapThenStop(stopped: string, stopAt: number): { Logged }
	local setAt = SWAP + HOLD * SPACING
	local a, b = deck(0, 0), deck(BAR * SPACING * 10 + 0.1 - setAt, 0)
	local paused = DeckMath.reanchor(if stopped == Deck.A then a else b, stopAt, { verb = Verb.Pause })
	return run(function(t)
		local swapped, stop = t >= SWAP, t >= stopAt
		return mix(
			if stop and stopped == Deck.A then paused else a,
			if stop and stopped == Deck.B then paused else b,
			channel(if swapped then KILL else FLAT, OPEN),
			channel(if swapped then FLAT else KILL, OPEN),
			CENTRE
		)
	end, 14)
end

test(
	"a lit deck lost while a switch rises or waits switches at once (catches a stopped deck lit until the downbeat)",
	function()
		-- Rising: A stops a sample after B took the bass, before the hold ends: B at once
		local rising = swapThenStop(Deck.A, SWAP + DT)
		expect(
			#rising == 2 and rising[2].change.showDeck == Deck.B and rising[2].change.showAt == SWAP + DT,
			"rising: B at once"
		)
		-- Pending: the switch is set with ShowAt ahead; A (still lit) stops before it: B at once
		local stopAt = SWAP + HOLD * SPACING + 2 * DT
		local lit = swapThenStop(Deck.A, stopAt)
		expect(#lit == 3 and lit[2].change.showDeck == Deck.B and lit[2].change.showAt > stopAt, "pending: set ahead")
		expect(
			lit[3].t == stopAt and lit[3].change.showDeck == Deck.B and lit[3].change.showAt == stopAt,
			"pending: B at once"
		)
		-- Pending: the incoming deck stops before ShowAt: back to A at once
		local incoming = swapThenStop(Deck.B, stopAt)
		expect(#incoming == 3 and incoming[2].change.showAt > stopAt, "pending: set ahead")
		expect(incoming[3].change.showDeck == Deck.A and incoming[3].change.showAt == stopAt, "pending: A at once")
	end
)

for _, sign in { 1, -1 } do
	local percent = string.format("%+d%%", math.round(sign * RANGE * 100))
	test(
		`the switch lands on the incoming deck's next downbeat at {percent} tempo (catches the grid read at x1 speed)`,
		function()
			local a, b = deck(0, 0), deck(OFF_GRID, sign * RANGE)
			local swap = 8.1
			local log = run(function(t)
				local swapped = t >= swap
				local m = mix(
					a,
					b,
					channel(if swapped then KILL else FLAT, OPEN),
					channel(if swapped then FLAT else KILL, OPEN),
					CENTRE
				)
				m.trackB = SHIFTED
				return m
			end, 14)
			local switch = oneSwitchToB(log)
			heldFrom(switch, math.ceil(swap / DT) * DT, b)
			onNextDownbeat(switch, b, SHIFTED)
		end
	)
end

test("a published switch seeds its phase (catches a seeded state lit unlike the published values)", function()
	local pending = MixShowDeck.seeded(Deck.B, 20, 15)
	expect(pending.phase == Phase.Pending and pending.deck == Deck.B, "B ahead: Pending B")
	expect(pending.at == 20 and pending.from == Deck.A, "landing at ShowAt, A lit until then")
	local landed = MixShowDeck.seeded(Deck.B, 20, 20)
	expect(landed.phase == Phase.Showing and landed.deck == Deck.B and landed.at == nil, "B landed: Showing B")
	expect(MixShowDeck.seeded(Deck.A, nil, 5).phase == Phase.Showing, "no ShowAt: Showing")
	local junks: { unknown } = { MixNames.Encoding.NoDeck, "C", true }
	for _, junk in junks do
		local dark = MixShowDeck.seeded(junk, 20, 15)
		expect(dark.phase == Phase.Dark and dark.deck == nil, "Dark for " .. tostring(junk))
	end
	expect(MixShowDeck.seeded(nil, 20, 15).phase == Phase.Dark, "Dark for nothing published")
	for _, now in { 15, 20, 25 } do
		local seeded = MixShowDeck.seeded(Deck.B, 20, now)
		local lit = if seeded.phase == Phase.Pending then seeded.from else seeded.deck
		expect(lit == MixShowDeck.litAt(Deck.B, 20, now), "lit as litAt at " .. now)
	end
end)

test(
	"a quiet passage keeps its deck lit and a fader at the floor or a crossfader cut does not (catches loudness gating)",
	function()
		local quiet = trackOf(flat(0), 0, 0)
		quiet.curves = { rms = flat(0), bass = flat(0), mid = flat(0), high = flat(0) }
		local a, b = deck(0, 0), deck(0, 0)
		local m = mix(a, b, channel(FLAT, OPEN), channel(FLAT, 0), CENTRE)
		m.trackA, m.trackB = quiet, quiet
		local log = run(function()
			return m
		end, 6)
		expect(#log == 1 and log[1].change.showDeck == Deck.A, "A stays lit through silence in its curves: " .. #log)
		local cut = mix(a, b, channel(FLAT, OPEN), channel(FLAT, OPEN), 1)
		cut.trackA, cut.trackB = quiet, quiet
		local cutLog = run(function()
			return cut
		end, 6)
		expect(#cutLog == 1 and cutLog[1].change.showDeck == Deck.B, "the crossfader cuts A, so B is lit")
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("mix_show_deck: " .. table.concat(failed, ", "))
end
