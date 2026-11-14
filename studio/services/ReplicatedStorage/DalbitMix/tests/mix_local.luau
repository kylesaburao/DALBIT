--!strict
-- Offline test of the DJ's local layer (DalbitMix/MixLocal.luau): every DJ control applies at once with no server reply (each
-- case presses or sets once over a published state that then stays the same, and checks the merge and the audio targets the
-- engine plays from it), two presses inside one round trip both act, the echo's drop rule in either arrival order, and every
-- mirrored refusal. The reconcile against the server's own request path is tests/mix_local_reconcile.luau under
-- ServerScriptService's DalbitMix. Each test names the failure it catches; every tuning value is read from MixConfig. Run from
-- the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_local.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local MixAudioRules = require("../MixAudioRules")
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixJudge = require("../MixJudge")
local MixLocal = require("../MixLocal")
local MixNames = require("../MixNames")
local MixPanelInputRules = require("../MixPanelInputRules")
local MixState = require("../MixState")

local Control, Deck, Encoding, Field, Verb =
	MixNames.Control, MixNames.Deck, MixNames.Encoding, MixNames.Field, MixNames.Verb
local Rules = MixPanelInputRules
local Refusal = MixLocal.Refusal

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

local DJ, STRANGER = 11, 33
local BEATS, LEVEL = 600, 0.8
local T0 = 100 -- the published decks' anchor
local AT = T0 + 5 -- the press time of a first press
local GAP = 0.05 -- between two presses inside one round trip
local LOOP_SHORT = MixConfig.Grid.DefaultSize
local LOOP_LONG = MixConfig.Grid.Sizes[#MixConfig.Grid.Sizes - 1] -- a size longer than the default
local POS_A = 10 -- deck A's song position at T0
local SPACING_A = 0.5 -- deck A's track t1: a beat every half second

local function trackOf(spacing: number): MixJudge.TrackInfo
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
local TRACKS: { [string]: MixJudge.TrackInfo } = {
	t1 = trackOf(SPACING_A), -- 120 BPM
	t2 = trackOf(60 / 126), -- 126 BPM: SYNC to t1 fits
	t4 = trackOf(0.4), -- 150 BPM: no SYNC multiplier fits t1
}

type Patch = { capEndsAt: number?, hype: boolean?, nextDj: { [string]: boolean }? }
local function ctxOf(patch: Patch): MixLocal.Context
	return {
		userId = DJ,
		trackOf = function(key: string): MixJudge.TrackInfo?
			return TRACKS[key]
		end,
		nextDj = if patch.nextDj ~= nil then patch.nextDj else {},
		capEndsAt = patch.capEndsAt,
		hype = if patch.hype ~= nil then patch.hype else true,
	}
end
local CTX = ctxOf({})

-- deck A plays t1 from POS_A at T0, deck B holds t2 paused at 0; the DJ owns both
local function published(): MixState.MixState
	local s = MixState.empty()
	local a, b = s.decks[Deck.A], s.decks[Deck.B]
	a.track, a.playing, a.anchor, a.pos, a.owner = "t1", true, T0, POS_A, DJ
	b.track, b.anchor, b.owner = "t2", T0, DJ
	return s
end
local function durations(): { [string]: number }
	return { [Deck.A] = TRACKS.t1.duration, [Deck.B] = TRACKS.t2.duration }
end
local function noFlags(): MixLocal.Flags
	local out: MixLocal.Flags = {}
	for _, id in Deck.Ids do
		out[id] = { loadAgainUntil = 0, syncRefusedAt = 0 }
	end
	return out
end

local function pressed(
	l: MixLocal.Local,
	wire: MixLocal.Wire,
	pub: MixState.MixState,
	now: number,
	ctx: MixLocal.Context?
): MixLocal.Wire
	local sent, why = MixLocal.press(l, wire, pub, ctx or CTX, now)
	expect(sent ~= nil, "refused: " .. tostring(why))
	return sent :: MixLocal.Wire
end
-- the LOOP pad's request at a size (the shared SIZE, QUANTIZE on)
local function loopRequest(id: string, size: number, at: number): MixLocal.Wire
	return Rules.grid(Verb.Loop, id, { size = size, quantize = true }, at)
end
-- the first press of a case's verb: LOOP at the short size, any other a pad's
local function firstRequest(verb: string, id: string, at: number): MixLocal.Wire
	if verb == Verb.Loop then
		return loopRequest(id, LOOP_SHORT, at)
	end
	return Rules.pad(verb, id, 1, at)
end
local function refused(
	l: MixLocal.Local,
	wire: MixLocal.Wire,
	pub: MixState.MixState,
	now: number,
	ctx: MixLocal.Context?
): string
	local sent, why = MixLocal.press(l, wire, pub, ctx or CTX, now)
	expect(sent == nil and why ~= nil, "a press the server refuses was kept")
	return why :: string
end
local function merged(l: MixLocal.Local, pub: MixState.MixState, now: number): MixState.MixState
	return MixLocal.merge(l, pub, CTX, now)
end

local function sameDeck(a: MixState.DeckState, b: MixState.DeckState): boolean
	if a.track ~= b.track or a.playing ~= b.playing or a.preview ~= b.preview or a.owner ~= b.owner then
		return false
	end
	if not (near(a.anchor, b.anchor) and near(a.pos, b.pos) and near(a.tempo, b.tempo)) then
		return false
	end
	if a.held ~= b.held or a.resume ~= b.resume or a.scrubSerial ~= b.scrubSerial or a.scrubKind ~= b.scrubKind then
		return false
	end
	if a.nudge ~= b.nudge or not near(a.cue, b.cue) then
		return false
	end
	for pad = 1, MixConfig.HotCue.Count do
		local x, y = a.hotCues[pad], b.hotCues[pad]
		if (x == nil) ~= (y == nil) or (x ~= nil and y ~= nil and not near(x, y)) then
			return false
		end
	end
	if (a.loop == nil) ~= (b.loop == nil) then
		return false
	end
	local la, lb = a.loop, b.loop
	return la == nil or lb == nil or (near(la.start, lb.start) and near(la.length, lb.length))
end
local function sameState(a: MixState.MixState, b: MixState.MixState): boolean
	for _, id in Deck.Ids do
		if not sameDeck(a.decks[id], b.decks[id]) then
			return false
		end
		for _, control in Control.Ids do
			local key = MixState.encode(a)[MixNames.Attr.key(id, control)]
			if key ~= MixState.encode(b)[MixNames.Attr.key(id, control)] then
				return false
			end
		end
	end
	return a.crossfader == b.crossfader and a.crossOwner == b.crossOwner
end

-- every control applies with no server reply ------------------------------------------------------------------------------

test("PLAY plays deck B at once from the press time (the DJ would hear the start one round trip late)", function()
	local l, pub = MixLocal.new(), published()
	local sent = pressed(l, Rules.press(Verb.Play, Deck.B, AT), pub, AT)
	expect(sent[Field.Seq] == 1, "the first press is not numbered 1")
	local deck = merged(l, pub, AT).decks[Deck.B]
	expect(deck.playing and deck.anchor == AT and deck.pos == 0, "deck B did not play from the press")
	local target = MixAudioRules.targets(merged(l, pub, AT + 1), AT + 1, durations())[Deck.B]
	expect(
		target.playing and near(target.position, DeckMath.speed(deck)),
		"the engine's target does not run from the press"
	)
end)

test("PAUSE stops deck A at its position at the press (the DJ would hear it play on)", function()
	local l, pub = MixLocal.new(), published()
	pressed(l, Rules.press(Verb.Pause, Deck.A, AT), pub, AT)
	local target = MixAudioRules.targets(merged(l, pub, AT + 1), AT + 1, durations())[Deck.A]
	expect(not target.playing and near(target.position, POS_A + (AT - T0)), "deck A did not stop where it was pressed")
end)

test("CUE sets the cue on a paused deck, returns a playing one, CueHold previews and CueRelease returns", function()
	local l, pub = MixLocal.new(), published()
	pressed(l, Rules.press(Verb.Cue, Deck.A, AT), pub, AT)
	local a = merged(l, pub, AT).decks[Deck.A]
	expect(not a.playing and a.pos == 0, "CUE on a playing deck did not return to the cue and stop")
	local b0 = published()
	b0.decks[Deck.B].pos = 3
	local lb = MixLocal.new()
	pressed(lb, Rules.press(Verb.Cue, Deck.B, AT), b0, AT)
	expect(merged(lb, b0, AT).decks[Deck.B].cue == 3, "CUE on a paused deck did not set the cue")
	pressed(lb, Rules.press(Verb.CueHold, Deck.B, AT + GAP), b0, AT + GAP)
	local held = merged(lb, b0, AT + GAP).decks[Deck.B]
	expect(held.playing and held.preview and held.pos == 3, "CueHold did not preview from the cue")
	pressed(lb, Rules.press(Verb.CueRelease, Deck.B, AT + 2 * GAP), b0, AT + 2 * GAP)
	local back = merged(lb, b0, AT + 2 * GAP).decks[Deck.B]
	expect(not back.playing and not back.preview and back.pos == 3, "CueRelease did not return to the cue")
end)

test("hot cues set, jump and clear at once (clear only on a paused deck)", function()
	local l, pub = MixLocal.new(), published()
	pressed(l, Rules.pad(Verb.HotCueSet, Deck.A, 1, AT), pub, AT)
	local set = merged(l, pub, AT).decks[Deck.A]
	expect(near(set.hotCues[1], POS_A + (AT - T0)), "HotCueSet did not store the playhead")
	pressed(l, Rules.pad(Verb.HotCueJump, Deck.A, 1, AT + 1), pub, AT + 1)
	local jumped = merged(l, pub, AT + 1).decks[Deck.A]
	expect(near(jumped.pos, set.hotCues[1]) and jumped.anchor == AT + 1, "HotCueJump did not move the playhead")
	pressed(l, Rules.press(Verb.Pause, Deck.A, AT + 2), pub, AT + 2)
	pressed(l, Rules.pad(Verb.HotCueClear, Deck.A, 1, AT + 3), pub, AT + 3)
	expect(merged(l, pub, AT + 3).decks[Deck.A].hotCues[1] == nil, "HotCueClear on a paused deck kept the pad")
end)

test(
	"SYNC sets deck B's tempo through DeckMath.syncTempo, and a pair with none flashes SyncRefusedAt locally",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.press(Verb.Sync, Deck.B, AT), pub, AT)
		local a = pub.decks[Deck.A]
		local want =
			DeckMath.syncTempo(MixBeat.bpmOf(TRACKS.t2.analysis), MixBeat.bpmOf(TRACKS.t1.analysis), a) :: number
		expect(near(merged(l, pub, AT).decks[Deck.B].tempo, want), "SYNC did not take the shared rule's tempo")
		local none = published()
		none.decks[Deck.B].track = "t4"
		local ln = MixLocal.new()
		pressed(ln, Rules.press(Verb.Sync, Deck.B, AT), none, AT)
		expect(merged(ln, none, AT).decks[Deck.B].tempo == none.decks[Deck.B].tempo, "a SYNC with no tempo changed it")
		expect(MixLocal.flags(ln, noFlags())[Deck.B].syncRefusedAt == AT, "a SYNC with no tempo did not flash")
	end
)

test(
	"the tempo fader and a fine step change the target's speed at once (the DJ would hear the old speed a round trip)",
	function()
		local l, pub = MixLocal.new(), published()
		local value = MixConfig.Tempo.Range / 2
		expect(MixLocal.set(l, Rules.tempo(Deck.A, value, AT), pub, CTX, AT) == nil, "the fader was refused")
		local target = MixAudioRules.targets(merged(l, pub, AT), AT, durations())[Deck.A]
		expect(near(target.speed, 1 + value), "the fader's value is not the target's speed")
		local step = DeckMath.stepTempo(merged(l, pub, AT).decks[Deck.A].tempo, 1, MixConfig.Tempo.TouchStep)
		pressed(l, Rules.tempo(Deck.A, step, AT + GAP), pub, AT + GAP)
		expect(near(MixAudioRules.targets(merged(l, pub, AT + GAP), AT + GAP, durations())[Deck.A].speed, 1 + step))
		expect(
			MixLocal.stamp(l, MixNames.controlKey(Verb.Tempo, Deck.A, nil)) == nil,
			"the step left the older fader value to send"
		)
	end
)

test(
	"NudgeUp, NudgeDown and NudgeRelease bend at once, and a held nudge lets go at nudgeEndsAt with no press",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.press(Verb.NudgeUp, Deck.A, AT), pub, AT)
		expect(merged(l, pub, AT).decks[Deck.A].nudge == 1, "NudgeUp did not bend")
		local endsAt = DeckMath.nudgeEndsAt(merged(l, pub, AT).decks[Deck.A]) :: number
		local late = merged(l, pub, endsAt + 1).decks[Deck.A]
		expect(late.nudge == 0 and late.anchor == endsAt, "a held nudge was not released at nudgeEndsAt")
		pressed(l, Rules.press(Verb.NudgeDown, Deck.A, AT + GAP), pub, AT + GAP)
		expect(merged(l, pub, AT + GAP).decks[Deck.A].nudge == -1, "NudgeDown did not bend")
		pressed(l, Rules.press(Verb.NudgeRelease, Deck.A, AT + 2 * GAP), pub, AT + 2 * GAP)
		expect(merged(l, pub, AT + 2 * GAP).decks[Deck.A].nudge == 0, "NudgeRelease did not let go")
	end
)

test("LOOP at a short and a long size wraps the position inside its beats at once, and the exit plays on", function()
	local cases: { { beats: number } } = {
		{ beats = LOOP_SHORT },
		{ beats = LOOP_LONG },
	}
	for _, case in cases do
		local l, pub = MixLocal.new(), published()
		pressed(l, loopRequest(Deck.A, case.beats, AT), pub, AT)
		local deck = merged(l, pub, AT).decks[Deck.A]
		local loop = deck.loop :: MixState.Loop
		expect(loop ~= nil and near(loop.length, case.beats * SPACING_A), "the loop is not its beats long")
		local later = AT + loop.length * 3
		local pos = MixAudioRules.targets(merged(l, pub, later), later, durations())[Deck.A].position
		expect(pos >= loop.start and pos < loop.start + loop.length, "the position left the loop")
		pressed(l, Rules.press(Verb.LoopExit, Deck.A, later), pub, later)
		expect(merged(l, pub, later).decks[Deck.A].loop == nil, "LoopExit kept the loop")
	end
end)

test(
	"LOW, MID, HIGH, FILTER and each channel fader change the target at once; the crossfader each deck's gain",
	function()
		local l, pub = MixLocal.new(), published()
		for _, id in Deck.Ids do
			for _, control in Control.Ids do
				expect(MixLocal.set(l, Rules.channel(id, control, 0.2), pub, CTX, AT) == nil, control .. " was refused")
			end
		end
		expect(MixLocal.set(l, Rules.crossfader(1), pub, CTX, AT) == nil, "the crossfader was refused")
		local targets = MixAudioRules.targets(merged(l, pub, AT), AT, durations())
		for _, id in Deck.Ids do
			local t = targets[id]
			expect(near(t.eq.lowDb, DeckMath.eqDb(0.2)) and near(t.eq.midDb, DeckMath.eqDb(0.2)), "EQ")
			expect(near(t.eq.highDb, DeckMath.eqDb(0.2)) and not t.lowpass.bypass, "HIGH or FILTER")
			expect(t.fader == 0.2, "the channel fader")
		end
		local gainA, gainB = DeckMath.crossfaderGains(1)
		expect(near(targets[Deck.A].crossGain, gainA) and near(targets[Deck.B].crossGain, gainB), "the crossfader")
		expect(merged(l, pub, AT).crossOwner == DJ, "the crossfader's mover is not the DJ")
		expect(MixLocal.pending(l) == 2 * #Control.Ids + 1, "the unsent values are not all held")
		local sent = MixLocal.stamp(l, MixNames.controlKey(Verb.Crossfader, nil, nil)) :: MixLocal.Wire
		expect(
			sent ~= nil and sent[Field.Value] == 1 and sent[Field.Seq] == 1,
			"the throttled send did not number the value"
		)
	end
)

test(
	"LOAD loads an inaudible deck at once; on an audible deck it arms LOAD AGAIN and the same track's second press loads",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.load(Deck.B, "t4", AT), pub, AT)
		local b = merged(l, pub, AT).decks[Deck.B]
		expect(b.track == "t4" and b.anchor == AT and b.pos == 0, "LOAD onto a paused deck did not load at the press")
		pressed(l, Rules.load(Deck.A, "t2", AT), pub, AT)
		expect(merged(l, pub, AT).decks[Deck.A].track == "t1", "LOAD over an audible deck replaced it at once")
		local until1 = MixLocal.flags(l, noFlags())[Deck.A].loadAgainUntil
		expect(until1 == AT + MixConfig.Load.ReplaceSeconds, "LOAD AGAIN was not armed locally")
		local again = AT + MixConfig.Load.ReplaceSeconds / 2
		pressed(l, Rules.load(Deck.A, "t2", again), pub, again)
		expect(merged(l, pub, again).decks[Deck.A].track == "t2", "the second press inside the arm did not load")
		expect(MixLocal.flags(l, noFlags())[Deck.A].loadAgainUntil == 0, "the load left LOAD AGAIN showing")
	end
)

test("HYPE records its press time and changes no state", function()
	local l, pub = MixLocal.new(), published()
	pressed(l, Rules.plain(Verb.Hype), pub, AT)
	expect(MixLocal.hypedAt(l) == AT and sameState(merged(l, pub, AT), pub), "HYPE changed the state or kept no time")
end)

-- two presses inside one round trip both act ------------------------------------------------------------------------------

test(
	"two presses inside one round trip both act: PLAY then PAUSE, two fine steps, a pad set then its jump, a loop then exit",
	function()
		local l, pub = MixLocal.new(), published()
		local t = AT
		local function deckB(): MixState.DeckState
			return merged(l, pub, t).decks[Deck.B]
		end
		pressed(l, Rules.press(Rules.playVerb(deckB().playing), Deck.B, t), pub, t)
		t += GAP
		expect(Rules.playVerb(deckB().playing) == Verb.Pause, "the second press would PLAY again")
		pressed(l, Rules.press(Rules.playVerb(deckB().playing), Deck.B, t), pub, t)
		expect(not deckB().playing, "PLAY then PAUSE left the deck playing")
		for _ = 1, 2 do
			t += GAP
			pressed(l, Rules.tempo(Deck.B, DeckMath.stepTempo(deckB().tempo, 1, MixConfig.Tempo.TouchStep), t), pub, t)
		end
		expect(near(deckB().tempo, 2 * MixConfig.Tempo.TouchStep), "two fine steps stepped once")
		t += GAP
		pressed(l, Rules.pad(Rules.padVerb(deckB().hotCues[2] ~= nil, deckB().playing, false), Deck.B, 2, t), pub, t)
		expect(
			Rules.padVerb(deckB().hotCues[2] ~= nil, deckB().playing, false) == Verb.HotCueJump,
			"the pad would set again"
		)
		t += GAP
		local loopPress = function(): MixLocal.Wire
			return if deckB().loop ~= nil
				then Rules.press(Verb.LoopExit, Deck.B, t)
				else loopRequest(Deck.B, LOOP_SHORT, t)
		end
		pressed(l, loopPress(), pub, t)
		t += GAP
		expect(deckB().loop ~= nil, "the second LOOP would loop again")
		pressed(l, loopPress(), pub, t)
		expect(deckB().loop == nil, "LOOP then its exit left the loop")
	end
)

-- the echo --------------------------------------------------------------------------------------------------------------------

-- the published state as the server leaves it after the kept presses: the merge, which the reconcile suite proves equal
local function served(l: MixLocal.Local, pub: MixState.MixState, now: number): MixState.MixState
	local s, why = MixState.decode(MixState.encode(merged(l, pub, now)))
	expect(s ~= nil, tostring(why))
	local out = s :: MixState.MixState
	out.louder = pub.louder
	return out
end

-- the server's echo of DJ's presses up to seq, with parked, at a state revision the client has already seen (REV)
local REV = 7
local function echoed(l: MixLocal.Local, seq: number, parked: number): boolean
	return MixLocal.echo(l, { seq = seq, rev = REV, parked = parked }, REV)
end

test(
	"an echo at or past a press drops it and the merge is the published state; one below a later press keeps it",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.press(Verb.Pause, Deck.A, AT), pub, AT)
		pressed(l, Rules.press(Verb.Play, Deck.B, AT + GAP), pub, AT + GAP)
		expect(echoed(l, 1, Encoding.NoSeq), "the echo dropped nothing")
		expect(MixLocal.pending(l) == 1 and merged(l, pub, AT + GAP).decks[Deck.B].playing, "the later press went")
		expect(
			echoed(l, 2, Encoding.NoSeq) and sameState(merged(l, pub, AT + GAP), pub),
			"the settled merge isn't published"
		)
	end
)

test(
	"a refused press (its echo at the revision already seen, no state change) rolls back to the published state at once",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.press(Verb.Pause, Deck.A, AT), pub, AT)
		echoed(l, 1, Encoding.NoSeq)
		expect(merged(l, pub, AT).decks[Deck.A].playing, "a refused PAUSE stayed")
	end
)

test(
	"a continuous value at or above Parked outlives an echo past it and goes when Parked passes; an unsent one never goes",
	function()
		local l, pub = MixLocal.new(), published()
		MixLocal.set(l, Rules.channel(Deck.A, Control.Low, 0), pub, CTX, AT)
		MixLocal.stamp(l, MixNames.controlKey(Verb.Channel, Deck.A, Control.Low))
		pressed(l, Rules.press(Verb.Play, Deck.B, AT), pub, AT)
		MixLocal.set(l, Rules.channel(Deck.A, Control.Mid, 0), pub, CTX, AT)
		echoed(l, 2, 1)
		local m = merged(l, pub, AT)
		expect(m.channels[Deck.A].low == 0 and MixLocal.pending(l) == 2, "the parked value went with the echo")
		echoed(l, 2, Encoding.NoSeq)
		expect(MixLocal.pending(l) == 1 and merged(l, pub, AT).channels[Deck.A].mid == 0, "the unsent value went")
	end
)

test("a kept continuous value replayed over a published state that holds it changes nothing", function()
	local l, pub = MixLocal.new(), published()
	MixLocal.set(l, Rules.tempo(Deck.A, 0.01, AT), pub, CTX, AT)
	MixLocal.stamp(l, MixNames.controlKey(Verb.Tempo, Deck.A, nil))
	local after = served(l, pub, AT)
	expect(sameState(merged(l, after, AT + 1), after), "replaying the held tempo moved the deck")
end)

test(
	"state before Ack: a loop then its exit, PLAY then PAUSE and a jump then PAUSE already published are not replayed again",
	function()
		local cases: { { string } } =
			{ { Verb.Loop, Verb.LoopExit }, { Verb.Play, Verb.Pause }, { Verb.HotCueJump, Verb.Pause } }
		for _, verbs in cases do
			local l, pub = MixLocal.new(), published()
			local id = if verbs[1] == Verb.Play then Deck.B else Deck.A
			pub.decks[Deck.A].hotCues[1] = POS_A / 2
			pressed(l, firstRequest(verbs[1], id, AT), pub, AT)
			local first = served(l, pub, AT)
			expect(
				sameState(merged(l, first, AT), first),
				verbs[1] .. " was applied twice over the state that holds it"
			)
			pressed(l, Rules.press(verbs[2], id, AT + GAP), first, AT + GAP)
			local both = served(l, first, AT + GAP)
			expect(sameState(merged(l, both, AT + GAP), both), verbs[2] .. " flipped back over the state that holds it")
			echoed(l, 2, Encoding.NoSeq)
			expect(sameState(merged(l, both, AT + GAP), both), "the echo changed what the state already showed")
		end
	end
)

test("a press on a deck anchored ahead of it (the take's hand lead) shows at once, and twice is still once", function()
	local l, pub = MixLocal.new(), published()
	pub.decks[Deck.A].anchor = AT + 1
	pressed(l, Rules.press(Verb.Pause, Deck.A, AT), pub, AT)
	local deck = merged(l, pub, AT).decks[Deck.A]
	expect(not deck.playing and deck.anchor == AT + 1, "a PAUSE inside the hand lead did not show")
	expect(Rules.playVerb(deck.playing) == Verb.Play, "the next press would PAUSE again")
	local after = served(l, pub, AT)
	expect(sameState(merged(l, after, AT), after), "the PAUSE was applied twice over the state that holds it")
	pressed(l, Rules.press(Verb.Play, Deck.A, AT), after, AT)
	expect(merged(l, after, AT).decks[Deck.A].playing, "a PLAY at the same instant did not act")
end)

test(
	"Ack before state: PLAY, a loop and a jump stay over the old state until a state at the echo's rev lands, never applied twice",
	function()
		local verbs: { string } = { Verb.Play, Verb.Loop, Verb.HotCueJump }
		for _, verb in verbs do
			local l, pub = MixLocal.new(), published()
			local id = if verb == Verb.Play then Deck.B else Deck.A
			pub.decks[Deck.A].hotCues[1] = POS_A / 2
			pressed(l, firstRequest(verb, id, AT), pub, AT)
			local shown = merged(l, pub, AT)
			local after = served(l, pub, AT)
			local early = { seq = 1, rev = REV + 1, parked = Encoding.NoSeq }
			expect(not MixLocal.echo(l, early, REV), verb .. ": an echo ahead of its state dropped the press")
			expect(sameState(merged(l, pub, AT), shown), verb .. " stopped showing before its state landed")
			expect(MixLocal.echo(l, early, REV + 1), verb .. ": the state at the echo's rev did not settle it")
			expect(sameState(merged(l, after, AT), after), verb .. " is not the server's once the state lands")
		end
	end
)

test(
	"reset drops everything and a fresh Local numbers above an old Ack it has seen (an earlier session at this venue)",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.press(Verb.Play, Deck.B, AT), pub, AT)
		MixLocal.set(l, Rules.crossfader(0), pub, CTX, AT)
		MixLocal.reset(l)
		expect(MixLocal.pending(l) == 0 and sameState(merged(l, pub, AT), pub), "reset kept a press")
		expect(pressed(l, Rules.press(Verb.Play, Deck.B, AT), pub, AT)[Field.Seq] == 2, "reset rewound the counter")
		local fresh = MixLocal.new()
		echoed(fresh, 57, Encoding.NoSeq)
		expect(
			pressed(fresh, Rules.press(Verb.Play, Deck.B, AT), pub, AT)[Field.Seq] == 58,
			"numbered under the old Ack"
		)
	end
)

-- the mirrored refusals -------------------------------------------------------------------------------------------------------

test("each refusal the server makes from state the client holds is refused locally and sends nothing", function()
	local pub = published()
	local empty = published()
	empty.decks[Deck.B].track = Encoding.NoTrack
	expect(refused(MixLocal.new(), Rules.press(Verb.Play, Deck.B, AT), empty, AT) == Refusal.Empty, "an empty deck")
	local theirs = published()
	theirs.decks[Deck.B].owner = STRANGER
	expect(refused(MixLocal.new(), Rules.press(Verb.Play, Deck.B, AT), theirs, AT) == Refusal.NotOwner, "not owned")
	local locked = ctxOf({ nextDj = { [Deck.B] = true } })
	expect(refused(MixLocal.new(), Rules.press(Verb.Play, Deck.B, AT), pub, AT, locked) == Refusal.NextDj, "NEXT DJ")
	local capped = ctxOf({ capEndsAt = AT })
	expect(refused(MixLocal.new(), Rules.press(Verb.Play, Deck.B, AT), pub, AT, capped) == Refusal.Cap, "the cap")
	pressed(MixLocal.new(), Rules.plain(Verb.Hype), pub, AT, capped)
	local quiet = ctxOf({ hype = false })
	expect(refused(MixLocal.new(), Rules.plain(Verb.Hype), pub, AT, quiet) == Refusal.NoHype, "HYPE without hype")
	local l = MixLocal.new()
	for i = 1, MixConfig.Rate.TransportPerSecond do
		pressed(
			l,
			Rules.press(Rules.playVerb(merged(l, pub, AT).decks[Deck.B].playing), Deck.B, AT + i * 0.01),
			pub,
			AT
		)
	end
	expect(refused(l, Rules.press(Verb.Play, Deck.B, AT), pub, AT) == Refusal.Rate, "the ninth press in a second")
	local after = AT + MixConfig.Rate.TransportWindowSeconds
	pressed(l, Rules.press(Rules.playVerb(merged(l, pub, after).decks[Deck.B].playing), Deck.B, after), pub, after)
	local loads = MixLocal.new()
	pressed(loads, Rules.load(Deck.B, "t4", AT), pub, AT)
	expect(refused(loads, Rules.load(Deck.B, "t1", AT + GAP), pub, AT + GAP) == Refusal.LoadGap, "a second LOAD")
	expect(refused(MixLocal.new(), Rules.load(Deck.B, "nope", AT), pub, AT) == Refusal.UnknownTrack, "an unknown track")
	expect(refused(MixLocal.new(), Rules.press(Verb.CueHold, Deck.A, AT), pub, AT) ~= nil, "CueHold while playing")
	expect(refused(MixLocal.new(), Rules.pad(Verb.HotCueJump, Deck.A, 1, AT), pub, AT) ~= nil, "a jump to an empty pad")
end)

test("the release of a held CUE or nudge is never refused by the count", function()
	local l, pub = MixLocal.new(), published()
	pressed(l, Rules.press(Verb.NudgeUp, Deck.A, AT), pub, AT)
	pressed(l, Rules.press(Verb.CueHold, Deck.B, AT), pub, AT)
	for _ = 3, MixConfig.Rate.TransportPerSecond do
		pressed(l, Rules.pad(Verb.HotCueSet, Deck.A, 1, AT), pub, AT)
	end
	pressed(l, Rules.press(Verb.NudgeRelease, Deck.A, AT + GAP), pub, AT + GAP)
	pressed(l, Rules.press(Verb.CueRelease, Deck.B, AT + GAP), pub, AT + GAP)
	local m = merged(l, pub, AT + GAP)
	expect(m.decks[Deck.A].nudge == 0 and not m.decks[Deck.B].preview, "a release over the count held on")
end)

test(
	"a held jog and its scrubs show at once over the published state, with the same serial the server will publish (the DJ's own backspin plays predicted)",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.press(Verb.ScrubHold, Deck.A, AT), pub, AT)
		local held = merged(l, pub, AT).decks[Deck.A]
		expect(held.held and not held.playing and held.resume, "the hold did not pause the deck locally")
		local dt = 1.1 / MixConfig.Rate.ControlPerSecond
		local back = held.pos - MixConfig.Scrub.BackspinSpeed * dt * 1.01
		local wire: MixLocal.Wire =
			{ [Field.Verb] = Verb.Scrub, [Field.Deck] = Deck.A, [Field.Value] = back, [Field.At] = AT + dt }
		expect(MixLocal.set(l, wire, pub, CTX, AT + dt) == nil, "the scrub was refused")
		local m = merged(l, pub, AT + dt).decks[Deck.A]
		expect(
			near(m.pos, back) and m.scrubSerial == 1 and m.scrubKind == MixNames.ScrubKind.Backspin,
			"the local scrub did not backspin"
		)
		local sent = MixLocal.stamp(l, MixNames.controlKey(Verb.Scrub, Deck.A, nil))
		expect(sent ~= nil, "the scrub was not stamped for sending")
		pressed(l, Rules.press(Verb.ScrubRelease, Deck.A, AT + dt * 2), pub, AT + dt * 2)
		local done = merged(l, pub, AT + dt * 2).decks[Deck.A]
		expect(
			not done.held and done.playing and near(done.pos, back),
			"the release did not resume from the scrubbed position"
		)
	end
)

test(
	"a scrub is refused locally without a hold and PLAY is refused while the jog is held (the server refuses the same)",
	function()
		local l, pub = MixLocal.new(), published()
		local wire: MixLocal.Wire =
			{ [Field.Verb] = Verb.Scrub, [Field.Deck] = Deck.A, [Field.Value] = 5, [Field.At] = AT }
		expect(MixLocal.set(l, wire, pub, CTX, AT) ~= nil, "a scrub with no hold was kept")
		pressed(l, Rules.press(Verb.ScrubHold, Deck.A, AT), pub, AT)
		refused(l, Rules.press(Verb.Play, Deck.A, AT + GAP), pub, AT + GAP, nil)
	end
)

test(
	"a ScrubRelease of a held jog is never refused by the count (a refused release would leave the deck held)",
	function()
		local l, pub = MixLocal.new(), published()
		pressed(l, Rules.press(Verb.ScrubHold, Deck.A, AT), pub, AT)
		for _ = 2, MixConfig.Rate.TransportPerSecond do
			pressed(l, Rules.pad(Verb.HotCueSet, Deck.A, 1, AT), pub, AT)
		end
		pressed(l, Rules.press(Verb.ScrubRelease, Deck.A, AT + GAP), pub, AT + GAP)
		expect(not merged(l, pub, AT + GAP).decks[Deck.A].held, "the release over the count held on")
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
