--!strict
-- The sky car's state machine (brief 68; docs/detail-notes/68/runtime.md "The car's states"; docs/ops/rules.md "States
-- ... are explicit"): one car's states, the events that move it and the outputs the server's glue applies, from a
-- transition table. Pure Luau with no Roblox API and an injected clock: a timer is a deadline number, and the glue asks
-- `due` for the event that fell due and fires it. The glue feeds events and applies the outputs in order; it decides
-- nothing itself.
--   SkyCarMachine.new(id, homeBay, homePad, cfg) -> Car   a car Docked on its Home pad (homePad: that pad's id); cfg is
--                                                          Kit.SkyCar (Countdown, Dwell, StrandTimeout)
--   SkyCarMachine.returning(id, homeBay, homePad, cfg) -> Car   a new car flying in to its Home pad, Returning with its
--                                    seats locked (brief 69 item 6: the fleet's replacement for a car a player took);
--                                    its PathEnd docks it as any flight home does
--   SkyCarMachine.fire(car, event, ctx, now) -> ({ Output }, string?)
--                                    applies the event's row and returns its outputs; an event with no row, or one its
--                                    row's guard turns down, returns no outputs and the reason (a Refusal value), leaves
--                                    the car as it was, and never throws
--   SkyCarMachine.due(car, now) -> CarEvent?   the running timer's event (CountdownEnd, DwellEnd or StrandEnd) once its
--                                              deadline has come, else nil
--   SkyCarMachine.state(car) -> CarState
--   SkyCarMachine.handles(state, event) -> boolean   the transition table has the row (any strings: a name that is no
--                                                    state or event has none)
-- Ctx: dest (a bay key, for Ride), riders (the seated count), instant (an NPC trip: Ride departs with no countdown) and
-- padFree (the destination's Arrival pad can be reserved: SkyCarPads.holder is nil or this car).
-- Car (read-only outside this module): state; bay (the bay it stands at, or flies from); dest (the bay it boards or flies
-- for, nil while Docked or Landed); timer (the one running deadline).
-- Output, a tagged union on kind (SkyCarMachine.Out):
--   StartCountdown, StartDwell, StartStrand (endsAt)   a timer started; CancelCountdown   the countdown stopped
--   LockSeats, UnlockSeats                              the seats lock at the countdown's end and for the flight home,
--                                                       and unlock at every touchdown
--   ReservePad(bay), FreePad(bay)                       the bay's Arrival pad, reserved before a departure for it and
--                                                       freed as the car leaves it
--   Depart(from, to)                                    the flight starts: two PadRefs (Home with this car's homePad id,
--                                                       or a bay's one Arrival pad: SkyCarPads.arrival)
--   SetOut                                              the riders still seated are set out on the deck
--   Chime                                               at RIDE and at every touchdown
-- The rules (runtime.md's table, with one rule for where a car rests):
--   - Ride, from Docked or Landed, starts Boarding for its destination: any other bay from home; only the home bay from an
--     Arrival pad. It chimes and starts the countdown, or departs at once when instant. Ride while Boarding joins the
--     same flight and changes nothing.
--   - Go (a seated rider's RIDE NOW) or the countdown's end departs: a trip to another bay reserves its Arrival pad or
--     waits Holding, seats locked, for PadFreed; a trip home lands on the car's own Home pad, which is never taken.
--   - A car resting where it stands is Docked on its Home pad, or Landed on an Arrival pad with the dwell (empty) or the
--     strand timeout (riders seated) running. Boarding emptied rests again; Landed switches timers when occupancy crosses zero.
--   - DwellEnd, or StrandEnd after SetOut, flies home empty (Returning); the path's end rests the car where it landed.
-- Test: tests/skycar_machine.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarMachine. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMachine.luau.
local SkyCarNames = require("./SkyCarNames")
local SkyCarTypes = require("./SkyCarTypes")

type CarState = SkyCarTypes.CarState
type CarEvent = SkyCarTypes.CarEvent
type Config = SkyCarTypes.Config

local State, Event, Role = SkyCarNames.State, SkyCarNames.Event, SkyCarNames.Role

-- a pad as the machine names it: a Home pad carries the car's homePad id; an Arrival pad is its bay's only one
export type PadRef = { bay: string, role: string, id: string? }

export type Output =
	{ kind: "StartCountdown" | "StartDwell" | "StartStrand", endsAt: number }
	| { kind: "CancelCountdown" | "LockSeats" | "UnlockSeats" | "SetOut" | "Chime" }
	| { kind: "ReservePad" | "FreePad", bay: string }
	| { kind: "Depart", from: PadRef, to: PadRef }

export type Ctx = { dest: string?, riders: number, instant: boolean, padFree: boolean }

export type Timer = { event: CarEvent, at: number }

export type Car = {
	id: string,
	homeBay: string,
	homePad: string,
	cfg: Config,
	state: CarState,
	bay: string,
	dest: string?,
	timer: Timer?,
}

local Out = table.freeze({
	StartCountdown = "StartCountdown" :: "StartCountdown",
	CancelCountdown = "CancelCountdown" :: "CancelCountdown",
	LockSeats = "LockSeats" :: "LockSeats",
	UnlockSeats = "UnlockSeats" :: "UnlockSeats",
	ReservePad = "ReservePad" :: "ReservePad",
	FreePad = "FreePad" :: "FreePad",
	Depart = "Depart" :: "Depart",
	SetOut = "SetOut" :: "SetOut",
	Chime = "Chime" :: "Chime",
	StartDwell = "StartDwell" :: "StartDwell",
	StartStrand = "StartStrand" :: "StartStrand",
})

-- why fire turned an event down
local Refusal = table.freeze({
	NoRow = "the event has no row in this state",
	NoDest = "Ride from home needs a destination bay",
	HereAlready = "the destination is the bay the car stands at",
	OnlyHome = "from an Arrival pad the car goes only to its home bay",
	OtherDest = "the car is boarding for another bay",
	NoRider = "Go needs a seated rider",
	NoTimer = "the event's timer is not running",
})

local SkyCarMachine = {}
SkyCarMachine.Out = Out
SkyCarMachine.Refusal = Refusal

-- a row: it returns a Refusal before it changes anything, or changes the car and appends its outputs
type Step = (car: Car, ctx: Ctx, now: number, out: { Output }) -> string?

function SkyCarMachine.new(id: string, homeBay: string, homePad: string, cfg: Config): Car
	return {
		id = id,
		homeBay = homeBay,
		homePad = homePad,
		cfg = cfg,
		state = State.Docked,
		bay = homeBay,
		dest = nil,
		timer = nil,
	}
end

function SkyCarMachine.returning(id: string, homeBay: string, homePad: string, cfg: Config): Car
	local car = SkyCarMachine.new(id, homeBay, homePad, cfg)
	car.state = State.Returning
	car.dest = homeBay
	return car
end

local function homeRef(car: Car): PadRef
	return { bay = car.homeBay, role = Role.Home, id = car.homePad }
end

local function arrivalRef(bay: string): PadRef
	return { bay = bay, role = Role.Arrival, id = nil }
end

local function atHome(car: Car): boolean
	return car.bay == car.homeBay
end

local function startTimer(car: Car, event: CarEvent, at: number)
	car.timer = { event = event, at = at }
end

-- the car rests where it stands: Docked on its Home pad; Landed on an Arrival pad, its dwell or strand timeout running
local function rest(car: Car, riders: number, now: number, out: { Output })
	car.dest = nil
	if atHome(car) then
		car.state, car.timer = State.Docked, nil
	elseif riders > 0 then
		car.state = State.Landed
		startTimer(car, Event.StrandEnd, now + car.cfg.StrandTimeout)
		table.insert(out, { kind = Out.StartStrand, endsAt = now + car.cfg.StrandTimeout })
	else
		car.state = State.Landed
		startTimer(car, Event.DwellEnd, now + car.cfg.Dwell)
		table.insert(out, { kind = Out.StartDwell, endsAt = now + car.cfg.Dwell })
	end
end

-- the flight to `to` starts from where the car stands, freeing the Arrival pad it leaves
local function leave(car: Car, to: PadRef, state: CarState, out: { Output })
	local from = if atHome(car) then homeRef(car) else arrivalRef(car.bay)
	if from.role == Role.Arrival then
		table.insert(out, { kind = Out.FreePad, bay = car.bay })
	end
	table.insert(out, { kind = Out.Depart, from = from, to = to })
	car.state, car.timer = state, nil
end

-- the countdown is over (or skipped): seats lock; another bay's Arrival pad is reserved, or the car holds for it
local function depart(car: Car, ctx: Ctx, out: { Output })
	local dest = car.dest :: string
	local visiting = dest ~= car.homeBay
	if car.state ~= State.Holding then
		table.insert(out, { kind = Out.LockSeats })
	end
	if visiting and not ctx.padFree then
		car.state, car.timer = State.Holding, nil
		return
	end
	if visiting then
		table.insert(out, { kind = Out.ReservePad, bay = dest })
	end
	leave(car, if visiting then arrivalRef(dest) else homeRef(car), State.Flying, out)
end

-- the trip a Ride asks for: any other bay from home, only the home bay from an Arrival pad
local function rideDest(car: Car, ctx: Ctx): (string?, string?)
	if not atHome(car) then
		if ctx.dest ~= nil and ctx.dest ~= car.homeBay then
			return nil, Refusal.OnlyHome
		end
		return car.homeBay, nil
	end
	if ctx.dest == nil then
		return nil, Refusal.NoDest
	end
	if ctx.dest == car.bay then
		return nil, Refusal.HereAlready
	end
	return ctx.dest, nil
end

local function ride(car: Car, ctx: Ctx, now: number, out: { Output }): string?
	local dest, refusal = rideDest(car, ctx)
	if dest == nil then
		return refusal
	end
	car.state, car.dest = State.Boarding, dest
	table.insert(out, { kind = Out.Chime })
	if ctx.instant then
		depart(car, ctx, out)
	else
		startTimer(car, Event.CountdownEnd, now + car.cfg.Countdown)
		table.insert(out, { kind = Out.StartCountdown, endsAt = now + car.cfg.Countdown })
	end
	return nil
end

local function join(car: Car, ctx: Ctx, _now: number, _out: { Output }): string?
	if ctx.dest ~= nil and ctx.dest ~= car.dest then
		return Refusal.OtherDest
	end
	return nil
end

local function go(car: Car, ctx: Ctx, _now: number, out: { Output }): string?
	if ctx.riders < 1 then
		return Refusal.NoRider
	end
	table.insert(out, { kind = Out.CancelCountdown })
	depart(car, ctx, out)
	return nil
end

-- a timer's row: only while that timer runs
local function timed(event: CarEvent, step: (car: Car, ctx: Ctx, now: number, out: { Output }) -> ()): Step
	return function(car: Car, ctx: Ctx, now: number, out: { Output }): string?
		local timer = car.timer
		if timer == nil or timer.event ~= event then
			return Refusal.NoTimer
		end
		step(car, ctx, now, out)
		return nil
	end
end

local countdownEnd = timed(Event.CountdownEnd, function(car: Car, ctx: Ctx, _now: number, out: { Output })
	depart(car, ctx, out)
end)

local function padFreed(car: Car, ctx: Ctx, _now: number, out: { Output }): string?
	depart(car, ctx, out)
	return nil
end

local function emptiedBoarding(car: Car, _ctx: Ctx, now: number, out: { Output }): string?
	table.insert(out, { kind = Out.CancelCountdown })
	rest(car, 0, now, out)
	return nil
end

local function emptiedLanded(car: Car, _ctx: Ctx, now: number, out: { Output }): string?
	rest(car, 0, now, out)
	return nil
end

local function occupied(car: Car, ctx: Ctx, now: number, out: { Output }): string?
	if ctx.riders > 0 and car.timer ~= nil and car.timer.event == Event.DwellEnd then
		rest(car, ctx.riders, now, out)
	end
	return nil
end

local function goHome(car: Car, out: { Output })
	table.insert(out, { kind = Out.LockSeats })
	car.dest = car.homeBay
	leave(car, homeRef(car), State.Returning, out)
end

local dwellEnd = timed(Event.DwellEnd, function(car: Car, ctx: Ctx, now: number, out: { Output })
	if ctx.riders > 0 then
		occupied(car, ctx, now, out)
	else
		goHome(car, out)
	end
end)

local strandEnd = timed(Event.StrandEnd, function(car: Car, _ctx: Ctx, _now: number, out: { Output })
	table.insert(out, { kind = Out.SetOut })
	goHome(car, out)
end)

-- the path's end: the car stands at the bay it flew to and rests there
local function pathEnd(car: Car, ctx: Ctx, now: number, out: { Output }): string?
	car.bay = car.dest :: string
	table.insert(out, { kind = Out.UnlockSeats })
	table.insert(out, { kind = Out.Chime })
	rest(car, if car.state == State.Returning then 0 else ctx.riders, now, out)
	return nil
end

-- the transition table: a state's rows by event; a pair that is not here has no row
local TABLE: { [string]: { [string]: Step } } = {
	[State.Docked] = {
		[Event.Ride] = ride,
	},
	[State.Boarding] = {
		[Event.Ride] = join,
		[Event.Go] = go,
		[Event.CountdownEnd] = countdownEnd,
		[Event.Emptied] = emptiedBoarding,
	},
	[State.Holding] = {
		[Event.PadFreed] = padFreed,
	},
	[State.Flying] = {
		[Event.PathEnd] = pathEnd,
	},
	[State.Landed] = {
		[Event.Ride] = ride,
		[Event.Emptied] = emptiedLanded,
		[Event.Occupied] = occupied,
		[Event.DwellEnd] = dwellEnd,
		[Event.StrandEnd] = strandEnd,
	},
	[State.Returning] = {
		[Event.PathEnd] = pathEnd,
	},
}
for _, row in TABLE do
	table.freeze(row)
end
table.freeze(TABLE)

local function stepFor(state: string, event: string): Step?
	local row = TABLE[state]
	return if row ~= nil then row[event] else nil
end

function SkyCarMachine.handles(state: string, event: string): boolean
	return stepFor(state, event) ~= nil
end

function SkyCarMachine.fire(car: Car, event: CarEvent, ctx: Ctx, now: number): ({ Output }, string?)
	local step = stepFor(car.state, event)
	if step == nil then
		return {}, Refusal.NoRow
	end
	local out: { Output } = {}
	local refusal = step(car, ctx, now, out)
	if refusal ~= nil then
		return {}, refusal
	end
	return out, nil
end

function SkyCarMachine.due(car: Car, now: number): CarEvent?
	local timer = car.timer
	if timer ~= nil and now >= timer.at then
		return timer.event
	end
	return nil
end

function SkyCarMachine.state(car: Car): CarState
	return car.state
end

return table.freeze(SkyCarMachine)
