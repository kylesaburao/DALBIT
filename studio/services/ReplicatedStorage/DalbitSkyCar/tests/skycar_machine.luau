--!strict
-- Offline tests for the sky car's state machine (ReplicatedStorage.DalbitSkyCar.SkyCarMachine; runtime.md "The car's
-- states"). Each row of the transition table runs once, with its outputs in the order the glue applies them, and the
-- last test fails when a row went untested or a pair that has no row was accepted. They catch: a row that goes to the
-- wrong state or misses an output, a timer whose deadline is not now plus its Kit.SkyCar time, a trip to another bay
-- that leaves without reserving its Arrival pad (or flies when the pad is busy), a ride home that reserves or holds, an
-- Arrival pad not freed as the car leaves it, the riders not set out before a stranded car flies home, and an event with
-- no row (or one its guard turns down) that changes the car or throws, and a replacement car (returning) that does not
-- dock on its Home pad at its flight's end. Kit comes in as source text with the stubs' host
-- (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_machine.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarMachine = require("../SkyCarMachine")
local SkyCarNames = require("../SkyCarNames")
local SkyCarTypes = require("../SkyCarTypes")

type Car = SkyCarMachine.Car
type Ctx = SkyCarMachine.Ctx
type Output = SkyCarMachine.Output
type PadRef = SkyCarMachine.PadRef
type CarEvent = SkyCarTypes.CarEvent

local C = Kit.SkyCar
local State, Event, Role = SkyCarNames.State, SkyCarNames.Event, SkyCarNames.Role
local Out, Refusal = SkyCarMachine.Out, SkyCarMachine.Refusal

-- the test's world: the car's home bay and its Home pad, the bay it rides to, and a third bay
local HOME, AWAY, OTHER = "Moon", "Garden", "Third"
local CAR, HOME_PAD = "MoonCar1", "MoonHome1"
-- the clock when the car first boards
local T0 = 100
-- a moment, well under every Kit.SkyCar time, for "just before" a deadline
local BEFORE = 0.01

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

-- every state and event pair the tests fired and the machine accepted
local accepted: { [string]: boolean } = {}
local function pairKey(state: string, event: string): string
	return state .. "/" .. event
end

local function cx(o: { dest: string?, riders: number?, instant: boolean?, padFree: boolean? }): Ctx
	return {
		dest = o.dest,
		riders = if o.riders ~= nil then o.riders else 0,
		instant = o.instant == true,
		padFree = o.padFree ~= false,
	}
end

local function fire(car: Car, event: CarEvent, ctx: Ctx, now: number): ({ Output }, string?)
	local before = car.state
	local out, refusal = SkyCarMachine.fire(car, event, ctx, now)
	if refusal == nil then
		accepted[pairKey(before, event)] = true
	end
	return out, refusal
end

-- fire an event the row must accept
local function ok(car: Car, event: CarEvent, ctx: Ctx, now: number): { Output }
	local out, refusal = fire(car, event, ctx, now)
	if refusal ~= nil then
		error(event .. " in " .. car.state .. " refused: " .. refusal, 2)
	end
	return out
end

local function kinds(out: { Output }): string
	local list: { string } = {}
	for _, o in out do
		table.insert(list, o.kind)
	end
	return table.concat(list, " ")
end
local function expectKinds(out: { Output }, want: { string })
	local got, expected = kinds(out), table.concat(want, " ")
	check(got == expected, "outputs: expected [" .. expected .. "], got [" .. got .. "]")
end

local function endsAt(out: { Output }, kind: string): number?
	for _, o in out do
		if o.kind ~= kind then
			continue
		end
		if o.kind == Out.StartCountdown then
			return o.endsAt
		elseif o.kind == Out.StartDwell then
			return o.endsAt
		elseif o.kind == Out.StartStrand then
			return o.endsAt
		end
	end
	return nil
end
local function padOf(out: { Output }, kind: string): string?
	for _, o in out do
		if o.kind ~= kind then
			continue
		end
		if o.kind == Out.ReservePad then
			return o.bay
		elseif o.kind == Out.FreePad then
			return o.bay
		end
	end
	return nil
end
local function departOf(out: { Output }): (PadRef, PadRef)
	for _, o in out do
		if o.kind == Out.Depart then
			return o.from, o.to
		end
	end
	error("no Depart output", 2)
end
local function isHome(ref: PadRef): boolean
	return ref.role == Role.Home and ref.bay == HOME and ref.id == HOME_PAD
end
local function isArrival(ref: PadRef, bay: string): boolean
	return ref.role == Role.Arrival and ref.bay == bay and ref.id == nil
end

-- the car as one string, to show a refusal changed nothing
local function snap(car: Car): string
	local timer = car.timer
	return table.concat({
		car.state,
		car.bay,
		tostring(car.dest),
		if timer ~= nil then timer.event .. "@" .. tostring(timer.at) else "-",
	}, " ")
end

-- ---------------------------------------------------------------- the car in each state, reached through the machine
local function docked(): Car
	return SkyCarMachine.new(CAR, HOME, HOME_PAD, C)
end
local function boarding(): Car
	local car = docked()
	ok(car, Event.Ride, cx({ dest = AWAY }), T0)
	return car
end
local function ended(car: Car): number
	local timer = car.timer
	assert(timer ~= nil, "no timer running")
	return timer.at
end
local function holding(): Car
	local car = boarding()
	ok(car, Event.CountdownEnd, cx({ riders = 1, padFree = false }), ended(car))
	return car
end
local function flying(): Car
	local car = boarding()
	ok(car, Event.CountdownEnd, cx({ riders = 1 }), ended(car))
	return car
end
-- landed on AWAY's Arrival pad at T0 + 60 with this many riders seated
local LANDED_AT = T0 + 60
local function landed(riders: number): Car
	local car = flying()
	ok(car, Event.PathEnd, cx({ riders = riders }), LANDED_AT)
	return car
end
-- boarding at AWAY's Arrival pad for the ride home
local function boardingHome(): Car
	local car = landed(1)
	ok(car, Event.Ride, cx({ riders = 1 }), LANDED_AT)
	return car
end
local function returning(): Car
	local car = landed(0)
	ok(car, Event.DwellEnd, cx({}), ended(car))
	return car
end

-- ---------------------------------------------------------------- Docked
test("Docked + Ride: boards for the bay, chimes and starts the countdown", function()
	local car = docked()
	check(SkyCarMachine.state(car) == State.Docked and car.bay == HOME, "a new car is not Docked at home")
	local out = ok(car, Event.Ride, cx({ dest = AWAY }), T0)
	expectKinds(out, { Out.Chime, Out.StartCountdown })
	check(SkyCarMachine.state(car) == State.Boarding and car.dest == AWAY, "not Boarding for the bay")
	check(endsAt(out, Out.StartCountdown) == T0 + C.Countdown, "the countdown does not end at now + Countdown")
	check(SkyCarMachine.due(car, T0 + C.Countdown - BEFORE) == nil, "the countdown is due early")
	check(SkyCarMachine.due(car, T0 + C.Countdown) == Event.CountdownEnd, "the countdown is not due at its end")
end)

test("Docked + Ride, instant (an NPC trip): departs with no countdown", function()
	local car = docked()
	local out = ok(car, Event.Ride, cx({ dest = AWAY, riders = 1, instant = true }), T0)
	expectKinds(out, { Out.Chime, Out.LockSeats, Out.ReservePad, Out.Depart })
	check(SkyCarMachine.state(car) == State.Flying and car.timer == nil, "an instant ride is not Flying at once")
end)

-- ---------------------------------------------------------------- Boarding
test("Boarding + Ride: a newcomer joins the same flight; another bay is refused", function()
	local car = boarding()
	local before = snap(car)
	expectKinds(ok(car, Event.Ride, cx({ riders = 1 }), T0 + 1), {})
	expectKinds(ok(car, Event.Ride, cx({ dest = AWAY, riders = 1 }), T0 + 1), {})
	check(snap(car) == before, "a join changed the car")
	local out, refusal = fire(car, Event.Ride, cx({ dest = OTHER, riders = 1 }), T0 + 1)
	check(#out == 0 and refusal == Refusal.OtherDest, "a Ride for another bay was not refused")
end)

test("Boarding + Go: RIDE NOW departs at once; with no rider it is refused", function()
	local car = boarding()
	local before = snap(car)
	local out, refusal = fire(car, Event.Go, cx({}), T0 + 1)
	check(#out == 0 and refusal == Refusal.NoRider and snap(car) == before, "Go with no rider was not refused")
	out = ok(car, Event.Go, cx({ riders = 2 }), T0 + 1)
	expectKinds(out, { Out.CancelCountdown, Out.LockSeats, Out.ReservePad, Out.Depart })
	check(padOf(out, Out.ReservePad) == AWAY, "Go did not reserve the destination's Arrival pad")
	local from, to = departOf(out)
	check(isHome(from) and isArrival(to, AWAY), "Go does not fly from the Home pad to the bay's Arrival pad")
	check(SkyCarMachine.state(car) == State.Flying and car.timer == nil, "Go is not Flying with no timer")
end)

test("Boarding + CountdownEnd: the pad free flies; the pad busy holds, seats locked", function()
	local car = boarding()
	local out = ok(car, Event.CountdownEnd, cx({ riders = 1 }), ended(car))
	expectKinds(out, { Out.LockSeats, Out.ReservePad, Out.Depart })
	check(padOf(out, Out.ReservePad) == AWAY, "the countdown's end did not reserve the destination's Arrival pad")
	local from, to = departOf(out)
	check(isHome(from) and isArrival(to, AWAY), "the flight does not run Home pad to the bay's Arrival pad")
	check(SkyCarMachine.state(car) == State.Flying, "a free pad does not fly")
	local held = boarding()
	out = ok(held, Event.CountdownEnd, cx({ riders = 1, padFree = false }), ended(held))
	expectKinds(out, { Out.LockSeats })
	check(SkyCarMachine.state(held) == State.Holding and held.timer == nil, "a busy pad does not hold")
end)

test("Boarding + Emptied at home: rests Docked", function()
	local car = boarding()
	expectKinds(ok(car, Event.Emptied, cx({}), T0 + 1), { Out.CancelCountdown })
	check(SkyCarMachine.state(car) == State.Docked and car.dest == nil and car.timer == nil, "not Docked and clear")
end)

test("Boarding + Emptied on an Arrival pad: rests Landed with the dwell", function()
	local car = boardingHome()
	local now = LANDED_AT + 1
	local out = ok(car, Event.Emptied, cx({}), now)
	expectKinds(out, { Out.CancelCountdown, Out.StartDwell })
	check(SkyCarMachine.state(car) == State.Landed and car.bay == AWAY, "not Landed where it stands")
	check(endsAt(out, Out.StartDwell) == now + C.Dwell, "the dwell does not end at now + Dwell")
end)

-- ---------------------------------------------------------------- Holding
test("Holding + PadFreed: departs once the pad is free; stays while it is not", function()
	local car = holding()
	expectKinds(ok(car, Event.PadFreed, cx({ riders = 1, padFree = false }), T0 + 9), {})
	check(SkyCarMachine.state(car) == State.Holding, "a pad taken by another holder did not keep it Holding")
	local out = ok(car, Event.PadFreed, cx({ riders = 1 }), T0 + 10)
	expectKinds(out, { Out.ReservePad, Out.Depart })
	check(padOf(out, Out.ReservePad) == AWAY, "a freed pad was not reserved")
	local from, to = departOf(out)
	check(isHome(from) and isArrival(to, AWAY), "the flight does not run Home pad to the bay's Arrival pad")
	check(SkyCarMachine.state(car) == State.Flying, "a freed pad does not fly")
end)

-- ---------------------------------------------------------------- Flying
test("Flying + PathEnd with riders: Landed, seats unlocked, the strand timeout running", function()
	local car = flying()
	local out = ok(car, Event.PathEnd, cx({ riders = 2 }), LANDED_AT)
	expectKinds(out, { Out.UnlockSeats, Out.Chime, Out.StartStrand })
	check(SkyCarMachine.state(car) == State.Landed and car.bay == AWAY and car.dest == nil, "not Landed at the bay")
	check(endsAt(out, Out.StartStrand) == LANDED_AT + C.StrandTimeout, "the strand timeout is not now + StrandTimeout")
	check(SkyCarMachine.due(car, LANDED_AT + C.StrandTimeout) == Event.StrandEnd, "StrandEnd is not due")
end)

test("Flying + PathEnd empty (every rider skipped): Landed with the dwell", function()
	local car = flying()
	local out = ok(car, Event.PathEnd, cx({}), LANDED_AT)
	expectKinds(out, { Out.UnlockSeats, Out.Chime, Out.StartDwell })
	check(SkyCarMachine.due(car, LANDED_AT + C.Dwell) == Event.DwellEnd, "DwellEnd is not due")
end)

test("a ride home frees the Arrival pad, never reserves or holds, and docks on the Home pad", function()
	local car = boardingHome()
	check(car.dest == HOME, "the ride home is not for the home bay")
	local out = ok(car, Event.CountdownEnd, cx({ riders = 1, padFree = false }), ended(car))
	expectKinds(out, { Out.LockSeats, Out.FreePad, Out.Depart })
	check(padOf(out, Out.FreePad) == AWAY, "the Arrival pad it leaves is not freed")
	local from, to = departOf(out)
	check(isArrival(from, AWAY) and isHome(to), "the ride home does not fly from the Arrival pad to the Home pad")
	out = ok(car, Event.PathEnd, cx({ riders = 1 }), LANDED_AT + 60)
	expectKinds(out, { Out.UnlockSeats, Out.Chime })
	check(SkyCarMachine.state(car) == State.Docked and car.bay == HOME and car.timer == nil, "not Docked at home")
end)

-- ---------------------------------------------------------------- Landed
test("Landed + Ride: boards for the home bay; another bay is refused", function()
	local car = landed(1)
	local before = snap(car)
	local out, refusal = fire(car, Event.Ride, cx({ dest = OTHER, riders = 1 }), LANDED_AT + 1)
	check(#out == 0 and refusal == Refusal.OnlyHome and snap(car) == before, "a Ride elsewhere was not refused")
	out = ok(car, Event.Ride, cx({ riders = 1 }), LANDED_AT + 1)
	expectKinds(out, { Out.Chime, Out.StartCountdown })
	check(SkyCarMachine.state(car) == State.Boarding and car.dest == HOME, "not Boarding for the home bay")
	check(SkyCarMachine.due(car, LANDED_AT + C.StrandTimeout) == Event.CountdownEnd, "the strand timer still runs")
end)

test("Landed + Emptied: the dwell replaces the strand timeout", function()
	local car = landed(1)
	local out = ok(car, Event.Emptied, cx({}), LANDED_AT + 5)
	expectKinds(out, { Out.StartDwell })
	check(SkyCarMachine.due(car, LANDED_AT + 5 + C.Dwell) == Event.DwellEnd, "the dwell is not running")
end)

test("touch seating replaces dwell once, even when another rider sits", function()
	local car = landed(0)
	local now = LANDED_AT + C.Dwell / 2
	expectKinds(ok(car, Event.Occupied, cx({ riders = 1 }), now), { Out.StartStrand })
	expectKinds(ok(car, Event.Occupied, cx({ riders = 2 }), LANDED_AT + C.Dwell), {})
	check(ended(car) == now + C.StrandTimeout, "boarding extended the occupied timeout")
	check(SkyCarMachine.due(car, ended(car)) == Event.StrandEnd, "touch rider has no strand timer")
end)

test("DwellEnd rechecks occupied seats before the seat signal arrives", function()
	local car = landed(0)
	local now = ended(car)
	expectKinds(ok(car, Event.DwellEnd, cx({ riders = 1 }), now), { Out.StartStrand })
	check(car.state == State.Landed and ended(car) == now + C.StrandTimeout, "departed with a rider")
end)

test("Landed + DwellEnd: flies home empty from the Arrival pad, freeing it", function()
	local car = landed(0)
	local out = ok(car, Event.DwellEnd, cx({}), ended(car))
	expectKinds(out, { Out.LockSeats, Out.FreePad, Out.Depart })
	local from, to = departOf(out)
	check(isArrival(from, AWAY) and isHome(to), "the flight home does not run Arrival pad to Home pad")
	check(SkyCarMachine.state(car) == State.Returning and car.timer == nil, "not Returning")
end)

test("Landed + StrandEnd: sets the riders out first, then flies home", function()
	local car = landed(2)
	local out = ok(car, Event.StrandEnd, cx({ riders = 2 }), ended(car))
	expectKinds(out, { Out.SetOut, Out.LockSeats, Out.FreePad, Out.Depart })
	check(SkyCarMachine.state(car) == State.Returning, "not Returning")
end)

-- ---------------------------------------------------------------- Returning
test("Returning + PathEnd: Docked on the Home pad", function()
	local car = returning()
	local out = ok(car, Event.PathEnd, cx({}), LANDED_AT + 90)
	expectKinds(out, { Out.UnlockSeats, Out.Chime })
	check(SkyCarMachine.state(car) == State.Docked and car.bay == HOME and car.dest == nil, "not Docked at home")
	check(SkyCarMachine.due(car, math.huge) == nil, "a Docked car has a timer")
end)

test("returning (a replacement flying in): Returning home, and its PathEnd docks it on the Home pad", function()
	local car = SkyCarMachine.returning(CAR, HOME, HOME_PAD, C)
	check(SkyCarMachine.state(car) == State.Returning and car.dest == HOME, "not Returning home")
	check(SkyCarMachine.due(car, math.huge) == nil, "a car flying in has a timer")
	local out = ok(car, Event.PathEnd, cx({}), T0)
	expectKinds(out, { Out.UnlockSeats, Out.Chime })
	check(SkyCarMachine.state(car) == State.Docked and car.bay == HOME and car.dest == nil, "not Docked at home")
end)

-- ---------------------------------------------------------------- refusals
test("an event with no row, or one its guard turns down, is refused and changes nothing", function()
	local cases: { { car: Car, event: CarEvent, ctx: Ctx, reason: string } } = {
		{ car = docked(), event = Event.PathEnd, ctx = cx({}), reason = Refusal.NoRow },
		{ car = holding(), event = Event.Go, ctx = cx({ riders = 1 }), reason = Refusal.NoRow },
		{ car = docked(), event = Event.Ride, ctx = cx({}), reason = Refusal.NoDest },
		{ car = docked(), event = Event.Ride, ctx = cx({ dest = HOME }), reason = Refusal.HereAlready },
		{ car = landed(1), event = Event.DwellEnd, ctx = cx({}), reason = Refusal.NoTimer },
	}
	for _, case in cases do
		local before = snap(case.car)
		local good, out, refusal = pcall(SkyCarMachine.fire, case.car, case.event, case.ctx, T0)
		check(good, case.event .. " in " .. case.car.state .. " threw")
		check(#out == 0 and refusal == case.reason, case.event .. " in " .. case.car.state .. " was not refused")
		check(snap(case.car) == before, case.event .. " in " .. case.car.state .. " changed the car")
	end
end)

-- ---------------------------------------------------------------- coverage: last, after every row has run
test("every row of the table ran, and only rows were accepted", function()
	-- by key, as the names tables' keys are their own values (tests/skycar_names.luau)
	local states: { [string]: any }, events: { [string]: any } = SkyCarNames.State, SkyCarNames.Event
	for state in states do
		for event in events do
			local key = pairKey(state, event)
			local has = SkyCarMachine.handles(state, event)
			check(not has or accepted[key] == true, key .. " has a row no test ran")
			check(has or accepted[key] == nil, key .. " has no row but was accepted")
		end
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_machine: " .. table.concat(failed, ", "))
end
