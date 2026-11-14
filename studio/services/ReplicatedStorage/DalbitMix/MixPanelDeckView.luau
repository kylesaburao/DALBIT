--!strict
-- MixPanelDeckView: the hall player DJ panel's per-deck view state, pure (no Roblox API; requires MixGridRules,
-- MixNames and MixPanelNames). What the DJ has set on the panel itself and the server never sees: which decks show their
-- TOOLS page, and each deck's shared size and QUANTIZE (MixGridRules.Settings), which LOOP and the jump arrows send.
--   new() -> State                          every page closed, every deck's settings at the defaults (MixGridRules.new)
--   toolsOpen(state, id) -> boolean          whether the deck shows its page
--   setTools(state, id, open)                opens or closes one deck's page; the other deck's is its own
--   closeTools(state)                        every page closed (the panel closed, or the player lost the decks)
--   press(state, part, id) -> Outcome?       the local effect of a deck button: Tools toggles the page, Back closes it, Size
--                                            cycles the shared size, Quantize flips QUANTIZE; nil for any other part. The
--                                            outcome says whether the layout changed and where the gamepad focus goes
--   settings(state, id) -> Settings          the deck's size and quantize (the live table: do not keep it)
--   loopWord(size) -> string                 the LOOP pad's words at a size (MixPanelNames.Words.Loop)
--   flipFocus(id, open) -> string            the focus after a page opens (JUMP BACK) or closes (the deck's TOOLS)
--   emptyBlocks(part) -> boolean             whether a deck part is unavailable while its deck has no track: the hot cue
--                                            pads and every control but LOAD, TOOLS and BACK (the jog and tempo are the deck's; MixPanelAccess also refuses TOOLS while the page is closed)
--   jumpBlocked(part, position, duration) -> boolean   whether a jump arrow (JumpBack, JumpFwd) has nowhere to go: the
--                                            playhead is at the start (back) or the end (forward) of the loaded track; false for any
--                                            other part; JumpFwd is never blocked while the length is unknown (no track: emptyBlocks says so)
-- Types: State, Outcome. Tested by tests/mix_panel_deck_view.luau.
local MixGridRules = require("./MixGridRules")
local MixNames = require("./MixNames")
local MixPanelNames = require("./MixPanelNames")

local DeckPart = MixPanelNames.DeckPart

export type State = {
	tools: { [string]: boolean },
	grid: { [string]: MixGridRules.Settings },
}
export type Outcome = { relayout: boolean, focus: string? }

-- the controls an empty deck refuses: the face and the page but for the ways to LOAD and to leave the page (TOOLS is
-- refused too while its page is closed: MixPanelAccess)
local EMPTY_BLOCKS: { [string]: boolean } = {
	[DeckPart.Cue] = true,
	[DeckPart.Play] = true,
	[DeckPart.Sync] = true,
	[DeckPart.Loop] = true,
	[DeckPart.Brake] = true,
	[DeckPart.Size] = true,
	[DeckPart.JumpBack] = true,
	[DeckPart.JumpFwd] = true,
	[DeckPart.Halve] = true,
	[DeckPart.Double] = true,
	[DeckPart.BrakeLength] = true,
	[DeckPart.Key] = true,
	[DeckPart.Quantize] = true,
}
for _, part in MixPanelNames.PadParts do
	EMPTY_BLOCKS[part] = true
end
table.freeze(EMPTY_BLOCKS)

local MixPanelDeckView = {}

function MixPanelDeckView.new(): State
	local state: State = { tools = {}, grid = {} }
	for _, id in MixNames.Deck.Ids do
		state.tools[id] = false
		state.grid[id] = MixGridRules.new()
	end
	return state
end

function MixPanelDeckView.toolsOpen(state: State, id: string): boolean
	return state.tools[id] == true
end

function MixPanelDeckView.setTools(state: State, id: string, open: boolean)
	state.tools[id] = open
end

function MixPanelDeckView.closeTools(state: State)
	for id in state.tools do
		state.tools[id] = false
	end
end

function MixPanelDeckView.settings(state: State, id: string): MixGridRules.Settings
	return state.grid[id]
end

function MixPanelDeckView.loopWord(size: number): string
	return string.format(MixPanelNames.Words.Loop, size)
end

function MixPanelDeckView.flipFocus(id: string, open: boolean): string
	return MixPanelNames.deck(id, if open then DeckPart.JumpBack else DeckPart.Tools)
end

function MixPanelDeckView.emptyBlocks(part: string): boolean
	return EMPTY_BLOCKS[part] == true
end

function MixPanelDeckView.jumpBlocked(part: string, position: number, duration: number?): boolean
	if part == DeckPart.JumpBack then
		return position <= 0
	elseif part == DeckPart.JumpFwd then
		return duration ~= nil and position >= duration
	end
	return false
end

function MixPanelDeckView.press(state: State, part: string, id: string): Outcome?
	if part == DeckPart.Tools or part == DeckPart.Back then
		local open = part == DeckPart.Tools and not MixPanelDeckView.toolsOpen(state, id)
		-- on a phone the header's TOOLS reads BACK while open: pressing it again closes the page
		MixPanelDeckView.setTools(state, id, open)
		return { relayout = true, focus = MixPanelDeckView.flipFocus(id, open) }
	elseif part == DeckPart.Size then
		local grid = state.grid[id]
		grid.size = MixGridRules.cycleSize(grid.size)
		return { relayout = false, focus = nil }
	elseif part == DeckPart.Quantize then
		local grid = state.grid[id]
		grid.quantize = not grid.quantize
		return { relayout = false, focus = nil }
	end
	return nil
end

return table.freeze(MixPanelDeckView)
