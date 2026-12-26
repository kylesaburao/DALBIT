--!strict
-- Offline test of the MENU's hooks (FoodHooks.install's MenuServer.hooks, the module
-- studio/services/ServerScriptService/DalbitFood/FoodHooks.luau):
--   onOrder returns true only when the kitchen took a ticket, and false, with the player told why (FoodNotice.REASON),
--     when no kitchen runs (NoKitchen) or none was taken (NotServed). MenuServer answers the panel with it, so a basket
--     the kitchen never took goes back.
--   An order taken on a checked meal reopens it (checked and billed cleared, its orders sent again), so the next CHECK
--     bills again; Setting.ordered runs only for an order the kitchen took, so a refused one leaves a checked place
--     released.
--   A diner standing away from their held place orders with the place's seat, and the place counts as a diner for the
--     table's open-items cap (FoodMeals.openAt's seated, the hooks' openOf), a seated owner once. A host desk's lead
--     with no place yet orders to the led table's first free seat.
--   A table holds at most GiftMaxOpen unfinished gifts (on their way, or laid and not finished): a gift past it is
--     refused (FoodNames.GIFT.TooManyGifts); a gift's entries count not toward the table's open items (openOf).
--   CHECK hands the tablets (FoodTablets.checked) the player, the table and the meal's id (nil before a ticket is served), so
--     the bond is paid and the summary written; a pour's end reaches the tablets' bond (FoodTablets.poured) until another
--     listener is set; eatConnected hands the tablets the Eat API.
-- The runtime's parts are the test's own stand-ins. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_hooks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local FoodRules = require("../FoodRules")
local FoodHooks = require("../FoodHooks")
local FoodMeals = require("../FoodMeals")
local FoodNames = require("../FoodNames")
local FoodNotice = require("../FoodNotice")
local FoodState = require("../FoodState")

-- the modules' warnings go to a list (the luau CLI has no warn)
local said: { string } = {}
local function sayTo(why: string)
	table.insert(said, why)
end
getfenv(FoodHooks.new).warn = sayTo

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function noop() end
local PLAYER = { Parent = {}, SetAttribute = noop, Name = "Diner", UserId = 1 }
local KEY = "t1"
local OTHER = "t2"
local SEAT = { Name = "Seat" }
local CLASS = { Assigned = "Assigned", Open = "Open" }
local CAP_DINERS = 1
local GIFT_MAX = 4
local GIFT = FoodNames.GIFT
-- the entries' attribute names, the test's own
local ATTR = { FoodItem = "FoodItem", FoodKind = "FoodKind", Owner = "Owner", GiftFrom = "GiftFrom" }

-- the stand-ins' options: order is FoodBus.order (nil: no kitchen running); seatOf is the player's (key, seat);
-- placeOf is Setting.placeOf (the player's place: key, seat); occupied lists the table's taken seats; bill is
-- FoodBus.bill; players are the server's players (FoodMeals' Players); assigned is Setting.assigned (a held place or
-- the host desk's lead); seats are the table's seats (Tables.seatsOf); tickets are the kitchen's; entries are the
-- table's delivered entries as attribute maps (TableItems.entries)
type Options = {
	order: ((any) -> any)?,
	destination: ((any, string) -> any)?,
	now: number?,
	seatOf: (any) -> (string?, any),
	placeOf: (any) -> (string?, any),
	occupied: { any },
	bill: ((any, any) -> boolean)?,
	players: { any },
	assigned: (any, string) -> boolean,
	seats: { any },
	tickets: { any },
	entries: { { [string]: any } },
}

-- what the stand-ins record: the reasons the player was told, Setting's ordered and release calls
type Seen = {
	closed: number,
	published: { string },
	laid: number,
	told: { string },
	orders: { { any } },
	ordered: number,
	released: number,
	checked: { { any } },
	pouredTo: { { any } },
	eatTo: { any },
}

local function seatedAt(key: string?, seat: any): (any) -> (string?, any)
	return function()
		return key, seat
	end
end

local function options(): Options
	return {
		order = function()
			return { {} }
		end,
		seatOf = seatedAt(KEY, SEAT),
		placeOf = seatedAt(KEY, SEAT),
		occupied = { SEAT },
		bill = nil,
		players = { PLAYER },
		assigned = function()
			return true
		end,
		seats = { SEAT },
		tickets = {},
		entries = {},
	}
end

-- a TableItems entry stand-in over an attribute map
local function entryOf(attrs: { [string]: any }): any
	return {
		GetAttribute = function(_self: any, name: string): any
			return attrs[name]
		end,
	}
end

-- FoodMeals' Roblox services and Instance.new, as stand-ins
local function stubMeals(o: Options)
	local services = {
		Players = {
			GetPlayers = function()
				return o.players
			end,
		},
		ServerStorage = {},
	}
	local env = getfenv(FoodMeals.new)
	env.game = {
		GetService = function(_self: any, name: string)
			return services[name]
		end,
	}
	env.Instance = {
		new = function()
			return {}
		end,
	}
	env.warn = sayTo
end

-- the hooks installed over stand-ins, with the real FoodMeals as their meals (openOf); returns the hooks, the shared
-- state, what the stand-ins saw and the FoodHooks (its sendGift)
local function installed(o: Options): (any, FoodState.State, Seen, FoodHooks.FoodHooks, any, FoodMeals.FoodMeals)
	local seen: Seen = {
		closed = 0,
		published = {},
		laid = 0,
		told = {},
		orders = {},
		ordered = 0,
		released = 0,
		checked = {},
		pouredTo = {},
		eatTo = {},
	}
	local MenuServer = {
		hooks = {} :: any,
		showMenu = function(_, key)
			if key == nil then
				seen.closed += 1
			end
		end,
		showOrders = function(_, key)
			table.insert(seen.published, key)
		end,
		showGifts = noop,
	}
	local Kit = {
		Food = {
			Place = { Hold = 10 },
			Table = { SittingGrace = 2, Class = CLASS, SpillEvent = "Spill" },
			Menu = { GiftMaxOpen = GIFT_MAX },
			Open = { CapDiners = CAP_DINERS },
			Detail = { Attr = ATTR },
			Models = { Levels = {} },
			Tools = { ToolAttr = {} },
			Eat = {},
		},
	}
	local m = {
		Kit = Kit,
		Tables = {
			mayOrder = function()
				return true
			end,
			all = function()
				return {}
			end,
			placeOf = function(key)
				return if o.destination ~= nil and key == OTHER then OTHER else nil
			end,
			classOf = function(key)
				return if o.destination ~= nil and key == OTHER then CLASS.Open else CLASS.Assigned
			end,
			seatsOf = function(key: string)
				return if key == KEY then o.seats else {}
			end,
			grillOf = function()
				return true
			end,
		},
		Setting = {
			ordered = function()
				seen.ordered += 1
			end,
			release = function()
				seen.released += 1
			end,
			placeOf = o.placeOf,
			assigned = o.assigned,
		},
		FoodRules = {
			mealComplete = FoodRules.mealComplete,
			giftSignature = FoodRules.giftSignature,
			classes = function(basket)
				return basket
			end,
			mealId = function(key: string, userId: number, startMs: number): string
				return key .. ":" .. userId .. ":" .. startMs
			end,
			finished = function()
				return false
			end,
		},
		MenuServer = MenuServer,
		FoodBus = { order = o.order, bill = o.bill, kitchen = { tickets = o.tickets } },
		Kitchen = {
			drop = noop,
			of = function()
				return {}
			end,
		},
		TableItems = {
			entries = function()
				local out = {}
				for _, attrs in o.entries do
					table.insert(out, entryOf(attrs))
				end
				return out
			end,
		},
		notice = {
			tell = function(_player, reason: string): boolean
				table.insert(seen.told, reason)
				return true
			end,
		},
	}
	local world = {
		destination = o.destination,
		now = function()
			return o.now or 0
		end,
		seatOf = o.seatOf,
		menuItems = {},
		menuItem = function()
			return {}
		end,
		occupiedSeats = function(key: string)
			return if key == KEY then o.occupied else {}
		end,
		tablesRoot = {
			FindFirstChild = function()
				return nil
			end,
		},
		orderEvent = {
			Fire = function(_self, player, key)
				table.insert(seen.orders, { player, key })
			end,
		},
		mealEvent = {
			Parent = {
				FindFirstChild = function()
					return nil
				end,
			},
		},
	}
	local tablets = {
		placeOf = function()
			return "Grill"
		end,
		poured = function(char: any, target: any)
			table.insert(seen.pouredTo, { char, target })
		end,
		eatConnected = function(eat: any)
			table.insert(seen.eatTo, eat)
		end,
		checked = function(player: any, key: string, origin: FoodState.Origin?)
			table.insert(seen.checked, { player, key, if origin ~= nil then origin.id else nil })
		end,
	}
	local lay = {
		lay = function()
			seen.laid += 1
		end,
		clearFinished = function() end,
	}
	local st = FoodState.new()
	stubMeals(o)
	local meals = FoodMeals.new(m, world, st)
	local foodHooks = FoodHooks.new(m, world, st, lay, meals, tablets)
	foodHooks.install()
	return MenuServer.hooks, st, seen, foodHooks, m.FoodBus, meals
end

-- ---------------------------------------------------------------- tests: the kitchen's answer
test("a lost kitchen post tells the diner without releasing a seated meal", function()
	local _, _, seen, _, bus = installed(options())
	bus.cancelled(PLAYER)
	eq(seen.told[1], FoodNotice.REASON.NotServed, "cancelled order")
	eq(seen.released, 0, "the check still owns the place")
end)

test("an order the kitchen takes: true, nothing told", function()
	local hooks, _, seen = installed(options())
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "taken")
	eq(#seen.told, 0, "nothing told")
	eq(#seen.orders, 1, "OrderPlaced fired once")
	eq(seen.orders[1][1], PLAYER, "OrderPlaced player")
	eq(seen.orders[1][2], KEY, "OrderPlaced tableKey")
end)

test("no kitchen running: false, NoKitchen told", function()
	table.clear(said)
	local o = options()
	o.order = nil
	local hooks, _, seen = installed(o)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), false, "not taken")
	eq(seen.told[1], FoodNotice.REASON.NoKitchen, "told NoKitchen")
	eq(#seen.orders, 0, "no OrderPlaced for a refused order")
	eq(#said, 1, "warned once")
end)

test("no ticket taken: false, NotServed told", function()
	table.clear(said)
	local o = options()
	o.order = function()
		return nil
	end
	local hooks, _, seen = installed(o)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), false, "not taken")
	eq(seen.told[1], FoodNotice.REASON.NotServed, "told NotServed")
	eq(#said, 1, "warned once")
end)

-- ---------------------------------------------------------------- tests: ordering after CHECK (F1-09)
test("order, CHECK, order again: the meal reopens and the next CHECK bills again", function()
	local bills = 0
	local o = options()
	o.bill = function(): boolean
		bills += 1
		return true
	end
	local hooks, st, seen = installed(o)
	local meal = FoodState.newMeal(KEY, 0, PLAYER.UserId)
	st.meals[PLAYER] = meal
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "first order taken")
	hooks.onCheck(PLAYER, KEY)
	eq(meal.checked, true, "checked")
	eq(meal.billed, true, "billed")
	eq(bills, 1, "one bill")
	eq(seen.released, 1, "the place released")
	meal.sent = "shown"
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "second order taken")
	eq(meal.checked, false, "not checked after the new order")
	eq(meal.billed, false, "not billed after the new order")
	eq(meal.sent, nil, "its orders go out again")
	hooks.onCheck(PLAYER, KEY)
	eq(meal.checked, true, "checked again")
	eq(bills, 2, "a second bill")
	eq(seen.released, 2, "the place released again")
end)

test("a refused order after CHECK: the meal stays checked and the place released", function()
	local o = options()
	local taken = true
	o.order = function()
		return if taken then { {} } else nil
	end
	o.bill = function(): boolean
		return true
	end
	local hooks, st, seen = installed(o)
	local meal = FoodState.newMeal(KEY, 0, PLAYER.UserId)
	st.meals[PLAYER] = meal
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "first order taken")
	eq(seen.ordered, 1, "the taken order holds the place")
	hooks.onCheck(PLAYER, KEY)
	taken = false
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), false, "refused")
	eq(seen.ordered, 1, "a refused order holds no place")
	eq(meal.checked, true, "still checked")
	eq(meal.billed, true, "still billed")
end)

-- ---------------------------------------------------------------- tests: a standing diner at their place (F1-08)
test("a standing diner orders at their held place: the place's seat goes to the kitchen", function()
	local sent: any = nil
	local o = options()
	o.order = function(request: any)
		sent = request
		return { {} }
	end
	o.seatOf = seatedAt(nil, nil)
	o.occupied = {}
	local hooks, _, seen = installed(o)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "taken")
	eq(#seen.told, 0, "nothing told")
	eq(sent.seat, SEAT, "the place's seat")
end)

test("a diner sitting in another table's chair orders at their held place (KEEP): the place's seat", function()
	local sent: any = nil
	local o = options()
	o.order = function(request: any)
		sent = request
		return { {} }
	end
	o.seatOf = seatedAt(OTHER, { Name = "Elsewhere" })
	local hooks = installed(o)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "taken")
	eq(sent.seat, SEAT, "the place's seat")
end)

test("a standing diner's held place counts as a diner for the table's cap", function()
	local o = options()
	o.seatOf = seatedAt(nil, nil)
	o.occupied = {}
	local hooks = installed(o)
	eq(hooks.openOf(PLAYER, KEY).seated, 1, "the held place is a diner")
end)

test("a seated owner of a place there counts once", function()
	local hooks = installed(options())
	eq(hooks.openOf(PLAYER, KEY).seated, 1, "one diner")
end)

test("a standing diner beside another seated diner: two", function()
	local friend = { Name = "Friend", UserId = 2 }
	local friendSeat = { Name = "FriendSeat" }
	local o = options()
	o.players = { PLAYER, friend }
	o.seatOf = function(player: any)
		if player == friend then
			return KEY, friendSeat
		end
		return nil, nil
	end
	o.placeOf = function(player: any)
		if player == friend then
			return KEY, friendSeat
		end
		return KEY, SEAT
	end
	o.occupied = { friendSeat }
	local hooks = installed(o)
	eq(hooks.openOf(PLAYER, KEY).seated, 2, "two diners")
end)

test("a host desk's lead with no place yet orders to the led table's first free seat", function()
	local sent: any = nil
	local taken, free = { Name = "Taken" }, { Name = "Free" }
	local o = options()
	o.order = function(request: any)
		sent = request
		return { {} }
	end
	o.seatOf = seatedAt(nil, nil)
	o.placeOf = seatedAt(nil, nil)
	o.seats = { taken, free }
	o.occupied = { taken }
	local hooks = installed(o)
	eq(hooks.onOrder(PLAYER, KEY, { a = 1 }), true, "taken")
	eq(sent.seat, free, "the first free seat")
end)

-- ---------------------------------------------------------------- tests: gifts at a table (F1-02)
-- n gifts on their way to KEY, each its own owner
local function giftTickets(n: number): { any }
	local out = {}
	for i = 1, n do
		table.insert(out, { owner = GIFT.OwnerPrefix .. "2" .. GIFT.OwnerSep .. i, key = KEY })
	end
	return out
end

-- a gift's laid plate at KEY, not finished
local function giftPlate(): { [string]: any }
	return { [ATTR.FoodItem] = "Hotteok", [ATTR.FoodKind] = "Plate", [ATTR.GiftFrom] = 2 }
end

test("a table below the most unfinished gifts takes one more", function()
	local sent: any = nil
	local o = options()
	o.order = function(request: any)
		sent = request
		return { {} }
	end
	o.tickets = giftTickets(GIFT_MAX - 2)
	o.entries = { giftPlate() }
	local _, _, _, foodHooks = installed(o)
	local ok, reason = foodHooks.sendGift(PLAYER, KEY, "Hotteok", {})
	eq(ok, true, "sent")
	eq(reason, nil, "no reason")
	eq(sent ~= nil, true, "a ticket asked for")
end)

test("a table at the most unfinished gifts (on their way and laid) refuses the next: TooManyGifts", function()
	local sent: any = nil
	local o = options()
	o.order = function(request: any)
		sent = request
		return { {} }
	end
	o.tickets = giftTickets(GIFT_MAX - 1)
	o.entries = { giftPlate() }
	local _, _, _, foodHooks = installed(o)
	local ok, reason = foodHooks.sendGift(PLAYER, KEY, "Hotteok", {})
	eq(ok, false, "refused")
	eq(reason, GIFT.TooManyGifts, "TooManyGifts")
	eq(sent, nil, "no ticket asked for")
end)

test("a finished gift frees its slot", function()
	local o = options()
	o.tickets = giftTickets(GIFT_MAX - 1)
	o.entries = { giftPlate() }
	local finishedFood = o.entries[1]
	local _, _, _, foodHooks = installed(o)
	finishedFood[ATTR.FoodItem] = nil -- cleared away: no item left of it
	eq((foodHooks.sendGift(PLAYER, KEY, "Hotteok", {})), true, "sent")
end)

test("a gift's laid entries count not toward the table's open items (TABLE FULL)", function()
	local o = options()
	o.entries = { giftPlate(), giftPlate(), { [ATTR.FoodItem] = "Galbi", [ATTR.FoodKind] = "Meat", [ATTR.Owner] = 1 } }
	local hooks = installed(o)
	local open = hooks.openOf(PLAYER, KEY)
	eq(open.table, 1, "the table's: the player's meat alone")
	eq(open.player, 1, "the player's meat")
end)

test("poured reaches the tablets' bond until another listener is set, and does nothing once cleared", function()
	-- catches a pour's end that never reaches the table's bond, one that keeps reaching it after a listener replaced it,
	-- and one that errors while no listener is set
	local _, _, seen, foodHooks = installed(options())
	local char, target = {} :: any, {} :: any
	foodHooks.poured(char, target)
	eq(#seen.pouredTo, 1, "the tablets' bond heard the pour")
	eq(seen.pouredTo[1][1], char, "char")
	eq(seen.pouredTo[1][2], target, "target")
	local got = {}
	foodHooks.setPouredListener(function(c: any, t: any)
		table.insert(got, { c, t })
	end)
	foodHooks.poured(char, target)
	eq(#got, 1, "forwarded once")
	eq(#seen.pouredTo, 1, "the replaced listener hears nothing")
	foodHooks.setPouredListener(nil)
	foodHooks.poured(char, target)
	eq(#got, 1, "cleared listener hears nothing")
end)

test("eatConnected keeps the Eat API and hands it to the tablets for the sips", function()
	-- catches an Eat API the bond never hears sips from
	local _, _, seen, foodHooks = installed(options())
	eq(foodHooks.eatApi(), nil, "no Eat API before eatConnected")
	local eat = {}
	foodHooks.eatConnected(eat)
	eq(foodHooks.eatApi(), eat, "the Eat API kept")
	eq(seen.eatTo[1], eat, "the tablets have it")
end)

-- ---------------------------------------------------------------- tests: CHECK pays the bond and writes the summary
test("CHECK hands the tablets the player, the table and the meal's id once a ticket is served", function()
	-- catches a CHECK that never reaches the bond's payment and the summary, and one that names a meal nothing was served in
	local hooks, st, seen = installed(options())
	local meal = FoodState.newMeal(KEY, 0, PLAYER.UserId)
	st.meals[PLAYER] = meal
	hooks.onCheck(PLAYER, KEY)
	eq(#seen.checked, 1, "one call")
	eq(seen.checked[1][1], PLAYER, "player")
	eq(seen.checked[1][2], KEY, "table")
	eq(seen.checked[1][3], nil, "no id before a ticket is served")
	meal.served = 1
	hooks.onCheck(PLAYER, KEY)
	eq(#seen.checked, 2, "a second CHECK calls again (the payment is once per meal there)")
	eq(seen.checked[2][3], KEY .. ":1:" .. meal.startMs, "the served meal's id")
end)

test("CHECK selects the served record even after a switch and fold", function()
	local hooks, st, seen = installed(options())
	local meal = FoodState.newMeal(KEY, 1, PLAYER.UserId)
	local tab = FoodState.newMeal("bar", 2, PLAYER.UserId)
	st.meals[PLAYER], st.tabs[PLAYER] = meal, tab
	meal.served = 1
	hooks.onCheck(PLAYER, tab.key)
	eq(seen.checked[1][3], nil, "unserved bar")
	tab.served = 1
	hooks.onCheck(PLAYER, tab.key)
	eq(seen.checked[2][3], tab.origin.id, "bar")
	meal.key = "next"
	hooks.onCheck(PLAYER, meal.key)
	eq(seen.checked[3][3], KEY .. ":1:1000", "grill origin")
	local empty = FoodState.newMeal(KEY, 3, PLAYER.UserId)
	st.meals[PLAYER], st.tabs[PLAYER] = empty, nil
	FoodState.fold(empty, tab)
	hooks.onCheck(PLAYER, KEY)
	eq(seen.checked[4][3], nil, "folded service alone cannot pay the grill")
end)

test("CHECK with no record at the table calls nothing", function()
	local hooks, _, seen = installed(options())
	hooks.onCheck(PLAYER, KEY)
	eq(#seen.checked, 0, "nothing")
end)

test("one selected standing surface beside a held grill gets its own orders, credit and CHECK", function()
	local o = options()
	local dest = { key = OTHER, surface = OTHER, anchor = {}, class = CLASS.Open }
	local near = true
	o.seatOf = seatedAt(nil, nil)
	o.destination = function(_, key)
		return if near and key == OTHER then dest else nil
	end
	local sent, bill
	o.order = function(spec)
		sent = spec
		return { {} }
	end
	o.bill = function(seat, destination)
		eq(seat, nil, "standing bill")
		bill = destination
		return true
	end
	local hooks, st, seen, api, _, meals = installed(o)
	local grill = FoodState.newMeal(KEY, 0, PLAYER.UserId)
	st.meals[PLAYER] = grill
	meals.step(0)
	eq(st.tabs[PLAYER], nil, "proximity alone")
	eq(hooks.mayCheckAt(PLAYER, OTHER), false)
	eq(hooks.selectAt(PLAYER, OTHER), true)
	hooks.onOpen(PLAYER, OTHER)
	local tab = assert(st.tabs[PLAYER], "standing order needs a tab")
	eq(st.meals[PLAYER], grill)
	eq(hooks.onOrder(PLAYER, OTHER, { a = 1 }), true)
	eq(sent.seat, nil, "no borrowed grill seat")
	eq(sent.destination, dest)
	eq(seen.ordered, 0)
	api.onDelivered({ bar = true, owner = PLAYER, key = OTHER })
	eq(seen.laid, 0)
	eq(tab.served, 1)
	eq(grill.served, 0)
	meals.step(1)
	eq(seen.published[1], OTHER)
	eq(hooks.openOf(PLAYER, OTHER).seated, CAP_DINERS)
	eq(hooks.mayCheckAt(PLAYER, OTHER), true)
	hooks.onCheck(PLAYER, OTHER)
	eq(bill, dest)
	eq(seen.released, 0)
	eq(grill.checked, false)
	meals.step(2)
	eq(st.tabs[PLAYER], tab, "checked visit still active")
	o.now = 2
	eq(hooks.selectAt(PLAYER, OTHER), true)
	eq(hooks.onOrder(PLAYER, OTHER, { a = 1 }), true)
	eq(tab.checked, false)
	near = false
	eq(hooks.mayCheckAt(PLAYER, OTHER), false)
	eq(hooks.onOrder(PLAYER, OTHER, { a = 1 }), false)
	meals.step(3)
	eq(st.standing[PLAYER], nil)
	eq(seen.closed, 1, "close immediately on departure")
	eq(st.meals[PLAYER], grill)
	meals.step(4)
	eq(st.tabs[PLAYER], nil)
	eq(grill.served, 1, "fold exactly once")
end)

test("a replaced tablet cannot inherit the standing selection or a checked meal", function()
	local o = options()
	o.seatOf = seatedAt(nil, nil)
	o.placeOf = seatedAt(nil, nil)
	local dest = { key = OTHER, surface = OTHER, anchor = {}, class = CLASS.Open }
	o.destination = function()
		return dest
	end
	local hooks, st, _, _, _, meals = installed(o)
	eq(hooks.selectAt(PLAYER, OTHER), true)
	hooks.onCheck(PLAYER, OTHER)
	dest.anchor = {}
	eq(hooks.mayCheckAt(PLAYER, OTHER), false)
	eq(hooks.selectAt(PLAYER, OTHER), false)
	meals.step(1)
	eq(st.meals[PLAYER], nil)
	eq(st.standing[PLAYER], nil)
	eq(hooks.selectAt(PLAYER, OTHER), true)
	meals.endMeal(PLAYER)
	eq(st.standing[PLAYER], nil)
end)

test("seating at the held grill closes an idle standing tab and blocks its CHECK", function()
	local o = options()
	local seated = false
	o.seatOf = function()
		if seated then
			return KEY, SEAT
		end
		return nil, nil
	end
	local dest = { key = OTHER, surface = OTHER, anchor = {}, class = CLASS.Open }
	o.destination = function()
		return if seated then nil else dest
	end
	local hooks, st, seen, _, _, meals = installed(o)
	st.meals[PLAYER] = FoodState.newMeal(KEY, 0, PLAYER.UserId)
	eq(hooks.selectAt(PLAYER, OTHER), true)
	seated = true
	meals.step(1)
	eq(st.standing[PLAYER], nil)
	eq(hooks.mayCheckAt(PLAYER, OTHER), false)
	eq(seen.closed, 1)
	eq(seen.published[1], KEY)
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
