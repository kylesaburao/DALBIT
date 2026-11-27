--!strict
-- MixPanelHeader: the DJ panel header's values (brief 61 BC-DJ-8; the Main board's SONG 2 OF 3 and TURN CAP 9:19, the Phone
-- board's SONG 2 OF 3), pure (values passed in, no Roblox API); requires MixConfig and MixNames.
--   MixPanelHeader.song(played) -> string     the song on now, of MixConfig.Turn.Songs: played is how many tracks have been
--                                             on air this turn (the line strip's Played), at least the first, at most the last
--   MixPanelHeader.cap(secondsLeft?) -> string?   the turn cap's minutes and seconds left (MixNames.Words.Clock), rounded up,
--                                             never under 0:00; nil when no cap is known
--   MixPanelHeader.lineNotice(raw, panelShown) -> string?   the deck holder's line notice for the header's tag (brief 86 item 7.7):
--                                             raw is the Player attribute MixLineNames.Mine.Notice (the server sets it for
--                                             MixLineConfig.Notice.Seconds and clears it after, so the tag ends with it);
--                                             nil unless the panel is shown (the player holds a deck or its read-only seat) and
--                                             raw is non-empty words
--   MixPanelHeader.covers(tag, row) -> boolean   the tag's rect lies over the row's (both rects {x, y, w, h}, either may be nil): on
--                                             a deck tab the tag takes the track title's place, so the title row hides then;
--                                             in the full header it is clear of every row
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelHeader. Tested by tests/mix_panel_header.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")

local SONG_OF = "%d OF %d" -- the song on now and the turn's songs
local MINUTE = 60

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

function MixPanelHeader.lineNotice(raw: unknown, panelShown: boolean): string?
	if panelShown and type(raw) == "string" and raw ~= "" then
		return raw
	end
	return nil
end

return table.freeze(MixPanelHeader)
