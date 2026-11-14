--!strict
-- Offline test of the DJ panel's per-deck view state (DalbitMix/MixPanelDeckView.luau, with MixPanelAccess's empty-deck rule
-- and MixPanelNames' focus rows): the TOOLS page, the shared size and QUANTIZE, the focus after a flip and what an empty
-- deck refuses (brief 61 items 213 to 216, 222 to 226). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_deck_view.luau
local MixConfig = require("../MixConfig")
local MixGridRules = require("../MixGridRules")
local MixNames = require("../MixNames")
local MixPanelAccess = require("../MixPanelAccess")
local MixPanelDeckView = require("../MixPanelDeckView")
local MixPanelNames = require("../MixPanelNames")

local DeckPart = MixPanelNames.DeckPart
local Deck = MixNames.Deck

local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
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

test("pages: TOOLS opens one deck's page, BACK closes it, the other deck is its own", function()
	local state = MixPanelDeckView.new()
	expect(
		not MixPanelDeckView.toolsOpen(state, Deck.A) and not MixPanelDeckView.toolsOpen(state, Deck.B),
		"a page opens shut"
	)
	local opened = MixPanelDeckView.press(state, DeckPart.Tools, Deck.A)
	expect(
		opened ~= nil and opened.relayout and MixPanelDeckView.toolsOpen(state, Deck.A),
		"TOOLS did not open deck A's page"
	)
	expect(not MixPanelDeckView.toolsOpen(state, Deck.B), "deck B's page opened with deck A's")
	MixPanelDeckView.press(state, DeckPart.Tools, Deck.A)
	expect(not MixPanelDeckView.toolsOpen(state, Deck.A), "the header's TOOLS (BACK while open) did not close the page")
	MixPanelDeckView.press(state, DeckPart.Tools, Deck.B)
	MixPanelDeckView.press(state, DeckPart.Back, Deck.B)
	expect(not MixPanelDeckView.toolsOpen(state, Deck.B), "BACK did not close the page")
	MixPanelDeckView.press(state, DeckPart.Tools, Deck.A)
	MixPanelDeckView.press(state, DeckPart.Tools, Deck.B)
	MixPanelDeckView.closeTools(state)
	expect(
		not MixPanelDeckView.toolsOpen(state, Deck.A) and not MixPanelDeckView.toolsOpen(state, Deck.B),
		"closeTools left a page"
	)
end)

test("focus: opening the page lands on JUMP BACK, closing it on that deck's TOOLS", function()
	local state = MixPanelDeckView.new()
	local open = MixPanelDeckView.press(state, DeckPart.Tools, Deck.B)
	expect(
		open ~= nil and open.focus == MixPanelNames.deck(Deck.B, DeckPart.JumpBack),
		"the page did not focus JUMP BACK"
	)
	local back = MixPanelDeckView.press(state, DeckPart.Back, Deck.B)
	expect(back ~= nil and back.focus == MixPanelNames.deck(Deck.B, DeckPart.Tools), "BACK did not focus TOOLS")
end)

test(
	"grid: SIZE cycles the deck's own size through MixConfig.Grid.Sizes and QUANTIZE flips, neither changing the layout",
	function()
		local state = MixPanelDeckView.new()
		local settings = MixPanelDeckView.settings(state, Deck.A)
		expect(
			settings.size == MixConfig.Grid.DefaultSize and settings.quantize == MixConfig.Grid.Quantize,
			"the defaults are not MixConfig.Grid's"
		)
		local seen = 0
		repeat
			local outcome = MixPanelDeckView.press(state, DeckPart.Size, Deck.A)
			expect(outcome ~= nil and not outcome.relayout, "SIZE changed the layout")
			seen += 1
		until settings.size == MixConfig.Grid.DefaultSize or seen > #MixConfig.Grid.Sizes
		expect(seen == #MixConfig.Grid.Sizes, "SIZE did not cycle every size once")
		expect(
			MixPanelDeckView.settings(state, Deck.B).size == MixConfig.Grid.DefaultSize,
			"deck B's size moved with deck A's"
		)
		MixPanelDeckView.press(state, DeckPart.Quantize, Deck.A)
		expect(not settings.quantize, "QUANTIZE stayed on")
		MixPanelDeckView.press(state, DeckPart.Quantize, Deck.A)
		expect(settings.quantize, "QUANTIZE stayed off")
		expect(MixPanelDeckView.press(state, DeckPart.Loop, Deck.A) == nil, "LOOP is a request, not a view change")
		expect(MixGridRules.validSize(settings.size), "the size left the offered ones")
	end
)

test("words: the LOOP pad carries the shared size", function()
	for _, size in MixConfig.Grid.Sizes do
		expect(MixPanelDeckView.loopWord(size) == string.format(MixPanelNames.Words.Loop, size), "the LOOP words")
	end
	expect(
		#MixPanelNames.Text[DeckPart.Loop] >= #MixPanelDeckView.loopWord(MixConfig.Grid.Sizes[#MixConfig.Grid.Sizes]),
		"the layout's LOOP words are not the longest"
	)
end)

test(
	"empty deck: everything but LOAD and BACK is unavailable, TOOLS too while its page is closed, and a deck with a track keeps all",
	function()
		local mine = { [Deck.A] = true, [Deck.B] = true }
		local empty: MixPanelAccess.Access =
			{ mode = MixPanelAccess.Mode.Owner, mine = mine, empty = { [Deck.A] = true } }
		local loaded: MixPanelAccess.Access = { mode = MixPanelAccess.Mode.Owner, mine = mine, empty = {} }
		local live = { DeckPart.Load, DeckPart.Back }
		local dead: { string } = {
			DeckPart.Cue,
			DeckPart.Play,
			DeckPart.Sync,
			DeckPart.Loop,
			DeckPart.Brake,
			DeckPart.Size,
			DeckPart.JumpBack,
			DeckPart.JumpFwd,
			DeckPart.Halve,
			DeckPart.Double,
			DeckPart.BrakeLength,
			DeckPart.Key,
			DeckPart.Quantize,
		}
		table.insert(dead, DeckPart.Tools) -- the page cannot open on an empty deck (the board's face frame)
		for _, pad in MixPanelNames.PadParts do
			table.insert(dead, pad)
		end
		for _, name in live do
			expect(
				MixPanelAccess.available(MixPanelNames.deck(Deck.A, name), empty),
				`{name} is refused on an empty deck`
			)
		end
		for _, name in dead do
			expect(
				not MixPanelAccess.available(MixPanelNames.deck(Deck.A, name), empty),
				`{name} acts on an empty deck`
			)
			expect(
				MixPanelAccess.available(MixPanelNames.deck(Deck.A, name), loaded),
				`{name} is refused on a loaded deck`
			)
			expect(
				MixPanelAccess.available(MixPanelNames.deck(Deck.B, name), empty),
				`{name} on deck B followed deck A's emptiness`
			)
		end
		-- a deck that empties under its open page keeps the TOOLS button that reads BACK live (the board's empty page frame)
		local paged: MixPanelAccess.Access =
			{ mode = MixPanelAccess.Mode.Owner, mine = mine, empty = { [Deck.A] = true }, tools = { [Deck.A] = true } }
		expect(
			MixPanelAccess.available(MixPanelNames.deck(Deck.A, DeckPart.Tools), paged),
			"BACK is refused on an empty deck's open page"
		)
		expect(
			not MixPanelAccess.available(MixPanelNames.deck(Deck.A, DeckPart.Cue), paged),
			"CUE acts on an empty deck's open page"
		)
		expect(
			MixPanelAccess.available(MixPanelNames.deck(Deck.A, DeckPart.Jog), empty),
			"the jog went with the empty deck"
		)
	end
)

test(
	"focus rows: the face runs pads, TOOLS, LOAD, CUE, PLAY, SYNC, LOOP, BRAKE and the page JUMP BACK to QUANTIZE, each reaching the next",
	function()
		local function names(parts: { string }): { [string]: boolean }
			local out: { [string]: boolean } = {}
			for _, part in parts do
				out[MixPanelNames.deck(Deck.A, part)] = true
			end
			return out
		end
		local face = {
			DeckPart.Tools,
			DeckPart.Load,
			DeckPart.Sync,
			DeckPart.Cue,
			DeckPart.Loop,
			DeckPart.Play,
			DeckPart.Brake,
			DeckPart.Jog,
		}
		local page = {
			DeckPart.JumpBack,
			DeckPart.Size,
			DeckPart.JumpFwd,
			DeckPart.Halve,
			DeckPart.Double,
			DeckPart.Back,
			DeckPart.BrakeLength,
			DeckPart.Cue,
			DeckPart.Key,
			DeckPart.Play,
			DeckPart.Quantize,
		}
		for _, set in { face, page } do
			local graph = MixPanelNames.focusGraph(names(set))
			for _, part in set do
				local name = MixPanelNames.deck(Deck.A, part)
				expect(graph[name] ~= nil, `{part} is not on the graph`)
				local links = graph[name]
				expect(
					links.Up ~= nil or links.Down ~= nil or links.Left ~= nil or links.Right ~= nil,
					`{part} reaches nothing`
				)
			end
		end
		local pageGraph = MixPanelNames.focusGraph(names(page))
		expect(
			pageGraph[MixPanelNames.deck(Deck.A, DeckPart.JumpBack)].Down == MixPanelNames.deck(Deck.A, DeckPart.Back),
			"JUMP BACK does not lead down to BACK"
		)
		expect(
			pageGraph[MixPanelNames.deck(Deck.A, DeckPart.Back)].Right
				== MixPanelNames.deck(Deck.A, DeckPart.BrakeLength),
			"BACK does not lead right to the BRAKE length"
		)
	end
)

test(
	"a jump arrow with nowhere to go is blocked: back at the start, forward at the end, neither mid-track or for other parts",
	function()
		local duration = 200
		expect(MixPanelDeckView.jumpBlocked(DeckPart.JumpBack, 0, duration), "JUMP BACK at 0:00 reads available")
		expect(not MixPanelDeckView.jumpBlocked(DeckPart.JumpBack, 1, duration), "JUMP BACK mid-track reads blocked")
		expect(
			not MixPanelDeckView.jumpBlocked(DeckPart.JumpBack, duration, duration),
			"JUMP BACK at the end reads blocked"
		)
		expect(
			MixPanelDeckView.jumpBlocked(DeckPart.JumpFwd, duration, duration),
			"JUMP FWD at the end reads available"
		)
		expect(not MixPanelDeckView.jumpBlocked(DeckPart.JumpFwd, 0, duration), "JUMP FWD at the start reads blocked")
		expect(not MixPanelDeckView.jumpBlocked(DeckPart.JumpFwd, 0, nil), "JUMP FWD with no length reads blocked")
		expect(not MixPanelDeckView.jumpBlocked(DeckPart.Loop, 0, duration), "another part reads blocked")
	end
)

test("a press on a blocked jump arrow is refused and an available one passes (MixPanelAccess.playhead)", function()
	local duration = 200
	local head = 0
	local access: MixPanelAccess.Access = {
		mode = MixPanelAccess.Mode.Owner,
		mine = { [Deck.A] = true },
		empty = {},
		playhead = function(_id: string)
			return head, duration
		end,
	}
	local back = MixPanelNames.deck(Deck.A, DeckPart.JumpBack)
	local fwd = MixPanelNames.deck(Deck.A, DeckPart.JumpFwd)
	expect(not MixPanelAccess.available(back, access), "JUMP BACK acts at the start")
	expect(MixPanelAccess.available(fwd, access), "JUMP FWD is refused at the start")
	head = duration
	expect(MixPanelAccess.available(back, access), "JUMP BACK is refused at the end")
	expect(not MixPanelAccess.available(fwd, access), "JUMP FWD acts at the end")
	head = 50
	expect(MixPanelAccess.available(back, access) and MixPanelAccess.available(fwd, access), "mid-track arrows refused")
	expect(MixPanelAccess.available(MixPanelNames.deck(Deck.A, DeckPart.Loop), access), "the playhead gated LOOP")
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
