-- Offline tests for the 6a NPC logic (pure modules: Machine, Service, Seating, Population, Claims, SeatMemo,
-- NpcBody's gait, walk swap and walk speed, and NpcWalk's count and choose). Run from the repo root:
--     luau studio/npc/tests/run.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), so the expectations don't move when Kit is tuned.
local Machine = require("../Machine")
local Service = require("../Service")
local Kitchen = require("../Kitchen")
local Seating = require("../Seating")
local Population = require("../Population")
local Claims = require("../Claims")
local Staff = require("../Staff")
local SeatMemo = require("../SeatMemo")
local NpcBody = require("../NpcBody")
local NpcAnimSlots = require("../NpcAnimSlots")
local NpcWalk = require("../NpcWalk")

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- a seeded generator with Random's NextNumber and NextInteger (a 31-bit LCG: deterministic, good enough for tests)
local function rngOf(seed: number)
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local r = {}
	local function nextUnit(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
	function r:NextNumber(lo: number?, hi: number?): number
		local a, b = lo or 0, hi or 1
		return a + (b - a) * nextUnit()
	end
	function r:NextInteger(lo: number, hi: number): number
		return math.min(hi, lo + math.floor((hi - lo + 1) * nextUnit()))
	end
	return r
end

-- a generator that always draws the given unit value
local function fixed(u: number)
	return {
		NextNumber = function(_, lo, hi)
			local a, b = lo or 0, hi or 1
			return a + (b - a) * u
		end,
		NextInteger = function(_, lo, hi)
			return math.min(hi, lo + math.floor((hi - lo + 1) * u))
		end,
	}
end

local CFG = {
	Priority = { Party = 0, Player = 1, Bill = 2 },
	PartyMax = 6,
	GreetWait = 5,
	SeekTries = 3,
	OrderWait = 40,
	FoodWait = 300,
	PayWait = 40,
	ActivityGap = { 4, 8 },
	ActTime = { Order = 6, Carry = 3, Bill = 4, Visit = 5, Lift = 4 },
	JobRoles = {
		Order = { Server = true }, Bill = { Server = true }, Visit = { Server = true }, Carry = { Server = true },
		Cook = { Cook = true }, Plate = { Pass = true }, Lift = { Pass = true, Server = true },
	},
	GreetTime = 3,
	Venues = {
		Hwa = { host = true, order = true, stay = { 300, 600 } },
		Umbra = { host = false, order = true, stay = { 200, 400 } },
		Eclipse = { host = false, order = false, stay = { 180, 360 }, club = true },
	},
	Activities = {
		Hwa = { Stay = { Eat = 4, Grill = 3, Chat = 3 }, Default = { Chat = 1 } },
		Umbra = { Default = { Drink = 2, Chat = 3 } },
	},
	FreeTablesFloor = 2,
	SeatSlack = 2,
	Cap = 47,
	ThinPerPlayer = 1,
	ThinFloor = 16,
	SeatsPerPlayer = 6,
	Crowd = { default = "Normal" },
	CrowdScale = { Low = 0.5, Normal = 1, Busy = 1.4 },
	EventDancers = 12,
	VipEventDancers = 3,
	EventGap = { 3, 6 },
	EventItinerary = "Eclipse",
	ArrivalGap = { 20, 40 },
	RetryGap = 5,
	PartySizes = { [1] = 1, [2] = 4, [3] = 2, [4] = 3, [5] = 1, [6] = 1 },
	Itineraries = { Hwa = 6, ["Hwa>Umbra"] = 2, ["Hwa>Eclipse"] = 2, Umbra = 1, Eclipse = 1 },
	ClubberShare = 1 / 3,
}

-- the tests' own kitchen (Kit.Food.Kitchen's shape): a cook of 20 to 40 s, the pass 3 to 8 s, a lift ride of 9 s to the
-- lower floor, three orders to a table
local KCFG = {
	Zone = "Kitchen",
	Priority = { Party = 0, Player = 1, Bill = 2 },
	OpenOrders = 3,
	Classes = {
		Drink = { plate = 3 },
		Banchan = { plate = 5 },
		Plate = { cook = 45, plate = 6 },
		Stew = { cook = 70, plate = 7 },
		MeatSet = { cook = 35, plate = 8 },
	},
	LiftRide = { Lower = 9 },
	LiftMargin = 9,
	CarryTrays = 2,
	Slots = { Cook = 4, Pass = 2 },
	PartyOrder = {
		Drink = { chance = 1, perGuest = 1 },
		Banchan = { chance = 1, perGuest = 0.5 },
		MeatSet = { chance = 1, perGuest = 0.5 },
		Plate = { chance = 0.5, perGuest = 0.25 },
		Stew = { chance = 0.4, perGuest = 0.25 },
	},
}

local RNG = rngOf(7)

-- ---------------------------------------------------------------- Machine
test("Machine: HWA party runs arrive, greet, seat, order, eat, pay, leave", function()
	local p = Machine.new(1, 4, { "Hwa" }, 0, CFG)
	eq(p.state, "Arrive")
	truthy(Machine.handle(p, "Arrived", 1, CFG, RNG), "Arrived handled")
	eq(p.state, "Greet")
	Machine.handle(p, "Greeted", 2, CFG, RNG)
	eq(p.state, "Seek")
	Machine.handle(p, "Found", 2, CFG, RNG)
	eq(p.state, "ToSeats")
	Machine.handle(p, "Arrived", 10, CFG, RNG)
	eq(p.state, "Order")
	truthy(Machine.seated(p), "seated in Order")
	eq(Machine.handle(p, "Served", 12, CFG, RNG), false, "Served means nothing while the order is being taken")
	eq(p.state, "Order")
	Machine.handle(p, "OrderTaken", 15, CFG, RNG)
	eq(p.state, "Wait")
	eq(Machine.handle(p, "OrderTaken", 20, CFG, RNG), false, "OrderTaken means nothing once the order is in")
	Machine.handle(p, "Served", 30, CFG, RNG)
	eq(p.state, "Stay")
	truthy(p.deadline >= 30 + 300 and p.deadline <= 30 + 600, "stay within the venue's range")
	Machine.tick(p, p.deadline, CFG, RNG)
	eq(p.state, "Pay")
	Machine.handle(p, "Billed", p.since + 1, CFG, RNG)
	eq(p.state, "Leave")
	Machine.handle(p, "Arrived", p.since + 30, CFG, RNG)
	eq(p.state, "Gone")
end)

test("Machine: timers stand in for a server that never comes", function()
	local p = Machine.new(1, 2, { "Hwa" }, 0, CFG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	eq(Machine.tick(p, 4.9, CFG, RNG), false, "greet not yet over")
	Machine.tick(p, 5, CFG, RNG)
	eq(p.state, "Seek", "greet timed out")
	Machine.handle(p, "Found", 5, CFG, RNG)
	Machine.handle(p, "Arrived", 6, CFG, RNG)
	Machine.tick(p, 6 + CFG.OrderWait, CFG, RNG)
	eq(p.state, "Wait")
	Machine.tick(p, p.since + CFG.FoodWait, CFG, RNG)
	eq(p.state, "Stay")
	Machine.tick(p, p.deadline, CFG, RNG)
	Machine.tick(p, p.since + CFG.PayWait, CFG, RNG)
	eq(p.state, "Leave")
end)

test("Machine: Order ends on OrderTaken, Wait on Served; a party in Wait never sticks", function()
	local p = Machine.new(1, 2, { "Hwa" }, 0, CFG)
	for _, e in { "Arrived", "Greeted", "Found", "Arrived" } do
		Machine.handle(p, e, 0, CFG, RNG)
	end
	eq(p.state, "Order")
	eq(p.deadline, CFG.OrderWait)
	Machine.handle(p, "OrderTaken", 10, CFG, RNG)
	eq(p.state, "Wait")
	eq(p.deadline, 10 + CFG.FoodWait, "Wait runs on the fallback timer from the order")
	eq(Machine.tick(p, 10 + CFG.FoodWait - 0.1, CFG, RNG), false, "not before it")
	-- the food came late but the fallback fired: a Served that arrives in Stay is harmless
	Machine.tick(p, 10 + CFG.FoodWait, CFG, RNG)
	eq(p.state, "Stay")
	eq(Machine.handle(p, "Served", 400, CFG, RNG), false, "a late Served is ignored")
	-- the order timer enters Wait too (no OrderTaken): the caller orders on entering Wait
	local q = Machine.new(2, 2, { "Hwa" }, 0, CFG)
	for _, e in { "Arrived", "Greeted", "Found", "Arrived" } do
		Machine.handle(q, e, 0, CFG, RNG)
	end
	Machine.tick(q, CFG.OrderWait, CFG, RNG)
	eq(q.state, "Wait")
	-- leaving early from Wait pays first
	Machine.handle(q, "Leave", 50, CFG, RNG)
	eq(q.state, "Pay")
end)

test("Machine: itinerary moves on to the next venue; no host, no order in the club", function()
	local p = Machine.new(1, 3, { "Hwa", "Eclipse" }, 0, CFG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	Machine.handle(p, "Greeted", 0, CFG, RNG)
	Machine.handle(p, "Found", 0, CFG, RNG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	Machine.handle(p, "OrderTaken", 0, CFG, RNG)
	Machine.handle(p, "Served", 0, CFG, RNG)
	Machine.tick(p, p.deadline, CFG, RNG)
	Machine.handle(p, "Billed", p.since, CFG, RNG)
	eq(p.state, "Seek", "on to the club")
	eq(Machine.venue(p), "Eclipse")
	Machine.handle(p, "Found", p.since, CFG, RNG)
	Machine.handle(p, "Arrived", p.since, CFG, RNG)
	eq(p.state, "Stay", "the club has no order")
	Machine.tick(p, p.deadline, CFG, RNG)
	eq(p.state, "Leave", "the club has no bill; itinerary done")
end)

test("Machine: a party that arrives straight to UMBRA skips the greeting", function()
	local p = Machine.new(1, 2, { "Umbra" }, 0, CFG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	eq(p.state, "Seek")
end)

test("Machine: no seats moves on, failed walks retry then give up", function()
	local p = Machine.new(1, 2, { "Umbra", "Eclipse" }, 0, CFG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	Machine.handle(p, "NoSeats", 0, CFG, RNG)
	eq(Machine.venue(p), "Eclipse", "no seats in UMBRA: on to the club")
	eq(p.state, "Seek")
	for i = 1, CFG.SeekTries - 1 do
		Machine.handle(p, "Found", i, CFG, RNG)
		Machine.handle(p, "Failed", i, CFG, RNG)
		eq(p.state, "Seek", "retry " .. i)
	end
	Machine.handle(p, "Found", 9, CFG, RNG)
	Machine.handle(p, "Failed", 9, CFG, RNG)
	eq(p.state, "Leave", "out of tries on the last leg")
end)

test("Machine: early leave pays first when seated, skips the rest of the itinerary", function()
	local p = Machine.new(1, 2, { "Hwa", "Umbra" }, 0, CFG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	Machine.handle(p, "Greeted", 0, CFG, RNG)
	Machine.handle(p, "Found", 0, CFG, RNG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	Machine.handle(p, "OrderTaken", 0, CFG, RNG)
	Machine.handle(p, "Served", 0, CFG, RNG)
	truthy(Machine.handle(p, "Leave", 50, CFG, RNG), "leave handled")
	eq(p.state, "Pay", "pays before going")
	truthy(p.early, "marked early")
	Machine.handle(p, "Billed", 55, CFG, RNG)
	eq(p.state, "Leave", "UMBRA skipped")
	eq(Machine.handle(p, "Leave", 56, CFG, RNG), false, "a second Leave is ignored")
end)

test("Machine: early leave while walking goes straight to the lift", function()
	local p = Machine.new(1, 2, { "Hwa" }, 0, CFG)
	Machine.handle(p, "Arrived", 0, CFG, RNG)
	Machine.handle(p, "Greeted", 0, CFG, RNG)
	Machine.handle(p, "Found", 0, CFG, RNG)
	Machine.handle(p, "Leave", 1, CFG, RNG)
	eq(p.state, "Leave")
end)

test("Machine: stray and late events are ignored", function()
	local p = Machine.new(1, 2, { "Hwa" }, 0, CFG)
	eq(Machine.handle(p, "Served", 0, CFG, RNG), false, "Served in Arrive")
	eq(Machine.handle(p, "Billed", 0, CFG, RNG), false, "Billed in Arrive")
	eq(p.state, "Arrive")
	Machine.handle(p, "Failed", 0, CFG, RNG)
	eq(p.state, "Gone", "a failed arrival removes the party")
	eq(Machine.handle(p, "Arrived", 1, CFG, RNG), false, "nothing after Gone")
	eq(Machine.tick(p, 1e9, CFG, RNG), false, "no timer after Gone")
end)

test("Machine: rejects bad parties", function()
	eq(pcall(Machine.new, 1, 0, { "Hwa" }, 0, CFG), false, "size 0")
	eq(pcall(Machine.new, 1, 7, { "Hwa" }, 0, CFG), false, "size 7")
	eq(pcall(Machine.new, 1, 2, {}, 0, CFG), false, "empty itinerary")
	eq(pcall(Machine.new, 1, 2, { "Nowhere" }, 0, CFG), false, "unknown venue")
end)

test("Machine: a party whose people are given takes its own ceiling; a drawn one stays under PartyMax", function()
	local p = Machine.new(1, 7, { "Hwa" }, 0, CFG, 7)
	eq(p.size, 7, "a given party of 7")
	eq(pcall(Machine.new, 1, 8, { "Hwa" }, 0, CFG, 7), false, "past its own ceiling")
	eq(pcall(Machine.new, 1, 7, { "Hwa" }, 0, CFG), false, "a drawn 7 past PartyMax")
	eq(pcall(Machine.new, 1, 0, { "Hwa" }, 0, CFG, 7), false, "size 0 with a ceiling")
end)

test("Machine: pick follows the weights and skips zero weights", function()
	local counts = { a = 0, b = 0, c = 0 }
	local r = rngOf(11)
	for _ = 1, 4000 do
		local k = Machine.pick({ a = 1, b = 3, c = 0 }, r)
		counts[k] += 1
	end
	eq(counts.c, 0, "zero weight never picked")
	truthy(counts.b > 2 * counts.a and counts.b < 4 * counts.a, "b about three times a: " .. counts.a .. "/" .. counts.b)
	eq(Machine.pick({ a = 0 }, r), nil, "nothing to pick")
	eq(Machine.pick({ a = 1, b = 1 }, fixed(0)), "a", "lowest draw takes the first key in order")
	eq(Machine.pick({ a = 1, b = 1 }, fixed(0.999)), "b", "highest draw takes the last key")
end)

test("Machine: activity draws from the state's weights, else the venue default", function()
	local p = Machine.new(1, 2, { "Hwa" }, 0, CFG)
	p.state = "Stay"
	local seen = {}
	local r = rngOf(3)
	for _ = 1, 200 do
		local a = Machine.activity(p, CFG, r)
		seen[a.anim] = true
		truthy(a.duration >= 4 and a.duration <= 8, "gap in range")
	end
	truthy(seen.Eat and seen.Grill and seen.Chat, "all three eating activities")
	p.state = "Order"
	eq(Machine.activity(p, CFG, r).anim, "Chat", "default when the state has none")
	local q = Machine.new(2, 2, { "Eclipse" }, 0, CFG)
	q.state = "Stay"
	eq(Machine.activity(q, CFG, r).anim, nil, "no activities in the club (it dances)")
end)

-- ---------------------------------------------------------------- Service
test("Service: oldest job in the server's zones, one per party, finish sends the event", function()
	local q = Service.new()
	Service.post(q, "Order", 1, "Dining", 10)
	Service.post(q, "Bill", 2, "Rooms", 5)
	Service.post(q, "Visit", 3, "Dining", 12)
	local job = Service.take(q, "s1", { Dining = true }, 20)
	eq(job and job.party, 1, "oldest in Dining")
	eq(Service.take(q, "s2", { Dining = true }, 20).party, 3, "the next open one")
	eq(Service.take(q, "s3", { Dining = true }, 20), nil, "none left in Dining")
	eq(Service.finish(q, job), "OrderTaken")
	eq(job.done, true, "a finished job is marked done")
	eq(Service.finish(q, job), nil, "finishing twice does nothing")
	Service.post(q, "Bill", 2, "Rooms", 30)
	eq(#Service.open(q, { Rooms = true }), 1, "a new job replaces the party's old one")
end)

test("Service: give back and drop", function()
	local q = Service.new()
	Service.post(q, "Order", 1, "Dining", 0)
	local job = Service.take(q, "s1", { Dining = true }, 1)
	Service.giveBack(q, "s1")
	eq(job.staff, nil, "open again")
	eq(Service.take(q, "s2", { Dining = true }, 2), job, "another server takes it")
	Service.drop(q, 1)
	eq(Service.finish(q, job), nil, "a dropped job sends nothing")
	eq(#q.jobs, 0)
	eq(Service.JOB.Order, "Order")
	eq(Service.JOB.Wait, nil, "Wait raises no job of its own: the food is the tickets'")
	eq(Service.JOB.Pay, "Bill")
end)

test("Service: a player's visit is served like an order and sends no event", function()
	local q = Service.new()
	local s = Staff.newServer("s", { Dining = true }, 0)
	local key = { player = true }
	Service.post(q, "Visit", key, "Dining", 0)
	Staff.update(s, q, 0, CFG)
	eq(s.state, "ToTable", "straight to the table")
	Staff.handle(s, "Arrived", 5, q, CFG)
	eq(Staff.update(s, q, 5 + CFG.ActTime.Visit, CFG), nil, "no party event")
	eq(s.state, "Returning")
	eq(#q.jobs, 0, "the visit is done")
	eq(pcall(Service.post, q, "Dance", 1, "Dining", 0), false, "unknown kinds are refused")
end)

test("Service: a ticket's jobs are its own: a party's state change leaves them, drop by ticket takes them", function()
	local q = Service.new()
	local a = Service.post(q, "Cook", "p1", "Kitchen", 0, { ticket = 1 })
	local b = Service.post(q, "Cook", "p1", "Kitchen", 1, { ticket = 2 })
	Service.post(q, "Order", "p1", "Dining", 2)
	eq(#q.jobs, 3, "one party, three jobs: two tickets' and its own")
	Service.drop(q, "p1")
	eq(#q.jobs, 2, "drop takes the party's own jobs only")
	Service.post(q, "Cook", "p1", "Kitchen", 3, { ticket = 1 })
	eq(#q.jobs, 2, "a ticket's new job replaces its old one")
	truthy(table.find(q.jobs, a) == nil and table.find(q.jobs, b) ~= nil, "ticket 2's job stays")
	Service.dropTicket(q, 2)
	eq(#q.jobs, 1)
	eq(pcall(Service.post, q, "Cook", "p1", "Kitchen", 0), false, "a ticket's kind needs its ticket")
	eq(pcall(Service.post, q, "Order", "p1", "Dining", 0, { ticket = 5 }), false, "a party's kind has no ticket")
end)

test("Service: what a role may take; takeAs passes over the rest", function()
	local q = Service.new()
	Service.post(q, "Order", 1, "Z", 0)
	Service.post(q, "Cook", 2, "Z", 1, { ticket = 1 })
	Service.post(q, "Plate", 3, "Z", 2, { ticket = 2 })
	Service.post(q, "Lift", 4, "Z", 3, { ticket = 3 })
	Service.post(q, "Carry", 5, "Z", 4, { ticket = 4 })
	local zones = { Z = true }
	truthy(Service.mayTake("Cook", "Cook", CFG) and not Service.mayTake("Server", "Cook", CFG), "cooks cook")
	truthy(Service.mayTake("Pass", "Plate", CFG) and Service.mayTake("Pass", "Lift", CFG), "the pass plates and loads")
	truthy(not Service.mayTake("Pass", "Carry", CFG) and not Service.mayTake("Nobody", "Order", CFG), "no more")
	eq(Service.takeAs(q, "cook", "Cook", zones, 10, CFG).kind, "Cook")
	eq(Service.takeAs(q, "cook", "Cook", zones, 10, CFG), nil, "no second job for a cook")
	eq(Service.takeAs(q, "pass", "Pass", zones, 10, CFG).kind, "Plate", "the pass's oldest")
	eq(Service.takeAs(q, "pass2", "Pass", zones, 10, CFG).kind, "Lift")
	eq(Service.takeAs(q, "srv", "Server", zones, 10, CFG).kind, "Order", "a server's oldest")
	eq(Service.takeAs(q, "srv2", "Server", zones, 10, CFG).kind, "Carry")
	-- a taker is any key, a player's too
	local q2 = Service.new()
	Service.post(q2, "Plate", "t", "Z", 0, { ticket = 1 })
	eq(Service.takeAs(q2, { player = "Kyle" }, "Pass", zones, 0, CFG).staff.player, "Kyle")
end)

test("Service: a higher priority is taken first, then the oldest", function()
	local q = Service.new()
	Service.post(q, "Cook", "npc1", "K", 0, { ticket = 1 })
	Service.post(q, "Cook", "npc2", "K", 1, { ticket = 2 })
	Service.post(q, "Cook", "player", "K", 5, { ticket = 3, priority = 1 })
	Service.post(q, "Cook", "player2", "K", 6, { ticket = 4, priority = 1 })
	local zones = { K = true }
	eq(Service.take(q, "a", zones, 10).party, "player", "the player's, though posted later")
	eq(Service.take(q, "b", zones, 10).party, "player2", "players among themselves oldest first")
	eq(Service.take(q, "c", zones, 10).party, "npc1")
	eq(Service.take(q, "d", zones, 10).party, "npc2")
end)

test("Service: a job given back is open again for a taker of its role", function()
	local q = Service.new()
	local job = Service.post(q, "Carry", "p", "Dining", 0, { ticket = 1 })
	eq(Service.takeAs(q, "a", "Server", { Dining = true }, 1, CFG), job)
	Service.giveBack(q, "a")
	eq(job.staff, nil)
	eq(Service.takeAs(q, "b", "Server", { Dining = true }, 2, CFG), job)
end)

-- ---------------------------------------------------------------- Seating
local function groups(spec: { { any } }): { any }
	local out = {}
	for i, s in spec do
		-- { zone, venue, capacity, free?, npc?, player? }
		table.insert(out, { key = i, zone = s[1], venue = s[2], capacity = s[3], free = s[4] or s[3],
			npc = s[5] or false, player = s[6] or false })
	end
	return out
end

test("Seating: a table taken mid-walk is picked again elsewhere; with none free the party moves on (brief 29 answer 7)", function()
	-- four free 2-tops in one zone (FreeTablesFloor 2: one may go while 3 stay free)
	local g = groups({ { "Dining", "Hwa", 2 }, { "Dining", "Hwa", 2 }, { "Dining", "Hwa", 2 }, { "Dining", "Hwa", 2 } })
	local p = Machine.new(1, 2, { "Hwa", "Umbra" }, 0, CFG)
	for _, e in { "Arrived", "Greeted" } do
		Machine.handle(p, e, 0, CFG, RNG)
	end
	local first = Seating.choose(g, "Hwa", 2, CFG, RNG)
	truthy(first ~= nil, "a table at Seek")
	Machine.handle(p, "Found", 1, CFG, RNG)
	first.npc, first.free = true, 0
	eq(p.state, "ToSeats")
	-- on the way: its own guest on one seat and its own claim on the other is not taken
	local guest = {}
	local function isMember(h)
		return h == guest
	end
	eq(Seating.taken({ { occupant = guest, owner = p }, { owner = p } }, p, isMember), false, "its own")
	-- a player sits on one seat, or a player hold claims one: taken
	eq(Seating.taken({ { occupant = "player", owner = p }, { owner = p } }, p, isMember), true, "a player sat")
	eq(Seating.taken({ { owner = p }, { owner = { kind = "Party" } } }, p, isMember), true, "another's claim")
	-- taken: back to Seek with no try spent, and the pick goes to another free table (the player now at the first)
	Machine.handle(p, "Taken", 2, CFG, RNG)
	eq(p.state, "Seek", "picks again")
	eq(p.tries, 0, "no try spent")
	first.npc, first.player, first.free = false, true, 1
	local again = Seating.choose(g, "Hwa", 2, CFG, RNG)
	truthy(again ~= nil and again ~= first, "another free table")
	Machine.handle(p, "Found", 3, CFG, RNG)
	eq(p.state, "ToSeats")
	-- that one taken too, and every other table now taken: no table is free, so the party moves on to its next leg
	Machine.handle(p, "Taken", 4, CFG, RNG)
	for _, t in g do
		t.player, t.free = true, t.capacity - 1
	end
	eq(Seating.choose(g, "Hwa", 2, CFG, RNG), nil, "none free")
	Machine.handle(p, "NoSeats", 4, CFG, RNG)
	eq(p.state, "Seek", "on to the next leg")
	eq(Machine.venue(p), "Umbra")
end)

test("Seating: keeps the floor of free tables per zone", function()
	local g = groups({ { "Dining", "Hwa", 6 }, { "Dining", "Hwa", 6 }, { "Dining", "Hwa", 6 } })
	truthy(Seating.choose(g, "Hwa", 4, CFG, RNG), "3 free, floor 2: one may go")
	g[1].npc, g[1].free = true, 0
	eq(Seating.choose(g, "Hwa", 4, CFG, RNG), nil, "2 free, floor 2: none may go")
	g[2].player = true
	eq(Seating.evictions(g, CFG).Dining, nil, "a player standing by a free table evicts nobody")
	g[2].free = 5
	eq(Seating.evictions(g, CFG).Dining, 1, "a player sat at one: one NPC party gives its table back")
end)

test("Seating: a room's two free tables fit as one for a party past either (pairs); least lets a big table do", function()
	-- four 4-tops in Rooms (two in room A, one each in B and C) and a 6-seat terrace grill
	local g = groups({ { "Rooms", "Hwa", 4 }, { "Rooms", "Hwa", 4 }, { "Rooms", "Hwa", 4 }, { "Rooms", "Hwa", 4 },
		{ "Terrace", "Hwa", 6 }, { "Terrace", "Hwa", 6 }, { "Terrace", "Hwa", 6 } })
	g[1].room, g[2].room, g[3].room, g[4].room = "A", "A", "B", "C"
	local rooms = { Rooms = 1 }
	eq(Seating.choose(g, "Hwa", 7, CFG, RNG, rooms), nil, "no one table holds 7")
	local c = Seating.choose(g, "Hwa", 7, CFG, RNG, rooms, { pairs = true })
	truthy(c and c.pair, "a pair")
	eq(c.pair[1], g[1], "room A's first table")
	eq(c.pair[2], g[2], "and its second")
	eq(c.capacity, 8, "their seats together")
	eq(c.zone, "Rooms", "their zone")
	g[2].npc, g[2].free = true, 0
	eq(Seating.choose(g, "Hwa", 7, CFG, RNG, rooms, { pairs = true }), nil, "room A half taken: no pair (B and C differ)")
	g[2].npc, g[2].free, g[2].kept = false, 0, 4
	eq(Seating.choose(g, "Hwa", 7, CFG, RNG, rooms, { pairs = true }), nil,
		"room A's second table held for players: never half a pair")
	g[2].free, g[2].kept = 4, nil
	g[3].free, g[3].kept = 0, 4
	truthy(Seating.choose(g, "Hwa", 7, CFG, RNG, rooms, { pairs = true }).pair,
		"room B held for players, nobody sat: it counts toward the floor, so room A's pair still fits")
	g[3].free, g[3].kept = 4, nil
	g[3].player = true
	eq(Seating.choose(g, "Hwa", 7, CFG, RNG, rooms, { pairs = true }), nil,
		"two free left after the pair would break the floor of 2")
	local t = Seating.choose(g, "Hwa", 7, CFG, RNG, { Terrace = 1 }, { pairs = true, least = 6 })
	eq(t.capacity, 6, "a 6-seat grill holds the least that must sit")
	eq(Seating.choose(g, "Hwa", 7, CFG, RNG, { Terrace = 1 }, { pairs = true }), nil, "without least it does not")
end)

test("Seating: a small zone keeps all its tables free", function()
	local g = groups({ { "Room", "Hwa", 4 } })
	eq(Seating.required(1, CFG), 1)
	eq(Seating.choose(g, "Hwa", 2, CFG, RNG), nil, "a one-table zone never fills")
end)

test("Seating: best fit within the slack, right venue, big enough", function()
	local g = groups({
		{ "A", "Hwa", 2 }, { "A", "Hwa", 2 }, { "A", "Hwa", 2 },
		{ "B", "Hwa", 6 }, { "B", "Hwa", 6 }, { "B", "Hwa", 6 },
		{ "U", "Umbra", 4 }, { "U", "Umbra", 4 }, { "U", "Umbra", 4 },
	})
	for _ = 1, 50 do
		local c = Seating.choose(g, "Hwa", 2, CFG, RNG)
		eq(c.capacity, 2, "a pair takes a two-top (6 is past the slack)")
	end
	eq(Seating.choose(g, "Hwa", 5, CFG, RNG).capacity, 6, "five need a six")
	eq(Seating.choose(g, "Umbra", 5, CFG, RNG), nil, "no five-seat group in UMBRA")
	eq(Seating.choose(g, "Umbra", 3, CFG, RNG).venue, "Umbra")
	g[1].free = 1
	g[2].player = true
	eq(Seating.stats(g).A.freeTables, 1, "part-used and player tables are not free")
end)

-- ---------------------------------------------------------------- Population
test("Population: the ceiling thins one per player to the floor, under the seat reserve", function()
	eq(Population.customersMax(0, 400, CFG), 47)
	eq(Population.customersMax(10, 400, CFG), 37, "ten players: 37")
	eq(Population.customersMax(31, 400, CFG), 16, "31 players: the floor of 16")
	eq(Population.customersMax(40, 400, CFG), 16, "never under the floor while seats allow")
	eq(Population.customersMax(10, 100, CFG), 37, "100 seats, ten players: thinning bites first (40 by seats)")
	eq(Population.customersMax(14, 100, CFG), 16, "100 seats, 14 players: the seat reserve bites (33 by thinning)")
	eq(Population.customersMax(20, 90, CFG), 0, "never negative")
	-- the house's customer seats (Kit.Npc.Zones and Strays, counted on the mock build): the reserve stays above the
	-- floor until past 94 players
	eq(Population.customersMax(94, 585, CFG), 16, "585 seats, 94 players: still the floor (21 by seats)")
	eq(Population.customersMax(95, 585, CFG), 15, "95 players: the seat reserve bites")
	local t = Population.itinerary("Hwa>Umbra")
	eq(#t, 2)
	eq(t[2], "Umbra")
end)

test("Population: arrivals keep their gap and respect room and seating", function()
	local st = Population.new(0)
	local view = { players = 0, customers = 0, seats = 400, canSeat = function()
		return true
	end }
	local r = rngOf(5)
	local a = Population.arrival(st, view, 0, CFG, r)
	truthy(a, "first arrival at once")
	truthy(st.nextArrival >= 20 and st.nextArrival <= 40, "next within the gap")
	eq(Population.arrival(st, view, 10, CFG, r), nil, "not before the gap")
	view.customers = CFG.Cap - 1
	local b = Population.arrival(st, view, 100, CFG, r)
	truthy(b and b.size == 1, "one seat of room left: a single")
	view.customers = CFG.Cap
	eq(Population.arrival(st, view, 200, CFG, r), nil, "full")
	eq(st.nextArrival, 200 + CFG.RetryGap, "retry soon")
	view.customers = 0
	view.canSeat = function()
		return false
	end
	eq(Population.arrival(st, view, 300, CFG, r), nil, "nowhere to sit")
	truthy(Population.arrival(st, { players = 0, customers = 0, seats = 400, canSeat = function()
		return true
	end }, 300.1, CFG, r, true), "warm ignores the gap")
end)

test("Population: every third club-bound party is the clubbers', for the club alone; no draw spent on it", function()
	local cfg = table.clone(CFG)
	cfg.Itineraries = { ["Hwa>Eclipse"] = 1 }
	local view = { players = 0, customers = 0, seats = 400, canSeat = function()
		return true
	end }
	local st = Population.new(0)
	local clubbers = {}
	for k = 1, 9 do
		local a = Population.arrival(st, view, 0, cfg, rngOf(k), true)
		truthy(a, "arrival " .. k)
		if a.clubber then
			table.insert(clubbers, k)
			eq(#a.itinerary, 1, "a clubber party's itinerary")
			eq(a.itinerary[1], "Eclipse", "a clubber party comes for the club")
		else
			eq(a.itinerary[1], "Hwa", "the others keep theirs")
		end
	end
	-- round(k / 3) steps up at k = 2, 5, 8 (half rounds up)
	eq(table.concat(clubbers, ","), "2,5,8", "the clubber slots")
	-- a party that can't be seated takes no slot: the next club-bound party is tried as the same one
	local st2 = Population.new(0)
	Population.arrival(st2, view, 0, cfg, rngOf(1), true)
	local full = { players = 0, customers = 0, seats = 400, canSeat = function()
		return false
	end }
	eq(Population.arrival(st2, full, 0, cfg, rngOf(2), true), nil, "no room in the club")
	local a = Population.arrival(st2, view, 0, cfg, rngOf(3), true)
	truthy(a and a.clubber, "slot 2 is still the clubbers'")
	-- a party not bound for the club takes no slot and is never a clubber
	cfg.Itineraries = { Hwa = 1 }
	local st3 = Population.new(0)
	for k = 1, 3 do
		local b = Population.arrival(st3, view, 0, cfg, rngOf(k), true)
		truthy(b and not b.clubber, "an HWA party")
	end
	eq(st3.clubParties, 0, "no club-bound party counted")
	-- the same rng draws as before the clubbers: the gap drawn from an arrival is unchanged by its being one
	local r1, r2 = rngOf(11), rngOf(11)
	cfg.Itineraries = { ["Hwa>Eclipse"] = 1 }
	local s1, s2 = Population.new(0), Population.new(0)
	s2.clubParties = 1
	local x, y = Population.arrival(s1, view, 0, cfg, r1), Population.arrival(s2, view, 0, cfg, r2)
	truthy(not x.clubber and y.clubber, "one of each")
	eq(s1.nextArrival, s2.nextArrival, "the same gap")
	eq(x.size, y.size, "the same size")
end)

test("Population: a crowd level's factor, an unknown or missing level read as Normal", function()
	eq(Population.crowdScale("Low", CFG), 0.5)
	eq(Population.crowdScale("Normal", CFG), 1)
	eq(Population.crowdScale("Busy", CFG), 1.4)
	eq(Population.crowdScale("Packed", CFG), 1, "unknown name: Normal")
	eq(Population.crowdScale("busy", CFG), 1, "names are exact")
	eq(Population.crowdScale(nil, CFG), 1, "missing: Normal")
	eq(Population.crowdScale(3, CFG), 1, "not a name: Normal")
end)

test("Population: the level scales the cap and its floor; the seat reserve holds at every level", function()
	-- Low: cap round(23.5) = 24, floor 8; Busy: cap round(65.8) = 66, floor round(22.4) = 22
	eq(Population.customersMax(0, 400, CFG, 0.5), 24, "Low, no players")
	eq(Population.customersMax(0, 400, CFG, 1.4), 66, "Busy, no players")
	eq(Population.customersMax(0, 400, CFG), 47, "no scale: Normal")
	eq(Population.customersMax(10, 400, CFG, 1.4), 56, "Busy, ten players: 66 - 10")
	eq(Population.customersMax(10, 400, CFG, 0.5), 14, "Low, ten players: 24 - 10")
	eq(Population.customersMax(24, 400, CFG, 0.5), 8, "Low, 24 players: its floor of 8")
	eq(Population.customersMax(50, 400, CFG, 1.4), 22, "Busy, 50 players: its floor of 22")
	-- 100 seats, 14 players: 16 seats left after the reserve, whatever the level asks
	for _, k in { 0.5, 1, 1.4 } do
		truthy(Population.customersMax(14, 100, CFG, k) <= 100 - 14 * CFG.SeatsPerPlayer, "the reserve at " .. k)
	end
	eq(Population.customersMax(14, 100, CFG, 1.4), 16, "Busy: the reserve bites (52 by thinning)")
	eq(Population.customersMax(14, 100, CFG, 0.5), 10, "Low: 24 - 14, under the reserve's 16")
	eq(Population.customersMax(20, 90, CFG, 1.4), 0, "Busy, never over the seats: 90 - 120 -> 0")
	-- Busy at 60 seats and no players: the seats, not the level, bound it
	eq(Population.customersMax(0, 60, CFG, 1.4), 60)
	eq(Population.customersMax(0, 40, CFG, 1.4), 40, "40 seats: 40")
	-- the house's 585 customer seats: Busy's floor holds to 93 players, the reserve bites at 94
	eq(Population.customersMax(93, 585, CFG, 1.4), 22, "Busy, 93 players: its floor (27 by seats)")
	eq(Population.customersMax(94, 585, CFG, 1.4), 21, "Busy, 94 players: the seat reserve bites")
end)

test("Population: a lower level stops arrivals and sends nobody home till the house has thinned", function()
	local st = Population.new(0)
	local function stayer(id, size, since)
		return { id = id, size = size, state = "Stay", since = since, early = false }
	end
	local ps = { stayer(1, 6, 10), stayer(2, 6, 20), stayer(3, 6, 30), stayer(4, 6, 40), stayer(5, 6, 50) }
	local view = { players = 0, customers = 36, seats = 400, canSeat = function()
		return true
	end, scale = 1 }
	eq(Population.settle(st, 1, view, CFG), 1, "Normal")
	-- the staff drop it to Low: 36 customers, Low's ceiling 24
	view.scale = 0.5
	view.leaveScale = Population.settle(st, 0.5, view, CFG)
	eq(view.leaveScale, 1, "the leavers' ceiling holds at Normal")
	eq(#Population.leavers(ps, view, {}, CFG), 0, "nobody sent home")
	eq(Population.arrival(st, view, 0, CFG, rngOf(3)), nil, "no arrivals over Low's ceiling")
	-- without the hold, Low's ceiling alone would send 12 home
	eq(#Population.leavers(ps, { players = 0, customers = 36, seats = 400, scale = 0.5 }, {}, CFG), 2,
		"the drop alone would evict two sixes")
	-- the house thins to 24 by parties finishing: the level takes over
	view.customers = 24
	eq(Population.settle(st, 0.5, view, CFG), 0.5, "thinned: Low governs")
	-- players arriving at Low still thin it (ten players: ceiling 14)
	view.players, view.leaveScale = 10, Population.settle(st, 0.5, view, CFG)
	eq(view.leaveScale, 0.5, "Low holds")
	eq(#Population.leavers(ps, view, {}, CFG), 2, "24 over 14: two sixes go, as before the level")
	-- a rise takes effect at once
	view.players, view.customers = 0, 24
	eq(Population.settle(st, 1.4, view, CFG), 1.4, "Busy at once")
	view.scale = 1.4
	local a = Population.arrival(st, view, 100, CFG, rngOf(4))
	truthy(a ~= nil, "Busy: room for 42 more, an arrival")
end)

test("Population: event parties come EventGap apart, the VIP floor's first, only while the event is on", function()
	local st = Population.new(0)
	local ev = { event = false, extras = 0, vipExtras = 0, canSeat = function()
		return true
	end }
	local r = rngOf(9)
	eq(Population.eventArrival(st, ev, 0, CFG, r), nil, "the event off: none")
	ev.event = true
	local a = Population.eventArrival(st, ev, 0, CFG, r)
	truthy(a ~= nil, "the event on: at once")
	eq(#a.itinerary, 1)
	eq(a.itinerary[1], "Eclipse", "the club alone")
	eq(a.vip, true, "the VIP floor's first")
	truthy(a.size <= 3, "no more than the VIP floor wants")
	truthy(st.nextEvent >= 3 and st.nextEvent <= 6, "the next within EventGap")
	eq(Population.eventArrival(st, ev, 2, CFG, r), nil, "not before the gap")
	-- fill both, counting what each brings
	local vip, pit, now = a.size, 0, 0
	for _ = 1, 50 do
		now += 6
		ev.extras, ev.vipExtras = pit, vip
		local b = Population.eventArrival(st, ev, now, CFG, r)
		if b and b.vip then
			vip += b.size
		elseif b then
			truthy(vip == CFG.VipEventDancers, "the pit only once the VIP floor is full")
			pit += b.size
		end
	end
	eq(vip, CFG.VipEventDancers, "exactly VipEventDancers on the VIP floor")
	eq(pit, CFG.EventDancers, "exactly EventDancers in the pit, never over")
	ev.extras = 11
	local one = Population.eventArrival(st, ev, now + 100, CFG, fixed(0.99))
	truthy(one and one.size == 1 and not one.vip, "one wanted in the pit: a single")
	ev.extras = 12
	eq(Population.eventArrival(st, ev, now + 200, CFG, r), nil, "full")
	eq(st.nextEvent, now + 200 + CFG.RetryGap, "retry soon")
	-- the VIP floor wants two but has no room: the pit is filled meanwhile
	ev.extras, ev.vipExtras = 0, 1
	ev.canSeat = function(_, _, isVip)
		return not isVip
	end
	local c = Population.eventArrival(st, ev, now + 300, CFG, r)
	truthy(c and not c.vip, "no room on the VIP floor: the pit's")
	ev.canSeat = function()
		return false
	end
	eq(Population.eventArrival(st, ev, now + 400, CFG, r), nil, "no spots anywhere: none")
	ev.event = false
	ev.canSeat = function()
		return true
	end
	eq(Population.eventArrival(st, ev, now + 500, CFG, r), nil, "the event over: none")
end)

test("Population: leavers by zone first, then the excess, furthest into the stay first", function()
	local function party(id, size, state, since, zone)
		return { id = id, size = size, state = state, since = since, early = false, zone = zone }
	end
	local ps = {
		party(1, 4, "Stay", 100, "Dining"),
		party(2, 2, "Stay", 50, "Dining"),
		party(3, 6, "Order", 10, "Rooms"),
		party(4, 3, "Leave", 0, "Dining"),
		party(5, 2, "Wait", 20, "Rooms"),
	}
	local view = { players = 0, customers = 17, seats = 400, canSeat = function()
		return true
	end, zoneOf = function(p)
		return p.zone
	end }
	local out = Population.leavers(ps, view, { Dining = 1 }, CFG)
	eq(#out, 1, "one eviction, no excess")
	eq(out[1].id, 2, "the Dining party furthest into its stay")
	view.customers = CFG.Cap + 4 -- 4 over the cap
	out = Population.leavers(ps, view, {}, CFG)
	eq(out[1].id, 2, "excess: furthest into the stay first")
	eq(out[2].id, 1, "until the excess is covered")
	eq(#out, 2, "2 + 4 guests cover 4 over")
end)

test("Population: a celebrity visit's party is never a leaver; the party furthest into its stay pays and goes", function()
	local function party(id, size, state, since, keep)
		return { id = id, size = size, state = state, since = since, early = false, keep = keep }
	end
	-- the visit (6 counted: a star, three guards, two followers) came in over a full house
	local star = party(1, 6, "Stay", 10, true)
	local ps = { star, party(2, 4, "Stay", 50), party(3, 2, "Order", 20), party(4, 4, "Stay", 80) }
	local view = { players = 0, customers = CFG.Cap + 6, seats = 400 }
	local out = Population.leavers(ps, view, {}, CFG)
	eq(#out, 2, "6 over: 4 + 4 guests cover it")
	eq(out[1].id, 2, "the party furthest into its stay first, though the visit's is further")
	eq(out[2].id, 4, "then the next in Stay")
	for _, p in out do
		truthy(not p.keep, "the visit's party is never chosen")
	end
	eq(#Population.leavers({ star }, view, {}, CFG), 0, "the visit alone over the cap: no leaver")
end)

test("Population: a waiting visit's size counts as excess, so the house thins before it comes in", function()
	local function party(id, size, since)
		return { id = id, size = size, state = "Stay", since = since, early = false }
	end
	local ps = { party(1, 2, 30), party(2, 4, 10) }
	local view = { players = 0, customers = CFG.Cap, seats = 400, incoming = 0 }
	eq(#Population.leavers(ps, view, {}, CFG), 0, "at the cap, nothing waiting: nobody goes")
	view.incoming = 3
	local out = Population.leavers(ps, view, {}, CFG)
	eq(#out, 1, "3 waiting: one party covers it")
	eq(out[1].id, 2, "the one furthest into its stay")
	-- arrivals leave the waiting visit's room: none while the house plus the visit is at the cap
	local state = Population.new(0)
	local arrivalView = { players = 0, customers = CFG.Cap - 3, seats = 400, incoming = 3, canSeat = function()
		return true
	end }
	eq(Population.arrival(state, arrivalView, 0, CFG, rngOf(3)), nil, "no arrival into the visit's room")
	arrivalView.incoming = 0
	truthy(Population.arrival(state, arrivalView, CFG.RetryGap, CFG, rngOf(3)) ~= nil, "without it, a party comes")
end)

test("Population: starArrival takes the first waiting visit that can be seated, without waiting for room", function()
	local state = Population.new(0)
	local a = { seated = 3, itinerary = { "Hwa" }, zones = { Rooms = 1 } }
	local b = { seated = 2, itinerary = { "Hwa", "Eclipse" } }
	local asked = {}
	local view = { visits = { a, b }, canSeat = function(venue, seated, zones)
		table.insert(asked, venue .. ":" .. seated .. ":" .. (if zones then "zones" else "any"))
		return seated == 2
	end }
	eq(Population.starArrival(state, view, 0, CFG), b, "a has no table in its zones; b comes in")
	eq(table.concat(asked, " "), "Hwa:3:zones Hwa:2:any", "each asked for its seated members in its zones")
	view.canSeat = function()
		return false
	end
	eq(Population.starArrival(state, view, 1, CFG), nil, "no table for either")
	eq(state.nextStar, 1 + CFG.RetryGap, "tried again RetryGap on")
	view.canSeat = function()
		return true
	end
	eq(Population.starArrival(state, view, CFG.RetryGap, CFG), nil, "not before")
	eq(Population.starArrival(state, view, 1 + CFG.RetryGap, CFG), a, "then the first")
	eq(Population.starArrival(state, { visits = {}, canSeat = view.canSeat }, 99, CFG), nil, "none waiting")
end)

test("Seating: a celebrity's zones: only their tables, the floor of free tables kept, the zone drawn by weight", function()
	local g = groups({
		{ "Dining", "Hwa", 6 }, { "Dining", "Hwa", 6 }, { "Dining", "Hwa", 6 }, { "Dining", "Hwa", 6 },
		{ "Rooms", "Hwa", 4 }, { "Rooms", "Hwa", 4 }, { "Rooms", "Hwa", 4 },
		{ "Terrace", "Hwa", 6 }, { "Terrace", "Hwa", 6 }, { "Terrace", "Hwa", 6 },
	})
	local zones = { Rooms = 1, Terrace = 1 }
	local seen = {}
	for _ = 1, 60 do
		local c = Seating.choose(g, "Hwa", 3, CFG, RNG, zones)
		truthy(c and (c.zone == "Rooms" or c.zone == "Terrace"), "never Dining")
		seen[c.zone] = true
	end
	truthy(seen.Rooms and seen.Terrace, "both zones drawn")
	-- a zone at its floor of free tables: the other zone only
	g[5].npc, g[5].free = true, 0
	for _ = 1, 20 do
		eq(Seating.choose(g, "Hwa", 3, CFG, RNG, zones).zone, "Terrace", "Rooms keeps its two free tables")
	end
	g[8].npc, g[8].free = true, 0
	eq(Seating.choose(g, "Hwa", 3, CFG, RNG, zones), nil, "both at their floor: no seat-reserve table is taken")
	truthy(Seating.choose(g, "Hwa", 3, CFG, RNG) ~= nil, "without zones Dining still seats a party")
	eq(Seating.choose(g, "Hwa", 3, CFG, RNG, { Rooms = 0, Dining = 1 }).zone, "Dining", "a zero weight is no zone")
end)

-- ---------------------------------------------------------------- Staff
test("Staff: a server takes an order, acts, finishes, returns", function()
	local q = Service.new()
	local s = Staff.newServer("s1", { Dining = true }, 0)
	eq(Staff.update(s, q, 0, CFG), nil, "nothing to do")
	eq(s.state, "AtPost")
	Service.post(q, "Order", 7, "Dining", 1)
	Staff.update(s, q, 2, CFG)
	eq(s.state, "ToTable", "an order goes straight to the table")
	eq(Staff.goal(s), "Table")
	Staff.handle(s, "Arrived", 10, q, CFG)
	eq(s.state, "Acting")
	eq(Staff.update(s, q, 15.9, CFG), nil, "still taking the order")
	local done = Staff.update(s, q, 16, CFG)
	eq(done and done.party, 7, "finished the party's job")
	eq(done.event, "OrderTaken")
	eq(s.state, "Returning")
	eq(Staff.goal(s), "Post")
	Staff.handle(s, "Arrived", 20, q, CFG)
	eq(s.state, "AtPost")
end)

test("Staff: a carry goes by the pickup; a failed walk gives the job back", function()
	local q = Service.new()
	local a = Staff.newServer("a", { Dining = true }, 0)
	local b = Staff.newServer("b", { Dining = true }, 0)
	Service.post(q, "Carry", 3, "Dining", 0, { ticket = 1 })
	Staff.update(a, q, 1, CFG)
	eq(a.state, "ToPickup")
	eq(Staff.goal(a), "Pickup")
	Staff.handle(a, "Arrived", 5, q, CFG)
	eq(a.state, "ToTable", "tray picked up")
	Staff.handle(a, "Failed", 8, q, CFG)
	eq(a.state, "Returning")
	Staff.update(b, q, 9, CFG)
	eq(b.state, "ToPickup", "another server takes it")
	eq(b.job.party, 3)
end)

test("Staff: a cook acts at its post for the ticket's time and stays; the pass likewise", function()
	local q = Service.new()
	local cook = Staff.new("c", "Cook", { Kitchen = true }, 0)
	local pass = Staff.new("p", "Pass", { Kitchen = true }, 0)
	Service.post(q, "Plate", "t1", "Kitchen", 0, { ticket = 1, duration = 7 })
	Service.post(q, "Cook", "t2", "Kitchen", 1, { ticket = 2, duration = 30 })
	Staff.update(cook, q, 1, CFG)
	eq(cook.state, "Acting", "the cook takes the cook job, not the plate job")
	eq(cook.job.kind, "Cook")
	eq(Staff.acting(cook), "Cook")
	eq(Staff.goal(cook), nil, "it walks nowhere")
	Staff.update(pass, q, 1, CFG)
	eq(Staff.acting(pass), "Plate")
	eq(Staff.update(cook, q, 30.9, CFG), nil)
	eq(cook.state, "Acting", "still cooking: the ticket's 30 s")
	eq(Staff.update(cook, q, 31, CFG), nil, "no party event for a ticket's step")
	eq(cook.state, "AtPost", "done, at its post")
	eq(cook.job, nil)
	truthy(q.jobs[1] == nil or q.jobs[1].kind ~= "Cook", "the cook job is finished")
	Staff.update(pass, q, 8, CFG)
	eq(pass.state, "AtPost")
	eq(#q.jobs, 0)
end)

test("Staff: a cook with slots works several pans at once, each for its own time", function()
	local q = Service.new()
	local cook = Staff.new("c", "Cook", { Kitchen = true }, 0, 3)
	local walker = Staff.new("w", "Pass", { Kitchen = true }, 0, 3)
	for i = 1, 5 do
		Service.post(q, "Cook", "t" .. i, "Kitchen", i, { ticket = i, duration = 10 * i })
	end
	Staff.update(cook, q, 6, CFG)
	eq(#cook.acts, 3, "three pans, the slots")
	eq(cook.state, "Acting")
	eq(#Service.open(q, { Kitchen = true }), 2, "two left open for another cook")
	Staff.update(cook, q, 15.9, CFG)
	eq(#cook.acts, 3, "the first pan has 10 s from 6")
	Staff.update(cook, q, 16, CFG)
	-- the first (10 s) ended at 16, and the same call took the next open ticket
	eq(#cook.acts, 3)
	eq(#Service.open(q, { Kitchen = true }), 1)
	Staff.update(cook, q, 26, CFG)
	Staff.update(cook, q, 36, CFG)
	Staff.update(cook, q, 56, CFG)
	Staff.update(cook, q, 80, CFG)
	eq(#cook.acts, 0)
	eq(cook.state, "AtPost", "all five done")
	eq(#q.jobs, 0)
	-- a ticket dropped mid-pan frees its slot at once
	Service.post(q, "Cook", "x", "Kitchen", 90, { ticket = 9, duration = 50 })
	Staff.update(cook, q, 90, CFG)
	eq(#cook.acts, 1)
	Service.dropTicket(q, 9)
	Staff.update(cook, q, 91, CFG)
	eq(#cook.acts, 0, "the pan is let go")
	eq(cook.state, "AtPost")
	-- a worker with its hands full of pans takes no job that walks it away; Lift is not a Cook's anyway, a Pass's
	Service.post(q, "Plate", "p", "Kitchen", 100, { ticket = 10, duration = 20 })
	Service.post(q, "Lift", "p2", "Kitchen", 101, { ticket = 11 })
	Staff.update(walker, q, 102, CFG)
	eq(#walker.acts, 1, "the pass plates first, the oldest")
	Staff.update(walker, q, 103, CFG)
	eq(walker.state, "Acting", "and does not walk off to the lift mid-plate")
	eq(q.jobs[2].staff, nil)
	Staff.update(walker, q, 122, CFG)
	eq(walker.state, "ToLift", "free: it takes the lift")
end)

test("Staff: a server with two trays takes a second ready Carry of the same area at the pickup, serves both", function()
	local q = Service.new()
	local s = Staff.new("s", "Server", { Dining = true, Terrace = true }, 0, nil, 2)
	local a = Service.post(q, "Carry", "t1", "Dining", 0, { ticket = 1 })
	local other = Service.post(q, "Carry", "t2", "Terrace", 1, { ticket = 2 })
	local b = Service.post(q, "Carry", "t3", "Dining", 2, { ticket = 3 })
	local c = Service.post(q, "Carry", "t4", "Dining", 3, { ticket = 4 })
	Staff.update(s, q, 5, CFG)
	eq(s.job, a, "the oldest first")
	eq(#s.carry, 1, "one tray until it is at the pickup")
	Staff.handle(s, "Arrived", 8, q, CFG)
	eq(s.state, "ToTable")
	eq(#s.carry, 2, "two trays")
	eq(b.staff, "s", "the second Dining tray, not the Terrace one")
	eq(other.staff, nil)
	eq(c.staff, nil, "no third")
	Staff.aim(s, b)
	eq(s.job, b, "the runtime serves the nearer table first")
	Staff.handle(s, "Arrived", 12, q, CFG)
	eq(s.state, "Acting")
	eq(Staff.update(s, q, 12 + CFG.ActTime.Carry, CFG), nil)
	eq(b.done, true, "finished as it is served")
	eq(a.done, false)
	eq(s.state, "ToTable", "on to the other table, not back to the post")
	eq(s.job, a)
	Staff.handle(s, "Arrived", 20, q, CFG)
	Staff.update(s, q, 20 + CFG.ActTime.Carry, CFG)
	eq(a.done, true)
	eq(s.state, "Returning")
	eq(#s.carry, 0)
	-- one tray per trip when it carries one
	local q1 = Service.new()
	local one = Staff.newServer("one", { Dining = true }, 0)
	Service.post(q1, "Carry", "t1", "Dining", 0, { ticket = 1 })
	local second = Service.post(q1, "Carry", "t2", "Dining", 0, { ticket = 2 })
	Staff.update(one, q1, 1, CFG)
	Staff.handle(one, "Arrived", 2, q1, CFG)
	eq(#one.carry, 1)
	eq(second.staff, nil)
end)

test("Staff: of two trays a table it cannot reach gives only its tray back; a dropped ticket is skipped", function()
	local q = Service.new()
	local s = Staff.new("s", "Server", { Dining = true }, 0, nil, 2)
	local a = Service.post(q, "Carry", "t1", "Dining", 0, { ticket = 1 })
	local b = Service.post(q, "Carry", "t2", "Dining", 0, { ticket = 2 })
	Staff.update(s, q, 1, CFG)
	Staff.handle(s, "Arrived", 2, q, CFG)
	eq(s.job, a)
	Staff.handle(s, "Failed", 5, q, CFG)
	eq(a.staff, nil, "the unreachable tray is open again")
	eq(s.state, "ToTable")
	eq(s.job, b, "the other table is still served")
	eq(#s.carry, 1)
	-- the second tray's ticket is dropped on the way to the first
	local q2 = Service.new()
	local t = Staff.new("t", "Server", { Dining = true }, 0, nil, 2)
	local c = Service.post(q2, "Carry", "t1", "Dining", 0, { ticket = 1 })
	Service.post(q2, "Carry", "t2", "Dining", 0, { ticket = 2 })
	Staff.update(t, q2, 1, CFG)
	Staff.handle(t, "Arrived", 2, q2, CFG)
	Service.dropTicket(q2, 2)
	Staff.update(t, q2, 3, CFG)
	eq(#t.carry, 1)
	eq(t.job, c, "still walking to the first")
	-- the first is dropped: on to the second if there is one, else back
	Service.dropTicket(q2, 1)
	Staff.update(t, q2, 4, CFG)
	eq(t.state, "Returning")
end)

test("Staff: the pass loads the lift: a walk to it, the act time, back; a failed walk gives the job back", function()
	local q = Service.new()
	local a = Staff.new("a", "Pass", { Kitchen = true }, 0)
	local b = Staff.new("b", "Pass", { Kitchen = true }, 0)
	local job = Service.post(q, "Lift", "t", "Kitchen", 0, { ticket = 1 })
	Staff.update(a, q, 1, CFG)
	eq(a.state, "ToLift")
	eq(Staff.goal(a), "Lift")
	Staff.handle(a, "Failed", 5, q, CFG)
	eq(a.state, "Returning")
	eq(job.staff, nil, "back open")
	Staff.update(b, q, 6, CFG)
	Staff.handle(b, "Arrived", 9, q, CFG)
	eq(b.state, "Acting", "loads on arrival, no table")
	Staff.update(b, q, 9 + CFG.ActTime.Lift, CFG)
	eq(b.state, "Returning")
	eq(job.done, true)
end)

test("Staff: a worker takes only jobs its role may; a ticket dropped on the way is abandoned", function()
	local q = Service.new()
	local srv = Staff.newServer("s", { Dining = true, Kitchen = true }, 0)
	Service.post(q, "Cook", "t", "Kitchen", 0, { ticket = 1 })
	Staff.update(srv, q, 1, CFG)
	eq(srv.state, "AtPost", "a server does not cook")
	Service.post(q, "Carry", "t", "Dining", 1, { ticket = 2 })
	Staff.update(srv, q, 2, CFG)
	eq(srv.state, "ToPickup")
	Service.dropTicket(q, 2)
	Staff.update(srv, q, 3, CFG)
	eq(srv.state, "Returning", "the tray's ticket is gone")
end)

test("Staff: a job whose party moved on is abandoned on the way", function()
	local q = Service.new()
	local s = Staff.newServer("s", { Rooms = true }, 0)
	Service.post(q, "Bill", 4, "Rooms", 0)
	Staff.update(s, q, 0, CFG)
	Service.drop(q, 4)
	Staff.update(s, q, 1, CFG)
	eq(s.state, "Returning")
	eq(s.job, nil)
	eq(Staff.handle(s, "Arrived", 1, q, CFG), true)
	eq(s.state, "AtPost")
	eq(Staff.handle(s, "Arrived", 2, q, CFG), false, "an arrival at the post means nothing")
end)

test("Staff: the host greets arrivals in turn", function()
	local h = Staff.newHost(0)
	Staff.arrive(h, "p1", 1)
	Staff.arrive(h, "p1", 1)
	Staff.arrive(h, "player", nil)
	Staff.arrive(h, "p2", 2)
	eq(#h.queue, 3, "no double entries")
	eq(Staff.updateHost(h, 0, CFG), nil, "starts the first greeting")
	eq(h.state, "Greeting")
	Staff.arrive(h, "p1", 1)
	eq(#h.queue, 2, "the one being greeted is not queued again")
	local g = Staff.updateHost(h, 3, CFG)
	eq(g and g.party, 1, "greeted after GreetTime")
	Staff.leave(h, "player")
	Staff.updateHost(h, 3, CFG)
	eq(h.current.key, "p2", "a player who walked on is skipped")
end)

test("Population: parties already going count against what is asked, so no repeat evictions", function()
	local function party(id, size, state, since, zone, early)
		return { id = id, size = size, state = state, since = since, early = early or false, zone = zone }
	end
	local ps = {
		party(1, 2, "Pay", 10, "Dining", true), -- sent home last pass: paying, still at its table
		party(2, 4, "Stay", 20, "Dining"),
		party(3, 4, "Stay", 30, "Rooms"),
	}
	local view = { players = 1, customers = CFG.Cap, seats = 400, canSeat = function()
		return true
	end, zoneOf = function(p)
		return p.zone
	end }
	-- one player: the ceiling is one under Cap, one over; the zone is one table short
	eq(#Population.leavers(ps, view, { Dining = 1 }, CFG), 0, "the paying party covers both: nobody else goes")
	ps[1].state = "Leave" -- paid: its table is free again, but its guests are still in the house
	eq(#Population.leavers(ps, view, {}, CFG), 0, "its guests still cover the excess while it walks out")
	local out = Population.leavers(ps, view, { Dining = 1 }, CFG)
	eq(#out, 1, "a zone still short after it paid sends one more")
	eq(out[1].id, 2)
	view.customers = CFG.Cap + 5 -- six over: the leaving pair covers two, so four more guests go
	out = Population.leavers(ps, view, {}, CFG)
	eq(#out, 1, "one party of four covers the rest")
end)

-- ---------------------------------------------------------------- Claims
test("Claims: one holder per key, release and releaseAll", function()
	Claims.reset()
	local a, b = {}, {}
	truthy(Claims.claim("Pit:1", a), "a claims")
	truthy(Claims.claim("Pit:1", a), "a again is fine")
	eq(Claims.claim("Pit:1", b), false, "b can't")
	Claims.release("Pit:1", b)
	eq(Claims.owner("Pit:1"), a, "b can't release a's")
	Claims.claim("Seat", a)
	eq(#Claims.held(a), 2)
	Claims.releaseAll(a)
	truthy(Claims.isFree("Pit:1") and Claims.isFree("Seat"), "all freed")
	Claims.claim("Pit:2", b)
	Claims.release("Pit:2")
	truthy(Claims.isFree("Pit:2"), "release without an owner frees it")
end)

-- ---------------------------------------------------------------- SeatMemo
-- a stand-in seat (its CFrame and Size as plain values) and a find that counts its calls
local function memoSeat()
	return { CFrame = "cf A", Size = "size A" }
end

local function counted(value)
	local f = { calls = 0 }
	function f.find()
		f.calls += 1
		return value
	end
	return f
end

test("SeatMemo: found on the first call, kept on the next; per key and per cfg", function()
	local memo, seat, cfg, other = SeatMemo.new(), memoSeat(), {}, {}
	local f = counted("floor")
	local v, kept = SeatMemo.get(memo, seat, cfg, "1,0,0", f.find)
	eq(v, "floor", "first value")
	eq(kept, false, "first call kept")
	v, kept = SeatMemo.get(memo, seat, cfg, "1,0,0", f.find)
	eq(v, "floor", "second value")
	eq(kept, true, "second call kept")
	eq(f.calls, 1, "finds after a miss and a hit")
	SeatMemo.get(memo, seat, cfg, "-1,0,0", f.find)
	SeatMemo.get(memo, seat, other, "1,0,0", f.find)
	eq(f.calls, 3, "finds after another key and another cfg")
end)

test("SeatMemo: a nil value is kept too", function()
	local memo, seat, cfg = SeatMemo.new(), memoSeat(), {}
	local f = counted(nil)
	eq(SeatMemo.get(memo, seat, cfg, "k", f.find), nil, "first value")
	local v, kept = SeatMemo.get(memo, seat, cfg, "k", f.find)
	eq(v, nil, "second value")
	eq(kept, true, "second call kept")
	eq(f.calls, 1, "finds")
end)

test("SeatMemo: a moved or resized seat's values are found again, every key", function()
	local memo, seat, cfg = SeatMemo.new(), memoSeat(), {}
	local a, b = counted("a"), counted("b")
	SeatMemo.get(memo, seat, cfg, "a", a.find)
	SeatMemo.get(memo, seat, cfg, "b", b.find)
	seat.CFrame = "cf B"
	local _, kept = SeatMemo.get(memo, seat, cfg, "a", a.find)
	eq(kept, false, "kept after a move")
	SeatMemo.get(memo, seat, cfg, "b", b.find)
	eq(a.calls, 2, "a's finds after a move")
	eq(b.calls, 2, "b's finds after a move")
	SeatMemo.get(memo, seat, cfg, "a", a.find)
	eq(a.calls, 2, "a's finds once moved and kept")
	seat.Size = "size B"
	SeatMemo.get(memo, seat, cfg, "a", a.find)
	eq(a.calls, 3, "a's finds after a resize")
end)

test("SeatMemo: a new seat in the same place (a swapped-in Building's) is found afresh; its seats are weak keys", function()
	local memo, cfg = SeatMemo.new(), {}
	local f = counted("floor")
	SeatMemo.get(memo, memoSeat(), cfg, "k", f.find)
	SeatMemo.get(memo, memoSeat(), cfg, "k", f.find)
	eq(f.calls, 2, "finds for two seats alike")
	eq(getmetatable(memo).__mode, "k", "the memo's mode")
end)

-- ---------------------------------------------------------------- NpcBody.gait
local GAIT = { MovingSpeed = 0.5, WalkStride = 6, RunStride = 12, RunSpeed = 9 }

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("NpcBody.gait: idle at MovingSpeed or under, at its own rate", function()
	for _, speed in { 0, 0.3, GAIT.MovingSpeed } do
		local name, rate = NpcBody.gait(speed, 1, true, GAIT)
		eq(name, "Idle", "track at " .. speed)
		eq(rate, 1, "rate at " .. speed)
	end
end)

test("NpcBody.gait: a walking pace walks, at the rate its stride matches", function()
	local name, rate = NpcBody.gait(6, 1, true, GAIT)
	eq(name, "Walk", "track")
	near(rate, 1, "rate at the walk's stride")
	name, rate = NpcBody.gait(3, 1, true, GAIT)
	eq(name, "Walk", "track at a drift")
	near(rate, 0.5, "rate at half the stride")
	name, rate = NpcBody.gait(GAIT.RunSpeed, 1, true, GAIT)
	eq(name, "Walk", "track at RunSpeed itself")
	near(rate, 1.5, "rate at RunSpeed")
end)

test("NpcBody.gait: the run only above RunSpeed, and only when the rig has one", function()
	local name, rate = NpcBody.gait(12, 1, true, GAIT)
	eq(name, "Run", "track")
	near(rate, 1, "rate at the run's stride")
	name, rate = NpcBody.gait(12, 1, false, GAIT)
	eq(name, "Walk", "track with no run")
	near(rate, 2, "the walk's rate with no run")
end)

test("NpcBody.gait: a taller rig strides further, so its rate and run threshold scale with it", function()
	local name, rate = NpcBody.gait(7.2, 1.2, true, GAIT)
	eq(name, "Walk", "track")
	near(rate, 1, "rate at the walk's stride times the height scale")
	name = NpcBody.gait(10, 1.2, true, GAIT)
	eq(name, "Walk", "over RunSpeed but under it times the height scale")
	name, rate = NpcBody.gait(14.4, 1.2, true, GAIT)
	eq(name, "Run", "track")
	near(rate, 1, "rate at the run's stride times the height scale")
end)

-- ---------------------------------------------------------------- NpcBody.setWalk and walkSpeed
-- with the switch off (Kit.Npc.ClientAnim's default): the server plays the tracks, as these fakes log
NpcAnimSlots.useSwitch(function(): boolean
	return false
end)
-- a fake track that logs its plays and stops; a fake body entered with its default walk (id 1) and a loop (id 2)
-- already loaded, so setWalk swaps without loading
local function fakeTrack(log: { string }, name: string)
	return {
		Play = function()
			table.insert(log, "play " .. name)
		end,
		Stop = function()
			table.insert(log, "stop " .. name)
		end,
	}
end

local function fakeBody(log: { string })
	local default, loop = fakeTrack(log, "default"), fakeTrack(log, "loop")
	local npc = {
		cfg = { Fade = 0, Default = { Walk = 1 } },
		baseTracks = { Walk = default },
		walkTracks = { [1] = default, [2] = loop },
		humanoid = { WalkSpeed = 8 },
	}
	return npc, default, loop
end

test("NpcBody.setWalk: swaps the Walk track, handing over at once only while it walks", function()
	local log = {}
	local npc, default, loop = fakeBody(log)
	npc.base = NpcBody.Track.Idle
	eq(NpcBody.setWalk(npc, 2), true, "loaded")
	eq(npc.baseTracks.Walk, loop, "the loop is the walk")
	eq(#log, 0, "nothing plays while it stands")
	npc.base = NpcBody.Track.Walk
	eq(NpcBody.setWalk(npc, nil), true, "back to the default")
	eq(npc.baseTracks.Walk, default, "the default is the walk")
	eq(table.concat(log, ", "), "stop loop, play default", "walking: handed over at once")
	eq(NpcBody.setWalk(npc, nil), true, "again")
	eq(#log, 2, "the same walk again changes nothing")
end)

test("NpcBody.setWalk: kept for enter before it; false when the loop does not load", function()
	local npc = { cfg = { Default = { Walk = 1 } }, baseTracks = {} }
	eq(NpcBody.setWalk(npc, 2), true, "before enter")
	eq(npc.walkId, 2, "kept for enter")
	local log = {}
	local entered, default = fakeBody(log)
	eq(NpcBody.setWalk(entered, 0), false, "id 0 has no track")
	eq(entered.baseTracks.Walk, default, "the walk stays")
end)

test("NpcBody.walkSpeed: the body's own speed once set, else the fallback", function()
	local npc = fakeBody({})
	eq(NpcBody.walkSpeed(npc, 8), 8, "none set: the fallback")
	NpcBody.setWalkSpeed(npc, 7)
	eq(npc.humanoid.WalkSpeed, 7, "set as its WalkSpeed")
	eq(NpcBody.walkSpeed(npc, 8), 7, "its own speed over the fallback")
end)

test("NpcBody.facing: toward straight over feet gives an unturned CFrame, never lookAt's NaN", function()
	-- stand-ins for Roblox's Vector3 (equal by value) and CFrame (lookAt NaN from a point to itself, as Roblox's is)
	local V = {}
	V.__index = V
	V.__eq = function(a, b)
		return a.X == b.X and a.Y == b.Y and a.Z == b.Z
	end
	local function v3(x, y, z)
		return setmetatable({ X = x, Y = y, Z = z }, V)
	end
	local stubs = {
		Vector3 = { new = v3 },
		CFrame = {
			new = function(p)
				return { at = p, look = v3(0, 0, -1) }
			end,
			lookAt = function(p, t)
				local d = v3(t.X - p.X, t.Y - p.Y, t.Z - p.Z)
				local len = math.sqrt(d.X * d.X + d.Y * d.Y + d.Z * d.Z)
				return { at = p, look = v3(d.X / len, d.Y / len, d.Z / len) }
			end,
		},
	}
	local env = getfenv(NpcBody.facing)
	local saved = { Vector3 = rawget(env, "Vector3"), CFrame = rawget(env, "CFrame") }
	env.Vector3, env.CFrame = stubs.Vector3, stubs.CFrame
	local ok, err = pcall(function()
		local feet = v3(10, 2, 30)
		local cf = NpcBody.facing(feet, v3(10, 5, 30)) -- a seat's middle straight over its base
		truthy(cf.look.X == cf.look.X and cf.look.Z == cf.look.Z, "NaN facing straight over feet")
		eq(cf.at, feet, "not at feet")
		cf = NpcBody.facing(feet, v3(10, 9, 40)) -- toward a point off to the side: looks along the floor at it
		eq(cf.look, v3(0, 0, 1), "not looking along the floor toward the point")
	end)
	env.Vector3, env.CFrame = saved.Vector3, saved.CFrame
	if not ok then
		error(err, 0)
	end
end)

-- ---------------------------------------------------------------- an evening, simulated
-- The pure modules together over three hours of server time at 1 s steps: parties arrive, are seated by Seating,
-- order and are served through Service, Kitchen and the staff (servers, two cooks and the pass; the lower floor's
-- trays ride the service lift), and leave; players arrive in the second hour, take tables and order from them. The
-- runtime's walking is stood in for by fixed walk times, with a share of failed walks. Checks: no party is stuck
-- (every party reaches Gone within a bound of its expected time), no ticket is older than the bound and the
-- fallback timer of Wait never fires, customers never exceed the ceiling, and each zone's floor of free tables is
-- restored within a bound after players take tables.
local function evening(PLAYER_ORDERERS: number, fullLoad: boolean)
	local r = rngOf(2024)
	local cfg = CFG
	local spec = {}
	for _ = 1, 26 do
		table.insert(spec, { "Dining", "Hwa", 6 })
	end
	for _ = 1, 8 do
		table.insert(spec, { "Rooms", "Hwa", 4 })
	end
	for _ = 1, 8 do
		table.insert(spec, { "Communal", "Hwa", 4 })
	end
	for _ = 1, 14 do
		table.insert(spec, { "Umbra", "Umbra", 4 })
	end
	for _ = 1, 10 do
		table.insert(spec, { "Club", "Eclipse", 4 })
	end
	local g = groups(spec)
	local seats = 0
	for _, x in g do
		seats += x.capacity
	end
	local WALK, FAIL = 15, 0.1
	-- the players who order: the first PLAYER_ORDERERS tables, each a round every PLAYER_ROUND seconds (a round of meat
	-- takes that long to eat). The first 26 tables are the main floor's dining, the rest the lower floor's
	local PLAYER_ROUND = 480
	local pop, q = Population.new(0), Service.new()
	local kitchen = Kitchen.new(q, KCFG)
	local LOWER = { Rooms = true, Communal = true, Umbra = true } -- the lower floor's zones: their trays ride the lift
	local parties, tableOf, nextId = {}, {}, 0
	-- staff through Staff, as the roster has them: six servers on the main floor's dining, four on the lower floor's
	-- zones, two cooks and the pass in the kitchen, and the host; a walk takes STAFF_WALK
	local STAFF_WALK, KITCHEN_WALK = 10, 4 -- the cooks and the pass walk a few studs to the service lift beside the kitchen
	local servers, serverWalk = {}, {}
	for i = 1, 6 do
		-- the first two main servers are runners too: they cover the kitchen zone, where only the lift is a job they
		-- may take
		table.insert(servers, Staff.new(i, "Server", if i <= 2 then { Dining = true, Kitchen = true } else { Dining = true },
			0, nil, KCFG.CarryTrays))
	end
	for i = 1, 4 do
		table.insert(servers, Staff.new(10 + i, "Server", { Rooms = true, Communal = true, Umbra = true }, 0, nil,
			KCFG.CarryTrays))
	end
	table.insert(servers, Staff.new(20, "Cook", { Kitchen = true }, 0, KCFG.Slots.Cook))
	table.insert(servers, Staff.new(21, "Cook", { Kitchen = true }, 0, KCFG.Slots.Cook))
	table.insert(servers, Staff.new(22, "Pass", { Kitchen = true }, 0, KCFG.Slots.Pass))
	local host = Staff.newHost(0)
	local players, playerTables = 0, {}
	local worstStuck, maxCustomers, worstFloorGap = 0, 0, 0
	local floorBrokenSince = {}
	local gone = 0
	local timedOut, events, foodTimedOut = 0, 0, 0
	-- tickets: the oldest served (seconds from print to table) for parties' and for players', the longest rail and
	-- the most tickets held at a cap, the trays that rode the lift
	local worstNpcTicket, worstPlayerTicket, longestRail, mostHeld, lifted, trays = 0, 0, 0, 0, 0, 0
	local playerKey, playerOrdered = {}, {}
	local meatAges, fastAges = {}, {} -- seconds from print to table of the NPCs' cooked and fast tickets
	local overSince, worstOver = nil, 0

	local function customers()
		local n = 0
		for _, p in parties do
			if p.state ~= "Gone" then
				n += p.size
			end
		end
		return n
	end
	local function freeTable(p)
		local t = tableOf[p]
		if t then
			t.npc, t.free = false, t.capacity
			tableOf[p] = nil
		end
	end
	local walking = {} -- party -> time its walk ends

	for now = 0, 3 * 3600 do
		-- players: one every 90 s in the second hour (40 in all), each taking a free HWA table, so the floors break
		if now >= 3600 and now < 7200 and now % 90 == 0 then
			players += 1
			for _, t in g do
				if t.venue == "Hwa" and t.free == t.capacity and not t.npc and not t.player then
					t.player, t.free = true, t.capacity - 1
					table.insert(playerTables, t)
					playerOrdered[t] = now - PLAYER_ROUND
					break
				end
			end
		end
		-- the ordering players ask for a drink and a meat set from their table on sitting down and again each round, as
		-- the cap allows
		for i, t in playerTables do
			if i <= PLAYER_ORDERERS and now - playerOrdered[t] >= PLAYER_ROUND then
				playerOrdered[t] = now
				playerKey[t] = playerKey[t] or "player" .. i
				Kitchen.order(kitchen, { owner = playerKey[t], key = t, zone = t.zone, floor = LOWER[t.zone] and "Lower"
					or nil, items = { Drink = 1, MeatSet = 1 }, isPlayer = true }, now)
			end
		end
		-- arrivals
		local view = { players = players, customers = customers(), seats = seats, canSeat = function(venue, size)
			return Seating.choose(g, venue, size, cfg, r) ~= nil
		end, zoneOf = function(p)
			return tableOf[p] and tableOf[p].zone
		end }
		local a = Population.arrival(pop, view, now, cfg, r, now == 0)
		if a then
			nextId += 1
			local p = Machine.new(nextId, a.size, a.itinerary, now, cfg)
			p.born = now
			table.insert(parties, p)
			walking[p] = now + WALK
		end
		-- early leavers
		for _, p in Population.leavers(parties, view, Seating.evictions(g, cfg), cfg) do
			Machine.handle(p, "Leave", now, cfg, r)
		end
		-- the staff: a walk ends after STAFF_WALK (a share fail); a finished job moves its party on
		for _, sv in servers do
			local goal = Staff.goal(sv)
			if goal and not serverWalk[sv] then
				serverWalk[sv] = now + (if sv.role == "Server" then STAFF_WALK else KITCHEN_WALK)
			elseif goal and now >= serverWalk[sv] then
				serverWalk[sv] = nil
				Staff.handle(sv, r:NextNumber() < FAIL and "Failed" or "Arrived", now, q, cfg)
			end
			local done = Staff.update(sv, q, now, cfg)
			if done and parties[done.party] and Machine.handle(parties[done.party], done.event, now, cfg, r) then
				events += 1
			end
		end
		-- the kitchen: tickets move on by the finished jobs; a party's last tray ends its wait
		for _, d in Kitchen.update(kitchen, now) do
			trays += 1
			if d.lift then
				lifted += 1
			end
			if d.isPlayer then
				worstPlayerTicket = math.max(worstPlayerTicket, now - d.born)
			else
				worstNpcTicket = math.max(worstNpcTicket, now - d.born)
				table.insert(if d.items.Drink or d.items.Banchan then fastAges else meatAges, now - d.born)
			end
			if d.complete and parties[d.owner] and Machine.handle(parties[d.owner], "Served", now, cfg, r) then
				events += 1
			end
		end
		do
			local counts = Kitchen.counts(kitchen)
			longestRail = math.max(longestRail, #Kitchen.rail(kitchen))
			mostHeld = math.max(mostHeld, counts.Held)
		end
		-- the host
		local greeted = Staff.updateHost(host, now, cfg)
		if greeted and parties[greeted.party] then
			Machine.handle(parties[greeted.party], "Greeted", now, cfg, r)
		end
		-- parties
		for _, p in parties do
			-- the state the harness last acted on: early leavers changed state outside this loop
			local before = p.seen or "Arrive"
			if p.state == "Arrive" or p.state == "ToSeats" or p.state == "Leave" then
				if walking[p] and now >= walking[p] then
					walking[p] = nil
					local failed = r:NextNumber() < FAIL
					if p.state == "ToSeats" and failed then
						freeTable(p)
					end
					Machine.handle(p, failed and p.state ~= "Leave" and p.state ~= "Arrive" and "Failed" or "Arrived",
						now, cfg, r)
				end
			elseif p.state == "Greet" then
				Staff.arrive(host, p.id, p.id)
				Machine.tick(p, now, cfg, r)
			elseif p.state == "Seek" then
				freeTable(p)
				local t = Seating.choose(g, Machine.venue(p), p.size, cfg, r)
				if t then
					t.npc, t.free = true, 0
					tableOf[p] = t
					Machine.handle(p, "Found", now, cfg, r)
				else
					Machine.handle(p, "NoSeats", now, cfg, r)
				end
			else
				local was = p.state
				local waiting = was == "Order" or was == "Wait" or was == "Pay"
				if Machine.tick(p, now, cfg, r) and waiting then
					timedOut += 1
					if was == "Wait" then
						foodTimedOut += 1
					end
				end
			end
			if p.state ~= before then
				p.seen = p.state
				if before == "Greet" then
					Staff.leave(host, p.id)
				end
				Service.drop(q, p.id)
				local kind = Service.JOB[p.state]
				if kind and tableOf[p] then
					Service.post(q, kind, p.id, tableOf[p].zone, now)
				end
				-- the order goes to the kitchen on entering Wait (by the server's OrderTaken or the order timer); a
				-- party that has paid or left takes its tickets with it
				if p.state == "Wait" and tableOf[p] then
					local zone = tableOf[p].zone
					Kitchen.order(kitchen, { owner = p.id, key = tableOf[p], zone = zone, floor = LOWER[zone] and "Lower"
						or nil, items = Kitchen.partyOrder(KCFG, p.size, r) }, now)
				elseif p.state ~= "Stay" then
					Kitchen.drop(kitchen, p.id)
				end
				if p.state == "ToSeats" or p.state == "Leave" then
					walking[p] = now + WALK
				end
				if p.state == "Leave" then
					freeTable(p)
				end
				if p.state == "Gone" then
					gone += 1
					-- the longest any party may take: walks, waits and the longest stays of two legs
					local bound = 2 * (600 + cfg.GreetWait + cfg.OrderWait + cfg.FoodWait + cfg.PayWait)
						+ (2 * cfg.SeekTries + 2) * WALK
					worstStuck = math.max(worstStuck, (now - p.born) / bound)
				end
			end
		end
		-- the ceiling falls as players arrive; parties over it pay and walk out, so an overshoot lasts at most a
		-- bill and a walk
		maxCustomers = math.max(maxCustomers, customers())
		if customers() > Population.customersMax(players, seats, cfg) + cfg.PartyMax then
			overSince = overSince or now
			worstOver = math.max(worstOver, now - overSince)
		else
			overSince = nil
		end
		-- floors: a broken floor is mended within a stay's worth of time (parties pay and walk out)
		for zone, s in Seating.stats(g) do
			if s.freeTables < Seating.required(s.tables, cfg) and s.npcTables > 0 then
				floorBrokenSince[zone] = floorBrokenSince[zone] or now
				worstFloorGap = math.max(worstFloorGap, now - floorBrokenSince[zone])
			else
				floorBrokenSince[zone] = nil
			end
		end
	end
	-- every party still in the house is within its bound
	for _, p in parties do
		if p.state ~= "Gone" then
			local bound = 2 * (600 + cfg.GreetWait + cfg.OrderWait + cfg.FoodWait + cfg.PayWait)
				+ (2 * cfg.SeekTries + 2) * WALK
			truthy((3 * 3600 - p.born) <= bound, "party " .. p.id .. " stuck in " .. p.state)
		end
	end
	print(string.format("      parties %d, gone %d, peak customers %d, worst party time %.2f of its bound, "
		.. "worst broken floor %d s, served by staff %d, timed out %d, longest over the ceiling %d s, customers at the "
		.. "end %d with %d players", nextId, gone, maxCustomers, worstStuck, worstFloorGap, events, timedOut, worstOver,
		customers(), players))
	local function median(list: { number }): number
		table.sort(list)
		return list[math.ceil(#list / 2)] or 0
	end
	-- tickets still on the rail at the end are within the bound too: nothing is stuck there
	local oldestLive = 0
	for _, t in kitchen.tickets do
		oldestLive = math.max(oldestLive, 3 * 3600 - t.born)
	end
	print(string.format("      trays %d (%d by the lift), median print to table: cooked %d s, fast %d s; slowest NPC ticket "
		.. "%d s, slowest player ticket %d s, oldest ticket left %d s, longest rail %d, most held at a cap %d, food "
		.. "fallbacks %d", trays, lifted, median(meatAges), median(fastAges), worstNpcTicket, worstPlayerTicket,
		oldestLive, longestRail, mostHeld, foodTimedOut))
	truthy(worstOver <= cfg.PayWait + 2 * WALK, "over the ceiling for longer than a bill and a walk: " .. worstOver)
	truthy(events > 10 * timedOut, "the servers, not the timers, serve nearly every party")
	truthy(worstStuck <= 1, "a party took longer than its bound")
	truthy(maxCustomers >= 30, "the house fills to the 30s: " .. maxCustomers)
	truthy(worstFloorGap > 0, "the players broke a floor, so the mending was tested")
	truthy(worstFloorGap <= cfg.PayWait + 1, "a broken floor mended within a bill's wait: " .. worstFloorGap)
	-- the kitchen: the rail drains. A normal ticket reaches its table well inside the Wait fallback (which then never
	-- fires), whoever ordered it, and none is left older than that; a cooked ticket comes in about decision 13's
	-- minute or two, a drink or banchan well before
	truthy(trays > 300 and lifted > 50, "the kitchen served trays, the lift among them: " .. trays .. ", " .. lifted)
	truthy(worstPlayerTicket < cfg.FoodWait, "a player's ticket took longer than FoodWait")
	truthy(oldestLive < cfg.FoodWait, "a ticket left on the rail past FoodWait: " .. oldestLive)
	truthy(median(meatAges) >= 45 and median(meatAges) <= 150, "cooked tickets about a minute or two: " .. median(meatAges))
	truthy(median(fastAges) < median(meatAges) and median(fastAges) <= 90, "drinks and banchan fast: " .. median(fastAges))
	if fullLoad then
		-- every player table ordering: the players' trays always go first, yet with four lower servers no NPC party
		-- waits for the fallback, and the rail stays within a few tickets' worth (growth without bound reached
		-- over a hundred)
		truthy(foodTimedOut == 0, "a party waited for the Wait fallback: " .. foodTimedOut)
		truthy(longestRail <= 30, "the rail grew: " .. longestRail)
	else
		truthy(foodTimedOut == 0, "a party waited for the Wait fallback: " .. foodTimedOut)
		truthy(worstNpcTicket < cfg.FoodWait, "a ticket took longer than FoodWait")
	end
end

test("Evening: three hours, no party stuck, ceiling and floors hold, the kitchen drains", function()
	evening(32, false)
end)

test("Evening at full player load: all forty player tables order, and the rail still drains", function()
	evening(40, true)
end)

-- ---------------------------------------------------------------- NpcWalk.count and NpcWalk.choose
test("NpcWalk.count: the total and, for a body with a group, <name>_<group>; none for a body without", function()
	local stats = NpcWalk.stats
	for _, name in { "walkTicks", "slowTicks", "stuck", "noPath" } do
		local before, street = stats[name], stats[name .. "_street"] or 0
		NpcWalk.count(name, "street")
		NpcWalk.count(name, "street")
		NpcWalk.count(name, nil)
		eq(stats[name], before + 3, name .. " total")
		eq(stats[name .. "_street"], street + 2, name .. "_street")
	end
	for _, group in { "club", "house", "staff" } do
		NpcWalk.count("slowTicks", group)
		eq(stats["slowTicks_" .. group] ~= nil, true, "slowTicks_" .. group .. " made on first count")
	end
	local function keys(): number
		local n = 0
		for _ in stats do
			n += 1
		end
		return n
	end
	local n = keys()
	NpcWalk.count("walkTicks", nil)
	eq(keys(), n, "no new key for a body without a group")
end)

-- The VIP stool at Plan.VIP_RAIL_STOOLS' 202.5, y 121 (a seat part half 0.8, ApproachGap 1.5, so its approaches 2.3 off;
-- the stool's footprint STOOL_HALF 1.1): the rail's east run from x 206, the rail table from y 124, the stool at 198.5 to
-- the west. wayOut's box for the east side meets the rail and the back's is clear, so choose takes the back first
test("NpcWalk.wayOut: an approach's agent room is measured outward from it, off the seat", function()
	local RADIUS, solids = 2, { { 201.4, 119.9, 203.6, 122.1 }, { 197.4, 119.9, 199.6, 122.1 }, { 206, 82, 207.2, 127.2 } }
	table.insert(solids, { 196, 124, 205, 126 })
	local function clear(x: number, y: number, side: number): boolean
		local h = side / 2
		for _, r in solids do
			if x + h > r[1] and x - h < r[3] and y + h > r[2] and y - h < r[4] then
				return false
			end
		end
		return true
	end
	-- plan offsets as x, z: only their lengths and directions matter here
	local function room(ox: number, oy: number): number
		local x, y = 202.5 + ox, 121 + oy
		if not clear(x, y, 2) then
			return 0
		end
		local wx, wy = NpcWalk.wayOut(ox, oy, RADIUS)
		return if clear(x + wx, y + wy, 2 * RADIUS) then 2 else 1
	end
	local rooms = { front = room(0, 2.3), right = room(2.3, 0), left = room(-2.3, 0), back = room(0, -2.3) }
	eq(rooms.front, 0, "under the rail table")
	eq(rooms.right, 1, "the pocket against the rail: a body's room")
	eq(rooms.left, 0, "against the next stool")
	eq(rooms.back, 2, "the aisle: the path agent's room")
	eq(clear(202.5, 118.7, 2 * RADIUS), false, "a box centred on the back approach meets the stool itself")
	local ox, oz = NpcWalk.wayOut(3, 4, 10)
	eq(ox, 6, "wayOut's x")
	eq(oz, 8, "wayOut's z")
	local zx, zz = NpcWalk.wayOut(0, 0, 10)
	eq(zx, 0, "no offset: x")
	eq(zz, 0, "no offset: z")
end)

-- candidates as names, fit by a table: name -> room (2 the path agent's, 1 a body's, absent none); a point is its name
local function fitBy(rooms)
	local calls = {}
	return function(c)
		table.insert(calls, c)
		local room = rooms[c] or 0
		return if room > 0 then c else nil, room
	end, calls
end

local function list(t): string
	return table.concat(t, ",")
end

test("NpcWalk.choose: the sides with the path agent's room first, then those with a body's, each in side order", function()
	local fit = fitBy({ front = 1, right = 2, left = 1, back = 2 })
	eq(list(NpcWalk.choose({ "front", "right", "left", "back" }, 2, function()
		error("no ring is searched while a side has room")
	end, fit)), "right,back,front,left", "order")
end)

test("NpcWalk.choose: with only a body's room on the sides, those (the fallback)", function()
	local fit = fitBy({ right = 1, back = 1 })
	eq(list(NpcWalk.choose({ "front", "right", "left", "back" }, 2, function()
		return {}
	end, fit)), "right,back", "the tight sides")
end)

test("NpcWalk.choose: no side with room: the nearest ring with any, its path-agent point over an earlier tight one", function()
	local rings = { { "a1", "a2" }, { "b1", "b2", "b3" }, { "c1" } }
	local fit, calls = fitBy({ b1 = 1, b3 = 2, c1 = 2 })
	eq(list(NpcWalk.choose({ "front" }, 3, function(i)
		return rings[i]
	end, fit)), "b3", "ring 2's roomy point, not ring 3's")
	eq(list(calls), "front,a1,a2,b1,b2,b3", "stops at the first roomy point")
	fit = fitBy({ b1 = 1, b2 = 1, c1 = 2 })
	eq(list(NpcWalk.choose({}, 3, function(i)
		return rings[i]
	end, fit)), "b1", "ring 2's first tight point when it has no roomy one: a nearer ring wins")
	fit = fitBy({})
	eq(#NpcWalk.choose({ "front" }, 3, function(i)
		return rings[i]
	end, fit), 0, "empty when nothing has room")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
