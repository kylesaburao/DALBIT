--!strict
-- The MOON panel's EVENTS tab's words (phase 5q, brief 18 §5 item 19; brief 25 Answers 1; README section 30): pure
-- Luau on plain numbers and strings, so MoonHud draws the tab from it and the offline tests
-- (studio/player/tests/events.luau) drive it. `T` is Kit.Events (read by name: its words and formats; the type Words).
--   EventsRules.tonight(count, dark)       -- the number of the night "tonight" is, from SkySync's night count: the
--                                          -- nights the sky has entered (0 before its first dusk; the night under way
--                                          -- while dark, the last one by day) and whether it is dark. While dark it is
--                                          -- the night under way; by day the next one, count + 1. The server counts
--                                          -- the sky's own dusks, so a staff hold freezes it and a jump forward
--                                          -- through a dusk counts a night.
--   EventsRules.schedule(count, dark, cadence, rows, T)
--                                          -- the next `rows` event nights (every number a multiple of cadence; the
--                                          -- count starts at 1, so none is 0) from tonight's on: { night, when,
--                                          -- ahead }, `night` its NightNumber, `when` Tonight, Tomorrow or InNights
--                                          -- and `ahead` the nights after tonight's (0: tonight)
--   EventsRules.status(on, locked, T, venueOn)
--                                          -- the EVENT section: { state, source?, ends? }: Off alone while SkySync's
--                                          -- Event is off and no venue's own event is on (venueOn); the house's on and
--                                          -- locked (the event night's own) Automatic and EndsAutomatic; else, the
--                                          -- house's or a venue's (staff start those), Staff and EndsStaff
--                                          -- (`ends` the value of the tab's EndsLabel row)
--   EventsRules.clock(clockTime, T)        -- Lighting.ClockTime (hours, 0..24) as ClockFormat's hour and minute
--   EventsRules.weather(level, T)          -- the rain level (0..1) as Rain over RainAbove, else Clear
--   EventsRules.crowd(level, levels, fallback)
--                                          -- the crowd level's attribute if it is one of `levels` (comma-separated),
--                                          -- else `fallback` (Kit.Npc.Crowd's default: what the NPCs read it as)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EventsRules. Mirror of studio/player/client/EventsRules.luau in the
-- project folder.
local EventsRules = {}

local MINUTES = 60 -- minutes in an hour
local HOURS = 24 -- hours in Lighting.ClockTime's day (Roblox's, 0..24)

-- Kit.Events (or a test's own table of its shape), read by name
export type Words = { [string]: any }
export type Row = { night: string, when: string, ahead: number }
export type Status = { state: string, source: string?, ends: string? }

function EventsRules.tonight(count: number, dark: boolean): number
	return if dark then count else count + 1
end

function EventsRules.schedule(count: number, dark: boolean, cadence: number, rows: number, T: Words): { Row }
	local tonight = EventsRules.tonight(count, dark)
	local first = math.max(1, math.ceil(tonight / cadence)) * cadence -- night 0 is never an event night
	local out: { Row } = {}
	for i = 0, rows - 1 do
		local night = first + i * cadence
		local ahead = night - tonight
		local when: string = if ahead == 0
			then T.Tonight
			elseif ahead == 1 then T.Tomorrow
			else string.format(T.InNights, ahead)
		table.insert(out, { night = string.format(T.NightNumber, night), when = when, ahead = ahead })
	end
	return out
end

function EventsRules.status(on: boolean, locked: boolean, T: Words, venueOn: boolean?): Status
	if not on and venueOn ~= true then
		return { state = T.Off }
	elseif on and locked then
		return { state = T.On, source = T.Automatic, ends = T.EndsAutomatic }
	end
	return { state = T.On, source = T.Staff, ends = T.EndsStaff }
end

function EventsRules.clock(clockTime: number, T: Words): string
	-- whole minutes; a ClockTime a hair under a minute (float error, 13.95 * 60) still reads as that minute
	local minutes = math.floor(clockTime * MINUTES + 1e-6)
	return string.format(T.ClockFormat, minutes // MINUTES % HOURS, minutes % MINUTES)
end

function EventsRules.weather(level: number, T: Words): string
	return if level > T.RainAbove then T.Rain else T.Clear
end

function EventsRules.crowd(level: any, levels: string, fallback: string): string
	if type(level) == "string" and table.find(string.split(levels, ","), level) ~= nil then
		return level
	end
	return fallback
end

return EventsRules
