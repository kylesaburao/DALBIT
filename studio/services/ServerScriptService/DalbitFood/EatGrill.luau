--!strict
-- The live grill's hand acts for Eat (part of Eat; phase 6b3-B2): the one slot that hands FoodGrill's hand acts
-- (FoodGrillHand) to EatHand, so Eat reaches the grill without Food.server passing it. Owner: FoodGrill.new writes it
-- once per server (EatGrill.set); EatHand reads it at each grill act (EatGrill.get). Pure, no requires.
--
--   EatGrill.set(hand)        the grill's hand acts (FoodGrillHand.new's), replacing any earlier
--   EatGrill.get() -> hand?   them, or nil before FoodGrill has run (EatHand then refuses a grill act and warns)
-- ModuleScript at ServerScriptService.DalbitFood.EatGrill. Mirror of
-- studio/services/ServerScriptService/DalbitFood/EatGrill.luau.

local EatGrill = {}

local slot: { [string]: any }? = nil

function EatGrill.set(hand: { [string]: any })
	slot = hand
end

function EatGrill.get(): { [string]: any }?
	return slot
end

return table.freeze(EatGrill)
