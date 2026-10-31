-- The live table setting's recipes for TableDetail (phase 6b1, brief 22 A5 and item 22; the contract:
-- docs/detail-notes/6b/interfaces.md, item 22). The server keeps a sat table's setting as TableItems entries
-- (Setting writes them); each client builds the entries near it in full and the farther ones simple, through these:
--
--   Utensils  full: chopsticks and a spoon on their rest (SettingModels.utensils); its FlairId's Chopsticks flair in
--             place of the chopsticks. simple: nothing (no cutlery far off)
--   Dish      full: the two-well dipping dish (SettingModels.dish), its Seed. simple: one disc
--   ToolRest  full: the tongs and scissors on their walnut rest (SettingModels.tools); its FlairId's Tongs flair in
--             place of the tongs. simple: one slab
--   Basket    full: the lettuce basket (SettingModels.basket), its Seed. simple: one cylinder
--
-- An entry's attributes (TableItems): Pivot (a CFrame, the piece's foot, turned as Kit.yaw turns a plan yaw), Seed,
-- FlairId. The plate, the banchan and the place glass are FoodModels' recipes (Plate, Banchan, SojuGlass; builder2's,
-- wearing their own flair).
--   SettingRecipes.register(TableDetail)   defines the recipes above with TableDetail.define
--   SettingRecipes.recipes                 recipe -> { full, simple, update } (as defined)
-- ModuleScript at ReplicatedStorage.DalbitFood.SettingRecipes. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/SettingRecipes.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local SettingModels = require(here:WaitForChild("SettingModels"))

local SettingRecipes = {}

local S = Kit.Food.Setting
local V = S.Pieces
local PROP = { decor = true, CastShadow = false }

-- an entry's pivot as the plan's (x, y, z) and yaw, as the constructors take them
local function planOf(pivot: CFrame): (number, number, number, number)
	local p, x = pivot.Position, pivot.XVector
	return p.X, -p.Z, p.Y - Kit.Y0, math.deg(math.atan2(-x.Z, x.X))
end

-- the flair model for slot and the entry's FlairId over the house piece `house` (pivoted onto it, anchored, decor), or
-- nil (no FlairId, no builder, or the builder fails or gives no Model)
local function flairOver(TableDetail, slot: string, attrs, house: Model): Model?
	local id = attrs.FlairId
	if id == nil then
		return nil
	end
	local build = TableDetail.flairFor(slot)
	if not build then
		return nil
	end
	local ok, model = pcall(build, id, attrs)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		if not ok then
			warn("SettingRecipes: the " .. slot .. " flair " .. tostring(id) .. ": " .. tostring(model))
		end
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	model:PivotTo(house:GetPivot())
	model.Parent = house.Parent
	house:Destroy()
	return model
end

-- one plain part: a box (sx along, sy up, sz across) or, with cylinder, a vertical cylinder of radius sx and height sy;
-- standing on the pivot
local function one(parent: Instance, name: string, pivot: CFrame, sx: number, sy: number, sz: number, finish,
	cylinder: boolean?): Model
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
	recipes.Utensils = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			local built = SettingModels.utensils(parent, x, y, z, yaw)
			flairOver(TableDetail, "Chopsticks", attrs, built.chopsticks)
			return built.model
		end,
		simple = function()
			return nil
		end,
	}
	recipes.Dish = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			return SettingModels.dish(parent, x, y, z, yaw, attrs.Seed).model
		end,
		simple = function(parent, attrs)
			local along = SettingModels.half("Dish")
			return one(parent, "Dish", attrs.Pivot, along, V.Dish.H, 0, simple.Dish, true)
		end,
	}
	recipes.ToolRest = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			local built = SettingModels.tools(parent, x, y, z, yaw)
			flairOver(TableDetail, S.TableSlot, attrs, built.tongs)
			return built.model
		end,
		simple = function(parent, attrs)
			local r = V.ToolRest
			return one(parent, "ToolRest", attrs.Pivot, r.L, r.T + r.Lip, r.W, simple.ToolRest)
		end,
	}
	recipes.Basket = {
		full = function(parent, attrs)
			local x, y, z, yaw = planOf(attrs.Pivot)
			return SettingModels.basket(parent, x, y, z, yaw, attrs.Seed).model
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
