--!strict
-- MixPanelAccess: which of the hall DJ panel's controls the local player may use, and the words that say whose they are (the
-- States board; brief 61 items 153.3 and 157 BC-DJ-18; docs/detail-notes/61/dj-workflow.md "Turn end and handover" and "Back to
-- back"). Pure Luau, no Roblox API; requires MixNames, MixPanelInputRules and MixPanelNames. One predicate serves the view's
-- unavailable look (ring and text Kit.Display's Disabled) and the input (no press, key or focus acts on an unavailable control).
--   MixPanelAccess.mode(owns, lineState) -> ModeName   Owner while the player owns a deck; ReadOnly once their handover is
--       taken (MixNames.LineState.HandingOver: the incoming DJ holds the decks and this player's last song plays out), until the
--       line clocks them out; else Closed
--   MixPanelAccess.available(name, access) -> boolean   access: { mode, mine (deck id -> the player owns it), empty? (deck id -> it has no track), tools? (deck id -> its TOOLS page is open), playhead? (deck id -> position, duration? now: a jump arrow MixPanelDeckView.jumpBlocked blocks is refused) }. Owner: every
--       control but a deck's or its channel strip's when another player owns that deck (a back to back partner's), whose
--       meter still reads; an empty deck refuses the hot cue pads and the controls of MixPanelDeckView.emptyBlocks, and keeps LOAD and BACK, and refuses TOOLS unless its page is already open (the TOOLS button that reads BACK then closes it, and a deck that empties under an open page keeps BACK live); the crossfader, HYPE and the panel's own controls are shared. ReadOnly: only the way out (MORE,
--       its menu's LEAVE DECKS and the LEAVE confirm), the tabs and the DECKS disc; every other control, the crossfader
--       included, is shown and does nothing. Closed: nothing
--   MixPanelAccess.deckWord(id, holder?) -> string   the deck's name row: DECK A, or DECK B JOON while another player
--       (holder, their name) owns it
--   MixPanelAccess.title(mode, holder?) -> string?   the header's words while ReadOnly: JOON HAS THE DECKS; nil otherwise
-- Names: Mode. Types: ModeName, Access. Tested by tests/mix_panel_access.luau.
local MixNames = require("./MixNames")
local MixPanelInputRules = require("./MixPanelInputRules")
local MixPanelDeckView = require("./MixPanelDeckView")
local MixPanelNames = require("./MixPanelNames")

local Element, ChannelPart, DeckPart = MixPanelNames.Element, MixPanelNames.ChannelPart, MixPanelNames.DeckPart
local Words, Deck = MixNames.Words, MixNames.Deck

export type ModeName = "Owner" | "ReadOnly" | "Closed"
export type Access = {
	mode: ModeName,
	mine: { [string]: boolean },
	empty: { [string]: boolean }?,
	tools: { [string]: boolean }?,
	playhead: ((deckId: string) -> (number, number?))?,
}

local Mode = table.freeze({
	Owner = "Owner" :: ModeName,
	ReadOnly = "ReadOnly" :: ModeName,
	Closed = "Closed" :: ModeName,
})

-- what still acts on a read-only panel: the way out and moving about the panel
local LEAVE_PATH: { [string]: boolean } = table.freeze({
	[Element.More] = true,
	[Element.MoreMenu] = true,
	[Element.MoreLeave] = true,
	[Element.DecksDisc] = true,
	[Element.TabDeckA] = true,
	[Element.TabMixer] = true,
	[Element.TabDeckB] = true,
})

local MixPanelAccess = {}
MixPanelAccess.Mode = Mode
MixPanelAccess.LeavePath = LEAVE_PATH

function MixPanelAccess.mode(owns: boolean, lineState: string?): ModeName
	if owns then
		return Mode.Owner
	elseif lineState == MixNames.LineState.HandingOver then
		return Mode.ReadOnly
	end
	return Mode.Closed
end

function MixPanelAccess.available(name: string, access: Access): boolean
	if access.mode == Mode.Closed then
		return false
	elseif access.mode == Mode.ReadOnly then
		return LEAVE_PATH[name] == true
	end
	local target = MixPanelInputRules.target(name)
	if target == nil or target.deck == nil then
		return true
	end
	local deckId = target.deck :: string
	local empty = access.empty
	if empty ~= nil and empty[deckId] == true then
		local tools = access.tools
		local pageOpen = tools ~= nil and tools[deckId] == true
		-- a deck with no track has nothing for these to act on, nor a page to open (an open page's BACK and LOAD stay live)
		if MixPanelDeckView.emptyBlocks(target.part) or (target.part == DeckPart.Tools and not pageOpen) then
			return false
		end
	end
	local playhead = access.playhead
	if playhead ~= nil and (target.part == DeckPart.JumpBack or target.part == DeckPart.JumpFwd) then
		-- an arrow with nowhere to go does nothing, as on an empty deck
		if MixPanelDeckView.jumpBlocked(target.part, playhead(deckId)) then
			return false
		end
	end
	return access.mine[deckId] == true or target.part == ChannelPart.Meter
end

function MixPanelAccess.deckWord(id: string, holder: string?): string
	local word = if id == Deck.A then Words.DeckA else Words.DeckB
	if holder == nil or holder == "" then
		return word
	end
	return string.format(Words.DeckOf, word, holder)
end

function MixPanelAccess.title(mode: string, holder: string?): string?
	if mode ~= Mode.ReadOnly or holder == nil or holder == "" then
		return nil
	end
	return string.format(Words.HasDecks, holder)
end

return table.freeze(MixPanelAccess)
