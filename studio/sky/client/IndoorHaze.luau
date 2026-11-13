--!strict
-- No haze inside a building: the covered camera's atmosphere. Pure Luau, no Roblox API: SkyCycle asks the sky mask
-- (SkyMaskLive.covered at the camera) and passes the answer, and the offline tests (studio/sky/tests/indoorhaze.luau)
-- drive it.
--   IndoorHaze.toward(shown, covered, dt, easeS)
--       -- the outdoor weight `dt` seconds on, 0..1: from `shown` toward 0 while `covered` and 1 while not, at most
--       -- 1/easeS a second; the target itself with no `shown` (a client's first look)
--   IndoorHaze.factor(scale, outdoor)
--       -- a WeatherConfig.Indoor.Scale factor `scale` at the outdoor weight: 1 outdoors, `scale` indoors
-- ModuleScript at ReplicatedStorage.DalbitSky.IndoorHaze. Mirror of studio/sky/client/IndoorHaze.luau in the project
-- folder.
local IndoorHaze = {}

function IndoorHaze.toward(shown: number?, covered: boolean, dt: number, easeS: number): number
	local target = if covered then 0 else 1
	if shown == nil then
		return target
	end
	local step = math.max(dt, 0) / easeS
	return math.clamp(target, shown - step, shown + step)
end

function IndoorHaze.factor(scale: number, outdoor: number): number
	return 1 + (scale - 1) * (1 - math.clamp(outdoor, 0, 1))
end

return table.freeze(IndoorHaze)
