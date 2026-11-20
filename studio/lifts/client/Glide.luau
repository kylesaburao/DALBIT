--!strict
-- A moving lift's glide (brief 82 items 2 and 3: the user's "Smooth glide"): how far along its ride a moving car is,
-- and how fast it goes, at a time into the ride. Its speed rises from zero over the soft start on a raised-cosine ramp,
-- holds a steady cruise, and falls to zero over the soft stop the same way; the soft ends are each at most half the
-- ride. Pure Luau: no Roblox API, values passed in, so the offline test (studio/lifts/tests/glide.luau) drives it.
--   Glide.at(t, duration, soft) -> number      the fraction of the travel done t seconds into a ride of duration
--       seconds with soft-second ends: 0 at and before the start, 1 at and after the end, never going back
--   Glide.speed(t, duration, soft) -> number   its rate, fraction per second: 0 at both ends and outside the ride
-- ModuleScript at ReplicatedStorage.DalbitLifts.Glide. Mirror of studio/lifts/client/Glide.luau in the project folder.
local Glide = {}

-- the soft ends' length for a ride (at most half of it, never below zero) and the cruise speed that covers the travel
local function shape(duration: number, soft: number): (number, number)
	local s = math.clamp(soft, 0, duration / 2)
	return s, 1 / (duration - s)
end

-- the fraction done t seconds into the soft start (0 <= t <= s), at cruise speed v
local function ramp(t: number, s: number, v: number): number
	if s <= 0 then
		return v * t
	end
	return v * (t / 2 - s / (2 * math.pi) * math.sin(math.pi * t / s))
end

-- the speed t seconds into the soft start (0 <= t <= s), at cruise speed v
local function rampSpeed(t: number, s: number, v: number): number
	if s <= 0 then
		return v
	end
	return v * (1 - math.cos(math.pi * t / s)) / 2
end

function Glide.at(t: number, duration: number, soft: number): number
	if duration <= 0 or t >= duration then
		return 1
	end
	if t <= 0 then
		return 0
	end
	local s, v = shape(duration, soft)
	if t <= s then
		return ramp(t, s, v)
	elseif t >= duration - s then
		return 1 - ramp(duration - t, s, v)
	end
	return ramp(s, s, v) + v * (t - s)
end

function Glide.speed(t: number, duration: number, soft: number): number
	if duration <= 0 or t <= 0 or t >= duration then
		return 0
	end
	local s, v = shape(duration, soft)
	if t <= s then
		return rampSpeed(t, s, v)
	elseif t >= duration - s then
		return rampSpeed(duration - t, s, v)
	end
	return v
end

return table.freeze(Glide)
