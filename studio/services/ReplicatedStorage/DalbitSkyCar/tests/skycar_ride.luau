--!strict
-- Offline test for the sky car's rider flow (brief 68; SkyCarRide's header is the contract): the transition table has
-- every rider state against every event; each state and event steps once to its state and outputs; the RIDE prompt's
-- four texts and when it hides; the HUD's view kinds, their titles, the resting car's panels (the boards' R1: a view
-- only for a seated rider; item 83: every seated rider in a resting car, however they sat, sees RIDE TO its one
-- destination or, with several, the pick view, or RIDE when the car carried them here) and the clocks' rounding; and
-- each of admit's refusals, none of which echoes the client's value. The clock is injected. Words come from the real
-- Kit (Kit.SkyCar.Words), loaded as source text with the stubs' host (studio/npc/tests/kitload.luau loads it), Plan
-- straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_ride.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarNames = require("../SkyCarNames")
local SkyCarRide = require("../SkyCarRide")
local SkyCarTypes = require("../SkyCarTypes")

type CarState = SkyCarTypes.CarState

local WORDS = Kit.SkyCar.Words
local CAR = SkyCarNames.State
local VERB = SkyCarNames.Verb
local S, E, O, K, R = SkyCarRide.State, SkyCarRide.Event, SkyCarRide.Output, SkyCarRide.Kind, SkyCarRide.Reason

-- two bays as the pads would give them (test data)
local HOME = { key = "TestHome", name = "TEST HOME" }
local AWAY = { key = "TestAway", name = "TEST AWAY" }
local BOTH = { HOME, AWAY }
local ONE = { AWAY }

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

local function kinds(outputs: { SkyCarRide.Output }): string
	local out = {}
	for _, o in outputs do
		table.insert(out, o.kind)
	end
	return table.concat(out, ",")
end

local function riderIn(state: SkyCarRide.RiderState): SkyCarRide.Rider
	local rider = SkyCarRide.new()
	rider.state = state
	return rider
end

-- ---------------------------------------------------------------- the rider's table
test("the table has every rider state against every event", function()
	-- catches: a pair missing from the table (fire would index nil and throw in Play)
	local ctx: SkyCarRide.Ctx = { car = CAR.Boarding, dest = AWAY.key }
	for _, stateName in S do
		for _, kindName in E do
			local state: SkyCarRide.RiderState = stateName :: SkyCarRide.RiderState
			local kind: SkyCarRide.EventKind = kindName :: SkyCarRide.EventKind
			local ok, err = pcall(SkyCarRide.fire, riderIn(state), { kind = kind, state = CAR.Flying }, ctx, 0)
			check(ok, state .. " x " .. kind .. ": " .. tostring(err))
		end
	end
end)

test("SKIP keeps the same rider and occupancy through streaming", function()
	local rider = riderIn(S.Locked)
	local ctx = { car = CAR.Holding, dest = AWAY.key }
	local request = SkyCarRide.fire(rider, { kind = E.Skip }, ctx, 0)[1]
	local h, seat = {}, {}
	check(SkyCarRide.skipCurrent(request, rider, h, h, seat, seat), "same trip")
	check(not SkyCarRide.skipCurrent(request, rider, h, {}, seat, seat), "respawn")
	check(not SkyCarRide.skipCurrent(request, rider, h, h, seat, {}), "changed seats")
	check(not SkyCarRide.skipCurrent(request, SkyCarRide.new(), h, h, seat, seat), "new rider")
	check(not SkyCarRide.skipCurrent(request, nil, h, h, seat, seat), "left")
	local function change(state: CarState, dest: string?)
		SkyCarRide.fire(rider, { kind = E.CarState, state = state }, { car = state, dest = dest }, 1)
	end
	change(CAR.Flying, AWAY.key)
	check(SkyCarRide.skipCurrent(request, rider, h, h, seat, seat), "holding and flying share the request")
	change(CAR.Landed, nil)
	check(rider.state == S.Landed and rider.pending == nil, "touchdown reconciles a waiting rider")
	change(CAR.Boarding, HOME.key)
	change(CAR.Flying, HOME.key)
	local nextRequest = SkyCarRide.fire(rider, { kind = E.Skip }, { car = CAR.Flying, dest = HOME.key }, 2)[1]
	check(not SkyCarRide.skipCurrent(request, rider, h, h, seat, seat), "late SKIP from last flight")
	check(SkyCarRide.skipCurrent(nextRequest, rider, h, h, seat, seat), "return SKIP")
	SkyCarRide.fire(rider, { kind = E.LeftSeat }, { car = CAR.Flying, dest = HOME.key }, 3)
	check(not SkyCarRide.skipCurrent(nextRequest, rider, h, h, seat, seat), "reseating invalidates SKIP")
end)

-- one row per step: the rider's state, the event, the car's state in ctx, the expected state and outputs
type Row = {
	from: SkyCarRide.RiderState,
	event: SkyCarRide.Event,
	car: CarState?,
	to: SkyCarRide.RiderState,
	out: { string },
	why: string,
}
local ROWS: { Row } = {
	{
		from = S.Outside,
		event = { kind = E.Prompt },
		to = S.Outside,
		out = { O.Seat },
		why = "a RIDE press with several destinations seats the rider, whose panel is the pick view (R1)",
	},
	{
		from = S.Outside,
		event = { kind = E.Picked, dest = AWAY.key },
		to = S.Outside,
		out = { O.SeatMe },
		why = "a pick seats the rider",
	},
	{
		from = S.Outside,
		event = { kind = E.Sat, seat = SkyCarNames.Part.Seats[1].name },
		car = CAR.Boarding,
		to = S.Seated,
		out = { O.ShowHud },
		why = "sitting in a boarding car shows the countdown",
	},
	{
		from = S.Seated,
		event = { kind = E.Go },
		to = S.Seated,
		out = { O.SendGo },
		why = "RIDE NOW goes at once (answer 23)",
	},
	{
		from = S.Seated,
		event = { kind = E.Prompt, dest = AWAY.key },
		car = CAR.Boarding,
		to = S.Seated,
		out = { O.SendGo },
		why = "a seated rider's RIDE press in the countdown is RIDE NOW, never a second seat (answer 23)",
	},
	{
		from = S.Seated,
		event = { kind = E.Prompt, dest = AWAY.key },
		car = CAR.Docked,
		to = S.Seated,
		out = { O.SeatMe },
		why = "a rider already sitting in a docked car starts the ride with the press",
	},
	{
		from = S.Seated,
		event = { kind = E.Picked, dest = AWAY.key },
		car = CAR.Docked,
		to = S.Seated,
		out = { O.SeatMe },
		why = "a bay picked on the seated rider's pick view starts the ride",
	},
	{
		from = S.Seated,
		event = { kind = E.LeftSeat },
		to = S.Outside,
		out = { O.ShowHud },
		why = "a rider may stand up until the countdown ends",
	},
	{
		from = S.Seated,
		event = { kind = E.CarState, state = CAR.Holding },
		to = S.Locked,
		out = { O.LockJump, O.ShowHud },
		why = "the countdown's end locks the seat and the jump (answer 11)",
	},
	{
		from = S.Seated,
		event = { kind = E.Skip },
		to = S.Seated,
		out = {},
		why = "SKIP does nothing before the seats lock (answer 1)",
	},
	{
		from = S.Locked,
		event = { kind = E.CarState, state = CAR.Flying },
		to = S.Locked,
		out = { O.ShowHud },
		why = "Holding to Flying keeps the lock but redraws the HUD from WAITING to the flight",
	},
	{
		from = S.Locked,
		event = { kind = E.LeftSeat },
		to = S.Locked,
		out = { O.Reseat },
		why = "a rider found out of the seat in flight is seated again (answer 11)",
	},
	{
		from = S.Locked,
		event = { kind = E.Skip },
		to = S.Locked,
		out = { O.SkipTo },
		why = "SKIP moves just that rider to the destination (answer 1)",
	},
	{
		from = S.Locked,
		event = { kind = E.CarState, state = CAR.Landed },
		to = S.Landed,
		out = { O.UnlockJump, O.ShowHud },
		why = "landing unlocks the seat and the jump",
	},
	{
		from = S.Locked,
		event = { kind = E.CarState, state = CAR.Docked },
		to = S.Landed,
		out = { O.UnlockJump, O.ShowHud },
		why = "a ride home ends Docked on the home pad, the rider landed there as at an Arrival pad",
	},
	{
		from = S.Outside,
		event = { kind = E.Sat, seat = SkyCarNames.Part.Seats[1].name },
		car = CAR.Docked,
		to = S.Seated,
		out = { O.ShowHud },
		why = "sitting in a docked car is not landing in it",
	},
	{
		from = S.Landed,
		event = { kind = E.Prompt, dest = HOME.key },
		to = S.Landed,
		out = { O.SeatMe },
		why = "a seated rider's RIDE TO home on an Arrival pad asks for the ride home",
	},
	{
		from = S.Landed,
		event = { kind = E.LeftSeat },
		to = S.Outside,
		out = { O.ShowHud },
		why = "a landed rider stands up freely",
	},
	{
		from = S.Landed,
		event = { kind = E.CarState, state = CAR.Returning },
		to = S.Seated,
		out = { O.ShowHud },
		why = "the strand timeout's flight home holds nobody: a rider still aboard is free to be set out",
	},
}

test("each state and event steps once from the table", function()
	-- catches: a step to the wrong state, a missing or extra output (the lock, the HUD redraw, the reseat)
	for _, row in ROWS do
		local rider = riderIn(row.from)
		local ctx: SkyCarRide.Ctx = { car = row.car or CAR.Flying, dest = AWAY.key }
		local got = kinds(SkyCarRide.fire(rider, row.event, ctx, 0))
		local label = row.from .. " x " .. row.event.kind .. " (" .. row.why .. ")"
		check(rider.state == row.to, label .. ": went " .. rider.state)
		check(got == table.concat(row.out, ","), label .. ": outputs " .. got)
	end
end)

test("a ride from the press to the landing, with the clock", function()
	-- catches: the payloads lost between steps (the pick's bay, the skip's bay) and the state's start time
	local rider = SkyCarRide.new()
	local out = SkyCarRide.fire(rider, { kind = E.Prompt }, { car = CAR.Docked }, 1)
	check(out[1].kind == O.Seat, "a pick press seats the rider")
	out = SkyCarRide.fire(rider, { kind = E.Picked, dest = AWAY.key }, { car = CAR.Docked }, 2)
	check(out[1].dest == AWAY.key, "SeatMe carries the picked bay")
	local seat = SkyCarNames.Part.Seats[4].name
	SkyCarRide.fire(rider, { kind = E.Sat, seat = seat }, { car = CAR.Docked }, 3)
	check(rider.state == S.Seated and rider.seat == seat and rider.since == 3, "seated at 3 in " .. seat)
	local ctx: SkyCarRide.Ctx = { car = CAR.Flying, dest = AWAY.key }
	SkyCarRide.fire(rider, { kind = E.CarState, state = CAR.Flying }, ctx, 8)
	check(rider.state == S.Locked and rider.since == 8, "locked at 8")
	out = SkyCarRide.fire(rider, { kind = E.Skip }, ctx, 12)
	check(out[1].kind == O.SkipTo and out[1].dest == AWAY.key, "SKIP goes to the car's destination")
	check(rider.state == S.Locked and rider.seat == seat, "locked while streaming")
	out = SkyCarRide.fire(rider, { kind = E.Skipped }, ctx, 12)
	check(out[1].kind == O.UnlockJump and rider.state == S.Outside and rider.seat == nil, "out of the flow after SKIP")
	out = SkyCarRide.fire(rider, { kind = E.LeftSeat }, ctx, 12)
	check(#out == 0, "the seat's release after SKIP asks no reseat")
end)

-- ---------------------------------------------------------------- the prompt
local function car(state: CarState, free: number, atArrival: boolean, dest: string?): SkyCarRide.PromptCar
	return { state = state, dest = dest, free = free, atArrival = atArrival, homeBay = HOME.key }
end

test("the prompt's four texts", function()
	-- catches: the wrong bay named, a lower-case text, a pick view where the bay is fixed
	local one = SkyCarRide.prompt(car(CAR.Docked, 6, false), ONE, WORDS)
	check(one.visible and not one.pick, "one destination: visible, no pick")
	check(one.text == string.format(WORDS.RideTo, AWAY.name) and one.dest == AWAY.key, "one destination: " .. one.text)
	local several = SkyCarRide.prompt(car(CAR.Docked, 6, false), BOTH, WORDS)
	check(several.visible and several.pick and several.text == WORDS.Ride, "several: " .. several.text)
	check(several.dest == nil, "several: no bay before the pick")
	local boarding = SkyCarRide.prompt(car(CAR.Boarding, 2, false, HOME.key), BOTH, WORDS)
	check(boarding.text == string.format(WORDS.RideTo, HOME.name), "boarding names the countdown's bay")
	check(not boarding.pick and boarding.dest == HOME.key, "boarding: no pick, its bay")
	local arrival = SkyCarRide.prompt(car(CAR.Landed, 6, true, AWAY.key), BOTH, WORDS)
	check(arrival.text == string.format(WORDS.RideTo, HOME.name), "an Arrival pad names the home bay")
	for _, p in { one, several, boarding, arrival } do
		check(string.upper(p.text) == p.text, "not upper case: " .. p.text)
	end
end)

test("the prompt shows only in an open car with a free seat and a known bay", function()
	-- catches: a prompt on a flying or full car, or a raw bay key on screen
	check(not SkyCarRide.prompt(car(CAR.Docked, 0, false), ONE, WORDS).visible, "a full car")
	check(not SkyCarRide.prompt(car(CAR.Flying, 6, false), ONE, WORDS).visible, "a flying car")
	check(not SkyCarRide.prompt(car(CAR.Docked, 6, false), {}, WORDS).visible, "no destination")
	check(not SkyCarRide.prompt(car(CAR.Landed, 6, true), ONE, WORDS).visible, "a home bay missing from dests")
end)

-- ---------------------------------------------------------------- the view
-- a car as the view reads it: at the home bay, flying to AWAY
local function viewCar(state: CarState, dests: { SkyCarRide.Dest }): SkyCarRide.ViewCar
	return {
		state = state,
		countdownEnds = 10,
		arrivesAt = 30,
		destName = AWAY.name,
		atName = HOME.name,
		dests = dests,
		owned = false,
	}
end

test("the view's kinds and titles", function()
	-- catches: the countdown shown in flight, no SKIP while waiting or flying, a HUD for a rider outside, a panel with
	-- no bay in its title, a landed rider offered no ride or the wrong bay's words, a pick view for a standing player
	local function viewIn(state: SkyCarRide.RiderState, carState: CarState, dests: { SkyCarRide.Dest }?)
		return SkyCarRide.view(riderIn(state), viewCar(carState, dests or ONE), 5, WORDS)
	end
	local countdown = viewIn(S.Seated, CAR.Boarding)
	check(countdown ~= nil and countdown.kind == K.Countdown and countdown.title == AWAY.name, "boarding: Countdown")
	local waiting = viewIn(S.Locked, CAR.Holding)
	check(waiting ~= nil and waiting.kind == K.Waiting and waiting.text == WORDS.Waiting, "locked while holding")
	check(waiting ~= nil and waiting.kind == K.Waiting and waiting.canSkip, "SKIP while waiting for the pad")
	check(waiting ~= nil and waiting.title == AWAY.name, "waiting: titled with the destination")
	local flying = viewIn(S.Locked, CAR.Flying)
	check(flying ~= nil and flying.kind == K.Flying and flying.title == AWAY.name, "locked while flying: Flying")
	check(flying ~= nil and flying.kind == K.Flying and flying.canSkip and flying.seconds == 25, "SKIP and its clock")
	check(viewIn(S.Outside, CAR.Boarding) == nil, "outside: no HUD")
	-- landed on an Arrival pad: its one destination is home
	local landed = SkyCarRide.view(riderIn(S.Landed), viewCar(CAR.Landed, { HOME }), 5, WORDS)
	check(landed ~= nil and landed.kind == K.Landed and landed.canRide, "seated at Landed: the ride home")
	local home = string.upper(string.format(WORDS.RideTo, HOME.name))
	check(landed ~= nil and landed.kind == K.Landed and landed.text == home and landed.dest == HOME.key, "RIDE TO home")
	check(landed ~= nil and landed.title == HOME.name, "landed: titled with the bay it stands at")
	-- docked after a ride home: the same panel, toward the other bay
	local docked = viewIn(S.Landed, CAR.Docked)
	local away = string.upper(string.format(WORDS.RideTo, AWAY.name))
	check(docked ~= nil and docked.kind == K.Landed and docked.text == away, "docked after a ride home: RIDE TO away")
	-- several destinations: RIDE, which opens the pick view of them
	local several = viewIn(S.Landed, CAR.Docked, BOTH)
	check(several ~= nil and several.kind == K.Landed and several.text == WORDS.Ride, "several: RIDE")
	check(several ~= nil and several.kind == K.Landed and several.dest == nil and several.dests == BOTH, "its dests")
	-- seated in a docked car: the pick view only with several destinations (the pick press seated them)
	local pick = viewIn(S.Seated, CAR.Docked, BOTH)
	check(pick ~= nil and pick.kind == K.Pick and pick.dests == BOTH, "the pick view")
	check(viewIn(S.Landed, CAR.Landed, {}) == nil, "landed with no destination: no HUD, never a raw key")
	check(viewIn(S.Seated, CAR.Docked, {}) == nil, "docked with no destination: no HUD")
end)

test("every seated rider in a resting car gets the panel, however they sat (item 83)", function()
	-- catches: a touch rider in a docked car with one destination shown no panel, a rider who never flew labelled as
	-- landed, the pick view shown to a rider the car carried here (board state 13: RIDE opens it) or to one standing
	local away = string.upper(string.format(WORDS.RideTo, AWAY.name))
	local function satIn(carState: CarState, what: string)
		local rider = SkyCarRide.new()
		SkyCarRide.fire(rider, { kind = E.Sat, seat = "Seat1" }, { car = carState, dest = nil }, 1)
		check(rider.state ~= S.Outside, what .. ": a touch sit seats the rider")
		local one = SkyCarRide.view(rider, viewCar(carState, ONE), 5, WORDS)
		check(one ~= nil and one.kind == K.Landed and one.text == away and one.dest == AWAY.key, what .. ": RIDE TO")
		check(one ~= nil and one.title == HOME.name, what .. ": titled with the bay it stands at")
		local several = SkyCarRide.view(rider, viewCar(carState, BOTH), 5, WORDS)
		local flown = rider.state == S.Landed
		local wantKind = if flown then K.Landed else K.Pick
		check(several ~= nil and several.kind == wantKind, what .. ": several destinations, " .. wantKind)
		check(one ~= nil and one.kind == K.Landed and one.flown == flown, what .. ": flown only when carried here")
	end
	satIn(CAR.Docked, "docked")
	satIn(CAR.Landed, "landed")
	local docked = SkyCarRide.view(riderIn(S.Seated), viewCar(CAR.Docked, ONE), 5, WORDS)
	check(docked ~= nil and docked.kind == K.Landed and not docked.flown, "sat at rest: not flown")
	local carried = SkyCarRide.view(riderIn(S.Landed), viewCar(CAR.Docked, ONE), 5, WORDS)
	check(carried ~= nil and carried.kind == K.Landed and carried.flown, "docked after a ride home: flown")
	check(
		SkyCarRide.view(riderIn(S.Outside), viewCar(CAR.Docked, BOTH), 5, WORDS) == nil,
		"standing: no pick view (R1)"
	)
end)

test("a player's car (owned) has no fleet view, whatever the rider's state", function()
	-- catches: the fleet's RIDE TO / SKIP panels showing on a car a player flies (brief 69)
	local ownedCar = viewCar(CAR.Landed, ONE)
	ownedCar.owned = true
	check(SkyCarRide.view(riderIn(S.Landed), ownedCar, 5, WORDS) == nil, "a view for a player's car")
	check(SkyCarRide.view(riderIn(S.Seated), ownedCar, 5, WORDS) == nil, "a seated view for a player's car")
end)

test("the clocks round up: the countdown never below 1, the flight's never below 0", function()
	-- catches: LEAVING IN 0, a second shown short, a negative time to touchdown
	local rider = riderIn(S.Seated)
	for _, case in { { now = 5, want = 5 }, { now = 5.2, want = 5 }, { now = 9.9, want = 1 }, { now = 10.5, want = 1 } } do
		local v = SkyCarRide.view(rider, viewCar(CAR.Boarding, ONE), case.now, WORDS)
		check(v ~= nil and v.kind == K.Countdown, "a Countdown at " .. case.now)
		if v ~= nil and v.kind == K.Countdown then
			check(v.seconds == case.want, "at " .. case.now .. ": " .. v.seconds .. " not " .. case.want)
			check(v.text == string.format(WORDS.Leaving, case.want), "its text at " .. case.now)
		end
	end
	local locked = riderIn(S.Locked)
	for _, case in { { now = 12, want = 18 }, { now = 29.5, want = 1 }, { now = 31, want = 0 } } do
		local v = SkyCarRide.view(locked, viewCar(CAR.Flying, ONE), case.now, WORDS)
		check(v ~= nil and v.kind == K.Flying and v.seconds == case.want, "the flight's clock at " .. case.now)
	end
	local unknown = viewCar(CAR.Flying, ONE)
	unknown.arrivesAt = nil
	local v = SkyCarRide.view(locked, unknown, 12, WORDS)
	check(v ~= nil and v.kind == K.Flying and v.seconds == nil, "no arrival known: no clock")
end)

-- ---------------------------------------------------------------- admit
test("admit refuses each case once, never echoing the client's value", function()
	-- catches: a verb taken from someone outside the car, a SKIP before the lock, a pick of any bay
	local DESTS = { AWAY.key }
	type Case = { verb: string, who: SkyCarRide.Who, arg: any, why: string }
	local seated: SkyCarRide.Who = { seatedIn = "CarA", near = "CarA", car = "CarA", state = CAR.Flying }
	local stranger: SkyCarRide.Who = { seatedIn = nil, near = nil, car = "CarA", state = CAR.Flying }
	local boarding: SkyCarRide.Who = { seatedIn = "CarA", near = "CarA", car = "CarA", state = CAR.Boarding }
	local cases: { Case } = {
		{ verb = "Teleport", who = seated, arg = nil, why = R.UnknownVerb },
		{ verb = VERB.Go, who = stranger, arg = nil, why = R.NotSeated },
		{ verb = VERB.Skip, who = stranger, arg = nil, why = R.NotSeated },
		{ verb = VERB.Skip, who = boarding, arg = nil, why = R.SeatsFree },
		{ verb = VERB.Pick, who = stranger, arg = AWAY.key, why = R.NotNear },
		{ verb = VERB.Pick, who = boarding, arg = "Elsewhere", why = R.NotDest },
		{ verb = VERB.Pick, who = boarding, arg = 7, why = R.NotDest },
	}
	for _, case in cases do
		local ok, why = SkyCarRide.admit(case.verb, case.who, DESTS, case.arg)
		check(not ok and why == case.why, case.verb .. ": " .. tostring(why) .. " not " .. case.why)
		for _, sent in { case.verb, tostring(case.arg) } do
			check(why ~= nil and string.find(why, sent, 1, true) == nil, "echoes " .. sent)
		end
	end
	check(SkyCarRide.admit(VERB.Go, boarding, DESTS, nil), "a seated rider's Go")
	check(SkyCarRide.admit(VERB.Skip, seated, DESTS, nil), "a locked rider's Skip")
	check(SkyCarRide.admit(VERB.Pick, boarding, DESTS, AWAY.key), "a near player's Pick of a destination")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_ride: " .. table.concat(failed, ", "))
end
