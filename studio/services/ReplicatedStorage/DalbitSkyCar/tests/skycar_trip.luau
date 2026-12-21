--!strict
-- Offline test of the sky car's modules together (brief 68; docs/detail-notes/68/runtime.md): one car and two riders
-- through one whole trip, wired as the server's glue wires them. SkyCarPads gives the bays, the prompt's destinations,
-- the Arrival pad's reservation and the exit spots; SkyCarMachine runs the car; SkyCarRide runs each rider and the
-- prompt; SkyCarPath times each flight. It catches a seam between them: a prompt whose destinations miss the home bay
-- at an Arrival pad, a lock the car and the riders disagree on, a SKIP the rider flow offers but the car refuses, a
-- reservation never freed, a rider held in a car flying home, and a flight that ends on the wrong pad or in the wrong
-- state. The trip: RIDE at home, the countdown, Flying with a second rider's SKIP, Landed on the Arrival pad, the rider
-- stands, the dwell, Returning, then Docked; and a rider who stays seated, set out at the strand timeout. The clock is injected. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads
-- it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_trip.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarMachine = require("../SkyCarMachine")
local SkyCarNames = require("../SkyCarNames")
local SkyCarPads = require("../SkyCarPads")
local SkyCarPath = require("../SkyCarPath")
local SkyCarRide = require("../SkyCarRide")
local SkyCarTypes = require("../SkyCarTypes")
local SkyCarVec = require("../SkyCarVec")

type Car = SkyCarMachine.Car
type Output = SkyCarMachine.Output
type PadRef = SkyCarMachine.PadRef
type CarEvent = SkyCarTypes.CarEvent
type Pad = SkyCarTypes.Pad
type Rider = SkyCarRide.Rider

local C: SkyCarTypes.Config = Kit.SkyCar
local WORDS = C.Words
local CAR, EVENT, ROLE = SkyCarNames.State, SkyCarNames.Event, SkyCarNames.Role
local OUT = SkyCarMachine.Out
local RS, RE, RO, RK = SkyCarRide.State, SkyCarRide.Event, SkyCarRide.Output, SkyCarRide.Kind

-- two bays as their pads would give them (test data): each two Home pads and one Arrival pad, far apart and far apart
-- in height, as the bays are
local HOME, AWAY = "TestHome", "TestAway"
local CAR_ID = "TestCar1"
-- the clock at the first RIDE press
local T0 = 100
-- a moment, well under every Kit.SkyCar time, for a step of the clock between events
local TICK = 0.25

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
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- the world
local function record(bay: string, role: string, n: number, pos: SkyCarTypes.Vec): SkyCarPads.Record
	return {
		id = bay .. role .. tostring(n),
		bay = bay,
		bayName = string.upper(bay),
		role = role,
		pos = pos,
		out = SkyCarVec.new(0, 0, if bay == HOME then -1 else 1),
	}
end

local v = SkyCarVec.new
local bays, problems = SkyCarPads.read({
	record(HOME, ROLE.Home, 1, v(0, 600, 0)),
	record(HOME, ROLE.Home, 2, v(20, 600, 0)),
	record(HOME, ROLE.Arrival, 1, v(40, 600, 0)),
	record(AWAY, ROLE.Home, 1, v(-260, 270, -420)),
	record(AWAY, ROLE.Home, 2, v(-240, 270, -420)),
	record(AWAY, ROLE.Arrival, 1, v(-220, 270, -420)),
}, C)
assert(#problems == 0, "the test's bays are malformed")
local HOME_PAD = bays[HOME].homes[1]

-- the pad a machine PadRef names: a Home pad by its id, or the bay's one Arrival pad
local function padOf(ref: PadRef): Pad
	if ref.role == ROLE.Arrival then
		return assert(SkyCarPads.arrival(bays, ref.bay), "no Arrival pad for " .. ref.bay)
	end
	for _, pad in bays[ref.bay].homes do
		if pad.id == ref.id then
			return pad
		end
	end
	error("no Home pad " .. tostring(ref.id))
end

-- ---------------------------------------------------------------- the glue, as the server wires the modules
type Seat = { rider: Rider, seat: string }
type World = {
	car: Car,
	now: number,
	res: SkyCarPads.Reservations,
	seats: { Seat },
	countdownEnds: number?,
	flight: SkyCarPath.Plan?,
	departed: number,
	landedOn: Pad?,
	-- the heading the car rests with, as the server's car.restLook: the next flight's start heading
	restLook: SkyCarTypes.Vec,
	locked: boolean,
	setOut: { Rider },
	log: { string },
}

local function newWorld(): World
	return {
		car = SkyCarMachine.new(CAR_ID, HOME, HOME_PAD.id, C),
		now = T0,
		res = {},
		seats = {},
		countdownEnds = nil,
		flight = nil,
		departed = 0,
		landedOn = nil,
		restLook = HOME_PAD.out,
		locked = false,
		setOut = {},
		log = {},
	}
end

local function atArrival(w: World): boolean
	return w.car.bay ~= w.car.homeBay
end

-- the bays the car's prompt may name, as Dests (SkyCarPads.destinations, named from the bays)
local function dests(w: World): { SkyCarRide.Dest }
	local out = {}
	for _, key in SkyCarPads.destinations(bays, w.car.bay, w.car.homeBay, atArrival(w)) do
		table.insert(out, { key = key, name = bays[key].name })
	end
	return out
end

local function rideCtx(w: World): SkyCarRide.Ctx
	return { car = w.car.state, dest = w.car.dest, dests = dests(w) }
end

local function machineCtx(w: World, dest: string?): SkyCarMachine.Ctx
	local want = if dest ~= nil then dest else w.car.dest
	local holder = if want ~= nil then SkyCarPads.holder(w.res, want) else nil
	return { dest = dest, riders = #w.seats, instant = false, padFree = holder == nil or holder == w.car.id }
end

local function seatOf(w: World, rider: Rider): number?
	for i, s in w.seats do
		if s.rider == rider then
			return i
		end
	end
	return nil
end

local applyRider: (w: World, rider: Rider, outs: { SkyCarRide.Output }) -> ()

-- the car's outputs, applied in order; a state change reaches every rider aboard
local function applyCar(w: World, before: string, outs: { Output })
	for _, o in outs do
		table.insert(w.log, o.kind)
		if o.kind == OUT.StartCountdown then
			w.countdownEnds = o.endsAt
		elseif o.kind == OUT.CancelCountdown then
			w.countdownEnds = nil
		elseif o.kind == OUT.LockSeats then
			w.locked = true
		elseif o.kind == OUT.UnlockSeats then
			w.locked = false
		elseif o.kind == OUT.ReservePad then
			check(SkyCarPads.reserve(w.res, o.bay, w.car.id), "the reservation was refused")
		elseif o.kind == OUT.FreePad then
			SkyCarPads.free(w.res, o.bay, w.car.id)
		elseif o.kind == OUT.Depart then
			w.flight = SkyCarPath.plan(padOf(o.from), padOf(o.to), C, w.restLook)
			w.departed, w.landedOn = w.now, padOf(o.to)
		elseif o.kind == OUT.SetOut then
			for _, s in w.seats do
				table.insert(w.setOut, s.rider)
			end
		end
	end
	if w.car.state ~= before then
		for _, s in table.clone(w.seats) do
			applyRider(
				w,
				s.rider,
				SkyCarRide.fire(s.rider, { kind = RE.CarState, state = w.car.state }, rideCtx(w), w.now)
			)
		end
	end
end

local function fireCar(w: World, event: CarEvent, dest: string?)
	local before = w.car.state
	local outs, refusal = SkyCarMachine.fire(w.car, event, machineCtx(w, dest), w.now)
	check(refusal == nil, event .. " in " .. before .. " refused: " .. tostring(refusal))
	applyCar(w, before, outs)
end

-- a rider's outputs: SeatMe rides the car to its bay and sits the rider; SendGo is RIDE NOW; SkipTo sets them out at
-- the destination; Reseat would put a Locked rider back
function applyRider(w: World, rider: Rider, outs: { SkyCarRide.Output })
	for _, o in outs do
		if o.kind == RO.SeatMe then
			fireCar(w, EVENT.Ride, o.dest)
			local seat = SkyCarNames.Part.Seats[#w.seats + 1].name
			table.insert(w.seats, { rider = rider, seat = seat })
			applyRider(w, rider, SkyCarRide.fire(rider, { kind = RE.Sat, seat = seat }, rideCtx(w), w.now))
		elseif o.kind == RO.SendGo then
			fireCar(w, EVENT.Go, nil)
		elseif o.kind == RO.SkipTo then
			SkyCarRide.fire(rider, { kind = RE.Skipped }, rideCtx(w), w.now)
			local i = assert(seatOf(w, rider), "a SKIP from a rider with no seat")
			table.remove(w.seats, i)
			local bay = assert(o.dest, "a SKIP with no destination")
			local arrival = assert(SkyCarPads.arrival(bays, bay), "no Arrival pad at the SKIP's destination")
			local spots = SkyCarPads.exitPoints(arrival, 1, C)
			check(#spots == 1, "no exit spot at the destination")
		elseif o.kind == RO.Reseat then
			error("a rider was unseated in flight")
		end
	end
end

-- the rider's RIDE press on the car's prompt
local function press(w: World, rider: Rider)
	local prompt = SkyCarRide.prompt({
		state = w.car.state,
		dest = w.car.dest,
		free = C.Seats - #w.seats,
		atArrival = atArrival(w),
		homeBay = w.car.homeBay,
	}, dests(w), WORDS)
	check(prompt.visible, "no RIDE prompt in " .. w.car.state)
	applyRider(w, rider, SkyCarRide.fire(rider, { kind = RE.Prompt, dest = prompt.dest }, rideCtx(w), w.now))
end

local function stand(w: World, rider: Rider)
	local i = assert(seatOf(w, rider), "standing with no seat")
	table.remove(w.seats, i)
	applyRider(w, rider, SkyCarRide.fire(rider, { kind = RE.LeftSeat }, rideCtx(w), w.now))
	if #w.seats == 0 then
		fireCar(w, EVENT.Emptied, nil)
	end
end

-- the clock runs to t; a timer that falls due fires, and the flight's end fires PathEnd
local function runTo(w: World, t: number)
	while w.now < t do
		w.now = math.min(t, w.now + TICK)
		local due: CarEvent? = SkyCarMachine.due(w.car, w.now)
		if due ~= nil then
			fireCar(w, due, nil)
		end
		local flight = w.flight
		local flying = w.car.state == CAR.Flying or w.car.state == CAR.Returning
		if flying and flight ~= nil and w.now - w.departed >= SkyCarPath.duration(flight) then
			w.restLook = SkyCarPath.restLook(flight)
			fireCar(w, EVENT.PathEnd, nil)
		end
	end
end

local function viewOf(w: World, rider: Rider): SkyCarRide.View?
	local dest = w.car.dest
	return SkyCarRide.view(rider, {
		state = w.car.state,
		countdownEnds = w.countdownEnds,
		destName = if dest ~= nil then bays[dest].name else "",
		atName = bays[w.car.bay].name,
		dests = dests(w),
		owned = false,
	}, w.now, WORDS)
end

-- ---------------------------------------------------------------- the trip
test("one whole trip: RIDE, the countdown, a SKIP in flight, Landed, the dwell, Returning, Docked", function()
	local w = newWorld()
	local first, second = SkyCarRide.new(), SkyCarRide.new()

	-- RIDE at home: one destination, so the prompt names it and the press seats the rider for it
	press(w, first)
	check(w.car.state == CAR.Boarding and w.car.dest == AWAY, "RIDE at home boards for the away bay")
	check(first.state == RS.Seated, "the first rider is seated: " .. first.state)
	local view = viewOf(w, first)
	check(
		view ~= nil and view.kind == RK.Countdown and view.seconds == math.ceil(C.Countdown),
		"LEAVING IN the countdown"
	)
	-- a second rider joins the same flight from the Boarding prompt
	w.now += TICK
	press(w, second)
	check(#w.seats == 2 and second.state == RS.Seated, "the second rider joins")

	-- the countdown ends: the seats lock, the away bay's Arrival pad is reserved, the car flies
	local ends = assert(w.countdownEnds, "RIDE started no countdown")
	runTo(w, ends)
	check(w.car.state == CAR.Flying, "the countdown's end flies: " .. w.car.state)
	check(
		w.locked and first.state == RS.Locked and second.state == RS.Locked,
		"the car and the riders agree on the lock"
	)
	check(SkyCarPads.holder(w.res, AWAY) == CAR_ID, "the away Arrival pad is reserved for the car")
	local flying = viewOf(w, second)
	check(flying ~= nil and flying.kind == RK.Flying and flying.canSkip, "SKIP is offered in flight")

	-- the second rider's SKIP in flight: the remote admits it and the rider arrives at once; the car flies on
	local ok = SkyCarRide.admit(
		SkyCarNames.Verb.Skip,
		{ seatedIn = CAR_ID, near = nil, car = CAR_ID, state = w.car.state },
		SkyCarPads.destinations(bays, w.car.bay, w.car.homeBay, atArrival(w)),
		nil
	)
	check(ok, "the remote refuses the SKIP the HUD offers")
	runTo(w, w.now + C.LiftTime)
	applyRider(w, second, SkyCarRide.fire(second, { kind = RE.Skip }, rideCtx(w), w.now))
	check(second.state == RS.Outside and #w.seats == 1, "the SKIP took the rider out of the car")
	check(w.car.state == CAR.Flying, "the car flies on after the SKIP")

	-- the flight ends on the away bay's Arrival pad: Landed, seats unlocked, the rider still aboard
	runTo(w, w.departed + C.FlightTime)
	check(w.car.state == CAR.Landed and w.car.bay == AWAY, "Landed at the away bay: " .. w.car.state)
	check(w.landedOn ~= nil and w.landedOn.role == ROLE.Arrival and w.landedOn.bay == AWAY, "on the Arrival pad")
	check(not w.locked and first.state == RS.Landed, "the lock lifts at touchdown")
	-- at an Arrival pad the prompt offers the ride home
	local home = SkyCarRide.prompt({
		state = w.car.state,
		dest = w.car.dest,
		free = C.Seats - #w.seats,
		atArrival = atArrival(w),
		homeBay = w.car.homeBay,
	}, dests(w), WORDS)
	check(home.visible and home.dest == HOME, "the Landed car does not offer the ride home")
	check(home.text == string.format(WORDS.RideTo, bays[HOME].name), "the ride home's text: " .. home.text)

	-- the rider stands: the car dwells empty, then flies home, freeing the Arrival pad
	stand(w, first)
	check(first.state == RS.Outside and w.car.state == CAR.Landed, "the rider is out and the car dwells")
	runTo(w, w.now + C.Dwell)
	check(w.car.state == CAR.Returning, "the dwell's end flies home: " .. w.car.state)
	check(SkyCarPads.holder(w.res, AWAY) == nil, "the away Arrival pad was never freed")
	check(w.locked, "the seats lock for the flight home")

	-- the flight home ends Docked on the car's own Home pad
	runTo(w, w.departed + C.FlightTime)
	check(w.car.state == CAR.Docked and w.car.bay == HOME, "Docked at home: " .. w.car.state)
	check(w.landedOn ~= nil and w.landedOn.id == HOME_PAD.id, "home on its own Home pad")
	check(not w.locked and #w.setOut == 0, "unlocked, and nobody was set out")
end)

test("a rider who stays seated is set out at the strand timeout, and the car flies home empty", function()
	-- the car's state change reaches the rider before the set-out frees the seat, the order that would reseat a rider
	-- the lock still held
	local w = newWorld()
	local rider = SkyCarRide.new()
	press(w, rider)
	fireCar(w, EVENT.Go, nil)
	runTo(w, w.departed + C.FlightTime)
	check(w.car.state == CAR.Landed and rider.state == RS.Landed, "landed with the rider aboard")
	runTo(w, w.now + C.StrandTimeout)
	check(w.car.state == CAR.Returning, "the strand timeout flies home: " .. w.car.state)
	check(#w.setOut == 1 and w.setOut[1] == rider, "the seated rider is set out")
	check(rider.state ~= RS.Locked, "the rider is held in the car flying home")
	-- the glue frees the set-out rider from the seat; Returning has no Emptied row, so none is fired
	local seat = assert(seatOf(w, rider), "the set-out rider has no seat")
	table.remove(w.seats, seat)
	applyRider(w, rider, SkyCarRide.fire(rider, { kind = RE.LeftSeat }, rideCtx(w), w.now))
	check(rider.state == RS.Outside, "the set-out rider is still in the flow: " .. rider.state)
	check(SkyCarPads.holder(w.res, AWAY) == nil, "the away Arrival pad was never freed")
	runTo(w, w.departed + C.FlightTime)
	check(w.car.state == CAR.Docked and w.car.bay == HOME, "Docked at home: " .. w.car.state)
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_trip: " .. table.concat(failed, ", "))
end
