--!strict
-- The sky car's rider flow (brief 68 answers 1, 3, 11, 13, 23 and item 45; docs/detail-notes/68/runtime.md "The rider"):
-- the RIDE prompt, one rider's state machine, the HUD's view model and the server's check of a remote verb, as one
-- state machine (docs/ops/rules.md "Code quality", "States and screen space are explicit"). Pure Luau with no Roblox API
-- and no module state: the glue feeds events and applies the outputs; the words come in from Kit.SkyCar.Words.
-- A bay is named by its key (a pad's Bay); a Dest is a bay's key and its upper-case name (a pad's BayName).
-- The seat lock: a car Holding or Flying holds its riders (answer 11); every other state leaves them free. A Returning
-- car carries nobody: SkyCarMachine sets out the riders still seated (SetOut) before it flies home, and its LockSeats
-- there only keeps newcomers out, so a rider aboard one is free to leave, whichever of the state change and the
-- set-out's LeftSeat comes first.
--
--   SkyCarRide.prompt(car, dests, words) -> Prompt
--       car: { state, dest (the countdown's bay key), free (free seats), atArrival (on an Arrival pad), homeBay (its
--       home bay's key) }; dests: the bays the prompt may name, which at an Arrival pad include the home bay.
--       Visible while the car is Docked, Boarding or Landed with a free seat and a destination. It names, first match:
--       while Boarding the countdown's bay (a newcomer joins that flight); at an Arrival pad the home bay; with one
--       destination that one (Words.RideTo). With several it reads Words.Ride and pick is true: the press seats the
--       rider, whose panel is then the pick view (item 45; the boards' R1: the pick view shows only to a seated rider).
--       dest is the bay key a press rides to (nil when pick). A bay missing from dests hides the prompt, so a raw key
--       never reaches the screen.
--   SkyCarRide.new() -> Rider                     Outside, with no seat
--   SkyCarRide.fire(rider, event, ctx, now) -> { Output }
--       steps the rider (in place) by the transition table and returns what the glue does, in order. ctx: the car's
--       state and its destination's bay key. now: the caller's clock, kept as the time
--       the rider's state began (rider.since).
--   SkyCarRide.view(rider, car, now, words) -> View?
--       the HUD's view model (the boards docs/ui-spec/sky-car-hud/, rule R1: a view only for a seated rider). car:
--       { state, countdownEnds (the clock the countdown ends at), arrivesAt (the clock the flight touches down at:
--       its Start plus its plan's duration), destName (the destination's upper-case name), atName (the bay's it
--       stands at), dests (the bays a ride from here may name, with their names), owned (a player's car, brief 69: no
--       view, its pilot and passengers have the flying screens) }. Each view's title is a bay's name:
--         Countdown  Seated in a counting Boarding car: the destination; seconds left, the ceiling, never below 1 (text
--                    Words.Leaving); RIDE NOW (answer 23)
--         Waiting    Locked while Holding: the destination; text Words.Waiting; SKIP
--         Flying     Locked while Flying, to touchdown: the destination; seconds to arrivesAt (the ceiling, never below
--                    0; nil without arrivesAt); SKIP (answer 1: each rider can press SKIP to arrive at once, which
--                    admit allows while the seats are locked)
--         Landed     every seated rider in a resting car (Docked or Landed), however they sat (the prompt or a touch;
--                    item 83), but one the pick view is for: the bay it stands at; with one destination RIDE TO it
--                    (Words.RideTo, upper case, as the prompt; dest its key), with several Words.Ride (dest nil: the
--                    press opens the pick view of dests); flown true while the rider's state is Landed (a car that
--                    carried them, or one standing Landed on an Arrival pad, as seatedIn has it)
--         Pick       Seated in a resting car it hasn't carried them in, with several destinations (the RIDE prompt's
--                    pick, or a touch, seated them): dests
--       Otherwise nil, and nil in a resting car with no destination.
--   SkyCarRide.clock(view) -> number?   a view's clock in whole seconds: the Countdown's or the Flying view's seconds,
--       nil for every other view (and a flight with no known touchdown)
--   SkyCarRide.skipCurrent checks the original trip, living rider and seat after streaming
--   SkyCarRide.admit(verb, who, dests, arg) -> (boolean, string?)
--       the server's check of a remote verb (SkyCarNames.Verb). who: { seatedIn (the car whose seat holds them), near
--       (the car whose prompt they are within reach of), car (the car the verb is for), state (its state) }; dests: the
--       car's destinations' bay keys; arg: Pick's bay key. Refused, with a Reason that never echoes the client's
--       value: an unknown verb; Go or Skip from someone not seated in that car; Skip while the seats are free; Pick from
--       someone not near that car, or naming a bay that is not a destination. The rate limit is the glue's
--       (DalbitShared.Limiter with Kit.SkyCar.Limits).
-- States: Outside (not in this car), Seated (in a seat while the seats are free), Locked (in a seat while they are
-- locked), Landed (in a seat of a resting car the rider flew in on: Landed on an Arrival pad, or Docked after a ride
-- home).
-- Events: Prompt (the RIDE press, with the prompt's dest), Picked (a bay chosen on the pick view), Sat (the rider's
-- character sat in one of the car's seats), LeftSeat (the character is out of the seat, however it got up), CarState
-- (the car's state changed), Go (RIDE NOW), Skip (request streaming), Skipped (ready to move).
-- Outputs: SeatMe (dest: seat the rider and ride there), Seat (seat the rider with no ride: the pick view follows from
-- the seat), SendGo, LockJump and UnlockJump (the jump
-- is locked exactly while Locked), Reseat (a Locked rider found out of the seat), SkipTo (bay: the rider arrives at
-- once), ShowHud (the view may have changed: draw it again from view).
-- The general rules:
--   - a seated rider's state follows the car's: Locked while the seats are locked, Landed on Landed and on Docked
--     after a flight (from Locked or Landed), Seated otherwise;
--   - a RIDE press or a pick that names a bay is SeatMe; a RIDE press that names none seats the rider (Seat), whose
--     panel is the pick view; a seated rider's RIDE press while the countdown runs is RIDE NOW (answer 23);
--   - leaving the seat goes Outside, except while Locked, where the rider is seated again (answer 11);
--   - SKIP keeps the rider Locked until Skipped. A seat change or unlocking invalidates the pending output;
--   - ShowHud follows every change of the rider's state and every car state change while the rider is aboard.
-- Names: State, Event, Output, Kind (the view's kinds), Reason. Types: RiderState, EventKind, OutputKind, ViewKind,
-- Dest, PromptCar, Prompt, Rider, Event, Ctx, Output, ViewCar, View, Who.
-- Test: tests/skycar_ride.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarRide. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRide.luau.
local SkyCarNames = require("./SkyCarNames")
local SkyCarTypes = require("./SkyCarTypes")

type CarState = SkyCarTypes.CarState
type Verb = SkyCarTypes.Verb
type Words = SkyCarTypes.Words

export type RiderState = "Outside" | "Seated" | "Locked" | "Landed"
export type EventKind = "Prompt" | "Picked" | "Sat" | "LeftSeat" | "CarState" | "Go" | "Skip" | "Skipped"
export type OutputKind = "SeatMe" | "Seat" | "SendGo" | "LockJump" | "UnlockJump" | "Reseat" | "SkipTo" | "ShowHud"
export type ViewKind = "Countdown" | "Waiting" | "Flying" | "Landed" | "Pick"

export type Dest = { key: string, name: string }
export type PromptCar = { state: CarState, dest: string?, free: number, atArrival: boolean, homeBay: string }
export type Prompt = { visible: boolean, text: string, pick: boolean, dest: string? }
export type Rider = { state: RiderState, seat: string?, since: number, pending: Output? }
-- an event: its kind, and the bay (Prompt, Picked), the seat (Sat) or the car's state (CarState)
export type Event = { kind: EventKind, dest: string?, seat: string?, state: CarState? }
export type Ctx = { car: CarState, dest: string? }
-- an output: its kind, and the bay (SeatMe, SkipTo)
export type Output = { kind: OutputKind, dest: string? }
export type ViewCar = {
	state: CarState,
	countdownEnds: number?,
	arrivesAt: number?,
	destName: string,
	atName: string,
	dests: { Dest },
	owned: boolean, -- a player's car (its Owner attribute): the fleet's RIDE TO panels are not for it
}
export type View =
	{ kind: "Countdown", title: string, seconds: number, canGo: true, text: string }
	| { kind: "Waiting", title: string, canSkip: true, text: string }
	| { kind: "Flying", title: string, seconds: number?, canSkip: true, text: string }
	| { kind: "Landed", title: string, canRide: true, text: string, dest: string?, dests: { Dest }, flown: boolean }
	| { kind: "Pick", title: string, dests: { Dest } }
export type Who = { seatedIn: string?, near: string?, car: string, state: CarState }

local CAR = SkyCarNames.State
local VERB = SkyCarNames.Verb

local State = table.freeze({
	Outside = "Outside" :: RiderState,
	Seated = "Seated" :: RiderState,
	Locked = "Locked" :: RiderState,
	Landed = "Landed" :: RiderState,
})
local Event = table.freeze({
	Prompt = "Prompt" :: EventKind,
	Picked = "Picked" :: EventKind,
	Sat = "Sat" :: EventKind,
	LeftSeat = "LeftSeat" :: EventKind,
	CarState = "CarState" :: EventKind,
	Go = "Go" :: EventKind,
	Skip = "Skip" :: EventKind,
	Skipped = "Skipped" :: EventKind,
})
local Output = table.freeze({
	SeatMe = "SeatMe" :: OutputKind,
	Seat = "Seat" :: OutputKind,
	SendGo = "SendGo" :: OutputKind,
	LockJump = "LockJump" :: OutputKind,
	UnlockJump = "UnlockJump" :: OutputKind,
	Reseat = "Reseat" :: OutputKind,
	SkipTo = "SkipTo" :: OutputKind,
	ShowHud = "ShowHud" :: OutputKind,
})
local Kind = table.freeze({
	Countdown = "Countdown" :: "Countdown",
	Waiting = "Waiting" :: "Waiting",
	Flying = "Flying" :: "Flying",
	Landed = "Landed" :: "Landed",
	Pick = "Pick" :: "Pick",
})
-- admit's refusals: fixed text, never the client's value
local Reason = table.freeze({
	UnknownVerb = "unknown verb",
	NotSeated = "not seated in this car",
	SeatsFree = "the car's seats are not locked",
	NotNear = "not within reach of this car",
	NotDest = "not one of this car's destinations",
})

-- the car states whose seats are locked (answer 11)
local LOCKS: { [CarState]: boolean } = { [CAR.Holding] = true, [CAR.Flying] = true }
-- the car states that show the RIDE prompt
local OPEN: { [CarState]: boolean } = { [CAR.Docked] = true, [CAR.Boarding] = true, [CAR.Landed] = true }
-- the remote's verbs by their own name
local VERBS: { [string]: Verb } = { [VERB.Pick] = VERB.Pick, [VERB.Go] = VERB.Go, [VERB.Skip] = VERB.Skip }

local function locks(car: CarState): boolean
	return LOCKS[car] == true
end

-- a seated rider's state in a car of this state, from the rider's state: a car that rests after carrying the rider
-- (Docked from Locked or Landed: a ride home) is Landed, as an Arrival pad's is
local function seatedIn(car: CarState, from: RiderState): RiderState
	if locks(car) then
		return State.Locked
	elseif car == CAR.Landed then
		return State.Landed
	elseif car == CAR.Docked and (from == State.Locked or from == State.Landed) then
		return State.Landed
	end
	return State.Seated
end

local function nameOf(dests: { Dest }, key: string?): string?
	if key == nil then
		return nil
	end
	for _, dest in dests do
		if dest.key == key then
			return dest.name
		end
	end
	return nil
end

-- ---------------------------------------------------------------- the prompt

-- RIDE TO a bay's name, upper case (Kit.Display's text): the prompt's and the Landed view's words
local function rideTo(words: Words, name: string): string
	return string.upper(string.format(words.RideTo, name))
end

local HIDDEN: Prompt = table.freeze({ visible = false, text = "", pick = false, dest = nil })

local function prompt(car: PromptCar, dests: { Dest }, words: Words): Prompt
	if not OPEN[car.state] or car.free <= 0 or #dests == 0 then
		return HIDDEN
	end
	local key: string?
	if car.state == CAR.Boarding then
		key = car.dest
	elseif car.atArrival then
		key = car.homeBay
	elseif #dests == 1 then
		key = dests[1].key
	else
		return { visible = true, text = words.Ride, pick = true, dest = nil }
	end
	local name = nameOf(dests, key)
	if name == nil then
		return HIDDEN
	end
	return { visible = true, text = rideTo(words, name), pick = false, dest = key }
end

-- ---------------------------------------------------------------- the rider

type Step = (rider: Rider, event: Event, ctx: Ctx) -> (RiderState, { Output })

local function stay(rider: Rider): (RiderState, { Output })
	return rider.state, {}
end

-- a RIDE press or a pick: a named bay seats the rider and rides there; a press naming none seats the rider alone, whose
-- panel is then the pick view
local function ask(rider: Rider, event: Event, _ctx: Ctx): (RiderState, { Output })
	if event.dest ~= nil then
		return rider.state, { { kind = Output.SeatMe, dest = event.dest } }
	elseif event.kind == Event.Prompt then
		return rider.state, { { kind = Output.Seat } }
	end
	return rider.state, {}
end

local function rideNow(rider: Rider): (RiderState, { Output })
	return rider.state, { { kind = Output.SendGo } }
end

-- a seated rider's RIDE press: RIDE NOW while the countdown runs (answer 23), otherwise a press like any other
local function press(rider: Rider, event: Event, ctx: Ctx): (RiderState, { Output })
	if ctx.car == CAR.Boarding then
		return rideNow(rider)
	end
	return ask(rider, event, ctx)
end

local function sit(rider: Rider, event: Event, ctx: Ctx): (RiderState, { Output })
	rider.seat = event.seat
	return seatedIn(ctx.car, rider.state), {}
end

local function stand(rider: Rider): (RiderState, { Output })
	rider.seat = nil
	return State.Outside, {}
end

local function reseat(rider: Rider): (RiderState, { Output })
	return rider.state, { { kind = Output.Reseat } }
end

local function follow(rider: Rider, event: Event): (RiderState, { Output })
	if event.state == nil then
		return rider.state, {}
	end
	return seatedIn(event.state, rider.state), {}
end

local function skip(rider: Rider, _event: Event, ctx: Ctx): (RiderState, { Output })
	if ctx.dest == nil or rider.pending ~= nil then
		return stay(rider)
	end
	local request: Output = { kind = Output.SkipTo, dest = ctx.dest }
	rider.pending = request
	return rider.state, { request }
end

local function skipped(rider: Rider): (RiderState, { Output })
	if rider.pending == nil then
		return stay(rider)
	end
	return stand(rider)
end

-- the transition table: every rider state against every event, no-ops included
local FLOW: { [RiderState]: { [EventKind]: Step } } = {
	[State.Outside] = {
		[Event.Prompt] = ask,
		[Event.Picked] = ask,
		[Event.Sat] = sit,
		[Event.LeftSeat] = stay,
		[Event.CarState] = stay,
		[Event.Go] = stay,
		[Event.Skip] = stay,
		[Event.Skipped] = stay,
	},
	[State.Seated] = {
		[Event.Prompt] = press,
		[Event.Picked] = ask,
		[Event.Sat] = sit,
		[Event.LeftSeat] = stand,
		[Event.CarState] = follow,
		[Event.Go] = rideNow,
		[Event.Skip] = stay,
		[Event.Skipped] = stay,
	},
	[State.Locked] = {
		[Event.Prompt] = stay,
		[Event.Picked] = stay,
		[Event.Sat] = sit,
		[Event.LeftSeat] = reseat,
		[Event.CarState] = follow,
		[Event.Go] = stay,
		[Event.Skip] = skip,
		[Event.Skipped] = skipped,
	},
	[State.Landed] = {
		[Event.Prompt] = ask,
		[Event.Picked] = ask,
		[Event.Sat] = sit,
		[Event.LeftSeat] = stand,
		[Event.CarState] = follow,
		[Event.Go] = stay,
		[Event.Skip] = stay,
		[Event.Skipped] = stay,
	},
}

local function new(): Rider
	return { state = State.Outside, seat = nil, since = 0 }
end

local function fire(rider: Rider, event: Event, ctx: Ctx, now: number): { Output }
	local from: RiderState = rider.state
	local to: RiderState, outputs: { Output } = FLOW[from][event.kind](rider, event, ctx)
	local wasLocked, isLocked = from == State.Locked, to == State.Locked
	if not isLocked or event.kind == Event.Sat or event.kind == Event.LeftSeat then
		rider.pending = nil
	end
	if isLocked and not wasLocked then
		table.insert(outputs, { kind = Output.LockJump })
	elseif wasLocked and not isLocked then
		table.insert(outputs, { kind = Output.UnlockJump })
	end
	local aboard = from ~= State.Outside or to ~= State.Outside
	if to ~= from or (aboard and event.kind == Event.CarState) then
		table.insert(outputs, { kind = Output.ShowHud })
	end
	if to ~= from then
		rider.state = to
		rider.since = now
	end
	return outputs
end

-- ---------------------------------------------------------------- the HUD's view

-- a seated rider's view in a resting car: the pick view for one it hasn't carried, with several destinations (R1: only
-- seated); otherwise RIDE TO its one destination, or RIDE that opens the pick view
local function restView(rider: Rider, car: ViewCar, words: Words): View?
	local dests = car.dests
	local seated = rider.state == State.Seated or rider.state == State.Landed
	if not seated or #dests == 0 then
		return nil
	end
	local flown = rider.state == State.Landed
	if #dests > 1 and not flown then
		return { kind = Kind.Pick, title = car.atName, dests = dests }
	end
	local only = if #dests == 1 then dests[1] else nil
	return {
		kind = Kind.Landed,
		title = car.atName,
		canRide = true,
		text = if only ~= nil then rideTo(words, only.name) else words.Ride,
		dest = if only ~= nil then only.key else nil,
		dests = dests,
		flown = flown,
	}
end

local function view(rider: Rider, car: ViewCar, now: number, words: Words): View?
	if car.owned then
		return nil
	end
	if rider.state == State.Seated and car.state == CAR.Boarding and car.countdownEnds ~= nil then
		local seconds = math.max(1, math.ceil(car.countdownEnds - now))
		local text = string.format(words.Leaving, seconds)
		return { kind = Kind.Countdown, title = car.destName, seconds = seconds, canGo = true, text = text }
	elseif rider.state == State.Locked and car.state == CAR.Holding then
		return { kind = Kind.Waiting, title = car.destName, canSkip = true, text = words.Waiting }
	elseif rider.state == State.Locked and car.state == CAR.Flying then
		local at = car.arrivesAt
		local seconds = if at ~= nil then math.max(0, math.ceil(at - now)) else nil
		return { kind = Kind.Flying, title = car.destName, seconds = seconds, canSkip = true, text = car.destName }
	elseif car.state == CAR.Landed or car.state == CAR.Docked then
		return restView(rider, car, words)
	end
	return nil
end

local function clock(v: View): number?
	if v.kind == Kind.Countdown then
		return v.seconds
	elseif v.kind == Kind.Flying then
		return v.seconds
	end
	return nil
end

-- ---------------------------------------------------------------- the remote's check

local function admit(verb: string, who: Who, dests: { string }, arg: any): (boolean, string?)
	local known = VERBS[verb]
	if known == nil then
		return false, Reason.UnknownVerb
	elseif known == VERB.Pick then
		if who.near ~= who.car then
			return false, Reason.NotNear
		elseif type(arg) ~= "string" or table.find(dests, arg) == nil then
			return false, Reason.NotDest
		end
		return true, nil
	elseif who.seatedIn ~= who.car then
		return false, Reason.NotSeated
	elseif known == VERB.Skip and not locks(who.state) then
		return false, Reason.SeatsFree
	end
	return true, nil
end

local function skipCurrent(
	request: Output,
	rider: Rider?,
	original: unknown,
	current: unknown,
	seat: unknown,
	nowSeated: unknown
): boolean
	return rider ~= nil
		and rider.pending == request
		and original ~= nil
		and original == current
		and seat ~= nil
		and seat == nowSeated
end

return table.freeze({
	skipCurrent = skipCurrent,
	State = State,
	Event = Event,
	Output = Output,
	Kind = Kind,
	Reason = Reason,
	prompt = prompt,
	new = new,
	fire = fire,
	view = view,
	clock = clock,
	admit = admit,
})
