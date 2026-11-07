--!strict
-- The flashing-lights notice's rule (brief 46 item 61; Kit.Settings.FlashNotice): whether it shows on an entry to a show
-- venue, and when one sent to the screen counts as seen. Pure Luau: no Roblox API, values passed in (studio/player/tests/flash_notice.luau); FlashNotice is its glue.
--   FlashNoticeRules.read(names, get, session) -> Reading
--       the player's settings as they stand: names { seen: venue id -> flag name; prefix: the attribute prefix; reduce:
--       reduce motion's attribute }, get(attribute) a player attribute's value, session the venues shown already this
--       session or on their way to the screen (sent). loaded only once reduce motion and every venue's flag have arrived as booleans, which the settings
--       server sets together; seen holds the stored flags and the session's venues
--   FlashNoticeRules.shouldShow(venue, seen, reduceMotion, loaded) -> boolean
--       whether an entry to venue (nil: outside them all) shows the notice: never before the load, never with reduce
--       motion on, once per venue
--   FlashNoticeRules.pick(forms, fullW, tightW, tightSmallW, room, panelOpen) -> (words?, small)
--       which of forms { full, tight } a pill shows on one row and whether at the house's smaller text size: the first to
--       fit room of full (fullW), tight (tightW), then tight at the smaller size (tightSmallW, small true), all in the px
--       of room (MoonRules.toastWidth, MoonRules.toastRoom). None fitting: nil to hold it while an edge panel is open
--       (closing the panel gives it the screen), and tight at the Chip size with none open, since nothing would ever
--       release it
--   FlashNoticeRules.sighting(minimum) -> Sighting
--       one notice's time in view, added up over its spells: sighting.note(visible, now) records whether it is in view
--       at the time now and returns the seconds left until it has been for minimum (at or below 0: it counts as seen, and
--       stays so); nil while it is out of view and short of minimum
--   FlashNoticeRules.sent(session, venue)
--       a notice is on its way for venue: no second one while it is queued or on screen, in view or hidden
--   FlashNoticeRules.settle(session, venue, counted) -> boolean
--       a sent notice's end: counted, the venue stays in the session and the result says to mark its flag; not counted,
--       it leaves the session unmarked, due again at the next ask
-- ModuleScript at ReplicatedStorage.DalbitPlayer.FlashNoticeRules. Mirror of studio/player/client/FlashNoticeRules.luau
-- in the project folder.
local FlashNoticeRules = {}

export type Names = { seen: { [string]: string }, prefix: string, reduce: string }
export type Reading = { loaded: boolean, reduceMotion: boolean, seen: { [string]: boolean } }
export type Forms = { full: string, tight: string }
export type Sighting = { note: (visible: boolean, now: number) -> number? }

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

function FlashNoticeRules.pick(
	forms: Forms,
	fullW: number,
	tightW: number,
	tightSmallW: number,
	room: number,
	panelOpen: boolean
): (string?, boolean)
	if fullW <= room then
		return forms.full, false
	end
	if tightW <= room then
		return forms.tight, false
	end
	if tightSmallW <= room then
		return forms.tight, true
	end
	if panelOpen then
		return nil, false
	end
	return forms.tight, false
end

function FlashNoticeRules.sighting(minimum: number): Sighting
	local total = 0
	local since: number? = nil
	return table.freeze({
		note = function(visible: boolean, now: number): number?
			if since ~= nil then
				total += now - since
			end
			since = if visible then now else nil
			local left = minimum - total
			return if visible or left <= 0 then left else nil
		end,
	})
end

function FlashNoticeRules.sent(session: { [string]: boolean }, venue: string)
	session[venue] = true
end

function FlashNoticeRules.settle(session: { [string]: boolean }, venue: string, counted: boolean): boolean
	if not counted then
		session[venue] = nil
	end
	return counted
end

return table.freeze(FlashNoticeRules)
