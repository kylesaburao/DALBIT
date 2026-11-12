--!strict
-- Offline test of the hall DJ's shared names and numbers (DalbitMix/MixNames.luau, MixConfig.luau). Each test names the
-- failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_names.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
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

local function eachString(tbl: { [any]: any }, fn: (string, string) -> ())
	for k, v in tbl do
		if type(v) == "string" then
			fn(tostring(k), v)
		end
	end
end

test(
	"every screen word is upper case with no middle dot (a lower-case or dotted word would break the house look)",
	function()
		local count = 0
		eachString(MixNames.Words, function(key, word)
			count += 1
			local text = string.gsub(word, "%%0?%d?[sd]", "")
			expect(text == string.upper(text), key .. " is not upper case: " .. word)
			expect(string.find(word, "\u{00B7}", 1, true) == nil, key .. " holds a middle dot")
		end)
		expect(count > 0)
	end
)

test(
	"the overridden words say HEADPHONE, TEMPO - and +, the tally and LOAD AGAIN (a stale PHONES or NEEDED format would slip back)",
	function()
		local W = MixNames.Words
		expect(W.Headphone == "HEADPHONE" and W.HeadphoneLevel == "HEADPHONE LEVEL")
		expect(string.find(W.TempoDown, "TEMPO", 1, true) ~= nil and string.find(W.TempoUp, "TEMPO", 1, true) ~= nil)
		expect(string.format(W.VoteTally, 2, 4) == "YES 2 OF 4 NEEDED")
		expect(string.find(W.LoadAgain, "LOAD AGAIN", 1, true) == 1)
		for _, word in W :: any do
			expect(string.find(word, "PHONES", 1, true) == nil or string.find(word, "HEADPHONE", 1, true) ~= nil)
		end
	end
)

test(
	"the queue is DJ LINE in every word that names it (one word per thing: a stray REJOIN LINE reads as another queue)",
	function()
		local W = MixNames.Words
		for _, word in { W.JoinLine, W.LeaveLine, W.RejoinLine, W.BackIn } do
			expect(string.find(word, "DJ LINE", 1, true) ~= nil, word)
		end
		expect(W.RejoinLine == "REJOIN DJ LINE", W.RejoinLine)
	end
)

test(
	"the turn-end card's words: LEFT EARLY, SKIPPED, SHIFT, JOBS and the +N MOON pay (a missing word draws a blank row)",
	function()
		local W = MixNames.Words
		expect(W.LeftEarly == "LEFT EARLY" and W.Skipped == "SKIPPED")
		expect(W.Shift == "SHIFT" and W.Jobs == "JOBS")
		expect(string.format(W.MoonPay, 15) == "+15 MOON", tostring(W.MoonPay))
		expect(string.format(W.LabelValue, W.Jobs, string.format(W.MoonPay, 5)) == "JOBS +5 MOON")
		expect(string.format(W.BackIn, "14:20") == "DJ LINE BACK IN 14:20")
		expect(W.GradeSeparator == " ")
	end
)

test("every Verb is its own key and distinct (a typo'd name would route a request nowhere)", function()
	local seen: { [string]: boolean } = {}
	for key, verb in MixNames.Verb :: any do
		expect(key == verb, key)
		expect(not seen[verb], verb)
		seen[verb] = true
	end
	expect(seen.JoinLine and seen.TakeDecks and seen.VoteNo and seen.NudgeRelease)
end)

test("the state Configuration and remote are named once (the doc's HallMix under ReplicatedStorage)", function()
	expect(MixNames.State.Name == "HallMix" and MixNames.State.Parent == "ReplicatedStorage")
	expect(#MixNames.Remote.Request > 0)
end)

test("deck and control ids list their names in order (the panel and the encoder loop over them)", function()
	expect(
		#MixNames.Deck.Ids == 2 and MixNames.Deck.Ids[1] == MixNames.Deck.A and MixNames.Deck.Ids[2] == MixNames.Deck.B
	)
	expect(#MixNames.Control.Ids == 5)
end)

test("an attribute key is the deck, the separator and the field, and no two keys collide", function()
	expect(MixNames.Attr.key(MixNames.Deck.A, MixNames.Control.Low) == "A" .. MixNames.Attr.Separator .. "Low")
	local seen: { [string]: boolean } = {}
	for _, deck in MixNames.Deck.Ids do
		for _, field in MixNames.Attr.Deck :: { [string]: string } do
			local key = MixNames.Attr.key(deck, field)
			expect(not seen[key], key)
			seen[key] = true
		end
		for _, control in MixNames.Control.Ids do
			local key = MixNames.Attr.key(deck, control)
			expect(not seen[key], key)
			seen[key] = true
		end
	end
	for _, key in MixNames.Attr.Shared :: { [string]: string } do
		expect(not seen[key], key)
	end
end)

test("the name tables are frozen (a stray write would change every module's view)", function()
	local tables: { any } =
		{ MixNames.Deck, MixNames.Verb, MixNames.Attr, MixNames.Words, MixNames.Rating, MixNames.SetWord }
	for _, tbl in tables do
		expect(table.isfrozen(tbl))
	end
	expect(table.isfrozen(MixConfig) and table.isfrozen(MixConfig.Judge) and table.isfrozen(MixConfig.Wave.Colors.Low))
end)

test(
	"the key table binds only real deck verbs and uses no key twice (a double binding would fire two actions)",
	function()
		local used: { [string]: boolean } = {}
		for deck, keys in MixConfig.Keys.Deck do
			expect(deck == MixNames.Deck.A or deck == MixNames.Deck.B)
			for verb, key in keys do
				expect(MixNames.Verb[verb :: MixNames.VerbName] ~= nil, verb)
				expect(not used[key], key)
				used[key] = true
			end
		end
		expect(not used[MixConfig.Keys.Crossfader.Left] and not used[MixConfig.Keys.Crossfader.Right])
		expect(MixConfig.Keys.Crossfader.Left ~= MixConfig.Keys.Crossfader.Right)
		for _, avoided in { "W", "A", "S", "D", "Space", "E", "Slash", "LeftShift" } do
			expect(not used[avoided], avoided)
		end
	end
)

test(
	"the waveform colours are a blue low and an amber mid, each a valid 0..255 triple (the high is the house Led, passed in)",
	function()
		local c = MixConfig.Wave.Colors
		for _, rgb in { c.Low, c.Mid } do
			for _, channel in { rgb.r, rgb.g, rgb.b } do
				expect(channel >= 0 and channel <= 255)
			end
		end
		expect(c.Low.b > c.Low.r and c.Low.b > c.Low.g)
		expect(c.Mid.r > c.Mid.g and c.Mid.g > c.Mid.b)
	end
)

test(
	"the numbers keep their relations (a tempo fine step coarser than the step, or a dead zone past the knob, breaks the controls)",
	function()
		expect(MixConfig.Tempo.FineStep < MixConfig.Tempo.Step and MixConfig.Tempo.Step < MixConfig.Tempo.Range)
		expect(MixConfig.Filter.DeadZone < MixConfig.Defaults.Knob)
		expect(MixConfig.Eq.MinDb < 0 and MixConfig.Eq.MaxDb > 0)
		expect(MixConfig.Listener.BandSeconds < MixConfig.Listener.SeekSeconds)
		expect(MixConfig.Press.WindowSeconds < MixConfig.Press.LocalHoldSeconds)
		expect(MixConfig.Wave.OverviewBars > MixConfig.Wave.WindowBars)
		expect(MixConfig.Vote.MinYes >= 1 and MixConfig.Vote.MajorityShare > 0 and MixConfig.Vote.MajorityShare < 1)
		expect(MixConfig.Judge.Smooth.TempoShare > MixConfig.Judge.Tempo.Share)
		expect(MixConfig.Judge.Smooth.MeanMs > MixConfig.Judge.Beats.MeanMs)
		expect(MixConfig.Judge.Smooth.MinBeats < MixConfig.Judge.Length.MinBeats)
		expect(MixConfig.Turn.Songs >= MixConfig.Set.GreatCleanBlends)
	end
)

test("the house crossfade and the idle clock are read from the owner's config, not copied", function()
	expect(MixConfig.houseFadeSeconds({ Fade = { Default = 7 } }) == 7)
	expect(MixConfig.idleSeconds({ IdleSeconds = 123 }) == 123)
end)

test(
	"the hot cue verbs, field and attribute keys exist and are distinct (a clash would send a jump as a set)",
	function()
		local V = MixNames.Verb
		local set: string, jump: string, clear: string = V.HotCueSet, V.HotCueJump, V.HotCueClear
		expect(set ~= jump and jump ~= clear and set ~= clear)
		expect(
			MixNames.Field.Pad ~= nil
				and MixNames.Reject.Pad ~= nil
				and MixConfig.HotCue.Count == 4
				and MixConfig.HotCue.ClearHoldSeconds > 0
		)
		local seen: { [string]: boolean } = {}
		for pad = 1, MixConfig.HotCue.Count do
			local key = MixNames.Attr.hotCue("A", pad)
			expect(not seen[key], "duplicate key " .. key)
			seen[key] = true
			expect(key ~= MixNames.Attr.key("A", MixNames.Attr.Deck.Cue))
			expect(key ~= MixNames.Attr.hotCue("B", pad))
		end
		expect(MixNames.Encoding.NoHotCue < 0, "the empty sentinel must lie outside every song time")
	end
)

test("the hall lights' beat has its Folder and attribute names, distinct (BC-LIGHTS-1)", function()
	local L = MixNames.Lights
	expect(L ~= nil, "MixNames has no Lights")
	expect(type(L.Folder) == "string" and type(L.Pulse) == "string" and L.Folder ~= L.Pulse)
	expect(L.Folder ~= MixNames.State.Name, "the Folder's name is HallMix's")
end)

test(
	"the press echo's keys and the control key are distinct per player and per control (a clash would settle one DJ's presses with another's echo)",
	function()
		local Attr = MixNames.Attr
		expect(MixNames.Field.Seq ~= nil and MixNames.Reject.Seq ~= nil)
		expect(Attr.ack(11) ~= Attr.ack(22) and Attr.ack(11) ~= Attr.Rev)
		expect(Attr.ack(11) ~= Attr.key(MixNames.Deck.A, Attr.Deck.Track))
		expect(MixNames.Encoding.NoSeq < 1, "NoSeq must lie below every Seq, which starts at 1")
		local V, A, C = MixNames.Verb, MixNames.Deck.A, MixNames.Control
		local keys: { string } = {
			MixNames.controlKey(V.Tempo, A, nil),
			MixNames.controlKey(V.Tempo, MixNames.Deck.B, nil),
			MixNames.controlKey(V.Channel, A, C.Low),
			MixNames.controlKey(V.Channel, A, C.Fader),
			MixNames.controlKey(V.Crossfader, nil, nil),
		}
		local seen: { [string]: boolean } = {}
		for _, key in keys do
			expect(not seen[key], "duplicate control key " .. key)
			seen[key] = true
		end
		expect(MixNames.controlKey(V.Channel, A, C.Low) == MixNames.controlKey(V.Channel, A, C.Low))
	end
)

test(
	"an echo reads back exactly as written, and anything else reads as none (a misread echo settles the wrong presses)",
	function()
		local Echo = MixNames.Echo
		for _, echo in
			{ { seq = 1, rev = 1, parked = MixNames.Encoding.NoSeq }, { seq = 123456789, rev = 98765432, parked = 7 } }
		do
			local back = Echo.decode(Echo.encode(echo))
			expect(
				back ~= nil and back.seq == echo.seq and back.rev == echo.rev and back.parked == echo.parked,
				"round trip"
			)
		end
		expect(Echo.decode(nil) == nil, "read a missing echo")
		local bads: { unknown } = { 5, "", "1/2", "1/2/3/4", "a/2/3", "-1/2/3", "1.5/2/3", true }
		for _, bad in bads do
			expect(Echo.decode(bad) == nil, "read a non-echo " .. tostring(bad))
		end
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
