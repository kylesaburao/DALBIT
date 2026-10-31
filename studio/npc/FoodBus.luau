-- The food loop's shared references (phase 6b1; docs/detail-notes/6b/interfaces.md, "FoodBus"): one ModuleScript the
-- house (DalbitNpcs.Life) and the food runtime (ServerScriptService.DalbitFood.Food) both require, so neither requires
-- the other. Each side fills its own fields at start; a field still nil means that side is not running, and every
-- caller checks for it.
--
-- Life fills:
--   FoodBus.kitchen                 -- its Kitchen (studio/npc/Kitchen.luau), on its service queue; replaced with the queue
--                                   -- on a new Building. Kitchen time is Life's clock, os.clock()
--   FoodBus.order(spec)             -- a player's order: spec { owner (the Player), key (the grill key), seat (the player's
--                                   -- Seat), items ({ [kitchen class] = n }), payload }; Life adds the table's service area
--                                   -- and floor and prints the tickets (Kitchen.order, isPlayer); returns them, or nil
--                                   -- when the seat is at no table the house serves
--   FoodBus.bill(seat)              -- a player's CHECK: a server brings the check to that seat's table (a Bill job at
--                                   -- player priority); false where no server covers it
-- and fires:
--   FoodBus.Delivered               -- (BindableEvent) each tray Kitchen.update delivers: { owner, key, ticket, batch,
--                                   -- isPlayer, items, payload, born, lift, times, complete }; owner is the Player for a
--                                   -- player's tray and nil for a party's (a party record does not cross the event)
-- The food runtime fills (the grills' state and models are its own):
--   FoodBus.keyOf(seat)             -- the grill key a Seat belongs to (Tables.ofSeat), or nil
--   FoodBus.hasFood(key)            -- whether delivered food stands on that grill's table
--   FoodBus.npcGrill(key, rng)      -- an NPC party's grilling step at its table: places a piece now and then from a raw
--                                   -- meat plate, runs Grill.npcStep and applies it (a take goes on a seated diner's
--                                   -- plate); returns the actions taken ({ kind = "place" | "flip" | "take" | "burn" })
--   FoodBus.trayFor(ticketId)       -- a tray Model (with its PrimaryPart) for the service car's rack, unparented
--   FoodBus.help(key)               -- a passing staff's Grill.helpStep at that grill, applied; the action, or nil
--   FoodBus.sendGift(from, key, itemKey, payload) -- a gift's ticket for a table with a seated party (NPC parties
--                                   -- count): true, or false and a reason
-- Gifts (6c's, builder5): FoodBus.setGiftRule(fn) sets the rule fn(fromPlayer, toTableKey, itemKey) -> ok, reason?;
-- FoodBus.gift(fromPlayer, toTableKey, itemKey) is refused ("NoRule") with no rule and when the rule says no, else it
-- sends a normal ticket for that table at player priority with the payload FoodBus.giftPayload gives ({ giftFrom
-- (UserId), giftName (DisplayName), basket { [itemKey] = 1 } }); true, or false and the reason. The food runtime marks
-- the delivered models GiftFrom and GiftName and fires ServerStorage.DalbitFood.GiftDelivered (fromUserId, toTableKey,
-- itemKey, recipients: the Players seated there).
-- Mirror of studio/npc/FoodBus.luau in the project folder.
local FoodBus = {}

FoodBus.giftRule = nil :: ((from: any, key: string, itemKey: string) -> (boolean, string?))?
FoodBus.sendGift = nil :: ((from: any, key: string, itemKey: string, payload: any) -> (boolean, string?))?

function FoodBus.setGiftRule(fn)
	FoodBus.giftRule = fn
end

function FoodBus.giftPayload(from, itemKey: string)
	return { giftFrom = from.UserId, giftName = from.DisplayName, basket = { [itemKey] = 1 } }
end

function FoodBus.gift(from, key: string, itemKey: string): (boolean, string?)
	local rule = FoodBus.giftRule
	if not rule then
		return false, "NoRule"
	end
	local ok, why = rule(from, key, itemKey)
	if not ok then
		return false, why or "Refused"
	end
	if not FoodBus.sendGift then
		return false, "NotRunning"
	end
	return FoodBus.sendGift(from, key, itemKey, FoodBus.giftPayload(from, itemKey))
end

FoodBus.kitchen = nil :: any
FoodBus.order = nil :: ((spec: any) -> { any }?)?
FoodBus.keyOf = nil :: ((seat: any) -> string?)?
FoodBus.hasFood = nil :: ((key: string) -> boolean)?
FoodBus.npcGrill = nil :: ((key: string, rng: any) -> { any })?
FoodBus.help = nil :: ((key: string) -> any?)?

-- a BindableEvent where the game has one; offline (the tests) a stand-in with Fire and Event:Connect
if Instance then
	local e = Instance.new("BindableEvent")
	e.Name = "Delivered"
	FoodBus.Delivered = e
else
	local handlers = {}
	FoodBus.Delivered = {
		Fire = function(_, ...)
			for _, h in handlers do
				h(...)
			end
		end,
		Event = { Connect = function(_, h)
			table.insert(handlers, h)
		end },
	}
end

return FoodBus
