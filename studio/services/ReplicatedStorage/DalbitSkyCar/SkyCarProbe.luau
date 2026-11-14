--!strict
-- A sky car's height over the surface below (brief 69 item 46), one probe for the pilot's flight (SkyCarPilot) and every
-- client's look of a piloted car (SkyCarMotion), so both read the same ground: a ray straight down from
-- Kit.SkyCar.Flight.ProbeLift over Root (the leg soles' ground, so a resting car finds its surface) to HeightProbe below
-- Root, meeting only collidable parts (no cloud, zone volume or street decor reads as ground) and none of the params'
-- excluded instances (the caller's: the car and the characters aboard). Nothing within it reads HeightProbe, so on a
-- client where the ground below has not streamed in the car reads as high up.
--   SkyCarProbe.params() -> RaycastParams      the probe's params, made once per caller; the caller sets the excluded
--                                              instances (FilterDescendantsInstances)
--   SkyCarProbe.height(params, root, cfg) -> number   studs from Root down to the surface below, at most
--                                              cfg.HeightProbe (Config: Kit.SkyCar.Flight's two probe values)
-- Types: Config.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarProbe. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarProbe.luau.
export type Config = { ProbeLift: number, HeightProbe: number }

local SkyCarProbe = {}

function SkyCarProbe.params(): RaycastParams
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	-- only what the car can stand on: no cloud, zone volume, rain or street decor reads as ground
	ray.RespectCanCollide = true
	return ray
end

function SkyCarProbe.height(params: RaycastParams, root: BasePart, cfg: Config): number
	local from = root.Position + Vector3.new(0, cfg.ProbeLift, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -(cfg.HeightProbe + cfg.ProbeLift), 0), params)
	return if hit ~= nil then math.max(0, root.Position.Y - hit.Position.Y) else cfg.HeightProbe
end

return table.freeze(SkyCarProbe)
