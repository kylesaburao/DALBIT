--!strict
-- Wrap naming and matching (brief 74 items 5 to 8), pure Luau with no Roblox API.
--
--   WrapRules.ingredientOf(src, cfg) -> Ingredient?   the token a wrapped item gives: a Piece's by its MenuData item key
--       (cfg.Items), a grilled side's by its grill class (cfg.Sides), a banchan morsel's by its Kit.Finish.Banchan index
--       (cfg.Banchan); nil for anything else
--   WrapRules.sauceAt(along, dish) -> Sauce?   the dipping dish's well under a landing: along is the signed studs from the
--       dish's centre along its wells' axis (negative toward the Gireum well, positive toward Ssamjang); nil outside both
--       wells. dish is Kit.Food.Setting.Pieces.Dish
--   WrapRules.encode(contents) -> string, WrapRules.decode(text) -> Contents   a wrap's contents as an attribute value
--   WrapRules.wrapAttrs(items, cfg) -> (attrs, skipped)   a wrap folded of items (in the fold's order): the attributes
--       its carried entry gets, by EatDepthNames.ATTR name: WrapOf (encode of each item's ingredientOf token), Sauce (the
--       last item in order dipped in one, nil when none was) and WrapPerfect (true when any item is a PERFECT piece, else
--       nil); skipped counts the items with no token (left out of WrapOf, for the caller's warning)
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
local Hand = require("./Hand")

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
-- one item folded into a wrap: what it is, the sauce it was dipped in (nil: none) and whether it is a PERFECT piece
export type WrapItem = { src: IngredientSrc, sauce: Sauce?, perfect: boolean }

local SEPARATOR = ","

local WrapRules = {}

function WrapRules.ingredientOf(src: IngredientSrc, cfg: IngredientCfg): Ingredient?
	if src.kind == Hand.ITEM.Piece then
		return if src.item then cfg.Items[src.item] else nil
	elseif src.kind == Hand.ITEM.Side then
		local side: Ingredient? = if src.class ~= nil then cfg.Sides[src.class] else nil
		-- An uncooked banchan portion carries its index and its potential grill class.
		-- A frozen grill side supplies just the class.
		local kimchi = side == EatDepthNames.INGREDIENT.GrilledKimchi
		if kimchi and src.food ~= nil and cfg.Banchan[src.food] == EatDepthNames.INGREDIENT.Kimchi then
			return cfg.Banchan[src.food]
		end
		return side
	elseif src.kind == Hand.ITEM.Morsel then
		return if src.food then cfg.Banchan[src.food] else nil
	end
	return nil
end

function WrapRules.sauceAt(along: number, dish: DishCfg): Sauce?
	local off = (dish.R + dish.Bridge) / 2 -- a well's centre from the dish's (SettingModels)
	if math.abs(math.abs(along) - off) > dish.R then
		return nil
	end
	if along < 0 then
		return EatDepthNames.SAUCE.Gireum
	elseif along > 0 then
		return EatDepthNames.SAUCE.Ssamjang
	end
	return nil
end

function WrapRules.encode(contents: Contents): string
	return table.concat(contents, SEPARATOR)
end

function WrapRules.decode(text: string): Contents
	local out: Contents = {}
	if text == "" then
		return out
	end
	for token in string.gmatch(text, "[^" .. SEPARATOR .. "]+") do
		table.insert(out, token :: Ingredient)
	end
	return out
end

function WrapRules.wrapAttrs(items: { WrapItem }, cfg: IngredientCfg): ({ [string]: any }, number)
	local tokens: Contents = {}
	local skipped = 0
	local sauce: Sauce? = nil
	local perfect = false
	for _, it in items do
		local token = WrapRules.ingredientOf(it.src, cfg)
		if token ~= nil then
			table.insert(tokens, token)
		else
			skipped += 1
		end
		if it.sauce ~= nil then
			sauce = it.sauce
		end
		perfect = perfect or it.perfect
	end
	local ATTR = EatDepthNames.ATTR
	return {
		[ATTR.WrapOf] = WrapRules.encode(tokens),
		[ATTR.Sauce] = sauce,
		[ATTR.WrapPerfect] = if perfect then true else nil,
	},
		skipped
end

-- does a classic's slot take this token (Kimchi takes either kimchi, decision Q4)
local function slotTakes(slot: string, token: string): boolean
	return slot == token
		or (slot == EatDepthNames.INGREDIENT.Kimchi and token == EatDepthNames.INGREDIENT.GrilledKimchi)
end

local function matches(contents: Contents, sauce: Sauce?, c: Classic): boolean
	local want = if sauce then sauce else EatDepthNames.NONE
	if want ~= c.sauce then
		return false
	end
	local slots: { Ingredient } = {}
	for _, t in c.meats do
		table.insert(slots, t)
	end
	for _, t in c.extras do
		table.insert(slots, t)
	end
	if #contents == 0 then
		return false
	end
	for _, token in contents do
		local ok = false
		for _, slot in slots do
			if slotTakes(slot, token) then
				ok = true
				break
			end
		end
		if not ok then
			return false
		end
	end
	for _, slot in slots do
		local ok = false
		for _, token in contents do
			if slotTakes(slot, token) then
				ok = true
				break
			end
		end
		if not ok then
			return false
		end
	end
	return true
end

function WrapRules.match(contents: Contents, sauce: Sauce?, classics: { Classic }): string?
	for _, c in classics do
		if matches(contents, sauce, c) then
			return c.id
		end
	end
	return nil
end

function WrapRules.name(
	contents: Contents,
	sauce: Sauce?,
	classics: { Classic },
	words: Words,
	subtitles: { [string]: string }
): WrapName
	local distinct: { Ingredient } = {}
	local seen: { [string]: boolean } = {}
	for _, t in contents do
		if not seen[t] then
			seen[t] = true
			table.insert(distinct, t)
		end
	end
	local labels: { string } = {}
	local meats: { string } = {}
	local firstExtra: string? = nil
	for _, t in distinct do
		if subtitles[t] then
			table.insert(meats, subtitles[t])
			table.insert(labels, subtitles[t])
		else
			firstExtra = firstExtra or t
			table.insert(labels, words.Titles[t] or t)
		end
	end
	if sauce then
		table.insert(labels, words.Sauces[sauce] or sauce)
	end
	local line = table.concat(labels, words.Separator)
	local id = WrapRules.match(contents, sauce, classics)
	if id then
		for _, c in classics do
			if c.id == id then
				return { title = c.name, line = line, classic = id }
			end
		end
	end
	local title = ""
	if #meats > 0 then
		title = table.concat(meats, words.And)
	elseif firstExtra then
		title = (words.Titles[firstExtra] or firstExtra) .. words.Suffix
	end
	return { title = title, line = line, classic = nil }
end

function WrapRules.book(found: { [string]: boolean }, classics: { Classic }): { BookRow }
	local rows: { BookRow } = {}
	for _, c in classics do
		table.insert(rows, { id = c.id, name = c.name, found = found[c.id] == true })
	end
	return rows
end

return WrapRules
