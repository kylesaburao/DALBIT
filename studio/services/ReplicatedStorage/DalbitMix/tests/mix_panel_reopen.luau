--!strict
-- Offline test of the DJ panel's reopen prompt rules (DalbitMix/MixPanelReopen.luau; brief 61 item 198): the prompt shows
-- only while the player has the panel and it is closed, and it hangs on the venue's deck part where there is one, else on
-- the JOIN point's part. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_reopen.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLineNames = require("../MixLineNames")
local MixNames = require("../MixNames")
local MixPanelReopen = require("../MixPanelReopen")

local Console = MixLineNames.Console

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

test("shows while a deck is owned and the panel is closed (catches no way back to a closed panel)", function()
	expect(MixPanelReopen.shown(true, false), "owned and closed: hidden")
end)

test("hides while the panel is open (catches a prompt beside the panel it would open)", function()
	expect(not MixPanelReopen.shown(true, true), "owned and open: shown")
end)

test("hides while no deck is owned (catches the prompt shown to a player off the decks)", function()
	expect(not MixPanelReopen.shown(false, false), "not owned, closed: shown")
	expect(not MixPanelReopen.shown(false, true), "not owned, open: shown")
end)

test(
	"the line's LEAVE THE DECKS prompt shows only while the panel is open (catches LEAVE showing on a closed panel)",
	function()
		local words = MixNames.Words.LeaveDecks
		local closedOnHolder = MixPanelReopen.shown(true, false)
		local openOnHolder = MixPanelReopen.shown(true, true)
		expect(
			not MixPanelReopen.lineShown(words, closedOnHolder),
			"closed panel: LEAVE THE DECKS hidden on every part"
		)
		expect(MixPanelReopen.lineShown(words, openOnHolder), "open panel: LEAVE THE DECKS shown")
		expect(
			MixPanelReopen.lineShown(words, MixPanelReopen.shown(false, false)),
			"a player with no panel keeps the line's prompt"
		)
		expect(not MixPanelReopen.lineShown("", openOnHolder), "no words: hidden")
	end
)

test("anchors to the deck part where the venue has one (catches HANMADANG's prompt left on the floor)", function()
	expect(
		MixPanelReopen.anchor({ [Console.Part] = true, [Console.DeckPart] = true }) == Console.DeckPart,
		"both parts: not the deck part"
	)
	expect(MixPanelReopen.anchor({ [Console.DeckPart] = true }) == Console.DeckPart, "the deck part alone: not it")
end)

test(
	"anchors to the JOIN point's part where there is no deck part (catches the hall and ECLIPSE with no prompt)",
	function()
		expect(MixPanelReopen.anchor({ [Console.Part] = true }) == Console.Part, "the front alone: not it")
		expect(
			MixPanelReopen.anchor({ [Console.Part] = true, [Console.DeckPart] = false }) == Console.Part,
			"a deck part marked absent: not the front"
		)
		expect(MixPanelReopen.anchor({}) == nil, "no part: an anchor")
	end
)

test("its name is its own (catches MixLineHud's prompt search finding it and rewriting its words)", function()
	expect(MixPanelReopen.Name ~= Console.Prompt, "the reopen prompt shares the line prompt's name")
	for _, part in MixPanelReopen.Parts do
		expect(MixPanelReopen.Name ~= part, "the reopen prompt shares a console part's name")
	end
end)

test("its words are a screen word (catches lower case or a middle dot)", function()
	local words = MixNames.Words.OpenDecks
	expect(type(words) == "string" and words ~= "", "no OpenDecks word")
	expect(words == string.upper(words), words .. " is not upper case")
	expect(string.find(words, "\u{00B7}", 1, true) == nil, words .. " has a middle dot")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_panel_reopen: " .. #failed .. " failed")
end
