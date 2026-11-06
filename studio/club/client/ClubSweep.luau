--!strict
-- The club sweep's sums (Kit.Detail's LASER_* values), one formula for every venue: LaserAims runs them in radians on
-- ClubRig's lasers, and StadiumBaseLasers as shares of the stadium's scan window. Pure Luau, no Roblox API.
--   ClubSweep.ease(amount, fan) -> number
--     amount through a cosine ease of the fan (0..1)
--   ClubSweep.swing(sweep, t, period) -> number
--     the sweep's offset at time t: sweep either way of the aim over period
--   ClubSweep.tilt(rise, top, t, period) -> number
--     the tilt at time t: from rise up to top and back over period
--   ClubSweep.yaw(fan, spread, swing, k, n) -> number
--     beam k of n: its place across the fan's width, times spread, plus the swing
-- State: none. Test: studio/club/tests/laser_aims.luau. ModuleScript at ReplicatedStorage.DalbitClub.ClubSweep. Mirror
-- of studio/club/client/ClubSweep.luau.
local TURN = 2 * math.pi -- a full turn, in radians

local ClubSweep = {}

function ClubSweep.ease(amount: number, fan: number): number
	return amount * (1 - math.cos(TURN / 2 * fan)) / 2
end

function ClubSweep.swing(sweep: number, t: number, period: number): number
	return sweep * math.sin(TURN * t / period)
end

function ClubSweep.tilt(rise: number, top: number, t: number, period: number): number
	return rise + (top - rise) * (1 - math.cos(TURN * t / period)) / 2
end

function ClubSweep.yaw(fan: number, spread: number, swing: number, k: number, n: number): number
	return spread * (fan * (k - 1) / math.max(n - 1, 1) - fan / 2) + swing
end

return table.freeze(ClubSweep)
