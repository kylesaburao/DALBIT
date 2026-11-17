--!strict
-- STUB (brief 74 S2): wrap naming and matching, pure Luau with no Roblox API. Errors "not yet" until S2 builds it.
--
--   WrapRules.ingredientOf(src, cfg) -> Ingredient?   the token a wrapped item gives: a Piece's by its MenuData item key
--       (cfg.Items), a grilled side's by its grill class (cfg.Sides), a banchan morsel's by its Kit.Finish.Banchan index
--       (cfg.Banchan); nil for anything else
--   WrapRules.sauceAt(along, dish) -> Sauce?   the dipping dish's well under a landing: along is the signed studs from the
--       dish's centre along its wells' axis (negative toward the Gireum well, positive toward Ssamjang); nil outside both
--       wells. dish is Kit.Food.Setting.Pieces.Dish
--   WrapRules.encode(contents) -> string, WrapRules.decode(text) -> Contents   a wrap's contents as an attribute value
--   WrapRules.name(contents, sauce, classics, words, subtitles) -> WrapName   a classic's name when it matches, else
--       the meats' subtitles (subtitles: token to the menu's line) joined by words.And, or with no meat the first extra's
--       words.Titles entry then words.Suffix; line lists the contents then the sauce's words.Sauces name, words.Separator
--       between
--   WrapRules.match(contents, sauce, classics) -> string?   a classic's id: the distinct token set equals meats plus extras
--       (Kimchi in extras takes either kimchi token, GrilledKimchi only the grilled one; decision Q4) and the sauce is its
--       row's (EatDepthNames.NONE: no sauce)
--   WrapRules.book(found, classics) -> { BookRow }   every classic in order with whether it is found
-- Types: Contents, IngredientSrc, IngredientCfg, DishCfg, Classic, Words, WrapName, BookRow.
-- Values: Kit.Food.Wraps (Ingredients, Classics, Words); sauce is the latest dip's (decision Q5).
-- ModuleScript at ReplicatedStorage.DalbitFood.WrapRules. Mirror of studio/services/ReplicatedStorage/DalbitFood/WrapRules.luau.
local EatDepthNames = require("./EatDepthNames")

export type Ingredient = EatDepthNames.Ingredient
export type Sauce = EatDepthNames.Sauce
export type Contents = { Ingredient }
-- a wrapped item: its Hand.ITEM kind, MenuData item key, grill class and Kit.Finish.Banchan index
export type IngredientSrc = { kind: string, item: string?, class: string?, food: number? }
export type IngredientCfg = {
	Items: { [string]: Ingredient },
	Sides: { [string]: Ingredient },
	Banchan: { Ingredient },
}
export type DishCfg = { R: number, Bridge: number, OilR: number, MoundR: { number } }
export type Classic = { id: string, name: string, meats: { Ingredient }, sauce: string, extras: { Ingredient } }
export type Words = {
	And: string,
	Suffix: string,
	Separator: string,
	Titles: { [string]: string },
	Sauces: { [string]: string },
}
export type WrapName = { title: string, line: string, classic: string? }
export type BookRow = { id: string, name: string, found: boolean }

local WrapRules = {}

function WrapRules.ingredientOf(_src: IngredientSrc, _cfg: IngredientCfg): Ingredient?
	error("WrapRules.ingredientOf: not yet")
end

function WrapRules.sauceAt(_along: number, _dish: DishCfg): Sauce?
	error("WrapRules.sauceAt: not yet")
end

function WrapRules.encode(_contents: Contents): string
	error("WrapRules.encode: not yet")
end

function WrapRules.decode(_text: string): Contents
	error("WrapRules.decode: not yet")
end

function WrapRules.name(
	_contents: Contents,
	_sauce: Sauce?,
	_classics: { Classic },
	_words: Words,
	_subtitles: { [string]: string }
): WrapName
	error("WrapRules.name: not yet")
end

function WrapRules.match(_contents: Contents, _sauce: Sauce?, _classics: { Classic }): string?
	error("WrapRules.match: not yet")
end

function WrapRules.book(_found: { [string]: boolean }, _classics: { Classic }): { BookRow }
	error("WrapRules.book: not yet")
end

return WrapRules
