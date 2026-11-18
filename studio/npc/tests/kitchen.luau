-- Offline tests for the kitchen's tickets (phase 6b1: studio/npc/Kitchen.luau over Service and Staff). Run from the
-- repo root:
--     luau studio/npc/tests/kitchen.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below are
-- the tests' own (not Kit's), and every expected time is worked out by hand from them.
local Kitchen = require("../Kitchen")
local Service = require("../Service")
local Staff = require("../Staff")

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

local function rngOf(seed: number)
	local state = seed
	local r = {}
	function r:NextNumber(lo: number?, hi: number?): number
		state = (state * 48271) % 2147483647
		local a, b = lo or 0, hi or 1
		return a + (b - a) * state / 2147483647
	end
	return r
end

-- the tests' own kitchen: a cook of 20, 40 and 30 s, a lift ride of 8 s to the Lower floor, two orders to a table
local KCFG = {
	Zone = "Kitchen",
	Priority = { Party = 0, Player = 1, Bill = 2 },
	OpenOrders = 2,
	Classes = {
		Drink = { plate = 2 },
		Banchan = { plate = 3 },
		Plate = { cook = 20, plate = 4 },
		Stew = { cook = 40, plate = 5 },
		MeatSet = { cook = 30, plate = 6 },
	},
	-- a ride of 8 s to the Lower floor; one of 10 s to the Garden, whose trays a server rides along with
	LiftRide = { Lower = 8, Garden = { Seconds = 10, RideAlong = true } },
	LiftMargin = 5,
	RideZone = "Dining", -- a ride-along tray's Lift is the main-floor servers'
	-- one bar, the cart's, making the drinks
	Bar = { Prefix = "Bar:", Role = "Bartender", Places = { Cart = true }, Classes = { Drink = true } },
	PartyOrder = {
		Drink = { chance = 1, perGuest = 1 },
		Banchan = { chance = 1, perGuest = 0.5 },
		MeatSet = { chance = 1, perGuest = 0.5 },
		Plate = { chance = 0.5, perGuest = 0.25 },
	},
}
local CFG = {
	Priority = { Party = 0, Player = 1, Bill = 2 },
	ActTime = { Order = 6, Carry = 3, Bill = 4, Visit = 5, Lift = 4 },
	JobRoles = {
		Order = { Server = true }, Bill = { Server = true }, Visit = { Server = true },
		Carry = { Server = true, Bartender = true },
		Cook = { Cook = true }, Plate = { Pass = true, Bartender = true }, Lift = { Pass = true, Server = true },
	},
}
local WALK = 2 -- seconds every walk takes in these tests

-- a kitchen with one cook, the pass, a main-floor server and a lower-floor one
local function crew()
	local q = Service.new()
	local k = Kitchen.new(q, KCFG)
	local workers = {
		cook = Staff.new("cook", "Cook", { Kitchen = true }, 0),
		pass = Staff.new("pass", "Pass", { Kitchen = true }, 0),
		main = Staff.newServer("main", { Dining = true }, 0),
		lower = Staff.newServer("lower", { Rooms = true }, 0),
	}
	return k, q, workers
end

-- runs the workers and the kitchen one second at a time over [from, to]; every walk takes WALK. fails(worker, now)
-- may fail a walk. Returns the trays delivered, in order.
local ARRIVE = setmetatable({}, { __mode = "k" }) -- worker -> when its walk ends, kept between calls
local function drive(k, q, workers, from: number, to: number, fails: ((any, number) -> boolean)?)
	local arrive, delivered = ARRIVE, {}
	for now = from, to do
		for _, name in { "cook", "pass", "main", "lower", "bar" } do
			local s = workers[name]
			if s then
				if Staff.goal(s) and not arrive[s] then
					arrive[s] = now + WALK
				elseif Staff.goal(s) and now >= arrive[s] then
					arrive[s] = nil
					Staff.handle(s, if fails and fails(name, now) then "Failed" else "Arrived", now, q, CFG)
				end
				Staff.update(s, q, now, CFG)
			end
		end
		for _, d in Kitchen.update(k, now) do
			d.at = now
			table.insert(delivered, d)
		end
	end
	return delivered
end

local function meat(k, owner, key, now, extra)
	local spec = { owner = owner, key = key, zone = "Dining", items = { MeatSet = 1 } }
	for name, v in extra or {} do
		spec[name] = v
	end
	return Kitchen.order(k, spec, now)
end

-- ---------------------------------------------------------------- tickets
test("an order splits into a fast ticket and a cooked one, in one batch", function()
	local k = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining",
		items = { MeatSet = 2, Drink = 3, Stew = 1, Banchan = 1 } }, 0)
	eq(#t, 2)
	eq(t[1].cooks, false, "the fast lane first")
	eq(t[1].items.Drink, 3)
	eq(t[1].items.Banchan, 1)
	eq(t[1].plateTime, 3, "the slowest class's plate time")
	eq(t[2].cooks, true)
	eq(t[2].cookTime, 40, "the slowest class's cook time: the stew")
	eq(t[2].plateTime, 6, "the meat set's 6 s over the stew's 5 s")
	eq(t[1].batch, t[2].batch)
	eq(t[1].priority, 0)
	eq(pcall(Kitchen.order, k, { owner = "p", key = "T", zone = "Dining", items = { Sushi = 1 } }, 0), false,
		"an unknown class is refused")
	eq(pcall(Kitchen.order, k, { owner = "p", key = "T", zone = "Dining", items = {} }, 0), false, "an empty order too")
end)

test("an order already on the table: its trays served now, no job, nothing kept", function()
	local k, q = crew()
	local trays = Kitchen.served(k, { owner = "p1", key = "T1", zone = "Dining",
		items = { MeatSet = 1, Drink = 2 } }, 5)
	eq(#trays, 2, "the fast tray and the cooked one")
	eq(trays[1].complete, false)
	eq(trays[2].complete, true, "the last tray completes the order")
	eq(trays[2].times.served, 5)
	eq(trays[1].items.Drink, 2)
	eq(#q.jobs, 0, "no job left on the queue")
	eq(#Kitchen.of(k, "p1"), 0, "no ticket left")
	eq(Kitchen.openOrders(k, "T1"), 0, "the table is under its cap again")
	eq(#Kitchen.order(k, { owner = "p2", key = "T1", zone = "Dining", items = { Drink = 1 } }, 6), 1)
	eq(Kitchen.of(k, "p2")[1].state, "Ready", "the next order goes straight on")
end)

test("a guest of the house claims a Ready plate for its table, finishes it, or gives it back", function()
	local k, q = crew()
	eq(Kitchen.claimPlate(k, "T1", "chef", 0), nil, "nothing Ready yet")
	Kitchen.order(k, { owner = "p2", key = "T2", zone = "Dining", items = { Drink = 1 } }, 0)
	local mine = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 2 } }, 0)[1]
	local t = Kitchen.claimPlate(k, "T1", "chef", 1)
	eq(t, mine, "only the table's own ticket")
	eq(t.chefPlate, true)
	eq(t.state, "Plating")
	eq(t.job.staff, "chef")
	Kitchen.unclaim(k, t)
	eq(t.chefPlate, nil)
	eq(t.state, "Ready", "back to the pass")
	t = Kitchen.claimPlate(k, "T1", "chef", 2) :: any
	Service.finish(q, t.job)
	Kitchen.update(k, 3)
	eq(t.stage, "carry", "plated: on to the carry as any plate")
	eq(t.chefPlate, true, "still the chef's plate")
end)

test("boarded: the ride is timed from when the car takes the tray", function()
	local k = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Lower", floor = "Lower", items = { Drink = 1 } }, 0)[1]
	eq(Kitchen.boarded(k, t.id, 1), false, "not riding yet")
	t.stage = "lift"
	Kitchen.loaded(k, t.id, 10)
	local first = t.arriveAt
	eq(Kitchen.boarded(k, t.id, 30), true)
	eq(t.arriveAt, first + 20, "the same ride, from 30 not 10")
end)

test("fast items skip the cook: drinks and banchan go straight to the pass", function()
	local k, q = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 2, Banchan = 1 } }, 0)
	eq(#t, 1)
	eq(t[1].state, "Ready")
	eq(q.jobs[1].kind, "Plate", "the only job is the pass's")
	eq(#q.jobs, 1)
	eq(q.jobs[1].duration, 3)
end)

test("main floor: rail, cook, pass, lamps, carry, served, with the times worked out", function()
	local k, q, w = crew()
	local t = meat(k, "p1", "T1", 0)[1]
	eq(t.state, "Rail")
	eq(q.jobs[1].kind, "Cook")
	eq(q.jobs[1].duration, 30)
	local delivered = drive(k, q, w, 0, 100)
	-- 0: the cook takes it, 30: cooked; 31: the pass takes it, 37: plated; 38: the server takes it, walks from 39
	-- and is at the pass at 41; walks on from 42 to the table at 44; sets it down for 3 s: 47, served
	eq(t.times.released, 0)
	eq(t.times.cooked, 30)
	eq(t.times.plated, 37)
	eq(t.times.served, 47)
	eq(#delivered, 1)
	eq(delivered[1].at, 47)
	eq(delivered[1].owner, "p1")
	eq(delivered[1].complete, true)
	eq(#k.tickets, 0, "the ticket is gone")
	eq(#q.jobs, 0)
end)

test("the states in between: Cooking, Plating, Plated under the lamps, Carried", function()
	local k, q, w = crew()
	local t = meat(k, "p1", "T1", 0)[1]
	local seen = {}
	for now = 0, 60 do
		drive(k, q, w, now, now)
		if seen[#seen] ~= t.state then
			table.insert(seen, t.state)
		end
	end
	eq(table.concat(seen, ","), "Cooking,Ready,Plating,Plated,Carried,Served")
	local lamps = meat(k, "p2", "T2", 61)
	drive(k, q, { cook = w.cook, pass = w.pass }, 61, 100) -- no server: the tray waits under the lamps
	eq(lamps[1].state, "Plated")
	eq(#Kitchen.lamps(k), 1)
	eq(Kitchen.lamps(k)[1], lamps[1])
end)

test("a drink is served before the meat of the same order, the order complete on the last tray", function()
	local k, q, w = crew()
	Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { MeatSet = 1, Drink = 2 } }, 0)
	local delivered = drive(k, q, w, 0, 150)
	eq(#delivered, 2)
	eq(delivered[1].items.Drink, 2, "the drinks first")
	eq(delivered[1].complete, false, "not yet the whole order")
	eq(delivered[2].items.MeatSet, 1)
	eq(delivered[2].complete, true, "the meat is the last tray")
	truthy(delivered[1].at < delivered[2].at, "drinks earlier")
end)

test("lower floor: plated, loaded by the pass, rides, arrives on 150, a lower server carries it", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower",
		items = { Banchan = 1 } }, 0)[1]
	eq(t.lift, true)
	local seen = {}
	local delivered = {}
	for now = 0, 80 do
		for _, d in drive(k, q, w, now, now) do
			table.insert(delivered, d)
		end
		if seen[#seen] ~= t.state then
			table.insert(seen, t.state)
			t.__at = t.__at or {}
			t.__at[t.state] = now
		end
	end
	eq(table.concat(seen, ","), "Plating,Plated,Loading,InLift,Arrived,Carried,Served")
	-- 0: the pass takes the plate job, 3 s: plated at 3. 4: it takes the Lift, walks from 5 and is at the lift at 7,
	-- loads for 4 s: loaded at 11. No car reports, so the timer arrives it after the ride and the margin, 8 + 5 s: at
	-- 24. 25: the lower server takes the carry, walks from 26 to the pickup (28), on from 29 to the table (31), sets
	-- it down for 3 s: served at 34
	eq(t.times.plated, 3)
	eq(t.times.loaded, 11)
	eq(t.times.arrived, 11 + KCFG.LiftRide.Lower + KCFG.LiftMargin)
	eq(t.times.served, 34)
	eq(#delivered, 1)
	eq(delivered[1].complete, true)
end)

test("the car reports the tray: arrived at once, the timer later changes nothing", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower", items = { Banchan = 1 } },
		0)[1]
	local loadedSeen = {}
	for now = 0, 14 do
		local _, loaded = Kitchen.update(k, now)
		drive(k, q, w, now, now)
		for _, l in loaded do
			table.insert(loadedSeen, l)
		end
	end
	eq(t.state, "InLift", "loaded at 11")
	eq(Kitchen.arrive(k, t.id + 99, 14), false, "no such ticket")
	truthy(Kitchen.arrive(k, t.id, 14), "the car reports the tray at 14, ahead of the timer (24)")
	eq(t.state, "Arrived")
	eq(t.times.arrived, 14)
	eq(q.jobs[1].kind, "Carry")
	eq(q.jobs[1].posted, 14)
	eq(Kitchen.arrive(k, t.id, 15), false, "a second report means nothing")
	local delivered = drive(k, q, w, 15, 60)
	eq(#delivered, 1)
	-- taken at 15, walks from 16 to the pickup (18), on from 19 to the table (21), sets it down for 3 s
	eq(delivered[1].at, 24)
	eq(delivered[1].lift, true)
end)

test("boarding posts the tray's Carry, waiting: the lower server walks down during the ride and waits for the car", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower", items = { Banchan = 1 } },
		0)[1]
	for now = 0, 11 do
		drive(k, q, w, now, now)
	end
	eq(t.state, "InLift", "loaded at 11")
	eq(#q.jobs, 0, "nothing posted before the car has it")
	truthy(Kitchen.boarded(k, t.id, 12), "the car takes it at 12")
	eq(t.state, "InLift")
	eq(q.jobs[1].kind, "Carry")
	eq(q.jobs[1].waiting, true, "waiting for the car")
	eq(q.jobs[1].posted, 12)
	-- 12: the lower server takes it at once and walks from 13 to the pickup (15); the tray still rides, so it waits
	drive(k, q, w, 12, 16)
	eq(w.lower.state, "AtPickup")
	eq(t.state, "InLift", "taken, still riding")
	drive(k, q, w, 17, 19)
	eq(w.lower.state, "AtPickup", "no report yet: it keeps waiting")
	truthy(Kitchen.arrive(k, t.id, 20), "the car reports it at 20")
	eq(q.jobs[1].waiting, nil, "the same job, no longer waiting")
	eq(t.state, "Carried", "already in the server's hands")
	-- 20: off the pickup to the table, walks from 21 (23), sets it down for 3 s: served at 26, 6 s after the car
	local delivered = drive(k, q, w, 20, 40)
	eq(#delivered, 1)
	eq(delivered[1].at, 26)
	eq(delivered[1].times.arrived, 20)
end)

test("a waiting tray: no second tray taken at the pickup while it rides; the ride timer ends the wait too", function()
	local k, q = crew()
	local lower = Staff.new("lower", "Server", { Rooms = true }, 0, nil, 2)
	local a = Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower", items = { Drink = 1 } },
		0)[1]
	local b = Kitchen.order(k, { owner = "p2", key = "R2", zone = "Rooms", floor = "Lower", items = { Drink = 1 } },
		0)[1]
	for _, t in { a, b } do
		t.stage = "lift"
		Kitchen.loaded(k, t.id, 1)
		Kitchen.boarded(k, t.id, 2)
	end
	Staff.update(lower, q, 2, CFG)
	eq(lower.job.ticket, a.id)
	truthy(Staff.handle(lower, "Arrived", 4, q, CFG), "at the pickup")
	eq(lower.state, "AtPickup")
	eq(#lower.carry, 1, "the other riding tray is not taken")
	Kitchen.arrive(k, b.id, 5) -- the other tray only: this one still rides
	Staff.update(lower, q, 5, CFG)
	eq(lower.state, "AtPickup")
	Kitchen.update(k, 2 + KCFG.LiftRide.Lower + KCFG.LiftMargin) -- no report for the first: the timer arrives it
	eq(a.state, "Carried")
	Staff.update(lower, q, 16, CFG)
	eq(lower.state, "ToTable", "off with both")
	eq(#lower.carry, 2, "the second, arrived, taken at the pickup")
end)

test("a waiting tray whose party left: the waiting server lets go and goes back", function()
	local k, q = crew()
	local lower = Staff.newServer("lower", { Rooms = true }, 0)
	local t = Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower", items = { Drink = 1 } },
		0)[1]
	t.stage = "lift"
	Kitchen.loaded(k, t.id, 1)
	Kitchen.boarded(k, t.id, 2)
	Staff.update(lower, q, 2, CFG)
	Staff.handle(lower, "Arrived", 4, q, CFG)
	eq(lower.state, "AtPickup")
	Kitchen.drop(k, "p1")
	Staff.update(lower, q, 5, CFG)
	eq(lower.state, "Returning")
	eq(lower.job, nil)
end)

test("loaded: the runtime may end the load itself, and the ride is timed from then", function()
	local k, q = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower", items = { Drink = 1 } },
		0)[1]
	eq(Kitchen.loaded(k, t.id, 1), false, "not waiting to be loaded yet")
	local pass = Staff.new("pass", "Pass", { Kitchen = true }, 0)
	Staff.update(pass, q, 0, CFG)
	Staff.update(pass, q, 2, CFG) -- plated
	Kitchen.update(k, 2)
	eq(t.state, "Plated")
	eq(q.jobs[1].kind, "Lift")
	truthy(Kitchen.loaded(k, t.id, 6), "the car takes it at 6, before any Staff finished the Lift")
	eq(t.state, "InLift")
	eq(t.times.loaded, 6)
	eq(#q.jobs, 0, "the Lift job is finished")
	eq(t.arriveAt, 6 + KCFG.LiftRide.Lower + KCFG.LiftMargin)
	eq(Kitchen.loaded(k, t.id, 7), false, "once")
	Kitchen.update(k, 18)
	eq(t.state, "InLift", "the timer is not due until 19")
	Kitchen.update(k, 19)
	eq(t.state, "Arrived", "the timer is the fallback")
	eq(q.jobs[1].kind, "Carry")
end)

test("two trays a trip: a server with two trays serves two ready trays of its area in one walk", function()
	local k, q, w = crew()
	w.main = Staff.new("main", "Server", { Dining = true }, 0, nil, 2)
	Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1 } }, 0)
	Kitchen.order(k, { owner = "p2", key = "T2", zone = "Dining", items = { Drink = 1 } }, 0)
	local pickups = 0
	local wasPickup = false
	local delivered = {}
	for now = 0, 60 do
		for _, d in drive(k, q, w, now, now) do
			table.insert(delivered, d)
		end
		local going = w.main.state == "ToPickup"
		if going and not wasPickup then
			pickups += 1
		end
		wasPickup = going
	end
	eq(pickups, 1, "one trip to the pass")
	eq(#delivered, 2, "both served")
	-- the pass plates one drink at 2, the other at 4; the server takes the first at 3, is at the pass at 6 (the
	-- second is ready) and walks from 7 to a table at 9, sets the tray down for 3 s: served at 12; it walks on from
	-- 13 to the other table at 15 and serves it at 18
	eq(delivered[1].at, 12)
	eq(delivered[2].at, 18)
	local solo, qs, ws = crew()
	Kitchen.order(solo, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1 } }, 0)
	Kitchen.order(solo, { owner = "p2", key = "T2", zone = "Dining", items = { Drink = 1 } }, 0)
	local one = drive(solo, qs, ws, 0, 80)
	truthy(one[2].at > delivered[2].at, "a server with one tray comes back for the second")
end)

test("a lower-floor Carry is only for the lower servers; a main server never takes it", function()
	local k, q, w = crew()
	Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower", items = { Drink = 1 } }, 0)
	w.lower = nil
	drive(k, q, w, 0, 100)
	local carry = q.jobs[1]
	eq(carry.kind, "Carry", "arrived and waiting")
	eq(carry.zone, "Rooms")
	eq(carry.staff, nil, "the main server, who covers Dining only, left it")
	eq(Kitchen.counts(k).Arrived, 1)
	eq(#Kitchen.lamps(k), 0, "not under the lamps: it is in the lift's pickup")
end)

test("a floor with no lift ride goes by the pass", function()
	local k = crew()
	local t = Kitchen.order(k, { owner = "p", key = "T", zone = "Dining", floor = "Main", items = { Drink = 1 } }, 0)[1]
	eq(t.lift, false)
end)

-- ---------------------------------------------------------------- riding along (the Sky Garden's trays)
test("Kitchen.ride reads both LiftRide shapes: seconds, or seconds and a server riding along", function()
	local s, along = Kitchen.ride(KCFG, "Lower")
	eq(s, 8)
	eq(along, false)
	s, along = Kitchen.ride(KCFG, "Garden")
	eq(s, 10)
	eq(along, true)
	s, along = Kitchen.ride(KCFG, "Main")
	eq(s, nil, "no ride on a floor without an entry")
	eq(along, false)
	eq((Kitchen.ride(KCFG, nil)), nil, "nor on the main floor (no floor)")
	local k = crew()
	local t = Kitchen.order(k, { owner = "p", key = "J", zone = "Jeongja", floor = "Garden", items = { Drink = 1 } }, 0)[1]
	eq(t.lift, true)
	eq(t.rideAlong, true)
	local lower = Kitchen.order(k, { owner = "p", key = "R", zone = "Rooms", floor = "Lower", items = { Drink = 1 } }, 0)[1]
	eq(lower.rideAlong, nil, "the lower floor's trays ride alone")
end)

test("a ride-along tray's Lift is posted in RideZone: the pass never takes it, a main server does", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "J1", zone = "Jeongja", floor = "Garden", items = { Drink = 1 } },
		0)[1]
	w.main = nil
	drive(k, q, w, 0, 30)
	-- the pass plated it (0 to 2) and posted its Lift; nobody on Dining, so it waits, untouched by the pass
	eq(t.state, "Plated")
	eq(q.jobs[1].kind, "Lift")
	eq(q.jobs[1].zone, "Dining")
	eq(q.jobs[1].ride, true)
	eq(q.jobs[1].staff, nil, "the pass covers Kitchen, not Dining")
	eq(w.pass.state, "AtPost")
	-- a lower-floor tray's Lift stays the pass's
	local lower = Kitchen.order(k, { owner = "p2", key = "R1", zone = "Rooms", floor = "Lower", items = { Drink = 1 } },
		31)[1]
	drive(k, q, w, 31, 34)
	eq(lower.state, "Loading", "the pass loads the lower tray (plated 31 to 33, its Lift taken at 34)")
	eq(lower.job.zone, "Kitchen")
	eq(lower.job.ride, nil)
end)

test("the rider: loads, rides, takes its own Carry from the car to the table, then goes home", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "J1", zone = "Jeongja", floor = "Garden", items = { Drink = 1 } },
		0)[1]
	-- 0: the pass plates (2 s), plated at 2, the Lift posted in Dining. 3: the main server takes it, walks from 4 to
	-- the lift (6), loads for 4 s: Riding at 10. Kitchen sees the load end at 10: loaded, the Carry posted at once,
	-- taken by the main server and waiting
	drive(k, q, w, 0, 10)
	eq(t.times.plated, 2)
	eq(w.main.state, "Riding")
	eq(w.main.away, true)
	eq(t.state, "InLift")
	eq(t.times.loaded, 10)
	eq(t.rider, "main")
	eq(t.arriveAt, 10 + 10 + KCFG.LiftMargin, "the ride and the margin")
	local carry = q.jobs[1]
	eq(carry.kind, "Carry")
	eq(carry.zone, "Jeongja")
	eq(carry.staff, "main", "posted already taken by its rider")
	eq(carry.waiting, true)
	-- 11: Riding adopts it; the ride (a walk here) ends at 13: landed, but the car has not reported the tray
	drive(k, q, w, 11, 15)
	eq(w.main.job, carry)
	eq(w.main.landed, true)
	eq(w.main.state, "Riding", "landed, waiting for the car's report")
	eq(w.lower.state, "AtPost", "nobody else sees the rider's Carry")
	-- the car reports it at 16. The test's walk standing for the ride, begun again at 14, ends at 16: on to the table
	-- (walk from 17 to 19), sets it down for 3 s: served at 22
	truthy(Kitchen.arrive(k, t.id, 16), "arrived at 16")
	local delivered = drive(k, q, w, 16, 22)
	eq(#delivered, 1)
	eq(delivered[1].at, 22)
	eq(w.main.state, "Returning", "home: its way back is the runtime's walk, ride and walk")
	eq(w.main.away, true, "still away till it is back at its post")
	-- away, a waiting bill in its area does not turn it
	Service.post(q, "Bill", "guest", "Dining", 23, { priority = CFG.Priority.Bill })
	Staff.update(w.main, q, 23, CFG)
	eq(w.main.state, "Returning")
	eq(q.jobs[1].staff, nil)
	-- back at its post (the walk from 23 ends at 25): no longer away, and it takes the bill
	drive(k, q, w, 23, 25)
	eq(w.main.away, nil)
	eq(w.main.job and w.main.job.kind, "Bill")
end)

test("a rider whose ticket is dropped on the way goes home once it has landed", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "J1", zone = "Jeongja", floor = "Garden", items = { Drink = 1 } },
		0)[1]
	drive(k, q, w, 0, 11)
	eq(w.main.state, "Riding")
	eq(w.main.job and w.main.job.ticket, t.id)
	Kitchen.drop(k, "p1")
	eq(#q.jobs, 0)
	drive(k, q, w, 12, 13) -- landed at 13
	eq(w.main.state, "Returning")
	eq(w.main.job, nil)
end)

test("the ride timer arrives a ride-along tray: the rider still waits to land before it leaves the car", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "J1", zone = "Jeongja", floor = "Garden", items = { Drink = 1 } },
		0)[1]
	drive(k, q, w, 0, 10)
	eq(w.main.state, "Riding")
	-- the runtime's ride is slow: the walk standing for it never ends here; the timer arrives the tray at 25
	local main = w.main
	w.main = nil
	drive(k, q, w, 11, 25)
	eq(t.state, "Carried", "arrived by the timer, in the rider's hands")
	Staff.update(main, q, 26, CFG)
	eq(main.state, "Riding", "not landed: it stays in the car")
	Staff.handle(main, "Arrived", 27, q, CFG)
	Staff.update(main, q, 27, CFG)
	eq(main.state, "ToTable")
end)

test("FoodBus.route: a floor's route gives its waypoints and scripted hops; no route, an empty one or an error gives nil", function()
	local FoodBus = require("../FoodBus")
	local from, to = { 0 }, { 9 } -- stand-ins for Vector3s: the bus passes them through
	eq(FoodBus.route("Garden", "npc", from, to), nil, "no route set")
	eq(FoodBus.route(nil, "npc", from, to), nil, "no floor")
	local asked = nil
	FoodBus.setRoute("Garden", function(npc, a, b)
		asked = { npc, a, b }
		return { "w1", "w2" }
	end)
	local points = FoodBus.route("Garden", "npc", from, to) :: { any }
	eq(#points, 2)
	eq(points[2], "w2")
	eq(asked[1], "npc")
	eq(asked[3], to)
	eq(FoodBus.route("Lower", "npc", from, to), nil, "another floor has none")
	eq(select(2, FoodBus.route("Garden", "npc", from, to)), nil, "no hops: every point walked")
	FoodBus.setRoute("Garden", function()
		return { "walk", "stone1", "stone2", "table" }, { [2] = true, [3] = true, [4] = true }
	end)
	local stones, hops = FoodBus.route("Garden", "npc", from, to)
	eq(#(stones :: { any }), 4)
	eq(hops and hops[2] and hops[4] and not hops[1], true, "the scripted steps pass through")
	FoodBus.setRoute("Garden", function()
		return { "w1" }, "not a set"
	end)
	eq(select(2, FoodBus.route("Garden", "npc", from, to)), nil, "hops that are no table are none")
	FoodBus.setRoute("Garden", function()
		return {}
	end)
	eq(FoodBus.route("Garden", "npc", from, to), nil, "an empty route is normal pathfinding")
	FoodBus.setRoute("Garden", function()
		error("broken")
	end)
	eq(FoodBus.route("Garden", "npc", from, to), nil, "an error is normal pathfinding")
	FoodBus.setRoute("Garden", nil)
	eq(FoodBus.routes.Garden, nil, "cleared")
end)

-- ---------------------------------------------------------------- the soft cap
test("soft cap: a table's orders past the cap are held on the rail, none refused, released as it is served", function()
	local k, q, w = crew()
	local a = meat(k, "p1", "T1", 0)[1]
	local b = meat(k, "p1", "T1", 1)[1]
	local c = meat(k, "p1", "T1", 2)[1]
	eq(a.state, "Rail")
	eq(b.state, "Rail")
	eq(c.state, "Held", "the third waits for the cap (2)")
	eq(Kitchen.openOrders(k, "T1"), 2)
	eq(#Kitchen.rail(k), 3, "it is on the rail all the same")
	local other = meat(k, "p2", "T2", 3)[1]
	eq(other.state, "Rail", "another table has its own cap")
	eq(#q.jobs, 3, "no job for the held one")
	local delivered = drive(k, q, w, 0, 400)
	eq(#delivered, 4, "all four served")
	truthy(c.times.released > a.times.served - 1, "released only once a was served: " .. tostring(c.times.released))
	eq(c.state, "Served")
	eq(Kitchen.openOrders(k, "T1"), 0)
	eq(#k.batches, 0)
end)

test("soft cap: a held order of an owner that left is dropped, the table's next one is released", function()
	local k, q, w = crew()
	meat(k, "p1", "T1", 0)
	meat(k, "p1", "T1", 0)
	local held = meat(k, "p1", "T1", 0)[1]
	eq(held.state, "Held")
	Kitchen.drop(k, "p1")
	eq(#k.tickets, 0)
	eq(#q.jobs, 0)
	local next = meat(k, "p3", "T1", 5)[1]
	eq(next.state, "Rail", "the table is free again")
end)

-- ---------------------------------------------------------------- priority
test("players first: a player's ticket heads the rail and is cooked before the NPCs' waiting ones", function()
	local k, q, w = crew()
	-- the cook is busy with n0; n1, n2 wait; then a player orders
	local n0 = meat(k, "n0", "A", 0)[1]
	Kitchen.update(k, 0)
	Staff.update(w.cook, q, 0, CFG)
	local n1 = meat(k, "n1", "B", 1)[1]
	local n2 = meat(k, "n2", "C", 2)[1]
	local p = meat(k, "pl", "D", 3, { isPlayer = true })[1]
	Kitchen.update(k, 3)
	local rail = Kitchen.rail(k)
	eq(rail[1], n0, "the ticket being cooked stays first")
	eq(rail[2], p, "the player's jumps ahead of the waiting NPCs")
	eq(rail[3], n1)
	eq(rail[4], n2)
	eq(p.priority, 1)
	-- the cook finishes n0 and takes the player's next
	Staff.update(w.cook, q, 30, CFG)
	Staff.update(w.cook, q, 31, CFG)
	eq(w.cook.job.ticket, p.id, "the cook's next job is the player's ticket")
end)

test("players first at the pass and the lamps too", function()
	local k, q, w = crew()
	local n = Kitchen.order(k, { owner = "n", key = "A", zone = "Dining", items = { Drink = 1 } }, 0)[1]
	local p = Kitchen.order(k, { owner = "pl", key = "B", zone = "Dining", items = { Drink = 1 }, isPlayer = true }, 1)[1]
	Staff.update(w.pass, q, 2, CFG)
	eq(w.pass.job.ticket, p.id, "the pass plates the player's first")
	Staff.update(w.pass, q, 2 + 2, CFG)
	Kitchen.update(k, 4)
	-- the NPC's tray is plated first by the pass's next job; the player's tray is on the lamps ahead of it
	Staff.update(w.pass, q, 5, CFG)
	Staff.update(w.pass, q, 5 + 2, CFG)
	Kitchen.update(k, 7)
	eq(Kitchen.lamps(k)[1], p, "the player's tray heads the lamps")
	eq(Kitchen.lamps(k)[2], n)
	local carry = Service.take(q, "s", { Dining = true }, 8)
	eq(carry.ticket, p.id, "a server carries the player's first")
end)

-- ---------------------------------------------------------------- leaving, failing
test("a party that leaves drops its tickets and jobs; a worker holding one lets go", function()
	local k, q, w = crew()
	meat(k, "p1", "T1", 0)
	drive(k, q, w, 0, 39) -- plated at 37; the server has taken the carry and is on its way to the pass
	eq(w.main.state, "ToPickup")
	eq(#Kitchen.of(k, "p1"), 1)
	Kitchen.drop(k, "p1")
	eq(#k.tickets, 0)
	eq(#q.jobs, 0)
	local delivered = drive(k, q, w, 40, 60)
	eq(#delivered, 0, "nothing served")
	eq(w.main.state, "AtPost", "the server turned back")
	eq(w.main.job, nil)
	-- one party's drop leaves another's tickets alone
	meat(k, "p2", "T2", 61)
	meat(k, "p3", "T3", 61)
	Kitchen.drop(k, "p2")
	eq(#Kitchen.of(k, "p3"), 1)
	eq(#q.jobs, 1)
	-- with a key, only the owner's tickets at that table go (a meal ending leaves its orders at another table)
	meat(k, "p3", "T4", 62)
	Kitchen.drop(k, "p3", "T3")
	eq(#Kitchen.of(k, "p3"), 1, "the T4 ticket stays")
	eq(Kitchen.of(k, "p3")[1].key, "T4")
end)

test("a party's state-change drop in Service does not touch its tickets' jobs", function()
	local k, q = crew()
	local t = meat(k, "p1", "T1", 0)[1]
	Service.post(q, "Bill", "p1", "Dining", 5)
	Service.drop(q, "p1")
	eq(#q.jobs, 1)
	eq(q.jobs[1], t.job)
end)

test("a Carry given back goes open again and the ticket is Plated; another server takes it", function()
	local k, q, w = crew()
	local t = meat(k, "p1", "T1", 0)[1]
	w.lower = nil
	local other = Staff.newServer("other", { Dining = true }, 0)
	-- the main server's first walk (to the pass) fails at 40
	local failed = false
	drive(k, q, w, 0, 41, function(name, now)
		if name == "main" and not failed then
			failed = true
			return true
		end
		return false
	end)
	eq(t.state, "Plated", "back under the lamps")
	eq(t.job.staff, nil)
	w.main = other
	local delivered = drive(k, q, w, 42, 100)
	eq(#delivered, 1, "served by the other")
	eq(delivered[1].ticket, t.id)
end)

test("acting on a Carry whose job is gone ends at once: a new kitchen's same ticket id is not its", function()
	local k, q = crew()
	local s = Staff.newServer("s", { Dining = true }, 0)
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1 } }, 0)[1]
	t.stage = "carry"
	t.job = Service.post(q, "Carry", "p1", "Dining", 0, { ticket = t.id })
	Staff.update(s, q, 1, CFG)
	Staff.handle(s, "Arrived", 3, q, CFG)
	Staff.handle(s, "Arrived", 5, q, CFG)
	eq(s.state, "Acting", "setting the tray down")
	-- a new Building: a new queue and kitchen, whose first ticket has the same id
	local q2 = Service.new()
	local k2 = Kitchen.new(q2, KCFG)
	local t2 = Kitchen.order(k2, { owner = "p2", key = "T2", zone = "Dining", items = { Drink = 1 } }, 6)[1]
	eq(t2.id, t.id, "ids start again")
	Staff.update(s, q2, 6, CFG)
	eq(s.state, "Returning", "the stale act ends")
	eq(#s.carry, 0, "nothing carried, so no hand reads ticket " .. t.id .. " of the new kitchen")
	-- the same in one kitchen: the party leaves during the act
	local k3, q3 = crew()
	local c = Staff.newServer("c", { Dining = true }, 0)
	local t3 = Kitchen.order(k3, { owner = "p3", key = "T3", zone = "Dining", items = { Drink = 1 } }, 0)[1]
	t3.stage = "carry"
	t3.job = Service.post(q3, "Carry", "p3", "Dining", 0, { ticket = t3.id })
	Staff.update(c, q3, 1, CFG)
	Staff.handle(c, "Arrived", 3, q3, CFG)
	Staff.handle(c, "Arrived", 5, q3, CFG)
	eq(c.state, "Acting")
	Kitchen.drop(k3, "p3")
	Staff.update(c, q3, 6, CFG)
	eq(c.state, "Returning", "its ticket dropped: back to its post")
end)

test("a job lost from the queue is posted again", function()
	local k, q = crew()
	local t = meat(k, "p1", "T1", 0)[1]
	Service.dropTicket(q, t.id)
	Kitchen.update(k, 1)
	eq(#q.jobs, 1)
	eq(q.jobs[1].kind, "Cook")
end)

-- ---------------------------------------------------------------- the rail and the party's order
test("the rail lists tickets in progress first, then players, then oldest; the counts add up", function()
	local k, q, w = crew()
	local a = meat(k, "a", "A", 0)[1]
	local b = meat(k, "b", "B", 1)[1]
	local c = meat(k, "c", "C", 2, { isPlayer = true })[1]
	local d = Kitchen.order(k, { owner = "d", key = "D", zone = "Dining", items = { Drink = 1 } }, 3)[1]
	Staff.update(w.pass, q, 3, CFG)
	Kitchen.update(k, 3)
	local rail = Kitchen.rail(k)
	eq(rail[1], d, "the pass has d: in progress")
	eq(rail[2], c, "then the player's")
	eq(rail[3], a)
	eq(rail[4], b)
	local counts = Kitchen.counts(k)
	eq(counts.Plating, 1)
	eq(counts.Rail, 3)
end)

test("partyOrder: classes by chance, per guest rounded up, at least one; a fixed rng gives a fixed order", function()
	local items = Kitchen.partyOrder(KCFG, 4, rngOf(1))
	eq(items.Drink, 4)
	eq(items.Banchan, 2)
	eq(items.MeatSet, 2)
	local solo = Kitchen.partyOrder(KCFG, 1, rngOf(1))
	eq(solo.Banchan, 1, "half a guest rounds up to one")
	local never = { PartyOrder = { Plate = { chance = 0, perGuest = 1 }, Drink = { chance = 0.2, perGuest = 1 } } }
	local r = { NextNumber = function() return 0.9 end }
	local only = Kitchen.partyOrder(never, 3, r)
	eq(only.Drink, 1, "nothing drawn: the likeliest class once")
	eq(only.Plate, nil)
	local a, b = Kitchen.partyOrder(KCFG, 5, rngOf(9)), Kitchen.partyOrder(KCFG, 5, rngOf(9))
	for class, n in a do
		eq(b[class], n, class)
	end
end)

test("a Machine-shaped round: the order on entering Wait, Served when the last tray lands", function()
	local Machine = require("../Machine")
	local MCFG = { PartyMax = 6, GreetWait = 5, SeekTries = 3, OrderWait = 40, FoodWait = 300, PayWait = 40,
		Venues = { Hwa = { host = true, order = true, stay = { 300, 600 } } } }
	local k, q, w = crew()
	local p = Machine.new(1, 2, { "Hwa" }, 0, MCFG)
	for _, e in { "Arrived", "Greeted", "Found", "Arrived" } do
		Machine.handle(p, e, 0, MCFG, rngOf(3))
	end
	Service.post(q, "Order", p.id, "Dining", 0)
	local arrive
	local now = 0
	while p.state == "Order" do
		now += 1
		local s = w.main
		if Staff.goal(s) and not arrive then
			arrive = now + WALK
		elseif Staff.goal(s) and now >= arrive then
			arrive = nil
			Staff.handle(s, "Arrived", now, q, CFG)
		end
		local done = Staff.update(s, q, now, CFG)
		if done then
			Machine.handle(p, done.event, now, MCFG, rngOf(3))
		end
	end
	eq(p.state, "Wait", "OrderTaken moved it on")
	Kitchen.order(k, { owner = p.id, key = "T1", zone = "Dining", items = Kitchen.partyOrder(KCFG, 2, rngOf(1)) }, now)
	local delivered = drive(k, q, w, now, now + 300)
	truthy(#delivered >= 1 and delivered[#delivered].complete, "the order completed")
	Machine.handle(p, "Served", delivered[#delivered].at, MCFG, rngOf(3))
	eq(p.state, "Stay")
	truthy(delivered[#delivered].at - now < MCFG.FoodWait, "well inside the fallback")
end)

-- ---------------------------------------------------------------- the bill and preemption
local PRI = CFG.Priority

test("priority: a guest's bill first, then a player's tickets, then the NPCs', each oldest first", function()
	local q = Service.new()
	local order = Service.post(q, "Order", "npc", "Dining", 0)
	local carry = Service.post(q, "Carry", "pl", "Dining", 1, { ticket = 1, priority = PRI.Player })
	local carry2 = Service.post(q, "Carry", "pl", "Dining", 2, { ticket = 2, priority = PRI.Player })
	local bill = Service.post(q, "Bill", "Bill:T1", "Dining", 3, { priority = PRI.Bill })
	local zones = { Dining = true }
	eq(Service.takeAs(q, "a", "Server", zones, 3, CFG), bill, "the bill, newest of all")
	eq(Service.takeAs(q, "b", "Server", zones, 3, CFG), carry, "then the player's older tray")
	eq(Service.takeAs(q, "c", "Server", zones, 3, CFG), carry2)
	eq(Service.takeAs(q, "d", "Server", zones, 3, CFG), order, "the NPC's last")
	truthy(PRI.Bill > PRI.Player and PRI.Player > PRI.Party, "the tests' tiers in order")
end)

test("preemption: a server walking to an NPC's order drops it for a waiting bill; the order goes back intact", function()
	local q = Service.new()
	local s = Staff.newServer("s", { Dining = true }, 0)
	local order = Service.post(q, "Order", "npc", "Dining", 0)
	Staff.update(s, q, 0, CFG)
	eq(s.state, "ToTable")
	eq(s.job, order)
	local bill = Service.post(q, "Bill", "Bill:T1", "Dining", 5, { priority = PRI.Bill })
	Staff.update(s, q, 5, CFG)
	eq(s.job, bill, "turned for the bill")
	eq(s.state, "ToTable")
	eq(s.since, 5, "a new walk")
	eq(bill.staff, "s")
	eq(order.staff, nil, "the order is open again")
	truthy(table.find(q.jobs, order) ~= nil, "still on the queue")
	eq(order.posted, 0, "with its age")
	eq(order.priority, PRI.Party)
	eq(order.done, false)
	-- the bill is served, then the server takes the order back up from its post
	Staff.handle(s, "Arrived", 7, q, CFG)
	Staff.update(s, q, 7 + CFG.ActTime.Bill, CFG)
	eq(bill.done, true)
	eq(s.state, "Returning")
	Staff.handle(s, "Arrived", 13, q, CFG)
	Staff.update(s, q, 13, CFG)
	eq(s.job, order, "the dropped order, oldest left")
end)

test("preemption: on the way to a pickup or waiting at one it turns; with a tray in hand or acting it does not", function()
	local k, q = crew()
	local s = Staff.newServer("s", { Rooms = true }, 0)
	local t = Kitchen.order(k, { owner = "p1", key = "R1", zone = "Rooms", floor = "Lower", items = { Drink = 1 } },
		0)[1]
	t.stage = "lift"
	Kitchen.loaded(k, t.id, 1)
	Kitchen.boarded(k, t.id, 2)
	Staff.update(s, q, 2, CFG)
	Staff.handle(s, "Arrived", 4, q, CFG)
	eq(s.state, "AtPickup")
	local bill = Service.post(q, "Bill", "Bill:R9", "Rooms", 5, { priority = PRI.Bill })
	Staff.update(s, q, 5, CFG)
	eq(s.job, bill, "waiting for the car, it goes to the bill")
	eq(#s.carry, 0)
	eq(t.job.staff, nil, "the tray's Carry open again, still waiting")
	eq(t.job.waiting, true)
	-- a tray in hand: no turning
	local k2, q2 = crew()
	local c = Staff.newServer("c", { Dining = true }, 0)
	Kitchen.order(k2, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1 } }, 0)
	local pass = Staff.new("pass", "Pass", { Kitchen = true }, 0)
	Staff.update(pass, q2, 0, CFG)
	Staff.update(pass, q2, 3, CFG)
	Kitchen.update(k2, 3)
	Staff.update(c, q2, 4, CFG)
	eq(c.state, "ToPickup")
	Staff.handle(c, "Arrived", 6, q2, CFG)
	eq(c.state, "ToTable", "the tray in hand")
	local held = c.job
	Service.post(q2, "Bill", "Bill:T2", "Dining", 7, { priority = PRI.Bill })
	Staff.update(c, q2, 7, CFG)
	eq(c.job, held, "carrying, it keeps its tray")
	Staff.handle(c, "Arrived", 8, q2, CFG)
	Staff.update(c, q2, 9, CFG)
	eq(c.state, "Acting")
	eq(c.job, held, "acting, it finishes first")
end)

test("preemption: a server going back to its post turns for a bill, never for a player's ticket", function()
	local q = Service.new()
	local s = Staff.newServer("s", { Dining = true }, 0)
	local order = Service.post(q, "Order", "npc", "Dining", 0)
	Staff.update(s, q, 0, CFG)
	Staff.handle(s, "Arrived", 2, q, CFG)
	Staff.update(s, q, 2 + CFG.ActTime.Order, CFG)
	eq(order.done, true)
	eq(s.state, "Returning")
	Service.post(q, "Carry", "pl", "Dining", 9, { ticket = 7, priority = PRI.Player })
	Service.post(q, "Order", "npc2", "Dining", 9)
	Staff.update(s, q, 9, CFG)
	eq(s.state, "Returning", "a player's tray waits for the next take at the post")
	local bill = Service.post(q, "Bill", "Bill:T1", "Dining", 10, { priority = PRI.Bill })
	Staff.update(s, q, 10, CFG)
	eq(s.job, bill, "the bill turns it round")
	eq(s.state, "ToTable")
end)

test("preemption: a player's ticket turns no walker, so the NPCs' trays keep moving", function()
	local q = Service.new()
	local s = Staff.newServer("s", { Dining = true }, 0)
	local order = Service.post(q, "Order", "npc", "Dining", 0)
	Staff.update(s, q, 0, CFG)
	Service.post(q, "Visit", "Visit:T1", "Dining", 1, { priority = PRI.Player })
	Service.post(q, "Carry", "pl", "Dining", 1, { ticket = 3, priority = PRI.Player })
	Staff.update(s, q, 1, CFG)
	eq(s.job, order, "it keeps the NPC's order")
	local other = Staff.newServer("o", { Dining = true }, 0)
	Service.post(q, "Bill", "Bill:T2", "Dining", 2, { priority = PRI.Bill })
	Staff.update(other, q, 2, CFG)
	eq(other.job.kind, "Bill", "a server at its post takes the bill")
	Staff.update(s, q, 3, CFG)
	eq(s.job, order, "a taken bill turns nobody else")
end)

test("a ride-along bill: a main server rides up with no tray, walks to the table, presents it, goes home", function()
	local k, q, w = crew()
	-- a CHECK at a Garden table nobody there covers: posted in RideZone with the floor to ride to
	local bill = Service.post(q, "Bill", "Bill:J1", KCFG.RideZone, 0, { priority = PRI.Bill, ride = "Garden" })
	drive(k, q, w, 0, 0)
	eq(w.main.job, bill)
	eq(w.main.state, "Riding", "it rides first")
	eq(Staff.goal(w.main), "Ride")
	eq(w.main.ride, nil, "no tray ticket")
	eq(#w.main.carry, 0, "nothing in hand")
	eq(w.main.away, true)
	-- the ride (a walk here) from 1 ends at 3: landed, on to the table at once
	drive(k, q, w, 1, 3)
	eq(w.main.landed, true)
	eq(w.main.state, "ToTable")
	eq(w.main.job, bill)
	-- away: another bill in its area turns it neither on the way to the table nor going home
	local other = Service.post(q, "Bill", "Bill:T2", KCFG.RideZone, 4, { priority = PRI.Bill })
	Staff.update(w.main, q, 4, CFG)
	eq(w.main.job, bill, "away, it keeps its bill")
	eq(other.staff, nil)
	-- the walk from 5 ends at 7: it presents the bill for ActTime.Bill, done at 11, then its way home
	drive(k, q, w, 5, 10)
	eq(w.main.state, "Acting")
	drive(k, q, w, 11, 11)
	eq(bill.done, true)
	eq(w.main.state, "Returning")
	eq(w.main.away, true, "still away till it is back at its post")
	eq(other.staff, nil, "going home it is not turned")
	-- home at 14 (the walk from 12): no longer away, and it takes the other bill
	drive(k, q, w, 12, 13)
	eq(w.main.state, "Returning")
	drive(k, q, w, 14, 14)
	eq(w.main.away, nil)
	eq(w.main.job, other)
	eq(w.main.state, "ToTable", "a bill in its own area: no ride")
end)

test("a ride-along bill turns a server walking to a lesser job: it rides from there; riding, nothing turns it", function()
	local q = Service.new()
	local s = Staff.newServer("s", { [KCFG.RideZone] = true }, 0)
	local order = Service.post(q, "Order", "npc", KCFG.RideZone, 0)
	Staff.update(s, q, 0, CFG)
	eq(s.state, "ToTable")
	local bill = Service.post(q, "Bill", "Bill:J1", KCFG.RideZone, 1, { priority = PRI.Bill, ride = "Garden" })
	Staff.update(s, q, 1, CFG)
	eq(s.job, bill, "turned for the bill")
	eq(s.state, "Riding")
	eq(s.away, true)
	eq(order.staff, nil, "the order is open again")
	-- riding: a newer bill does not take it from the car
	local later = Service.post(q, "Bill", "Bill:T2", KCFG.RideZone, 2, { priority = PRI.Bill + 1 })
	Staff.update(s, q, 2, CFG)
	eq(s.job, bill)
	eq(s.state, "Riding")
	eq(later.staff, nil)
end)

test("a ride-along bill dropped on the way (a new CHECK, the guest left): the rider goes home once it has landed", function()
	local q = Service.new()
	local s = Staff.newServer("s", { [KCFG.RideZone] = true }, 0)
	Service.post(q, "Bill", "Bill:J1", KCFG.RideZone, 0, { priority = PRI.Bill, ride = "Garden" })
	Staff.update(s, q, 0, CFG)
	eq(s.state, "Riding")
	Service.drop(q, "Bill:J1")
	Staff.update(s, q, 1, CFG)
	eq(s.state, "Riding", "not landed: it stays in the car")
	Staff.handle(s, "Arrived", 2, q, CFG)
	Staff.update(s, q, 2, CFG)
	eq(s.state, "Returning")
	eq(s.job, nil)
	eq(s.away, true, "its way home is the ride down")
end)

test("a bill in an area a server covers has no ride: straight to the table, never away", function()
	local q = Service.new()
	local s = Staff.newServer("s", { Jeongja = true }, 0)
	local bill = Service.post(q, "Bill", "Bill:J1", "Jeongja", 0, { priority = PRI.Bill })
	Staff.update(s, q, 0, CFG)
	eq(s.job, bill)
	eq(s.state, "ToTable")
	eq(s.away, nil)
	Staff.handle(s, "Arrived", 2, q, CFG)
	Staff.update(s, q, 2 + CFG.ActTime.Bill, CFG)
	eq(bill.done, true)
	eq(s.state, "Returning")
	eq(s.away, nil)
end)

-- ---------------------------------------------------------------- the bars' lanes
-- the crew with the cart's bartender, covering its lane, carrying two trays a trip as a server does
local function barCrew()
	local k, q, w = crew()
	w.bar = Staff.new("bar", "Bartender", { ["Bar:Cart"] = true }, 0, nil, 2)
	return k, q, w
end

test("lanes: a place with a bar has one, others and no place none, and none without cfg.Bar", function()
	eq(Kitchen.lane(KCFG, "Cart"), "Bar:Cart")
	eq(Kitchen.lane(KCFG, "Grill"), nil, "a grill table has no bar")
	eq(Kitchen.lane(KCFG, nil), nil, "no place")
	eq(Kitchen.lane({ Zone = "Kitchen" }, "Cart"), nil, "no bars configured")
	eq(Kitchen.barMakes(KCFG, "Cart", "Drink"), true)
	eq(Kitchen.barMakes(KCFG, "Cart", "Plate"), false, "food is the kitchen's")
	eq(Kitchen.barMakes(KCFG, "Grill", "Drink"), false, "a drink at a grill is the kitchen's")
end)

test("a bar place's drinks are the bar's ticket: no cook, no lift, its Plate and Carry in the lane", function()
	local k, q = barCrew()
	local t = Kitchen.order(k, { owner = "pl", key = "Cart_1", zone = "Rooms", floor = "Lower", place = "Cart",
		seat = "Seat7", isPlayer = true, items = { Drink = 2, Banchan = 1, Plate = 1 } }, 0)
	eq(#t, 3, "fast, cooked and the bar's")
	local fast, cooked, bar = t[1], t[2], t[3]
	eq(fast.items.Banchan, 1)
	eq(fast.items.Drink, nil, "the drinks left the kitchen's fast lane")
	eq(fast.lane, "Kitchen")
	eq(fast.lift, true, "the kitchen's tray still rides down")
	eq(cooked.cooks, true)
	eq(bar.items.Drink, 2)
	eq(bar.lane, "Bar:Cart")
	eq(bar.zone, "Bar:Cart", "carried in the lane, not the table's area")
	eq(bar.cooks, false)
	eq(bar.lift, false, "a bar's tray is walked from the bar")
	eq(bar.place, "Cart")
	eq(bar.seat, "Seat7")
	eq(bar.priority, 1)
	eq(bar.state, "Ready", "straight to the make")
	eq(bar.job.kind, "Plate")
	eq(bar.job.zone, "Bar:Cart")
	eq(bar.job.duration, 2, "the drink's plate time")
	for _, j in Service.open(q, { Kitchen = true }) do
		truthy(j.ticket ~= bar.id, "the pass never sees the bar's make")
	end
end)

test("the bartender makes the drink at its post and walks it to the seat; the servers and the pass never take it", function()
	local k, q, w = barCrew()
	Kitchen.order(k, { owner = "pl", key = "Cart_1", zone = "Rooms", place = "Cart", seat = "Seat7",
		isPlayer = true, items = { Drink = 2 } }, 0)
	-- 0: the bartender takes the make (2 s); 2: done, the Carry posted; 3: taken, to the pickup (arrives 6), to the
	-- seat (arrives 9), sets it down (3 s): served at 12
	local delivered = drive(k, q, w, 0, 20)
	eq(#delivered, 1)
	local tray = delivered[1]
	eq(tray.at, 12)
	eq(tray.lane, "Bar:Cart")
	eq(tray.place, "Cart")
	eq(tray.seat, "Seat7")
	eq(tray.key, "Cart_1")
	eq(tray.lift, false)
	eq(tray.complete, true)
	eq(tray.times.cooked, nil, "no cook stage")
	eq(tray.times.loaded, nil, "no lift stage")
	eq(w.pass.state, "AtPost", "the pass stayed idle")
	eq(w.lower.state, "AtPost", "the lower server stayed idle")
end)

test("with nobody on the lane the bar's jobs wait; the bartender takes no kitchen job", function()
	local k, q, w = crew()
	Kitchen.order(k, { owner = "pl", key = "Cart_1", zone = "Dining", place = "Cart", items = { Drink = 1 } }, 0)
	Kitchen.order(k, { owner = "p2", key = "T2", zone = "Dining", items = { Drink = 1 } }, 0)
	local delivered = drive(k, q, w, 0, 30)
	eq(#delivered, 1, "only the kitchen's drink")
	eq(delivered[1].key, "T2")
	local bartender = Staff.new("bar", "Bartender", { ["Bar:Cart"] = true }, 0)
	Kitchen.order(k, { owner = "p3", key = "T3", zone = "Dining", items = { Drink = 1 } }, 31)
	Staff.update(bartender, q, 31, CFG)
	eq(bartender.job.zone, "Bar:Cart", "it takes the bar's waiting make")
	eq(bartender.job.kind, "Plate")
end)

test("the kitchen's rail and lamps leave the bar's tickets out", function()
	local k, q, w = barCrew()
	Kitchen.order(k, { owner = "pl", key = "Cart_1", zone = "Dining", place = "Cart", items = { Drink = 1, Plate = 1 } }, 0)
	local rail = Kitchen.rail(k)
	eq(#rail, 1, "the cooked plate only")
	eq(rail[1].lane, "Kitchen")
	w.bar = nil
	drive(k, q, { bar = Staff.new("bar", "Bartender", { ["Bar:Cart"] = true }, 0) }, 0, 2)
	local barTicket = Kitchen.of(k, "pl")[2]
	eq(barTicket.state, "Plated", "made, waiting for its carry")
	eq(#Kitchen.lamps(k), 0, "not under the kitchen's lamps")
end)

-- the cart makes every class on its menu (Kit.Food.Menu.BarAllPlaces: cfg.Bar.All)
local function allCart()
	local cfg = table.clone(KCFG)
	cfg.Bar = table.clone(KCFG.Bar)
	cfg.Bar.All = { Cart = true }
	local k, q, w = barCrew()
	k.cfg = cfg
	return k, q, w, cfg
end

test("a bar that makes everything (Bar.All): the whole order is the bar's one ticket, cooked classes made there", function()
	local k, q, _, cfg = allCart()
	eq(Kitchen.barMakes(cfg, "Cart", "Stew"), true)
	eq(Kitchen.barMakes(cfg, "Cart", "Drink"), true)
	eq(Kitchen.barMakes(cfg, "Grill", "Stew"), false, "not a bar place")
	local t = Kitchen.order(k, { owner = "pl", key = "Cart_Garden", zone = "Garden", floor = "Lower", place = "Cart",
		seat = "Lounger3", isPlayer = true, items = { Drink = 2, Plate = 1, Stew = 1 } }, 0)
	eq(#t, 1, "one ticket, the bar's")
	local bar = t[1]
	eq(bar.lane, "Bar:Cart")
	eq(bar.zone, "Bar:Cart")
	eq(bar.cooks, false, "no cook stage: the bar makes it")
	eq(bar.lift, false)
	eq(bar.items.Stew, 1)
	eq(bar.job.kind, "Plate")
	eq(bar.job.duration, 45, "the slowest make: the stew's cook (40) and plate (5)")
	for _, j in Service.open(q, { Kitchen = true }) do
		truthy(j.ticket ~= bar.id, "the kitchen never sees it")
	end
end)

test("several keys of one place share its bar's lane and bartender", function()
	local k, q, w = allCart()
	Kitchen.order(k, { owner = "a", key = "Cart_1", zone = "Terrace", place = "Cart", seat = "Stool1", isPlayer = true,
		items = { Drink = 1 } }, 0)
	Kitchen.order(k, { owner = "b", key = "Cart_Garden", zone = "Garden", place = "Cart", seat = "Lounger3",
		isPlayer = true, items = { Drink = 1 } }, 0)
	Kitchen.order(k, { owner = "c", key = "Cart_Lounge", zone = "Lounge", place = "Cart", seat = "Sofa2",
		isPlayer = true, items = { Plate = 1 } }, 0)
	for _, owner in { "a", "b", "c" } do
		eq(Kitchen.of(k, owner)[1].lane, "Bar:Cart", owner .. "'s ticket")
	end
	local delivered = drive(k, q, w, 0, 200)
	eq(#delivered, 3, "the one bartender serves all three keys")
	local keys = {}
	for _, tray in delivered do
		keys[tray.key] = tray.seat
		eq(tray.lane, "Bar:Cart")
	end
	eq(keys.Cart_1, "Stool1")
	eq(keys.Cart_Garden, "Lounger3")
	eq(keys.Cart_Lounge, "Sofa2")
	eq(w.pass.state, "AtPost", "the pass stayed idle")
end)

-- a second bar that makes everything, on a floor the service lift does not serve (as the park's jeongja, brief 67): its
-- own lane, made and carried by its own bartender alone, with no lift stage and no ride; catches its order falling
-- back to the kitchen or to the other bar's bartender
test("a second all-bar place on a floor with no ride: its own lane, made and carried by its own bartender alone", function()
	local cfg = table.clone(KCFG)
	cfg.Bar = table.clone(KCFG.Bar)
	cfg.Bar.Places = { Cart = true, Pavilion = true }
	cfg.Bar.All = { Cart = true, Pavilion = true }
	local k, q, w = crew()
	k.cfg = cfg
	local cart = Staff.new("cart", "Bartender", { ["Bar:Cart"] = true }, 0, nil, 2)
	w.bar = Staff.new("tea", "Bartender", { ["Bar:Pavilion"] = true, Pavilion = true }, 0, nil, 2)
	eq(Kitchen.ride(cfg, "Park"), nil, "no ride to the park's floor")
	local t = Kitchen.order(k, { owner = "pl", key = "Pavilion_1", zone = "Pavilion", floor = "Park",
		place = "Pavilion", seat = "Cushion1", isPlayer = true, items = { Drink = 1, Stew = 1 } }, 0)
	eq(#t, 1, "one ticket, the pavilion bar's")
	local bar = t[1]
	eq(bar.lane, "Bar:Pavilion")
	eq(bar.zone, "Bar:Pavilion")
	eq(bar.floor, "Park")
	eq(bar.lift, false, "no lift stage")
	eq(bar.rideAlong, nil, "no ride")
	Staff.update(cart, q, 0, CFG)
	eq(cart.job, nil, "the cart's bartender takes none of it")
	local delivered = drive(k, q, w, 0, 200)
	eq(#delivered, 1)
	eq(delivered[1].lane, "Bar:Pavilion")
	eq(delivered[1].seat, "Cushion1")
	eq(delivered[1].times.loaded, nil, "never loaded into the service car")
	eq(w.pass.state, "AtPost", "the pass stayed idle")
	eq(w.main.state, "AtPost", "the servers stayed idle")
	eq(w.lower.state, "AtPost", "the servers stayed idle")
end)

-- ---------------------------------------------------------------- moving a place (brief 22 item 38)
test("split: the drinks of a fast ticket become their own ticket and batch at the pass; the banchan stay", function()
	local k, q = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 2, Banchan = 1 } }, 0)[1]
	local n = Kitchen.split(k, t, { Drink = 2 }, 1) :: any
	truthy(n and n ~= t, "a new ticket")
	eq(n.items.Drink, 2)
	eq(n.items.Banchan, nil)
	eq(t.items.Banchan, 1)
	eq(t.items.Drink, nil)
	eq(n.plateTime, 2, "the drink's own plate time")
	eq(t.plateTime, 3, "the banchan's")
	truthy(n.batch ~= t.batch, "a batch of its own")
	eq(n.state, "Ready")
	eq(n.owner, "p1")
	eq(n.key, "T1")
	eq(#q.jobs, 2, "a Plate job each")
	eq(Kitchen.split(k, t, { Drink = 1 }, 1), nil, "no drinks left to split")
	eq(Kitchen.split(k, t, { Banchan = 1 }, 1), t, "all of it: the ticket itself")
end)

test("canSplit: a ticket with a filled tray is not split, or its items are laid at both tables", function()
	local k = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 2, Banchan = 1 } }, 0)[1]
	eq(Kitchen.canSplit(t, { Drink = 2 }, true), false, "part of a filled ticket stays whole")
	eq(Kitchen.canSplit(t, { Drink = 2 }, false), true, "no tray yet: it splits")
	eq(Kitchen.canSplit(t, { Drink = 2, Banchan = 1 }, true), true, "all of it moves whole")
end)

test("rekey: a ticket goes to another table; its Carry walks to the new zone, and its tray is laid there", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Rooms", seat = "S1", items = { Drink = 1 } }, 0)[1]
	truthy(Kitchen.rekey(k, t, { key = "T2", seat = "S2", zone = "Dining" }, 1), "moved")
	eq(t.key, "T2")
	eq(t.seat, "S2")
	eq(t.zone, "Dining")
	eq(k.batches[1].key, "T2", "the batch follows its only ticket")
	local delivered = drive(k, q, w, 0, 60)
	eq(#delivered, 1, "the main server (Dining) carried it")
	eq(delivered[1].key, "T2")
	eq(delivered[1].seat, "S2")
end)

test("rekey: a Carry already taken keeps its taker and age; only its zone moves", function()
	local k, q, w = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1 } }, 0)[1]
	for now = 0, 60 do
		drive(k, q, w, now, now)
		if t.state == "Carried" then
			break
		end
	end
	eq(t.state, "Carried")
	local job = t.job :: any
	local posted = job.posted
	truthy(Kitchen.rekey(k, t, { key = "T2", seat = "S2", zone = "Bar2" }, 70), "moved")
	eq(t.job, job, "the same job")
	eq(job.zone, "Bar2")
	eq(job.staff, "main", "its taker kept")
	eq(job.posted, posted, "its age kept")
end)

test("rekey to another floor: before plating the ticket takes the new floor's ride; a plated tray is refused", function()
	local k = crew()
	local t = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { MeatSet = 1 } }, 0)[1]
	eq(t.stage, "cook")
	truthy(Kitchen.rekey(k, t, { key = "R1", seat = "S", zone = "Rooms", floor = "Lower" }, 1), "moved on the line")
	eq(t.floor, "Lower")
	eq(t.lift, true, "it rides the service lift now")
	local k2, q2, w2 = crew()
	local u = Kitchen.order(k2, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1 } }, 0)[1]
	drive(k2, q2, { pass = w2.pass }, 0, 10)
	eq(u.state, "Plated")
	eq(Kitchen.rekey(k2, u, { key = "R1", seat = "S", zone = "Rooms", floor = "Lower" }, 11), false, "plated: refused")
	eq(u.key, "T1", "unchanged")
	eq(u.lift, false)
end)

test("rekey: the batch keeps its table while another of its tickets stays; the moved one takes its own", function()
	local k = crew()
	local ts = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1, MeatSet = 1 } }, 0)
	eq(#ts, 2)
	truthy(Kitchen.rekey(k, ts[1], { key = "T2", seat = "S2", zone = "Dining" }, 1), "moved")
	eq(k.batches[1].key, "T1")
	eq(Kitchen.openOrders(k, "T1"), 1)
	eq(#k.batches, 2, "a batch of its own")
	truthy(ts[1].batch ~= ts[2].batch, "the moved ticket's batch is not the meat's")
	eq(k.batches[2].key, "T2")
	eq(k.batches[1].open, 1, "the meat")
	eq(k.batches[2].open, 1, "the drinks")
	eq(Kitchen.openOrders(k, "T2"), 1, "released at the new table, counted against its cap")
end)

-- an order's drinks moved to T2 while its meat stays at T1 (FoodMoves' whole move of a drinks-only ticket)
local function movedDrinks()
	local k, q, w = crew()
	local ts = Kitchen.order(k, { owner = "p1", key = "T1", zone = "Dining", items = { Drink = 1, MeatSet = 1 } }, 0)
	eq(#ts, 2)
	local drinks, meatTicket = ts[1], ts[2]
	eq(drinks.items.Drink, 1, "the fast ticket first")
	truthy(Kitchen.rekey(k, drinks, { key = "T2", seat = "S2", zone = "Dining" }, 1), "moved")
	return k, q, w, drinks, meatTicket
end

test("rekey then drop at the old table: the moved ticket is still served at the new one", function()
	local k, q, w, drinks = movedDrinks()
	Kitchen.drop(k, "p1", "T1")
	eq(Kitchen.get(k, drinks.id), drinks, "the moved ticket stays")
	eq(Kitchen.openOrders(k, "T1"), 0, "nothing left at T1")
	local delivered = drive(k, q, w, 1, 60)
	eq(#delivered, 1, "the drinks delivered")
	eq(delivered[1].key, "T2")
	eq(delivered[1].complete, true, "its order's last tray")
	eq(#k.tickets, 0)
	eq(#k.batches, 0, "no batch left behind")
end)

test("rekey then drop at the new table: the old table's open orders count only its own and return to 0", function()
	local k, q, w, drinks, meatTicket = movedDrinks()
	Kitchen.drop(k, "p1", "T2")
	eq(Kitchen.get(k, drinks.id), nil, "the moved ticket dropped")
	eq(Kitchen.get(k, meatTicket.id), meatTicket, "the meat stays")
	eq(Kitchen.openOrders(k, "T1"), 1, "the meat's order")
	eq(Kitchen.openOrders(k, "T2"), 0)
	local delivered = drive(k, q, w, 1, 120)
	eq(#delivered, 1, "the meat delivered")
	eq(delivered[1].key, "T1")
	eq(delivered[1].complete, true, "its order's last tray")
	eq(Kitchen.openOrders(k, "T1"), 0, "the cap freed")
	eq(#k.batches, 0, "no batch left behind")
end)

test("Kitchen.STATE names every state in STATES", function()
	eq(Kitchen.STATE.Ready, "Ready")
	for _, name in Kitchen.STATES do
		eq(Kitchen.STATE[name], name, "STATE." .. name)
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
