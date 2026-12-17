--!strict
-- Offline test of the hall player DJ panel's input arithmetic (DalbitMix/MixPanelInputRules.luau). Each test names the
-- failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_input.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixState = require("../MixState")
local DeckMath = require("../DeckMath")
local MixPanelNames = require("../MixPanelNames")
local MixPanelClientConfig = require("../MixPanelClientConfig")
local Rules = require("../MixPanelInputRules")

local Verb, Field, Deck = MixNames.Verb, MixNames.Field, MixNames.Deck
local EPS = 1e-9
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
		print("PASS " .. name)
	else
		table.insert(failed, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < EPS
end

test(
	"a knob turns fully over KnobPixels, up raises it, and fine is a quarter (a wrong rate or sign breaks every knob)",
	function()
		local px = MixConfig.Input.KnobPixels
		expect(near(Rules.knobDrag(0, 0, -px, false), 1))
		expect(near(Rules.knobDrag(1, 0, px, false), 0))
		expect(near(Rules.knobDrag(0.5, 0, -px, true), 0.5 + MixConfig.Keys.FineScale))
		expect(Rules.knobDrag(0.9, 0, -3 * px, false) == 1 and Rules.knobDrag(0.1, 0, 3 * px, false) == 0)
		expect(near(Rules.knobDrag(0, px, 0, false), 1) and near(Rules.knobDrag(1, -px, 0, false), 0)) -- right up, left down
		expect(near(Rules.knobDrag(0.5, px / 2, -px / 2, false), 1)) -- the two add
	end
)

test(
	"a fader follows the pointer, flipped for a vertical track, and fine moves relatively (a jump on a fine drag loses the value)",
	function()
		expect(near(Rules.faderPointer(0, 0, 150, 100, 100, false, false), 0.5))
		expect(near(Rules.faderPointer(0, 0, 150, 100, 100, true, false), 0.5))
		expect(near(Rules.faderPointer(0, 0, 100, 100, 100, true, false), 1))
		expect(near(Rules.faderPointer(0.5, 500, 400, 100, 100, true, true), 0.5 + MixConfig.Keys.FineScale))
		expect(near(Rules.faderPointer(0.3, 0, 5, 0, 0, false, false), 0.3))
	end
)

-- BC-DJ-14: the boards' tempo fader reads -8 at its top and +8 at its foot, as a CDJ's: the top (value 1) is -range
test("the tempo fader maps centre to 0, its top to -range and its foot to +range, on the step grid", function()
	local range, step = MixConfig.Tempo.Range, MixConfig.Tempo.Step
	expect(Rules.tempoFromFader(MixConfig.Defaults.Knob, false) == 0)
	expect(
		near(Rules.tempoFromFader(1, false), -range) and near(Rules.tempoFromFader(0, false), range),
		"the top is not -range"
	)
	local t = Rules.tempoFromFader(0.5123, false)
	expect(near(t / step, math.round(t / step)))
	expect(near(Rules.faderFromTempo(-range), 1) and near(Rules.faderFromTempo(0), 0.5), "-range is not the top")
	expect(near(Rules.faderFromTempo(Rules.tempoFromFader(0.25, false)), 0.25), "the two maps disagree")
end)

test(
	"a crossfader tap is TapTravel, a hold runs the full travel in HoldSeconds, fine is a quarter, ends clamp",
	function()
		local keys = MixConfig.Keys.Crossfader
		expect(near(Rules.crossfaderHeld(0.5, 1, 0, false), 0.5 + keys.TapTravel))
		expect(near(Rules.crossfaderHeld(0, 1, keys.HoldSeconds / 2, false), 0.5))
		expect(near(Rules.crossfaderHeld(0.5, -1, 0, true), 0.5 - keys.TapTravel * MixConfig.Keys.FineScale))
		expect(Rules.crossfaderHeld(0.9, 1, keys.HoldSeconds, false) == 1)
	end
)

test(
	"a stick under the dead zone does nothing and past it moves the full travel in StickSeconds (drift would creep a control)",
	function()
		expect(Rules.stickStep(0.5, 0.05, 1, false) == 0.5)
		expect(near(Rules.stickStep(0, 1, MixConfig.Input.StickSeconds, false), 1))
		expect(
			near(
				Rules.stickStep(0.5, -1, 0.1, true),
				0.5 - 0.1 / MixConfig.Input.StickSeconds * MixConfig.Keys.FineScale
			)
		)
	end
)

test(
	"a double click needs the same control within the window and cannot chain into a triple (a reset would fire twice)",
	function()
		local hit, state = Rules.doubleClick(nil, "a", 0)
		expect(not hit)
		hit, state = Rules.doubleClick(state, "b", 0.1)
		expect(not hit)
		hit, state = Rules.doubleClick(state, "b", 0.2)
		expect(hit)
		hit, state = Rules.doubleClick(state, "b", 0.25)
		expect(not hit)
		hit, state = Rules.doubleClick(state, "b", 100)
		expect(not hit)
	end
)

test("a touch press clears a pad only after ClearHoldSeconds", function()
	local hold = MixConfig.HotCue.ClearHoldSeconds
	expect(not Rules.longPressDue(1, 1 + hold - 0.01) and Rules.longPressDue(1, 1 + hold))
end)

test("the jog nudges up clockwise, down against, wraps across 180 and ignores tiny moves", function()
	expect(near(Rules.turnDegrees(170, -170), 20) and near(Rules.turnDegrees(-170, 170), -20))
	expect(Rules.jogVerb(30) == Verb.NudgeUp and Rules.jogVerb(-30) == Verb.NudgeDown)
	expect(Rules.jogVerb(0.1) == nil)
	expect(near(Rules.angleOf(0, 0, 0, 1), 90))
end)

test("a pad sets when empty, recalls when set, and erases on the clear gesture, playing or paused", function()
	expect(Rules.padVerb(false, true, true) == Verb.HotCueSet)
	expect(Rules.padVerb(true, false, false) == Verb.HotCueJump)
	expect(Rules.padVerb(true, false, true) == Verb.HotCueErase)
	expect(Rules.padVerb(true, true, true) == Verb.HotCueErase)
end)

test("CUE jumps back while playing, sets while paused away from the cue, previews at it", function()
	expect(Rules.cueVerb(true, 10, 10) == Verb.Cue and Rules.cueVerb(false, 20, 10) == Verb.Cue)
	expect(Rules.cueVerb(false, 10, 10) == Verb.CueHold)
	expect(Rules.playVerb(true) == Verb.Pause and Rules.playVerb(false) == Verb.Play)
end)

test(
	"the BPM readout is the track's own tempo as played (a nudge or tempo not applied misreads the beatmatch)",
	function()
		local beats = { 0, 0.5, 1, 1.5, 2 }
		expect(near(Rules.readoutBpm(beats, 0, 0) :: number, 120))
		expect(near(Rules.readoutBpm(beats, 0.05, 0) :: number, 126))
		expect(Rules.readoutBpm({ 0 }, 0, 0) == nil)
	end
)

test(
	"the BPM readout with NUDGE held bends by Nudge.Bend, as the server's effective BPM does (not by the whole nudge)",
	function()
		local beats = { 0, 0.5, 1, 1.5, 2 } -- 120 BPM
		local own, tempo = 120, 0.05
		for _, nudge in { 1, -1 } do
			local shown = Rules.readoutBpm(beats, tempo, nudge) :: number
			expect(near(shown, own * (1 + tempo + nudge * MixConfig.Nudge.Bend)), "the readout must bend by Nudge.Bend")
			expect(
				near(shown, DeckMath.effectiveBpm(own, tempo, nudge)),
				"the readout must equal DeckMath.effectiveBpm"
			)
		end
	end
)

test("scrub lift and close flush at finite time, neutral axes drain, and one trigger can outlast another", function()
	local interval = 1 / MixConfig.Rate.ControlHz
	local at = 0
	local sent: { string } = {}
	local beat: { tick: ((number) -> ())? } = {}
	local axis = 0
	local driver = Rules.driver(function()
		return at
	end, function(key)
		table.insert(sent, key)
	end, function(tick)
		expect(beat.tick == nil)
		beat.tick = tick
		return function()
			beat.tick = nil
		end
	end, function(_, _, triggers)
		axis = triggers
	end)
	local function advance(elapsed: number)
		at += elapsed
		assert(beat.tick, "driver went idle too early")(elapsed)
	end
	local scrub = Rules.keyOf(Rules.scrub(Deck.A, 1, at))
	local cross = Rules.keyOf(Rules.crossfader(0))
	driver.put(scrub, 1)
	advance(0)
	driver.put(scrub, 2)
	advance(interval / 2)
	expect(#sent == 1)
	driver.flush()
	expect(#sent == 2 and sent[2] == scrub)
	driver.axes(nil, 1, 1)
	driver.axes(nil, 0, nil)
	driver.put(cross, 0)
	advance(interval / 2)
	expect(axis == 1 and #sent == 2)
	driver.axes(nil, nil, 0)
	advance(interval / 2)
	expect(sent[3] == cross and beat.tick == nil)
	driver.put(cross, 1)
	driver.close()
	expect(sent[4] == cross and beat.tick == nil)
	driver.put(cross, 0)
	advance(interval * 2)
	expect(sent[5] == cross and beat.tick == nil)
end)

test("CUE up or cancel uses the down target once, even across focus changes", function()
	local focus = Deck.A
	local events: { string } = {}
	local button = Rules.capture(function()
		return MixPanelNames.deck(focus, MixPanelNames.DeckPart.Cue)
	end, function(name, down)
		local target = assert(Rules.target(name), "missing cue target")
		local deck = assert(target.deck, "missing cue deck")
		local request = Rules.press(if down then Verb.CueHold else Verb.CueRelease, deck, 0)
		table.insert(events, tostring(request[Field.Deck]) .. tostring(request[Field.Verb]))
	end)
	button(true)
	focus = Deck.B
	button(false)
	button(false)
	button(true)
	button(false)
	expect(#events == 4 and events[2] == Deck.A .. Verb.CueRelease and events[4] == Deck.B .. Verb.CueRelease)
end)

test(
	"continuous controls send at ControlHz, latest wins, one per key (every drag frame would flood the server)",
	function()
		local t = Rules.newThrottle()
		Rules.put(t, "x", 0.1)
		Rules.put(t, "x", 0.2)
		Rules.put(t, "y", 0.3)
		local out = Rules.take(t, 10)
		expect(#out == 2 and out[1].value == 0.2 and out[2].key == "y")
		Rules.put(t, "x", 0.4)
		expect(#Rules.take(t, 10 + 0.5 / MixConfig.Rate.ControlHz) == 0)
		expect(#Rules.take(t, 10 + 1.1 / MixConfig.Rate.ControlHz) == 1)
	end
)

test(
	"a deck button's press reads the deck it is given (the merged one): PLAY then PAUSE, two fine steps, a loop then its exit, a set pad then its jump",
	function()
		local function field(r: Rules.Request?, name: string): unknown
			return if r ~= nil then r[name] else nil
		end
		local deck = MixState.empty().decks[Deck.A]
		deck.track = "t"
		local DeckPart = MixPanelNames.DeckPart
		expect(field(Rules.deckPress(DeckPart.Play, Deck.A, deck, 1), Field.Verb) == Verb.Play)
		deck.playing = true
		expect(
			field(Rules.deckPress(DeckPart.Play, Deck.A, deck, 1), Field.Verb) == Verb.Pause,
			"PLAY did not turn to PAUSE"
		)
		local up = Rules.deckPress(DeckPart.TempoFineUp, Deck.A, deck, 1)
		local stepped = field(up, Field.Value) :: number
		expect(near(stepped, MixConfig.Tempo.TouchStep), "a fine step is not TouchStep")
		deck.tempo = stepped
		local twice = Rules.deckPress(DeckPart.TempoFineUp, Deck.A, deck, 1)
		expect(
			near(field(twice, Field.Value) :: number, 2 * MixConfig.Tempo.TouchStep),
			"the second step did not step on"
		)
		expect(field(Rules.padPress(Deck.A, 1, deck, false, 1), Field.Verb) == Verb.HotCueSet)
		deck.hotCues[1] = 3
		expect(
			field(Rules.padPress(Deck.A, 1, deck, false, 1), Field.Verb) == Verb.HotCueJump,
			"a set pad did not jump"
		)
		expect(Rules.deckPress(DeckPart.Load, Deck.A, deck, 1) == nil, "LOAD made a request (it opens the list)")
	end
)

test(
	"a continuous control's request, the value it shows and its control key (a wrong key sends the wrong value)",
	function()
		local Element, ChannelPart = MixPanelNames.Element, MixPanelNames.ChannelPart
		local low, shown = Rules.continuous(MixPanelNames.channel(Deck.B, ChannelPart.Low), 0.3, false, 1)
		expect(low ~= nil and shown == 0.3 and low[Field.Control] == MixNames.Control.Low and low[Field.Deck] == Deck.B)
		expect(Rules.keyOf(low :: Rules.Request) == MixNames.controlKey(Verb.Channel, Deck.B, MixNames.Control.Low))
		local tempo, fader =
			Rules.continuous(MixPanelNames.deck(Deck.A, MixPanelNames.DeckPart.TempoFader), 0.37, false, 1)
		expect(
			tempo ~= nil and near(fader, Rules.faderFromTempo(tempo[Field.Value] :: number)),
			"the tempo fader shows off grid"
		)
		expect(Rules.keyOf(tempo :: Rules.Request) == MixNames.controlKey(Verb.Tempo, Deck.A, nil))
		local cross = Rules.continuous(Element.Crossfader, 0.6, false, 1)
		expect(cross ~= nil and Rules.keyOf(cross) == MixNames.controlKey(Verb.Crossfader, nil, nil))
		expect(
			Rules.continuous(MixPanelNames.channel(Deck.A, ChannelPart.Headphone), 0.5, false, 1) == nil,
			"PHONES is sent"
		)
		expect(Rules.continuous(Element.HeadphoneLevel, 0.5, false, 1) == nil, "HEADPHONE LEVEL is sent")
	end
)

test("every request built passes the server's check (a wrong field name is refused as a shape)", function()
	local requests = {
		Rules.press(Verb.Play, Deck.A, 1),
		Rules.pad(Verb.HotCueSet, Deck.B, 2, 1),
		Rules.tempo(Deck.A, 0.01, 1),
		Rules.channel(Deck.A, MixNames.Control.Low, 0.5),
		Rules.crossfader(0.5),
		Rules.load(Deck.B, "MusicDj", 1),
		Rules.plain(Verb.Hype),
	}
	for _, request in requests do
		local parsed, reason = MixState.parseRequest(request)
		expect(parsed ~= nil, tostring(request[Field.Verb]) .. " " .. tostring(reason))
	end
end)

test("every element the layout can place resolves to a target (an unmapped name would be a dead control)", function()
	local PanelNames = require("../MixPanelNames")
	local pad = Rules.target(PanelNames.deck(Deck.B, PanelNames.PadParts[2]))
	expect(pad ~= nil and pad.kind == Rules.Kind.Pad and pad.pad == 2 and pad.deck == Deck.B)
	local fader = Rules.target(PanelNames.channel(Deck.A, PanelNames.ChannelPart.Fader))
	expect(fader ~= nil and fader.kind == Rules.Kind.Channel and fader.part == PanelNames.ChannelPart.Fader)
	local cross = Rules.target(PanelNames.Element.Crossfader)
	expect(cross ~= nil and cross.kind == Rules.Kind.Shared)
	expect(Rules.target("nothing") == nil)
end)

test("invite is an Invite request carrying the guest's user id that the server's parse accepts", function()
	local parsed, why = MixState.parseRequest(Rules.invite(12345))
	assert(parsed ~= nil, tostring(why))
	expect(parsed.verb == Verb.Invite and (parsed :: any).guest == 12345, "the guest was lost")
end)

-- the jog, at the full panel's jog (Kit-sized by the layout) and a phone's smaller one
local JOG_HALVES = { 71, 43 }
local TOP_SHARE = MixPanelClientConfig.Input.JogTopShare

local function usableAt(x: number, y: number, half: number): boolean
	local _zone, _angle, usable = Rules.jogPoint(0, 0, x, y, half)
	return usable
end

local function atRadius(half: number, share: number, degrees: number): (number, number)
	local r = half * share
	return r * math.cos(math.rad(degrees)), r * math.sin(math.rad(degrees))
end

test(
	"a jog press is top inside JogTopShare and edge outside it out to the corners, at desktop and phone sizes",
	function()
		for _, half in JOG_HALVES do
			local x, y = atRadius(half, TOP_SHARE - 0.01, 30)
			expect(select(1, Rules.jogPoint(0, 0, x, y, half)) == Rules.JogZone.Top)
			x, y = atRadius(half, TOP_SHARE + 0.01, 30)
			expect(select(1, Rules.jogPoint(0, 0, x, y, half)) == Rules.JogZone.Edge)
			expect(select(1, Rules.jogPoint(0, 0, half, half, half)) == Rules.JogZone.Edge) -- the square's corner
			expect(not usableAt(0.01, 0.01, half), "the centre's angle is noise")
			expect(usableAt(half * 0.5, 0, half))
		end
	end
)

-- replays a hand on the edge: moves of `step` degrees each, `count` of them; returns the presses and releases sent
local function replay(angles: { number }): (number, number)
	local turn = Rules.newJogTurn(angles[1])
	local presses, releases = 0, 0
	for i = 2, #angles do
		local nudge = Rules.jogNudge(turn, Rules.jogTurn(turn, angles[i]))
		presses += if nudge.press ~= nil then 1 else 0
		releases += if nudge.release then 1 else 0
	end
	return presses, releases
end

test(
	"a slow drag round the edge sends one nudge press and no flicker (the 8 a second limit is never reached)",
	function()
		local angles = {}
		for i = 0, 200 do
			table.insert(angles, i * 0.5) -- half a degree a move: under JogMinDegrees each, over it together
		end
		local presses, releases = replay(angles)
		expect(presses == 1 and releases == 0, `{presses} presses, {releases} releases`)
	end
)

test("a jittery hand under the threshold sends nothing, and a held nudge rides out the jitter", function()
	local min = MixPanelClientConfig.Input.JogMinDegrees
	local jitter = {}
	for i = 0, 100 do
		table.insert(jitter, if i % 2 == 0 then 0 else min * 0.6)
	end
	local presses, releases = replay(jitter)
	expect(presses == 0 and releases == 0)
	local held = { 0, min * 2 }
	for i = 1, 100 do
		table.insert(held, min * 2 + (if i % 2 == 0 then 0 else -min * 0.6))
	end
	presses, releases = replay(held)
	expect(presses == 1 and releases == 0, `{presses} presses, {releases} releases`)
end)

test("a hand that turns round and goes back swaps the nudge once, after JogMinDegrees against it", function()
	local min = MixPanelClientConfig.Input.JogMinDegrees
	local presses, releases = replay({ 0, min * 2, min * 2 - min * 0.5, min * 2 - min * 2 })
	expect(presses == 2 and releases == 1, `{presses} presses, {releases} releases`)
	local turn = Rules.newJogTurn(0)
	expect(Rules.jogNudge(turn, min * 2).press == Verb.NudgeUp)
	expect(Rules.jogNudge(turn, -min * 2).press == Verb.NudgeDown)
end)

test("a hand near the platter's centre sends no nudge from noise: its angle is not usable", function()
	for _, half in JOG_HALVES do
		local x, y = atRadius(half, MixPanelClientConfig.Input.JogDeadShare * 0.5, 10)
		expect(not usableAt(x, y, half))
		x, y = atRadius(half, MixPanelClientConfig.Input.JogDeadShare * 1.5, 10)
		expect(usableAt(x, y, half))
	end
end)

test("a scrub request carries the target time and the server's parse accepts the control's key", function()
	local request = Rules.scrub(Deck.A, 12.5, 3)
	expect(request[Field.Verb] == Verb.Scrub and request[Field.Value] == 12.5 and request[Field.At] == 3)
	expect(Rules.keyOf(request) == MixNames.controlKey(Verb.Scrub, Deck.A, nil))
end)

test("a knob's mark follows the pointer's angle on the drawn sweep and a gap goes to the nearer end", function()
	local sweep = MixPanelClientConfig.Look.KnobSweepDegrees
	for _, half in JOG_HALVES do
		expect(near(Rules.knobAngleValue(0, 0, 0, -half), MixConfig.Defaults.Knob)) -- up: centre
		expect(near(Rules.knobAngleValue(0, 0, half, 0), MixConfig.Defaults.Knob + 90 / sweep)) -- right: a quarter turn on
		expect(near(Rules.knobAngleValue(0, 0, -half, 0), MixConfig.Defaults.Knob - 90 / sweep))
		expect(Rules.knobAngleValue(0, 0, half * 0.1, half) == 1 and Rules.knobAngleValue(0, 0, -half * 0.1, half) == 0)
		expect(Rules.knobOutside(0, 0, half + 1, 0, half) and not Rules.knobOutside(0, 0, half - 1, 0, half))
	end
end)

test(
	"the grid buttons send the picked size and QUANTIZE, LOOP exits a running loop and a held deck refuses them",
	function()
		local MixGridRules = require("../MixGridRules")
		local settings = MixGridRules.new()
		local d = MixState.empty().decks.A
		local loop = Rules.deckPress("Loop", "A", d, 1, settings)
		expect(loop ~= nil and loop[MixNames.Field.Verb] == MixNames.Verb.Loop)
		expect(
			loop ~= nil
				and loop[MixNames.Field.Size] == settings.size
				and loop[MixNames.Field.Quantize] == settings.quantize
		)
		local jump = Rules.deckPress("JumpBack", "A", d, 1, settings)
		expect(jump ~= nil and jump[MixNames.Field.Verb] == MixNames.Verb.JumpBack)
		local halve = Rules.deckPress("Halve", "A", d, 1, settings)
		expect(halve ~= nil and halve[MixNames.Field.Verb] == MixNames.Verb.LoopHalve)
		local looping = table.clone(d)
		looping.loop = { start = 1, length = 2 }
		local exit = Rules.deckPress("Loop", "A", looping, 1, settings)
		expect(exit ~= nil and exit[MixNames.Field.Verb] == MixNames.Verb.LoopExit)
		local held = table.clone(d)
		held.held = true
		expect(
			Rules.deckPress("JumpFwd", "A", held, 1, settings) == nil
				and Rules.deckPress("Halve", "A", held, 1, settings) == nil
		)
	end
)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error(table.concat(failed, "\n"))
end
