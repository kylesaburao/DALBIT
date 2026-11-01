--!strict
-- The ClockTime lit rule (phases 5d and 5o), from SkySync's Sun (Kit.Atmosphere.Sun): something that comes on at dusk
-- hour `at` is lit from it through midnight to its dawn mirror, rise + set - at, so the dawn goes dark in the reverse
-- order of the dusk. An always-lit `at` of -inf mirrors to +inf: lit at every hour. The one rule for CityLights (the
-- skyline's floors and features) and DayNight (the outdoor lights and the garden's day and night sounds).
-- ModuleScript at ReplicatedStorage.DalbitSky.SkyLit. Mirror of studio/sky/client/SkyLit.luau in the project folder.
export type Sun = { rise: number, set: number }
export type Hours = {
	mirror: (t: number) -> number,
	lit: (at: number, t: number) -> boolean,
	noon: number,
}

return function(sun: Sun): Hours
	-- the dawn hour matching dusk hour t
	local function mirror(t: number): number
		return sun.rise + sun.set - t
	end
	-- whether something on from dusk hour `at` is lit at ClockTime t
	local function lit(at: number, t: number): boolean
		return t >= at or t < mirror(at)
	end
	-- the middle of the day, about which the dawn mirrors the dusk
	return { mirror = mirror, lit = lit, noon = (sun.rise + sun.set) / 2 }
end
