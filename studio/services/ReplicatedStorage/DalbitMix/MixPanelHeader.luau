--!strict
-- MixPanelHeader: the DJ panel header's values (brief 61 BC-DJ-8; the Main board's SONG 2 OF 3 and TURN CAP 9:19, the Phone
-- board's SONG 2 OF 3), pure (values passed in, no Roblox API); requires MixConfig and MixNames.
--   MixPanelHeader.song(played) -> string     the song on now, of MixConfig.Turn.Songs: played is how many tracks have been
--                                             on air this turn (the line strip's Played), at least the first, at most the last
--   MixPanelHeader.cap(secondsLeft?) -> string?   the turn cap's minutes and seconds left (MixNames.Words.Clock), rounded up,
--                                             never under 0:00; nil when no cap is known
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

return table.freeze(MixPanelHeader)
