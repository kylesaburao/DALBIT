--!strict
-- The Hanmadang stadium's bowl in the place (brief 65 answer 2), the runtime glue over the pure BowlZone: the reading of
-- ReplicatedStorage.DalbitShared's SeoulShowPlan for the stadium's interior zone (SkyCycle).
--   DryZoneLive.new(who) -> Live
--       starts reading the bowl in its own thread (waiting WeatherConfig.Street.sharedWait seconds for DalbitShared).
--       Until it has, or when the plan has none or it can't be read, nothing is in the bowl; each failure warns once,
--       naming `who`
--   live.bowl(x, y, z) -> boolean         BowlZone.inside at world (x, y, z): the stadium's bowl
-- Each Live holds its own bowl; the module holds none. ModuleScript at ReplicatedStorage.DalbitSky.DryZoneLive. Mirror
-- of studio/sky/client/DryZoneLive.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BowlZone = require("./BowlZone")
local N = require("./SkyNames")
local WeatherConfig = require("./WeatherConfig")

export type Live = {
	bowl: (x: number, y: number, z: number) -> boolean,
}

local DryZoneLive = {}

-- the plan, nil when there is none to use (warned, naming who)
local function load(who: string): any
	local shared = ReplicatedStorage:WaitForChild(N.Other.DalbitShared, WeatherConfig.Street.sharedWait)
	local module = if shared ~= nil then shared:FindFirstChild(N.Other.SeoulShowPlan) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		warn(`{who}: no {N.Other.SeoulShowPlan} in {N.Other.DalbitShared}, so no camera is in the stadium's bowl`)
		return nil
	end
	local ok, plan = pcall(require, module :: ModuleScript)
	if not ok then
		warn(`{who}: {N.Other.SeoulShowPlan} failed to load, so no camera is in the stadium's bowl: {plan}`)
		return nil
	end
	return plan
end

-- the plan's bowl, nil when there is none to use (warned, naming who)
local function read(who: string): BowlZone.Zone?
	local plan = load(who)
	if plan == nil then
		return nil
	end
	local bowl, why = BowlZone.fromPlan(plan)
	if why ~= nil then
		warn(`{who}: the stadium's bowl is unusable, so no camera is in it: {why}`)
	end
	return bowl
end

function DryZoneLive.new(who: string): Live
	local bowl: BowlZone.Zone? = nil
	task.spawn(function()
		bowl = read(who)
	end)
	return table.freeze({
		bowl = function(x: number, y: number, z: number): boolean
			return BowlZone.inside(bowl, x, y, z)
		end,
	})
end

return table.freeze(DryZoneLive)
