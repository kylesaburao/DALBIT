--!strict
-- The panel glass by daylight (brief 61 item 125): the glass darkens (grows more opaque) while the world behind it is
-- bright, so text and rings keep their contrast without raising their own alpha. Pure Luau, no Roblox API: the sky's
-- ClockTime (Lighting.ClockTime, which SkyCycle sets on each client), the sun's hours (Kit.Atmosphere.Sun: rise, set)
-- and the glass tokens (Kit.Display's GlassTransparencyDay, GlassTransparencyNight, GlassDayMarginHours) are passed in.
--   GlassDaylight.isDay(clockTime, sun, marginHours) -> boolean   the sun is up, more than marginHours past its rise
--                                and before its set
--   GlassDaylight.transparency(clockTime, sun, glass) -> number   the glass's transparency at that hour: glass.day by
--                                day (isDay), glass.night otherwise
-- Test: studio/player/tests/glass_daylight.luau. ModuleScript at ReplicatedStorage.DalbitPlayer.GlassDaylight. Mirror
-- of studio/player/client/GlassDaylight.luau in the project folder.
export type Sun = { rise: number, set: number }
export type Glass = { day: number, night: number, marginHours: number }

local GlassDaylight = {}

function GlassDaylight.isDay(clockTime: number, sun: Sun, marginHours: number): boolean
	return clockTime >= sun.rise + marginHours and clockTime < sun.set - marginHours
end

function GlassDaylight.transparency(clockTime: number, sun: Sun, glass: Glass): number
	return if GlassDaylight.isDay(clockTime, sun, glass.marginHours) then glass.day else glass.night
end

return table.freeze(GlassDaylight)
