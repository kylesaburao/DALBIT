--!strict
-- A passenger's flying readout (brief 69 items 18 and 40; the boards' Pilot 10 to 12): the speed and height of the car
-- they ride in, classified as the pilot's are (SkyCarFlight.classify: the one place ExitDrop and StillSpeed
-- are read). Pure Luau, no Roblox API: the HUD glue samples the car's velocity, its probe distance (SkyCarProbe.clearance)
-- and its altitude over the street (SkyCarPilotHudView.altitude) and passes them in. A passenger has no controls, so every held flag is off and the seats' lock is the pilot's.
--   SkyCarPassenger.readout(speed, height, clearance, altitude, flight) -> Readout   speed in studs/s; height, the
--       flags' distance to the surface below (the clearance, or SkyCarProbe.missHeight on a miss); clearance, the
--       probe's distance (nil on a miss) and altitude over the street, in studs; limit is off (TURN BACK
--       is the pilot's line), low and stopped from `flight` (Kit.SkyCar.Flight)
-- Types: Readout (SkyCarPilotHudView's).
-- Test: tests/skycar_passenger.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPassenger. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPassenger.luau.
local SkyCarFlight = require("./SkyCarFlight")
local SkyCarPilotHudView = require("./SkyCarPilotHudView")

export type Readout = SkyCarPilotHudView.Readout

local SkyCarPassenger = {}

function SkyCarPassenger.readout(
	speed: number,
	height: number,
	clearance: number?,
	altitude: number,
	flight: SkyCarFlight.Config
): Readout
	local low, stopped = SkyCarFlight.classify(speed, height, false, flight)
	return {
		speed = speed,
		height = height,
		altitude = altitude,
		clearance = clearance,
		limit = false,
		low = low,
		stopped = stopped,
		locked = false,
		up = false,
		down = false,
		boost = false,
	}
end

return table.freeze(SkyCarPassenger)
