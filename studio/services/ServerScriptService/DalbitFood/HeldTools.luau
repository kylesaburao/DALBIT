--!strict
-- HeldTools: the seated tools' held models (brief 74 items 35, 36 and 38; docs/detail-notes/74/two-tools-contract.md
-- section 5), built on the server for a seat Tool (ToolWorld) and for the chopsticks a held food rides on (EatHeldModel).
--   chopsticks(flairId?, dress?): the owner's CHOPSTICKS cosmetic when flairId names one the profile's registered flair
--   builder makes (TableDetail.wear on the Kit.Profile.Flair CHOPSTICKS slot: ProfileFlair, with the session's meshes),
--   shown as its finish's meshes where FoodMeshes.Finishes has them ready (FoodMeshModels.finish, brief 74 item 38),
--   else the table's house pair (SettingModels.chopsticks), dressed by `dress` with its Kit.Food.SeatTools.Mesh key when
--   a mesh is there (the table items' mesh switch, FoodMeshModels.dress when no `dress` is given; the part stand-in
--   otherwise). Either is scaled so its length is Kit.Food.Eat.Chopsticks' L. scissors(dress?): the table's scissors
--   (SettingModels.scissors), dressed the same way, at their own size.
--   Each comes back ready for a Tool: a Model named its ToolNames.GEAR value, unparented, its pivot at the handle end
--   with the length along the pivot's -Z (the tips at pivot * CFrame.new(0, 0, -length), as a held utensil lies), every
--   part unanchored, massless, never colliding, touched or queried. Unmarked, so a seat Tool's hotbar slot draws it
--   whole; the caller that puts food on the pair (EatHeldModel) marks its parts Kit.Food.Tools.UtensilAttribute, as it
--   marks a held utensil's today.
--
--   HeldTools.chopsticks(flairId: string?, dress: Dress?) -> Model
--   HeldTools.scissors(dress: Dress?) -> Model
-- Types: Dress (model, recipe) -> boolean, true when it put the mesh on.
-- Values: Kit.Food.Eat.Chopsticks (L), Kit.Food.SeatTools.Mesh, Kit.Profile.Flair.
-- ModuleScript at ServerScriptService.DalbitFood.HeldTools. Mirror of
-- studio/services/ServerScriptService/DalbitFood/HeldTools.luau.
local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local FoodMeshModels = require("../../ReplicatedStorage/DalbitFood/FoodMeshModels")
local SettingModels = require("../../ReplicatedStorage/DalbitFood/SettingModels")
local TableDetail = require("../../ReplicatedStorage/DalbitFood/TableDetail")
local ToolNames = require("../../ReplicatedStorage/DalbitFood/ToolNames")

export type Dress = (model: Model, recipe: string) -> boolean

local HeldTools = {}

local GEAR, MESH = ToolNames.GEAR, Kit.Food.SeatTools.Mesh
-- the Kit.Profile.Flair slot the CHOPSTICKS cosmetics fill
local FLAIR_SLOT = Kit.Profile.Flair.CHOPSTICKS
-- Roblox's class name read here
local PART = "BasePart"

-- a quarter turn about the pivot's up: the built length (its +X) along the held pivot's -Z
local ALONG = CFrame.Angles(0, -math.pi / 2, 0)

-- the model made ready for a Tool: named, its parts loose and inert, its pivot at the handle end of its length
local function ready(model: Model, name: string): Model
	model.Name = name
	model.WorldPivot = CFrame.new(model:GetPivot().Position)
	local box, size = model:GetBoundingBox()
	model.WorldPivot = box * CFrame.new(-size.X / 2, 0, 0) * ALONG
	for _, d in model:GetDescendants() do
		if d:IsA(PART) then
			local p = d :: BasePart
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
		end
	end
	model.Parent = nil
	return model
end

-- the table items' mesh switch on a held tool: no entry attributes
local function meshDress(model: Model, recipe: string): boolean
	return FoodMeshModels.dress(model, recipe, {})
end

-- the house piece, dressed with its mesh when one is there
local function house(build: (parent: Instance, f: CFrame) -> Model, recipe: string, dress: Dress?): Model
	local holder = Instance.new("Model")
	local model = build(holder, CFrame.identity)
	-- false: the switch has no mesh for this recipe yet, so the part stand-in shows (the switch warns its reasons)
	local dressWith: Dress = if dress ~= nil then dress else meshDress
	dressWith(model, recipe)
	model.Parent = nil
	holder:Destroy()
	return model
end

function HeldTools.chopsticks(flairId: string?, dress: Dress?): Model
	local model = if flairId ~= nil then TableDetail.wear(FLAIR_SLOT, flairId, nil) else nil
	if model ~= nil and flairId ~= nil then
		-- false: no finish meshes ready for it, so its parts show
		FoodMeshModels.finish(model, flairId)
	elseif flairId ~= nil then
		warn("HeldTools: the CHOPSTICKS " .. flairId .. " builds no model: the house pair is held")
	end
	local built = if model ~= nil then model else house(SettingModels.chopsticks, MESH.Chopsticks, dress)
	local length = built:GetExtentsSize().X
	if length > 0 then
		built:ScaleTo(built:GetScale() * Kit.Food.Eat.Chopsticks.L / length)
	end
	return ready(built, GEAR.Chopsticks)
end

function HeldTools.scissors(dress: Dress?): Model
	return ready(house(SettingModels.scissors, MESH.Scissors, dress), GEAR.Scissors)
end

return table.freeze(HeldTools)
