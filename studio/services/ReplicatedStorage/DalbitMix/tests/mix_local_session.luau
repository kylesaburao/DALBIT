--!strict
-- Offline test of the DJ's client session (DalbitMix/MixLocalSession.luau), the layer MixEngine holds: every control of the
-- DJ latency audit's table, built the way MixPanelInput builds it (MixPanelInputRules' deckPress, padPress and continuous, from
-- the session's merged state), changes the merged state and the audio targets the engine plays with no published change
-- after the press; the four double presses inside one round trip both act; the echo read from the venue's attributes drops a
-- press only once the state at its Rev is published (PLAY, a loop and a jump), and a refused press rolls back at once; the
-- session resets when the published state shows the player owns no deck; and the hall's lights follow the merged state for an
-- owning DJ and the published state otherwise. Each test names the failure it catches; every tuning value is read from
-- MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_local_session.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local MixAudioRules = require("../MixAudioRules")
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixGridRules = require("../MixGridRules")
local MixJudge = require("../MixJudge")
local MixLocalSession = require("../MixLocalSession")
local MixNames = require("../MixNames")
local MixPanelInputRules = require("../MixPanelInputRules")
local MixPanelNames = require("../MixPanelNames")
local MixState = require("../MixState")

local Attr, Control, Deck, Encoding, Field, Verb =
	MixNames.Attr, MixNames.Control, MixNames.Deck, MixNames.Encoding, MixNames.Field, MixNames.Verb
local Rules = MixPanelInputRules
local DeckPart, ChannelPart, Element = MixPanelNames.DeckPart, MixPanelNames.ChannelPart, MixPanelNames.Element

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
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-9
end

local DJ, STRANGER = 11, 33
local BEATS, LEVEL = 600, 0.8
local T0 = 100 -- the published decks' anchor
local AT = T0 + 5 -- the first press
local GAP = 0.05 -- between two presses inside one round trip
local GRID = MixGridRules.new() -- the LOOP pad's size and QUANTIZE (the defaults)
local POS_A = 10 -- deck A's song position at T0
local REV = 4 -- the state's revision as first published

-- the venue's tracks as MixEngine.trackOf reads them: t1 at 120 BPM, t2 at 126 (SYNC fits t1)
local function info(spacing: number): MixJudge.TrackInfo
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
local TRACKS: { [string]: MixJudge.TrackInfo } = { t1 = info(0.5), t2 = info(60 / 126) }
local function trackOf(key: string): MixJudge.TrackInfo?
	return TRACKS[key]
end
local DURATIONS = { [Deck.A] = TRACKS.t1.duration, [Deck.B] = TRACKS.t2.duration }

-- deck A plays t1 from POS_A at T0, deck B holds t2 paused at 0; owner owns both
local function state(owner: number): MixState.MixState
	local s = MixState.empty()
	local a, b = s.decks[Deck.A], s.decks[Deck.B]
	a.track, a.playing, a.anchor, a.pos, a.owner = "t1", true, T0, POS_A, owner
	b.track, b.anchor, b.owner = "t2", T0, owner
	return s
end
-- the venue's attributes as the server publishes them: the state, its flags, Rev and, when given, the DJ's echo
local function attributes(s: MixState.MixState, rev: number, echo: MixNames.Echo?): { [string]: MixState.AttrValue }
	local attrs = table.clone(MixState.encode(s))
	for _, id in Deck.Ids do
		attrs[Attr.key(id, Attr.Flag.LoadAgainUntil)] = 0
		attrs[Attr.key(id, Attr.Flag.SyncRefusedAt)] = 0
		attrs[Attr.key(id, Attr.Flag.NextDj)] = false
	end
	attrs[Attr.Rev] = rev
	if echo ~= nil then
		attrs[Attr.ack(DJ)] = MixNames.Echo.encode(echo)
	end
	return attrs
end
local function echoOf(seq: number, rev: number): MixNames.Echo
	return { seq = seq, rev = rev, parked = Encoding.NoSeq }
end

local function session(): (MixLocalSession.Session, MixState.MixState)
	local s = MixLocalSession.new(DJ, trackOf, true)
	local pub = state(DJ)
	expect(MixLocalSession.publish(s, attributes(pub, REV, nil), T0) == nil, "the published state did not decode")
	return s, pub
end
local function merged(s: MixLocalSession.Session): MixState.MixState
	local m = MixLocalSession.state(s)
	expect(m ~= nil, "no merged state")
	return m :: MixState.MixState
end
local function deck(s: MixLocalSession.Session, id: string): MixState.DeckState
	return merged(s).decks[id]
end
-- a deck button pressed as MixPanelInput presses it: built from the merged deck, kept and stamped by the session
local function button(
	s: MixLocalSession.Session,
	part: string,
	id: string,
	now: number,
	grid: MixGridRules.Settings?
): MixPanelInputRules.Request
	local request = Rules.deckPress(part, id, deck(s, id), now, grid)
	expect(request ~= nil, part .. " built no request")
	local sent, why = MixLocalSession.press(s, request :: MixPanelInputRules.Request, now)
	expect(sent ~= nil, part .. " was refused: " .. tostring(why))
	return sent :: MixPanelInputRules.Request
end
local function pad(s: MixLocalSession.Session, id: string, index: number, clear: boolean, now: number)
	local sent, why = MixLocalSession.press(s, Rules.padPress(id, index, deck(s, id), clear, now), now)
	expect(sent ~= nil, "a pad was refused: " .. tostring(why))
end
-- a knob, fader or the crossfader moved as MixPanelInput moves it: the value applies at once, sent only by the throttle
local function move(s: MixLocalSession.Session, name: string, value: number, now: number)
	local request = Rules.continuous(name, value, false, now)
	expect(request ~= nil, name .. " built no request")
	expect(MixLocalSession.set(s, request :: MixPanelInputRules.Request, now) == nil, name .. " was refused")
end
local function targets(s: MixLocalSession.Session, now: number): { [string]: MixAudioRules.DeckTarget }
	local t = MixLocalSession.targets(s, now, DURATIONS)
	expect(t ~= nil, "no targets")
	return t :: { [string]: MixAudioRules.DeckTarget }
end

-- every control of the audit's table -------------------------------------------------------------------------------------

test("PLAY, PAUSE, CUE, its preview and release apply to the merged deck and the targets at once", function()
	local s, pub = session()
	button(s, DeckPart.Play, Deck.B, AT)
	expect(deck(s, Deck.B).playing and targets(s, AT + 1)[Deck.B].playing, "PLAY did not play deck B")
	expect(near(targets(s, AT + 1)[Deck.B].position, 1), "deck B does not run from the press")
	button(s, DeckPart.Play, Deck.A, AT)
	expect(not deck(s, Deck.A).playing and not targets(s, AT + 1)[Deck.A].playing, "PAUSE did not stop deck A")
	local cueAt = DeckMath.position(pub.decks[Deck.A], AT, nil)
	button(s, DeckPart.Cue, Deck.A, AT + GAP)
	expect(near(deck(s, Deck.A).cue, cueAt), "CUE on a paused deck did not set the cue there")
	button(s, DeckPart.Cue, Deck.A, AT + 2 * GAP)
	expect(deck(s, Deck.A).preview and targets(s, AT + 1)[Deck.A].playing, "CUE at the cue did not preview")
	local release = Rules.press(Verb.CueRelease, Deck.A, AT + 3 * GAP)
	expect(MixLocalSession.press(s, release, AT + 3 * GAP) ~= nil, "the release was refused")
	expect(
		not deck(s, Deck.A).preview and near(targets(s, AT + 1)[Deck.A].position, cueAt),
		"the release did not return"
	)
	expect(MixLocalSession.pending(s) == 5, "the presses were not all kept for their echo")
end)

test("hot cues set, jump and clear, and the jog's nudges bend and let go, at once", function()
	local s = session()
	pad(s, Deck.A, 1, false, AT)
	local cue = deck(s, Deck.A).hotCues[1]
	expect(cue ~= nil, "the pad was not set")
	pad(s, Deck.A, 1, false, AT + 1)
	expect(near(targets(s, AT + 1)[Deck.A].position, cue :: number), "the jump did not land on the pad")
	button(s, DeckPart.Play, Deck.A, AT + 1 + GAP)
	pad(s, Deck.A, 1, true, AT + 1 + 2 * GAP)
	expect(deck(s, Deck.A).hotCues[1] == nil, "a paused deck's pad did not clear")
	local s2 = session()
	MixLocalSession.press(s2, Rules.press(Verb.NudgeUp, Deck.A, AT), AT)
	expect(deck(s2, Deck.A).nudge == 1 and targets(s2, AT)[Deck.A].speed > 1, "NudgeUp did not bend up")
	MixLocalSession.press(s2, Rules.press(Verb.NudgeRelease, Deck.A, AT + GAP), AT + GAP)
	expect(deck(s2, Deck.A).nudge == 0 and near(targets(s2, AT + GAP)[Deck.A].speed, 1), "the release did not let go")
	MixLocalSession.press(s2, Rules.press(Verb.NudgeDown, Deck.A, AT + 2 * GAP), AT + 2 * GAP)
	expect(targets(s2, AT + 2 * GAP)[Deck.A].speed < 1, "NudgeDown did not bend down")
end)

test("SYNC, the tempo fader and a fine step change the speed at once", function()
	local s = session()
	button(s, DeckPart.Sync, Deck.B, AT)
	local synced = deck(s, Deck.B).tempo
	expect(synced ~= 0 and near(DeckMath.effectiveBpm(126, synced, 0), 120), "SYNC did not match deck A's tempo")
	button(s, DeckPart.TempoFineUp, Deck.A, AT)
	expect(near(deck(s, Deck.A).tempo, MixConfig.Tempo.TouchStep), "a fine step did not step")
	move(s, MixPanelNames.deck(Deck.A, DeckPart.TempoFader), Rules.faderFromTempo(-MixConfig.Tempo.Step), AT + GAP)
	expect(near(deck(s, Deck.A).tempo, -MixConfig.Tempo.Step), "the tempo fader did not apply")
	expect(targets(s, AT + GAP)[Deck.A].speed < 1, "the speed is not the fader's")
end)

test("LOOP then its exit wraps and lets go at once", function()
	local s = session()
	button(s, DeckPart.Loop, Deck.A, AT, GRID)
	local loop = deck(s, Deck.A).loop
	expect(loop ~= nil, "LOOP set no loop")
	local length = (loop :: MixState.Loop).length
	expect(
		targets(s, AT + length * 1.5)[Deck.A].position < (loop :: MixState.Loop).start + length,
		"the loop did not wrap"
	)
	button(s, DeckPart.Loop, Deck.A, AT + GAP, GRID)
	expect(deck(s, Deck.A).loop == nil, "the second press did not exit")
end)

test("LOW, MID, HIGH, FILTER, each channel fader and the crossfader reach the targets at once", function()
	local s = session()
	for _, id in Deck.Ids do
		for _, part in { ChannelPart.Low, ChannelPart.Mid, ChannelPart.High, ChannelPart.Fader } do
			move(s, MixPanelNames.channel(id, part), 0, AT)
		end
		move(s, MixPanelNames.channel(id, ChannelPart.Filter), 0, AT)
	end
	move(s, Element.Crossfader, 1, AT)
	local t = targets(s, AT)
	for _, id in Deck.Ids do
		local channel = merged(s).channels[id]
		expect(channel.low == 0 and channel.mid == 0 and channel.high == 0 and channel.fader == 0, "a knob was lost")
		expect(t[id].eq.lowDb < 0 and t[id].eq.midDb < 0 and t[id].eq.highDb < 0, "the EQ did not cut")
		expect(not t[id].lowpass.bypass and t[id].fader == 0, "the filter or the fader did not apply")
	end
	expect(t[Deck.A].crossGain < t[Deck.B].crossGain, "the crossfader did not move to deck B")
	expect(merged(s).channels[Deck.A].low == 0, "a set value was not held")
	local stamped = MixLocalSession.stamp(s, MixNames.controlKey(Verb.Channel, Deck.A, Control.Low), AT)
	expect(stamped ~= nil and stamped[Field.Seq] ~= nil, "the throttle's send was not numbered")
	expect(merged(s).channels[Deck.A].low == 0, "the stamped value left the merge")
end)

test("LOAD loads an inaudible deck at once, and HYPE is kept with no state change", function()
	local s = session()
	local sent = MixLocalSession.press(s, Rules.load(Deck.B, "t1", AT), AT)
	expect(sent ~= nil and deck(s, Deck.B).track == "t1" and targets(s, AT)[Deck.B].track == "t1", "LOAD did not load")
	local before = MixState.encode(merged(s))
	expect(MixLocalSession.press(s, Rules.plain(Verb.Hype), AT) ~= nil, "HYPE was refused")
	local after = MixState.encode(merged(s))
	for key, value in before do
		expect(after[key] == value, "HYPE changed " .. key)
	end
end)

-- presses inside one round trip, the echo and the reset --------------------------------------------------------------------

test(
	"two presses inside one round trip both act: PLAY then PAUSE, two fine steps, a pad set then its jump, a loop then exit",
	function()
		local s = session()
		button(s, DeckPart.Play, Deck.B, AT)
		local second = button(s, DeckPart.Play, Deck.B, AT + GAP)
		expect(second[Field.Verb] == Verb.Pause and not deck(s, Deck.B).playing, "the second press was PLAY again")
		button(s, DeckPart.TempoFineUp, Deck.A, AT)
		button(s, DeckPart.TempoFineUp, Deck.A, AT + GAP)
		expect(near(deck(s, Deck.A).tempo, 2 * MixConfig.Tempo.TouchStep), "one fine step was lost")
		pad(s, Deck.A, 2, false, AT)
		local jump = Rules.padPress(Deck.A, 2, deck(s, Deck.A), false, AT + GAP)
		expect(jump[Field.Verb] == Verb.HotCueJump, "the second pad press set again")
		button(s, DeckPart.Loop, Deck.A, AT, GRID)
		local exit = button(s, DeckPart.Loop, Deck.A, AT + GAP, GRID)
		expect(exit[Field.Verb] == Verb.LoopExit and deck(s, Deck.A).loop == nil, "the second loop press looped again")
	end
)

test(
	"an echo ahead of its state keeps PLAY, a loop and a jump; the state at its Rev settles them; a refusal rolls back at once",
	function()
		for _, part in { DeckPart.Play, DeckPart.Loop, MixPanelNames.PadParts[1] } do
			local s, pub = session()
			local id = if part == DeckPart.Play then Deck.B else Deck.A
			if part == MixPanelNames.PadParts[1] then
				pub.decks[Deck.A].hotCues[1] = POS_A / 2
				MixLocalSession.publish(s, attributes(pub, REV, nil), T0)
				pad(s, id, 1, false, AT)
				expect(near(DeckMath.position(deck(s, id), AT, nil), POS_A / 2), "the jump did not land")
			else
				button(s, part, id, AT, GRID)
			end
			local shown = MixState.encode(merged(s))
			MixLocalSession.publish(s, attributes(pub, REV, echoOf(1, REV + 1)), AT + GAP)
			expect(MixLocalSession.pending(s) == 1, part .. ": the echo ahead of its state dropped the press")
			local held = MixState.encode(merged(s))
			for key, value in shown do
				expect(held[key] == value, part .. ": the press stopped showing at " .. key)
			end
			local served, why = MixState.decode(MixState.encode(merged(s)))
			expect(served ~= nil, tostring(why))
			MixLocalSession.publish(s, attributes(served :: MixState.MixState, REV + 1, echoOf(1, REV + 1)), AT + GAP)
			expect(MixLocalSession.pending(s) == 0, part .. ": the state at the echo's Rev did not settle it")
		end
		local s, pub = session()
		button(s, DeckPart.Play, Deck.A, AT)
		MixLocalSession.publish(s, attributes(pub, REV, echoOf(1, REV)), AT + GAP)
		expect(MixLocalSession.pending(s) == 0 and deck(s, Deck.A).playing, "a refused PAUSE did not roll back")
	end
)

test("the first publish raises the counter past an old echo, and losing both decks resets the session", function()
	local s = MixLocalSession.new(DJ, trackOf, true)
	local pub = state(DJ)
	MixLocalSession.publish(s, attributes(pub, REV, echoOf(41, REV)), T0)
	expect(button(s, DeckPart.Play, Deck.B, AT)[Field.Seq] == 42, "a fresh session numbered under the old echo")
	MixLocalSession.publish(s, attributes(state(STRANGER), REV + 1, nil), AT + GAP)
	expect(MixLocalSession.pending(s) == 0, "the session kept a press after the player lost the decks")
	expect(MixLocalSession.press(MixLocalSession.new(DJ, trackOf, true), Rules.plain(Verb.Hype), AT) == nil, "no state")
end)

test(
	"the lights follow the merged state while it shows the DJ owning a deck, and the published state otherwise",
	function()
		local s, pub = session()
		button(s, DeckPart.Play, Deck.B, AT)
		local m = merged(s)
		expect(MixLocalSession.lights(m, pub, DJ) == m, "the DJ's lights waited for the server")
		expect(MixLocalSession.lights(m, pub, STRANGER) == pub, "a listener's lights followed another's presses")
		expect(MixLocalSession.lights(nil, pub, DJ) == pub, "no session lost the published state")
	end
)

test("a B2B guest can monitor only the owned deck in the control venue", function()
	local s, pub = session()
	pub.decks[Deck.A].owner = STRANGER
	expect(MixLocalSession.publish(s, attributes(pub, REV + 1, nil), AT) == nil)
	expect(MixLocalSession.controls(s, true, nil), "guest lost the DJ clock")
	expect(not MixLocalSession.controls(s, true, Deck.A), "other DJ cue leaked")
	expect(MixLocalSession.controls(s, true, Deck.B), "guest lost PHONES")
	expect(not MixLocalSession.controls(s, false, Deck.B), "background PHONES leaked")
	expect(not MixLocalSession.controls(s, false, nil), "background took DJ clock")
end)

test("control transfer discards unacknowledged private changes in a retained public graph", function()
	local s = session()
	button(s, DeckPart.Play, Deck.B, AT)
	expect(deck(s, Deck.B).playing, "no prediction")
	MixLocalSession.release(s, AT + GAP)
	expect(MixLocalSession.pending(s) == 0 and not deck(s, Deck.B).playing, "prediction leaked")
	expect(deck(s, Deck.A).playing, "public deck stopped")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
