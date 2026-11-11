--!strict
-- The Seoul stadium roof's dry zone in the place (brief 42 answer 129; brief 46 item 54), the runtime glue over the pure
-- DryZone and BowlZone: the one reading of ReplicatedStorage.DalbitShared's SeoulShowPlan, so the rain (StreetRain),
-- the weather sounds (ReplicatedStorage.DalbitSound.WeatherPlace) and the stadium's interior zone (SkyCycle, brief 65)
-- answer from the same zone.
--   DryZoneLive.new(who) -> Live
--       starts reading the zone in its own thread (waiting WeatherConfig.Street.sharedWait seconds for DalbitShared).
--       Until it has, or when the plan has none or it can't be read, nothing is dry and nothing is in the bowl; each
--       failure warns once, naming `who`
--   live.cover(x, y, z, fade) -> number   DryZone.cover at world (x, y, z)
--   live.dry(x, y, z) -> boolean          DryZone.dry at world (x, y, z)
--   live.bowl(x, y, z) -> boolean         BowlZone.inside at world (x, y, z): the stadium's bowl
-- Each Live holds its own zones; the module holds none. ModuleScript at ReplicatedStorage.DalbitSky.DryZoneLive. Mirror
-- of studio/sky/client/DryZoneLive.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BowlZone = require("./BowlZone")
local DryZone = require("./DryZone")
local N = require("./SkyNames")
local WeatherConfig = require("./WeatherConfig")

export type Live = {
	cover: (x: number, y: number, z: number, fade: number) -> number,
	dry: (x: number, y: number, z: number) -> boolean,
	bowl: (x: number, y: number, z: number) -> boolean,
}

local DryZoneLive = {}

-- the plan, nil when there is none to use (warned, naming who)
local function load(who: string): any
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
	return plan
end

-- the plan's zones, each nil when there is none to use (warned, naming who)
local function read(who: string): (DryZone.Zone?, BowlZone.Zone?)
	local plan = load(who)
	if plan == nil then
		return nil, nil
	end
	local zone, why = DryZone.fromPlan(plan)
	if why ~= nil then
		warn(`{who}: the Seoul roof's dry zone is unusable, so nothing is under the roof: {why}`)
	end
	local bowl, bowlWhy = BowlZone.fromPlan(plan, zone)
	if bowlWhy ~= nil then
		warn(`{who}: the stadium's bowl is unusable, so no camera is in it: {bowlWhy}`)
	end
	return zone, bowl
end

function DryZoneLive.new(who: string): Live
	local zone: DryZone.Zone? = nil
	local bowl: BowlZone.Zone? = nil
	task.spawn(function()
		zone, bowl = read(who)
	end)
	return table.freeze({
		cover = function(x: number, y: number, z: number, fade: number): number
			return DryZone.cover(zone, x, y, z, fade)
		end,
		dry = function(x: number, y: number, z: number): boolean
			return DryZone.dry(zone, x, y, z)
		end,
		bowl = function(x: number, y: number, z: number): boolean
			return BowlZone.inside(bowl, x, y, z)
		end,
	})
end

return table.freeze(DryZoneLive)
