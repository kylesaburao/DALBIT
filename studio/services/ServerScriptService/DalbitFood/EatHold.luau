-- The held item and the act context (part of Eat; phase 6b1, brief 31 B0): pure Luau on a world of functions, no
-- Roblox API. It owns what each diner holds (the held record: kind, item, recipe, model, source, bites), the per-diner
-- rate limit, the act listeners, and the acts that take or put back a held item: pick, drop and forget.
--
--   EatHold.new(world, cfg, Interact) -> ctx   the shared act context the other act modules (EatFood, EatDrinks) use:
--       ctx.held[char] (the held record), ctx.emit(char, act, item), ctx.facts(char, target) (Interact.check's facts),
--       ctx.allowed(char, act, target, forced?) (the check, then the rate limit), ctx.finish(char) (the item goes back
--       and the character's attributes clear), ctx.gesture(char, act) (an NPC's gesture)
--   EatHold.pick(ctx, char, model, forced?) -> ok, why?   picks up a dish's food (HeldKind Food), a glass or a bottle;
--       forced skips the rate limit (an NPC's pick-up for a toast)
--   EatHold.install(api, ctx)   adds api.pick, api.drop, api.forget, api.heldOf, api.seatInfo and api.onAct
-- Values: cfg is Kit.Food.Eat (Gaps, Piece, Reach) with Levels (Kit.Food.Models.Levels). The world's functions are
-- Eat.core's (Eat.luau); the game's are EatWorld's and EatHeldModel's.
local EatHold = {}

function EatHold.new(world, cfg, Interact)
	local ctx = { world = world, cfg = cfg, Interact = Interact }
	ctx.limiter = Interact.limiter(cfg.Gaps)
	ctx.held = setmetatable({}, { __mode = "k" }) :: any -- [char] = { kind, item, recipe, model, source, bites }
	ctx.listeners = {}

	function ctx.emit(char, act: string, item)
		for _, fn in ctx.listeners do
			world.spawn(fn, char, act, item)
		end
	end

	function ctx.facts(char, target)
		local rec = ctx.held[char]
		return {
			alive = world.alive(char),
			seatKey = world.seatKey(char),
			held = rec and rec.kind,
			fill = rec and rec.model and world.fill(rec.model),
			targetKey = target and world.tableOf(target),
			targetKind = target and world.kindOf(target),
			targetHeld = target and world.holderOf(target) ~= nil,
			distance = target and world.distance(char, target),
			empty = target and world.level(target) == cfg.Levels[#cfg.Levels],
		}
	end

	function ctx.finish(char)
		local rec = ctx.held[char]
		ctx.held[char] = nil
		if rec then
			world.release(char, rec)
		end
		world.setHeld(char, nil, nil)
	end

	-- the act stands: Interact's check, then the rate limit (unless forced, as an NPC's toast pick-up), so only an act
	-- that would stand spends the diner's gap
	function ctx.allowed(char, act: string, target, forced: boolean?): (boolean, string?)
		local ok, why = Interact.check(act, ctx.facts(char, target), cfg)
		if not ok then
			return false, why
		end
		if not forced and not ctx.limiter.allow(char, act, world.now()) then
			return false, "rate"
		end
		return true
	end

	function ctx.gesture(char, act: string)
		if not world.isPlayer(char) then
			world.play(char, act)
		end
	end

	return ctx
end

function EatHold.pick(ctx, char, model, forced: boolean?): (boolean, string?)
	local world, cfg, Interact = ctx.world, ctx.cfg, ctx.Interact
	local ok, why = ctx.allowed(char, "pick", model, forced)
	if not ok then
		return false, why
	end
	local kind = Interact.heldKindOf(world.kindOf(model), cfg.Piece)
	local rec = { kind = kind, item = world.item(model), recipe = world.recipeOf(model), source = model, bites = 0 }
	rec.model = if kind == "Food" then world.holdFood(char, model) else world.hold(char, model)
	if not rec.model then
		return false, "noHand"
	end
	ctx.held[char] = rec
	world.setHeld(char, rec.item, kind)
	ctx.emit(char, "pick", rec.item)
	return true
end

function EatHold.install(api, ctx)
	local world, held = ctx.world, ctx.held

	function api.pick(char, model)
		return EatHold.pick(ctx, char, model, false)
	end

	function api.drop(char): (boolean, string?)
		local ok, why = ctx.allowed(char, "drop", nil)
		if not ok then
			return false, why
		end
		local item = held[char].item
		ctx.finish(char)
		ctx.emit(char, "drop", item)
		return true
	end

	-- the character is going (death, respawn, leaving, an NPC removed): its item goes back, with no rate limit
	function api.forget(char)
		if held[char] then
			ctx.finish(char)
		end
		ctx.limiter.forget(char)
	end

	function api.heldOf(char)
		local rec = held[char]
		return rec and rec.kind, rec and rec.item
	end

	function api.seatInfo(seat)
		return world.seatInfo(seat)
	end

	function api.onAct(fn)
		table.insert(ctx.listeners, fn)
	end
end

return EatHold
