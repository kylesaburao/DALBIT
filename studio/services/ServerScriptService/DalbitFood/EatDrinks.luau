--!strict
-- Drinking, pouring and the toast hookup (part of Eat; phase 6b1, decisions 9, 22, e; brief 31 B0): pure Luau on
-- EatHold's act context, no Roblox API. A sip of the held glass; a pour from the held bottle, or (an NPC with a free
-- hand) from a bottle on its table; and the group toast, handed to the Toast runner, NPC diners with a free hand
-- picking their glass up (EatHold.pick, forced).
--
--   EatDrinks.acts(ctx, world, toast) -> DrinkActs   { sip(char), pour(char, glass, bottle?), toast(char) }, each
--       -> ok, why?; world is the DrinkWorld (Eat.core's world); toast is a ToastRunner (Toast.luau)
-- Types: DrinkWorld, ToastRunner, DrinkActs.
-- Values: cfg (Kit.Food.Eat) Sips (Interact.sipsFor), PourShots and Reach.
local EatHold = (require(if script then script.Parent.EatHold else "./EatHold") :: any) :: typeof(require("./EatHold"))
local EatNames = (require(if script then script.Parent.EatNames else "./EatNames") :: any) :: typeof(require(
	"./EatNames"
))

local ACT, HELD, WHY = EatNames.ACT, EatNames.HELD, EatNames.WHY

-- EatHold's types, by these names (a module's exported types reach only a plain require, which the place's sibling
-- require is not)
type Diner = any -- EatHold.Diner
type Entry = any -- EatHold.Entry
type Ctx = typeof(EatHold.new(nil :: any, nil :: any, nil :: any))

-- the world functions drinking, pouring and the toast read, beside EatHold's
export type DrinkWorld = {
	now: () -> number,
	isPlayer: (char: Diner) -> boolean,
	seatKey: (char: Diner) -> string?,
	tableOf: (entry: Entry) -> string?,
	fill: (entry: Entry) -> number,
	setFill: (entry: Entry, f: number) -> (),
	item: (entry: Entry) -> string?,
	setSipAt: (char: Diner, t: number) -> (),
	seats: (key: string) -> { any },
	occupant: (seat: any) -> Diner?,
	glassFor: (key: string, char: Diner) -> Entry?,
	bottleFor: (key: string, char: Diner) -> Entry?,
	near: (char: Diner, radius: number) -> { Diner },
}
-- Toast.luau's runner (Toast.new, Toast.bind)
export type ToastRunner = {
	start: (origin: Diner, members: { Diner }, opts: { key: string? }) -> any,
	busy: (model: Diner) -> boolean,
}
export type DrinkActs = {
	sip: (char: Diner) -> (boolean, string?),
	pour: (char: Diner, glass: Entry, bottle: Entry?) -> (boolean, string?),
	toast: (char: Diner) -> (boolean, string?),
}

-- a diner the toast considers (Interact.toastMembers)
type ToastDiner = { model: Diner, held: string?, npc: boolean, glass: Entry? }

local EatDrinks = {}

function EatDrinks.acts(ctx: Ctx, world: DrinkWorld, toast: ToastRunner): DrinkActs
	local cfg, Interact, held = ctx.cfg, ctx.Interact, ctx.held

	local function sip(char: Diner): (boolean, string?)
		local ok, why = ctx.allowed(char, ACT.sip, nil)
		if not ok then
			return false, why
		end
		local rec = held[char]
		world.setFill(rec.model, Interact.sip(world.fill(rec.model), Interact.sipsFor(rec.recipe, cfg)))
		ctx.gesture(char, ACT.sip)
		world.setSipAt(char, world.now())
		ctx.emit(char, ACT.sip, rec.item)
		return true, nil
	end

	local function pour(char: Diner, glass: Entry, bottle: Entry?): (boolean, string?)
		local rec = held[char]
		local from: Entry? = if rec ~= nil and rec.kind == HELD.Bottle then rec.model else nil
		if from ~= nil then
			local ok, why = ctx.allowed(char, ACT.pour, glass)
			if not ok then
				return false, why
			end
		else
			-- an NPC with a free hand pours from a bottle on its table without picking it up
			if world.isPlayer(char) then
				return false, WHY.noBottle
			end
			local key = world.seatKey(char) or world.tableOf(glass)
			if bottle ~= nil then
				from = bottle
			elseif key ~= nil then
				from = world.bottleFor(key, char)
			end
			local fact = ctx.facts(char, glass)
			fact.held, fact.fill = HELD.Bottle, if from ~= nil then world.fill(from) else 0
			local ok, why = Interact.check(ACT.pour, fact, cfg)
			if not ok then
				return false, why
			end
			if not ctx.limiter.allow(char, ACT.pour, world.now()) then
				return false, WHY.rate
			end
		end
		local f = Interact.pour(world.fill(from), cfg.PourShots)
		if f == nil then
			return false, WHY.emptyBottle
		end
		world.setFill(from, f)
		world.setFill(glass, 1)
		ctx.gesture(char, ACT.pour)
		ctx.emit(char, ACT.pour, world.item(glass))
		return true, nil
	end

	local function startToast(char: Diner): (boolean, string?)
		if toast.busy(char) then
			return false, WHY.busy
		end
		local ok, why = ctx.allowed(char, ACT.toast, nil)
		if not ok then
			return false, why
		end
		local key = world.seatKey(char)
		local diners: { ToastDiner } = {}
		local seen: { [Diner]: boolean } = {}
		local function add(c: Diner, mayPick: boolean)
			if seen[c] == true then
				return
			end
			seen[c] = true
			local rec = held[c]
			local d: ToastDiner =
				{ model = c, held = if rec ~= nil then rec.kind else nil, npc = not world.isPlayer(c) }
			if mayPick and d.npc and d.held == nil and key ~= nil then
				d.glass = world.glassFor(key, c)
			end
			table.insert(diners, d)
		end
		add(char, false)
		if key ~= nil then
			for _, seat in world.seats(key) do
				local c = world.occupant(seat)
				if c ~= nil then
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
		local rec = held[char]
		ctx.emit(char, ACT.toast, if rec ~= nil then rec.item else nil)
		return true, nil
	end

	return { sip = sip, pour = pour, toast = startToast }
end

return EatDrinks
