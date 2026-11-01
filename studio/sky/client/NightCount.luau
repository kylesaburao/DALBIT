--!strict
-- The night count (phase 5q, brief 18 §5 items 12, 15 and 22, brief 19 item 11; README section 15): pure Luau, so the
-- server (ServerScriptService.DalbitSky.Sky), the clients (the MOON panel's EVENTS tab), the club's DJs and the offline
-- tests (studio/sky/tests/nights.luau) share one rule. Nights follow the sky, not the time: a night is counted when the sky
-- goes from day to night (its dusk, Kit.Atmosphere.Night's `from` key), however it gets there: the cycle running, a
-- staff jump, or a hold's release. A hold stops the count, a jump into the night counts one, and a move within the
-- night or within the day, forward or back, counts none. The one exception is a staff event's own hold (the event on,
-- not an event night's, with the sky on its Kit.Atmosphere.Event.sky cue): the count runs on the shared clock beneath
-- it, as if the sky had cycled, so the event nights stay on the clock's nights whatever staff events do; leaving it
-- counts no jump. Every Cadence-th night (Kit.Atmosphere.EventNights) is an event night. Positions are seconds into the
-- cycle (`period` seconds a cycle, dark from `dusk` up to `dawn`): the sky's place is HoldAt while a jump holds it,
-- else (now - CycleStart) % period; the count's place is the clock's, NightCount.at(nil, ...), while the count runs on
-- the clock, else the sky's.
--   NightCount.cycle(atmosphere)                      -- period, dusk, dawn from a Kit.Atmosphere: the Segments'
--                                                     -- whole length, and Night's `from` and `to` keys' starts in
--                                                     -- the cycle (each segment starts where the last ended)
--   NightCount.at(holdAt, cycleStart, now, period)    -- the sky's place in the cycle at server time `now` from
--                                                     -- SkySync's HoldAt and CycleStart
--   NightCount.dark(at, period, dusk, dawn)           -- whether the sky at `at` is in the night
--   NightCount.dusks(from, to, period, dusk, dawn)    -- the dusks the sky passes moving from `from` to `to`: 1 from
--                                                     -- day to night, else 0
--   NightCount.onClock(event, locked, cue, eventSky)  -- whether the count runs on the clock: a staff event holds its
--                                                     -- own sky (SkySync's Event true, EventLocked false, Cue the
--                                                     -- event's sky, eventSky Kit.Atmosphere.Event.sky)
--   NightCount.new(at)                                -- a count: no night yet, its place seen at `at`
--   NightCount.follow(count, sky, clock, onClock, period, dusk, dawn)
--                                                     -- the count moved to now, the sky's place `sky` and the clock's
--                                                     -- `clock`: on the clock while onClock, else on the sky, each by
--                                                     -- dusks; a switch from the clock counts its run up to now, and
--                                                     -- the switch itself counts none. Returns the count's place.
--   NightCount.night(count, at, period, dusk, dawn, cadence)
--                                                     -- the night with `count` dusks passed and the sky at `at`:
--                                                     -- { number (count: the night in progress while dark, the last
--                                                     -- one by day; 0 before the first dusk), event (number a
--                                                     -- positive multiple of cadence), dark }
--   NightCount.ahead(count, dark, cadence)            -- the nights from the night in progress (dark) or the coming
--                                                     -- one (day) to the next event night: 0 when it is one
--   NightCount.untilEvent(count, at, period, dusk, dawn, cadence)
--                                                     -- the seconds of running count to the next event night's dusk,
--                                                     -- `at` the count's place: 0 while one is dark; a hold of that
--                                                     -- place stops it
-- ModuleScript at ReplicatedStorage.DalbitSky.NightCount. Mirror of studio/sky/client/NightCount.luau in the project
-- folder.
local NightCount = {}

export type Night = { number: number, event: boolean, dark: boolean }
export type Count = { count: number, seen: number, clock: boolean }
-- the part of a Kit.Atmosphere that cycle reads
export type Cycle = { Segments: { { from: string, seconds: number } }, Night: { from: string, to: string } }

function NightCount.cycle(atmosphere: Cycle): (number, number, number)
	local startOf: { [string]: number }, period = {}, 0
	for _, seg in atmosphere.Segments do
		startOf[seg.from] = period
		period += seg.seconds
	end
	return period, startOf[atmosphere.Night.from], startOf[atmosphere.Night.to]
end

function NightCount.at(holdAt: number?, cycleStart: number, now: number, period: number): number
	return if holdAt ~= nil then holdAt else (now - cycleStart) % period
end

function NightCount.dark(at: number, period: number, dusk: number, dawn: number): boolean
	return (at - dusk) % period < (dawn - dusk) % period
end

function NightCount.dusks(from: number, to: number, period: number, dusk: number, dawn: number): number
	local dark = NightCount.dark
	return if not dark(from, period, dusk, dawn) and dark(to, period, dusk, dawn) then 1 else 0
end

function NightCount.onClock(event: boolean, locked: boolean, cue: string?, eventSky: string): boolean
	return event and not locked and cue == eventSky
end

function NightCount.new(at: number): Count
	return { count = 0, seen = at, clock = false }
end

function NightCount.follow(
	count: Count,
	sky: number,
	clock: number,
	onClock: boolean,
	period: number,
	dusk: number,
	dawn: number
): number
	if onClock ~= count.clock then
		if count.clock then
			count.count += NightCount.dusks(count.seen, clock, period, dusk, dawn)
		end
		count.seen = if onClock then clock else sky
		count.clock = onClock
	end
	local at = if onClock then clock else sky
	count.count += NightCount.dusks(count.seen, at, period, dusk, dawn)
	count.seen = at
	return at
end

local function isEvent(number: number, cadence: number): boolean
	return number > 0 and number % cadence == 0
end

function NightCount.night(count: number, at: number, period: number, dusk: number, dawn: number, cadence: number): Night
	return { number = count, event = isEvent(count, cadence), dark = NightCount.dark(at, period, dusk, dawn) }
end

function NightCount.ahead(count: number, dark: boolean, cadence: number): number
	local coming = if dark then count else count + 1
	return -coming % cadence
end

function NightCount.untilEvent(
	count: number,
	at: number,
	period: number,
	dusk: number,
	dawn: number,
	cadence: number
): number
	local dark = NightCount.dark(at, period, dusk, dawn)
	if dark and isEvent(count, cadence) then
		return 0
	end
	-- the next dusk starts night count + 1; then whole cycles to the event night
	return (dusk - at) % period + NightCount.ahead(count, false, cadence) * period
end

return table.freeze(NightCount)
