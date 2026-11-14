--!strict
-- The player-flown sky cars' state machine (brief 69 items 5-7, 9-11, 26, 27, 31, 38, 47 and 48; docs/ops/rules.md
-- "States ... are explicit"): every player car, who owns it, its state and reserve timer, each player's last summon,
-- and the events that move them, returning the effects the server's glue applies in order. Pure Luau with no Roblox
-- API and an injected clock: a timer is a deadline number, and the glue asks `due` for the cars whose reserve ran out
-- and fires ReserveEnd for each. The glue feeds events and applies the effects; it decides nothing itself. The checks
-- with no state (access, plate, seats, exit, send-away kind) are SkyCarPilotRules'.
--   SkyCarPilots.new(cfg) -> Registry      no cars; cfg is Kit.SkyCar (SkyCarPilotRules.Config)
--   SkyCarPilots.fire(reg, event, ctx, now) -> ({ Effect }, string?)
--                         applies the event and returns its effects; an event its guard turns down returns no effects
--                         and the reason (a Refusal value), leaves the registry as it was, and never throws
--   SkyCarPilots.canTake(reg, ctx) -> string?   Take's guard alone: nil when ctx.player may take ctx.target now
--   SkyCarPilots.due(reg, now) -> { number }    the cars whose reserve deadline has come, by id
--   SkyCarPilots.carOf(reg, player) -> number?  the player's car (none while it is Leaving)
--   SkyCarPilots.car(reg, id) -> Car?           a car's record (read-only outside this module)
--   SkyCarPilots.cooldownLeft(reg, player, now) -> number   seconds until the player's next summon
--   SkyCarPilots.rows(reg, aboard, names) -> { Row }   the staff panel (item 48): every car not Leaving, by id, with its
--                         plate's word, its owner's name (names[owner]) and its riders (aboard[car]: the glue's count of
--                         players aboard besides the pilot, 0 when absent)
-- Players are UserIds and cars are the registry's own numbers (Spawn and Adopt give the glue each new one).
-- "Riders" means the players aboard besides the pilot, everywhere in this module.
-- Ctx: player (the acting player; the leaving owner for OwnerLeft; for events with no actor, Riders, ReserveEnd,
-- SetDownDone, Flew and Touchdown, the glue passes the car's owner and the rows never read it), access
-- (SkyCarPilotRules.Access; nil is neither VIP nor staff), car (the player car the event is about), target (Take's
-- car), riders (PilotLeft, Riders and Flew; nil is 0), high (PilotLeft: the car is not low, so it sinks), indoors (Summon), roof (Touchdown: it settled on a tower's roof).
-- The rules:
--   - Summon (VIP or staff, once the cooldown has passed) sends the player's last car off, spawns a car beside them
--     (Arrive.Beside) or, indoors, at the nearest open spot outside with the on-screen marker (Arrive.Outside; item 9),
--     starts the cooldown and waits Waiting for its pilot with the reserve running (item 11).
--   - Take (VIP or staff) seats the player at the controls of: a fleet car Docked on its Home pad, unbooked, with nobody
--     aboard (items 5 and 7), which becomes theirs and its bay is due a replacement (Replace, item 6); or their own
--     Waiting car, which stops its reserve. Another player's car and the city's traffic are never taken (items 5 and 11). Taking a
--     fleet car sends the player's last car off (item 10).
--   - A car Waiting for its pilot runs its reserve only with nobody aboard (item 11: "two minutes empty"): PilotLeft and
--     Riders start it at riders 0 and stop it otherwise; ReserveEnd sends the car off.
--   - Every way a car goes (a new summon or take, SendAway by its owner or by staff, ReserveEnd, OwnerLeft) is one send-
--     off: the reserve stops, the car is no longer its owner's, and SetDown lands it or sinks it to a safe drop and sets
--     everyone aboard out (items 27 and 31); the glue fires SetDownDone when done (at once with nobody aboard), and
--     FlyOff lifts it away and the registry forgets it. SendAway's confirm is the screen's (SkyCarPilotRules.sendAway).
--   - A pilot dropping out of a car that is high (PilotLeft with ctx.high: a seat leave, a reset or a death; item 59)
--     leaves it Waiting and reserved as above and gives Sink: the glue sinks it to a safe drop by the set-down's own
--     descent, its riders aboard; the seats unlock themselves once it is low (item 18: they stay held only up high).
--     Low, nothing more.
--   - Lock and Unlock (its owner, while piloting) set the car's LOCK (item 13).
--   - The MOON goals (items 38 and 41) are reported on edges, one effect each time, for the glue to count: Flew (the
--     piloted car moves off from stopped) gives FirstFlight, and CarriedFive when every other seat is taken
--     (cfg.Seats - 1 riders); Touchdown on a roof gives RooftopLanding.
-- Effect, a tagged union on kind (SkyCarPilots.Out): Spawn (car, owner, plate, at), Adopt (car, fleet: the fleet car's
-- id, owner, plate), Replace (bay, pad), SeatPilot (car, player), StartReserve (car, endsAt), CancelReserve (car),
-- StartCooldown (player, endsAt), SetLock (car, locked), SetDown (car), Sink (car), FlyOff (car), and the goals (SkyCarPilots.Goal)
-- FirstFlight, RooftopLanding and CarriedFive (pilot).
-- Test: tests/skycar_pilots.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilots. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau.
local SkyCarPilotRules = require("./SkyCarPilotRules")

type Access = SkyCarPilotRules.Access
type Plate = SkyCarPilotRules.Plate
type Config = SkyCarPilotRules.Config

export type CarState = "Piloted" | "Waiting" | "Leaving"
export type PilotEvent =
	"Summon"
	| "Take"
	| "PilotLeft"
	| "Riders"
	| "Lock"
	| "Unlock"
	| "SendAway"
	| "OwnerLeft"
	| "ReserveEnd"
	| "SetDownDone"
	| "Flew"
	| "Touchdown"
export type Arrive = "Beside" | "Outside"
-- a fleet car as the glue reads it: its id (SkyCarMachine's), its Home pad's bay and id, whether it is Docked there
-- (SkyCarMachine.State.Docked, which is resting on its Home pad), whether an NPC party has booked it and is on its way
-- to board (LifeSkyCar), and everyone aboard, NPC guests included (item 7: "nobody aboard")
export type Fleet = { id: string, bay: string, pad: string, docked: boolean, booked: boolean, riders: number }
export type Target = { kind: "Fleet", fleet: Fleet } | { kind: "Player", car: number } | { kind: "Traffic" }
export type Ctx = {
	player: number,
	access: Access?,
	car: number?,
	target: Target?,
	riders: number?,
	high: boolean?,
	indoors: boolean?,
	roof: boolean?,
}
export type GoalKind = "FirstFlight" | "RooftopLanding" | "CarriedFive"
export type Effect =
	{ kind: "Spawn", car: number, owner: number, plate: Plate, at: Arrive }
	| { kind: "Adopt", car: number, fleet: string, owner: number, plate: Plate }
	| { kind: "Replace", bay: string, pad: string }
	| { kind: "SeatPilot", car: number, player: number }
	| { kind: "StartReserve", car: number, endsAt: number }
	| { kind: "CancelReserve" | "SetDown" | "FlyOff" | "Sink", car: number }
	| { kind: "StartCooldown", player: number, endsAt: number }
	| { kind: "SetLock", car: number, locked: boolean }
	| { kind: GoalKind, pilot: number }
export type Car = { id: number, owner: number, plate: Plate, state: CarState, locked: boolean, reserveAt: number? }
export type Registry = {
	cfg: Config,
	cars: { [number]: Car },
	owned: { [number]: number },
	summoned: { [number]: number },
	nextId: number,
}
export type Row = { car: number, plate: string, pilot: string, riders: number }

local State = table.freeze({
	Piloted = "Piloted" :: "Piloted",
	Waiting = "Waiting" :: "Waiting",
	Leaving = "Leaving" :: "Leaving",
})

local Event = table.freeze({
	Summon = "Summon" :: "Summon",
	Take = "Take" :: "Take",
	PilotLeft = "PilotLeft" :: "PilotLeft",
	Riders = "Riders" :: "Riders",
	Lock = "Lock" :: "Lock",
	Unlock = "Unlock" :: "Unlock",
	SendAway = "SendAway" :: "SendAway",
	OwnerLeft = "OwnerLeft" :: "OwnerLeft",
	ReserveEnd = "ReserveEnd" :: "ReserveEnd",
	SetDownDone = "SetDownDone" :: "SetDownDone",
	Flew = "Flew" :: "Flew",
	Touchdown = "Touchdown" :: "Touchdown",
})

local Target = table.freeze({
	Fleet = "Fleet" :: "Fleet",
	Player = "Player" :: "Player",
	Traffic = "Traffic" :: "Traffic",
})

local ArriveAt = table.freeze({
	Beside = "Beside" :: "Beside",
	Outside = "Outside" :: "Outside",
})

local Goal = table.freeze({
	FirstFlight = "FirstFlight" :: "FirstFlight",
	RooftopLanding = "RooftopLanding" :: "RooftopLanding",
	CarriedFive = "CarriedFive" :: "CarriedFive",
})

local Out = table.freeze({
	Spawn = "Spawn" :: "Spawn",
	Adopt = "Adopt" :: "Adopt",
	Replace = "Replace" :: "Replace",
	SeatPilot = "SeatPilot" :: "SeatPilot",
	StartReserve = "StartReserve" :: "StartReserve",
	CancelReserve = "CancelReserve" :: "CancelReserve",
	StartCooldown = "StartCooldown" :: "StartCooldown",
	SetLock = "SetLock" :: "SetLock",
	SetDown = "SetDown" :: "SetDown",
	FlyOff = "FlyOff" :: "FlyOff",
	Sink = "Sink" :: "Sink",
	FirstFlight = Goal.FirstFlight,
	RooftopLanding = Goal.RooftopLanding,
	CarriedFive = Goal.CarriedFive,
})

-- why fire turned an event down
local Refusal = table.freeze({
	NoRow = "the event has no row in the car's state",
	NoAccess = "only VIP and staff fly",
	Cooldown = "the summon cooldown is running",
	NoTarget = "Take needs a target",
	Traffic = "the city's traffic is never taken",
	NotDocked = "a fleet car is taken only while docked at its pad",
	Booked = "an NPC party has booked the fleet car",
	Occupied = "a fleet car is taken only with nobody aboard",
	NotYours = "the car is another player's",
	NoCar = "no such player car",
	NoTimer = "the car's reserve is not running",
})

local SkyCarPilots = {}
SkyCarPilots.State = State
SkyCarPilots.Event = Event
SkyCarPilots.Target = Target
SkyCarPilots.Arrive = ArriveAt
SkyCarPilots.Goal = Goal
SkyCarPilots.Out = Out
SkyCarPilots.Refusal = Refusal

-- a car's row: it returns a Refusal before it changes anything, or changes the registry and appends its effects
type Step = (reg: Registry, car: Car, ctx: Ctx, now: number, out: { Effect }) -> string?

function SkyCarPilots.new(cfg: Config): Registry
	return { cfg = cfg, cars = {}, owned = {}, summoned = {}, nextId = 1 }
end

local function accessOf(ctx: Ctx): Access
	local access = ctx.access
	return if access ~= nil then access else { vip = false, staff = false }
end

local function ridersOf(ctx: Ctx): number
	local riders = ctx.riders
	return if riders ~= nil then riders else 0
end

local function stopReserve(car: Car, out: { Effect })
	if car.reserveAt ~= nil then
		car.reserveAt = nil
		table.insert(out, { kind = Out.CancelReserve, car = car.id })
	end
end

-- a Waiting car's reserve runs exactly while nobody is aboard
local function settleReserve(reg: Registry, car: Car, riders: number, now: number, out: { Effect })
	if riders > 0 then
		stopReserve(car, out)
	elseif car.reserveAt == nil then
		local endsAt = now + reg.cfg.Pilot.ReserveTime
		car.reserveAt = endsAt
		table.insert(out, { kind = Out.StartReserve, car = car.id, endsAt = endsAt })
	end
end

-- the one way a car goes: no longer its owner's, everyone aboard set down, then SetDownDone flies it off
local function sendOff(reg: Registry, car: Car, out: { Effect })
	stopReserve(car, out)
	car.state = State.Leaving
	if reg.owned[car.owner] == car.id then
		reg.owned[car.owner] = nil
	end
	table.insert(out, { kind = Out.SetDown, car = car.id })
end

local function sendOffOwned(reg: Registry, player: number, out: { Effect })
	local id = reg.owned[player]
	if id ~= nil then
		sendOff(reg, reg.cars[id], out)
	end
end

-- a new car of the player's, in state, replacing their last
local function newCar(reg: Registry, player: number, plate: Plate, state: CarState, out: { Effect }): Car
	sendOffOwned(reg, player, out)
	local car: Car = { id = reg.nextId, owner = player, plate = plate, state = state, locked = false, reserveAt = nil }
	reg.nextId += 1
	reg.cars[car.id] = car
	reg.owned[player] = car.id
	return car
end

local function playerCar(reg: Registry, id: number?): Car?
	return if id ~= nil then reg.cars[id] else nil
end

local function guardTake(reg: Registry, ctx: Ctx): string?
	if not SkyCarPilotRules.mayFly(accessOf(ctx)) then
		return Refusal.NoAccess
	end
	local target = ctx.target
	if target == nil then
		return Refusal.NoTarget
	elseif target.kind == Target.Traffic then
		return Refusal.Traffic
	elseif target.kind == Target.Fleet then
		if not target.fleet.docked then
			return Refusal.NotDocked
		elseif target.fleet.booked then
			return Refusal.Booked
		end
		return if target.fleet.riders > 0 then Refusal.Occupied else nil
	end
	local car = playerCar(reg, target.car)
	if car == nil or car.state == State.Leaving then
		return Refusal.NoCar
	end
	return if car.owner ~= ctx.player then Refusal.NotYours else nil
end

local function summon(reg: Registry, ctx: Ctx, now: number, out: { Effect }): string?
	local plate: Plate? = SkyCarPilotRules.plate(accessOf(ctx))
	if plate == nil then
		return Refusal.NoAccess
	end
	if SkyCarPilots.cooldownLeft(reg, ctx.player, now) > 0 then
		return Refusal.Cooldown
	end
	local car = newCar(reg, ctx.player, plate, State.Waiting, out)
	local at: Arrive = if ctx.indoors == true then ArriveAt.Outside else ArriveAt.Beside
	table.insert(out, { kind = Out.Spawn, car = car.id, owner = ctx.player, plate = plate, at = at })
	reg.summoned[ctx.player] = now
	local endsAt = now + reg.cfg.Pilot.SummonCooldown
	table.insert(out, { kind = Out.StartCooldown, player = ctx.player, endsAt = endsAt })
	settleReserve(reg, car, 0, now, out)
	return nil
end

local function takeFleet(reg: Registry, ctx: Ctx, fleet: Fleet, out: { Effect })
	local plate: Plate = SkyCarPilotRules.plate(accessOf(ctx)) :: Plate
	local car = newCar(reg, ctx.player, plate, State.Piloted, out)
	table.insert(out, { kind = Out.Adopt, car = car.id, fleet = fleet.id, owner = ctx.player, plate = plate })
	table.insert(out, { kind = Out.Replace, bay = fleet.bay, pad = fleet.pad })
	table.insert(out, { kind = Out.SeatPilot, car = car.id, player = ctx.player })
end

-- the rows of a car's own events
local function takeOwn(_reg: Registry, car: Car, ctx: Ctx, _now: number, out: { Effect }): string?
	stopReserve(car, out)
	car.state = State.Piloted
	table.insert(out, { kind = Out.SeatPilot, car = car.id, player = ctx.player })
	return nil
end

local function pilotLeft(reg: Registry, car: Car, ctx: Ctx, now: number, out: { Effect }): string?
	car.state = State.Waiting
	settleReserve(reg, car, ridersOf(ctx), now, out)
	if ctx.high == true then
		-- item 59: the pilot dropped out up high, so the car sinks to a safe drop and holds reserved
		table.insert(out, { kind = Out.Sink, car = car.id })
	end
	return nil
end

local function ridersWaiting(reg: Registry, car: Car, ctx: Ctx, now: number, out: { Effect }): string?
	settleReserve(reg, car, ridersOf(ctx), now, out)
	return nil
end

-- seats changing while the pilot flies, or while the car sets down, change nothing here
local function ridersIgnored(_reg: Registry, _car: Car, _ctx: Ctx, _now: number, _out: { Effect }): string?
	return nil
end

local function setLock(locked: boolean): Step
	return function(_reg: Registry, car: Car, ctx: Ctx, _now: number, out: { Effect }): string?
		if car.owner ~= ctx.player then
			return Refusal.NotYours
		end
		car.locked = locked
		table.insert(out, { kind = Out.SetLock, car = car.id, locked = locked })
		return nil
	end
end

local function sendAway(reg: Registry, car: Car, ctx: Ctx, _now: number, out: { Effect }): string?
	local kind = SkyCarPilotRules.sendAway(ctx.player, car.owner, accessOf(ctx).staff)
	if kind == nil then
		return Refusal.NotYours
	end
	sendOff(reg, car, out)
	return nil
end

local function reserveEnd(reg: Registry, car: Car, _ctx: Ctx, now: number, out: { Effect }): string?
	local at = car.reserveAt
	if at == nil or now < at then
		return Refusal.NoTimer
	end
	car.reserveAt = nil -- the reserve ran out: nothing to cancel
	sendOff(reg, car, out)
	return nil
end

local function setDownDone(reg: Registry, car: Car, _ctx: Ctx, _now: number, out: { Effect }): string?
	reg.cars[car.id] = nil
	table.insert(out, { kind = Out.FlyOff, car = car.id })
	return nil
end

local function flew(reg: Registry, car: Car, ctx: Ctx, _now: number, out: { Effect }): string?
	table.insert(out, { kind = Out.FirstFlight, pilot = car.owner })
	if ridersOf(ctx) >= reg.cfg.Seats - 1 then
		table.insert(out, { kind = Out.CarriedFive, pilot = car.owner })
	end
	return nil
end

local function touchdown(_reg: Registry, car: Car, ctx: Ctx, _now: number, out: { Effect }): string?
	if ctx.roof == true then
		table.insert(out, { kind = Out.RooftopLanding, pilot = car.owner })
	end
	return nil
end

-- the transition table: a car state's rows by event; a pair that is not here has no row
local TABLE: { [string]: { [string]: Step } } = {
	[State.Piloted] = {
		[Event.PilotLeft] = pilotLeft,
		[Event.Riders] = ridersIgnored,
		[Event.Lock] = setLock(true),
		[Event.Unlock] = setLock(false),
		[Event.SendAway] = sendAway,
		[Event.Flew] = flew,
		[Event.Touchdown] = touchdown,
	},
	[State.Waiting] = {
		[Event.Take] = takeOwn,
		[Event.Riders] = ridersWaiting,
		[Event.SendAway] = sendAway,
		[Event.ReserveEnd] = reserveEnd,
	},
	[State.Leaving] = {
		[Event.Riders] = ridersIgnored,
		[Event.SetDownDone] = setDownDone,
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

function SkyCarPilots.handles(state: string, event: string): boolean
	return stepFor(state, event) ~= nil
end

-- a car's event: its row in the car's state
local function fireCar(reg: Registry, id: number?, event: PilotEvent, ctx: Ctx, now: number, out: { Effect }): string?
	local car = playerCar(reg, id)
	if car == nil then
		return Refusal.NoCar
	end
	local step = stepFor(car.state, event)
	if step == nil then
		return Refusal.NoRow
	end
	return step(reg, car, ctx, now, out)
end

local function take(reg: Registry, ctx: Ctx, now: number, out: { Effect }): string?
	local refusal = guardTake(reg, ctx)
	if refusal ~= nil then
		return refusal
	end
	local target = ctx.target :: Target
	if target.kind == Target.Fleet then
		takeFleet(reg, ctx, target.fleet, out)
		return nil
	elseif target.kind == Target.Player then
		return fireCar(reg, target.car, Event.Take, ctx, now, out)
	end
	return Refusal.Traffic
end

local function ownerLeft(reg: Registry, ctx: Ctx, out: { Effect })
	sendOffOwned(reg, ctx.player, out)
	reg.summoned[ctx.player] = nil
end

function SkyCarPilots.fire(reg: Registry, event: PilotEvent, ctx: Ctx, now: number): ({ Effect }, string?)
	local out: { Effect } = {}
	local refusal: string?
	if event == Event.Summon then
		refusal = summon(reg, ctx, now, out)
	elseif event == Event.Take then
		refusal = take(reg, ctx, now, out)
	elseif event == Event.OwnerLeft then
		ownerLeft(reg, ctx, out)
	else
		refusal = fireCar(reg, ctx.car, event, ctx, now, out)
	end
	if refusal ~= nil then
		return {}, refusal
	end
	return out, nil
end

function SkyCarPilots.canTake(reg: Registry, ctx: Ctx): string?
	local refusal = guardTake(reg, ctx)
	if refusal ~= nil then
		return refusal
	end
	local target = ctx.target :: Target
	if target.kind == Target.Player then
		local car = playerCar(reg, target.car)
		return if car ~= nil and stepFor(car.state, Event.Take) ~= nil then nil else Refusal.NoRow
	end
	return nil
end

function SkyCarPilots.due(reg: Registry, now: number): { number }
	local ids: { number } = {}
	for id, car in reg.cars do
		local at = car.reserveAt
		if at ~= nil and now >= at then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

function SkyCarPilots.carOf(reg: Registry, player: number): number?
	return reg.owned[player]
end

function SkyCarPilots.car(reg: Registry, id: number): Car?
	return reg.cars[id]
end

function SkyCarPilots.cooldownLeft(reg: Registry, player: number, now: number): number
	return SkyCarPilotRules.cooldownLeft(reg.summoned[player], now, reg.cfg)
end

function SkyCarPilots.rows(reg: Registry, aboard: { [number]: number }, names: { [number]: string }): { Row }
	local rows: { Row } = {}
	for id, car in reg.cars do
		if car.state ~= State.Leaving then
			local riders = aboard[id]
			local name = names[car.owner]
			table.insert(rows, {
				car = id,
				plate = SkyCarPilotRules.plateWord(car.plate, reg.cfg),
				pilot = if name ~= nil then name else "",
				riders = if riders ~= nil then riders else 0,
			})
		end
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		return a.car < b.car
	end)
	return rows
end

return table.freeze(SkyCarPilots)
