--!strict
-- Offline tests for the player-flown sky cars' state machine (ReplicatedStorage.DalbitSkyCar.SkyCarPilots; brief 69
-- items 5-7, 9-11, 26, 27, 31, 38, 47 and 48). Each row of the transition table runs, with its effects in the order the
-- glue applies them, and the last test fails when a row went untested or a pair that has no row was accepted. They
-- catch: a player without VIP or staff getting a car; a summon inside the cooldown; an indoor summon with no marker; a
-- second car per player; a fleet car taken away from its pad, booked by an NPC party, with someone aboard, or with no
-- replacement due; the city's traffic or another pilot's reserved car taken; a reserve timer that runs with someone
-- aboard, keeps running when its pilot returns, or ends before Kit.SkyCar.Pilot.ReserveTime; a send-off that skips
-- setting riders down; a player sending another's car away; a leaving owner's car left behind; LOCK set by anyone but
-- the owner; a pilot dropping out up high whose car is not sunk, or sunk while low; the goals missed or reported on the wrong edge; staff rows for a leaving car; and a refused event that
-- changes the registry. Kit comes in as source
-- text with the stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilots.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarPilots = require("../SkyCarPilots")
local SkyCarPilotRules = require("../SkyCarPilotRules")

type Registry = SkyCarPilots.Registry
type Ctx = SkyCarPilots.Ctx
type Effect = SkyCarPilots.Effect
type Fleet = SkyCarPilots.Fleet
type PilotEvent = SkyCarPilots.PilotEvent
type Access = SkyCarPilotRules.Access

local C = Kit.SkyCar
local P = C.Pilot
local State, Event, Out, Refusal = SkyCarPilots.State, SkyCarPilots.Event, SkyCarPilots.Out, SkyCarPilots.Refusal
local Target, Arrive, Plate = SkyCarPilots.Target, SkyCarPilots.Arrive, SkyCarPilotRules.Plate

local NOBODY: Access = { vip = false, staff = false }
local VIP: Access = { vip = true, staff = false }
local STAFF: Access = { vip = false, staff = true }
local ALICE, BOB, STAFFER = 101, 202, 303
local BAY, PAD = "Moon", "MoonHome1"
-- the clock at the first event
local T0 = 1000
-- a moment, well under every Kit.SkyCar.Pilot time, for "just before" a deadline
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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- every car state and event pair the tests fired on a car and the machine accepted
local accepted: { [string]: boolean } = {}
local function pairKey(state: string, event: string): string
	return state .. "/" .. event
end

-- fires and records the car's state before, for the coverage test
local function fire(reg: Registry, event: PilotEvent, ctx: Ctx, now: number): ({ Effect }, string?)
	local id = ctx.car
	if id == nil and ctx.target ~= nil and ctx.target.kind == Target.Player then
		id = ctx.target.car
	end
	local car = if id ~= nil then SkyCarPilots.car(reg, id) else nil
	local before = if car ~= nil then car.state else nil
	local out, refusal = SkyCarPilots.fire(reg, event, ctx, now)
	if refusal == nil and before ~= nil then
		accepted[pairKey(before, event)] = true
	end
	return out, refusal
end

-- the effects' kinds, comma-joined, in order
local function kinds(out: { Effect }): string
	local list = {}
	for _, e in out do
		table.insert(list, e.kind)
	end
	return table.concat(list, ",")
end
local function join(list: { string }): string
	return table.concat(list, ",")
end

-- an effect's fields as one flat record, refined by kind, so a test reads any field
type Flat = {
	kind: string,
	car: number?,
	owner: number?,
	plate: string?,
	at: string?,
	fleet: string?,
	bay: string?,
	pad: string?,
	player: number?,
	endsAt: number?,
	locked: boolean?,
	pilot: number?,
}
local function flat(e: Effect): Flat
	local f: Flat = { kind = e.kind }
	if e.kind == Out.Spawn then
		f.car, f.owner, f.plate, f.at = e.car, e.owner, e.plate, e.at
	elseif e.kind == Out.Adopt then
		f.car, f.fleet, f.owner, f.plate = e.car, e.fleet, e.owner, e.plate
	elseif e.kind == Out.Replace then
		f.bay, f.pad = e.bay, e.pad
	elseif e.kind == Out.SeatPilot then
		f.car, f.player = e.car, e.player
	elseif e.kind == Out.StartReserve then
		f.car, f.endsAt = e.car, e.endsAt
	elseif e.kind == Out.CancelReserve or e.kind == Out.SetDown or e.kind == Out.FlyOff or e.kind == Out.Sink then
		f.car = e.car
	elseif e.kind == Out.StartCooldown then
		f.player, f.endsAt = e.player, e.endsAt
	elseif e.kind == Out.SetLock then
		f.car, f.locked = e.car, e.locked
	elseif e.kind == Out.FirstFlight or e.kind == Out.RooftopLanding or e.kind == Out.CarriedFive then
		f.pilot = e.pilot
	end
	return f
end

type FleetOver = { docked: boolean?, booked: boolean?, riders: number? }
local function fleet(over: FleetOver?): Fleet
	local o: FleetOver = if over ~= nil then over else {}
	return {
		id = "MoonCar1",
		bay = BAY,
		pad = PAD,
		docked = if o.docked ~= nil then o.docked else true,
		booked = if o.booked ~= nil then o.booked else false,
		riders = if o.riders ~= nil then o.riders else 0,
	}
end

-- a registry with ALICE's summoned car, Waiting with its reserve running from T0
local function summoned(): (Registry, number)
	local reg = SkyCarPilots.new(C)
	local _, refusal = fire(reg, Event.Summon, { player = ALICE, access = VIP }, T0)
	assert(refusal == nil, refusal)
	return reg, SkyCarPilots.carOf(reg, ALICE) :: number
end

-- a registry with ALICE flying her car
local function piloted(): (Registry, number)
	local reg, id = summoned()
	local _, refusal =
		fire(reg, Event.Take, { player = ALICE, access = VIP, target = { kind = Target.Player, car = id } }, T0)
	assert(refusal == nil, refusal)
	return reg, id
end

local function stateOf(reg: Registry, id: number): string?
	local car = SkyCarPilots.car(reg, id)
	return if car ~= nil then car.state else nil
end

-- ---------------------------------------------------------------- summon
test("summon: VIP or staff only, beside the player, cooldown and reserve started", function()
	local reg = SkyCarPilots.new(C)
	local out, refusal = fire(reg, Event.Summon, { player = BOB, access = NOBODY }, T0)
	check(#out == 0 and refusal == Refusal.NoAccess, "neither VIP nor staff")
	out, refusal = fire(reg, Event.Summon, { player = BOB }, T0)
	check(refusal == Refusal.NoAccess, "no access given")
	out, refusal = fire(reg, Event.Summon, { player = ALICE, access = VIP }, T0)
	eq(refusal, nil, "VIP")
	eq(kinds(out), join({ Out.Spawn, Out.StartCooldown, Out.StartReserve }), "effects")
	local spawn = flat(out[1])
	check(spawn.owner == ALICE and spawn.plate == Plate.Vip and spawn.at == Arrive.Beside, "spawn beside, VIP plate")
	eq(flat(out[2]).endsAt, T0 + P.SummonCooldown, "cooldown end")
	eq(flat(out[3]).endsAt, T0 + P.ReserveTime, "reserve end")
	eq(stateOf(reg, spawn.car :: number), State.Waiting, "waits for its pilot")
	eq(SkyCarPilots.carOf(reg, ALICE), spawn.car, "ALICE's car")
end)

test("summon indoors arrives outside with the marker; staff get the STAFF plate", function()
	local reg = SkyCarPilots.new(C)
	local out = fire(reg, Event.Summon, { player = STAFFER, access = STAFF, indoors = true }, T0)
	local spawn = flat(out[1])
	check(spawn.at == Arrive.Outside and spawn.plate == Plate.Staff, "outside, STAFF")
end)

test("the summon cooldown counts down and refuses until it ends", function()
	local reg = summoned()
	eq(SkyCarPilots.cooldownLeft(reg, ALICE, T0), P.SummonCooldown, "at the summon")
	eq(SkyCarPilots.cooldownLeft(reg, BOB, T0), 0, "per player")
	local near = T0 + P.SummonCooldown - BEFORE
	local first = SkyCarPilots.carOf(reg, ALICE)
	local out, refusal = fire(reg, Event.Summon, { player = ALICE, access = VIP }, near)
	check(#out == 0 and refusal == Refusal.Cooldown, "inside the cooldown")
	eq(SkyCarPilots.carOf(reg, ALICE), first, "the refused summon changed nothing")
	eq(SkyCarPilots.cooldownLeft(reg, ALICE, T0 + P.SummonCooldown), 0, "at its end")
end)

test("one car per player: a second summon sends the first off, riders set down first", function()
	local reg, first = summoned()
	local later = T0 + P.SummonCooldown
	local out, refusal = fire(reg, Event.Summon, { player = ALICE, access = VIP }, later)
	eq(refusal, nil, "after the cooldown")
	eq(kinds(out), join({ Out.CancelReserve, Out.SetDown, Out.Spawn, Out.StartCooldown, Out.StartReserve }), "effects")
	eq(flat(out[2]).car, first, "the first car sets down")
	eq(stateOf(reg, first), State.Leaving, "the first car leaves")
	check(SkyCarPilots.carOf(reg, ALICE) ~= first, "the new car is hers")
end)

-- ---------------------------------------------------------------- take
test("take a fleet car: docked and empty only; it becomes hers and the bay is due a replacement", function()
	local reg = SkyCarPilots.new(C)
	local ctx = { player = ALICE, access = VIP, target = { kind = Target.Fleet, fleet = fleet({ docked = false }) } }
	local out, refusal = fire(reg, Event.Take, ctx, T0)
	check(#out == 0 and refusal == Refusal.NotDocked, "away from its pad")
	ctx.target = { kind = Target.Fleet, fleet = fleet({ booked = true }) }
	out, refusal = fire(reg, Event.Take, ctx, T0)
	check(#out == 0 and refusal == Refusal.Booked, "booked by an NPC party on its way")
	ctx.target = { kind = Target.Fleet, fleet = fleet({ riders = 1 }) }
	out, refusal = fire(reg, Event.Take, ctx, T0)
	check(#out == 0 and refusal == Refusal.Occupied, "someone aboard")
	eq(SkyCarPilots.canTake(reg, ctx), Refusal.Occupied, "canTake agrees")
	ctx.target = { kind = Target.Fleet, fleet = fleet() }
	eq(SkyCarPilots.canTake(reg, ctx), nil, "canTake: free")
	out, refusal = fire(reg, Event.Take, ctx, T0)
	eq(refusal, nil, "docked and empty")
	eq(kinds(out), join({ Out.Adopt, Out.Replace, Out.SeatPilot }), "effects")
	local adopt, replace = flat(out[1]), flat(out[2])
	check(adopt.fleet == "MoonCar1" and adopt.owner == ALICE and adopt.plate == Plate.Vip, "adopted")
	check(replace.bay == BAY and replace.pad == PAD, "the pad's replacement")
	eq(stateOf(reg, adopt.car :: number), State.Piloted, "she flies it")
	eq(SkyCarPilots.carOf(reg, ALICE), adopt.car, "hers")
	eq(SkyCarPilots.cooldownLeft(reg, ALICE, T0), 0, "a take starts no summon cooldown")
end)

test("take: never without access, never traffic, never another pilot's car", function()
	local reg, id = summoned()
	local mine = { kind = Target.Player, car = id }
	local out, refusal = fire(reg, Event.Take, { player = BOB, access = NOBODY, target = mine }, T0)
	check(#out == 0 and refusal == Refusal.NoAccess, "no access")
	out, refusal = fire(reg, Event.Take, { player = BOB, access = VIP, target = { kind = Target.Traffic } }, T0)
	check(#out == 0 and refusal == Refusal.Traffic, "traffic")
	out, refusal = fire(reg, Event.Take, { player = BOB, access = VIP }, T0)
	check(#out == 0 and refusal == Refusal.NoTarget, "no target")
	out, refusal = fire(reg, Event.Take, { player = BOB, access = STAFF, target = mine }, T0)
	check(#out == 0 and refusal == Refusal.NotYours, "ALICE's reserved car, even for staff")
	eq(SkyCarPilots.canTake(reg, { player = BOB, access = VIP, target = mine }), Refusal.NotYours, "canTake agrees")
	out, refusal =
		fire(reg, Event.Take, { player = BOB, access = VIP, target = { kind = Target.Player, car = 99 } }, T0)
	check(#out == 0 and refusal == Refusal.NoCar, "no such car")
	eq(stateOf(reg, id), State.Waiting, "unchanged")
end)

test("taking a fleet car sends the last car off", function()
	local reg, first = piloted()
	local out =
		fire(reg, Event.Take, { player = ALICE, access = VIP, target = { kind = Target.Fleet, fleet = fleet() } }, T0)
	eq(kinds(out), join({ Out.SetDown, Out.Adopt, Out.Replace, Out.SeatPilot }), "effects")
	eq(stateOf(reg, first), State.Leaving, "the last car leaves")
end)

test("the pilot back in her own Waiting car stops the reserve", function()
	local reg, id = summoned()
	local ctx = { player = ALICE, access = VIP, target = { kind = Target.Player, car = id } }
	eq(SkyCarPilots.canTake(reg, ctx), nil, "canTake")
	local out = fire(reg, Event.Take, ctx, T0 + 1)
	eq(kinds(out), join({ Out.CancelReserve, Out.SeatPilot }), "effects")
	eq(stateOf(reg, id), State.Piloted, "piloted")
	eq(SkyCarPilots.canTake(reg, ctx), Refusal.NoRow, "already at the controls")
	local _, refusal = fire(reg, Event.Take, ctx, T0 + 1)
	eq(refusal, Refusal.NoRow, "a second take")
end)

-- ---------------------------------------------------------------- the reserve
test("the reserve runs only empty and restarts in full when the pilot leaves again", function()
	local reg, id = piloted()
	local t1 = T0 + 10
	local out = fire(reg, Event.PilotLeft, { player = ALICE, car = id, riders = 2 }, t1)
	eq(kinds(out), "", "riders aboard: no reserve")
	eq(stateOf(reg, id), State.Waiting, "waiting, reserved")
	eq(#SkyCarPilots.due(reg, t1 + 10 * P.ReserveTime), 0, "never due with riders aboard")
	out = fire(reg, Event.Riders, { player = BOB, car = id, riders = 0 }, t1 + 5)
	eq(kinds(out), Out.StartReserve, "emptied: the reserve starts")
	eq(flat(out[1]).endsAt, t1 + 5 + P.ReserveTime, "its end")
	out = fire(reg, Event.Riders, { player = BOB, car = id, riders = 0 }, t1 + 6)
	eq(kinds(out), "", "still empty: no restart")
	out = fire(reg, Event.Riders, { player = BOB, car = id, riders = 1 }, t1 + 7)
	eq(kinds(out), Out.CancelReserve, "someone sat down")
	-- the pilot comes back and leaves again: a full ReserveTime from the second leave
	fire(reg, Event.Riders, { player = BOB, car = id, riders = 0 }, t1 + 8)
	fire(reg, Event.Take, { player = ALICE, access = VIP, target = { kind = Target.Player, car = id } }, t1 + 9)
	local t2 = t1 + 50
	out = fire(reg, Event.PilotLeft, { player = ALICE, car = id }, t2)
	eq(kinds(out), Out.StartReserve, "left empty")
	eq(flat(out[1]).endsAt, t2 + P.ReserveTime, "reset to a full reserve")
	eq(#SkyCarPilots.due(reg, t2 + P.ReserveTime - BEFORE), 0, "not yet due")
	local _, refusal = fire(reg, Event.ReserveEnd, { player = ALICE, car = id }, t2 + P.ReserveTime - BEFORE)
	eq(refusal, Refusal.NoTimer, "ReserveEnd before its deadline")
	local due = SkyCarPilots.due(reg, t2 + P.ReserveTime)
	check(#due == 1 and due[1] == id, "due at its end")
	out = fire(reg, Event.ReserveEnd, { player = ALICE, car = id }, t2 + P.ReserveTime)
	eq(kinds(out), join({ Out.SetDown }), "flies off, set down first")
	eq(SkyCarPilots.carOf(reg, ALICE), nil, "no longer hers")
end)

test("ReserveEnd with no reserve running is refused", function()
	local reg, id = summoned()
	fire(reg, Event.Riders, { player = BOB, car = id, riders = 1 }, T0)
	local out, refusal = fire(reg, Event.ReserveEnd, { player = ALICE, car = id }, T0 + 10 * P.ReserveTime)
	check(#out == 0 and refusal == Refusal.NoTimer, "no timer")
	eq(stateOf(reg, id), State.Waiting, "unchanged")
end)

-- ---------------------------------------------------------------- send-off
test("a pilot dropping out up high: the car sinks and stays reserved; low, nothing sinks", function()
	local reg, id = piloted()
	local out = fire(reg, Event.PilotLeft, { player = ALICE, car = id, riders = 0, high = true }, T0 + 1)
	eq(kinds(out), join({ Out.StartReserve, Out.Sink }), "high: reserve, sink")
	eq(stateOf(reg, id), State.Waiting, "reserved waiting")
	eq(#SkyCarPilots.due(reg, T0 + 1 + P.ReserveTime), 1, "the two-minute empty reserve runs")
	local low, id2 = piloted()
	out = fire(low, Event.PilotLeft, { player = ALICE, car = id2, riders = 0, high = false }, T0 + 1)
	eq(kinds(out), Out.StartReserve, "low: no sink")
end)

test("send away: own instant, staff any, another player refused; SetDownDone flies it off", function()
	local reg, id = piloted()
	local out, refusal = fire(reg, Event.SendAway, { player = BOB, access = VIP, car = id }, T0)
	check(#out == 0 and refusal == Refusal.NotYours, "a player, another's car")
	out, refusal = fire(reg, Event.SendAway, { player = STAFFER, access = STAFF, car = id }, T0)
	eq(refusal, nil, "staff")
	eq(kinds(out), Out.SetDown, "riders set down first")
	out = fire(reg, Event.Riders, { player = BOB, car = id, riders = 0 }, T0)
	eq(kinds(out), "", "seats emptying while it sets down")
	out, refusal = fire(reg, Event.SendAway, { player = ALICE, access = VIP, car = id }, T0)
	eq(refusal, Refusal.NoRow, "already leaving")
	out = fire(reg, Event.SetDownDone, { player = ALICE, car = id }, T0 + 1)
	eq(kinds(out), Out.FlyOff, "flies off")
	eq(SkyCarPilots.car(reg, id), nil, "forgotten")
	local reg2, id2 = summoned()
	out, refusal = fire(reg2, Event.SendAway, { player = ALICE, access = VIP, car = id2 }, T0)
	eq(refusal, nil, "her own")
	eq(kinds(out), join({ Out.CancelReserve, Out.SetDown }), "own, waiting")
end)

test("the owner leaving sends her car off; nothing for a player with no car", function()
	local reg, id = piloted()
	local out, refusal = fire(reg, Event.OwnerLeft, { player = ALICE }, T0)
	eq(refusal, nil, "accepted")
	eq(kinds(out), Out.SetDown, "set down, then flies off")
	eq(stateOf(reg, id), State.Leaving, "leaving")
	eq(SkyCarPilots.cooldownLeft(reg, ALICE, T0), 0, "her cooldown forgotten")
	out, refusal = fire(reg, Event.OwnerLeft, { player = BOB }, T0)
	check(#out == 0 and refusal == nil, "no car")
end)

-- ---------------------------------------------------------------- LOCK and goals
test("LOCK: only the owner, while piloting", function()
	local reg, id = piloted()
	local out, refusal = fire(reg, Event.Riders, { player = BOB, car = id, riders = 1 }, T0)
	check(#out == 0 and refusal == nil, "a rider boarding a piloted car changes nothing")
	out, refusal = fire(reg, Event.Lock, { player = BOB, car = id }, T0)
	check(#out == 0 and refusal == Refusal.NotYours, "another player")
	out = fire(reg, Event.Lock, { player = ALICE, car = id }, T0)
	check(kinds(out) == Out.SetLock and flat(out[1]).locked == true, "locked")
	local car = SkyCarPilots.car(reg, id)
	check(car ~= nil and car.locked, "the record")
	out = fire(reg, Event.Unlock, { player = ALICE, car = id }, T0)
	check(flat(out[1]).locked == false, "unlocked")
end)

test("goals: each Flew is a FirstFlight, a full car a CarriedFive, a roof Touchdown a RooftopLanding", function()
	local reg, id = piloted()
	local out = fire(reg, Event.Flew, { player = ALICE, car = id, riders = C.Seats - 2 }, T0)
	eq(kinds(out), Out.FirstFlight, "short of a full car")
	check(flat(out[1]).pilot == ALICE, "the pilot")
	out = fire(reg, Event.Flew, { player = ALICE, car = id, riders = C.Seats - 1 }, T0)
	eq(kinds(out), join({ Out.FirstFlight, Out.CarriedFive }), "every other seat taken")
	out = fire(reg, Event.Touchdown, { player = ALICE, car = id, roof = false }, T0)
	eq(kinds(out), "", "not a roof")
	out = fire(reg, Event.Touchdown, { player = ALICE, car = id, roof = true }, T0)
	eq(kinds(out), Out.RooftopLanding, "a roof")
	fire(reg, Event.PilotLeft, { player = ALICE, car = id }, T0)
	local _, refusal = fire(reg, Event.Flew, { player = ALICE, car = id }, T0)
	eq(refusal, Refusal.NoRow, "no goal without a pilot")
end)

-- ---------------------------------------------------------------- staff rows
test("the staff panel's rows: plate, pilot and riders; no leaving car", function()
	local reg, alice = piloted()
	fire(reg, Event.Summon, { player = STAFFER, access = STAFF }, T0)
	local staffCar = SkyCarPilots.carOf(reg, STAFFER) :: number
	fire(reg, Event.Summon, { player = BOB, access = VIP }, T0)
	local bob = SkyCarPilots.carOf(reg, BOB) :: number
	fire(reg, Event.SendAway, { player = BOB, access = VIP, car = bob }, T0)
	local names = { [ALICE] = "Alice", [STAFFER] = "Sam" }
	local rows = SkyCarPilots.rows(reg, { [alice] = 3 }, names)
	eq(#rows, 2, "two cars out")
	check(rows[1].car == alice and rows[1].plate == P.Plates.Vip and rows[1].pilot == "Alice", "ALICE's row")
	eq(rows[1].riders, 3, "her riders")
	check(rows[2].car == staffCar and rows[2].plate == P.Plates.Staff and rows[2].riders == 0, "the staff car's row")
end)

-- ---------------------------------------------------------------- coverage
test("every row of the table ran, and only rows were accepted", function()
	-- by key: each names table's keys are its own values (the module's State and Event)
	for stateKey in State do
		for eventKey in Event do
			local state, event = tostring(stateKey), tostring(eventKey)
			local key = pairKey(state, event)
			local has = SkyCarPilots.handles(state, event)
			check(not has or accepted[key] == true, key .. " has a row no test ran")
			check(has or accepted[key] == nil, key .. " has no row but was accepted")
		end
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_pilots: " .. table.concat(failed, ", "))
end
