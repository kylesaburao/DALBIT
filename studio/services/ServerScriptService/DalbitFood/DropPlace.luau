--!strict
-- Where a dropped item or a spill lands (brief 37 answers 50, 66, 133): thin Roblox glue over DropRules.tableAt, shared
-- by the drops (ToolDrop) and the drinks' spills (EatDrinkWorld).
--   ground: the first collidable surface straight under a point, by one downward ray reaching
-- Workspace.FallenPartsDestroyHeight (under the ground district's street, so a drop off the junction lands on the street);
-- every player's character and the parts passed are looked through.
--   tableAt: the table a point is at, from the table tops' extents on Workspace.<Kit.Food.Eat.WorkspaceFolder>/
-- <Kit.Food.Hand.SpotsFolder>/<key> (Spots.ATTR Pivot and Size, as HandPresence reads them), judged by DropRules.tableAt
-- with Kit.Food.Eat.Reach and Kit.Food.Tools.TableBand. A table with no extent (a tablet place) is never a spill's table.
--
--   DropPlace.new(m) -> Place   m: { Kit, DropRules, Spots } (the shared modules, passed in)
--   place.ground(from, exclude) -> Vector3?   nil when nothing collidable is under it
--   place.tableAt(at) -> string?              nil at no table
-- Types: Deps, Place.
-- Values: Kit.Food.Eat (WorkspaceFolder, Reach), Kit.Food.Hand.SpotsFolder, Kit.Food.Tools.TableBand.
-- ModuleScript at ServerScriptService.DalbitFood.DropPlace. Mirror of
-- studio/services/ServerScriptService/DalbitFood/DropPlace.luau.
local Players = game:GetService("Players")

type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type DropRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.DropRules))
type SpotsT = typeof(require(game.ReplicatedStorage.DalbitFood.Spots))

export type Deps = { Kit: KitT, DropRules: DropRulesT, Spots: SpotsT }

export type Place = {
	ground: (from: Vector3, exclude: { Instance }) -> Vector3?,
	tableAt: (at: Vector3) -> string?,
}

local DropPlace = {}

-- Roblox's own value type names a top's attributes are checked against
local TYPE = table.freeze({ CFrame = "CFrame", Vector3 = "Vector3" })

function DropPlace.new(m: Deps): Place
	local Kit, DropRules = m.Kit, m.DropRules
	local E, SA = Kit.Food.Eat, m.Spots.ATTR

	local function ground(from: Vector3, exclude: { Instance }): Vector3?
		local depth = from.Y - workspace.FallenPartsDestroyHeight
		if depth <= 0 then
			return nil
		end
		local skip = table.clone(exclude)
		for _, player in Players:GetPlayers() do
			local char = player.Character
			if char ~= nil then
				table.insert(skip, char)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = skip
		params.RespectCanCollide = true
		local hit = workspace:Raycast(from, Vector3.new(0, -depth, 0), params)
		return if hit ~= nil then hit.Position else nil
	end

	local function tableAt(at: Vector3): string?
		local root = workspace:FindFirstChild(E.WorkspaceFolder)
		local spots = if root ~= nil then root:FindFirstChild(Kit.Food.Hand.SpotsFolder) else nil
		if spots == nil then
			return nil
		end
		local tops = {}
		for _, extent in spots:GetChildren() do
			local pivot, size = extent:GetAttribute(SA.Pivot), extent:GetAttribute(SA.Size)
			if typeof(pivot) == TYPE.CFrame and typeof(size) == TYPE.Vector3 then
				local p = (pivot :: CFrame):PointToObjectSpace(at)
				local s = size :: Vector3
				table.insert(tops, { key = extent.Name, dx = p.X, dy = p.Y, dz = p.Z, sizeX = s.X, sizeZ = s.Z })
			end
		end
		return DropRules.tableAt(tops, E.Reach, Kit.Food.Tools.TableBand)
	end

	return { ground = ground, tableAt = tableAt }
end

return table.freeze(DropPlace)
