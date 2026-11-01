--!strict
-- The food and drink tools' rules (brief 37): which held kinds become tools, the carry limit, what a tool leaves after
-- its last bite or sip, the sips a glass gives, which tools a dance or emote stows, one thing in hand at a time and
-- whether a Tool is gear. Pure Luau with no Roblox API: limits and sips are passed in (Kit.Food.Tools, Kit.Food.Eat), so
-- the server, the hotbar client and the offline tests share one set of rules. Kinds are ToolNames' (Hand.ITEM values).
--
--   ToolRules.AFTER                   what a tool leaves after its last bite or sip: Vanish, Empty
--   ToolRules.PICKED                  what was just taken into the hand: Bottle, Tool
--   ToolRules.ONE                     what keeps one thing in hand: Keep, PutToolAway, ReturnBottle
--   ToolRules.isTool(kind) -> boolean            a picked kind becomes a Tool (answer 1: not a raw strip, a leaf, a stem,
--       a bottle, a dish or a photocard)
--   ToolRules.mayTake(count, max) -> ok, reason?  one more food or drink tool fits beside `count` carried (answers 4, 60;
--       reason ToolNames.REASON.HandsFull at max)
--   ToolRules.afterLast(kind) -> After?          a glass or cup stays as an empty tool (answer 23); food vanishes, a rice
--       bowl with it (answer 64); nil for a kind that is no tool
--   ToolRules.sipsFor(recipe, sips) -> number    the sips a full glass of that recipe gives (Interact.sipsFor; answer 74)
--   ToolRules.sipsLeft(fill, sips) -> number      the whole sips a glass at that fill (0..1) has left of `sips` from full:
--       a sip steps the fill down by 1/sips (Interact.sip), so a drink tool's ring counts them (answers 35, 53)
--   ToolRules.stows(kind, stowFood) -> boolean   a food tool goes back to the hotbar while StowFood is set; drinks stay
--       out (answers 22, 87)
--   ToolRules.oneThing(holdingBottle, toolOut, picked) -> One   answer 61: picking a bottle puts the tool away, equipping
--       a tool sets the held bottle back on the table
--   ToolRules.isDrink(kind) -> boolean          a kind's name is a drink's (Hand.isDrink on Hand.itemKind)
--   ToolRules.utensilFor(kind) -> string        the utensil a kind's name rides on (Hand.utensilFor), the chopsticks for a
--       name that is no Hand.ITEM kind
--   ToolRules.laysAs(kind) -> string             the Hand.ITEM kind a carried item's entry is made as, the hand's lay's
--       rows (EatHandWorld.LAID): a spoonful as a morsel of its food (no spot takes a spoonful), any other as itself
--   ToolRules.isGear(gear) -> boolean            a Tool whose Kit.Food.Tools.GearAttribute is set is gear: it never
--       counts toward the limit and has no bites (answer 16)
-- Types: After, Picked, One, Sips.
-- Values: Kit.Food.Tools.Max (max), Kit.Food.Eat.Sips (sips).
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/ToolRules.luau.

local Hand = require("./Hand")
local Interact = require("./Interact")
local ToolNames = require("./ToolNames")

local ToolRules = {}

export type After = "Vanish" | "Empty"
export type Picked = "Bottle" | "Tool"
export type One = "Keep" | "PutToolAway" | "ReturnBottle"
-- Kit.Food.Eat.Sips: sips by glass recipe, and Default for any other
export type Sips = { [string]: number }

ToolRules.AFTER = table.freeze({
	Vanish = "Vanish" :: After,
	Empty = "Empty" :: After,
})

ToolRules.PICKED = table.freeze({
	Bottle = "Bottle" :: Picked,
	Tool = "Tool" :: Picked,
})

ToolRules.ONE = table.freeze({
	Keep = "Keep" :: One,
	PutToolAway = "PutToolAway" :: One,
	ReturnBottle = "ReturnBottle" :: One,
})

local K = ToolNames.KIND

-- the tool kinds that are vessels: emptied, they stay as an empty tool
local VESSELS: { [string]: boolean } = {}
VESSELS[K.Glass] = true
VESSELS[K.Cup] = true
table.freeze(VESSELS)

function ToolRules.isTool(kind: string): boolean
	return ToolNames.KINDS[kind] == true
end

function ToolRules.mayTake(count: number, max: number): (boolean, Hand.Reason?)
	if count >= max then
		return false, ToolNames.REASON.HandsFull
	end
	return true, nil
end

function ToolRules.afterLast(kind: string): After?
	if not ToolRules.isTool(kind) then
		return nil
	elseif VESSELS[kind] == true then
		return ToolRules.AFTER.Empty
	end
	return ToolRules.AFTER.Vanish
end

function ToolRules.sipsFor(recipe: string?, sips: Sips): number
	return Interact.sipsFor(recipe, { Sips = sips })
end

function ToolRules.sipsLeft(fill: number, sips: number): number
	return math.clamp(math.round(fill * sips), 0, sips)
end

function ToolRules.stows(kind: string, stowFood: boolean): boolean
	if not stowFood or not ToolRules.isTool(kind) then
		return false
	end
	local handKind: Hand.ItemKind? = Hand.itemKind(kind)
	if handKind == nil then
		return false
	end
	return not Hand.isDrink(handKind)
end

function ToolRules.oneThing(holdingBottle: boolean, toolOut: boolean, picked: Picked): One
	if picked == ToolRules.PICKED.Bottle and toolOut then
		return ToolRules.ONE.PutToolAway
	elseif picked == ToolRules.PICKED.Tool and holdingBottle then
		return ToolRules.ONE.ReturnBottle
	end
	return ToolRules.ONE.Keep
end

function ToolRules.isDrink(kind: string): boolean
	local handKind: Hand.ItemKind? = Hand.itemKind(kind)
	return handKind ~= nil and Hand.isDrink(handKind)
end

function ToolRules.utensilFor(kind: string): string
	local handKind: Hand.ItemKind? = Hand.itemKind(kind)
	return if handKind ~= nil then Hand.utensilFor(handKind) else Hand.UTENSIL.Chopsticks
end

function ToolRules.laysAs(kind: string): string
	return if kind == ToolNames.KIND.Spoonful then ToolNames.KIND.Morsel else kind
end

function ToolRules.isGear(gear: string?): boolean
	return gear ~= nil and gear ~= ""
end

return table.freeze(ToolRules)
