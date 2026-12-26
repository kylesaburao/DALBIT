--!strict
-- The MENU panel's hooks, gifts and delivered trays (part of the food loop, Food.server). A player orders and asks for
-- the check at a selected Open tablet or a table they sit at or hold a place at (a grill's or a tablet place's: Tables.mayOrder, mayCheckAt); the
-- panel and the Order remote take the table's place (a tablet place's own, else its tablet's: FoodTablets.placeOf); an
-- order's basket goes to the kitchen as its classes (FoodRules.classes) through FoodBus.order, with the basket as its
-- payload and the table's place as its `place` (a gift's too); a refill item (MenuData's `refill`) fills the table's
-- banchan dishes again when its tray arrives (FoodLay.lay). CHECK marks the meal checked, shows THANK YOU and 0 WON on
-- the tablet and takes the table's finished dishes away; a server brings it (FoodBus.bill); it also hands the tablets the
-- player, the table and the served record's origin (FoodTablets.checked: the table's bond MOON paid as it stands, its meal summary
-- written). An order the kitchen takes
-- on a checked record reopens it (not checked, not billed), so CHECK works again and brings a second bill. An order
-- goes to the kitchen with the player's seat at that table, else their place's seat when their place is there
-- (Setting.placeOf: a diner standing away within its hold, or in another table's chair), else, for a host desk's lead
-- with no place there yet, the table's first free seat. Each acts on the player's record at that table, their meal or
-- their tab (FoodState.mealAt). A gift goes to FoodBus.gift from a player seated at another table; its delivered items
-- carry GiftFrom and GiftName, and GiftEvent fires with the table's seated players.
-- No silent refusals (bug triage 2026-10-31, bug 1): a request the MENU refuses (MenuServer.hooks.onRefused) and an
-- order that can't reach the kitchen (no kitchen running: FoodNotice.REASON.NoKitchen; no ticket taken, the table at no
-- place the house serves: NotServed) show the player a toast (m.notice, FoodNotice's) besides the server's warning.
--
--   FoodHooks.new(m, world, st, lay, meals, tablets) -> FoodHooks   m: { Kit, Tables, Setting, FoodRules, MenuServer,
--       FoodBus, notice (FoodNotice's) }; world: FoodWorld's; st: FoodState's (its meals); lay: FoodLay's; meals:
--       FoodMeals'; tablets: FoodTablets'
--   install()                   sets MenuServer.hooks: selectAt (FoodMeals), mayOrderAt (Tables.mayOrder, C8), mayCheckAt, onOrder, placeOf,
--       whereOf, openOf, onOpen, onCheck, onGift, onRefused. onOrder returns true only when the kitchen took a ticket
--       (false for NoKitchen and NotServed), which MenuServer answers the panel with, so it puts a refused basket back;
--       only a taken order reopens a checked record and holds the place again (Setting.ordered)
--   sendGift(from, key, itemKey, payload) -> (ok, reason?)   FoodBus.sendGift: a ticket for a table with a seated party,
--       at player priority, each gift its own ticket owner (FoodNames.GIFT); a table holding Kit.Food.Menu.GiftMaxOpen
--       unfinished gifts (FoodMeals.giftsAt) refuses the next (GIFT.TooManyGifts)
--   onDelivered(tray)           FoodBus.Delivered: the tray laid (FoodLay.lay, which marks a gift's entries), GiftEvent for
--       a gift, the meal's tally (FoodMeals.served). A carried tray (tray.carried = true: Life's server set it down
--       through FoodBus.setDown, FoodTray's, which laid it) lays nothing more; its GiftEvent and tally still run
--   poured(char: Model, target: Instance)   a pour's end, from EatDrinks through FoodWire.drinkHooks' poured (target: a glass
--       entry or a diner): forwarded to the listener, nothing while none is set
--   setPouredListener(listener: ((char: Model, target: Instance) -> ())?)   sets or clears the listener poured forwards to;
--       it starts as the tablets' (FoodTablets.poured: the table's bond, FoodBond)
--   eatConnected(eat: any)      Food.server calls it once Eat connects: keeps the Eat API and passes it to the tablets
--       (FoodTablets.eatConnected, with the meals: the bond hears the sips, and the bites get their moments)
--   eatApi() -> any?            the Eat API eatConnected kept, nil before it
-- onOrder also fires world.orderEvent (ServerStorage.DalbitFood.OrderPlaced) with (player, tableKey) for an order taken.
-- Values: Kit.Food.Table, Kit.Food.Menu (GiftMaxOpen).
local FoodNames = require("./FoodNames")
local FoodState = require("./FoodState")
local TableSurfaces = require("./TableSurfaces")
local FoodNotice = require("./FoodNotice")

-- the shared state's types (FoodState's)
type State = FoodState.State

local GIFT = FoodNames.GIFT

-- Players and Seats, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only real
-- problems
type Inst = any

export type PouredListener = (char: Model, target: Instance) -> ()

export type FoodHooks = {
	install: () -> (),
	sendGift: (from: Inst, key: string, itemKey: string, payload: any) -> (boolean, string?),
	onDelivered: (tray: any) -> (),
	poured: (char: Model, target: Instance) -> (),
	setPouredListener: (listener: PouredListener?) -> (),
	eatConnected: (eat: any) -> (),
	eatApi: () -> any?,
}

local FoodHooksModule = {}

function FoodHooksModule.new(m: any, world: any, st: State, lay: any, meals: any, tablets: any): FoodHooks
	local Kit, Tables, Setting, FoodRules, MenuServer, FoodBus =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.MenuServer, m.FoodBus
	local T = Kit.Food.Table
	local seatOf, menuItems = world.seatOf, world.menuItems
	local notice: FoodNotice.Notice = m.notice
	local giftCount = 0 -- gifts sent: each its own ticket owner
	-- every warning of this module goes out here
	local function say(why: string)
		warn("FoodHooks: " .. why)
	end

	-- the table's first seat with nobody on it, or nil
	local function firstFree(key: string): Inst?
		local taken = world.occupiedSeats(key)
		for _, seat in Tables.seatsOf(key) do
			if table.find(taken, seat) == nil then
				return seat
			end
		end
		return nil
	end

	-- the seat an order at `key` goes to: the player's seat there, else (stood, or in another table's chair) their
	-- place's seat when their place is there, else, the host desk holding the table for them with no place there yet
	-- (Setting.assigned: a lead), its first free seat; else the seat they sit on, or nil
	local function seatFor(player: Inst, key: string): Inst?
		local seatKey, seat = seatOf(player)
		if seatKey ~= key then
			local placeKey, placeSeat = Setting.placeOf(player)
			if placeKey == key then
				return placeSeat
			end
			if Setting.assigned(player, key) then
				return firstFree(key)
			end
		end
		return seat
	end

	-- A standing visit belongs to the precise surface selected by MENU or ORDER.
	local function activeDestination(player: Inst, key: string): TableSurfaces.Destination?
		local dest = world.destination(player, key)
		if dest == nil or FoodState.mealAt(st, player, key) == nil then
			return nil
		end
		return if dest.seat ~= nil or FoodState.selected(st, player, dest) then dest else nil
	end

	-- the order to the kitchen: true when it took a ticket, else false (the player is told why)
	local function toKitchen(player: Inst, key: string, items: any, payload: any): boolean
		local tablet = Tables.placeOf(key) ~= nil
		local destination = if tablet then activeDestination(player, key) else nil
		if tablet and destination == nil then
			notice.tell(player, FoodNotice.REASON.NotServed)
			return false
		end
		local seat = if destination ~= nil then destination.seat else seatFor(player, key)
		if not FoodBus.order then
			say("no kitchen running for " .. player.Name .. "'s order")
			notice.tell(player, FoodNotice.REASON.NoKitchen)
			return false
		end
		local tickets = FoodBus.order({
			owner = player,
			key = key,
			seat = seat,
			destination = destination,
			items = items,
			payload = payload,
			place = tablets.placeOf(key),
		})
		if not tickets then
			say(key .. " is at no table the house serves: " .. player.Name .. "'s order is not made")
			notice.tell(player, FoodNotice.REASON.NotServed)
			return false
		end
		return true
	end

	local function install()
		FoodBus.cancelled = function(player: Inst)
			notice.tell(player, FoodNotice.REASON.NotServed)
		end
		local hooks = MenuServer.hooks
		-- who may order at a table (C8): Tables.mayOrder (Assigned: a member; Open: near it); without it, seated there
		if type(Tables.mayOrder) == "function" then
			hooks.mayOrderAt = Tables.mayOrder
		else
			say("Tables has no mayOrder: only a diner seated at a table orders there (a standing table takes none)")
			function hooks.mayOrderAt(player: Inst, key: string): boolean
				return (seatOf(player)) == key
			end
		end
		function hooks.selectAt(player: Inst, key: string): boolean
			return if Tables.placeOf(key) ~= nil then meals.selectAt(player, key) else hooks.mayOrderAt(player, key)
		end
		-- the check: seated there, or their place is there (a CHECK the server takes just after its diner stood still
		-- reaches the meal, item 41)
		function hooks.mayCheckAt(player: Inst, key: string): boolean
			if Tables.placeOf(key) ~= nil then
				return activeDestination(player, key) ~= nil
			end
			return (seatOf(player)) == key or Setting.assigned(player, key)
		end
		-- an order the kitchen took reopens a checked record there (its CHECK works again and brings a new bill; its
		-- orders go out again), and holds their place: a place re-taken after a CHECK holds again (item 41:
		-- Setting.ordered, when Setting has it). A refused order changes neither
		function hooks.onOrder(player: Inst, key: string, basket: { [string]: number }): boolean
			if not toKitchen(player, key, FoodRules.classes(basket, menuItems, T), { basket = basket }) then
				return false
			end
			local meal = FoodState.mealAt(st, player, key)
			if meal ~= nil and meal.checked then
				meal.checked, meal.billed, meal.sent = false, false, nil
			end
			if Tables.placeOf(key) == nil and Setting.ordered ~= nil then
				Setting.ordered(player, key)
			end
			world.orderEvent:Fire(player, key)
			return true
		end
		hooks.placeOf = tablets.placeOf
		-- a refused order or check: the player sees why (the server's log keeps nothing: a refusal is the rules working)
		function hooks.onRefused(player: Inst, _kind: string, reason: string)
			notice.tell(player, reason)
		end
		-- the panel's title row at a tablet place (OpenMenu's where): its own words or its place's, and the player's
		-- seat's number among its seats; nil at a grill (the panel reads the player's Dine there)
		function hooks.whereOf(player: Inst, key: string)
			local place = Tables.placeOf(key)
			if not place then
				return nil
			end
			local _, seat = seatOf(player)
			return FoodRules.where(Tables.titleOf(key), place, Tables.seatsOf(key), seat, Kit.Food.Menu)
		end
		-- the open items an order is held to (MenuData.full): counted now, so the player's last order is in them
		function hooks.openOf(player: Inst, key: string)
			return meals.openAt(player, key)
		end
		-- a panel opened: the orders and gifts of the player's record there (their meal or tab, FoodState.mealAt) go out
		-- again at the next pass
		function hooks.onOpen(player: Inst, key: string)
			local meal = FoodState.mealAt(st, player, key)
			if meal ~= nil then
				meal.sent, meal.giftSent = nil, nil
			end
		end
		-- the check (decision 41), asked for once a sitting: the tablet and the panel show it at the next pass, and the
		-- table is cleared; a server brings it (FoodBus.bill). A press while the bill is not yet posted (no server
		-- covered the table, or the player had no seat) asks for it again. It is the record's at that table
		-- (FoodState.mealAt): at a tablet place beside a held grill place, the tab's alone, and the grill meal stays
		function hooks.onCheck(player: Inst, key: string)
			local meal = FoodState.mealAt(st, player, key)
			if meal == nil then
				return
			end
			-- where the check is brought: their seat there, or, stood already, their place's seat (read before the
			-- release)
			local tablet = Tables.placeOf(key) ~= nil
			local destination = if tablet then activeDestination(player, key) else nil
			local seatKey, seat = seatOf(player)
			if tablet then
				if destination == nil then
					notice.tell(player, FoodNotice.REASON.NotServed)
					return
				end
				seat = destination.seat
			elseif seatKey ~= key then
				local placeKey, placeSeat = Setting.placeOf(player)
				seat = if placeKey == key then placeSeat else nil
			end
			if not meal.checked then
				meal.checked = true
				meal.sent = nil
				if destination == nil then
					Setting.release(key, player)
				end
				lay.clearFinished(
					key,
					if destination ~= nil and destination.class == T.Class.Open then destination.surface else nil
				)
			end
			if not meal.billed then
				meal.billed = FoodBus.bill ~= nil
					and (seat ~= nil or destination ~= nil)
					and FoodBus.bill(seat, destination) == true
			end
			-- the table's bond is paid as it stands and its summary written (a meal with nothing served has no id: no pay)
			tablets.checked(player, key, if meal.served > meal.foldedServed then meal.origin else nil)
		end
		-- a gift to another table's seated party (FoodBus.gift runs the rule 6c sets)
		function hooks.onGift(player: Inst, toKey: string, itemKey: string): (boolean, string?)
			local reason = FoodRules.giftRefusal((seatOf(player)), toKey)
			if reason then
				return false, reason
			end
			return FoodBus.gift(player, toKey, itemKey)
		end
	end

	local function sendGift(from: Inst, key: string, itemKey: string, payload: any): (boolean, string?)
		if not Tables.grillOf(key) then
			return false, GIFT.NotATable
		end
		local seats = world.occupiedSeats(key)
		if #seats == 0 then
			return false, GIFT.NobodySeated
		end
		if not world.menuItem(itemKey) then
			return false, GIFT.UnknownItem
		end
		if meals.giftsAt(key) >= Kit.Food.Menu.GiftMaxOpen then
			return false, GIFT.TooManyGifts
		end
		if not FoodBus.order then
			return false, GIFT.NotRunning
		end
		giftCount += 1
		local tickets = FoodBus.order({
			owner = GIFT.OwnerPrefix .. from.UserId .. GIFT.OwnerSep .. giftCount,
			key = key,
			seat = seats[1],
			items = FoodRules.classes({ [itemKey] = 1 }, menuItems, T),
			payload = payload,
			isPlayer = true,
			place = tablets.placeOf(key),
		})
		return tickets ~= nil, if tickets then nil else GIFT.NotServed
	end

	local function onDelivered(tray: any)
		local laidOk = true
		if tray.carried ~= true and tray.bar ~= true then
			local ok, err = pcall(lay.lay, tray)
			if not ok then
				laidOk = false
				say("laying a tray at " .. tostring(tray.key) .. ": " .. tostring(err))
			end
		end
		local payload = tray.payload
		if laidOk and type(payload) == "table" and payload.giftFrom ~= nil then
			local itemKey = type(payload.basket) == "table" and next(payload.basket)
			world.giftEvent:Fire(payload.giftFrom, tray.key, itemKey, world.seatedPlayers(tray.key))
		end
		-- a player's tray counts toward their meal wherever it was laid (an order left at the old table after a move)
		meals.served(tray)
	end

	local pouredListener: PouredListener? = tablets.poured
	local eatApi: any? = nil
	local function poured(char: Model, target: Instance)
		local listener = pouredListener
		if listener ~= nil then
			listener(char, target)
		end
	end

	return {
		poured = poured,
		setPouredListener = function(listener: PouredListener?)
			pouredListener = listener
		end,
		eatConnected = function(eat: any)
			eatApi = eat
			tablets.eatConnected(eat, meals)
		end,
		eatApi = function(): any?
			return eatApi
		end,
		install = install,
		sendGift = sendGift,
		onDelivered = onDelivered,
	}
end

return table.freeze(FoodHooksModule)
