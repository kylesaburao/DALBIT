--!strict
-- The utensil a held food rides on, as parts (part of Eat; brief 37 answer 145): pure Luau, no Roblox API, so the
-- offline tests (tests/held_utensil.luau) drive the choice. The model follows the Utensil (Hand.UTENSIL): the
-- chopsticks (no Kit.Food.Hand.Tools row: Kit.Food.Eat.Chopsticks) and the tongs are a pair of sticks Gap apart, each
-- part named for its utensil (EatNames.PART Chopstick, Tong); the spoon is one handle (PART.SpoonHandle) with the
-- table spoon's bowl (Kit.Food.Setting.Pieces.Spoon BowlR and BowlT; PART.SpoonBowl) at its tip, where the food sits.
-- Any other utensil, or none, is the chopsticks. EatHeldModel builds the parts.
--
--   HeldUtensil.shape(utensil, sizes) -> Shape
-- Types: Pair, Bowl, Names, Sizes, Stick, Shape.
-- ModuleScript at ServerScriptService.DalbitFood.HeldUtensil. Mirror of
-- studio/services/ServerScriptService/DalbitFood/HeldUtensil.luau.
local EatNames = require("./EatNames")

local PART = EatNames.PART

-- a pair's sizes (Kit.Food.Eat.Chopsticks, a Kit.Food.Hand.Tools row): each stick L long and W thick, Gap apart
export type Pair = { L: number, W: number, Gap: number, Finish: { any } }
-- the table spoon's bowl (Kit.Food.Setting.Pieces.Spoon): its radius and thickness
export type Bowl = { BowlR: number, BowlT: number }
-- the utensils with a look of their own (Hand.UTENSIL's values)
export type Names = { Spoon: string, Tongs: string }
export type Sizes = {
	chopsticks: Pair, -- Kit.Food.Eat.Chopsticks
	tools: { [string]: Pair }, -- Kit.Food.Hand.Tools, by utensil
	bowl: Bowl, -- Kit.Food.Setting.Pieces.Spoon
	names: Names?, -- Hand.UTENSIL; nil while the hand isn't wired: every utensil is then a pair
}
-- one stick: its part's name and its offset across the utensil's centre line
export type Stick = { name: string, across: number }
-- the utensil: its sticks run `length` from the foot to the tip, `width` square; a spoon's bowl lies at the tip
export type Shape = {
	length: number,
	width: number,
	finish: { any },
	sticks: { Stick },
	bowl: { name: string, radius: number, thickness: number }?,
}

local HeldUtensil = {}

function HeldUtensil.shape(utensil: string?, sizes: Sizes): Shape
	local row = if utensil ~= nil then sizes.tools[utensil] else nil
	local pair = if row ~= nil then row else sizes.chopsticks
	local names = sizes.names
	local shape: Shape = { length = pair.L, width = pair.W, finish = pair.Finish, sticks = {}, bowl = nil }
	if row ~= nil and names ~= nil and utensil == names.Spoon then
		shape.sticks = { { name = PART.SpoonHandle, across = 0 } }
		shape.bowl = { name = PART.SpoonBowl, radius = sizes.bowl.BowlR, thickness = sizes.bowl.BowlT }
		return shape
	end
	local name = if row ~= nil and names ~= nil and utensil == names.Tongs then PART.Tong else PART.Chopstick
	shape.sticks = { { name = name, across = -pair.Gap / 2 }, { name = name, across = pair.Gap / 2 } }
	return shape
end

return table.freeze(HeldUtensil)
