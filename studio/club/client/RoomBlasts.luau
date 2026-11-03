--!strict
-- ECLIPSE's CO2 jets and confetti on the show core's events (brief 41 item 20, answers 16, 19 and 20): the adapter
-- between the room's event generator and ClubBlasts, ClubBlasts staying its parts' only writer. Each frame it takes the
-- playing track, its song time and the player's comfort and says which path drives the blasts: Mode.Today (the caller
-- runs today's peak drops, ClubPeaks) or Mode.Show (this module has fired the frame's events through deps.fire). Pure
-- Luau, no Roblox API: the caller passes the venue's Show values (docs/detail-notes/show-control/venues.md: ECLIPSE's
-- is Kit.ClubLife.Show), the source, the fire functions and a warn function in, so each venue runs its own object.
--   RoomBlasts.Mode.Today, RoomBlasts.Mode.Show: the path a frame takes (Mode)
--   RoomBlasts.enabledOf(show) -> boolean
--     the venue's Families.Blasts switch: true only when show.Families.Blasts is true
--   RoomBlasts.rowsOf(rooms, warn) -> EventRows
--     the event rows by SceneId from a venue's Show.Rooms (keyed by Show/ShowNames.SceneId field names, each
--     scene's events a Show/RoomNames.EventPermission per family). BASELINE has no row (answer 19). A scene with no
--     row, or a row whose permission isn't an EventPermission, warns once and reads as off for that family.
--   RoomBlasts.jumped(pos, prev, ran, seekJump) -> boolean
--     whether a frame is a discontinuity: no previous position, or the position moved more than seekJump off prev +
--     ran (ran the playback the frame should have advanced, 0 while paused): ClubCues' own seek rule
--   RoomBlasts.new(deps) -> RoomBlasts
--     deps.show is the venue's Show table (its Families.Blasts switch and its Rooms rows); deps.source the room's events (Source, below; nil while no
--     generator is wired: every frame is Mode.Today, warned once when enabled); deps.fire ClubBlasts' API (Fire)
--   blasts.step(frame) -> Mode
--     Mode.Today with the switch off, no source, no track, a track the generator gives no events for, a BASELINE
--     phrase (or a time no scene covers), or the player's reduce motion on. Otherwise Mode.Show, and each event the
--     frame crosses fires once: jets as fire.co2Nozzles(event.emitterIds) when source.accept takes its flash (family
--     RoomFamily.Events, the guard's lowest tier, answer 20), so each step of a left_right or mirrored sequence blasts
--     its own nozzles (an all_at_once step names them all); confetti as fire.confetti() under two gates, below.
--     Sparks and puffs have no renderer here and are skipped (warned once per family). The track's events run through
--     one Show/EventCursor per track (skip_on_seek): a seek either way, a late join, a track change or the music
--     streaming back in resets it at the frame's time, so no old event fires (I06). The cursor advances on every frame
--     of a track with events, Today frames included, whose crossings are dropped, so a scene or comfort change never
--     fires an earlier event late. The generator runs once per track key and its list (an empty one, or none after
--     a raise or a list that makes no cursor) is kept; a nil answer (the source has no events for the track yet, as a
--     venue session before it compiles the track) is asked again on each frame of that track until it gives a list.
-- Reduce motion: nothing flashes here, so jets never fire on the show path; the frame is Mode.Today, today's path,
-- whose jets and confetti run at ClubBlastsConfig.ReduceShare of their rates (and the jets' speed), no flash.
-- Confetti's two gates: today's event-night gate (frame.eventNight, here) and the scene's confetti permission (its
-- event row, which RoomEvents applies when it compiles: event_peak, selected_peak or off). Both must pass; the
-- permission only narrows the event-night rule, never fires confetti on a night without an event.
-- The RoomEvent fields ClubBlasts' API doesn't take (duration, seed) are not used; the intensity is the jet's flash
-- priority within its family, and the emitterIds are the nozzle ids (ClubBlastsLayout.nozzleIds) the jets blast.
-- State: each object's own (its track, cursor, events cache), none at module level.
-- Test: studio/club/tests/blasts_room.luau. ModuleScript at ReplicatedStorage.DalbitClub.RoomBlasts. Mirror of
-- studio/club/client/RoomBlasts.luau.
local ClubWarn = require("./ClubWarn")
local EventCursor = require("./Show/EventCursor")
local RoomEvents = require("./Show/RoomEvents")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")

export type SceneId = ShowTypes.SceneId
export type EventRow = RoomTypes.EventRow
export type RoomEvent = RoomTypes.RoomEvent
export type FlashRequest = RoomTypes.FlashRequest
export type EventPermission = RoomTypes.EventPermission
export type EventRows = { [SceneId]: EventRow }

-- the room's event source: the generator's events for a track over the rows (nil: none, today's path; Show/RoomEvents'
-- compile behind it, the one call site), the scene at a song time (nil: none covers it, BASELINE), and the room flash
-- guard's verdict on one flash (Show/FlashGuard's gate for the events family, at the request's time)
export type Source = {
	events: (trackKey: string, rows: EventRows) -> { RoomEvent }?,
	sceneAt: (trackKey: string, songTime: number) -> SceneId?,
	accept: (request: FlashRequest) -> boolean,
}

-- ClubBlasts' API: one jet blast from the named nozzles, one confetti fall
export type Fire = { co2Nozzles: (ids: { string }) -> (), confetti: () -> () }

export type Deps = {
	show: unknown,
	source: Source?,
	fire: Fire,
	warn: (string) -> (),
}

-- one frame: the playing track (nil: no music), its song time and whether it jumped, and the player's comfort and
-- the night's event flag
export type Frame = {
	trackKey: string?,
	songTime: number,
	discontinuity: boolean,
	reduceMotion: boolean,
	eventNight: boolean,
}

export type Mode = "today" | "show"
local MODE: { Today: Mode, Show: Mode } = { Today = "today", Show = "show" }

export type RoomBlasts = {
	step: (frame: Frame) -> Mode,
	rows: EventRows,
}

local MODULE = "RoomBlasts"
-- the venue Show table's fields read here (venues.md section 1)
local SHOW = table.freeze({ Families = "Families", Blasts = "Blasts", Rooms = "Rooms" })

local RoomBlasts = {}
RoomBlasts.Mode = table.freeze(MODE)

-- every EventPermission value, and every scene by its ShowNames.SceneId field name
local PERMISSION_BY_NAME: { [string]: EventPermission } = table.clone(RoomNames.EventPermission)
local PERMISSIONS: { [string]: EventPermission } = {}
for _, permission: EventPermission in PERMISSION_BY_NAME do
	PERMISSIONS[permission] = permission
end
table.freeze(PERMISSIONS)
local SCENE_BY_NAME: { [string]: SceneId } = table.freeze(table.clone(ShowNames.SceneId))

-- a permission from Kit: an EventPermission value, else off (warned once per scene and family)
local function permissionOf(value: unknown, scene: string, family: string, warnOnce: ClubWarn.Warner): EventPermission
	local permission: EventPermission? = if type(value) == "string" then PERMISSIONS[value] else nil
	if permission == nil then
		warnOnce("a room row's permission isn't an EventPermission, read as off", scene .. "." .. family)
		return RoomNames.EventPermission.Off
	end
	return permission
end

local function rowOf(entry: unknown, scene: string, warnOnce: ClubWarn.Warner): EventRow
	local events = if type(entry) == "table" then (entry :: { [string]: unknown }).events else nil
	local fields: { [string]: unknown } = if type(events) == "table" then events :: { [string]: unknown } else {}
	if type(events) ~= "table" then
		warnOnce("a scene has no room events row, read as off", scene)
	end
	local F = RoomNames.EventFamily
	return table.freeze({
		jets = permissionOf(fields[F.Jets], scene, F.Jets, warnOnce),
		confetti = permissionOf(fields[F.Confetti], scene, F.Confetti, warnOnce),
		sparks = permissionOf(fields[F.Sparks], scene, F.Sparks, warnOnce),
	})
end

-- a field of a table read as unknown: nil when t isn't a table
local function field(t: unknown, name: string): unknown
	return if type(t) == "table" then (t :: { [string]: unknown })[name] else nil
end

function RoomBlasts.enabledOf(show: unknown): boolean
	return field(field(show, SHOW.Families), SHOW.Blasts) == true
end

function RoomBlasts.rowsOf(rooms: unknown, warn: (string) -> ()): EventRows
	local warnOnce = ClubWarn.new(MODULE, warn)
	local byName: { [string]: unknown } = if type(rooms) == "table" then rooms :: { [string]: unknown } else {}
	if type(rooms) ~= "table" then
		warnOnce("the venue's Show.Rooms isn't a table, every scene read as off")
	end
	local rows: EventRows = {}
	for name, id: SceneId in SCENE_BY_NAME do
		if id ~= ShowNames.SceneId.Baseline then
			rows[id] = rowOf(byName[name], name, warnOnce)
		end
	end
	return table.freeze(rows)
end

function RoomBlasts.jumped(pos: number, prev: number?, ran: number, seekJump: number): boolean
	return prev == nil or math.abs(pos - prev - ran) > seekJump
end

-- one track's events: its cursor (nil when it has none) and each event by id, made once per track key
type Track = { cursor: EventCursor.EventCursor?, byId: { [string]: RoomEvent } }
local NO_EVENTS: Track = table.freeze({ cursor = nil, byId = table.freeze({}) })

-- the generator's events for a track as a Track, the generator in pcall: one that raises, or events that make no
-- cursor, give none (warned once per track); nil when the source has none for the track yet (asked again)
local function trackOf(source: Source, trackKey: string, rows: EventRows, warnOnce: ClubWarn.Warner): Track?
	local ok, result = pcall(source.events, trackKey, rows)
	if not ok then
		warnOnce("the event generator raised, today's peaks on this track", trackKey .. ": " .. tostring(result))
		return NO_EVENTS
	end
	local events: { RoomEvent }? = result
	if events == nil then
		return nil
	end
	if #events == 0 then
		return NO_EVENTS
	end
	local made = EventCursor.new(RoomEvents.cursorEvents(events))
	if not made.ok then
		warnOnce("the track's events make no cursor, today's peaks on this track", trackKey .. ": " .. made.reason)
		return NO_EVENTS
	end
	return { cursor = made.value, byId = RoomEvents.byId(events) }
end

-- one crossed event on the show path: jets through the flash guard, confetti on event nights, the rest skipped
local function fireEvent(event: RoomEvent, frame: Frame, source: Source, fire: Fire, warnOnce: ClubWarn.Warner)
	if event.family == RoomNames.EventFamily.Jets then
		local request: FlashRequest = {
			time = event.time,
			family = RoomNames.RoomFamily.Events,
			priority = event.intensity,
			id = event.id,
		}
		if source.accept(request) then
			fire.co2Nozzles(event.emitterIds)
		end
	elseif event.family == RoomNames.EventFamily.Confetti then
		if frame.eventNight then
			fire.confetti()
		end
	else
		warnOnce("an event family with no ECLIPSE renderer here, skipped", event.family)
	end
end

function RoomBlasts.new(deps: Deps): RoomBlasts
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local enabled = RoomBlasts.enabledOf(deps.show)
	local rows = RoomBlasts.rowsOf(field(deps.show, SHOW.Rooms), deps.warn)
	local source = deps.source
	if enabled and source == nil then
		warnOnce("Families.Blasts is on but no event source is wired, today's peaks")
	end
	local tracks: { [string]: Track } = {}
	local trackKey: string? = nil
	local current: Track = NO_EVENTS
	local epoch = 0

	-- the playing track's events; a change of track (or its return) starts a new epoch, so its cursor resets. A track
	-- whose source has no events yet is asked again each frame (pending), its cursor starting once they come
	local pending = false
	local function follow(src: Source, key: string?)
		if key == trackKey and not pending then
			return
		end
		if key ~= trackKey then
			trackKey, current = key, NO_EVENTS
			epoch += 1
		end
		pending = false
		if key == nil then
			return
		end
		local t: Track? = tracks[key]
		if t == nil then
			t = trackOf(src, key, rows, warnOnce)
			if t ~= nil then
				tracks[key] = t
			end
		end
		pending = t == nil
		current = if t ~= nil then t else NO_EVENTS
	end

	local function step(frame: Frame): Mode
		local src = source
		if not enabled or src == nil then
			return MODE.Today
		end
		follow(src, frame.trackKey)
		local c, key = current.cursor, trackKey
		if c == nil or key == nil then
			return MODE.Today
		end
		local crossed = c.advance(epoch, frame.songTime, frame.discontinuity)
		local scene = src.sceneAt(key, frame.songTime)
		if scene == nil or scene == ShowNames.SceneId.Baseline or frame.reduceMotion then
			return MODE.Today
		end
		if crossed ~= nil then
			for _, shown in crossed do
				fireEvent(current.byId[shown.id], frame, src, deps.fire, warnOnce)
			end
		end
		return MODE.Show
	end

	return table.freeze({ step = step, rows = rows })
end

return table.freeze(RoomBlasts)
