--!strict
-- The lifts' dispatch (phase 5o). Pure Luau: no Roblox API, no waiting, no Instances. One dispatcher runs one bank of
-- cars (the three doors a lobby's call panel serves). The runtime (ServerScriptService.DalbitLifts) turns the panel,
-- the HUD and 6a's tickets into the inputs below and acts on the events step returns: it animates the doors, moves the
-- car and its riders at RideEnd (a teleporting bank's ride is stationary; a moving bank's car travels on the clients
-- over the ride's duration) and lights the displays.
-- Time is passed in (now, seconds, never going backwards), so the offline tests drive it with a simulated clock.
--
-- A car is in one state:
--   Idle     doors closed, at a floor, nothing to do (or held, if reserved)
--   Opening  the doors slide open                          cfg.doorTime, less when reopening a partly closed door
--   Open     the doors stand open (the dwell)              cfg.dwell, restarted by a hold; a reserved car stays open
--   Closing  the doors slide shut                          cfg.doorTime
--   Riding   doors closed, going from one stop to the next cfg.ride(from, to)
--   Landing  doors closed at the ride's end, waiting for its arrival to be ready (loading)
--                                                          cfg.arrivalLoadMax at most
-- Idle -> Riding -> (Landing ->) Opening -> Open -> Closing -> Idle (or -> Riding again at once). A closing door
-- reopens on doorOpen, on a hall call at its floor and on blocked.
--
-- Loading. The runtime says a car is loading (loading true) while a ride's arrival is not ready for its doors to open
-- (the destination still streaming for a player aboard, its carried NPC riders and trays still settling). A ride that
-- ends at a stop while its car is loading lands with its doors shut until loading turns false or cfg.arrivalLoadMax
-- passes, then opens as any arrival.
--
-- Stops. A car's stops are its car calls (the HUD's floor buttons) and the hall calls locked to it (below), each at a
-- floor. Collective control by direction routes the car: going one way, it rides to the nearest floor ahead with a
-- car call or a hall call that way; with none, to the farthest floor ahead with a hall call the other way (it turns
-- there, so the calls against its way are met on the way back); with nothing ahead, it reverses and does the same the
-- other way. A car with no direction takes the way of its nearer stop (by ride time, the upper on a tie); with no
-- stops it is idle. A ride goes from stop to stop, so a ride from the first floor to the last with a stop between
-- rides to the stop, dwells, and rides on. A stop between a ride's ends, added during the ride, is behind the ride's
-- destination: it is served after the car reverses.
--
-- Serving is by floor, not by way: whenever a car's doors begin to open at a floor (a ride's end, an idle car at its
-- own stop), it serves every stop of its own there, its car call and its hall calls of either way (one HallServed
-- each). A car that answers a hall call with nothing further in its own direction takes the call's way. Only a car
-- clears its own stops, so a ride's destination is always still a stop when the ride ends.
--
-- Hall calls. A call panel's button per way (dir 1 up, -1 down; a floor offers no up on the top floor and no down on
-- the bottom). A call lights its lamp (lit, lamp) till it is served. Its display (shown) names its car from the lock
-- until that car's doors begin to close at the floor after serving it, so a call served at once still names the car
-- that took it while that car stands open there. A car of the bank already open at the floor (or
-- opening or closing; not reserved, not kept) takes a new call at once, the first such by index: assigned and served
-- in the same input, its dwell restarted or its closing doors reopened. Otherwise the call is locked to the cheapest
-- car that is neither reserved nor kept: the estimated seconds until the car starts opening its doors at that floor,
-- simulated through its stops by the same routing (each stop it serves first costs doorTime + dwell + doorTime, plus
-- the ride to the next; a call behind it, or against its way, costs the trip round). An idle car costs its ride time,
-- 0 if it is already there. Ties go to the lower car index. A locked call is never reassigned: another car opening at
-- the floor does not serve it, and only its car does, as its doors begin to open there. A second call the same way
-- while the lamp is lit joins it (nothing changes). With every car reserved or kept the call waits unassigned (lamp
-- "") and is locked to a car as soon as one is free, unless a player made it (Players win, below).
--
-- Players win. A player's hall call (hall's player true; NPC parties' calls are not) that finds no car free takes a
-- reserved car at once: the cheapest by the same estimate of those reserved, not firm, not occupied, not kept and with
-- their doors shut (summoned, or riding to their party's floor). Its reservation ends there (an Unreserved event, so
-- the runtime finds that party another car) and the call is locked to it; a car call it had (the party's ride up)
-- stays a stop. A call a player has pressed keeps this right while it waits unassigned, so it takes the first such
-- car that appears.
--
-- Reserving. summon (6a's arrive) takes an idle, empty car with nothing to serve, moves it to a floor with its doors
-- closed, and reserves it until release: a reserved car takes no hall calls, leaves only for its own car calls (6a's
-- arrive from another floor: summoned there, it rides to the party's floor with its doors shut), lands at its car
-- call shut (the call served, the car idle there as if summoned there: it opens only on open), and stays open once
-- opened. Empty repositioning happens only in summon; a hall call never moves a car but by riding. A player's hall call
-- may take a reserved car till the runtime makes its reservation firm (firm: the party is being set in it), after which
-- only release ends it.
--
-- Holds. An NPC ticket holds a car's open doors at its floor (hold, under a key of the caller's: its ticket) until a
-- time it gives, at most: while any hold is live the doors stay open past their dwell, and a closing door reopens for a
-- new hold. When the last hold ends (its time, unhold) the doors close as their dwell allows: at once when it is over.
-- A rider's request (overrule: the HUD's floor or close button) ends every hold on the car at once, and the car takes
-- no new hold until its doors next shut, so a player is never kept waiting on NPCs; till then someone in the door line
-- of the open doors restarts only the cut dwell (min(cfg.dwell, cfg.doorTime)), never shortening the dwell running.
--
-- The rider keep. A car whose doors open fully at the end of a ride with a player aboard (aboard: the runtime's Scan)
-- and no car call or locked hall call left keeps its doors open for them, cfg.strandTimeout s from that moment at
-- most: it takes no hall call, and the runtime gives it no NPC ticket (state's kept). A car with a locked hall call
-- never begins a keep (the rider rides on, as with a floor still called), so a kept car holds none. The keep ends
-- when no player is aboard (they stepped out: the doors close as their dwell allows), on a rider's request (overrule,
-- a car call, doorClose: the car goes on with everyone aboard), or at its time with a player still aboard: then a
-- Strand event, the runtime sets them out in the lift hall, and the doors close. A player riding on to a floor still
-- called is never kept for: the car stops, dwells and goes on.
--
--   Dispatch.new(cfg, carIds, homeFloors)  -- carIds: the cars' ids in index order; homeFloors[id]: its floor key
--   Dispatch.hall(d, floor, dir, now, player?)  -- the bank's call button for way dir (1 up, -1 down; one the floor
--                                          -- offers, else an error); player true for a player's press (Players
--                                          -- win); returns the car it is locked to or served by at once, "" while
--                                          -- unassigned
--   Dispatch.car(d, id, floor, now)        -- the HUD's floor button (the car's own floor: reopens or holds the doors)
--   Dispatch.doorOpen(d, id, now)          -- the HUD's open button: opens a closed car, holds or reopens the doors
--   Dispatch.doorClose(d, id, now)         -- the HUD's close button: cuts the dwell down to cfg.doorTime
--   Dispatch.blocked(d, id, now)           -- someone is in the door line: closing doors reopen (at most
--                                          -- cfg.reopenLimit times per closing), open doors hold
--   Dispatch.shown(d, floor, dir)         -- the call's display: lamp while lit, else the car that served it while its
--                                          -- doors are open there for it (opening, open), else nil
--   Dispatch.summon(d, floor, now)         -- an idle empty car moved to floor, reserved; or nil when none is free
--   Dispatch.open(d, id, now)              -- opens a (summoned) car's doors
--   Dispatch.firm(d, id, now)              -- the reserved car's reservation is firm: no hall call takes it
--   Dispatch.release(d, id, now)           -- ends the reservation (firm or not); an open car's dwell restarts
--   Dispatch.occupied(d, id, bool)         -- whether anyone is inside (the runtime counts the Cab's riders)
--   Dispatch.aboard(d, id, bool, now)      -- whether a player is inside (the rider keep's; false ends it)
--   Dispatch.loading(d, id, bool, now)     -- whether the ride's arrival is not yet ready for its doors (Loading)
--   Dispatch.hold(d, id, key, untilT, now) -- an NPC ticket's hold on the car's doors till untilT; true when taken
--                                          -- (the doors are opening, open or closing, and no rider overruled)
--   Dispatch.unhold(d, id, key, now)       -- that hold ends
--   Dispatch.holding(d, id, key)           -- whether that hold is still live
--   Dispatch.overrule(d, id, now)          -- a rider's request: every hold ends, and none is taken till the doors shut
--   Dispatch.step(d, now)                  -- advances every car to now; returns the events since the last call
--   Dispatch.state(d, id)                  -- the car's display values (see State)
--   Dispatch.lamp(d, floor, dir)           -- the floor's hall call that way: its car's id, "" while lit and
--                                          -- unassigned, nil when not lit
--   Dispatch.lit(d, floor, dir?)           -- whether the floor's hall lamp that way (with no dir, either) is lit
--   Dispatch.State, Dispatch.Event, Dispatch.Door  -- the car states, the events' kinds and the door states (state's
--                                          -- doors), each keyed by itself (CAR_STATES, EVENTS and DOORS in order)
-- Every input also advances the cars to its now first, so the events carry the exact time t they happened at. An idle
-- car leaves (or opens) on the step at or after the input, so inputs made at one instant are all counted first.
--
-- cfg:
--   floors       the floor keys in order, lowest first
--   ride         seconds between two floors: a function (a, b) or a table ride[a][b], for every ordered pair
--   dwell        seconds the doors stand open once fully open
--   doorTime     seconds the doors take to open fully or to close fully
--   reopenLimit  blocked reopens of a closing door per closing; more are ignored, so a doorway crossed back and
--                forth cannot hold a car for ever
--   strandTimeout  seconds the rider keep lasts at most from the doors' opening fully
--   arrivalLoadMax  seconds a landed car waits at most, doors shut, for its arrival to be ready (loading)
--
-- EVENTS (each has kind, car, t; the runtime acts on them in order):
--   DoorsOpening { floor, from, duration }   the doors slide open from `from` (0 to 1, the fraction already open)
--   DoorsOpen    { floor }                   fully open: the dwell begins
--   DoorsClosing { floor, from, duration }   the doors slide shut from `from`
--   DoorsClosed  { floor }                   fully shut
--   RideStart    { from, to, t0, duration, dir }  the ride begins; t0 is its start time
--   RideEnd      { at }                      the ride is over: move the car and its riders to the floor `at`
--   CarCallServed { floor }                  the car opened at a floor its HUD had lit (a reserved car: landed there)
--   HallServed   { floor, dir }              the hall lamp at floor for way dir goes out (its car began to open there,
--                                            or a car standing open there took it at once)
--   Strand       { floor }                   the rider keep ran out with a player aboard: set them out in floor's hall
--   Unreserved   { floor }                   a player's hall call took the reserved car (Players win), standing or
--                                            riding from floor: its reservation is over
local Dispatch = {}
Dispatch.__index = Dispatch

export type Cfg = {
	floors: { string },
	ride: ((string, string) -> number) | { [string]: { [string]: number } },
	dwell: number,
	doorTime: number,
	reopenLimit: number,
	strandTimeout: number,
	arrivalLoadMax: number,
}
export type Event = { kind: string, car: string, t: number, [string]: any }
-- a ride's floors (positions in floors), start time and length
type Ride = { from: number, to: number, t0: number, duration: number }
type Car = {
	id: string,
	n: number,
	idx: number,
	state: string,
	since: number,
	deadline: number,
	doorFrom: number,
	dir: number,
	calls: { [number]: boolean },
	occupied: boolean,
	players: boolean,
	pending: boolean,
	arrived: boolean,
	openedAt: number,
	reserved: boolean,
	firm: boolean,
	cut: boolean,
	reopens: number,
	ride: Ride?,
	holds: { [any]: number },
	go: boolean,
	reopened: boolean,
	plainEnd: number,
}
-- a car's stops: its car calls and its locked hall calls by way, each a set of floor positions
type Stops = { calls: { [number]: boolean }, halls: { [number]: { [number]: boolean } } }
type Data = {
	cfg: Cfg,
	floors: { string },
	index: { [string]: number },
	cars: { Car },
	byId: { [string]: Car },
	halls: { [number]: { [number]: number } },
	urgent: { [number]: { [number]: boolean } },
	answered: { [number]: { [number]: number } },
	out: { Event },
	t: number,
	begun: boolean,
}
export type Dispatcher = typeof(setmetatable({} :: Data, Dispatch))
export type State = {
	floor: string, -- the floor it stands at (a ride's start floor while riding)
	dir: number, -- 1 up, -1 down, 0 none
	riding: boolean,
	loading: boolean, -- landed at floor, the doors shut till the ride's arrival is ready
	from: string?, -- the ride's start and end floors, its start time and its duration (riding only)
	to: string?,
	t0: number?,
	duration: number?,
	doors: string, -- Closed, Opening, Open or Closing
	doorT0: number?, -- when the doors' current state began (Opening, Open, Closing)
	doorFrom: number?, -- the fraction open then, and for how long the state lasts (Opening, Closing)
	doorDuration: number?,
	calls: { string }, -- the pending car calls, in floor order
	reserved: boolean,
	occupied: boolean,
	kept: boolean, -- the rider keep is live: no hall call, no NPC ticket
	-- the doors held: opening or open with a live hold, reserved, reopened since they last began to close, or open past
	-- their plain dwell (an Open button, a call at their floor or someone in the door line kept them); false once they
	-- start to close
	held: boolean,
}

-- the car states and the events, in order; Dispatch.State, Dispatch.Event and Dispatch.Door key each by itself (the door
-- states a car's state reports: Dispatch.state's doors)
Dispatch.CAR_STATES = table.freeze({ "Idle", "Opening", "Open", "Closing", "Riding", "Landing" })
Dispatch.EVENTS = table.freeze({
	"DoorsOpening",
	"DoorsOpen",
	"DoorsClosing",
	"DoorsClosed",
	"RideStart",
	"RideEnd",
	"CarCallServed",
	"HallServed",
	"Strand",
	"Unreserved",
})
Dispatch.DOORS = table.freeze({ "Closed", "Opening", "Open", "Closing" })

local function keyed(list: { string }): { [string]: string }
	local out = {}
	for _, name in list do
		out[name] = name
	end
	return table.freeze(out)
end
local STATE = keyed(Dispatch.CAR_STATES)
local EVENT = keyed(Dispatch.EVENTS)
local DOOR = keyed(Dispatch.DOORS)
Dispatch.State = STATE
Dispatch.Event = EVENT
Dispatch.Door = DOOR

-- the rider keep's key among a car's holds
local KEEP = table.freeze({})
-- the hall calls' ways, up first (the order calls are placed and served in)
local WAYS = table.freeze({ 1, -1 })

-- each car state's door state
local DOORS = table.freeze({
	[STATE.Idle] = DOOR.Closed,
	[STATE.Riding] = DOOR.Closed,
	[STATE.Landing] = DOOR.Closed,
	[STATE.Opening] = DOOR.Opening,
	[STATE.Open] = DOOR.Open,
	[STATE.Closing] = DOOR.Closing,
})

local function sign(n: number): number
	return if n > 0 then 1 elseif n < 0 then -1 else 0
end

function Dispatch.new(cfg: Cfg, carIds: { string }, homeFloors: { [string]: string }): Dispatcher
	assert(#cfg.floors >= 2, "Dispatch: a bank needs two floors")
	assert(cfg.dwell > 0 and cfg.doorTime > 0, "Dispatch: dwell and doorTime must be positive")
	assert(cfg.reopenLimit >= 0, "Dispatch: reopenLimit must not be negative")
	assert(cfg.strandTimeout > 0, "Dispatch: strandTimeout must be positive")
	assert(cfg.arrivalLoadMax > 0, "Dispatch: arrivalLoadMax must be positive")
	assert(#carIds >= 1, "Dispatch: a bank needs a car")
	local data: Data = {
		cfg = cfg,
		floors = cfg.floors,
		index = {}, -- floor key -> position in floors
		cars = {}, -- in carIds order
		byId = {},
		-- the hall lamps by way (1 up, -1 down): floor position -> index of the car the call is locked to, or 0
		-- unassigned; absent when not lit
		halls = { [1] = {}, [-1] = {} },
		-- the lit hall calls a player pressed, by way: floor position -> true till served (Players win)
		urgent = { [1] = {}, [-1] = {} },
		-- the served calls by way: floor position -> index of the car that served the call there, from serving it till
		-- its doors begin to close (shown)
		answered = { [1] = {}, [-1] = {} },
		out = {}, -- events since the last step
		t = 0, -- the time the cars have been advanced to, once begun (the first input's)
		begun = false,
	}
	local self = setmetatable(data, Dispatch)
	for i, key in cfg.floors do
		assert(self.index[key] == nil, "Dispatch: floor listed twice: " .. tostring(key))
		self.index[key] = i
	end
	for _, a in cfg.floors do
		for _, b in cfg.floors do
			if a ~= b then
				assert(
					self:_rideBetween(self.index[a], self.index[b]) > 0,
					"Dispatch: no ride time " .. a .. " to " .. b
				)
			end
		end
	end
	for n, id in carIds do
		local home = homeFloors[id]
		assert(home ~= nil and self.index[home] ~= nil, "Dispatch: no home floor for car " .. tostring(id))
		assert(self.byId[id] == nil, "Dispatch: car listed twice: " .. tostring(id))
		local car: Car = {
			id = id,
			n = n, -- index in the bank: the tie-break
			idx = self.index[home], -- floor position (a ride's start floor while riding)
			state = STATE.Idle,
			since = 0, -- when the state began
			deadline = math.huge, -- when the state ends (math.huge while it has no timer)
			doorFrom = 0, -- the fraction open when the door state began
			dir = 0,
			calls = {}, -- floor position -> true
			occupied = false,
			players = false, -- a player is aboard (the rider keep's)
			pending = false, -- the ride's arrival is not ready yet (loading)
			arrived = false, -- the doors opened at the end of a ride, and have not begun to close since
			openedAt = 0, -- when the doors last opened fully
			reserved = false,
			firm = false, -- the reservation is firm: no player's hall call takes it
			cut = false, -- doorClose pressed while opening: the dwell will be cut
			reopens = 0, -- blocked reopens in this closing
			ride = nil, -- { from, to, t0, duration } while riding
			holds = {}, -- key -> the time an NPC ticket holds the doors till
			go = false, -- a rider overruled the holds: none is taken till the doors shut
			reopened = false, -- the doors reopened since they last began to close
			plainEnd = 0, -- when the doors' plain dwell ends (set as they open fully)
		}
		self.cars[n] = car
		self.byId[id] = car
	end
	return self
end

-- ---------------------------------------------------------------- helpers

function Dispatch._rideBetween(self: Dispatcher, a: number, b: number): number
	local ride = self.cfg.ride
	local from, to = self.floors[a], self.floors[b]
	if type(ride) == "function" then
		return ride(from, to)
	end
	return ride[from][to]
end

function Dispatch._car(self: Dispatcher, id: string): Car
	local car = self.byId[id]
	assert(car, "Dispatch: unknown car " .. tostring(id))
	return car
end

function Dispatch._floor(self: Dispatcher, key: string): number
	local i = self.index[key]
	assert(i, "Dispatch: unknown floor " .. tostring(key))
	return i
end

function Dispatch._emit(self: Dispatcher, kind: string, car: Car, fields: { [string]: any }?)
	local e: Event = { kind = kind, car = car.id, t = self.t }
	if fields ~= nil then
		for key, value in fields do
			e[key] = value
		end
	end
	table.insert(self.out, e)
end

-- the car's stops: { calls (its car calls), halls = { [way] = its locked hall calls that way } }, each a set of floor
-- positions (copies: an estimate may change them)
function Dispatch._stopsOf(self: Dispatcher, car: Car): Stops
	local halls = { [1] = {}, [-1] = {} }
	for _, way in WAYS do
		for i, n in self.halls[way] do
			if n == car.n then
				halls[way][i] = true
			end
		end
	end
	return { calls = table.clone(car.calls), halls = halls }
end

-- whether stops has one at floor position i (a car call, or a hall call either way)
local function stopAt(stops: Stops, i: number): boolean
	return stops.calls[i] or stops.halls[1][i] or stops.halls[-1][i] or false
end

-- whether stops has a stop beyond floor position pos going way
function Dispatch._ahead(self: Dispatcher, stops: Stops, pos: number, way: number): boolean
	local last = if way > 0 then #self.floors else 1
	for i = pos + way, last, way do
		if stopAt(stops, i) then
			return true
		end
	end
	return false
end

-- the direction a car going dir takes on answering a hall call that way at pos: the call's, when it has nothing
-- further its own way (or no way), else its own
function Dispatch._turn(self: Dispatcher, stops: Stops, pos: number, dir: number, way: number): number
	if dir == 0 or not self:_ahead(stops, pos, dir) then
		return way
	end
	return dir
end

-- the stop a car at pos going dir rides to next (collective control by direction): the nearest floor ahead with a car
-- call or a hall call its way, else the farthest ahead with a hall call against it (it turns there), else the same
-- behind it (the reversal). A car with no direction takes the way of its nearer stop by ride time, the upper on a tie.
-- Returns a floor position, or nil with no stops away from pos.
function Dispatch._nextStop(self: Dispatcher, pos: number, dir: number, stops: Stops): number?
	local function scan(way: number): number?
		local last = if way > 0 then #self.floors else 1
		local far = nil
		for i = pos + way, last, way do
			if stops.calls[i] or stops.halls[way][i] then
				return i
			elseif stops.halls[-way][i] then
				far = i
			end
		end
		return far
	end
	if dir == 0 then
		local function nearest(way: number): number?
			local last = if way > 0 then #self.floors else 1
			for i = pos + way, last, way do
				if stopAt(stops, i) then
					return i
				end
			end
			return nil
		end
		local up, down = nearest(1), nearest(-1)
		if up and down then
			dir = if self:_rideBetween(pos, up) <= self:_rideBetween(pos, down) then 1 else -1
		elseif up or down then
			dir = if up then 1 else -1
		else
			return nil
		end
	end
	return scan(dir) or scan(-dir)
end

-- whether a hall call either way is locked to the car
function Dispatch._holdsHall(self: Dispatcher, car: Car): boolean
	for _, way in WAYS do
		for _, n in self.halls[way] do
			if n == car.n then
				return true
			end
		end
	end
	return false
end

-- whether the car has anything to serve: a car call or a locked hall call
function Dispatch._busy(self: Dispatcher, car: Car): boolean
	return next(car.calls) ~= nil or self:_holdsHall(car)
end

-- a car with no stop away from its floor forgets its direction, so its next stop is the nearer one
function Dispatch._rest(self: Dispatcher, car: Car)
	if self:_nextStop(car.idx, car.dir, self:_stopsOf(car)) == nil then
		car.dir = 0
	end
end

-- seconds a stop takes from the doors starting to open until the car can leave
function Dispatch._stopTime(self: Dispatcher): number
	return self.cfg.doorTime + self.cfg.dwell + self.cfg.doorTime
end

-- the latest time a live hold keeps the car's doors open till, or nil with none live
function Dispatch._holdEnd(self: Dispatcher, car: Car): number?
	local last = nil
	for _, untilT in car.holds do
		if untilT > self.t and (last == nil or untilT > last) then
			last = untilT
		end
	end
	return last
end

-- whether the rider keep is live on the car
function Dispatch._kept(self: Dispatcher, car: Car): boolean
	local untilT = car.holds[KEEP]
	return untilT ~= nil and untilT > self.t
end

-- the rider keep begins, if it applies: the car has opened fully at a ride's end with a player aboard, no car call or
-- locked hall call is left and no rider has overruled; it lasts till cfg.strandTimeout after the doors opened
function Dispatch._keep(self: Dispatcher, car: Car)
	local untilT = car.openedAt + self.cfg.strandTimeout
	if
		car.state ~= STATE.Open
		or not car.arrived
		or not car.players
		or car.go
		or self:_busy(car)
		or car.holds[KEEP] ~= nil
		or untilT <= self.t
	then
		return
	end
	car.holds[KEEP] = untilT
end

-- seconds until the car would start opening its doors at floor position f, with a hall call there way locked to it:
-- the machine's own routing and serving, simulated through its stops
function Dispatch._eta(self: Dispatcher, car: Car, f: number, way: number): number
	local stops = self:_stopsOf(car)
	stops.halls[way][f] = true
	-- the car's position and direction, the time t it next can act there, and whether its doors open there at t
	local pos, dir, t, opens = car.idx, car.dir, 0, false
	local state = car.state
	local hold = self:_holdEnd(car) or -math.huge
	if state == STATE.Riding then
		pos, t, opens = (car.ride :: Ride).to, car.deadline - self.t, true
	elseif state == STATE.Landing then
		t, opens = car.deadline - self.t, true
	elseif state == STATE.Idle then
		opens = stopAt(stops, pos)
	else
		-- the doors are already open there (an open or opening car's stay open to its last hold's end): t is when they
		-- are shut again, and they reopen only for a stop there
		if state == STATE.Opening then
			t = math.max(car.deadline + self.cfg.dwell, hold) - self.t + self.cfg.doorTime
		elseif state == STATE.Open then
			t = math.max(car.deadline, hold) - self.t + self.cfg.doorTime
		else
			t = car.deadline - self.t
		end
		opens = stopAt(stops, pos)
	end
	while true do
		if opens then
			if pos == f then
				return t
			end
			-- it serves every stop of its own there
			stops.calls[pos] = nil
			for _, w in WAYS do
				if stops.halls[w][pos] then
					stops.halls[w][pos] = nil
					dir = self:_turn(stops, pos, dir, w)
				end
			end
			t += self:_stopTime()
		end
		local target = self:_nextStop(pos, dir, stops)
		assert(target, "Dispatch: an estimate lost its stop")
		t += self:_rideBetween(pos, target)
		dir, pos, opens = sign(target - pos), target, true
	end
end

-- ---------------------------------------------------------------- the machine

-- the doors start opening at floor position car.idx; from is the fraction already open
function Dispatch._beginOpening(self: Dispatcher, car: Car, from: number)
	local duration = self.cfg.doorTime * (1 - from)
	car.state, car.since, car.deadline, car.doorFrom = STATE.Opening, self.t, self.t + duration, from
	self:_emit(EVENT.DoorsOpening, car, { floor = self.floors[car.idx], from = from, duration = duration })
end

-- the doors, closing, slide open again from where they are (held till they next begin to close)
function Dispatch._reopen(self: Dispatcher, car: Car)
	local open = car.doorFrom - (self.t - car.since) / self.cfg.doorTime
	self:_beginOpening(car, math.clamp(open, 0, 1))
	car.reopened = true
end

-- the hall call way at the car's floor is served by it: the lamp goes out, and the car takes the call's way when it has
-- nothing further its own way
function Dispatch._answer(self: Dispatcher, car: Car, way: number)
	local i = car.idx
	self.halls[way][i] = nil
	self.urgent[way][i] = nil
	self.answered[way][i] = car.n
	self:_emit(EVENT.HallServed, car, { floor = self.floors[i], dir = way })
	car.dir = self:_turn(self:_stopsOf(car), i, car.dir, way)
end

-- the car's doors begin to open at its floor: it serves every stop of its own there, its car call and its locked hall
-- calls either way (up first)
function Dispatch._serve(self: Dispatcher, car: Car)
	local i = car.idx
	if car.calls[i] then
		car.calls[i] = nil
		self:_emit(EVENT.CarCallServed, car, { floor = self.floors[i] })
	end
	for _, way in WAYS do
		if self.halls[way][i] == car.n then
			self:_answer(car, way)
		end
	end
end

function Dispatch._beginRide(self: Dispatcher, car: Car, target: number)
	local duration = self:_rideBetween(car.idx, target)
	car.ride = { from = car.idx, to = target, t0 = self.t, duration = duration }
	car.dir = sign(target - car.idx)
	car.state, car.since, car.deadline = STATE.Riding, self.t, self.t + duration
	self:_emit(EVENT.RideStart, car, {
		from = self.floors[car.idx],
		to = self.floors[target],
		t0 = self.t,
		duration = duration,
		dir = car.dir,
	})
end

-- an idle car with something to serve acts: it opens at its own floor if that is a stop, else rides to the next stop
function Dispatch._depart(self: Dispatcher, car: Car)
	local stops = self:_stopsOf(car)
	if stopAt(stops, car.idx) then
		self:_beginOpening(car, 0)
		self:_serve(car)
	else
		self:_beginRide(car, self:_nextStop(car.idx, car.dir, stops) :: number) -- busy, so it has a stop
	end
end

-- a timer of the car's has run out (or, when Idle, it has work), at self.t
function Dispatch._fire(self: Dispatcher, car: Car)
	local cfg = self.cfg
	local state = car.state
	if state == STATE.Idle then
		self:_depart(car)
	elseif state == STATE.Opening then
		car.state, car.since, car.doorFrom = STATE.Open, self.t, 1
		car.deadline = self.t + (if car.cut then math.min(cfg.dwell, cfg.doorTime) else cfg.dwell)
		car.plainEnd = car.deadline
		car.cut = false
		car.openedAt = self.t
		self:_emit(EVENT.DoorsOpen, car, { floor = self.floors[car.idx] })
		self:_keep(car)
	elseif state == STATE.Open then
		self:_rest(car)
		-- a keep still on the car ran out with a player aboard: the runtime sets them out
		if car.holds[KEEP] ~= nil and car.players then
			car.players = false
			self:_emit(EVENT.Strand, car, { floor = self.floors[car.idx] })
		end
		-- every hold has ended by now (the doors close at the last one's end at the earliest)
		car.holds, car.reopened, car.arrived = {}, false, false
		for _, way in WAYS do
			if self.answered[way][car.idx] == car.n then
				self.answered[way][car.idx] = nil
			end
		end
		car.state, car.since, car.deadline, car.doorFrom = STATE.Closing, self.t, self.t + cfg.doorTime, 1
		self:_emit(EVENT.DoorsClosing, car, { floor = self.floors[car.idx], from = 1, duration = cfg.doorTime })
	elseif state == STATE.Closing then
		car.state, car.since, car.deadline, car.doorFrom, car.reopens = STATE.Idle, self.t, math.huge, 0, 0
		car.go = false
		self:_emit(EVENT.DoorsClosed, car, { floor = self.floors[car.idx] })
		self:_rest(car)
	elseif state == STATE.Riding then
		car.idx, car.ride = (car.ride :: Ride).to, nil
		self:_emit(EVENT.RideEnd, car, { at = self.floors[car.idx] })
		self:_land(car)
	else -- Landing: loaded, or its time is up
		self:_land(car)
	end
end

-- the car at the end of a ride (or of its landing): it opens there once loaded; a reserved car lands shut, idle, its
-- car call served. Only a car clears its own stops, so the floor it rode to is still one of them.
function Dispatch._land(self: Dispatcher, car: Car)
	assert(stopAt(self:_stopsOf(car), car.idx), "Dispatch: a ride ended at a floor that is not its car's stop")
	if car.reserved then
		-- a reserved car's stops are its car calls alone (it takes no hall calls)
		car.pending = false
		car.state, car.since, car.deadline = STATE.Idle, self.t, math.huge
		car.calls[car.idx] = nil
		self:_emit(EVENT.CarCallServed, car, { floor = self.floors[car.idx] })
	elseif car.pending and car.state == STATE.Riding then
		-- the arrival is not ready yet: the doors stay shut, cfg.arrivalLoadMax at most
		car.state, car.since, car.deadline = STATE.Landing, self.t, self.t + self.cfg.arrivalLoadMax
	else
		car.pending = false
		car.arrived = true
		self:_beginOpening(car, 0)
		self:_serve(car)
	end
end

-- when the car's next transition is due: its deadline (an open car's last live hold's end, when that is later); now
-- for an idle car with work; never for a reserved car that is open (held) or idle with no car call of its own
function Dispatch._due(self: Dispatcher, car: Car): number
	if car.reserved and (car.state == STATE.Open or (car.state == STATE.Idle and next(car.calls) == nil)) then
		return math.huge
	end
	if car.state == STATE.Idle then
		return if self:_busy(car) then self.t else math.huge
	end
	if car.state == STATE.Open then
		return math.max(car.deadline, self:_holdEnd(car) or car.deadline)
	end
	return car.deadline
end

-- the unassigned hall call at floor position f, way: served at once by a car standing there with its doors not shut,
-- else locked to the cheapest car (or left unassigned with none free). Returns the car's id, or "" when unassigned.
function Dispatch._placeHall(self: Dispatcher, f: number, way: number): string
	for _, car in self.cars do
		if
			not car.reserved
			and not self:_kept(car)
			and car.idx == f
			and (car.state == STATE.Open or car.state == STATE.Opening or car.state == STATE.Closing)
		then
			if car.state == STATE.Open then
				car.deadline = self.t + self.cfg.dwell
			elseif car.state == STATE.Closing then
				self:_reopen(car)
			end
			self:_answer(car, way)
			return car.id
		end
	end
	local best = self:_cheapest(f, way, false)
	if best == nil and self.urgent[way][f] == true then
		best = self:_cheapest(f, way, true)
		if best ~= nil then
			best.reserved = false -- Players win: the party's reservation is over
			self:_emit(EVENT.Unreserved, best, { floor = self.floors[best.idx] })
		end
	end
	self.halls[way][f] = if best ~= nil then best.n else 0
	return if best ~= nil then best.id else ""
end

-- whether a player's hall call may take the reserved car: not firm, empty, not kept, its doors shut (Players win)
function Dispatch._takeable(self: Dispatcher, car: Car): boolean
	return car.reserved
		and not car.firm
		and not car.occupied
		and not self:_kept(car)
		and DOORS[car.state] == DOOR.Closed
end

-- the cheapest car for the hall call at floor position f, way (ties to the lower index): of the cars neither reserved
-- nor kept, or with taking, of the reserved cars a player's call may take; nil when there is none
function Dispatch._cheapest(self: Dispatcher, f: number, way: number, taking: boolean): Car?
	local best: Car?, cost = nil, math.huge
	for _, car in self.cars do
		local free = if taking then self:_takeable(car) else not car.reserved and not self:_kept(car)
		if free then
			local c = self:_eta(car, f, way)
			if c < cost then
				best, cost = car, c
			end
		end
	end
	return best
end

-- every unassigned hall call looks again for a car
function Dispatch._assignHalls(self: Dispatcher)
	for _, way in WAYS do
		for f = 1, #self.floors do
			if self.halls[way][f] == 0 then
				self:_placeHall(f, way)
			end
		end
	end
end

-- advances to now: fires every transition due by then in time order (the lower car index first on a tie). An idle
-- car whose work arose at now itself leaves only on a step (final), so inputs made at the same instant (two hall
-- calls, a row of car calls) all count before it chooses where to go.
function Dispatch._settle(self: Dispatcher, now: number, final: boolean?)
	assert(not self.begun or now >= self.t, "Dispatch: time went backwards")
	if not self.begun then
		self.t, self.begun = now, true
	end
	while true do
		self:_assignHalls()
		local due, which = math.huge, nil
		for _, car in self.cars do
			local at = self:_due(car)
			if at == now and car.state == STATE.Idle and not final then
				at = math.huge
			end
			if at < due then
				due, which = at, car
			end
		end
		if not which or due > now then
			break
		end
		self.t = math.max(self.t, due)
		self:_fire(which)
	end
	self.t = now
end

-- ---------------------------------------------------------------- inputs

function Dispatch.step(self: Dispatcher, now: number): { Event }
	self:_settle(now, true)
	local events = self.out
	self.out = {}
	return events
end

-- the way dir at floor position f, checked: 1 or -1, and one the floor's panel offers
function Dispatch._way(self: Dispatcher, f: number, dir: number): number
	assert(dir == 1 or dir == -1, "Dispatch: a hall call's way is 1 or -1, not " .. tostring(dir))
	assert(
		if dir > 0 then f < #self.floors else f > 1,
		"Dispatch: floor " .. self.floors[f] .. " has no hall call " .. (if dir > 0 then "up" else "down")
	)
	return dir
end

function Dispatch.hall(self: Dispatcher, floor: string, dir: number, now: number, player: boolean?): string
	local f = self:_floor(floor)
	local way = self:_way(f, dir)
	self:_settle(now)
	local n = self.halls[way][f]
	if player == true then
		self.urgent[way][f] = true
	end
	-- a new call is placed; an unassigned one looks again when a player presses it (it may take a reserved car now)
	local id = if n == nil or (n == 0 and player == true)
		then self:_placeHall(f, way)
		elseif n == 0 then ""
		else self.cars[n].id
	self:_settle(now)
	return id
end

function Dispatch.car(self: Dispatcher, id: string, floor: string, now: number)
	local car, f = self:_car(id), self:_floor(floor)
	self:_settle(now)
	local here = car.state ~= STATE.Riding and car.state ~= STATE.Idle and car.idx == f
	if here then
		-- the car's own floor: the doors reopen or hold
		if car.state == STATE.Closing then
			self:_reopen(car)
		elseif car.state == STATE.Open then
			car.deadline = self.t + self.cfg.dwell
		else
			car.cut = false
		end
	else
		car.calls[f] = true
		car.holds[KEEP] = nil -- a rider's call: the car goes on with everyone aboard
	end
	self:_settle(now)
end

function Dispatch.doorOpen(self: Dispatcher, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	local state = car.state
	if state == STATE.Idle then
		self:_beginOpening(car, 0)
	elseif state == STATE.Open then
		car.deadline = self.t + self.cfg.dwell
	elseif state == STATE.Closing then
		self:_reopen(car)
	elseif state == STATE.Opening then
		car.cut = false
	end
	self:_settle(now)
end

function Dispatch.doorClose(self: Dispatcher, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.holds[KEEP] = nil
	if not car.reserved then
		if car.state == STATE.Open then
			car.deadline = math.min(car.deadline, self.t + self.cfg.doorTime)
		elseif car.state == STATE.Opening then
			car.cut = true
		end
	end
	self:_settle(now)
end

function Dispatch.blocked(self: Dispatcher, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	local state = car.state
	if state == STATE.Closing then
		if car.reopens < self.cfg.reopenLimit then
			car.reopens += 1
			self:_reopen(car)
		end
	elseif state == STATE.Open then
		-- the dwell restarts; once a rider has overruled, only the cut dwell (never shortening the one running)
		if car.go then
			car.deadline = math.max(car.deadline, self.t + math.min(self.cfg.dwell, self.cfg.doorTime))
		else
			car.deadline = self.t + self.cfg.dwell
		end
	elseif state == STATE.Opening then
		car.cut = false
	end
	self:_settle(now)
end

function Dispatch.summon(self: Dispatcher, floor: string, now: number): string?
	local f = self:_floor(floor)
	self:_settle(now)
	local best: Car?, cost = nil, math.huge
	for _, car in self.cars do
		if car.state == STATE.Idle and not car.reserved and not car.occupied and not self:_busy(car) then
			local c = if car.idx == f then 0 else self:_rideBetween(car.idx, f)
			if c < cost then
				best, cost = car, c
			end
		end
	end
	if best == nil then
		return nil
	end
	best.idx, best.dir, best.reserved, best.firm = f, 0, true, false
	return best.id
end

function Dispatch.firm(self: Dispatcher, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	if car.reserved then
		car.firm = true
	end
end

function Dispatch.open(self: Dispatcher, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	if car.state == STATE.Idle then
		self:_beginOpening(car, 0)
	end
	self:_settle(now)
end

function Dispatch.release(self: Dispatcher, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.firm = false
	if car.reserved then
		car.reserved = false
		if car.state == STATE.Open then
			car.deadline = self.t + self.cfg.dwell
		end
	end
	self:_settle(now)
end

function Dispatch.occupied(self: Dispatcher, id: string, inside: boolean)
	self:_car(id).occupied = inside
end

function Dispatch.aboard(self: Dispatcher, id: string, players: boolean, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.players = players
	if players then
		self:_keep(car) -- a player found aboard only after the doors opened
	else
		car.holds[KEEP] = nil -- they stepped out: the doors close as their dwell allows
	end
	self:_settle(now)
end

function Dispatch.loading(self: Dispatcher, id: string, pending: boolean, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.pending = pending
	if not pending and car.state == STATE.Landing then
		car.deadline = self.t -- loaded: the doors open now
	end
	self:_settle(now)
end

function Dispatch.hold(self: Dispatcher, id: string, key: any, untilT: number, now: number): boolean
	local car = self:_car(id)
	self:_settle(now)
	local state = car.state
	local taken = not car.go
		and untilT > self.t
		and (state == STATE.Opening or state == STATE.Open or state == STATE.Closing)
	if taken then
		car.holds[key] = untilT
		if state == STATE.Closing then
			self:_reopen(car)
		elseif state == STATE.Opening then
			car.cut = false
		end
	end
	self:_settle(now)
	return taken
end

function Dispatch.unhold(self: Dispatcher, id: string, key: any, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.holds[key] = nil
	self:_settle(now)
end

function Dispatch.holding(self: Dispatcher, id: string, key: any): boolean
	local untilT = self:_car(id).holds[key]
	return untilT ~= nil and untilT > self.t
end

function Dispatch.overrule(self: Dispatcher, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.holds = {}
	if car.state == STATE.Opening or car.state == STATE.Open or car.state == STATE.Closing then
		car.go = true
	end
	self:_settle(now)
end

-- ---------------------------------------------------------------- outputs

function Dispatch.lamp(self: Dispatcher, floor: string, dir: number): string?
	assert(dir == 1 or dir == -1, "Dispatch: a hall call's way is 1 or -1, not " .. tostring(dir))
	local n = self.halls[dir][self:_floor(floor)]
	if n == nil then
		return nil
	end
	return if n == 0 then "" else self.cars[n].id
end

function Dispatch.shown(self: Dispatcher, floor: string, dir: number): string?
	local lamp = self:lamp(floor, dir)
	if lamp ~= nil then
		return lamp
	end
	local n = self.answered[dir][self:_floor(floor)]
	return if n then self.cars[n].id else nil
end

function Dispatch.lit(self: Dispatcher, floor: string, dir: number?): boolean
	if dir then
		return self:lamp(floor, dir) ~= nil
	end
	local f = self:_floor(floor)
	return self.halls[1][f] ~= nil or self.halls[-1][f] ~= nil
end

function Dispatch.state(self: Dispatcher, id: string): State
	local car = self:_car(id)
	local doors = DOORS[car.state]
	local moving = doors == DOOR.Opening or doors == DOOR.Closing
	local calls = {}
	for i, key in self.floors do
		if car.calls[i] then
			table.insert(calls, key)
		end
	end
	local held = (car.state == STATE.Opening or car.state == STATE.Open)
		and (
			car.reserved
			or car.reopened
			or self:_holdEnd(car) ~= nil
			or (car.state == STATE.Open and self.t >= car.plainEnd)
		)
	local ride = car.ride
	local dir = car.dir
	if not ride then
		-- standing: the way it will leave, toward its next stop, 0 with none
		local target = self:_nextStop(car.idx, car.dir, self:_stopsOf(car))
		dir = if target then sign(target - car.idx) else 0
	end
	return {
		floor = self.floors[car.idx],
		dir = dir,
		riding = ride ~= nil,
		loading = car.state == STATE.Landing,
		from = ride and self.floors[ride.from],
		to = ride and self.floors[ride.to],
		t0 = ride and ride.t0,
		duration = ride and ride.duration,
		doors = doors,
		doorT0 = if doors == DOOR.Closed then nil else car.since,
		doorFrom = if moving then car.doorFrom else nil,
		doorDuration = if moving then car.deadline - car.since else nil,
		calls = calls,
		reserved = car.reserved,
		occupied = car.occupied,
		kept = self:_kept(car),
		held = held,
	}
end

return Dispatch
