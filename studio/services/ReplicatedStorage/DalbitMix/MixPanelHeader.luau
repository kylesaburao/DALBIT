--!strict
-- MixPanelHeader: the DJ panel header's values (brief 61 BC-DJ-8; the Main board's SONG 2 OF 3 and TURN CAP 9:19, the Phone
-- board's SONG 2 OF 3), pure (values passed in, no Roblox API); requires MixConfig, MixLayoutCtx (the Entry type), MixNames and MixPanelNames.
--   MixPanelHeader.song(played) -> string     the song on now, of MixConfig.Turn.Songs: played is how many tracks have been
--                                             on air this turn (the line strip's Played), at least the first, at most the last
--   MixPanelHeader.cap(secondsLeft?) -> string?   the turn cap's minutes and seconds left (MixNames.Words.Clock), rounded up,
--                                             never under 0:00; nil when no cap is known
--   MixPanelHeader.lineNotice(raw, panelShown) -> string?   the deck holder's line notice for the header's tag (brief 86 item 7.7):
--                                             raw is the Player attribute MixLineNames.Mine.Notice (the server sets it for
--                                             MixLineConfig.Notice.Seconds and clears it after, so the tag ends with it);
--                                             nil unless the panel is shown (the player holds a deck or its read-only seat) and
--                                             raw is non-empty words
--   MixPanelHeader.opensPanel(raw, panelShown, open) -> boolean   a line notice that has just arrived opens the DECKS panel
--                                             (brief 86 item 7.8): the player has the panel (panelShown), it is closed (open
--                                             false) and raw would show a tag (lineNotice); the caller asks once per change of
--                                             the attribute, never per paint
--   MixPanelHeader.covers(tag, row) -> boolean   the tag's rect lies over the row's (both rects {x, y, w, h}, either may be nil): on
--                                             a deck tab the tag takes the track title's place, so the title row hides then;
--                                             in the full header it is clear of every row
--   MixPanelHeader.covered(tagName, elements) -> { string }   the names of every element the tag lies over, sorted: the one set
--                                             the view hides while the tag shows and the layout test allows to overlap it. elements
--                                             are the layout's (MixPanelLayout's Result.elements); the tag, its ancestors and
--                                             descendants, containers, overlays and regions are never covered (a container only
--                                             holds, an overlay opens over the panel, a region is never drawn)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelHeader. Tested by tests/mix_panel_header.luau.
local MixConfig = require("./MixConfig")
local MixLayoutCtx = require("./MixLayoutCtx")
local MixNames = require("./MixNames")
local MixPanelNames = require("./MixPanelNames")

local Kind = MixPanelNames.Kind

local SONG_OF = "%d OF %d" -- the song on now and the turn's songs
local MINUTE = 60
local MAX_DEPTH = 32 -- a parent chain is never this deep; the bound keeps a malformed one from looping

local MixPanelHeader = {}

function MixPanelHeader.song(played: number): string
	local songs = MixConfig.Turn.Songs
	return string.format(SONG_OF, math.clamp(played, 1, songs), songs)
end

function MixPanelHeader.cap(secondsLeft: number?): string?
	if secondsLeft == nil then
		return nil
	end
	local whole = math.max(0, math.ceil(secondsLeft))
	return string.format(MixNames.Words.Clock, whole // MINUTE, whole % MINUTE)
end

export type Rect = { x: number, y: number, w: number, h: number }

function MixPanelHeader.covers(tag: Rect?, row: Rect?): boolean
	if tag == nil or row == nil then
		return false
	end
	return tag.x < row.x + row.w and row.x < tag.x + tag.w and tag.y < row.y + row.h and row.y < tag.y + tag.h
end

local function descends(elements: { [string]: MixLayoutCtx.Entry }, name: string, ancestor: string): boolean
	local at = elements[name]
	local hops = 0
	while at ~= nil and at.parent ~= nil and hops < MAX_DEPTH do
		if at.parent == ancestor then
			return true
		end
		at = elements[at.parent]
		hops += 1
	end
	return false
end

local NEVER_COVERED: { [string]: boolean } = {
	[Kind.Container] = true,
	[Kind.Overlay] = true,
	[Kind.Region] = true,
}

function MixPanelHeader.covered(tagName: string, elements: { [string]: MixLayoutCtx.Entry }): { string }
	local tag = elements[tagName]
	local names: { string } = {}
	if tag == nil then
		return names
	end
	for name, element in elements do
		if
			name ~= tagName
			and NEVER_COVERED[element.kind] ~= true
			and MixPanelHeader.covers(tag.rect, element.rect)
			and not descends(elements, tagName, name)
			and not descends(elements, name, tagName)
		then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

function MixPanelHeader.lineNotice(raw: unknown, panelShown: boolean): string?
	if panelShown and type(raw) == "string" and raw ~= "" then
		return raw
	end
	return nil
end

function MixPanelHeader.opensPanel(raw: unknown, panelShown: boolean, open: boolean): boolean
	return not open and MixPanelHeader.lineNotice(raw, panelShown) ~= nil
end

return table.freeze(MixPanelHeader)
