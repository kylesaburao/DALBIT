--!strict
-- The height of a sky car above the ground (brief 69 item 46: HEIGHT is the distance to the nearest surface below the car),
-- one ray shared by the pilot's flight and a passenger's HUD, so both read the same height and classify it the same way
-- (SkyCarFlight.low). Roblox API only for the ray; the numbers are Kit.SkyCar.Flight's.
--   SkyCarGround.params() -> RaycastParams      an Exclude ray that meets only collidable parts (no cloud, zone volume,
--                                               rain or street decor reads as ground)
--   SkyCarGround.height(params, root, flight) -> number   the distance from Root down to the surface below, at most
--       flight.HeightProbe: the ray starts flight.ProbeLift over Root, so a resting car's surface is found; nothing within
--       it reads HeightProbe. The caller sets params.FilterDescendantsInstances to what the ray passes through (the car,
--       the pilot's character)
-- Types: Flight.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarGround. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarGround.luau.
export type Flight = { ProbeLift: number, HeightProbe: number }

local SkyCarGround = {}

function SkyCarGround.params(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	return params
end

function SkyCarGround.height(params: RaycastParams, root: BasePart, flight: Flight): number
	local from = root.Position + Vector3.new(0, flight.ProbeLift, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -(flight.HeightProbe + flight.ProbeLift), 0), params)
	return if hit ~= nil then math.max(0, root.Position.Y - hit.Position.Y) else flight.HeightProbe
end

return table.freeze(SkyCarGround)
