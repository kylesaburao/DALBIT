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
		expect(near(Rules.knobDrag(0, -px, false), 1))
		expect(near(Rules.knobDrag(1, px, false), 0))
		expect(near(Rules.knobDrag(0.5, -px, true), 0.5 + MixConfig.Keys.FineScale))
		expect(Rules.knobDrag(0.9, -3 * px, false) == 1 and Rules.knobDrag(0.1, 3 * px, false) == 0)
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

test(
	"a pad sets when empty, recalls when set, and clears only paused (a clear on air would kill a cue mid-mix)",
	function()
		expect(Rules.padVerb(false, true, true) == Verb.HotCueSet)
		expect(Rules.padVerb(true, false, false) == Verb.HotCueJump)
		expect(Rules.padVerb(true, false, true) == Verb.HotCueClear)
		expect(Rules.padVerb(true, true, true) == Verb.HotCueJump)
	end
)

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
		expect(field(Rules.deckPress(DeckPart.Loop4, Deck.A, deck, 1), Field.Verb) == Verb.Loop4)
		deck.loop = { start = 0, length = 1 }
		expect(
			field(Rules.deckPress(DeckPart.Loop4, Deck.A, deck, 1), Field.Verb) == Verb.LoopExit,
			"a loop did not exit"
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
	expect(parsed ~= nil, tostring(why))
	expect(parsed.verb == Verb.Invite and (parsed :: any).guest == 12345, "the guest was lost")
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error(table.concat(failed, "\n"))
end
