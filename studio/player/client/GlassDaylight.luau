--!strict
-- The panel glass by daylight (brief 61 items 125 and 136): the glass darkens (grows more opaque) where the world
-- behind it is bright, outdoors while the sky is in day, so text and rings keep their contrast without raising their
-- own alpha; indoors it is the night glass whatever the hour. Pure Luau, no Roblox API: the sky's ClockTime
-- (Lighting.ClockTime, which SkyCycle sets on each client), the sun's hours (Kit.Atmosphere.Sun: rise, set), the
-- player's profile area (ProfileAreas' name, nil outside every area), whether the player's seat is an outdoor one, the
-- outdoor areas (Kit.Display.GlassDayAreas, split) and the glass tokens (Kit.Display's GlassTransparencyDay,
-- GlassTransparencyNight, GlassDayMarginHours) are passed in.
--   GlassDaylight.isDay(clockTime, sun, marginHours) -> boolean   the sun is up, more than marginHours past its rise
--                                and before its set
--   GlassDaylight.isOutdoors(area, outdoorAreas, seatOutdoors) -> boolean   a body is outdoors when its seat says so
--                                (seatOutdoors: it sits in an outdoor seat), else when its area is one of the outdoor
--                                areas; no area (outside every area, or not yet known) is not
--   GlassDaylight.transparency(clockTime, sun, glass, outdoors) -> number   the glass's transparency: glass.day
--                                outdoors by day (isDay), glass.night otherwise
-- Test: studio/player/tests/glass_daylight.luau. ModuleScript at ReplicatedStorage.DalbitPlayer.GlassDaylight. Mirror
-- of studio/player/client/GlassDaylight.luau in the project folder.
export type Sun = { rise: number, set: number }
export type Glass = { day: number, night: number, marginHours: number }

local GlassDaylight = {}

function GlassDaylight.isDay(clockTime: number, sun: Sun, marginHours: number): boolean
	return clockTime >= sun.rise + marginHours and clockTime < sun.set - marginHours
end

function GlassDaylight.isOutdoors(area: string?, outdoorAreas: { string }, seatOutdoors: boolean): boolean
	return seatOutdoors or (area ~= nil and table.find(outdoorAreas, area) ~= nil)
end

function GlassDaylight.transparency(clockTime: number, sun: Sun, glass: Glass, outdoors: boolean): number
	return if outdoors and GlassDaylight.isDay(clockTime, sun, glass.marginHours) then glass.day else glass.night
end

return table.freeze(GlassDaylight)
