-- Eating from dishes (part of Eat; phase 6b1, brief 31 B0): pure Luau on EatHold's act context, no Roblox API. A bite
-- of the held food: a taken piece goes in its Piece bites; a dish empties a level every Bites[kind] bites, counted per
-- dish at its level (a refilled dish counts from full again), and at empty the chopsticks go.
--
--   EatFood.install(api, ctx)   adds api.bite(char) -> ok, why?
-- Values: cfg (Kit.Food.Eat) Piece and Bites, and Levels (Kit.Food.Models.Levels).
local EatFood = {}

function EatFood.install(api, ctx)
	local world, cfg, Interact, held = ctx.world, ctx.cfg, ctx.Interact, ctx.held
	local dishBites = setmetatable({}, { __mode = "k" }) :: any -- [dish] = { level, n }: bites at its level

	function api.bite(char): (boolean, string?)
		local ok, why = ctx.allowed(char, "bite", nil)
		if not ok then
			return false, why
		end
		local rec = held[char]
		local source = rec.source
		ctx.gesture(char, "bite")
		world.setSipAt(char, world.now())
		ctx.emit(char, "bite", rec.item)
		local kind = source and source.Parent and world.kindOf(source)
		if kind == cfg.Piece then
			rec.bites += 1
			if rec.bites >= cfg.Bites[cfg.Piece] then
				world.consume(source)
				ctx.finish(char)
			end
			return true
		end
		local perStep = kind and cfg.Bites[kind]
		local levels = cfg.Levels
		local level = perStep and world.level(source)
		local index = level and table.find(levels, level)
		if not index or index == #levels then
			-- the dish is gone or was emptied by another diner: this was the last morsel
			ctx.finish(char)
			return true
		end
		local mine = dishBites[source]
		if not mine or mine.level ~= level then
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
		return true
	end
end

return EatFood
