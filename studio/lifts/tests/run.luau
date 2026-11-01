-- Offline tests for the lifts' dispatch (phase 5o: the pure module Dispatch, and with it the Scan's doorway cap,
-- Lifts.doorBlocks). Run from the repo root:
--     luau studio/lifts/tests/run.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), so the expectations don't move when Kit is tuned.
local Dispatch = require("../Dispatch")
local Lifts = require("../Lifts") -- the pure part: the doorway's hold cap (Lifts.doorBlocks)

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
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

-- a seeded generator with Random's NextNumber (a 31-bit LCG: deterministic, good enough for tests)
local function rngOf(seed: number)
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local r = {}
	function r:NextNumber(lo: number?, hi: number?): number
		state = (state * 48271) % 2147483647
		local a, b = lo or 0, hi or 1
		return a + (b - a) * (state / 2147483647)
	end
	return r
end

-- a hall call's way as the event text names it
local WAY_NAME = { [1] = "up", [-1] = "down" }
local UP, DOWN = 1, -1

-- one event as text: kind, car, time and its payload
local function fmt(e): string
	local detail = ""
	if e.kind == "RideStart" then
		detail = string.format(" %s>%s d=%s", e.from, e.to, e.duration)
	elseif e.kind == "RideEnd" then
		detail = " " .. e.at
	elseif e.kind == "DoorsOpening" or e.kind == "DoorsClosing" then
		detail = string.format(" %s from=%s d=%s", e.floor, e.from, e.duration)
	elseif e.kind == "HallServed" then
		detail = " " .. e.floor .. " " .. WAY_NAME[e.dir]
	else
		detail = " " .. e.floor
	end
	return string.format("%s %s t=%s%s", e.kind, e.car, e.t, detail)
end

local function lines(events): { string }
	local out = {}
	for _, e in events do
		table.insert(out, fmt(e))
	end
	return out
end

local function same(actual: { string }, expected: { string }, what: string)
	local a, b = table.concat(actual, "\n"), table.concat(expected, "\n")
	if a ~= b then
		error(what .. ":\nexpected\n" .. b .. "\ngot\n" .. a, 2)
	end
end

local function ofKind(events, kind: string, car: string?)
	local out = {}
	for _, e in events do
		if e.kind == kind and (car == nil or e.car == car) then
			table.insert(out, e)
		end
	end
	return out
end

local function ofCar(events, car: string)
	local out = {}
	for _, e in events do
		if e.car == car then
			table.insert(out, e)
		end
	end
	return out
end

-- every ordered pair of floors has its own ride time (the sum of an upward-weighted distance and a base), as a
-- function and as a table
local FLOORS = { "G", "150", "151", "181" }
local POS = {}
for i, f in FLOORS do
	POS[f] = i
end
local function rideFn(a: string, b: string): number
	return 2 * math.abs(POS[a] - POS[b]) + 0.25 * POS[a] + 1
end
local RIDE_TABLE = {}
for _, a in FLOORS do
	RIDE_TABLE[a] = {}
	for _, b in FLOORS do
		if a ~= b then
			RIDE_TABLE[a][b] = rideFn(a, b)
		end
	end
end
local CFG = { floors = FLOORS, ride = rideFn, dwell = 6, doorTime = 2, reopenLimit = 2, strandTimeout = 20,
	arrivalLoadMax = 10 }
local CFG_TABLE = { floors = FLOORS, ride = RIDE_TABLE, dwell = 6, doorTime = 2, reopenLimit = 2, strandTimeout = 20,
	arrivalLoadMax = 10 }
local STOP = CFG.doorTime + CFG.dwell + CFG.doorTime

local function bank(ids: { string }, homes: { [string]: string }?, cfg: any?)
	local h = homes or {}
	for _, id in ids do
		h[id] = h[id] or "G"
	end
	return Dispatch.new(cfg or CFG, ids, h)
end

-- ---------------------------------------------------------------- one car
test("one car serves a hall call, then a car call: events and times", function()
	local d = bank({ "A" })
	eq(d:hall("150", UP, 0), "A", "locked to A")
	truthy(d:lit("150") and d:lit("150", UP) and not d:lit("150", DOWN), "the lamp up is lit")
	eq(d:lamp("150", UP), "A", "its lamp names A")
	same(lines(d:step(0)), { "RideStart A t=0 G>150 d=3.25" }, "leaves at once")
	local st = d:state("A")
	truthy(st.riding and st.from == "G" and st.to == "150" and st.t0 == 0 and st.duration == 3.25, "ride display values")
	eq(st.dir, 1, "dir up")
	eq(st.doors, "Closed")
	same(lines(d:step(5.25)), {
		"RideEnd A t=3.25 150",
		"DoorsOpening A t=3.25 150 from=0 d=2",
		"HallServed A t=3.25 150 up",
		"DoorsOpen A t=5.25 150",
	}, "arrives, opens")
	eq(d:lit("150"), false, "the lamp is out")
	eq(d:lamp("150", UP), nil, "no lamp")
	eq(d:shown("150", UP), "A", "its display still names A while A stands open for it")
	d:car("A", "181", 6)
	same(lines(d:step(100)), {
		"DoorsClosing A t=11.25 150 from=1 d=2",
		"DoorsClosed A t=13.25 150",
		"RideStart A t=13.25 150>181 d=5.5",
		"RideEnd A t=18.75 181",
		"DoorsOpening A t=18.75 181 from=0 d=2",
		"CarCallServed A t=18.75 181",
		"DoorsOpen A t=20.75 181",
		"DoorsClosing A t=26.75 181 from=1 d=2",
		"DoorsClosed A t=28.75 181",
	}, "dwell, ride, dwell, idle")
	st = d:state("A")
	truthy(not st.riding and st.doors == "Closed" and st.floor == "181" and st.dir == 0, "idle at 181")
	eq(#st.calls, 0, "no calls pending")
end)

test("state: pending car calls and the door's fraction while it moves", function()
	local d = bank({ "A" }, { A = "150" })
	d:car("A", "G", 0)
	d:car("A", "181", 0)
	eq(table.concat(d:state("A").calls, ","), "G,181", "calls in floor order")
	d:doorOpen("A", 0)
	d:step(0)
	local st = d:state("A")
	truthy(st.doors == "Opening" and st.doorFrom == 0 and st.doorDuration == 2 and st.doorT0 == 0, "opening values")
end)

-- ---------------------------------------------------------------- collective control
test("collective: the car serves the stops above in order, then reverses for the one below", function()
	local d = bank({ "A" }, { A = "150" })
	d:car("A", "G", 0)
	d:car("A", "181", 0)
	d:car("A", "151", 0)
	local order = {}
	for _, e in ofKind(d:step(500), "RideEnd") do
		table.insert(order, e.at)
	end
	same(order, { "151", "181", "G" }, "stops")
end)

test("collective: a ride goes from stop to stop, not straight to the last", function()
	local d = bank({ "A" })
	d:car("A", "151", 0)
	d:car("A", "150", 0)
	d:car("A", "181", 0)
	local hops = {}
	for _, e in ofKind(d:step(500), "RideStart") do
		table.insert(hops, e.from .. ">" .. e.to)
	end
	same(hops, { "G>150", "150>151", "151>181" }, "hops")
end)

test("collective: a stop added behind a ride's destination waits for the reversal", function()
	local d = bank({ "A" })
	d:car("A", "181", 0)
	local events = d:step(0)
	d:car("A", "151", 1)
	table.move(d:step(500), 1, 100, #events + 1, events)
	local rides = {}
	for _, e in ofKind(events, "RideStart") do
		table.insert(rides, e.from .. ">" .. e.to)
	end
	same(rides, { "G>181", "181>151" }, "hops")
end)

-- ---------------------------------------------------------------- assignment
test("two hall calls at once go to two different cars", function()
	local d = bank({ "A", "B", "C" })
	d:hall("150", UP, 0)
	d:hall("151", UP, 0)
	local rides = ofKind(d:step(0), "RideStart")
	eq(#rides, 2, "two rides")
	truthy(rides[1].car ~= rides[2].car, "different cars")
	eq(rides[1].car .. rides[1].to, "A150")
	eq(rides[2].car .. rides[2].to, "B151")
end)

test("ties go to the lower car index (index, not id order)", function()
	local d = bank({ "C", "A", "B" })
	d:hall("181", DOWN, 0)
	local rides = ofKind(d:step(0), "RideStart")
	eq(#rides, 1, "one ride")
	eq(rides[1].car, "C", "the first car of the bank")
end)

test("the nearer idle car takes the call", function()
	local d = bank({ "A", "B", "C" }, { A = "181", B = "151", C = "G" })
	d:hall("150", UP, 0)
	local rides = ofKind(d:step(0), "RideStart")
	eq(rides[1].car .. rides[1].from, "CG", "the car with the shortest ride")
end)

test("a moving car with the floor ahead takes the call over an idle car", function()
	local d = bank({ "A", "B" })
	d:car("A", "150", 0)
	d:car("A", "181", 0)
	d:step(0)
	eq(d:hall("150", UP, 0.5), "A", "locked to A, which stops there on its way up")
	local events = d:step(100)
	eq(#ofKind(events, "RideStart", "B"), 0, "B never moves")
	eq(#ofKind(events, "HallServed", "A"), 1, "A serves the lamp on its way")
	eq(ofKind(events, "HallServed", "A")[1].t, 3.25, "when it opens at 150")
end)

test("an idle car beats a busy car that would only reach the floor after its stops", function()
	local d = bank({ "A", "B" }, { A = "G", B = "181" })
	d:car("A", "150", 0)
	d:car("A", "181", 0)
	d:step(0)
	d:hall("151", DOWN, 0.5)
	local rides = ofKind(d:step(0.5), "RideStart", "B")
	eq(#rides, 1, "B rides")
	eq(rides[1].from .. ">" .. rides[1].to, "181>151")
end)

test("a hall call behind a moving car costs the reversal", function()
	local d = bank({ "A", "B" }, { A = "G", B = "181" })
	d:car("A", "151", 0)
	d:step(0)
	d:hall("150", UP, 1)
	-- A: ride to 151 (the rest), a stop, back down to 150 is far costlier than B coming down from 181
	local rides = ofKind(d:step(1), "RideStart", "B")
	eq(#rides, 1, "B takes it")
end)

test("a hall call where a car stands open is served at once and restarts its dwell", function()
	local d = bank({ "A", "B" }, { A = "150", B = "G" })
	d:hall("150", UP, 0)
	same(lines(d:step(2)), {
		"DoorsOpening A t=0 150 from=0 d=2",
		"HallServed A t=0 150 up",
		"DoorsOpen A t=2 150",
	}, "A opens at its own floor")
	eq(d:hall("150", DOWN, 4), "A", "taken at once, either way")
	same(lines(d:step(4)), { "HallServed A t=4 150 down" }, "served at once")
	eq(d:lit("150"), false, "no lamp")
	eq(d:shown("150", DOWN), "A", "served at once: its display names A")
	eq(d:shown("150", UP), "A", "the earlier call's display too, A still open")
	same(lines(d:step(9.9)), {}, "the dwell restarted: still open")
	eq(d:shown("150", DOWN), "A", "still named while open")
	same(lines(d:step(10)), { "DoorsClosing A t=10 150 from=1 d=2" }, "closes 6 s after the call")
	eq(d:shown("150", DOWN), nil, "out as the doors begin to close")
	eq(d:shown("150", UP), nil, "both ways out")
	eq(#ofKind(d:step(100), "RideStart", "B"), 0, "B stayed")
end)

test("a car kept open names its served call; a later call there shows the car that comes", function()
	local d = bank({ "A", "B" }, { A = "150", B = "G" })
	d:hall("150", UP, 0)
	d:step(2)
	eq(d:shown("150", UP), "A", "A open for it")
	d:summon("181", 2) -- B, the only idle car, is reserved: A stays the one open here
	d:step(2)
	same(lines(d:step(8)), { "DoorsClosing A t=8 150 from=1 d=2" }, "A's dwell ends")
	eq(d:shown("150", UP), nil, "A's closing clears it")
	eq(d:hall("150", UP, 9), "A", "A, closing, takes the next at once")
	eq(d:shown("150", UP), "A", "named again as it reopens")
end)

test("a hall call at a floor where a car is closing reopens it", function()
	local d = bank({ "A" }, { A = "150" })
	d:doorOpen("A", 0)
	d:step(8)
	d:hall("150", DOWN, 9)
	same(lines(d:step(10)), {
		"DoorsOpening A t=9 150 from=0.5 d=1",
		"HallServed A t=9 150 down",
		"DoorsOpen A t=10 150",
	}, "reopened from half closed")
end)

-- ---------------------------------------------------------------- directions and locked calls
-- the lamps of every floor and way are consistent: each is nil (not lit), "" (lit, unassigned: only while every car is
-- reserved or kept) or a car that is neither reserved nor kept; lit agrees with them; and an assignment, once made, is
-- the one it had (locks: the cars seen so far by floor and way, kept by the caller across checks)
local function consistent(d, ids: { string }, floors: { string }, locks: { [string]: string }?)
	local free = false
	for _, id in ids do
		local st = d:state(id)
		free = free or not (st.reserved or st.kept)
	end
	for i, f in floors do
		local any = false
		for _, way in { UP, DOWN } do
			local offered = if way == UP then i < #floors else i > 1
			local lamp = if offered then d:lamp(f, way) else nil
			local key = f .. " " .. WAY_NAME[way]
			eq(d:lit(f, way), lamp ~= nil, key .. ": lit agrees with its lamp")
			local shown = if offered then d:shown(f, way) else nil
			if lamp ~= nil then
				eq(shown, lamp, key .. ": shown is the lamp while lit")
			elseif shown ~= nil then
				local st = d:state(shown)
				truthy(st.floor == f and not st.riding and (st.doors == "Opening" or st.doors == "Open"),
					key .. ": shown names " .. shown .. ", not open there")
			end
			if lamp == "" then
				truthy(not free, key .. ": unassigned while a car is free")
				truthy(locks == nil or locks[key] == nil, key .. ": a locked call went back to unassigned")
			elseif lamp ~= nil then
				local st = d:state(lamp)
				truthy(not st.reserved and not st.kept, key .. ": locked to a reserved or kept car")
				if locks then
					truthy(locks[key] == nil or locks[key] == lamp, key .. ": reassigned from " .. tostring(locks[key]))
					locks[key] = lamp
				end
			elseif locks then
				locks[key] = nil
			end
			any = any or lamp ~= nil
		end
		eq(d:lit(f), any, f .. ": lit (either way) agrees")
	end
end

test("a locked call holds: another car opening at its floor does not serve it; its own car does", function()
	local d = bank({ "A", "B" }, { A = "G", B = "150" })
	eq(d:summon("151", 0), "B", "B is reserved at 151, so the call goes to A")
	eq(d:hall("151", UP, 0), "A", "locked to A")
	same(lines(d:step(0)), { "RideStart A t=0 G>151 d=5.25" }, "A rides")
	d:release("B", 1)
	d:doorOpen("B", 1) -- B, free now, opens at 151 while A comes
	same(lines(d:step(1)), { "DoorsOpening B t=1 151 from=0 d=2" }, "B opens; no HallServed")
	eq(d:lamp("151", UP), "A", "still A's")
	eq(d:hall("151", UP, 2), "A", "a second press up joins A's call, though B stands open there")
	eq(d:hall("151", DOWN, 2), "B", "a new call down is taken at once by B")
	same(lines(d:step(2)), { "HallServed B t=2 151 down" }, "only the down lamp goes out")
	consistent(d, { "A", "B" }, FLOORS)
	same(lines(ofKind(d:step(100), "HallServed")), { "HallServed A t=5.25 151 up" }, "A serves its call as it opens")
	eq(d:lit("151"), false, "both out")
end)

test("a second call the same way joins: no new assignment, nothing else changes", function()
	local d = bank({ "A", "B" })
	eq(d:hall("181", DOWN, 0), "A", "locked to A")
	local events = d:step(0)
	eq(d:hall("181", DOWN, 0.5), "A", "joined")
	eq(d:hall("181", DOWN, 1), "A", "joined again")
	table.move(d:step(100), 1, 100, #events + 1, events)
	eq(#ofKind(events, "RideStart", "B"), 0, "B never moves")
	same(lines(ofKind(events, "HallServed")), { "HallServed A t=7.25 181 down" }, "one call, served once")
	consistent(d, { "A", "B" }, FLOORS)
end)

test("both ways at a middle floor: lit, locked and served independently", function()
	local floors = { "150", "151", "181" }
	local cfg = table.clone(CFG)
	cfg.floors = floors
	local d = Dispatch.new(cfg, { "A", "B" }, { A = "181", B = "150" })
	eq(d:summon("150", 0), "B", "B reserved at 150: the up call goes to A")
	eq(d:hall("151", UP, 0), "A", "up: A")
	d:release("B", 0)
	eq(d:hall("151", DOWN, 0), "B", "down: B, nearer (3.5 s against A's 4)")
	truthy(d:lit("151", UP) and d:lit("151", DOWN) and d:lit("151"), "both lit")
	eq(d:lamp("151", UP) .. d:lamp("151", DOWN), "AB", "each its own car")
	consistent(d, { "A", "B" }, floors)
	local events = d:step(100)
	same(lines(ofKind(events, "HallServed")), { "HallServed B t=3.5 151 down", "HallServed A t=4 151 up" },
		"B's opening serves only its own call; A's then serves the up call")
	-- one car holding both ways at a floor serves both as it opens there
	local e = Dispatch.new(cfg, { "A" }, { A = "181" })
	e:hall("151", UP, 0)
	e:hall("151", DOWN, 0)
	same(lines(ofKind(e:step(100), "HallServed")), { "HallServed A t=4 151 up", "HallServed A t=4 151 down" },
		"both at one opening")
	-- a way the floor's panel lacks is an error
	truthy(not pcall(e.hall, e, "181", UP, 101), "no up on the top floor")
	truthy(not pcall(e.hall, e, "150", DOWN, 101), "no down on the bottom floor")
	truthy(not pcall(e.hall, e, "151", 0, 101), "no way 0")
end)

test("direction: a call against the car's way is met on its way back, one its way on the way there", function()
	-- a down call at 150 while A rides up to 181: it passes 150 and comes back down
	local d = bank({ "A" })
	d:car("A", "181", 0)
	d:hall("150", DOWN, 0)
	local hops = {}
	for _, e in ofKind(d:step(500), "RideStart") do
		table.insert(hops, e.from .. ">" .. e.to)
	end
	same(hops, { "G>181", "181>150" }, "up to 181 first")
	-- an up call there: it stops on the way
	local e = bank({ "A" })
	e:car("A", "181", 0)
	e:hall("150", UP, 0)
	hops = {}
	for _, ev in ofKind(e:step(500), "RideStart") do
		table.insert(hops, ev.from .. ">" .. ev.to)
	end
	same(hops, { "G>150", "150>181" }, "stops at 150 on the way up")
	-- down calls above an idle car: it rides to the highest first and meets the rest coming down
	local f = bank({ "A" })
	f:hall("150", DOWN, 0)
	f:hall("181", DOWN, 0)
	hops = {}
	for _, ev in ofKind(f:step(500), "RideStart") do
		table.insert(hops, ev.from .. ">" .. ev.to)
	end
	same(hops, { "G>181", "181>150" }, "the turn at 181")
	-- a car stopping at the floor anyway (its car call there) serves a call either way as it opens
	local g = bank({ "A", "B" })
	g:car("A", "150", 0)
	g:car("A", "181", 0)
	g:step(0)
	eq(g:hall("150", DOWN, 0.5), "A", "A opens there anyway: the cheapest")
	same(lines(ofKind(g:step(100), "HallServed")), { "HallServed A t=3.25 150 down" }, "served at its opening")
	-- the cost follows the routing: a call against a moving car's way, with an idle car free, goes to the idle car
	local h = bank({ "A", "B" })
	h:car("A", "181", 0)
	h:step(0)
	eq(h:hall("150", DOWN, 0.5), "B", "A would meet it only after 181")
end)

test("an NPC party's call waits unassigned while every car is reserved; locked on the first release", function()
	local d = bank({ "A", "B" }, { A = "G", B = "181" })
	eq(d:summon("150", 0), "A")
	eq(d:summon("181", 0), "B")
	eq(d:hall("151", UP, 1), "", "unassigned")
	eq(d:lamp("151", UP), "", "lit with no car")
	consistent(d, { "A", "B" }, FLOORS)
	same(lines(d:step(50)), {}, "nothing moves")
	d:release("B", 60)
	eq(d:lamp("151", UP), "B", "locked to B, the first released")
	same(lines(d:step(60)), { "RideStart B t=60 181>151 d=4" }, "B rides")
	d:release("A", 61)
	eq(d:lamp("151", UP), "B", "still B's, though A, nearer, is free now")
	same(lines(ofKind(d:step(100), "HallServed")), { "HallServed B t=64 151 up" }, "B serves it")
end)

-- ---------------------------------------------------------------- players win
local PLAYER = true

test("players win: with every car reserved, a player's hall call takes the nearest reserved car at once", function()
	local d = bank({ "A", "B" }, { A = "G", B = "181" })
	eq(d:summon("150", 0), "A")
	eq(d:summon("181", 0), "B")
	eq(d:hall("151", UP, 1, PLAYER), "A", "locked to A at once: the cheaper of the two reserved cars")
	eq(d:state("A").reserved, false, "A's reservation is over")
	eq(d:state("B").reserved, true, "B stays reserved")
	eq(d:lamp("151", UP), "A", "the lamp names A")
	consistent(d, { "A", "B" }, FLOORS)
	same(lines(d:step(100)), {
		"Unreserved A t=1 150",
		"RideStart A t=1 150>151 d=3.5",
		"RideEnd A t=4.5 151",
		"DoorsOpening A t=4.5 151 from=0 d=2",
		"HallServed A t=4.5 151 up",
		"DoorsOpen A t=6.5 151",
		"DoorsClosing A t=12.5 151 from=1 d=2",
		"DoorsClosed A t=14.5 151",
	}, "the runtime hears A is taken; A answers the call")
	-- the party whose car was taken summons again: nothing free while A answers, then A once it is idle
	local e = bank({ "A", "B" }, { A = "G", B = "181" })
	e:summon("150", 0)
	e:summon("181", 0)
	e:hall("151", UP, 1, PLAYER)
	eq(e:summon("150", 2), nil, "A answers the call, B is reserved: the party waits")
	e:step(100)
	eq(e:summon("150", 100), "A", "the party's next car: A, idle again")
end)

test("players win: an NPC party's call takes no reserved car; a player's press of the same call does", function()
	local d = bank({ "A", "B" }, { A = "G", B = "181" })
	d:summon("150", 0)
	d:summon("181", 0)
	eq(d:hall("151", UP, 1), "", "a party's call waits")
	same(lines(d:step(5)), {}, "nothing moves")
	eq(d:hall("151", UP, 5, PLAYER), "A", "a player presses it: A is taken")
	eq(#ofKind(d:step(100), "HallServed", "A"), 1, "A serves it")
end)

test("players win: a firm, occupied or opened reservation is never taken; the call waits for a release", function()
	local d = bank({ "A", "B", "C" }, { A = "G", B = "150", C = "181" })
	eq(d:summon("G", 0), "A")
	eq(d:summon("150", 0), "B")
	eq(d:summon("181", 0), "C")
	d:firm("A", 0)
	d:occupied("B", true)
	d:open("C", 0)
	d:step(3)
	eq(d:hall("151", UP, 3, PLAYER), "", "A is firm, B occupied, C open: the call waits")
	eq(d:state("A").reserved and d:state("B").reserved and d:state("C").reserved, true, "all three stay reserved")
	same(lines(d:step(10)), {}, "nothing moves")
	d:release("A", 10)
	eq(d:lamp("151", UP), "A", "locked to A on its release")
	d:summon("G", 20)
	eq(d:state("A").reserved, false, "busy with the call: not summoned")
	-- a release ends firmness: summoned again, the car may be taken
	local e = bank({ "A" })
	e:summon("150", 0)
	e:firm("A", 0)
	e:release("A", 1)
	e:summon("150", 2)
	eq(e:hall("181", DOWN, 3, PLAYER), "A", "summoned again after a release: not firm, taken")
end)

test("players win: a car riding shut to its party's floor is taken; its car call stays a stop (one car)", function()
	local d = bank({ "A" })
	eq(d:summon("G", 0), "A")
	d:car("A", "151", 0)
	same(lines(d:step(0)), { "RideStart A t=0 G>151 d=5.25" }, "riding shut to its party's floor")
	eq(d:hall("181", DOWN, 1, PLAYER), "A", "taken while riding")
	local events = d:step(100)
	same(lines(ofKind(events, "Unreserved")), { "Unreserved A t=1 G" }, "taken from its ride's start floor")
	same(lines(ofKind(events, "CarCallServed")), { "CarCallServed A t=5.25 151" }, "it opens at 151, its car call")
	local hops = {}
	for _, ev in ofKind(events, "RideStart") do
		table.insert(hops, ev.from .. ">" .. ev.to)
	end
	same(hops, { "151>181" }, "then on to 181")
	same(lines(ofKind(events, "HallServed")), { "HallServed A t=19 181 down" }, "the call served")
end)

test("rider keep: no keep while the car holds a locked call; the rider rides on, kept where it ends", function()
	local d = bank({ "A", "B" }, { A = "151", B = "G" })
	eq(d:summon("G", 0), "B", "B reserved: the call goes to A")
	d:aboard("A", true, 0)
	d:car("A", "181", 0)
	eq(d:hall("150", DOWN, 0), "A", "locked to A")
	same(lines(d:step(5.75)), {
		"RideStart A t=0 151>181 d=3.75",
		"RideEnd A t=3.75 181",
		"DoorsOpening A t=3.75 181 from=0 d=2",
		"CarCallServed A t=3.75 181",
		"DoorsOpen A t=5.75 181",
	}, "up to 181 first, the player aboard")
	eq(d:state("A").kept, false, "no keep: the 150 call is A's")
	d:aboard("A", true, 7) -- found aboard again: still no keep
	eq(d:state("A").kept, false, "still none")
	consistent(d, { "A", "B" }, FLOORS)
	same(lines(d:step(23.75)), {
		"DoorsClosing A t=11.75 181 from=1 d=2",
		"DoorsClosed A t=13.75 181",
		"RideStart A t=13.75 181>150 d=6",
		"RideEnd A t=19.75 150",
		"DoorsOpening A t=19.75 150 from=0 d=2",
		"HallServed A t=19.75 150 down",
		"DoorsOpen A t=21.75 150",
	}, "the plain dwell, then on to 150 with the player")
	truthy(d:state("A").kept, "nothing left: kept at 150")
	eq(d:hall("150", DOWN, 24), "", "a new call there is not the kept car's (B is reserved)")
	consistent(d, { "A", "B" }, FLOORS)
end)

-- ---------------------------------------------------------------- doors
test("doorOpen reopens closing doors from where they are, and holds open doors", function()
	local d = bank({ "A" }, { A = "150" })
	d:doorOpen("A", 0)
	same(lines(d:step(9)), {
		"DoorsOpening A t=0 150 from=0 d=2",
		"DoorsOpen A t=2 150",
		"DoorsClosing A t=8 150 from=1 d=2",
	}, "opens, dwells, starts closing")
	d:doorOpen("A", 9)
	same(lines(d:step(10)), {
		"DoorsOpening A t=9 150 from=0.5 d=1",
		"DoorsOpen A t=10 150",
	}, "reopens half way")
	d:doorOpen("A", 14)
	same(lines(d:step(19.9)), {}, "held: still open")
	same(lines(d:step(20)), { "DoorsClosing A t=20 150 from=1 d=2" }, "closes a dwell after the hold")
end)

test("doorClose cuts the dwell to the door time, also while the doors open", function()
	local d = bank({ "A" }, { A = "150" })
	d:doorOpen("A", 0)
	d:step(3)
	d:doorClose("A", 3)
	same(lines(d:step(5)), { "DoorsClosing A t=5 150 from=1 d=2" }, "dwell cut to doorTime from the press")
	local e = bank({ "A" }, { A = "150" })
	e:doorOpen("A", 0)
	e:doorClose("A", 1)
	same(lines(e:step(4)), {
		"DoorsOpening A t=0 150 from=0 d=2",
		"DoorsOpen A t=2 150",
		"DoorsClosing A t=4 150 from=1 d=2",
	}, "pressed while opening")
	local f = bank({ "A" }, { A = "150" })
	f:doorOpen("A", 0)
	f:step(7.5)
	f:doorClose("A", 7.5)
	same(lines(ofKind(f:step(8), "DoorsClosing")), { "DoorsClosing A t=8 150 from=1 d=2" }, "a short dwell stays short")
end)

test("blocked reopens closing doors up to reopenLimit, and holds open doors", function()
	local d = bank({ "A" }, { A = "150" })
	d:doorOpen("A", 0)
	local events = d:step(8.5)
	d:blocked("A", 8.5)
	table.move(d:step(15), 1, 100, #events + 1, events)
	d:blocked("A", 15.5)
	table.move(d:step(100), 1, 100, #events + 1, events)
	same(lines(ofKind(events, "DoorsOpening")), {
		"DoorsOpening A t=0 150 from=0 d=2",
		"DoorsOpening A t=8.5 150 from=0.75 d=0.5",
		"DoorsOpening A t=15.5 150 from=0.75 d=0.5",
	}, "two reopens")
	-- a third press during the next closing is ignored: the closing runs to DoorsClosed
	local e = bank({ "A" }, { A = "150" })
	e:doorOpen("A", 0)
	e:step(8.5)
	e:blocked("A", 8.5)
	e:step(15.5)
	e:blocked("A", 15.5)
	e:step(22.5)
	e:blocked("A", 22.5)
	e:blocked("A", 22.75)
	same(lines(ofKind(e:step(100), "DoorsClosed")), { "DoorsClosed A t=24 150" }, "third and fourth presses ignored")
	local f = bank({ "A" }, { A = "150" })
	f:doorOpen("A", 0)
	f:step(7)
	f:blocked("A", 7)
	same(lines(ofKind(f:step(100), "DoorsClosing")), { "DoorsClosing A t=13 150 from=1 d=2" }, "open doors hold a dwell")
end)

-- ---------------------------------------------------------------- summon
test("summon gives an empty idle car at the floor instantly, doors closed; it stays until released", function()
	local d = bank({ "A", "B", "C" }, { A = "G", B = "150", C = "181" })
	eq(d:summon("151", 0), "B", "the nearest empty idle car")
	local st = d:state("B")
	truthy(st.floor == "151" and st.doors == "Closed" and not st.riding and st.reserved, "moved, closed, reserved")
	same(lines(d:step(0)), {}, "no event: the runtime moves the car itself")
	d:open("B", 1)
	same(lines(d:step(100)), {
		"DoorsOpening B t=1 151 from=0 d=2",
		"DoorsOpen B t=3 151",
	}, "opens, then holds open while reserved")
	d:doorClose("B", 100)
	same(lines(d:step(101)), {}, "doorClose is ignored while reserved")
	d:release("B", 101)
	same(lines(d:step(110)), {
		"DoorsClosing B t=107 151 from=1 d=2",
		"DoorsClosed B t=109 151",
	}, "released: the dwell restarts, then it closes")
end)

test("summon gives nil when every car is busy, occupied or holding stops", function()
	local d = bank({ "A", "B", "C" })
	d:hall("181", DOWN, 0)
	d:step(0)
	d:occupied("B", true)
	d:doorOpen("C", 0)
	eq(d:summon("G", 1), nil, "A rides, B is occupied, C is open")
	d:occupied("B", false)
	eq(d:summon("G", 1), "B", "an emptied idle car is free")
	local e = bank({ "A" })
	e:car("A", "150", 0)
	eq(e:summon("151", 0), nil, "a car with a stop pending is not free")
	e:step(0)
	eq(e:summon("151", 0.5), nil, "nor is one riding")
end)

test("a reserved car takes no hall calls until released", function()
	local d = bank({ "A" })
	eq(d:summon("150", 0), "A")
	eq(d:hall("181", DOWN, 1), "", "unassigned")
	same(lines(d:step(50)), {}, "nothing moves")
	truthy(d:lit("181"), "the lamp stays lit")
	d:release("A", 60)
	same(lines(d:step(60)), { "RideStart A t=60 150>181 d=5.5" }, "released: it takes the waiting call")
	-- and another car takes it when one is free, though the reserved one stands open at the floor
	local e = bank({ "A", "B" }, { A = "G", B = "181" })
	eq(e:summon("150", 0), "A")
	e:open("A", 0)
	e:step(2)
	e:hall("150", UP, 3)
	local events = e:step(4)
	eq(#ofKind(events, "HallServed", "A"), 0, "A, reserved, does not serve it")
	eq(#ofKind(events, "RideStart", "B"), 1, "B comes")
end)

test("a reserved car rides on its own car call, shut, lands shut, opens on open and holds open; no hall calls", function()
	local d = bank({ "A", "B" }, { A = "150", B = "181" })
	eq(d:summon("G", 0), "A", "the nearest empty idle car, moved to G")
	d:car("A", "151", 1)
	d:hall("181", DOWN, 1)
	local events = d:step(100)
	same(lines(ofKind(events, "RideStart", "A")), { "RideStart A t=1 G>151 d=5.25" }, "it rides G to 151")
	eq(#ofKind(events, "CarCallServed", "A"), 1, "its car call served as it lands")
	eq(#ofKind(events, "DoorsOpening", "A"), 0, "it lands shut")
	local st = d:state("A")
	truthy(st.floor == "151" and st.doors == "Closed" and not st.riding and not st.loading and st.reserved
		and #st.calls == 0, "shut and idle at 151, reserved, no call left: as if summoned there")
	same(lines(d:step(150)), {}, "it stays shut till open")
	d:open("A", 150)
	same(lines(d:step(160)), {
		"DoorsOpening A t=150 151 from=0 d=2",
		"DoorsOpen A t=152 151",
	}, "open: it opens")
	truthy(d:state("A").doors == "Open" and d:state("A").reserved, "open at 151, reserved, held")
	same(lines(d:step(200)), {}, "it holds open while reserved")
	eq(#ofKind(d:step(200), "HallServed", "A"), 0, "the hall call went to B, not A")
	d:release("A", 200)
	same(lines(d:step(210)), {
		"DoorsClosing A t=206 151 from=1 d=2",
		"DoorsClosed A t=208 151",
	}, "released: the dwell restarts, then it closes")
	-- a reserved car with no call of its own still never leaves
	local e = bank({ "A" })
	eq(e:summon("151", 0), "A")
	same(lines(e:step(100)), {}, "no call, no ride")
end)

test("a departing party's ride down: a car call while open, doorClose, the ride, open at G, held by its hold", function()
	local d = bank({ "A" }, { A = "151" })
	d:hall("151", DOWN, 0)
	d:step(0)
	d:step(3) -- open at 151 (the depart ticket's car)
	eq(d:state("A").doors, "Open", "open at 151")
	d:car("A", "G", 4)
	d:doorClose("A", 4)
	local events = d:step(15)
	same(lines(ofKind(events, "RideStart")), { "RideStart A t=8 151>G d=5.75" }, "it closes, then rides down")
	eq(#ofKind(events, "CarCallServed"), 1, "the call at G is served: it opens there")
	-- the landed ticket's hold (Lifts' ticket.landed) keeps it open past the dwell while the party steps out
	local st = d:state("A")
	truthy(st.floor == "G" and st.doors == "Opening", "opening at G")
	eq(d:hold("A", "landed", 15 + 30, 15), true, "the hold is taken while the doors open")
	same(lines(d:step(29)), { "DoorsOpen A t=15.75 G" }, "held open past its dwell (to 21.75)")
	d:unhold("A", "landed", 30)
	same(lines(ofKind(d:step(40), "DoorsClosing")), { "DoorsClosing A t=30 G from=1 d=2" }, "out: it closes at once")
end)

-- ---------------------------------------------------------------- holds (an NPC party's, Lifts' tickets)
-- a car standing open at 151 from t=2 (opened 0 to 2 for a hall call there), its plain dwell to 8
local function openAt151()
	local d = bank({ "A" }, { A = "151" })
	d:hall("151", DOWN, 0)
	d:step(2)
	eq(d:state("A").doors, "Open", "open at 151")
	return d
end

test("a hold keeps the doors open past the dwell to its time (BoardHold), then they close and the car leaves", function()
	local d = openAt151()
	eq(d:hold("A", "party", 22, 2), true, "taken: the doors are open")
	d:car("A", "181", 3) -- the car has somewhere to go
	same(lines(d:step(21.9)), {}, "held well past the dwell's end at 8")
	truthy(d:holding("A", "party"), "the hold is live")
	same(lines(d:step(30)), {
		"DoorsClosing A t=22 151 from=1 d=2",
		"DoorsClosed A t=24 151",
		"RideStart A t=24 151>181 d=3.75",
		"RideEnd A t=27.75 181",
		"DoorsOpening A t=27.75 181 from=0 d=2",
		"CarCallServed A t=27.75 181",
		"DoorsOpen A t=29.75 181",
	}, "the hold over: the doors close at once and the car leaves")
	eq(d:holding("A", "party"), false, "the hold is over")
	-- unheld, the same car closes at its dwell's end
	local e = openAt151()
	eq(e:hold("A", "party", 22, 2), true)
	e:unhold("A", "party", 5)
	same(lines(ofKind(e:step(30), "DoorsClosing")), { "DoorsClosing A t=8 151 from=1 d=2" }, "unheld: the plain dwell")
	-- two parties' holds: the doors wait for the later one
	local f = openAt151()
	f:hold("A", "first", 12, 2)
	f:hold("A", "second", 18, 3)
	f:unhold("A", "first", 4)
	same(lines(ofKind(f:step(30), "DoorsClosing")), { "DoorsClosing A t=18 151 from=1 d=2" }, "the second's end")
end)

test("a landed party's exit hold ends at its cap (ExitHold) with a body still inside; the car goes on with its rider", function()
	-- the tests' own exit cap, from the doors' open at 2
	local exitHold = 12
	local d = openAt151()
	d:car("A", "181", 2) -- a player rides on: their call is lit
	d:occupied("A", true) -- the player and a guest that did not step out
	eq(d:hold("A", "landed", 2 + exitHold, 2), true, "taken: the doors are open")
	same(lines(d:step(13.9)), {}, "held past the dwell's end at 8")
	truthy(d:state("A").held, "held")
	same(lines(d:step(25)), {
		"DoorsClosing A t=14 151 from=1 d=2",
		"DoorsClosed A t=16 151",
		"RideStart A t=16 151>181 d=3.75",
		"RideEnd A t=19.75 181",
		"DoorsOpening A t=19.75 181 from=0 d=2",
		"CarCallServed A t=19.75 181",
		"DoorsOpen A t=21.75 181",
	}, "the cap reached with someone inside: the doors close at once and the car takes its rider on")
	eq(d:holding("A", "landed"), false, "the hold is over")
end)

test("a hold is taken only while the doors open, stand open or close; a closing door reopens for it", function()
	local d = bank({ "A" }, { A = "151" })
	eq(d:hold("A", "party", 20, 0), false, "doors shut: no hold")
	local e = openAt151()
	same(lines(e:step(8.5)), { "DoorsClosing A t=8 151 from=1 d=2" }, "closing from 8")
	eq(e:hold("A", "party", 30, 8.5), true, "closing: taken")
	same(lines(e:step(29)), {
		"DoorsOpening A t=8.5 151 from=0.75 d=0.5",
		"DoorsOpen A t=9 151",
	}, "reopens and holds")
	eq(e:hold("A", "late", 25, 29), false, "a time already past is no hold")
end)

test("a rider's request overrules every hold at once: the car leaves; no new hold till its doors shut", function()
	local d = openAt151()
	eq(d:hold("A", "p1", 22, 2), true)
	eq(d:hold("A", "p2", 32, 2), true)
	same(lines(d:step(10)), {}, "held past the dwell")
	d:car("A", "181", 10)
	d:overrule("A", 10)
	eq(d:holding("A", "p1") or d:holding("A", "p2"), false, "both holds over")
	eq(d:hold("A", "p3", 40, 10.5), false, "a new party's hold is refused while the doors close")
	same(lines(d:step(20)), {
		"DoorsClosing A t=10 151 from=1 d=2",
		"DoorsClosed A t=12 151",
		"RideStart A t=12 151>181 d=3.75",
		"RideEnd A t=15.75 181",
		"DoorsOpening A t=15.75 181 from=0 d=2",
		"CarCallServed A t=15.75 181",
		"DoorsOpen A t=17.75 181",
	}, "its dwell long over, the doors close at once and the car leaves")
	eq(d:hold("A", "p4", 40, 20), true, "the doors shut since: holds are taken again")
	-- overruled within the dwell, the doors close at the dwell's end
	local e = openAt151()
	e:hold("A", "p1", 22, 2)
	e:overrule("A", 4)
	same(lines(ofKind(e:step(30), "DoorsClosing")), { "DoorsClosing A t=8 151 from=1 d=2" }, "the plain dwell")
end)

-- Lifts reads the server clock at each call: within one frame a ticket's finish (an unhold) may hand the dispatch a later
-- time than the frame read at its start, so a time read before it is never passed on
test("a time read before a ticket's unhold is refused (the assert); read at the call, the doors keep the dwell", function()
	local d = openAt151()
	eq(d:hold("A", "party", 22, 2), true)
	d:unhold("A", "party", 5.01) -- the Scan's tend: the ticket's hold let go
	local ok, err = pcall(d.step, d, 5)
	eq(ok, false, "the step at the frame's start time")
	truthy(string.find(tostring(err), "time went backwards", 1, true), "the assert: " .. tostring(err))
	same(lines(d:step(5.02)), {}, "the step at its own time: still within the dwell")
	same(lines(ofKind(d:step(30), "DoorsClosing")), { "DoorsClosing A t=8 151 from=1 d=2" }, "the plain dwell")
end)

test("a rider's request, each call at its own time: the holds end, the overrule latches, the car leaves at the dwell", function()
	-- the order Lifts makes it in: every ticket's unhold, then the overrule, then the rider's floor, each read later
	local d = openAt151()
	eq(d:hold("A", "p1", 22, 2), true)
	eq(d:hold("A", "p2", 32, 2), true)
	d:unhold("A", "p1", 4.01)
	d:unhold("A", "p2", 4.02)
	d:overrule("A", 4.03)
	d:car("A", "181", 4.04)
	eq(d:hold("A", "p3", 40, 4.5), false, "a party's hold is refused once a rider has overruled")
	d:step(7.9)
	eq(d:state("A").held, false, "within the plain dwell, nothing holds")
	eq(d:hold("A", "p4", 40, 7.95), false, "still refused just before the dwell's end")
	same(lines(d:step(20)), {
		"DoorsClosing A t=8 151 from=1 d=2",
		"DoorsClosed A t=10 151",
		"RideStart A t=10 151>181 d=3.75",
		"RideEnd A t=13.75 181",
		"DoorsOpening A t=13.75 181 from=0 d=2",
		"CarCallServed A t=13.75 181",
		"DoorsOpen A t=15.75 181",
	}, "the doors close at the dwell's end and the car takes the rider up")
	eq(d:hold("A", "p5", 40, 20), true, "the doors shut since: holds are taken again")
	-- the time read before the unholds: the overrule raises and never latches, and a party's hold is taken again
	local e = openAt151()
	eq(e:hold("A", "p1", 22, 2), true)
	e:unhold("A", "p1", 4.01)
	eq(pcall(e.overrule, e, "A", 4), false, "an overrule at the request's earlier time raises")
	eq(e:hold("A", "p2", 22, 4.5), true, "unlatched: a new hold is taken")
end)

test("after a rider's overrule the door line restarts only the cut dwell, never shortening the plain one", function()
	local cut = math.min(CFG.dwell, CFG.doorTime)
	local d = openAt151() -- open at 2: the plain dwell runs to 8
	eq(d:hold("A", "p1", 22, 2), true)
	d:overrule("A", 4)
	d:blocked("A", 4.5) -- an NPC on the door line early: the plain dwell stands
	d:blocked("A", 7.9) -- and just before the dwell's end: the cut dwell from there
	same(lines(ofKind(d:step(30), "DoorsClosing")), { string.format("DoorsClosing A t=%g 151 from=1 d=2", 7.9 + cut) },
		"the close within the cut dwell")
	-- not overruled, the same crossing restarts the full dwell
	local e = openAt151()
	e:blocked("A", 7.9)
	same(lines(ofKind(e:step(30), "DoorsClosing")),
		{ string.format("DoorsClosing A t=%g 151 from=1 d=2", 7.9 + CFG.dwell) }, "the full dwell")
end)

test("held (the DoorHeld attribute): a live hold, a reserved car, a reopen, or open past the dwell; never closing", function()
	local d = bank({ "A" }, { A = "150" })
	d:doorOpen("A", 0)
	d:step(1)
	eq(d:state("A").held, false, "opening plainly")
	d:step(3)
	eq(d:state("A").held, false, "open within its dwell (to 8)")
	d:blocked("A", 5) -- someone in the door line: the dwell runs to 11
	d:step(7.9)
	eq(d:state("A").held, false, "still within the plain dwell")
	d:step(8)
	eq(d:state("A").held, true, "open past its plain dwell")
	d:step(11)
	eq(d:state("A").doors, "Closing", "closing at 11")
	eq(d:state("A").held, false, "false once the doors start to close")
	d:blocked("A", 11.5)
	eq(d:state("A").held, true, "reopened for someone in the door line")
	d:step(12)
	eq(d:state("A").held, true, "open again after the reopen")
	d:step(18)
	eq(d:state("A").held, false, "closing again")
	-- a hold: held at once, within the dwell
	local e = openAt151()
	e:hold("A", "party", 22, 3)
	eq(e:state("A").held, true, "an NPC party holds it")
	e:unhold("A", "party", 4)
	eq(e:state("A").held, false, "unheld within the dwell")
	-- a reserved car, open
	local f = bank({ "A" })
	f:summon("151", 0)
	f:open("A", 0)
	f:step(1)
	eq(f:state("A").held, true, "a reserved car opening is held")
	eq(f:state("A").doors, "Opening")
	f:step(100)
	eq(f:state("A").held, true, "and open")
	eq(bank({ "A" }):state("A").held, false, "shut")
end)

-- ---------------------------------------------------------------- rides
-- ---------------------------------------------------------------- the rider keep (brief 18 item 43)
-- the tests' own keep: the doors open fully at 5.75 below, so it runs out at 25.75
local KEEP_END = 5.75 + CFG.strandTimeout

-- car A at 151 rides a player to 181 (3.75 s) and opens there (2 s), the player still aboard; B waits at G
local function arrivedWithRider()
	local d = bank({ "A", "B" }, { A = "151", B = "G" })
	d:aboard("A", true, 0)
	d:car("A", "181", 0)
	same(lines(d:step(5.75)), {
		"RideStart A t=0 151>181 d=3.75",
		"RideEnd A t=3.75 181",
		"DoorsOpening A t=3.75 181 from=0 d=2",
		"CarCallServed A t=3.75 181",
		"DoorsOpen A t=5.75 181",
	}, "the ride and the arrival")
	truthy(d:state("A").kept, "kept: a player aboard and no call left")
	truthy(d:state("A").held, "the held strips pulse while kept")
	return d
end

test("rider keep: a car arrived with a player aboard takes no hall call or NPC ticket until they step out", function()
	local d = arrivedWithRider()
	-- a hall call at the kept car's own floor is not served by it: B rides up for it
	eq(d:hall("181", DOWN, 8), "B", "the call goes to B")
	same(lines(d:step(8)), { "RideStart B t=8 G>181 d=7.25" }, "B rides")
	same(lines(ofKind(d:step(20), "DoorsClosing", "A")), {}, "A stays open past its dwell's end at 11.75")
	local st = d:state("A")
	truthy(st.kept and st.doors == "Open", "kept and open: Lifts.depart takes no kept car for a ticket")
	d:aboard("A", false, 21)
	same(lines(ofCar(d:step(21), "A")), { "DoorsClosing A t=21 181 from=1 d=2" },
		"the player stepped out: the doors close at once (the dwell is over)")
	eq(d:state("A").kept, false, "free")
end)

test("rider keep: a player found aboard only after the doors opened is kept from the opening", function()
	local d = bank({ "A" }, { A = "151" })
	d:car("A", "181", 0)
	d:step(5.75)
	eq(d:state("A").kept, false, "nobody aboard at the opening")
	d:aboard("A", true, 7)
	truthy(d:state("A").kept, "kept once the Scan finds them")
	same(lines(ofKind(d:step(KEEP_END + 5), "Strand")), { "Strand A t=" .. KEEP_END .. " 181" },
		"still timed from the doors' opening")
end)

test("rider keep: at StrandTimeout a player still aboard is set out (Strand) and the car is free again", function()
	local d = arrivedWithRider()
	same(lines(ofCar(d:step(KEEP_END - 0.1), "A")), {}, "held to the keep's end")
	same(lines(ofCar(d:step(40), "A")), {
		"Strand A t=" .. KEEP_END .. " 181",
		"DoorsClosing A t=" .. KEEP_END .. " 181 from=1 d=2",
		"DoorsClosed A t=" .. (KEEP_END + 2) .. " 181",
	}, "the player is set out in the hall and the doors close")
	eq(d:state("A").kept, false, "no keep")
	d:hall("181", DOWN, 41)
	same(lines(ofCar(d:step(41), "A")), {
		"DoorsOpening A t=41 181 from=0 d=2",
		"HallServed A t=41 181 down",
	}, "free again: it serves a hall call")
	eq(d:state("A").kept, false, "a hall call's opening is no arrival: no keep")
end)

test("rider keep: a rider's own floor or close request still works while kept; the keep starts again there", function()
	local d = arrivedWithRider()
	d:overrule("A", 10) -- the runtime's overrule, then the floor
	d:car("A", "150", 10)
	eq(d:state("A").kept, false, "the request ends the keep")
	same(lines(d:step(21.75)), {
		"DoorsClosing A t=11.75 181 from=1 d=2",
		"DoorsClosed A t=13.75 181",
		"RideStart A t=13.75 181>150 d=6",
		"RideEnd A t=19.75 150",
		"DoorsOpening A t=19.75 150 from=0 d=2",
		"CarCallServed A t=19.75 150",
		"DoorsOpen A t=21.75 150",
	}, "the car leaves at its dwell with the player, as before")
	truthy(d:state("A").kept, "still aboard at 150 with no call left: kept there")
	-- the close request alone: the keep ends and the doors close as the cut dwell allows
	local e = arrivedWithRider()
	e:overrule("A", 10)
	e:doorClose("A", 10)
	same(lines(ofKind(e:step(20), "DoorsClosing")), { "DoorsClosing A t=11.75 181 from=1 d=2" }, "closes at its dwell")
	eq(e:state("A").kept, false, "no keep")
end)

test("rider keep: two riders, two floors; no keep while a call is left, the keep at the last floor", function()
	local d = bank({ "A" }, { A = "151" })
	d:aboard("A", true, 0)
	d:car("A", "150", 0) -- rider 1's floor
	d:car("A", "G", 0) -- rider 2's floor
	same(lines(d:step(5.75)), {
		"RideStart A t=0 151>150 d=3.75",
		"RideEnd A t=3.75 150",
		"DoorsOpening A t=3.75 150 from=0 d=2",
		"CarCallServed A t=3.75 150",
		"DoorsOpen A t=5.75 150",
	}, "the first stop")
	eq(d:state("A").kept, false, "G is still called: rider 2 is not kept for")
	-- rider 1 steps out; rider 2 stays aboard
	d:aboard("A", true, 7)
	same(lines(d:step(19.25)), {
		"DoorsClosing A t=11.75 150 from=1 d=2",
		"DoorsClosed A t=13.75 150",
		"RideStart A t=13.75 150>G d=3.5",
		"RideEnd A t=17.25 G",
		"DoorsOpening A t=17.25 G from=0 d=2",
		"CarCallServed A t=17.25 G",
		"DoorsOpen A t=19.25 G",
	}, "the plain dwell at 150, on to G with rider 2")
	truthy(d:state("A").kept, "rider 2 lingers at G, the last floor: kept")
	same(lines(ofKind(d:step(60), "Strand")), { "Strand A t=39.25 G" }, "set out at G at the keep's end")
end)

-- ---------------------------------------------------------------- the arrival load (brief 18 item 44a)
test("arrival load: the doors stay shut till the destination has loaded for the riders; the keep counts from the opening", function()
	local d = bank({ "A" }, { A = "151" })
	d:aboard("A", true, 0)
	d:car("A", "181", 0)
	d:loading("A", true, 0) -- the runtime at RideStart: a player aboard, their streaming not done
	same(lines(d:step(5.9)), { "RideStart A t=0 151>181 d=3.75", "RideEnd A t=3.75 181" }, "landed, doors shut")
	local st = d:state("A")
	truthy(st.loading and st.doors == "Closed" and not st.riding and st.floor == "181", "loading at 181")
	d:loading("A", false, 6) -- every rider's streaming completed
	same(lines(d:step(8)), {
		"DoorsOpening A t=6 181 from=0 d=2",
		"CarCallServed A t=6 181",
		"DoorsOpen A t=8 181",
	}, "loaded: the doors open")
	eq(d:state("A").loading, false, "no longer loading")
	truthy(d:state("A").kept, "the rider keep from the opening")
	same(lines(ofKind(d:step(60), "Strand")), { "Strand A t=" .. (8 + CFG.strandTimeout) .. " 181" },
		"StrandTimeout from the doors' opening, not the landing")
end)

test("arrival load: at most arrivalLoadMax; loaded during the ride, no wait", function()
	local d = bank({ "A" }, { A = "151" })
	d:car("A", "181", 0)
	d:loading("A", true, 0)
	same(lines(ofKind(d:step(30), "DoorsOpening")), { "DoorsOpening A t=" .. (3.75 + CFG.arrivalLoadMax) .. " 181 from=0 d=2" },
		"never loaded: the doors open at the cap")
	local e = bank({ "A" }, { A = "151" })
	e:car("A", "181", 0)
	e:loading("A", true, 0)
	e:loading("A", false, 2) -- done before the ride's end
	same(lines(ofKind(e:step(30), "DoorsOpening")), { "DoorsOpening A t=3.75 181 from=0 d=2" }, "opens at the ride's end")
	-- a landing car is the cheapest for a hall call at its floor: it is about to open there
	local f = bank({ "A", "B" }, { A = "151", B = "150" })
	f:car("A", "181", 0)
	f:loading("A", true, 0)
	f:step(13)
	f:hall("181", DOWN, 13) -- A opens there in 0.75 s; B would ride 5.5 s
	same(lines(f:step(13)), {}, "B does not ride: A, landing at 181, takes the call")
	same(lines(f:step(30)), {
		"DoorsOpening A t=13.75 181 from=0 d=2",
		"CarCallServed A t=13.75 181",
		"HallServed A t=13.75 181 down",
		"DoorsOpen A t=15.75 181",
		"DoorsClosing A t=21.75 181 from=1 d=2",
		"DoorsClosed A t=23.75 181",
	}, "served as it opens")
end)

test("rider keep timing: no move-out before the full opening + strandTimeout, one at it; loading and holds don't shorten it", function()
	local EPS = 1e-3
	-- plain: the doors fully open at 5.75
	local d = arrivedWithRider()
	same(lines(ofKind(d:step(KEEP_END - EPS), "Strand")), {}, "none just before")
	same(lines(ofKind(d:step(KEEP_END), "Strand")), { "Strand A t=" .. KEEP_END .. " 181" }, "at it")
	-- a loading landing: counted from the full opening after it (8), not the ride's end (3.75) or the opening's start (6)
	local e = bank({ "A" }, { A = "151" })
	e:aboard("A", true, 0)
	e:car("A", "181", 0)
	e:loading("A", true, 0)
	e:loading("A", false, 6)
	same(lines(ofKind(e:step(8), "DoorsOpen")), { "DoorsOpen A t=8 181" }, "fully open at 8")
	same(lines(ofKind(e:step(8 + CFG.strandTimeout - EPS), "Strand")), {}, "none just before 8 + strandTimeout")
	same(lines(ofKind(e:step(8 + CFG.strandTimeout), "Strand")), { "Strand A t=" .. (8 + CFG.strandTimeout) .. " 181" },
		"at it")
	-- the open button, the door line and a hall call there while kept: still not sooner
	local f = arrivedWithRider()
	f:doorOpen("A", 10)
	f:blocked("A", 12)
	f:hall("181", DOWN, 14)
	same(lines(ofKind(f:step(KEEP_END - EPS), "Strand")), {}, "none just before")
	same(lines(ofKind(f:step(KEEP_END), "Strand")), { "Strand A t=" .. KEEP_END .. " 181" }, "at it")
end)

-- ---------------------------------------------------------------- the doorway's hold cap (brief 18 item 44c)
-- The runtime's Scan for a doorway, every SCAN s (a power of two's fraction, so the times are exact): the bodies there
-- by stands(t), Lifts.doorBlocks on the car's doors, Dispatch.blocked when they hold them; inputs(t) for the rest.
-- Returns every event to the end.
local DOOR_CFG = { DoorHoldMax = 30, Dwell = CFG.dwell } -- the tests' own cap
local SCAN = 0.25
local function standIn(d, from: number, to: number, stands: (number) -> { any }, inputs: ((number) -> ())?)
	local since, events = {}, {}
	for k = from / SCAN, to / SCAN do
		local t = k * SCAN
		if inputs then
			inputs(t)
		end
		table.move(d:step(t), 1, 100, #events + 1, events)
		if Lifts.doorBlocks(since, stands(t), d:state("A").doors, t, DOOR_CFG) then
			d:blocked("A", t)
		end
		table.move(d:step(t), 1, 100, #events + 1, events)
	end
	return events
end
local function player(): { any }
	return { "player" }
end

test("doorway cap: a player standing on through an NPC hold's start and end; the doors close DoorHoldMax from entry", function()
	local d = openAt151() -- open at 2; the player steps into the doorway at 2
	local events = standIn(d, 2, 60, player, function(t)
		if t == 5 then
			eq(d:hold("A", "party", 14, t), true, "an NPC party's hold")
		elseif t == 10 then
			d:unhold("A", "party", t)
		end
	end)
	local closing = ofKind(events, "DoorsClosing")
	eq(#closing, 1, "one closing, and no reopen for the player after it")
	truthy(closing[1].t <= 2 + DOOR_CFG.DoorHoldMax and closing[1].t >= 2 + DOOR_CFG.DoorHoldMax - SCAN,
		"closing at DoorHoldMax from the entry, within a Scan: " .. closing[1].t)
end)

test("doorway cap: a re-call reopening the doors does not restart the player's count", function()
	local d = openAt151()
	local events = standIn(d, 2, 80, player, function(t)
		if t == 32.5 then
			d:hall("151", DOWN, t) -- the doors are closing (from 31.75): the call reopens them
		end
	end)
	same(lines(ofKind(events, "DoorsClosing")), {
		"DoorsClosing A t=31.75 151 from=1 d=2",
		"DoorsClosing A t=39.25 151 from=1 d=2",
	}, "the first at the cap; the reopened doors close at the call's dwell, the player not counting")
	same(lines(ofKind(events, "DoorsOpen")), { "DoorsOpen A t=33.25 151" }, "the reopen, fully open")
end)

test("doorway cap: leaving the doorway and coming back starts the count again", function()
	local d = openAt151()
	local events = standIn(d, 2, 80, function(t)
		return if t >= 27 and t < 27.75 then {} else { "player" } -- steps out for three Scans
	end)
	same(lines(ofKind(events, "DoorsClosing")), { "DoorsClosing A t=57.5 151 from=1 d=2" },
		"held again from the return at 27.75: its last count at 51.5, the dwell's end at 57.5")
end)

-- ---------------------------------------------------------------- a shared car (brief 18 item 44d)
test("shared car: another rider's floor request sends a kept car on; the lagged player rides, the doors wait for the load", function()
	local d = arrivedWithRider() -- kept at 181 for a lagged player
	-- a second player steps in and asks for 150 (the runtime overrules, then the car call)
	d:overrule("A", 9)
	d:car("A", "150", 9)
	eq(d:state("A").kept, false, "the request ends the keep")
	same(lines(d:step(13.75)), {
		"DoorsClosing A t=11.75 181 from=1 d=2",
		"DoorsClosed A t=13.75 181",
		"RideStart A t=13.75 181>150 d=6",
	}, "the car leaves at its dwell with both aboard")
	d:loading("A", true, 13.75) -- the runtime at RideStart: both players' streaming of 150 under way
	same(lines(d:step(22)), { "RideEnd A t=19.75 150" }, "landed, doors shut while 150 loads for the lagged player")
	truthy(d:state("A").loading, "loading")
	d:loading("A", false, 22)
	same(lines(d:step(24)), {
		"DoorsOpening A t=22 150 from=0 d=2",
		"CarCallServed A t=22 150",
		"DoorsOpen A t=24 150",
	}, "loaded: the doors open")
	truthy(d:state("A").kept, "the lagged player still aboard at the last floor: kept from the opening")
	d:aboard("A", false, 30) -- they come to and step out
	same(lines(ofKind(d:step(31), "DoorsClosing")), { "DoorsClosing A t=30 150 from=1 d=2" }, "free once out")
end)

test("ride durations match cfg.ride for all 12 ordered pairs, function and table forms", function()
	local n = 0
	for _, cfg in { CFG, CFG_TABLE } do
		for _, a in FLOORS do
			for _, b in FLOORS do
				if a ~= b then
					local d = bank({ "A" }, { A = a }, cfg)
					d:hall(b, if b == FLOORS[#FLOORS] then DOWN else UP, 0)
					local start = ofKind(d:step(0), "RideStart")
					eq(#start, 1, a .. ">" .. b .. " starts")
					eq(start[1].duration, rideFn(a, b), a .. ">" .. b .. " duration")
					local ends = ofKind(d:step(100), "RideEnd")
					eq(ends[1].t, start[1].t0 + start[1].duration, a .. ">" .. b .. " ends on time")
					eq(ends[1].at, b)
					n += 1
				end
			end
		end
	end
	eq(n, 24, "12 pairs in each form")
end)

-- ---------------------------------------------------------------- soak
-- A simulated hour with 3 cars (busy times the usual rate of hall and car calls): random hall calls either way and car
-- calls, door buttons, blockages, summons and occupancy. Checks each event against the car's door and ride sequence,
-- that the lamps stay consistent (consistent: a call locked to a car keeps it, and that car serves it), then that every
-- hall call and car call is served within a bound derived from cfg, that no car stays stuck, and that after the calls
-- stop everything comes to rest.
local function soak(seed: number, busy: number)
	local rng = rngOf(seed)
	local ids = { "A", "B", "C" }
	local d = Dispatch.new(CFG, ids, { A = "G", B = "150", C = "181" })
	local DURATION, TICK = 3600, 0.5
	local EXT = 3 -- holds and reopens the soak makes at one stop
	local HOLD = 40 -- the longest a summoned car is kept
	local F = #FLOORS
	local rmax = 0
	for _, a in FLOORS do
		for _, b in FLOORS do
			if a ~= b then
				rmax = math.max(rmax, rideFn(a, b))
			end
		end
	end
	-- a stop with every hold and reopen, then at most up and down once over every floor, with the call's wait for a free
	-- car and the ride in progress
	local perStop = STOP + CFG.arrivalLoadMax + EXT * (CFG.dwell + 2 * CFG.doorTime)
	-- and every car kept for a player at once: the call waits out a keep
	local bound = HOLD + CFG.strandTimeout + perStop + rmax + 2 * (F - 1) * rmax + 2 * F * perStop

	local doorSt, riding, where, ext, held = {}, {}, {}, {}, {}
	for _, id in ids do
		doorSt[id], riding[id], ext[id] = "closed", false, 0
	end
	where.A, where.B, where.C = "G", "150", "181"
	-- "floor way" -> the times its lamp was lit, not yet served; car call key -> when made; "floor way" -> the car its
	-- lit call is locked to
	local litAt, callAt, locks = {}, {}, {}
	local stats = { halls = 0, calls = 0, rides = 0, summons = 0, worst = 0 }
	local last = 0

	local recent = {} -- the last events seen, for a failure's message
	local function expect(cond: boolean, e, what: string)
		truthy(cond, string.format("seed %d: %s at %s\n  after: %s", seed, what, fmt(e), table.concat(recent, "\n         ")))
	end
	local function check(events, now: number)
		for _, e in events do
			expect(e.t >= last and e.t <= now, e, "event out of time order")
			last = e.t
			table.insert(recent, fmt(e))
			if #recent > 14 then
				table.remove(recent, 1)
			end
			local id = e.car
			if e.kind == "DoorsOpening" then
				expect(not riding[id] and (doorSt[id] == "closed" or doorSt[id] == "closing"), e, "doors opened wrongly")
				expect(e.floor == where[id], e, "doors opened at the wrong floor")
				doorSt[id] = "opening"
			elseif e.kind == "DoorsOpen" then
				expect(doorSt[id] == "opening", e, "open without opening")
				doorSt[id] = "open"
			elseif e.kind == "DoorsClosing" then
				expect(doorSt[id] == "open", e, "closing without open")
				doorSt[id] = "closing"
			elseif e.kind == "DoorsClosed" then
				expect(doorSt[id] == "closing", e, "closed without closing")
				doorSt[id] = "closed"
				ext[id] = 0
			elseif e.kind == "RideStart" then
				expect(doorSt[id] == "closed" and not riding[id], e, "the doors rode open")
				expect(e.from == where[id] and e.duration == rideFn(e.from, e.to), e, "ride from the wrong floor or time")
				riding[id] = true
			elseif e.kind == "RideEnd" then
				expect(riding[id], e, "ride ended without starting")
				riding[id], where[id] = false, e.at
				stats.rides += 1
			elseif e.kind == "HallServed" then
				local key = e.floor .. " " .. WAY_NAME[e.dir]
				local lit = litAt[key]
				expect(lit ~= nil and #lit > 0, e, "a lamp went out that was not lit")
				expect(locks[key] == nil or locks[key] == id, e, "served by a car it was not locked to")
				locks[key] = nil
				local wait = e.t - table.remove(lit, 1)
				stats.worst = math.max(stats.worst, wait)
				expect(wait <= bound, e, "hall call served too late")
				if #lit == 0 then
					litAt[key] = nil
				end
			elseif e.kind == "CarCallServed" then
				local key = id .. e.floor
				expect(callAt[key] ~= nil, e, "a car call served that was not made")
				expect(e.t - callAt[key] <= bound, e, "car call served too late")
				callAt[key] = nil
			end
		end
	end
	-- the car standing at floor with its doors not closed, not reserved
	local function standing(floor: string): string?
		for _, id in ids do
			local st = d:state(id)
			if not st.riding and st.floor == floor and st.doors ~= "Closed" and not st.reserved then
				return id
			end
		end
		return nil
	end
	local function extend(id: string): boolean
		if ext[id] >= EXT then
			return false
		end
		ext[id] += 1
		return true
	end
	local function pick(list)
		return list[math.min(#list, 1 + math.floor(rng:NextNumber() * #list))]
	end

	local function tick(now: number, inject: boolean)
		-- bring the bank to now first, so the soak's inputs see the lamps and doors as they stand
		check(d:step(now), now)
		if inject then
			if rng:NextNumber() < 0.05 * busy then
				local f = pick(FLOORS)
				-- a way the floor offers: up from the bottom, down from the top, either between
				local way = if f == FLOORS[1] then UP elseif f == FLOORS[F] then DOWN else pick({ UP, DOWN })
				local here = standing(f)
				if here == nil or extend(here) then
					if not d:lit(f, way) then
						local key = f .. " " .. WAY_NAME[way]
						litAt[key] = litAt[key] or {}
						table.insert(litAt[key], now)
						stats.halls += 1
					end
					d:hall(f, way, now)
				end
			end
			if rng:NextNumber() < 0.08 * busy then
				local id, f = pick(ids), pick(FLOORS)
				local st = d:state(id)
				-- the car's own floor while its doors are not shut or it is landing there: Dispatch.car reopens or holds
				-- the doors, no call
				local own = not st.riding and st.floor == f and (st.doors ~= "Closed" or st.loading)
				if not st.reserved and not own then
					callAt[id .. f] = callAt[id .. f] or now
					stats.calls += 1
					d:car(id, f, now)
				end
			end
			for _, id in ids do
				local st = d:state(id)
				if rng:NextNumber() < 0.02 then
					if st.doors == "Closed" and not st.riding then
						d:doorOpen(id, now)
					elseif st.doors ~= "Closed" and extend(id) then
						d:doorOpen(id, now)
					end
				end
				if rng:NextNumber() < 0.02 and st.doors ~= "Closed" and extend(id) then
					d:blocked(id, now)
				end
				if rng:NextNumber() < 0.02 then
					d:doorClose(id, now)
				end
				if rng:NextNumber() < 0.01 then
					d:occupied(id, rng:NextNumber() < 0.5)
				end
				if rng:NextNumber() < 0.01 then
					d:aboard(id, rng:NextNumber() < 0.5, now)
				end
				if rng:NextNumber() < 0.02 then
					d:loading(id, rng:NextNumber() < 0.5, now)
				end
			end
			if rng:NextNumber() < 0.01 then
				local got = d:summon(pick(FLOORS), now)
				if got then
					stats.summons += 1
					where[got] = d:state(got).floor
					held[got] = now + rng:NextNumber(1, HOLD)
					if rng:NextNumber() < 0.8 then
						d:open(got, now)
					end
				end
			end
		end
		for _, id in ids do
			if held[id] and now >= held[id] then
				held[id] = nil
				d:release(id, now)
			end
		end
		check(d:step(now), now)
		consistent(d, ids, FLOORS, locks)
		-- the display values agree with the events, and nothing waits past the bound
		for _, id in ids do
			local st = d:state(id)
			eq(st.riding, riding[id], "riding agrees")
			eq(st.doors:lower(), doorSt[id], "doors agree")
			truthy(not st.riding or st.doors == "Closed", "riding with the doors not closed")
		end
		for key, times in litAt do
			local since = times[1]
			local f, way = string.match(key, "^(%S+) (%S+)$")
			truthy(#times == 1 and d:lit(f :: string, if way == WAY_NAME[UP] then UP else DOWN), "lamp lit")
			truthy(now - since <= bound, string.format("seed %d: hall %s waited %.1f s", seed, key, now - since))
		end
		for key, since in callAt do
			truthy(now - since <= bound, string.format("seed %d: car call %s waited %.1f s", seed, key, now - since))
		end
	end

	local now = 0
	while now < DURATION do
		now += TICK
		tick(now, true)
	end
	-- the calls stop: everything comes to rest within a bound
	local settle = now + bound * 2
	while now < settle do
		now += TICK
		tick(now, false)
	end
	for _, id in ids do
		local st = d:state(id)
		truthy(not st.riding and st.doors == "Closed" and #st.calls == 0 and not st.reserved,
			string.format("seed %d: car %s at rest", seed, id))
	end
	for _, f in FLOORS do
		eq(d:lit(f), false, "no lamp lit at the end")
	end
	truthy(next(litAt) == nil and next(callAt) == nil, "every call served")
	truthy(stats.halls > 100 and stats.rides > 100, "the soak did work: " .. stats.halls .. " halls, " .. stats.rides .. " rides")
	print(string.format("      seed %d x%d: %d hall calls, %d car calls, %d rides, %d summons, worst hall wait %.1f s of a "
		.. "%.1f s bound", seed, busy, stats.halls, stats.calls, stats.rides, stats.summons, stats.worst, bound))
end

test("soak: an hour with 3 cars, every call served within its bound, no car stuck, doors never ride open", function()
	for _, seed in { 11, 23, 37 } do
		soak(seed, 1) -- a quiet hour
		soak(seed, 5) -- and a rush, with the lamps always lit
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
