--!strict
-- A piloted car's flight as every client reads it (brief 69 item 14; docs/detail-notes/68/runtime.md "The cars"): from
-- its Root's velocity, look and height over the surface below, whether it is landed or stopped low and how fast it goes,
-- the record SkyCarPose sets a piloted car's legs, doors, belts and glows by. Pure Luau, no Roblox API. The flags are
-- SkyCarFlight.classify's with Kit.SkyCar.Flight's thresholds, the pilot's own readout, so every client opens the
-- doors and lowers the legs where the pilot's HUD allows the step-out. The pilot publishes none of this: each client
-- reads it from the replicated Root (SkyCarMotion), so no server write follows the flight.
--   SkyCarFlown.new() -> Flown                         a car's record, made once when it is tracked
--   SkyCarFlown.read(flown, vel, look, height, cfg)    the frame's reading into flown, allocating nothing: vel is Root's
--                                                      AssemblyLinearVelocity, look its LookVector, height the probe's
--                                                      distance down (SkyCarFlight.Config cfg)
-- Flown's fields: landed (SkyCarFlight's landed, kept per car for its hysteresis), down (landed, or stopped within
-- ExitDrop: the doors open, item 18), height (studs over the surface below), speed (studs/s) and lead (+1 moving along
-- Root's look, -1 against it, 0 when its flat speed is under StillSpeed: SkyCarPath.Motion's lead, so the trailing
-- cruise thruster pushes).
-- Test: tests/skycar_flown.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarFlown. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlown.luau.
local SkyCarFlight = require("./SkyCarFlight")
local SkyCarTypes = require("./SkyCarTypes")

type Vec = SkyCarTypes.Vec

export type Flown = { landed: boolean, down: boolean, height: number, speed: number, lead: number }

local SkyCarFlown = {}

function SkyCarFlown.new(): Flown
	return { landed = false, down = false, height = 0, speed = 0, lead = 0 }
end

function SkyCarFlown.read(flown: Flown, vel: Vec, look: Vec, height: number, cfg: SkyCarFlight.Config)
	local speed = math.sqrt(vel.x * vel.x + vel.y * vel.y + vel.z * vel.z)
	local low, stopped, landed = SkyCarFlight.classify(speed, height, flown.landed, cfg)
	flown.landed, flown.down = landed, landed or (stopped and low)
	flown.height, flown.speed = height, speed
	local flat = math.sqrt(vel.x * vel.x + vel.z * vel.z)
	local along = vel.x * look.x + vel.z * look.z
	flown.lead = if flat <= cfg.StillSpeed then 0 elseif along >= 0 then 1 else -1
end

return table.freeze(SkyCarFlown)
