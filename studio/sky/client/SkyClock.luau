--!strict
-- The sky's clock for readers (docs/reviews/architecture-proposal.md section 2.3, "The day clock and nights" and "An
-- event is on"): pure Luau over NightCount, so every system that asks where the day stands, whether it is night,
-- which night it is or whether an event is on reads one rule from what ServerScriptService.DalbitSky.Sky publishes
-- on ReplicatedStorage.SkySync, with the attribute names from SkyNames.Attr. The server keeps the count itself
-- (NightCount.follow on its own state); this module only reads what it published.
-- Two places in the cycle, and the reader picks one by name:
--   skyAt    the sky's place: HoldAt while a jump holds it, else the shared clock's (what the sky looks like now)
--   clockAt  the shared clock's place, (now - CycleStart) % period, whatever holds the sky
-- CycleStart is a server time at which the shared clock was at the cycle's start. The server re-bases it when a staff
-- Cycle cue releases a hold (SkyClock.resume), so the clock carries on from the held place; every reader, a late
-- joiner too, reads the one value.
--   countAt  the night count's place: clockAt while onClock (a staff event holds its own sky, NightCount.onClock),
--            else skyAt; the next event night is counted from it
--   SkyClock.read(attrs, atmosphere, now) -> Clock?
--       attrs SkySync:GetAttributes(), atmosphere Kit.Atmosphere (its Segments, Night, Event.sky and
--       EventNights.Cadence), now the server time (workspace:GetServerTimeNow()). nil while SkySync has no
--       CycleStart (the sky not published); the caller warns. The Clock's fields:
--         period, dusk, dawn            NightCount.cycle(atmosphere)
--         skyAt, clockAt, countAt       the places above; held: HoldAt holds the sky
--         dark                          the sky at skyAt is in the night (NightCount.dark)
--         untilDawn                     the seconds of the sky's night left at skyAt; nil by day
--         nightFraction                 how far into the night skyAt is, 0 up to 1; nil by day
--         eventOn                       an event is on (SkySync's Event)
--         locked                        an event night's own event runs, which staff can't end (EventLocked)
--         onClock                       the count runs on the clock (NightCount.onClock on Event, EventLocked, Cue)
--         count                         the night count (SkySync's NightCount): the night under way while dark, the
--                                       last one by day; nil until the server publishes it
--         countDark                     the count's place is in the night (SkySync's NightDark)
--         eventNight                    count is an event night (a positive multiple of EventNights.Cadence)
--         untilEvent                    the seconds of running count to the next event night's dusk at countAt
--                                       (NightCount.untilEvent: 0 while one is dark); nil while count is nil
--   SkyClock.eventOn(attrs) -> boolean  -- SkySync's Event is true: an event is on
--   SkyClock.skyAt(attrs, period, now) -> number?
--       the sky's place without building a Clock (for a per-frame reader that has the period); nil with no CycleStart
--   SkyClock.resume(cycleStart, holdAt, now, period) -> number
--       the CycleStart that puts the shared clock at `holdAt` at server time `now`, in the same cycle count as
--       `cycleStart` gives at `now` (so the cycle's planned shower stays the one planned)
-- ModuleScript at ReplicatedStorage.DalbitSky.SkyClock, for the server and the clients. Mirror of
-- studio/sky/client/SkyClock.luau in the project folder. Offline test: studio/sky/tests/skyclock.luau.
local NightCount = require("./NightCount")
local SkyNames = require("./SkyNames")

local ATTR = SkyNames.Attr

local SkyClock = {}

-- SkySync's attributes, as GetAttributes returns them: each value is whatever the server set
export type Attrs = { [string]: unknown }

-- the part of a Kit.Atmosphere the clock reads
export type Atmosphere = NightCount.Cycle & {
	Event: { sky: string },
	EventNights: { Cadence: number },
}

export type Clock = {
	period: number,
	dusk: number,
	dawn: number,
	skyAt: number,
	clockAt: number,
	countAt: number,
	held: boolean,
	dark: boolean,
	untilDawn: number?,
	nightFraction: number?,
	eventOn: boolean,
	locked: boolean,
	onClock: boolean,
	count: number?,
	countDark: boolean,
	eventNight: boolean,
	untilEvent: number?,
}

local function numberOf(attrs: Attrs, name: string): number?
	local value = attrs[name]
	return if type(value) == "number" then value else nil
end

local function stringOf(attrs: Attrs, name: string): string?
	local value = attrs[name]
	return if type(value) == "string" then value else nil
end

function SkyClock.eventOn(attrs: Attrs): boolean
	return attrs[ATTR.Event] == true
end

function SkyClock.skyAt(attrs: Attrs, period: number, now: number): number?
	local cycleStart = numberOf(attrs, ATTR.CycleStart)
	if cycleStart == nil then
		return nil
	end
	return NightCount.at(numberOf(attrs, ATTR.HoldAt), cycleStart, now, period)
end

function SkyClock.resume(cycleStart: number, holdAt: number, now: number, period: number): number
	local cycles = (now - cycleStart) // period
	return now - holdAt - cycles * period
end

-- the seconds of night left and how far into it, at `at`; both nil by day
local function night(at: number, period: number, dusk: number, dawn: number): (number?, number?)
	if not NightCount.dark(at, period, dusk, dawn) then
		return nil, nil
	end
	return (dawn - at) % period, (at - dusk) % period / ((dawn - dusk) % period)
end

function SkyClock.read(attrs: Attrs, atmosphere: Atmosphere, now: number): Clock?
	local cycleStart = numberOf(attrs, ATTR.CycleStart)
	if cycleStart == nil then
		return nil
	end
	local period, dusk, dawn = NightCount.cycle(atmosphere)
	local holdAt = numberOf(attrs, ATTR.HoldAt)
	local skyAt = NightCount.at(holdAt, cycleStart, now, period)
	local clockAt = NightCount.at(nil, cycleStart, now, period)
	local eventOn, locked = SkyClock.eventOn(attrs), attrs[ATTR.EventLocked] == true
	local onClock = NightCount.onClock(eventOn, locked, stringOf(attrs, ATTR.Cue), atmosphere.Event.sky)
	local countAt = if onClock then clockAt else skyAt
	local count, cadence = numberOf(attrs, ATTR.NightCount), atmosphere.EventNights.Cadence
	local untilDawn, nightFraction = night(skyAt, period, dusk, dawn)
	return {
		period = period,
		dusk = dusk,
		dawn = dawn,
		skyAt = skyAt,
		clockAt = clockAt,
		countAt = countAt,
		held = holdAt ~= nil,
		dark = untilDawn ~= nil,
		untilDawn = untilDawn,
		nightFraction = nightFraction,
		eventOn = eventOn,
		locked = locked,
		onClock = onClock,
		count = count,
		countDark = attrs[ATTR.NightDark] == true,
		eventNight = count ~= nil and NightCount.night(count, countAt, period, dusk, dawn, cadence).event,
		untilEvent = if count ~= nil then NightCount.untilEvent(count, countAt, period, dusk, dawn, cadence) else nil,
	}
end

return table.freeze(SkyClock)
