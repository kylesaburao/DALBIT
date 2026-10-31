-- The night count (phase 5q, brief 18 §5 items 12, 15 and 22; README section 15): pure Luau, so the server
-- (ServerScriptService.DalbitSky.Sky), the clients (the EVENTS dialog), the club's DJs and the offline tests
-- (studio/sky/tests/nights.luau) share one rule. Nights follow the sky, not the time: a night is counted when the sky
-- goes from day to night (its dusk, Kit.Atmosphere.Night's `from` key), however it gets there: the cycle running, a
-- staff jump, or a hold's release. A hold stops the count, a jump into the night counts one, and a move within the
-- night or within the day, forward or back, counts none. Every Cadence-th night (Kit.Atmosphere.EventNights) is an
-- event night. Positions are seconds into the cycle (`period` seconds a cycle, dark from `dusk` up to `dawn`): the
-- sky's place is HoldAt while a jump holds it, else (now - CycleStart) % period.
--   NightCount.cycle(atmosphere)                      -- period, dusk, dawn from a Kit.Atmosphere: the Segments'
--                                                     -- whole length, and Night's `from` and `to` keys' starts in
--                                                     -- the cycle (each segment starts where the last ended)
--   NightCount.at(holdAt, cycleStart, now, period)    -- the sky's place in the cycle at server time `now` from
--                                                     -- SkySync's HoldAt and CycleStart
--   NightCount.dark(at, period, dusk, dawn)           -- whether the sky at `at` is in the night
--   NightCount.dusks(from, to, period, dusk, dawn)    -- the dusks the sky passes moving from `from` to `to`: 1 from
--                                                     -- day to night, else 0
--   NightCount.night(count, at, period, dusk, dawn, cadence)
--                                                     -- the night with `count` dusks passed and the sky at `at`:
--                                                     -- { number (count: the night in progress while dark, the last
--                                                     -- one by day; 0 before the first dusk), event (number a
--                                                     -- positive multiple of cadence), dark }
--   NightCount.ahead(count, dark, cadence)            -- the nights from the night in progress (dark) or the coming
--                                                     -- one (day) to the next event night: 0 when it is one
--   NightCount.untilEvent(count, at, period, dusk, dawn, cadence)
--                                                     -- the seconds of running sky to the next event night's dusk:
--                                                     -- 0 while one is dark; a hold stops it
-- ModuleScript at ReplicatedStorage.DalbitSky.NightCount. Mirror of studio/sky/client/NightCount.luau in the project
-- folder.
local NightCount = {}

export type Night = { number: number, event: boolean, dark: boolean }

function NightCount.cycle(atmosphere: any): (number, number, number)
	local startOf, period = {}, 0
	for _, seg in atmosphere.Segments do
		startOf[seg.from] = period
		period += seg.seconds
	end
	return period, startOf[atmosphere.Night.from], startOf[atmosphere.Night.to]
end

function NightCount.at(holdAt: number?, cycleStart: number, now: number, period: number): number
	return holdAt or (now - cycleStart) % period
end

function NightCount.dark(at: number, period: number, dusk: number, dawn: number): boolean
	return (at - dusk) % period < (dawn - dusk) % period
end

function NightCount.dusks(from: number, to: number, period: number, dusk: number, dawn: number): number
	local dark = NightCount.dark
	return if not dark(from, period, dusk, dawn) and dark(to, period, dusk, dawn) then 1 else 0
end

local function isEvent(number: number, cadence: number): boolean
	return number > 0 and number % cadence == 0
end

function NightCount.night(count: number, at: number, period: number, dusk: number, dawn: number,
	cadence: number): Night
	return { number = count, event = isEvent(count, cadence), dark = NightCount.dark(at, period, dusk, dawn) }
end

function NightCount.ahead(count: number, dark: boolean, cadence: number): number
	local coming = if dark then count else count + 1
	return -coming % cadence
end

function NightCount.untilEvent(count: number, at: number, period: number, dusk: number, dawn: number,
	cadence: number): number
	local dark = NightCount.dark(at, period, dusk, dawn)
	if dark and isEvent(count, cadence) then
		return 0
	end
	-- the next dusk starts night count + 1; then whole cycles to the event night
	return (dusk - at) % period + NightCount.ahead(count, false, cadence) * period
end

return NightCount
