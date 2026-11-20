-- The live table setting's recipes for TableDetail (phase 6b1, brief 22 A5 and item 22; the contract:
-- docs/detail-notes/6b/interfaces.md, item 22). The server keeps a sat table's setting as TableItems entries
-- (Setting writes them); each client builds the entries near it in full and the farther ones simple, through these:
--
--   Utensils  full: the chopsticks on their rest (SettingModels.utensils); its FlairId's Chopsticks flair in
--             place of the chopsticks. simple: nothing (no cutlery far off)
--   Dish      full: the two-well dipping dish (SettingModels.dish), its Seed. simple: one disc
--   ToolRest  full: the scissors on their walnut rest (SettingModels.tools). simple: one slab
--   Basket    full: the lettuce basket (SettingModels.basket), its Seed. simple: one cylinder
--
-- An entry's attributes (TableItems): Pivot (a CFrame, the piece's foot, turned as Kit.yaw turns a plan yaw), Seed,
-- FlairId. The plate, the banchan and the place glass are FoodModels' recipes (Plate, Banchan, SojuGlass; builder2's,
-- wearing their own flair). Each full is dressed with its recipe's meshes before any flair (FoodMeshModels.dress, brief
-- 72; docs/detail-notes/72/runtime-switch.md section 2.2): the Chopsticks flair replaces the nested Chopsticks model,
-- which holds the chopsticks' meshes.
--   SettingRecipes.register(TableDetail)   defines the recipes above with TableDetail.define
--   SettingRecipes.recipes                 recipe -> { full, simple, update } (as defined)
-- ModuleScript at ReplicatedStorage.DalbitFood.SettingRecipes. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/SettingRecipes.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local SettingModels = require(here:WaitForChild("SettingModels"))
local TableItems = require(here:WaitForChild("TableItems"))
local FoodMeshModels = require("./FoodMeshModels")

local SettingRecipes = {}

local S = Kit.Food.Setting
local V = S.Pieces
local PROP = { decor = true, CastShadow = false }
-- the recipes' names (the generated FoodMeshes' selectors name the same)
local RECIPE = table.freeze({ Utensils = "Utensils", Dish = "Dish", ToolRest = "ToolRest", Basket = "Basket" })

-- a constructor's model dressed with its recipe's meshes where they are ready (else its parts stay)
local function dressed(model: Model, recipe: string, attrs): Model
	FoodMeshModels.dress(model, recipe, attrs)
	return model
end

-- an entry's pivot as the plan's (x, y, z) and yaw, as the constructors take them
local planOf = TableItems.planOf

-- the slot's flair for the entry's FlairId (TableDetail.wear) in place of the house piece `house`, or nil (house kept)
local function flairOver(TableDetail, slot: string, attrs, house: Model): Model?
	local model = TableDetail.wear(slot, attrs.FlairId, attrs)
	if not model then
		return nil
	end
	model:PivotTo(house:GetPivot())
	model.Parent = house.Parent
	house:Destroy()
	return model
end

-- one plain part: a box (sx along, sy up, sz across) or, with cylinder, a vertical cylinder of radius sx and height sy;
-- standing on the pivot
local function one(
	parent: Instance,
	name: string,
	pivot: CFrame,
	sx: number,
	sy: number,
	sz: number,
	finish,
	cylinder: boolean?
): Model
	local m = Instance.new("Model")
	m.Name = name
	local p = Instance.new("Part")
	p.Name = name
	if cylinder then
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(sy, 2 * sx, 2 * sx)
		p.CFrame = pivot * CFrame.new(0, sy / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	else
		p.Size = Vector3.new(sx, sy, sz)
		p.CFrame = pivot * CFrame.new(0, sy / 2, 0)
	end
	Kit.finish(p, finish, PROP)
	p.Parent = m
	m.WorldPivot = pivot
	m.Parent = parent
	return m
end

local function define(TableDetail)
	local simple = S.Simple
	local recipes = {}
	recipes[RECIPE.Utensils] = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			local built = SettingModels.utensils(parent, x, y, z, yaw)
			dressed(built.model, RECIPE.Utensils, attrs)
			flairOver(TableDetail, "Chopsticks", attrs, built.chopsticks)
			return built.model
		end,
		simple = function()
			return nil
		end,
	}
	recipes[RECIPE.Dish] = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			return dressed(SettingModels.dish(parent, x, y, z, yaw, attrs.Seed).model, RECIPE.Dish, attrs)
		end,
		simple = function(parent, attrs)
			local along = SettingModels.half("Dish")
			return one(parent, "Dish", attrs.Pivot, along, V.Dish.H, 0, simple.Dish, true)
		end,
	}
	recipes[RECIPE.ToolRest] = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			return dressed(SettingModels.tools(parent, x, y, z, yaw).model, RECIPE.ToolRest, attrs)
		end,
		simple = function(parent, attrs)
			local r = V.ToolRest
			return one(parent, "ToolRest", attrs.Pivot, r.L, r.T + r.Lip, r.W, simple.ToolRest)
		end,
	}
	recipes[RECIPE.Basket] = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			return dressed(SettingModels.basket(parent, x, y, z, yaw, attrs.Seed).model, RECIPE.Basket, attrs)
		end,
		simple = function(parent, attrs)
			local b = V.Basket
			return one(parent, "Basket", attrs.Pivot, b.R, b.H, 0, simple.Basket, true)
		end,
	}
	for name, r in recipes do
		TableDetail.define(name, r)
	end
	SettingRecipes.recipes = recipes
end

function SettingRecipes.register(TableDetail)
	define(TableDetail)
end

return SettingRecipes
