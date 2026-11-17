-- Offline tests for the order row's server feed (brief 71; docs/detail-notes/71/order-row-design.md sections 2 to 5 and
-- 7): OrderRowFeed's entries per tablet key from the kitchen's tickets (the panel's word, Waiting, Cooking with and
-- without done, Carrying from the latest pickup, Landed, a ticket that vanishes), items from a basket or from an NPC
-- ticket's classes, row order, byte-stable stamps, the carry's seconds and the fallback with no pickup source. Plain
-- stand-ins for the tickets and lookups; no Instance is made. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/order_row_feed.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own (not Kit's), worked out by hand.
local OrderRowFeed = require("../OrderRowFeed")
local OrderRowRules = require("../../../ReplicatedStorage/DalbitFood/OrderRowRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local P = OrderRowRules.PHASE
local OFFSET = 1000 -- the server clock reads this much above the kitchen's os.clock
local function clock(osNow: number): OrderRowFeed.Clock
	return { os = osNow, server = osNow + OFFSET }
end

-- stand-ins: the panel's words by state (the chef's plate once claimed), the menu's items, the basket's share by class
local WORDS: { [string]: string } = {
	Held = "Sent",
	Rail = "Sent",
	Cooking = "Cooking",
	Ready = "Cooking",
	Plating = "Cooking",
	Plated = "OnItsWay",
	Carried = "OnItsWay",
}
local MENU: { [string]: string } = { Pork = "MeatSet", Soju = "Drink", Rice = "Plate" }
local CLASS_ITEM = { Drink = "Soju", MeatSet = "Pork" }
local warnings: { string } = {}
local picks: { [number]: OrderRowFeed.Pick } = {}
local carryAsked: { number } = {}
local carryReturns: number? = 30
local function mkCfg(): OrderRowFeed.Cfg
	return {
		Phase = P,
		ClassItem = CLASS_ITEM,
		LandedFlash = 2,
		FadeSeconds = 0.5,
		Detour = 1.5,
		CarryFallback = 9,
		WalkSpeed = 6,
	}
end
local function mkDeps(withPickups: boolean): OrderRowFeed.Deps
	return {
		stateWord = function(state: string, chefPlate: boolean?): string?
			local word = WORDS[state]
			return if chefPlate == true and word ~= nil then "ChefPlate" else word
		end,
		sentWord = "Sent",
		basketOf = function(basket: { [string]: number }, classes: { [string]: number }): { [string]: number }
			local out = {}
			for item, n in basket do
				if classes[MENU[item]] ~= nil then
					out[item] = n
				end
			end
			return out
		end,
		known = function(item: string): boolean
			return MENU[item] ~= nil
		end,
		pickup = if withPickups
			then function(id: number): OrderRowFeed.Pick?
				return picks[id]
			end
			else nil,
		fallbackStates = { Carried = true },
		carry = function(ticket: OrderRowFeed.Ticket): number?
			table.insert(carryAsked, ticket.id)
			return carryReturns
		end,
		warn = function(id: string, why: string)
			table.insert(warnings, id .. ": " .. why)
		end,
	}
end

type Over = { chefPlate: boolean?, payload: any, items: { [string]: number }?, plateTime: number? }
local function ticket(id: number, key: string, state: string, born: number, over: Over?): OrderRowFeed.Ticket
	local t: OrderRowFeed.Ticket = {
		id = id,
		key = key,
		born = born,
		state = state,
		chefPlate = nil,
		times = {},
		items = { MeatSet = 1 },
		payload = { basket = { Pork = 2 } },
		cookTime = 35,
		plateTime = 8,
		lift = false,
		floor = nil,
	}
	if over ~= nil then
		t.chefPlate = over.chefPlate
		t.payload = if over.payload ~= nil then over.payload else t.payload
		t.items = if over.items ~= nil then over.items else t.items
		t.plateTime = if over.plateTime ~= nil then over.plateTime else t.plateTime
	end
	return t
end

local function fresh(): (OrderRowFeed.Book, OrderRowFeed.Cfg, OrderRowFeed.Deps)
	table.clear(warnings)
	table.clear(picks)
	table.clear(carryAsked)
	carryReturns = 30
	return OrderRowFeed.newBook(), mkCfg(), mkDeps(true)
end

local function only(by: { [string]: { OrderRowFeed.Entry } }, key: string): OrderRowFeed.Entry
	local list = by[key]
	eq(list ~= nil and #list, 1, "one entry at " .. key)
	return (list :: { OrderRowFeed.Entry })[1]
end

test("toServer: a kitchen stamp in server time", function()
	near(OrderRowFeed.toServer(95, 100, 1100), 1095, "five seconds ago")
end)

test("a ticket still on the rail is Waiting: its born, no length", function()
	local book, cfg, deps = fresh()
	local by = OrderRowFeed.step(book, { ticket(1, "G1", "Rail", 90) }, clock(100), cfg, deps)
	local e = only(by, "G1")
	eq(e.id, "1:Pork", "id")
	eq(e.item, "Pork", "item")
	eq(e.count, 2, "count")
	eq(e.phase, P.Waiting, "phase")
	near(e.start, 1090, "start is its born in server time")
	eq(e.length, 0, "no length")
	eq(e.done, false, "not done")
end)

test("a ticket seen waiting starts cooking when first seen cooking; its length is cook plus plate", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Rail", 90)
	OrderRowFeed.step(book, { t }, clock(100), cfg, deps)
	t.state = "Cooking"
	t.times.released = 91
	local e = only(OrderRowFeed.step(book, { t }, clock(120), cfg, deps), "G1")
	eq(e.phase, P.Cooking, "phase")
	near(e.start, 1120, "from the step that first saw it cooking, not its release")
	near(e.length, 43, "35 cook + 8 plate")
	eq(e.done, false, "still cooking")
	t.state = "Ready"
	near(only(OrderRowFeed.step(book, { t }, clock(150), cfg, deps), "G1").start, 1120, "the start stays")
end)

test("a ticket first seen already cooking starts at its release; a fast ticket's length is its plate", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Plating", 90, { plateTime = 3 })
	t.cookTime = nil
	t.times.released = 95
	local e = only(OrderRowFeed.step(book, { t }, clock(100), cfg, deps), "G1")
	near(e.start, 1095, "release in server time")
	near(e.length, 3, "plate only")
end)

test("the chef's plate word does not make a ticket plated: Cooking, not done", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Plating", 90, { chefPlate = true })
	t.times.released = 95
	local e = only(OrderRowFeed.step(book, { t }, clock(100), cfg, deps), "G1")
	eq(e.phase, P.Cooking, "phase")
	eq(e.done, false, "the plate is not made yet")
end)

test("plated with no pickup yet is Cooking with done: full at rest", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Carried", 90, { chefPlate = true })
	t.times.released, t.times.plated = 95, 140
	local e = only(OrderRowFeed.step(book, { t }, clock(150), cfg, deps), "G1")
	eq(e.phase, P.Cooking, "phase")
	eq(e.done, true, "done")
	eq(#carryAsked, 0, "no carry measured without a pickup")
end)

test("a pickup starts Carrying at its stamp with the carry's seconds, measured once", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Carried", 90)
	t.times.released, t.times.plated = 95, 140
	picks[1] = { at = 145, trays = {} }
	carryReturns = 22
	local e = only(OrderRowFeed.step(book, { t }, clock(150), cfg, deps), "G1")
	eq(e.phase, P.Carrying, "phase")
	near(e.start, 1145, "the pickup in server time")
	near(e.length, 22, "the carry's seconds")
	eq(e.done, false, "not done")
	local again = only(OrderRowFeed.step(book, { t }, clock(160), cfg, deps), "G1")
	near(again.start, 1145, "the start stays")
	eq(#carryAsked, 1, "measured once for the pickup")
end)

test("a pickup is kept after its trays go: the phase does not step back before Delivered", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Carried", 90)
	t.times.plated = 140
	picks[1] = { at = 145, trays = {} }
	OrderRowFeed.step(book, { t }, clock(150), cfg, deps)
	picks[1] = nil
	eq(only(OrderRowFeed.step(book, { t }, clock(160), cfg, deps), "G1").phase, P.Carrying, "still carrying")
end)

test("a later pickup restarts the carry; an earlier one (another Building's) is ignored", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Carried", 90)
	t.times.plated = 140
	picks[1] = { at = 100, trays = {} }
	eq(
		only(OrderRowFeed.step(book, { t }, clock(150), cfg, deps), "G1").phase,
		P.Cooking,
		"before its own plate: ignored"
	)
	picks[1] = { at = 145, trays = {} }
	OrderRowFeed.step(book, { t }, clock(150), cfg, deps)
	picks[1] = { at = 170, trays = {} }
	carryReturns = 12
	local e = only(OrderRowFeed.step(book, { t }, clock(175), cfg, deps), "G1")
	near(e.start, 1170, "the re-take's stamp")
	near(e.length, 12, "measured again")
end)

test("a carry that can't be measured yet is asked again next step, the ticket resting meanwhile", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Carried", 90)
	t.times.plated = 140
	picks[1] = { at = 145, trays = {} }
	carryReturns = nil
	local e = only(OrderRowFeed.step(book, { t }, clock(146), cfg, deps), "G1")
	eq(e.phase, P.Cooking, "resting")
	eq(e.done, true, "full")
	carryReturns = 20
	eq(only(OrderRowFeed.step(book, { t }, clock(147), cfg, deps), "G1").phase, P.Carrying, "carrying once measured")
	eq(#carryAsked, 2, "asked twice")
end)

test("with no pickup source the first step seeing a ticket carried starts its carry, warned once", function()
	table.clear(warnings)
	local book, cfg = OrderRowFeed.newBook(), mkCfg()
	local deps = mkDeps(false)
	local t = ticket(1, "G1", "Plated", 90)
	t.times.plated = 140
	eq(only(OrderRowFeed.step(book, { t }, clock(141), cfg, deps), "G1").phase, P.Cooking, "plated, not yet carried")
	t.state = "Carried"
	local e = only(OrderRowFeed.step(book, { t }, clock(150), cfg, deps), "G1")
	eq(e.phase, P.Carrying, "phase")
	near(e.start, 1150, "from the step that saw it")
	near(e.length, 9, "the fallback seconds")
	eq(#warnings, 1, "warned")
end)

test("two steps with advanced clocks and no change encode byte for byte alike", function()
	local book, cfg, deps = fresh()
	local a = ticket(
		1,
		"G1",
		"Cooking",
		90,
		{ payload = { basket = { Pork = 2, Soju = 1 } }, items = { MeatSet = 1, Drink = 1 } }
	)
	a.times.released = 91
	local b = ticket(2, "G1", "Held", 92)
	local c = ticket(3, "G1", "Carried", 80)
	c.times.released, c.times.plated = 81, 120
	picks[3] = { at = 125, trays = {} }
	local first = OrderRowRules.encode(OrderRowFeed.step(book, { a, b, c }, clock(130), cfg, deps).G1)
	local second = OrderRowRules.encode(OrderRowFeed.step(book, { a, b, c }, clock(130.7313), cfg, deps).G1)
	local third = OrderRowRules.encode(OrderRowFeed.step(book, { a, b, c }, clock(131.9999), cfg, deps).G1)
	eq(second, first, "second step")
	eq(third, first, "third step")
end)

test("a delivered tray lands its entries at the delivery, for the flash and the fade, then goes", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Carried", 90)
	t.times.plated = 140
	picks[1] = { at = 145, trays = {} }
	OrderRowFeed.step(book, { t }, clock(150), cfg, deps)
	OrderRowFeed.delivered(
		book,
		{ ticket = 1, key = "G1", born = 90, items = t.items, payload = t.payload },
		clock(170),
		cfg,
		deps
	)
	local e = only(OrderRowFeed.step(book, {}, clock(170.1), cfg, deps), "G1")
	eq(e.phase, P.Landed, "phase")
	near(e.start, 1170, "the delivery")
	eq(e.done, true, "done")
	eq(e.id, "1:Pork", "the same id: the client's icon fades in place")
	eq(only(OrderRowFeed.step(book, {}, clock(172.4), cfg, deps), "G1").phase, P.Landed, "inside flash and fade")
	eq(OrderRowFeed.step(book, {}, clock(172.5), cfg, deps).G1, nil, "past LandedFlash + FadeSeconds")
end)

test("a ticket that vanishes with no Delivered drops one step later; one delivered just after shows no gap", function()
	local book, cfg, deps = fresh()
	local gone, landed = ticket(1, "G1", "Cooking", 90), ticket(2, "G2", "Carried", 91)
	gone.times.released, landed.times.plated = 91, 120
	OrderRowFeed.step(book, { gone, landed }, clock(130), cfg, deps)
	local mid = OrderRowFeed.step(book, {}, clock(131), cfg, deps)
	eq(mid.G1 ~= nil and mid.G2 ~= nil, true, "both shown the step they leave")
	OrderRowFeed.delivered(
		book,
		{ ticket = 2, key = "G2", born = 91, items = landed.items, payload = landed.payload },
		clock(131.2),
		cfg,
		deps
	)
	local after = OrderRowFeed.step(book, {}, clock(132), cfg, deps)
	eq(after.G1, nil, "no flash for the vanished")
	eq(only(after, "G2").phase, P.Landed, "the delivered flashes")
end)

test("rows are in order: oldest ticket first, then item key, per table", function()
	local book, cfg, deps = fresh()
	local late = ticket(7, "G1", "Held", 120, { payload = { basket = { Pork = 1 } } })
	local early = ticket(
		5,
		"G1",
		"Held",
		100,
		{ payload = { basket = { Soju = 3, Pork = 1 } }, items = { MeatSet = 1, Drink = 1 } }
	)
	local other = ticket(6, "G2", "Held", 110)
	local by = OrderRowFeed.step(book, { late, other, early }, clock(130), cfg, deps)
	local ids = {}
	for _, e in by.G1 do
		table.insert(ids, e.id)
	end
	eq(table.concat(ids, ","), "5:Pork,5:Soju,7:Pork", "G1")
	eq(#by.G2, 1, "G2 has its own")
end)

test("an NPC party's ticket (no payload) shows each kitchen class as Kit's ClassItem menu item", function()
	local book, cfg, deps = fresh()
	local npc = ticket(1, "G1", "Held", 90, { items = { Drink = 2, MeatSet = 1 } })
	npc.payload = nil
	local by = OrderRowFeed.step(book, { npc }, clock(100), cfg, deps)
	eq(#by.G1, 2, "two entries")
	eq(by.G1[1].item, "Pork", "MeatSet shows Pork")
	eq(by.G1[2].item, "Soju", "Drink shows Soju")
	eq(by.G1[2].count, 2, "the class's count")
end)

test("an unknown class or item is left out and warned", function()
	local book, cfg, deps = fresh()
	cfg.ClassItem = { Drink = "Ghost" }
	local npc = ticket(1, "G1", "Held", 90, { items = { Drink = 1, Stew = 1 } })
	npc.payload = nil
	eq(next(OrderRowFeed.step(book, { npc }, clock(100), cfg, deps)), nil, "no row")
	eq(#warnings, 2, "both warned")
end)

test("tickets with no listed state, no string key or no items add nothing", function()
	local book, cfg, deps = fresh()
	local served = ticket(1, "G1", "Served", 90)
	local keyless = ticket(2, "G1", "Held", 90)
	keyless.key = nil
	local empty = ticket(3, "G1", "Held", 90, { payload = { basket = {} } })
	eq(next(OrderRowFeed.step(book, { served, keyless, empty }, clock(100), cfg, deps)), nil, "nothing")
end)

test("reset forgets every record: a new Building's ticket ids restart", function()
	local book, cfg, deps = fresh()
	local t = ticket(1, "G1", "Cooking", 90)
	t.times.released = 91
	OrderRowFeed.step(book, { t }, clock(100), cfg, deps)
	OrderRowFeed.delivered(
		book,
		{ ticket = 9, key = "G1", born = 90, items = t.items, payload = t.payload },
		clock(100),
		cfg,
		deps
	)
	OrderRowFeed.reset(book)
	eq(next(OrderRowFeed.step(book, {}, clock(101), cfg, deps)), nil, "no row, no grace, no landed")
end)

test("carrySeconds: a same-floor walk, a lift tray's two legs and the ride, and a missing leg", function()
	local cfg = { Detour = 1.5, WalkSpeed = 6 }
	near(OrderRowFeed.carrySeconds({ direct = 20 }, cfg) :: number, 5, "20 studs x 1.5 at 6 a second")
	near(OrderRowFeed.carrySeconds({ toLift = 8, fromLift = 4, ride = 7 }, cfg) :: number, 10, "12 studs x 1.5 / 6 + 7")
	eq(OrderRowFeed.carrySeconds({ toLift = 8, ride = 7 }, cfg), nil, "no leg off the lift")
	eq(OrderRowFeed.carrySeconds({}, cfg), nil, "no legs")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
