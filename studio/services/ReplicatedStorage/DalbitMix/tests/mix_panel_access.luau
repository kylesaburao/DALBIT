--!strict
-- Offline test of the hall DJ panel's access, LEAVE confirm and key hint rows (DalbitMix/MixPanelAccess.luau,
-- MixLeaveConfirm.luau and MixKeyHints.luau; brief 61 items 153.3 and 157 BC-DJ-2, 18 and 19; the Main and States boards).
-- Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_access.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixKeyHints = require("../MixKeyHints")
local MixLeaveConfirm = require("../MixLeaveConfirm")
local MixNames = require("../MixNames")
local MixPanelAccess = require("../MixPanelAccess")
local MixPanelInputRules = require("../MixPanelInputRules")
local MixPanelNames = require("../MixPanelNames")

local Deck, Words, LineState, Verb = MixNames.Deck, MixNames.Words, MixNames.LineState, MixNames.Verb
local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Mode = MixPanelAccess.Mode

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

-- every element name the panel can lay out: the shared ones, each deck's parts and pads, each channel's parts
local function everyName(): { string }
	local out: { string } = {}
	for _, name in MixPanelInputRules.listOf(Element) do
		table.insert(out, name)
	end
	for _, id in Deck.Ids do
		for _, part in MixPanelInputRules.listOf(DeckPart) do
			table.insert(out, MixPanelNames.deck(id, part))
		end
		for _, part in MixPanelNames.PadParts do
			table.insert(out, MixPanelNames.deck(id, part))
		end
		for _, part in MixPanelInputRules.listOf(ChannelPart) do
			table.insert(out, MixPanelNames.channel(id, part))
		end
	end
	return out
end

test("mode: Owner while a deck is owned, ReadOnly once the handover is taken, else Closed (item 153.3)", function()
	-- catches the outgoing DJ's panel closing at the take (it must stay, read-only, until their song is out)
	expect(MixPanelAccess.mode(true, LineState.OnDecks) == Mode.Owner, "an owner")
	expect(MixPanelAccess.mode(true, LineState.HandingOver) == Mode.Owner, "a handover not yet taken keeps the decks")
	expect(MixPanelAccess.mode(false, LineState.HandingOver) == Mode.ReadOnly, "taken: read-only")
	local others: { string } = { LineState.Waiting, LineState.CalledUp, LineState.Guest, LineState.Dropped }
	for _, state in others do
		expect(MixPanelAccess.mode(false, state) == Mode.Closed, state .. " opens no panel")
	end
	expect(MixPanelAccess.mode(false, nil) == Mode.Closed, "a stranger")
end)

test(
	"read-only: no control acts, the crossfader included; only the way out (MORE, LEAVE DECKS), the tabs and DECKS",
	function()
		-- catches a pause, CUE, kill or crossfader snatch from the outgoing DJ, or a LEAVE that no longer works
		local access: MixPanelAccess.Access = { mode = Mode.ReadOnly, mine = {} }
		for _, name in everyName() do
			local want = MixPanelAccess.LeavePath[name] == true
			expect(MixPanelAccess.available(name, access) == want, name .. " available " .. tostring(not want))
		end
		expect(MixPanelAccess.available(Element.MoreLeave, access), "LEAVE DECKS still works")
		expect(not MixPanelAccess.available(Element.Crossfader, access), "the crossfader is read-only")
	end
)

test(
	"B2B host: the guest's deck B and channel B are unavailable, its meter still reads; the shared ones stay",
	function()
		-- catches the host's panel offering the guest's controls (the server refuses them) or greying the crossfader
		local access: MixPanelAccess.Access = { mode = Mode.Owner, mine = { [Deck.A] = true } }
		for _, name in everyName() do
			local target = MixPanelInputRules.target(name)
			local guests = target ~= nil and target.deck == Deck.B and target.part ~= ChannelPart.Meter
			expect(MixPanelAccess.available(name, access) == not guests, name)
		end
		expect(MixPanelAccess.available(MixPanelNames.channel(Deck.B, ChannelPart.Meter), access), "B's meter is live")
		for _, name in { Element.Crossfader, Element.Hype, Element.More, Element.HeadphoneLevel } do
			expect(MixPanelAccess.available(name, access), name .. " is shared")
		end
		local both: MixPanelAccess.Access = { mode = Mode.Owner, mine = { [Deck.A] = true, [Deck.B] = true } }
		for _, name in everyName() do
			expect(MixPanelAccess.available(name, both), name .. " on a DJ who holds both decks")
		end
	end
)

test("words: DECK B <GUEST> for a deck another player holds, <NAME> HAS THE DECKS while read-only", function()
	expect(MixPanelAccess.deckWord(Deck.B, nil) == Words.DeckB, "own deck: DECK B")
	expect(MixPanelAccess.deckWord(Deck.B, "JOON") == string.format(Words.DeckOf, Words.DeckB, "JOON"), "DECK B JOON")
	expect(MixPanelAccess.title(Mode.ReadOnly, "JOON") == string.format(Words.HasDecks, "JOON"), "JOON HAS THE DECKS")
	expect(MixPanelAccess.title(Mode.Owner, "JOON") == nil, "no title while the decks are the player's")
end)

test(
	"LEAVE DECKS asks first: the board's words, LEAVE Danger sending Leave, STAY Primary with focus first and B (BC-DJ-2)",
	function()
		-- catches LEAVE DECKS ending the turn on one press, or B (or the first focus) landing on LEAVE
		local m = MixLeaveConfirm.model()
		expect(m.question == Words.LeaveQuestion, "the question")
		local leave, stay = m.buttons[1], m.buttons[2]
		expect(leave.word == Words.Leave and leave.role == MixLeaveConfirm.Role.Danger, "LEAVE is Danger")
		expect(leave.verb == Verb.Leave, "LEAVE sends Leave")
		expect(
			stay.word == Words.Stay and stay.role == MixLeaveConfirm.Role.Primary and stay.verb == nil,
			"STAY only closes"
		)
		expect(m.focus == 2 and m.back == 2, "STAY has the first focus and B")
	end
)

test("STAY closes the panel with the confirm and LEAVE does not (brief 86 item 7.8)", function()
	-- catches STAY leaving the panel open over a player who stays, or LEAVE closing it before the line ends the turn
	local m = MixLeaveConfirm.model()
	expect(MixLeaveConfirm.closesPanel(m.buttons[2]), "STAY closes the panel")
	expect(MixLeaveConfirm.closesPanel(m.buttons[m.back]), "B is STAY")
	expect(not MixLeaveConfirm.closesPanel(m.buttons[1]), "LEAVE leaves the panel to the line")
end)

-- the row as one line of text, caps and words alike
local function line(tokens: { MixKeyHints.Token }): string
	local words: { string } = {}
	for _, t in tokens do
		table.insert(words, t.text)
	end
	return table.concat(words, " ")
end

test("key row: the Main board's caps and words, each cap a key MixConfig.Keys binds (BC-DJ-19)", function()
	-- catches a row that names a key the panel doesn't bind, or one drawn from a list of its own
	expect(
		line(MixKeyHints.keyboard())
			== "Z CUE A X PLAY A C V NUDGE A F G CROSSFADER N M NUDGE B , CUE B . PLAY B CTRL FINE",
		"the keyboard row: " .. line(MixKeyHints.keyboard())
	)
	local bound: { [string]: boolean } = { [MixKeyHints.cap(MixKeyHints.Fine)] = true }
	for _, keys in MixConfig.Keys.Deck do
		for _, key in keys do
			bound[MixKeyHints.cap(key)] = true
		end
	end
	bound[MixKeyHints.cap(MixConfig.Keys.Crossfader.Left)] = true
	bound[MixKeyHints.cap(MixConfig.Keys.Crossfader.Right)] = true
	for _, t in MixKeyHints.keyboard() do
		expect(t.kind ~= MixKeyHints.TokenKind.Cap or bound[t.text] == true, t.text .. " is no bound key")
	end
end)

test("pad row: the States board's caps and words; caps and action words only, no sentence (item 165.9)", function()
	expect(
		line(MixKeyHints.gamepad()) == "D-PAD MOVE A PRESS RS ADJUST LT RT CROSSFADER X CUE Y PLAY LB FINE B CLOSE",
		"the gamepad row: " .. line(MixKeyHints.gamepad())
	)
	for _, row in { MixKeyHints.keyboard(), MixKeyHints.gamepad() } do
		for _, t in row do
			expect(t.text == string.upper(t.text), t.text .. " is not upper case")
			expect(string.find(t.text, ".", 1, true) == nil or t.text == ".", t.text .. " is a sentence")
			expect(#string.split(t.text, " ") <= 2, t.text .. " is more than an action and its deck")
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_panel_access: " .. #failed .. " failed")
end
