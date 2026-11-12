--!strict
-- The stadium's sliding doors' rule (brief 65 answer 1), one entrance at a time: shut by default; opening while a player
-- stands within Radius of the entrance's centre (the centre of its leaves' closed pivots) or an NPC holds it; shutting
-- again once that has cleared for HoldMargin seconds. The fraction open runs linearly at 1 / Duration a second from where
-- it stood when the motion began, so a turn part-way (a reopen while shutting) carries on from there; the leaves' pose
-- eases that fraction (ease), so the pose never jumps. Pure Luau, no Roblox API: the server's door state
-- (StadiumDoorState) steps it, the NPC pass (StadiumDoorPass) reads how long a door takes to open, and each client
-- (StadiumDoorClient) poses the leaves from the replicated motion, so the offline test (studio/club/tests/stadiumdoors.luau)
-- drives all three readings.
--
--   StadiumDoorRules.new() -> Door
--       -- a shut door: Closing from 0, nothing near it
--   StadiumDoorRules.step(door, now, nearest, held, values) -> boolean
--       -- the door at time now (seconds), with nearest the distance of the nearest player from the entrance's centre
--       -- (nil: none) and held whether an NPC holds it; values Kit.StadiumDoors' (Radius, Duration, HoldMargin). true
--       -- when its motion turned (from and start set where it turned), so the caller publishes it
--   StadiumDoorRules.frac(motion, from, start, now, duration) -> number?
--       -- the fraction open at time now of a door whose motion (StadiumDoorNames.Motion) began at start with from open;
--       -- nil when motion is none of them (no state: the caller leaves the leaves as built). A missing from reads 0 and
--       -- a missing start reads now
--   StadiumDoorRules.settled(motion, from, start, now, duration) -> boolean
--       -- whether that motion has reached its end (fully open, or shut): nothing moves until the next turn
--   StadiumDoorRules.openWait(motion, from, start, now, duration) -> number
--       -- the seconds until the door stands fully open when it is opening from now on: what an NPC about to walk
--       -- through a door it has just taken waits
--   StadiumDoorRules.ease(f) -> number
--       -- the pose's share of the way from shut to open at fraction f: a smoothstep, 0 at 0 and 1 at 1
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumDoorRules. Mirror of studio/club/client/StadiumDoorRules.luau in
-- the project folder.
local Names = require("./StadiumDoorNames")

local MOTION = Names.Motion

local StadiumDoorRules = {}

-- Kit.StadiumDoors' values the rule reads
export type Values = { Radius: number, Duration: number, HoldMargin: number }
-- one entrance's door: its motion, the fraction open when it began, when it began, and when a cleared approach lets it
-- shut
export type Door = { motion: string, from: number, start: number, clearAt: number }

-- the fraction open at now of a motion that is Opening or Closing
local function fracOf(opening: boolean, from: number, start: number, now: number, duration: number): number
	local f = math.clamp(from, 0, 1)
	local run = if duration > 0 then math.max(0, now - start) / duration else math.huge
	return if opening then math.min(1, f + run) else math.max(0, f - run)
end

function StadiumDoorRules.frac(motion: string?, from: number?, start: number?, now: number, duration: number): number?
	if motion ~= MOTION.Opening and motion ~= MOTION.Closing then
		return nil
	end
	return fracOf(
		motion == MOTION.Opening,
		if from ~= nil then from else 0,
		if start ~= nil then start else now,
		now,
		duration
	)
end

function StadiumDoorRules.settled(
	motion: string?,
	from: number?,
	start: number?,
	now: number,
	duration: number
): boolean
	local f = StadiumDoorRules.frac(motion, from, start, now, duration)
	if f == nil then
		return true
	end
	return if motion == MOTION.Opening then f >= 1 else f <= 0
end

function StadiumDoorRules.openWait(
	motion: string?,
	from: number?,
	start: number?,
	now: number,
	duration: number
): number
	local f = StadiumDoorRules.frac(motion, from, start, now, duration)
	return (1 - (if f ~= nil then f else 0)) * duration
end

function StadiumDoorRules.ease(f: number): number
	local k = math.clamp(f, 0, 1)
	return k * k * (3 - 2 * k)
end

function StadiumDoorRules.new(): Door
	return { motion = MOTION.Closing, from = 0, start = 0, clearAt = -math.huge }
end

function StadiumDoorRules.step(door: Door, now: number, nearest: number?, held: boolean, values: Values): boolean
	local busy = held or (nearest ~= nil and nearest <= values.Radius)
	if busy then
		door.clearAt = now + values.HoldMargin
	end
	local want = if busy or now < door.clearAt then MOTION.Opening else MOTION.Closing
	if want == door.motion then
		return false
	end
	door.from = fracOf(door.motion == MOTION.Opening, door.from, door.start, now, values.Duration)
	door.motion = want
	door.start = now
	return true
end

return table.freeze(StadiumDoorRules)
