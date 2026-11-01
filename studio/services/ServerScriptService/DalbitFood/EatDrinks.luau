-- Drinking, pouring and the toast hookup (part of Eat; phase 6b1, decisions 9, 22, e; brief 31 B0): pure Luau on
-- EatHold's act context, no Roblox API. A sip of the held glass; a pour from the held bottle, or (an NPC with a free
-- hand) from a bottle on its table; and the group toast, handed to the Toast runner.
--
--   EatDrinks.install(api, ctx, toast)   adds api.sip(char), api.pour(char, glass, bottle?) and api.toast(char), each
--       -> ok, why?; toast is a Toast runner ({ start(origin, members, opts), busy(model) }, Toast.luau)
-- Values: cfg (Kit.Food.Eat) Sips (Interact.sipsFor), PourShots and Reach.
local EatHold = require(if script then script.Parent.EatHold else "./EatHold")

local EatDrinks = {}

function EatDrinks.install(api, ctx, toast)
	local world, cfg, Interact, held = ctx.world, ctx.cfg, ctx.Interact, ctx.held

	function api.sip(char): (boolean, string?)
		local ok, why = ctx.allowed(char, "sip", nil)
		if not ok then
			return false, why
		end
		local rec = held[char]
		world.setFill(rec.model, Interact.sip(world.fill(rec.model), Interact.sipsFor(rec.recipe, cfg)))
		ctx.gesture(char, "sip")
		world.setSipAt(char, world.now())
		ctx.emit(char, "sip", rec.item)
		return true
	end

	function api.pour(char, glass, bottle): (boolean, string?)
		local rec = held[char]
		local from = rec and rec.kind == "Bottle" and rec.model
		local f
		if from then
			local ok, why = ctx.allowed(char, "pour", glass)
			if not ok then
				return false, why
			end
		else
			-- an NPC with a free hand pours from a bottle on its table without picking it up
			if world.isPlayer(char) then
				return false, "noBottle"
			end
			local key = world.seatKey(char) or world.tableOf(glass)
			from = bottle or (key and world.bottleFor(key, char))
			local fact = ctx.facts(char, glass)
			fact.held, fact.fill = "Bottle", from and world.fill(from) or 0
			local ok, why = Interact.check("pour", fact, cfg)
			if not ok then
				return false, why
			end
			if not ctx.limiter.allow(char, "pour", world.now()) then
				return false, "rate"
			end
		end
		f = Interact.pour(world.fill(from), cfg.PourShots)
		if f == nil then
			return false, "emptyBottle"
		end
		world.setFill(from, f)
		world.setFill(glass, 1)
		ctx.gesture(char, "pour")
		ctx.emit(char, "pour", world.item(glass))
		return true
	end

	function api.toast(char): (boolean, string?)
		if toast.busy(char) then
			return false, "busy"
		end
		local ok, why = ctx.allowed(char, "toast", nil)
		if not ok then
			return false, why
		end
		local key = world.seatKey(char)
		local diners, seen = {}, {}
		local function add(c, mayPick: boolean)
			if seen[c] then
				return
			end
			seen[c] = true
			local rec = held[c]
			local d = { model = c, held = rec and rec.kind, npc = not world.isPlayer(c) }
			if mayPick and d.npc and d.held == nil and key then
				d.glass = world.glassFor(key, c)
			end
			table.insert(diners, d)
		end
		add(char, false)
		if key then
			for _, seat in world.seats(key) do
				local c = world.occupant(seat)
				if c then
					add(c, true)
				end
			end
		else
			for _, c in world.near(char, cfg.Reach) do
				add(c, false)
			end
		end
		local members, toPick = Interact.toastMembers(diners)
		for _, d in toPick do
			if not EatHold.pick(ctx, d.model, d.glass, true) then
				table.remove(members, table.find(members, d.model) :: number)
			end
		end
		for i = #members, 1, -1 do
			if members[i] ~= char and toast.busy(members[i]) then
				table.remove(members, i)
			end
		end
		toast.start(char, members, { key = key })
		ctx.emit(char, "toast", held[char] and held[char].item)
		return true
	end
end

return EatDrinks
