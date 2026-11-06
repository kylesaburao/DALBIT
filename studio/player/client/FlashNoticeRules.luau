--!strict
-- The flashing-lights notice's rule (brief 46 item 61; Kit.Settings.FlashNotice): whether it shows on an entry to a show
-- venue. Pure Luau: no Roblox API, values passed in (studio/player/tests/flash_notice.luau); FlashNotice is its glue.
--   FlashNoticeRules.read(names, get, session) -> Reading
--       the player's settings as they stand: names { seen: venue id -> flag name; prefix: the attribute prefix; reduce:
--       reduce motion's attribute }, get(attribute) a player attribute's value, session the venues shown already this
--       session. loaded only once reduce motion and every venue's flag have arrived as booleans, which the settings
--       server sets together; seen holds the stored flags and the session's venues
--   FlashNoticeRules.shouldShow(venue, seen, reduceMotion, loaded) -> boolean
--       whether an entry to venue (nil: outside them all) shows the notice: never before the load, never with reduce
--       motion on, once per venue
-- ModuleScript at ReplicatedStorage.DalbitPlayer.FlashNoticeRules. Mirror of studio/player/client/FlashNoticeRules.luau
-- in the project folder.
local FlashNoticeRules = {}

export type Names = { seen: { [string]: string }, prefix: string, reduce: string }
export type Reading = { loaded: boolean, reduceMotion: boolean, seen: { [string]: boolean } }

function FlashNoticeRules.read(names: Names, get: (string) -> any, session: { [string]: boolean }): Reading
	local reduce = get(names.reduce)
	local loaded = type(reduce) == "boolean"
	local seen: { [string]: boolean } = {}
	for venue, flag in names.seen do
		local value = get(names.prefix .. flag)
		if type(value) ~= "boolean" then
			loaded = false
		end
		seen[venue] = value == true or session[venue] == true
	end
	return { loaded = loaded, reduceMotion = reduce == true, seen = seen }
end

function FlashNoticeRules.shouldShow(
	venue: string?,
	seen: { [string]: boolean },
	reduceMotion: boolean,
	loaded: boolean
): boolean
	return venue ~= nil and loaded and not reduceMotion and seen[venue] ~= true
end

return table.freeze(FlashNoticeRules)
