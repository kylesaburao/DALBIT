--!strict
-- The player-flown sky car's limits and cruise speed, published once at server start (brief 69 items 12 and 28) for
-- the pilot's client (SkyCarPilot), which may not hold the city's plans or both bays' pads.
--   SkyCarLimits.publish(world, folder)
--       sets SkyCarFlightNames.Attr on folder (the cars' folder):
--         Ceiling, EdgeMinX, EdgeMaxX, EdgeMinZ, EdgeMaxZ: SkyCarFlight.limits over SkyCarCity.read of
--           ServerStorage.DalbitContext's ContextPlan (TOWERS, OWN, GROUND_Z) and SeoulPlan's Root bounds, mapped by
--           Kit.world;
--         Street: the street's world height (SkyCarCity.read);
--         Cruise: the player's cruise, Kit.SkyCar.Flight.CruiseShare times the fleet's speed (SkyCarFlight.cruise over the glide length (SkyCarPath.length) of every bay to every
--           other bay, Home pad to Arrival pad, against the glide's time, FlightTime less LiftTime and DescentTime).
--       A plan that is missing or fails to load leaves its part out, warned once naming it: without ContextPlan no
--       limit is set (the car flies unbounded), without SeoulPlan the edge is the towers' alone; with one bay no
--       Cruise is set (the pilot's client then cannot fly, and warns).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarLimits. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarLimits.luau.
local ServerStorage = game:GetService("ServerStorage")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SkyCarFlight = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarFlight")
local SkyCarFlightNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarFlightNames")
local SkyCarPath = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarCity = require("./SkyCarCity")
local SkyCarWorld = require("./SkyCarWorld")

local MODULE = "DalbitSkyCar.SkyCarLimits: "
local ATTR = SkyCarFlightNames.Attr
local C = Kit.SkyCar
-- the context's folder and plan modules in ServerStorage and their class, each named once here
local PLACE = table.freeze({
	Context = "DalbitContext",
	ContextPlan = "ContextPlan",
	SeoulPlan = "SeoulPlan",
	ModuleScript = "ModuleScript",
})

local SkyCarLimits = {}

-- a plan module of the context, required; nil (warned) when missing or failing
local function plan(name: string): any
	local context = ServerStorage:FindFirstChild(PLACE.Context)
	local module = if context ~= nil then context:FindFirstChild(name) else nil
	if module == nil or not module:IsA(PLACE.ModuleScript) then
		warn(MODULE .. "no " .. PLACE.Context .. "." .. name .. "; its part of the limits is left out")
		return nil
	end
	local ok, res = pcall(require, module :: ModuleScript)
	if not ok then
		warn(MODULE .. name .. " did not load (" .. tostring(res) .. "); its part of the limits is left out")
		return nil
	end
	return res
end

local function world(x: number, y: number, z: number): (number, number, number)
	local p = Kit.world(x, y, z)
	return p.X, p.Y, p.Z
end

local function publishLimits(folder: Instance)
	local cp = plan(PLACE.ContextPlan)
	if cp == nil then
		return
	end
	local seoul = plan(PLACE.SeoulPlan)
	local city: SkyCarCity.City = {
		towers = cp.TOWERS,
		own = cp.OWN,
		seoul = if seoul ~= nil then seoul.Root.bounds else nil,
		ground = cp.GROUND_Z,
	}
	local boxes, tops, street = SkyCarCity.read(city, world)
	local limits = SkyCarFlight.limits(boxes, tops, C.Flight)
	if limits == nil then
		warn(MODULE .. "ContextPlan gives no tower; no limits")
		return
	end
	folder:SetAttribute(ATTR.Ceiling, limits.ceiling)
	folder:SetAttribute(ATTR.EdgeMinX, limits.minX)
	folder:SetAttribute(ATTR.EdgeMaxX, limits.maxX)
	folder:SetAttribute(ATTR.EdgeMinZ, limits.minZ)
	folder:SetAttribute(ATTR.EdgeMaxZ, limits.maxZ)
	folder:SetAttribute(ATTR.Street, street)
end

local function publishCruise(w: SkyCarWorld.World, folder: Instance)
	local lengths = {}
	for keyA, a in w.bays do
		for keyB, b in w.bays do
			if keyA ~= keyB then
				local from = a.homes[1]
				local ok, res = pcall(SkyCarPath.plan, from, b.arrival, C, from.out)
				if ok then
					table.insert(lengths, SkyCarPath.length(res))
				else
					warn(MODULE .. "no route " .. keyA .. " to " .. keyB .. " (" .. tostring(res) .. ")")
				end
			end
		end
	end
	local cruise = SkyCarFlight.cruise(lengths, C.FlightTime - C.LiftTime - C.DescentTime)
	if cruise == nil then
		warn(MODULE .. "no route between two bays; no cruise speed, so no car can be flown")
		return
	end
	folder:SetAttribute(ATTR.Cruise, cruise * C.Flight.CruiseShare)
end

function SkyCarLimits.publish(w: SkyCarWorld.World, folder: Instance)
	publishLimits(folder)
	publishCruise(w, folder)
end

return table.freeze(SkyCarLimits)
