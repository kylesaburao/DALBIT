--!strict
-- The lifts' body queries (phase 5o; Lifts' header has the contract): who stands in a box, who is aboard a car's Cab, a
-- character's Humanoid and root, standing a character on a floor, and plan x, y and z of a world point. The runtime
-- (Lifts) asks; nothing here keeps state but the overlap's filter (Lifts.start excludes the lifts' own parts).
--   LiftBodies.planXY(v), LiftBodies.planZ(v)   -- a world point's plan x and y, and its plan z (Kit.world's inverse)
--   LiftBodies.exclude(instances)                -- the box queries leave out these and their descendants
--   LiftBodies.rootsIn(cf, size)                 -- the root parts of characters in the box: model -> root
--   LiftBodies.bodiesIn(cf, size)                -- the characters any of whose parts are in the box: model -> root
--   LiftBodies.inside(part, p)                   -- whether world point p is inside part's box
--   LiftBodies.rootOf(model?)                    -- a character's Humanoid and root part (either nil)
--   LiftBodies.aboardIn(cab, shaft, carZ)        -- everyone aboard a car (its Cab, its footprint, its floor's level)
--   LiftBodies.stand(model, root, cf)            -- a character stood at cf on a floor, still, the place streamed in
-- ModuleScript at ServerScriptService.DalbitLifts.LiftBodies. Mirror of studio/lifts/LiftBodies.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
local LiftGeometry = require("./LiftGeometry")
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi

local L = Kit.Lifts

local LiftBodies = {}

-- plan x and y of a world point (Kit.world's inverse on the ground plane)
local ORIGIN: Vector3 = Kit.world(0, 0, 0)
local EAST: Vector3, NORTH: Vector3 = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN
function LiftBodies.planXY(v: Vector3): LiftGeometry.Point
	local d = v - ORIGIN
	return { d:Dot(EAST), d:Dot(NORTH) }
end
local UP: Vector3 = Kit.world(0, 0, 1) - ORIGIN
function LiftBodies.planZ(v: Vector3): number
	return (v - ORIGIN):Dot(UP)
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = false
function LiftBodies.exclude(instances: { Instance })
	overlap.FilterDescendantsInstances = instances
end

-- a character's Humanoid and root part, either nil when it has none
function LiftBodies.rootOf(model: Model?): (Humanoid?, BasePart?)
	if model == nil then
		return nil, nil
	end
	local humanoid = model:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid?
	return humanoid, if humanoid ~= nil then humanoid.RootPart else nil
end

-- the root parts of characters (players and NPCs: any model with a Humanoid) in the box cf, size; model -> root
function LiftBodies.rootsIn(cf: CFrame, size: Vector3): { [Model]: BasePart }
	local out = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, overlap) do
		local model = part.Parent
		local humanoid = if model ~= nil then model:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid? else nil
		if humanoid ~= nil and humanoid.RootPart == part then
			out[model :: Model] = part
		end
	end
	return out
end

-- whether world point p is inside part's box
function LiftBodies.inside(part: BasePart, p: Vector3): boolean
	local q = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	return math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y and math.abs(q.Z) <= h.Z
end

-- the characters (models with a Humanoid) any of whose parts are in the box cf, size (an accessory's handle included):
-- model -> its root
function LiftBodies.bodiesIn(cf: CFrame, size: Vector3): { [Model]: BasePart }
	local out = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, overlap) do
		local model = part:FindFirstAncestorWhichIsA(N.Class.Model)
		while model ~= nil and model:FindFirstChildOfClass(N.Class.Humanoid) == nil do
			model = model:FindFirstAncestorWhichIsA(N.Class.Model)
		end
		local _, root = LiftBodies.rootOf(model :: Model?)
		if model ~= nil and root ~= nil then
			out[model :: Model] = root
		end
	end
	return out
end

-- everyone aboard the car whose Cab is cab, shaft its footprint (Lifts.shaft's or Lifts.serviceShaft's), its floor at
-- level carZ: model -> root. A player by Lifts.aboard (any part of them in the Cab, or their root over its floor within
-- AboardReach: mid-jump); an NPC by its root in the Cab
function LiftBodies.aboardIn(cab: BasePart, shaft: LiftGeometry.Cab, carZ: number): { [Model]: BasePart }
	local out: { [Model]: BasePart } = {}
	for model, root in LiftBodies.rootsIn(cab.CFrame, cab.Size) do
		if Players:GetPlayerFromCharacter(model) == nil then
			out[model] = root
		end
	end
	local touching = LiftBodies.bodiesIn(cab.CFrame, cab.Size)
	for _, player in Players:GetPlayers() do
		local model = player.Character
		local _, root = LiftBodies.rootOf(model)
		if
			model ~= nil
			and root ~= nil
			and LiftGeometry.aboard(
				shaft,
				(touching[model] :: BasePart?) ~= nil,
				LiftBodies.planXY(root.Position),
				LiftBodies.planZ(root.Position) - carZ,
				L.AboardReach
			)
		then
			out[model] = root
		end
	end
	return out
end

-- stands a character (model, root) at cf, a CFrame on a floor: its root HipHeight and half its height over it (as the
-- staff teleport stands it), still; and streams the place in for its player
function LiftBodies.stand(model: Model, root: BasePart, cf: CFrame)
	local humanoid = LiftBodies.rootOf(model)
	local lift = (if humanoid ~= nil then humanoid.HipHeight else 0) + root.Size.Y / 2
	model:PivotTo((cf + Vector3.new(0, lift, 0)) * root.CFrame:ToObjectSpace(model:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	local player = Players:GetPlayerFromCharacter(model)
	if player ~= nil then
		task.spawn(pcall, player.RequestStreamAroundAsync, player, cf.Position)
	end
end

return LiftBodies
