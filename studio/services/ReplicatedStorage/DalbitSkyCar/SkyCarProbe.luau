--!strict
-- A sky car's clearance over the surface below (brief 69 item 46, brief 80), one probe for the pilot's flight (SkyCarPilot),
-- the pilot HUD's clearance line and every client's look of a piloted car (SkyCarMotion), so all read the same ground: a ray straight down from
-- Kit.SkyCar.Flight.ProbeLift over Root (the leg soles' ground, so a resting car finds its surface) to HeightProbe below
-- Root, meeting only collidable parts (no cloud, zone volume or street decor reads as ground) and none of the params'
-- excluded instances (the caller's: the car and the characters aboard). Nothing within it is a miss: height reads
-- HeightProbe, so on a client where the ground below has not streamed in the car reads as high up, and clearance is nil.
-- The HUD's HEIGHT does not read this ray (it is the altitude over the street, SkyCarPilotHudView.altitude).
-- People never hold the car off (item 73): every cast looks past characters, players' and NPCs' alike (a Model holding
-- a Humanoid, the hit part's nearest Model or the one above it). A cast that meets one adds that Model to the params'
-- exclusions (RaycastParams:AddToFilter) and runs again, past at most Flight.ProbePeople a cast; the Model stays
-- excluded, so a crowd beyond that is passed over the next frames, and each caller's exclusions grow only by the
-- people its car has met until it sets them afresh. This needs no knowledge of where NPCs live and nothing per frame
-- for a structure hit beyond two ancestor lookups.
--   SkyCarProbe.params() -> RaycastParams      the probe's params, made once per caller; the caller sets the excluded
--                                              instances (FilterDescendantsInstances)
--   SkyCarProbe.height(params, root, cfg) -> number   studs from Root down to the surface below, at most
--                                              cfg.HeightProbe (Config: Kit.SkyCar.Flight's three probe values)
--   SkyCarProbe.clearance(params, root, cfg) -> number?   the same distance, nil on a miss (height is this or HeightProbe)
--   SkyCarProbe.missHeight(rootY, street, cfg) -> number   the height the flags read on a miss: Root's height over the
--                                              street (street nil: unknown) between 0 and HeightProbe, HeightProbe with
--                                              no street; pure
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
--   SkyCarProbe.past(cast, a, b, c, params, personOf, exclude, most) -> hit?   the look past people, pure so the
--                                              offline test reads its stand-in world through it: cast(a, b, c, params)
--                                              runs, and while its hit is a person's (personOf(hit) gives the person,
--                                              nil for anything else) and fewer than most have been passed,
--                                              exclude(params, person) and it runs again; the last hit stands
--   SkyCarProbe.person(part) -> Model?         the character a part belongs to: its nearest Model or the one above it
--                                              holding a Humanoid; nil for anything else
--   SkyCarProbe.ray(params, from, dir, most) -> RaycastResult?   workspace:Raycast(from, dir, params) looking past
--                                              people (SkyCarProbe.past, at most most of them): the one ray every
--                                              cast here makes, and the server's ground reads (SkyCarPilotProbe)
--   SkyCarProbe.block(params, at, size, dir, most) -> RaycastResult?   workspace:Blockcast(at, size, dir, params)
--                                              looking past people the same way (the footprint's cast, and the server's
--                                              sweep of a flight's corridor)
--   SkyCarProbe.things(parts) -> boolean      whether any of parts (a box query's) is not a person's: the server's
--                                              room check looking past people
-- Types: Config.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarProbe. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarProbe.luau.
local SkyCarNames = require("./SkyCarNames")

export type Config = { ProbeLift: number, HeightProbe: number, ProbePeople: number }

local CLASS = SkyCarNames.Class

local SkyCarProbe = {}

function SkyCarProbe.params(): RaycastParams
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	-- only what the car can stand on: no cloud, zone volume, rain or street decor reads as ground
	ray.RespectCanCollide = true
	return ray
end

function SkyCarProbe.past<A, B, C, P, H, M>(
	cast: (A, B, C, P) -> H?,
	a: A,
	b: B,
	c: C,
	params: P,
	personOf: (H) -> M?,
	exclude: (P, M) -> (),
	most: number
): H?
	local hit = cast(a, b, c, params)
	for _ = 1, most do
		if hit == nil then
			return nil
		end
		local who = personOf(hit)
		if who == nil then
			return hit
		end
		exclude(params, who)
		hit = cast(a, b, c, params)
	end
	return hit
end

function SkyCarProbe.person(part: Instance): Model?
	-- FindFirstAncestorWhichIsA(Model) is a Model; the checker types it by the class name's string alone
	local model = part:FindFirstAncestorWhichIsA(CLASS.Model) :: Model?
	for _ = 1, 2 do
		if model == nil then
			return nil
		end
		if model:FindFirstChildOfClass(CLASS.Humanoid) ~= nil then
			return model
		end
		model = model:FindFirstAncestorWhichIsA(CLASS.Model) :: Model?
	end
	return nil
end

local function personOf(hit: RaycastResult): Model?
	return SkyCarProbe.person(hit.Instance)
end

local function exclude(params: RaycastParams, who: Model)
	params:AddToFilter(who)
end

local function ray(from: Vector3, dir: Vector3, _: nil, params: RaycastParams): RaycastResult?
	return workspace:Raycast(from, dir, params)
end

local function block(at: CFrame, size: Vector3, dir: Vector3, params: RaycastParams): RaycastResult?
	return workspace:Blockcast(at, size, dir, params)
end

function SkyCarProbe.ray(params: RaycastParams, from: Vector3, dir: Vector3, most: number): RaycastResult?
	return SkyCarProbe.past(ray, from, dir, nil, params, personOf, exclude, most)
end

function SkyCarProbe.block(params: RaycastParams, at: CFrame, size: Vector3, dir: Vector3, most: number): RaycastResult?
	return SkyCarProbe.past(block, at, size, dir, params, personOf, exclude, most)
end

function SkyCarProbe.things(parts: { BasePart }): boolean
	for _, part in parts do
		if SkyCarProbe.person(part) == nil then
			return true
		end
	end
	return false
end

local function cast(params: RaycastParams, at: Vector3, cfg: Config): RaycastResult?
	local from = at + Vector3.new(0, cfg.ProbeLift, 0)
	local dir = Vector3.new(0, -(cfg.HeightProbe + cfg.ProbeLift), 0)
	return SkyCarProbe.ray(params, from, dir, cfg.ProbePeople)
end

function SkyCarProbe.clearance(params: RaycastParams, root: BasePart, cfg: Config): number?
	local hit = cast(params, root.Position, cfg)
	return if hit ~= nil then math.max(0, root.Position.Y - hit.Position.Y) else nil
end

function SkyCarProbe.missHeight(rootY: number, street: number?, cfg: Config): number
	if street == nil then
		return cfg.HeightProbe
	end
	return math.min(cfg.HeightProbe, math.max(0, rootY - street))
end

function SkyCarProbe.height(params: RaycastParams, root: BasePart, cfg: Config): number
	local clearance = SkyCarProbe.clearance(params, root, cfg)
	return if clearance ~= nil then clearance else cfg.HeightProbe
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
	local dir = Vector3.new(0, -(cfg.ProbeLift + depth), 0)
	local hit = SkyCarProbe.block(params, at, size, dir, cfg.ProbePeople)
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
