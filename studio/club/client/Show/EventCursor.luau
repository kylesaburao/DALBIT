--!strict
-- EventCursor: one-shot show events on forward playback (brief 41 item 2), a port of the archive's psc/clock.py
-- EventCursor. Forward playback fires each event whose time is in the window (previous, position], at most once per
-- epoch, and only while it is no later than its maxLate (position - time <= maxLate + LATE_EPSILON). An event crossed
-- too late is consumed: it is marked seen and never fires later in that epoch. A fresh cursor, a changed epoch, a
-- discontinuity or a backward position resets the cursor at the position: that advance returns nothing and the seen set
-- is cleared, so a join or a seek evaluates persistent state elsewhere and never replays old one-shots (I06), and a
-- new epoch (a loop, a restart) may fire the same ids again. A pause (the same position again) fires nothing and does
-- not reset. To fire an event at song time 0 on an intentional start, reset just before 0 first.
-- The seen set holds at most one entry per event and is cleared on every reset, so it stays bounded to the epoch
-- (A12). The cursor reads an event's id, time and maxLate only; applying its recovery policy is the caller's.
-- The cursor is the core's one stateful clock object: its state lives in the object new returns, none at module level.
-- Pure Luau: no Roblox API, no Kit.
--
--   EventCursor.new(events: { ShowEvent }) -> Outcome<EventCursor>
--       a cursor over a copy of events sorted by (time, id); fails with Reason.InvalidInput for an empty or duplicate
--       id, a non-finite time, or a maxLate that is negative or non-finite
--   cursor.advance(epoch: number, position: number, discontinuity: boolean) -> { ShowEvent }?
--       the events this step fires, in (time, id) order; nil when epoch or position is non-finite, and then the
--       cursor is unchanged. A step that fires nothing returns one shared frozen empty list, so a quiet frame
--       allocates nothing; treat every result as read-only.
--   cursor.reset(epoch: number, position: number) -> boolean
--       starts the epoch at position with nothing seen; false when epoch or position is non-finite, and then the
--       cursor is unchanged
--   cursor.epoch() -> number?, cursor.previous() -> number?
--       the epoch and position of the last step; nil before the first
--   EventCursor.LATE_EPSILON: the margin on the lateness test, so an event exactly maxLate late still fires
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.EventCursor. Mirror of studio/club/client/Show/EventCursor.luau.
local BeatMap = require("./BeatMap")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type ShowEvent = ShowTypes.ShowEvent

export type EventCursor = {
	advance: (epoch: number, position: number, discontinuity: boolean) -> { ShowEvent }?,
	reset: (epoch: number, position: number) -> boolean,
	epoch: () -> number?,
	previous: () -> number?,
}

local LATE_EPSILON = 1e-12

local NONE: { ShowEvent } = table.freeze({})

local EventCursor = {}
EventCursor.LATE_EPSILON = LATE_EPSILON

local function isValidEvent(event: ShowEvent): boolean
	return event.id ~= "" and BeatMap.isFinite(event.time) and BeatMap.isFinite(event.maxLate) and event.maxLate >= 0
end

-- a total order: time, then id, so equal times sort the same on every client whatever table.sort does
local function before(a: ShowEvent, b: ShowEvent): boolean
	if a.time ~= b.time then
		return a.time < b.time
	end
	return a.id < b.id
end

-- the sorted copy of events, or nil when one is invalid or an id repeats
local function sortedEvents(events: { ShowEvent }): { ShowEvent }?
	local ids: { [string]: boolean } = {}
	local copy = table.create(#events)
	for i, event in ipairs(events) do
		if not isValidEvent(event) or ids[event.id] ~= nil then
			return nil
		end
		ids[event.id] = true
		copy[i] = event
	end
	table.sort(copy, before)
	return copy
end

local function cursorOver(events: { ShowEvent }): EventCursor
	local times = table.create(#events)
	for i, event in ipairs(events) do
		times[i] = event.time
	end
	local currentEpoch: number? = nil
	local previous: number? = nil
	local seen: { [string]: boolean } = {}

	local function reset(epoch: number, position: number): boolean
		if not BeatMap.isFinite(epoch) or not BeatMap.isFinite(position) then
			return false
		end
		currentEpoch, previous = epoch, position
		table.clear(seen)
		return true
	end

	local function advance(epoch: number, position: number, discontinuity: boolean): { ShowEvent }?
		if not BeatMap.isFinite(epoch) or not BeatMap.isFinite(position) then
			return nil
		end
		local last = previous
		if discontinuity or epoch ~= currentEpoch or last == nil or position < last then
			reset(epoch, position)
			return NONE
		end
		local fired: { ShowEvent }? = nil
		for i = BeatMap.bisectRight(times, last) + 1, BeatMap.bisectRight(times, position) do
			local event = events[i]
			if seen[event.id] == nil then
				seen[event.id] = true
				if position - event.time <= event.maxLate + LATE_EPSILON then
					local list = if fired ~= nil then fired else {}
					table.insert(list, event)
					fired = list
				end
			end
		end
		previous = position
		return if fired ~= nil then fired else NONE
	end

	return table.freeze({
		advance = advance,
		reset = reset,
		epoch = function(): number?
			return currentEpoch
		end,
		previous = function(): number?
			return previous
		end,
	})
end

function EventCursor.new(events: { ShowEvent }): Outcome<EventCursor>
	local sorted = sortedEvents(events)
	if sorted == nil then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	return { ok = true, value = cursorOver(table.freeze(sorted)) }
end

return table.freeze(EventCursor)
