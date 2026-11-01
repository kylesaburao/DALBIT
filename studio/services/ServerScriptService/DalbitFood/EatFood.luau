--!strict
-- Eating from dishes (part of Eat; phase 6b1, brief 31 B0): pure Luau on EatHold's act context, no Roblox API. A bite
-- of the held food: a taken piece goes in its Piece bites; a dish empties a level every Bites[kind] bites, counted per
-- dish at its level (a refilled dish counts from full again), and at empty the chopsticks go.
--
--   EatFood.acts(ctx, world) -> FoodActs   { bite(char) -> ok, why? }; world is the FoodWorld (Eat.core's world)
-- Types: FoodWorld, FoodActs.
-- Values: cfg (Kit.Food.Eat) Piece and Bites, and Levels (Kit.Food.Models.Levels).
local EatHold = (require(if script then script.Parent.EatHold else "./EatHold") :: any) :: typeof(require("./EatHold"))
local EatNames = (require(if script then script.Parent.EatNames else "./EatNames") :: any) :: typeof(require(
	"./EatNames"
))

local ACT = EatNames.ACT

-- EatHold's types, by these names (a module's exported types reach only a plain require, which the place's sibling
-- require is not)
type Diner = any -- EatHold.Diner
type Entry = any -- EatHold.Entry
type Ctx = typeof(EatHold.new(nil :: any, nil :: any, nil :: any))

-- the world functions eating reads, beside EatHold's
export type FoodWorld = {
	now: () -> number,
	kindOf: (entry: Entry) -> string?,
	level: (entry: Entry) -> string?,
	setLevel: (entry: Entry, level: string) -> (),
	setSipAt: (char: Diner, t: number) -> (),
	consume: (entry: Entry) -> (),
}
export type FoodActs = {
	bite: (char: Diner) -> (boolean, string?),
}

-- the bites taken of a dish (by any diner) at the level it shows
type DishBites = { level: string, n: number }

local EatFood = {}

function EatFood.acts(ctx: Ctx, world: FoodWorld): FoodActs
	local cfg, Interact, held = ctx.cfg, ctx.Interact, ctx.held
	local dishBites: { [Entry]: DishBites } = setmetatable({}, { __mode = "k" }) :: any

	local function bite(char: Diner): (boolean, string?)
		local ok, why = ctx.allowed(char, ACT.bite, nil)
		if not ok then
			return false, why
		end
		local rec = held[char]
		local source = rec.source
		ctx.gesture(char, ACT.bite)
		world.setSipAt(char, world.now())
		ctx.emit(char, ACT.bite, rec.item)
		local kind = if source ~= nil and source.Parent ~= nil then world.kindOf(source) else nil
		if kind == cfg.Piece then
			rec.bites += 1
			if rec.bites >= cfg.Bites[cfg.Piece] then
				world.consume(source)
				ctx.finish(char)
			end
			return true, nil
		end
		local perStep = if kind ~= nil then cfg.Bites[kind] else nil
		local levels = cfg.Levels
		local level = if perStep ~= nil then world.level(source) else nil
		local index = if level ~= nil then table.find(levels, level) else nil
		if perStep == nil or level == nil or index == nil or index == #levels then
			-- the dish is gone or was emptied by another diner: this was the last morsel
			ctx.finish(char)
			return true, nil
		end
		local mine = dishBites[source]
		if mine == nil or mine.level ~= level then
			mine = { level = level, n = 0 }
		end
		mine.n += 1
		local after = Interact.bite(levels, perStep, (index - 1) * perStep + mine.n)
		if after ~= level then
			world.setLevel(source, after)
			mine = { level = after, n = 0 }
		end
		dishBites[source] = mine
		if after == levels[#levels] then
			ctx.finish(char)
		end
		return true, nil
	end

	return { bite = bite }
end

return EatFood
