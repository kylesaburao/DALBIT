--!strict
-- Offline test of the hall mix's state contract (DalbitMix/MixState.luau): the attribute encoding both ways and the request
-- check. Each test names the failure it catches; limits are read from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_state.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixState = require("../MixState")

local Attr, Field, Reject, Verb = MixNames.Attr, MixNames.Field, MixNames.Reject, MixNames.Verb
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

local function parse(fields: { [string]: unknown }): (MixState.Request?, string?)
	return MixState.parseRequest(fields)
end

local function sample(): MixState.MixState
	local s = MixState.empty()
	s.decks.A = {
		track = "DjAfterhours",
		anchor = 123.5,
		pos = 42.25,
		playing = true,
		preview = false,
		tempo = 0.031,
		nudge = -1,
		cue = 3.5,
		hotCues = { [1] = 0, [3] = 61.75 },
		loop = { start = 10.5, length = 2.25 },
		held = true,
		resume = true,
		scrubSerial = 7,
		scrubKind = MixNames.ScrubKind.Chop,
		keyLock = false,
		brakeBeats = 2,
		braked = true,
		ramp = { from = 0.75, to = 0, seconds = 0.375 },
		owner = 1234,
	}
	s.channels.B = { low = 0.1, mid = 0.2, high = 0.3, filter = 0.4, fader = 0.9 }
	s.crossfader, s.crossOwner = 0.75, 99
	return s
end

test("encode then decode returns the same state (a lost or renamed field would desync every listener)", function()
	local s = sample()
	local back, why = MixState.decode(MixState.encode(s))
	if back == nil then
		error(tostring(why))
	end
	local loop = back.decks.A.loop
	expect(back.decks.A.track == s.decks.A.track and back.decks.A.pos == 42.25 and back.decks.A.anchor == 123.5)
	expect(
		back.decks.A.playing and not back.decks.A.preview and back.decks.A.nudge == -1 and back.decks.A.owner == 1234
	)
	expect(loop ~= nil and loop.start == 10.5 and loop.length == 2.25)
	expect(back.decks.B.loop == nil and back.decks.B.track == MixNames.Encoding.NoTrack)
	expect(
		back.channels.B.low == 0.1
			and back.channels.B.fader == 0.9
			and back.channels.A.fader == MixConfig.Defaults.Fader
	)
	expect(back.crossfader == 0.75 and back.crossOwner == 99)
end)

test(
	"the encoding writes the documented keys with only attribute types (a table or nil value cannot be set as an attribute)",
	function()
		local attrs = MixState.encode(sample())
		expect(attrs[Attr.key(MixNames.Deck.A, Attr.Deck.Pos)] == 42.25)
		expect(attrs[Attr.key(MixNames.Deck.B, Attr.Control.Fader)] == 0.9)
		expect(attrs[Attr.Shared.Crossfader] == 0.75 and attrs[Attr.Shared.CrossOwner] == 99)
		local count = 0
		for key, value in attrs do
			count += 1
			local kind = type(value)
			expect(kind == "string" or kind == "number" or kind == "boolean", key)
		end
		local perDeck, shared = 0, 0
		for field in Attr.Deck do
			-- the HotCue field stands for one key per pad
			perDeck += if field == Attr.Deck.HotCue then MixConfig.HotCue.Count else 1
		end
		for _ in Attr.Control.Ids do
			perDeck += 1
		end
		for _ in Attr.Shared do
			shared += 1
		end
		expect(count == 2 * perDeck + shared, tostring(count))
	end
)

test(
	"no loop is LoopLength NoLoop and an empty deck's track is NoTrack (an absent attribute could not be told from a missing one)",
	function()
		local attrs = MixState.encode(MixState.empty())
		expect(attrs[Attr.key(MixNames.Deck.A, Attr.Deck.LoopLength)] == MixNames.Encoding.NoLoop)
		expect(attrs[Attr.key(MixNames.Deck.A, Attr.Deck.Track)] == MixNames.Encoding.NoTrack)
	end
)

test(
	"decode refuses a missing or wrongly typed attribute and names it (a half-published state must not be read as a full one)",
	function()
		local attrs = MixState.encode(sample())
		local key = Attr.key(MixNames.Deck.B, Attr.Control.Mid)
		attrs[key] = nil
		local state, why = MixState.decode(attrs)
		expect(state == nil and why ~= nil and string.find(why, key, 1, true) ~= nil)
		attrs[key] = "x"
		expect(MixState.decode(attrs) == nil)
		local nan = MixState.encode(sample())
		nan[Attr.Shared.Crossfader] = 0 / 0
		expect(MixState.decode(nan) == nil)
		expect(MixState.decode({}) == nil)
	end
)

test("an empty state starts every control at its default (a knob at 0 would kill the band)", function()
	local s = MixState.empty()
	expect(s.channels.A.low == MixConfig.Defaults.Knob and s.channels.B.filter == MixConfig.Defaults.Knob)
	expect(s.crossfader == MixConfig.Defaults.Crossfader and s.decks.A.tempo == MixConfig.Defaults.Tempo)
	expect(s.decks.A ~= s.decks.B and s.channels.A ~= s.channels.B)
end)

test(
	"every verb has a request shape and the shapes name only real request fields (a verb without one is unparseable)",
	function()
		local fields: { [string]: boolean } = {}
		for _, f in Field :: { [string]: string } do
			fields[f] = true
		end
		for _, verb in Verb do
			local shape = MixState.Shape[verb :: string]
			expect(shape ~= nil, tostring(verb))
			for _, f in shape do
				expect(fields[f], f)
			end
		end
	end
)

test("a well-formed press, load, tempo, channel, crossfader, invite and plain request all parse", function()
	local function ok(raw: { [string]: unknown })
		local req, why = MixState.parseRequest(raw)
		if req == nil then
			error(tostring(why))
		end
		expect(req.verb == raw[Field.Verb])
	end
	ok({ verb = Verb.Play, deck = "A", at = 12.5 })
	ok({ verb = Verb.Load, deck = "B", track = "DjAfterhours", at = 1 })
	ok({ verb = Verb.Tempo, deck = "A", value = 0.01, at = 1 })
	ok({ verb = Verb.Channel, deck = "B", control = MixNames.Control.Low, value = 0.5 })
	ok({ verb = Verb.Crossfader, value = 0.5 })
	ok({ verb = Verb.Invite, guest = 5 })
	ok({ verb = Verb.JoinLine })
	ok({ verb = Verb.VoteYes, extra = "ignored" })
end)

test(
	"the grid verbs carry a picked size and an optional Quantize, and refuse a size off the picker (a size of 3 or a text Quantize is no request)",
	function()
		local sized: { string } = { Verb.Loop, Verb.JumpBack, Verb.JumpFwd }
		for _, verb in sized do
			local raw: { [string]: unknown } =
				{ [Field.Verb] = verb, [Field.Deck] = MixNames.Deck.A, [Field.Size] = 8, [Field.At] = 1 }
			local plain = MixState.parseRequest(raw)
			expect(plain ~= nil and (plain :: MixState.GridRequest).size == 8, verb .. " parses")
			expect(plain ~= nil and (plain :: MixState.GridRequest).quantize == nil, "an absent Quantize stays absent")
			raw[Field.Quantize] = true
			local snapped = MixState.parseRequest(raw)
			expect(snapped ~= nil and (snapped :: MixState.GridRequest).quantize == true, verb .. " keeps Quantize")
			raw[Field.Quantize] = "yes"
			local _, why = MixState.parseRequest(raw)
			expect(why == Reject.Shape, verb .. " with a text Quantize")
			raw[Field.Quantize] = nil
			raw[Field.Size] = 3
			local _, badSize = MixState.parseRequest(raw)
			expect(badSize == Reject.Value, verb .. " with a size off the picker")
			expect(MixState.actOf(verb) == MixState.Act.Transport and MixState.Sequenced[verb] == true)
		end
		local cue: { [string]: unknown } = {
			[Field.Verb] = Verb.HotCueJump,
			[Field.Deck] = MixNames.Deck.B,
			[Field.Pad] = 2,
			[Field.At] = 1,
			[Field.Quantize] = false,
		}
		local jump = MixState.parseRequest(cue)
		expect(jump ~= nil and (jump :: MixState.HotCueRequest).quantize == false)
		local presses: { string } = { Verb.LoopHalve, Verb.LoopDouble }
		for _, verb in presses do
			local raw: { [string]: unknown } = { [Field.Verb] = verb, [Field.Deck] = MixNames.Deck.A, [Field.At] = 1 }
			local request = MixState.parseRequest(raw)
			expect(request ~= nil and MixState.actOf(verb) == MixState.Act.Transport, verb .. " is a press")
		end
	end
)

test("every verb whose shape carries At is refused without it (a Tempo with no press time is no request)", function()
	local good: { [string]: unknown } = {
		[Field.Deck] = MixNames.Deck.A,
		[Field.Track] = "DjAfterhours",
		[Field.Value] = 0.01,
		[Field.Control] = MixNames.Control.Low,
		[Field.Pad] = 1,
		[Field.Size] = MixConfig.Grid.DefaultSize,
		[Field.Guest] = 5,
		[Field.At] = 1,
	}
	local timed = 0
	for verb, shape in MixState.Shape do
		if table.find(shape, Field.At) ~= nil then
			timed += 1
			local raw: { [string]: unknown } = { [Field.Verb] = verb }
			for _, f in shape do
				raw[f] = good[f]
			end
			if verb == Verb.BrakeLength then
				raw[Field.Value] = MixConfig.Brake.DefaultBeats -- only the offered lengths parse
			end
			local req = MixState.parseRequest(raw)
			expect(req ~= nil, verb .. " parses with every field")
			raw[Field.At] = nil
			local none, why = MixState.parseRequest(raw)
			expect(none == nil and why == Reject.Value, verb .. " without At: " .. tostring(why))
		end
	end
	expect(timed > 0 and table.find(MixState.Shape[Verb.Tempo], Field.At) ~= nil, "Tempo carries At")
end)

test(
	"a request with an unknown verb, wrong deck, wrong control, bad track or bad guest is refused with its reason (the remote trusts nothing)",
	function()
		local function refused(raw: unknown, reason: string)
			local req, why = MixState.parseRequest(raw)
			expect(req == nil and why == reason, tostring(why))
		end
		refused(nil, Reject.Shape)
		refused("Play", Reject.Shape)
		refused({}, Reject.Verb)
		refused({ verb = "Nope" }, Reject.Verb)
		refused({ verb = 5 }, Reject.Verb)
		refused({ verb = Verb.Play, deck = "C", at = 1 }, Reject.Deck)
		refused({ verb = Verb.Play, at = 1 }, Reject.Deck)
		refused({ verb = Verb.Channel, deck = "A", control = "Bass", value = 0 }, Reject.Control)
		refused({ verb = Verb.Load, deck = "A", track = "", at = 1 }, Reject.Track)
		refused(
			{ verb = Verb.Load, deck = "A", track = string.rep("x", MixConfig.Request.MaxTrackKeyLength + 1), at = 1 },
			Reject.Track
		)
		refused({ verb = Verb.Load, deck = "A", track = 5, at = 1 }, Reject.Track)
		refused({ verb = Verb.Invite, guest = 0 }, Reject.Guest)
		refused({ verb = Verb.Invite, guest = 1.5 }, Reject.Guest)
		refused({ verb = Verb.Invite, guest = "5" }, Reject.Guest)
	end
)

test(
	"NaN, infinity and non-number values and press times are refused (a NaN would poison the deck's position)",
	function()
		local function refused(value: unknown)
			local a = MixState.parseRequest({ verb = Verb.Tempo, deck = "A", value = value, at = 1 })
			local b = MixState.parseRequest({ verb = Verb.Play, deck = "A", at = value })
			expect(a == nil and b == nil)
		end
		refused(0 / 0)
		refused(math.huge)
		refused(-math.huge)
		refused("1")
		refused(nil)
	end
)

test(
	"knob values are clamped to 0..1 and a tempo to the range (an out-of-range value must not reach the audio)",
	function()
		local function value(raw: { [string]: unknown }): number
			local req = MixState.parseRequest(raw)
			expect(req ~= nil)
			return (req :: any).value
		end
		expect(value({ verb = Verb.Crossfader, value = 7 }) == 1 and value({ verb = Verb.Crossfader, value = -7 }) == 0)
		expect(value({ verb = Verb.Channel, deck = "A", control = "Low", value = 2 }) == 1)
		expect(value({ verb = Verb.Tempo, deck = "A", value = 5, at = 0 }) == MixConfig.Tempo.Range)
		expect(value({ verb = Verb.Tempo, deck = "A", value = -5, at = 0 }) == -MixConfig.Tempo.Range)
	end
)

test("a parsed request carries only its shape's fields (an extra field must not ride through to the server)", function()
	local req = MixState.parseRequest({ verb = Verb.Play, deck = "A", at = 1, track = "x", evil = true })
	expect(req ~= nil)
	local n = 0
	for _ in req :: any do
		n += 1
	end
	expect(n == 1 + #MixState.Shape[Verb.Play])
end)

test(
	"hot cues survive encode and decode pad by pad, with an empty pad and a pad at 0:00 told apart (a pad at 0 read as empty would lose a drop)",
	function()
		local back = MixState.decode(MixState.encode(sample()))
		expect(back ~= nil)
		local cues = (back :: MixState.MixState).decks.A.hotCues
		expect(cues[1] == 0 and cues[3] == 61.75 and cues[2] == nil and cues[4] == nil)
		local attrs = MixState.encode(sample())
		expect(attrs[Attr.hotCue("A", 2)] == MixNames.Encoding.NoHotCue)
		expect(attrs[Attr.hotCue("A", 3)] == 61.75)
		expect(next((back :: MixState.MixState).decks.B.hotCues) == nil)
	end
)

test(
	"a state missing a hot cue attribute is refused naming it (a half-published deck must not decode as no cues)",
	function()
		local attrs: { [string]: unknown } = table.clone(MixState.encode(sample()))
		attrs[Attr.hotCue("B", MixConfig.HotCue.Count)] = nil
		local state, why = MixState.decode(attrs)
		expect(state == nil and string.find(tostring(why), Attr.hotCue("B", MixConfig.HotCue.Count), 1, true) ~= nil)
	end
)

test(
	"a hot cue request needs a deck, an integer pad inside 1..Count and a time (pad 0, Count + 1, 2.5, NaN or a string would index outside the deck)",
	function()
		local count = MixConfig.HotCue.Count
		local verbs: { string } = { Verb.HotCueSet, Verb.HotCueJump, Verb.HotCueClear }
		for _, verb in verbs do
			local req, why = MixState.parseRequest({ verb = verb, deck = "B", pad = count, at = 3 })
			expect(req ~= nil and req.verb == verb, tostring(why))
			local first = MixState.parseRequest({ verb = verb, deck = "A", pad = 1, at = 3 })
			expect(first ~= nil)
			local badPads: { unknown } = { 0, count + 1, 2.5, -1, 0 / 0, math.huge, "1" }
			for _, bad in badPads do
				local r, reason = MixState.parseRequest({ verb = verb, deck = "A", pad = bad, at = 3 })
				expect(r == nil and reason == Reject.Pad, verb .. " accepted pad " .. tostring(bad))
			end
			local noPad, noPadWhy = MixState.parseRequest({ verb = verb, deck = "A", at = 3 })
			expect(noPad == nil and noPadWhy == Reject.Pad)
			local noDeck, noDeckWhy = MixState.parseRequest({ verb = verb, deck = "C", pad = 1, at = 3 })
			expect(noDeck == nil and noDeckWhy == Reject.Deck)
			local noAt = MixState.parseRequest({ verb = verb, deck = "A", pad = 1 })
			expect(noAt == nil)
		end
	end
)

test(
	"the server's louder deck goes out as Attr.Shared.Louder and back: a deck id, or Encoding.NoDeck for none (the panel and the lights read their own louder deck and disagreed with the judge)",
	function()
		local s = sample()
		s.louder = MixNames.Deck.B
		local attrs = MixState.encode(s)
		expect(attrs[Attr.Shared.Louder] == MixNames.Deck.B, "the louder deck was not written")
		local back = MixState.decode(attrs)
		expect(back ~= nil and back.louder == MixNames.Deck.B, "the louder deck did not come back")
		local none = MixState.encode(MixState.empty())
		expect(none[Attr.Shared.Louder] == MixNames.Encoding.NoDeck, "no louder deck was not written as NoDeck")
		local noneBack = MixState.decode(none)
		expect(noneBack ~= nil and noneBack.louder == nil, "NoDeck did not decode as no louder deck")
	end
)

test(
	"decode refuses a louder deck that is missing or not a deck (a stale or garbled key would light the wrong deck)",
	function()
		local attrs: { [string]: unknown } = table.clone(MixState.encode(sample()))
		attrs[Attr.Shared.Louder] = nil
		local state, why = MixState.decode(attrs)
		expect(state == nil and string.find(tostring(why), Attr.Shared.Louder, 1, true) ~= nil, tostring(why))
		attrs[Attr.Shared.Louder] = "C"
		expect(MixState.decode(attrs) == nil, "a deck that does not exist was read")
		attrs[Attr.Shared.Louder] = 1
		expect(MixState.decode(attrs) == nil, "a number was read as a deck")
	end
)

test(
	"every MixDecks verb keeps a whole-number Seq from 1 and the line's verbs carry none (an echo needs the number the client sent)",
	function()
		local req = MixState.parseRequest({ verb = Verb.Play, deck = "A", at = 1, seq = 7 })
		expect(req ~= nil and (req :: MixState.PressRequest).seq == 7, "a Play lost its seq")
		local fader = MixState.parseRequest({ verb = Verb.Crossfader, value = 0.5, seq = 3 })
		expect(fader ~= nil and (fader :: MixState.CrossfaderRequest).seq == 3, "a Crossfader lost its seq")
		local hype = MixState.parseRequest({ verb = Verb.Hype, seq = 2 })
		expect(hype ~= nil and (hype :: MixState.PlainRequest).seq == 2, "a Hype lost its seq")
		local line = MixState.parseRequest({ verb = Verb.JoinLine, seq = 4 })
		expect(line ~= nil and (line :: MixState.PlainRequest).seq == nil, "a line verb carried a seq")
		expect(MixState.Sequenced[Verb.Channel] == true and MixState.Sequenced[Verb.Hype] == true)
		expect(MixState.Sequenced[Verb.Invite] == nil and MixState.Sequenced[Verb.TakeDecks] == nil)
	end
)

test("a MixDecks verb without a Seq still parses with none (a client that numbers nothing keeps working)", function()
	local req = MixState.parseRequest({ verb = Verb.Tempo, deck = "A", value = 0.01, at = 1 })
	expect(req ~= nil and (req :: MixState.TempoRequest).seq == nil)
end)

test(
	"a Seq that is not a whole number from 1 is refused (0, 1.5, -1, NaN, infinity or a string would break the echo's order)",
	function()
		local bad: { unknown } = { 0, 1.5, -1, 0 / 0, math.huge, "1" }
		for _, seq in bad do
			local req, why = MixState.parseRequest({ verb = Verb.Play, deck = "A", at = 1, seq = seq })
			expect(req == nil and why == Reject.Seq, "accepted seq " .. tostring(seq))
		end
	end
)

test(
	"seqOf reads the Seq before the shape check (a refused request is still echoed, so the client's press rolls back)",
	function()
		local raw = { verb = Verb.Play, deck = "C", at = 1, seq = 9 }
		expect(MixState.parseRequest(raw) == nil)
		expect(MixState.seqOf(raw) == 9)
		expect(MixState.seqOf({ verb = Verb.Play, seq = 0 }) == nil and MixState.seqOf("garbage") == nil)
	end
)

test(
	"actOf classes every Sequenced verb and no line verb (the server's limit and the client's count read one table)",
	function()
		local Act = MixState.Act
		expect(MixState.actOf(Verb.Play) == Act.Transport and MixState.actOf(Verb.Hype) == Act.Transport, "a press")
		expect(MixState.actOf(Verb.Load) == Act.Transport, "LOAD is a press")
		expect(MixState.actOf(Verb.CueRelease) == Act.Release and MixState.actOf(Verb.NudgeRelease) == Act.Release)
		expect(MixState.actOf(Verb.Tempo) == Act.Continuous and MixState.actOf(Verb.Crossfader) == Act.Continuous)
		for verb in MixState.Sequenced do
			expect(MixState.actOf(verb) ~= nil, verb .. " has no act")
		end
		expect(MixState.actOf(Verb.Invite) == nil and MixState.actOf(Verb.TakeDecks) == nil, "a line verb has an act")
	end
)

test(
	"the scrub verbs parse: a Scrub keeps its song time unclamped, the hold and release are presses, and the cue clears carry a deck and a time",
	function()
		local scrub = parse({
			[Field.Verb] = Verb.Scrub,
			[Field.Deck] = "A",
			[Field.Value] = 123.5,
			[Field.At] = 1,
		})
		expect(scrub ~= nil and (scrub :: any).value == 123.5, "a Scrub's song time was clamped")
		expect(
			parse({ [Field.Verb] = Verb.Scrub, [Field.Deck] = "A", [Field.At] = 1 }) == nil,
			"a Scrub without a value parsed"
		)
		local pressVerbs: { string } = { Verb.ScrubHold, Verb.ScrubRelease, Verb.CueClear }
		for _, verb in pressVerbs do
			expect(parse({ [Field.Verb] = verb, [Field.Deck] = "B", [Field.At] = 1 }) ~= nil, verb .. " did not parse")
		end
		local erase = parse({
			[Field.Verb] = Verb.HotCueErase,
			[Field.Deck] = "A",
			[Field.Pad] = 2,
			[Field.At] = 1,
		})
		expect(erase ~= nil and (erase :: any).pad == 2)
		expect(parse({
			[Field.Verb] = Verb.HotCueErase,
			[Field.Deck] = "A",
			[Field.Pad] = 0,
			[Field.At] = 1,
		}) == nil)
		expect(
			MixState.actOf(Verb.Scrub) == MixState.Act.Continuous
				and MixState.actOf(Verb.ScrubHold) == MixState.Act.Transport
		)
		expect(
			MixState.actOf(Verb.ScrubRelease) == MixState.Act.Release
				and MixState.actOf(Verb.CueClear) == MixState.Act.Transport
		)
	end
)

test(
	"the scrub fields travel with the deck and a missing one is refused naming it (a listener without the serial would never play the backspin)",
	function()
		local s = sample()
		local back = MixState.decode(MixState.encode(s))
		expect(back ~= nil and back.decks.A.held and back.decks.A.resume and back.decks.A.scrubSerial == 7)
		expect(back ~= nil and back.decks.A.scrubKind == MixNames.ScrubKind.Chop)
		local attrs = MixState.encode(s)
		attrs[Attr.key("A", Attr.Deck.ScrubSerial)] = nil
		local _, why = MixState.decode(attrs)
		expect(why ~= nil and string.find(why, Attr.Deck.ScrubSerial, 1, true) ~= nil, tostring(why))
	end
)

test(
	"brake and key lock travel with the deck, and a missing one is refused naming it (a listener must wind down with the DJ)",
	function()
		local s = sample()
		local back = MixState.decode(MixState.encode(s))
		expect(back ~= nil and not back.decks.A.keyLock and back.decks.A.brakeBeats == 2 and back.decks.A.braked)
		expect(back ~= nil and back.decks.A.ramp.from == 0.75 and back.decks.A.ramp.seconds == 0.375)
		local fresh = MixState.empty().decks.A
		expect(fresh.keyLock == MixConfig.KeyLock.Enabled and fresh.brakeBeats == MixConfig.Brake.DefaultBeats)
		expect(not fresh.braked and fresh.ramp.seconds == 0)
		for _, field in
			{
				Attr.Deck.KeyLock,
				Attr.Deck.BrakeBeats,
				Attr.Deck.Braked,
				Attr.Deck.RampFrom,
				Attr.Deck.RampTo,
				Attr.Deck.RampSeconds,
			}
		do
			local attrs = MixState.encode(s)
			attrs[Attr.key("A", field)] = nil
			local _, why = MixState.decode(attrs)
			expect(why ~= nil and string.find(why, field, 1, true) ~= nil, field .. ": " .. tostring(why))
		end
	end
)

test(
	"BrakeLength takes only the offered lengths and KeyLock a 0..1 value (a length of 3 beats is no request)",
	function()
		for _, beats in MixConfig.Brake.Beats do
			local req =
				parse({ [Field.Verb] = Verb.BrakeLength, [Field.Deck] = "A", [Field.Value] = beats, [Field.At] = 1 })
			expect(req ~= nil and (req :: MixState.SettingRequest).value == beats, "beats " .. beats)
		end
		local none, why =
			parse({ [Field.Verb] = Verb.BrakeLength, [Field.Deck] = "A", [Field.Value] = 3, [Field.At] = 1 })
		expect(none == nil and why == Reject.Value, tostring(why))
		local key = parse({ [Field.Verb] = Verb.KeyLock, [Field.Deck] = "A", [Field.Value] = 7, [Field.At] = 1 })
		expect(key ~= nil and (key :: MixState.SettingRequest).value == 1, "clamped to on")
		expect(MixState.actOf(Verb.Brake) == MixState.Act.Transport and MixState.Settings[Verb.KeyLock] == true)
		local press = parse({ [Field.Verb] = Verb.Brake, [Field.Deck] = "B", [Field.At] = 1 })
		expect(press ~= nil, "a Brake is a press")
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
