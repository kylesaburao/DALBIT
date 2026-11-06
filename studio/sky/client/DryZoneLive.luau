--!strict
-- The Seoul stadium roof's dry zone in the place (brief 42 answer 129; brief 46 item 54), the runtime glue over the pure
-- DryZone: the one reading of ReplicatedStorage.DalbitShared's SeoulShowPlan, so the rain (StreetRain) and the weather
-- sounds (ReplicatedStorage.DalbitSound.WeatherPlace) answer from the same zone.
--   DryZoneLive.new(who) -> Live
--       starts reading the zone in its own thread (waiting WeatherConfig.Street.sharedWait seconds for DalbitShared).
--       Until it has, or when the plan has none or it can't be read, nothing is dry; each failure warns once, naming
--       `who`
--   live.cover(x, y, z, fade) -> number   DryZone.cover at world (x, y, z)
--   live.dry(x, y, z) -> boolean          DryZone.dry at world (x, y, z)
-- Each Live holds its own zone; the module holds none. ModuleScript at ReplicatedStorage.DalbitSky.DryZoneLive. Mirror of
-- studio/sky/client/DryZoneLive.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DryZone = require("./DryZone")
local N = require("./SkyNames")
local WeatherConfig = require("./WeatherConfig")

export type Live = {
	cover: (x: number, y: number, z: number, fade: number) -> number,
	dry: (x: number, y: number, z: number) -> boolean,
}

local DryZoneLive = {}

-- the plan's zone, nil when there is none to use (warned, naming who)
local function read(who: string): DryZone.Zone?
	local shared = ReplicatedStorage:WaitForChild(N.Other.DalbitShared, WeatherConfig.Street.sharedWait)
	local module = if shared ~= nil then shared:FindFirstChild(N.Other.SeoulShowPlan) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		warn(`{who}: no {N.Other.SeoulShowPlan} in {N.Other.DalbitShared}, so nothing is under the roof`)
		return nil
	end
	local ok, plan = pcall(require, module :: ModuleScript)
	if not ok then
		warn(`{who}: {N.Other.SeoulShowPlan} failed to load, so nothing is under the roof: {plan}`)
		return nil
	end
	local zone, why = DryZone.fromPlan(plan)
	if why ~= nil then
		warn(`{who}: the Seoul roof's dry zone is unusable, so nothing is under the roof: {why}`)
	end
	return zone
end

function DryZoneLive.new(who: string): Live
	local zone: DryZone.Zone? = nil
	task.spawn(function()
		zone = read(who)
	end)
	return table.freeze({
		cover = function(x: number, y: number, z: number, fade: number): number
			return DryZone.cover(zone, x, y, z, fade)
		end,
		dry = function(x: number, y: number, z: number): boolean
			return DryZone.dry(zone, x, y, z)
		end,
	})
end

return table.freeze(DryZoneLive)
