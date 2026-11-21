--!strict
-- The PlayKit play recipes' snapshot (brief 83 item 5): a meshed food model read from live state as the plain table
-- PlayKitRecipeRules judges, the same read on the server (a held copy, a tray, a tablet) and on a client (a table's
-- models, which a client builds into its own Workspace folder and never replicates). Reads only; staged to the client
-- (PlayKitNames.ClientModules).
--   PlayKitRecipeSnap.take(root) -> ModelSnap    root a Model or Tool carrying Kit.Food.Mesh.ItemAttribute (a model with
--                                none reads item nil): its item and stage attributes, and each mesh part (a MeshPart or a
--                                part with Kit.Food.Mesh.StagesAttribute) as PlayKitRecipeRules.PartSnap, in descendant
--                                order, at most PlayKitRecipeNames.Max.Parts of them (truncated says more were left).
--                                The pivot is the Model's, else the first BasePart's; plain counts the other BaseParts
--   PlayKitRecipeSnap.heldMeshed(character) -> Instance?   the first thing under a character carrying the item attribute, a dressed child Model of it first (the chopsticks' morsel)
--                                (a held copy, or its child Model)
-- Values: Kit.Food.Mesh (ItemAttribute, StageAttribute, StagesAttribute, VesselAttribute), Kit.Food.Models.RoleAttribute, FoodModelKit.ATTR.FullH.
-- Test: the judgements are tests/playkit_recipe_rules.luau's; this read is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeSnap (staged to PlayerGui.DalbitPlayKitClient). Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeSnap.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Names = require("./PlayKitRecipeNames")
local Rules = require("./PlayKitRecipeRules")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local FoodModelKit = require(ReplicatedStorage.DalbitFood.FoodModelKit)

local MESH = Kit.Food.Mesh
local CLASS = { BasePart = "BasePart", MeshPart = "MeshPart", Model = "Model", Appearance = "SurfaceAppearance" }

local PlayKitRecipeSnap = {}

local function pivotOf(root: Instance): CFrame?
	if root:IsA(CLASS.Model) then
		return (root :: Model):GetPivot()
	end
	local first = root:FindFirstChildWhichIsA(CLASS.BasePart, true)
	return if first ~= nil then (first :: BasePart).CFrame else nil
end

local function colourOf(part: BasePart): { number }
	local appearance = part:FindFirstChildOfClass(CLASS.Appearance) :: SurfaceAppearance?
	local colour = if appearance ~= nil then appearance.Color else part.Color
	return { colour.R, colour.G, colour.B }
end

local function snapPart(part: BasePart, pivot: CFrame): Rules.PartSnap
	local rel = pivot:ToObjectSpace(part.CFrame)
	local size = part.Size
	local rv, uv, lv = rel.RightVector, rel.UpVector, rel.LookVector
	local function halfOn(pick: (Vector3) -> number): number
		return (math.abs(pick(rv)) * size.X + math.abs(pick(uv)) * size.Y + math.abs(pick(lv)) * size.Z) / 2
	end
	local cf = part.CFrame
	local full = part:GetAttribute(FoodModelKit.ATTR.FullH)
	local stages = part:GetAttribute(MESH.StagesAttribute)
	local role = part:GetAttribute(Kit.Food.Models.RoleAttribute)
	return {
		name = part.Name,
		class = part.ClassName,
		size = { size.X, size.Y, size.Z },
		half = {
			halfOn(function(v)
				return v.X
			end),
			halfOn(function(v)
				return v.Y
			end),
			halfOn(function(v)
				return v.Z
			end),
		},
		rel = { rel.X, rel.Y, rel.Z },
		axis = { cf.RightVector.Y, cf.UpVector.Y, cf.LookVector.Y },
		tr = part.Transparency,
		stages = if type(stages) == "string" then stages else nil,
		full = if type(full) == "number" then full else nil,
		vessel = part:GetAttribute(MESH.VesselAttribute) == true,
		role = if type(role) == "string" then role else nil,
		colour = colourOf(part),
	}
end

function PlayKitRecipeSnap.take(root: Instance): Rules.ModelSnap
	local pivot = pivotOf(root)
	local item, stage = root:GetAttribute(MESH.ItemAttribute), root:GetAttribute(MESH.StageAttribute)
	local out: Rules.ModelSnap = {
		found = pivot ~= nil,
		item = if type(item) == "string" then item else nil,
		stage = if type(stage) == "string" then stage else nil,
		plain = 0,
		parts = {},
	}
	if pivot == nil then
		return out
	end
	for _, d in root:GetDescendants() do
		if d:IsA(CLASS.BasePart) then
			local part = d :: BasePart
			if part:IsA(CLASS.MeshPart) or part:GetAttribute(MESH.StagesAttribute) ~= nil then
				if #out.parts < Names.Max.Parts then
					table.insert(out.parts, snapPart(part, pivot))
				else
					out.truncated = true
				end
			else
				out.plain = (out.plain or 0) + 1
			end
		end
	end
	return out
end

function PlayKitRecipeSnap.heldMeshed(character: Instance): Instance?
	for _, d in character:GetDescendants() do
		if d:GetAttribute(MESH.ItemAttribute) ~= nil then
			-- the game's order (FoodMeshModels.meshedIn): a dressed child Model before the dressed root
			for _, c in d:GetChildren() do
				if c:IsA("Model") and c:GetAttribute(MESH.ItemAttribute) ~= nil then
					return c
				end
			end
			return d
		end
	end
	return nil
end

return table.freeze(PlayKitRecipeSnap)
