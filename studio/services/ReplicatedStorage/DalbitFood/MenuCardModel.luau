--!strict
-- Which model an ordering card shows for a menu item (brief 31 6b3-F "ordering cards"): pure Luau on plain values, so the
-- offline test (studio/services/ReplicatedStorage/DalbitFood/tests/menucard.luau) drives it over every MenuData item. The
-- card builds the item with the table's own recipe (FoodRecipes' full, as TableDetail does), one piece of what a delivery
-- lays for it:
--   a grill side (MenuData's `grill`)      its dish, Kit.Food.Table.SideRecipe[grill], full
--   any other item                         the recipe Kit.Food.Menu.Card.GlyphRecipes names for its glyph, else
--                                          Card.Recipes' for its kitchen class (Kit.Food.Table.KitchenClass): a meat
--                                          plate, a stew pot, a plate of its food, a glass of its drink, a banchan dish
-- Its attributes (Kit.Food.Detail.Attr's names): FoodItem, the item's key (a plate's food, a glass's drink); on a meat
-- plate Class, its grill class (Kit.Food.Table.GrillClass), and MeatClass, the item's `meat` when it names one. The other
-- attributes take the recipe's full-state defaults (a full plate, a full glass, every piece).
-- No model (nil): an item whose glyph is in Card.GlyphOnly (a model no client can build: the champagne tower's coupes and
-- the lightstick are server parts), or whose class or side has no recipe (it warns at the caller). Its card shows its
-- glyph.
--
--   MenuCardModel.of(item, Kit) -> Model?   Model = { recipe: string, attrs: { [string]: any } }
-- FoodRules.layPieces (ServerScriptService, server only) chooses the delivered pieces by the same Kit tables.
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuCardModel. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuCardModel.luau in the project folder.

local MenuCardModel = {}

export type Model = { recipe: string, attrs: { [string]: any } }

-- the item fields read here (MenuData.Item's)
export type Item = { key: string, class: string, glyph: string, meat: string?, grill: string? }

function MenuCardModel.of(item: Item, Kit: any): Model?
	local T, A, C = Kit.Food.Table, Kit.Food.Detail.Attr, Kit.Food.Menu.Card
	if C.GlyphOnly[item.glyph] == true then
		return nil
	end
	local attrs: { [string]: any } = { [A.FoodItem] = item.key }
	if item.grill ~= nil then
		local side: string? = T.SideRecipe[item.grill]
		return if side ~= nil then { recipe = side, attrs = attrs } else nil
	end
	local recipe: string? = C.GlyphRecipes[item.glyph]
	if recipe == nil then
		local class: string? = T.KitchenClass[item.class]
		recipe = if class ~= nil then C.Recipes[class] else nil
	end
	if recipe == nil then
		return nil
	end
	local grillClass: string? = T.GrillClass[item.class]
	if grillClass ~= nil then
		attrs[A.Class] = grillClass
		if item.meat ~= nil then
			attrs[A.MeatClass] = item.meat
		end
	end
	return { recipe = recipe, attrs = attrs }
end

return table.freeze(MenuCardModel)
