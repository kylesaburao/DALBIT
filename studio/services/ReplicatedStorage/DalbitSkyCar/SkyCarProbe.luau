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
--   SkyCarProbe.under(params, root, offset, cfg) -> (number, number)   the same ray from the point offset (in Root's
--                                              frame; a leg pad's centre, item 68): the world height of the surface
--                                              below and its normal's up component, or (-math.huge, 0) with none
--   SkyCarProbe.footprint(params, frame, offset, size, depth, cfg) -> number   the highest surface under a level box
--                                              (a leg pad's footprint, item 68, or a hull cell, item 69): a Blockcast
--                                              of size (studs, frame's axes) straight down from ProbeLift over the
--                                              point offset in frame (Root's position turned to its heading alone, so
--                                              the box lies level) to depth under it, meeting what the ray meets; the
--                                              world height of the first surface the box meets, or -math.huge with
--                                              none. A shape cast misses a part the box overlaps where it starts, so
--                                              the box is thin and starts ProbeLift over Root, above the car's
--                                              underside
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

local function cast(params: RaycastParams, at: Vector3, cfg: Config): RaycastResult?
	local from = at + Vector3.new(0, cfg.ProbeLift, 0)
	return workspace:Raycast(from, Vector3.new(0, -(cfg.HeightProbe + cfg.ProbeLift), 0), params)
end

function SkyCarProbe.height(params: RaycastParams, root: BasePart, cfg: Config): number
	local hit = cast(params, root.Position, cfg)
	return if hit ~= nil then math.max(0, root.Position.Y - hit.Position.Y) else cfg.HeightProbe
end

function SkyCarProbe.footprint(
	params: RaycastParams,
	frame: CFrame,
	offset: Vector3,
	size: Vector3,
	depth: number,
	cfg: Config
): number
	local at = frame * CFrame.new(offset + Vector3.new(0, cfg.ProbeLift, 0))
	local hit = workspace:Blockcast(at, size, Vector3.new(0, -(cfg.ProbeLift + depth), 0), params)
	return if hit ~= nil then hit.Position.Y else -math.huge
end

function SkyCarProbe.under(params: RaycastParams, root: BasePart, offset: Vector3, cfg: Config): (number, number)
	local hit = cast(params, root.CFrame:PointToWorldSpace(offset), cfg)
	if hit == nil then
		return -math.huge, 0
	end
	return hit.Position.Y, hit.Normal.Y
end

return table.freeze(SkyCarProbe)
