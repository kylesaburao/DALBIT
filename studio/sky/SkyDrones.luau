--!strict
-- The drone light show on the server (brief 34, docs/detail-notes/b5-features-design.md section 1), for
-- ServerScriptService.DalbitSky.Sky: it publishes what every client's Drones needs and starts the shows; the swarm
-- itself is moved on each client (ReplicatedStorage.DalbitSky.Drones) from the server's clock.
--   SkyDrones.start(Kit, sync, period, dusk, dawn) -> Drones   (before SkySync is parented)
--     Makes SkySync's Drones Configuration: Cool (Kit.Display.Led, the lift displays' cool-white LED), Warm
--     (Kit.LightColorEmber, the grill embers' warm gold), and Origin, PlanX, PlanY and PlanZ (the plate's origin and
--     one stud along each plate axis through the building frame, Kit.Building, so a client turns DroneShow's plan
--     points into world points and the show moves and turns with the house).
--     drones.tick(night, at, now): an event night's own show (DroneShow.due: the night's middle, by the count's place
--       `at` in the cycle), once per night; none while a show is live (that night counts as shown).
--     drones.begin(now): a show from now (the staff's DRONES START and /drones); nothing while one is live.
--     drones.stop(now): ends the live show now (the staff's DRONES STOP and /drones off): DronesEnd set to now
--       (DroneShow.cut), so every client's Drones, hum and screens see it end; nothing while none is live. An event
--       night whose show is stopped stays shown.
--     drones.length: the show's seconds (DroneShow.timeline).
-- A show is SkySync's DronesStart and DronesEnd (server times); it is live while DronesStart <= now < DronesEnd. Each
-- new show writes DronesEnd first and DronesStart second, in the same frame (b3's swarm hum wakes on either and runs
-- while live, so it never sees the new start with the old end).
-- ModuleScript at ServerScriptService.DalbitSky.SkyDrones. Mirror of studio/sky/SkyDrones.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local DroneConfig = require(ReplicatedStorage.DalbitSky.DroneConfig)
local DroneShow = require(ReplicatedStorage.DalbitSky.DroneShow)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local ATTR = N.Attr

-- Kit as passed in, typed from its fixed place (a type only; Sky requires it)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))

export type Drones = {
	tick: (DroneShow.Night, number, number) -> (),
	begin: (number) -> (),
	stop: (number) -> (),
	length: number,
}

local SkyDrones = {}

function SkyDrones.start(Kit: KitApi, sync: Instance, period: number, dusk: number, dawn: number): Drones
	local frame = Kit.Building
	local values = Instance.new("Configuration")
	values.Name = N.Inst.Drones
	values:SetAttribute(ATTR.Cool, Kit.Display.Led)
	values:SetAttribute(ATTR.Warm, Kit.LightColorEmber)
	values:SetAttribute(ATTR.Origin, BuildingFrame.toWorld(frame, 0, 0, 0))
	values:SetAttribute(ATTR.PlanX, BuildingFrame.toWorldVector(frame, 1, 0, 0))
	values:SetAttribute(ATTR.PlanY, BuildingFrame.toWorldVector(frame, 0, 1, 0))
	values:SetAttribute(ATTR.PlanZ, BuildingFrame.toWorldVector(frame, 0, 0, 1))
	values.Parent = sync

	local length = DroneShow.timeline(DroneConfig).length
	local slot = DroneShow.slot(period, dusk, dawn, length)
	local shown: number? = nil -- the last event night whose show started (or was covered by a live one)

	local function live(now: number): boolean
		return DroneShow.live(now, sync:GetAttribute(ATTR.DronesStart), sync:GetAttribute(ATTR.DronesEnd))
	end

	local function begin(now: number)
		if live(now) then
			return -- one show at a time: the one in the sky carries on
		end
		-- DronesEnd first, then DronesStart, in the same frame (b3's hum)
		sync:SetAttribute(ATTR.DronesEnd, now + length)
		sync:SetAttribute(ATTR.DronesStart, now)
	end

	local function tick(night: DroneShow.Night, at: number, now: number)
		if DroneShow.due(night, at, shown, slot, length, period) then
			shown = night.number
			begin(now)
		end
	end

	-- the live show ends now: only DronesEnd moves (to now), so it is no longer live for anyone
	local function stop(now: number)
		local finish = DroneShow.cut(now, sync:GetAttribute(ATTR.DronesStart), sync:GetAttribute(ATTR.DronesEnd))
		if finish ~= nil then
			sync:SetAttribute(ATTR.DronesEnd, finish)
		end
	end

	return { tick = tick, begin = begin, stop = stop, length = length }
end

return table.freeze(SkyDrones)
