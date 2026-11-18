--!strict
-- A seated NPC diner's bites and sips: the animation a pick plays, and the one call to the food side that makes the
-- dish or glass go down with it (FoodBus.npcBite, the same stages as a player's). Pure: the bus, the names and the
-- values are passed in.
--
--   LifeBites.pick(bus, anim, m, seat, cfg) -> string?  -- the animation to play for the activity pick anim:
--       an Eat is NoFood while the table holds no food (bus.hasFood with the party's key false), or while bus.npcBite
--       answers false for a bite; else FirstBite for the guest's first (m.firstBite is then true) and one of FedEat
--       after, with one bus.npcBite(character, seat, FoodBus.BiteKinds.Bite) call; a Drink is itself, with one
--       bus.npcBite(character, seat, FoodBus.BiteKinds.Sip) call; any other anim comes back unchanged. A bus without npcBite (nil), or no seat (a VehicleSeat or none),
--       leaves the pick as it would be without it.
--   m = { npc = { model }, firstBite }; cfg = { Eat, Drink (the activity names), NoFood, FirstBite, FedEat (a list),
--       fed (whether the party's table holds food, nil when the bus cannot tell), rng }
-- Kit values: Kit.Npc (NoFoodAnim, FirstBite, FedEat), passed in as cfg.
-- Mirror of studio/npc/LifeBites.luau in the project folder.

local FoodBus = require("./FoodBus")

local LifeBites = {}

export type Bus = {
	npcBite: ((character: Model, seat: Seat, kind: FoodBus.BiteKind) -> boolean)?,
}

export type Cfg = {
	Eat: string,
	Drink: string,
	NoFood: string,
	FirstBite: string,
	FedEat: { string },
	fed: boolean,
	rng: { NextInteger: (any, number, number) -> number },
}

function LifeBites.pick(bus: Bus, anim: string?, m: any, seat: Seat?, cfg: Cfg): string?
	local bite = if seat then bus.npcBite else nil
	if anim == cfg.Eat then
		if not cfg.fed or (bite and not bite(m.npc.model, seat :: Seat, FoodBus.BiteKinds.Bite)) then
			return cfg.NoFood
		elseif not m.firstBite then
			m.firstBite = true
			return cfg.FirstBite
		end
		return cfg.FedEat[cfg.rng:NextInteger(1, #cfg.FedEat)]
	elseif anim == cfg.Drink and bite then
		bite(m.npc.model, seat :: Seat, FoodBus.BiteKinds.Sip)
	end
	return anim
end

return LifeBites
