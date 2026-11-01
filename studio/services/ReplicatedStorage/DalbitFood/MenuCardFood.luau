--!strict
-- A menu item's model for its ordering card (brief 31 6b3-F "ordering cards"; MenuRows hands it to MenuCard): the
-- recipe MenuCardModel chooses, built with the table's own builder (FoodRecipes' full, the recipes TableDetail draws a
-- table with), at the origin, unparented. Its recipes are taken from FoodRecipes.register through a stand-in for
-- TableDetail that keeps them and wears no flair (a card shows the house's own plate and glass).
-- An item with no model is nil: by design for Kit.Food.Menu.Card.GlyphOnly's glyphs; otherwise (a class, side or recipe
-- with no builder) it warns once for the item and its card shows its glyph.
--
--   MenuCardFood.new(Kit) -> (item: MenuData.Item) -> Model?   Kit: ReplicatedStorage.DalbitShared.Kit
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuCardFood. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuCardFood.luau in the project folder.
local FoodRecipes = require("./FoodRecipes") :: any
local MenuCardModel = require("./MenuCardModel")
local MenuData = require("./MenuData")

local MenuCardFood = {}

type Recipe = { full: (parent: Instance, attrs: { [string]: any }) -> Model? }

function MenuCardFood.new(Kit: any): (item: MenuData.Item) -> Model?
	local A, C = Kit.Food.Detail.Attr, Kit.Food.Menu.Card
	local recipes: { [string]: Recipe } = {}
	FoodRecipes.register({
		define = function(name: string, def: Recipe)
			recipes[name] = def
		end,
		wear = function(): Model?
			return nil
		end,
	})
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, why: string)
		if not warned[key] then
			warned[key] = true
			warn("MenuCardFood: " .. key .. " shows its glyph: " .. why)
		end
	end

	return function(item: MenuData.Item): Model?
		local chosen = MenuCardModel.of(item, Kit)
		if chosen == nil then
			if C.GlyphOnly[item.glyph] ~= true then
				warnOnce(item.key, "no recipe for its class or side")
			end
			return nil
		end
		local recipe = recipes[chosen.recipe]
		if recipe == nil then
			warnOnce(item.key, "FoodRecipes has no " .. chosen.recipe)
			return nil
		end
		chosen.attrs[A.Pivot] = CFrame.new(0, Kit.Y0, 0)
		local scratch = Instance.new("Folder")
		local model = recipe.full(scratch, chosen.attrs)
		if model ~= nil then
			model.Parent = nil
		else
			warnOnce(item.key, chosen.recipe .. " built nothing")
		end
		scratch:Destroy()
		return model
	end
end

return table.freeze(MenuCardFood)
