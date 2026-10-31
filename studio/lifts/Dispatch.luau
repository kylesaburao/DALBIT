-- The lifts' dispatch (phase 5o). Pure Luau: no Roblox API, no waiting, no Instances. One dispatcher runs one bank of
-- cars (the three doors a lobby's call panel serves). The runtime (ServerScriptService.DalbitLifts) turns the panel,
-- the HUD and 6a's tickets into the inputs below and acts on the events step returns: it animates the doors, moves the
-- car and its riders at RideEnd (the ride is stationary: the car does not travel visibly) and lights the displays.
-- Time is passed in (now, seconds, never going backwards), so the offline tests drive it with a simulated clock.
--
-- A car is in one state:
--   Idle     doors closed, at a floor, nothing to do (or held, if reserved)
--   Opening  the doors slide open                          cfg.doorTime, less when reopening a partly closed door
--   Open     the doors stand open (the dwell)              cfg.dwell, restarted by a hold; a reserved car stays open
--   Closing  the doors slide shut                          cfg.doorTime
--   Riding   doors closed, going from one stop to the next cfg.ride(from, to)
--   Landing  doors closed at the ride's end, waiting for the riders' destination to load (loading)
--                                                          cfg.arrivalLoadMax at most
-- Idle -> Riding -> (Landing ->) Opening -> Open -> Closing -> Idle (or -> Riding again at once). A closing door
-- reopens on doorOpen, on a hall call at its floor and on blocked.
--
-- Loading. The runtime says a car is loading (loading true) while the streaming of a ride's destination has not
-- completed for every player aboard. A ride that ends at a stop while its car is loading lands with its doors shut
-- until loading turns false or cfg.arrivalLoadMax passes, then opens as any arrival.
--
-- Stops. A car's stops are its car calls (the HUD's floor buttons) and the hall calls assigned to it. Collective
-- control: a car serves every stop ahead in its direction, then reverses; with no stops it is idle. A ride goes from
-- stop to stop, so a ride from the first floor to the last with a stop between rides to the stop, dwells, and rides
-- on. A stop between a ride's ends, added during the ride, is behind the ride's destination: it is served after the
-- car reverses.
--
-- A ride ends with the doors opening only if its destination is still a stop: when another car of the bank opens at a
-- floor and clears its hall call, the cars assigned that call lose the stop, and one riding there ends the ride shut
-- and idle (or on to its next stop).
--
-- Hall calls. One button per bank, with no direction. It lights a lamp (lit) that stays lit until a car of the bank
-- opens at that floor (HallServed). A car of the bank already open there (or opening or closing, not reserved) serves
-- the call at once, its dwell restarted. Otherwise the call goes to the cheapest car that is not reserved: the
-- estimated seconds until the car starts opening its doors at that floor, simulated through its stops with its
-- direction (each stop it serves first costs doorTime + dwell + doorTime, plus the ride to the next; a floor behind
-- it costs the reversal). An idle car costs its ride time, 0 if it is already there. Ties go to the lower car index.
-- With every car reserved the call waits unassigned and is assigned as soon as a car is released.
--
-- Reserving. summon (6a's arrive) takes an idle, empty car with nothing to serve, moves it to a floor with its doors
-- closed, and reserves it until release: a reserved car takes no hall calls, leaves only for its own car calls (6a's
-- arrive from another floor: summoned there, it rides to the party's floor with its doors shut and opens there), and
-- stays open once opened. Empty repositioning happens only in summon; a hall call never moves a car but by riding.
--
-- Holds. An NPC ticket holds a car's open doors at its floor (hold, under a key of the caller's: its ticket) until a
-- time it gives, at most: while any hold is live the doors stay open past their dwell, and a closing door reopens for a
-- new hold. When the last hold ends (its time, unhold) the doors close as their dwell allows: at once when it is over.
-- A rider's request (overrule: the HUD's floor or close button) ends every hold on the car at once, and the car takes
-- no new hold until its doors next shut, so a player is never kept waiting on NPCs; till then someone in the door line
-- of the open doors restarts only the cut dwell (min(cfg.dwell, cfg.doorTime)), never shortening the dwell running.
--
-- The rider keep. A car whose doors open fully at the end of a ride with a player aboard (aboard: the runtime's Scan)
-- and no car call left keeps its doors open for them, cfg.strandTimeout s from that moment at most: it takes no hall
-- call (its assigned ones go back to the bank), and the runtime gives it no NPC ticket (state's kept). The keep ends
-- when no player is aboard (they stepped out: the doors close as their dwell allows), on a rider's request (overrule,
-- a car call, doorClose: the car goes on with everyone aboard), or at its time with a player still aboard: then a
-- Strand event, the runtime sets them out in the lift hall, and the doors close. A player riding on to a floor still
-- called is never kept for: the car stops, dwells and goes on.
--
--   Dispatch.new(cfg, carIds, homeFloors)  -- carIds: the cars' ids in index order; homeFloors[id]: its floor key
--   Dispatch.hall(d, floor, now)           -- the bank's call button
--   Dispatch.car(d, id, floor, now)        -- the HUD's floor button (the car's own floor: reopens or holds the doors)
--   Dispatch.doorOpen(d, id, now)          -- the HUD's open button: opens a closed car, holds or reopens the doors
--   Dispatch.doorClose(d, id, now)         -- the HUD's close button: cuts the dwell down to cfg.doorTime
--   Dispatch.blocked(d, id, now)           -- someone is in the door line: closing doors reopen (at most
--                                          -- cfg.reopenLimit times per closing), open doors hold
--   Dispatch.summon(d, floor, now)         -- an idle empty car moved to floor, reserved; or nil when none is free
--   Dispatch.open(d, id, now)              -- opens a (summoned) car's doors
--   Dispatch.release(d, id, now)           -- ends the reservation; an open car's dwell restarts
--   Dispatch.occupied(d, id, bool)         -- whether anyone is inside (the runtime counts the Cab's riders)
--   Dispatch.aboard(d, id, bool, now)      -- whether a player is inside (the rider keep's; false ends it)
--   Dispatch.loading(d, id, bool, now)     -- whether the ride's destination is still loading for a player aboard
--   Dispatch.hold(d, id, key, untilT, now) -- an NPC ticket's hold on the car's doors till untilT; true when taken
--                                          -- (the doors are opening, open or closing, and no rider overruled)
--   Dispatch.unhold(d, id, key, now)       -- that hold ends
--   Dispatch.holding(d, id, key)           -- whether that hold is still live
--   Dispatch.overrule(d, id, now)          -- a rider's request: every hold ends, and none is taken till the doors shut
--   Dispatch.step(d, now)                  -- advances every car to now; returns the events since the last call
--   Dispatch.state(d, id)                  -- the car's display values (see State)
--   Dispatch.lit(d, floor)                 -- whether the floor's hall lamp is lit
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
--   arrivalLoadMax  seconds a landed car waits at most, doors shut, for its riders' destination to load
--
-- EVENTS (each has kind, car, t; the runtime acts on them in order):
--   DoorsOpening { floor, from, duration }   the doors slide open from `from` (0 to 1, the fraction already open)
--   DoorsOpen    { floor }                   fully open: the dwell begins
--   DoorsClosing { floor, from, duration }   the doors slide shut from `from`
--   DoorsClosed  { floor }                   fully shut
--   RideStart    { from, to, t0, duration, dir }  the ride begins; t0 is its start time
--   RideEnd      { at }                      the ride is over: move the car and its riders to the floor `at`
--   CarCallServed { floor }                  the car opened at a floor its HUD had lit
--   HallServed   { floor }                   the hall lamp at floor goes out (car opened there, or served it at once)
--   Strand       { floor }                   the rider keep ran out with a player aboard: set them out in floor's hall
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
export type State = {
	floor: string, -- the floor it stands at (a ride's start floor while riding)
	dir: number, -- 1 up, -1 down, 0 none
	riding: boolean,
	loading: boolean, -- landed at floor, the doors shut till the riders' destination has loaded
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

Dispatch.CAR_STATES = table.freeze({ "Idle", "Opening", "Open", "Closing", "Riding", "Landing" })
Dispatch.EVENTS = table.freeze({
	"DoorsOpening", "DoorsOpen", "DoorsClosing", "DoorsClosed", "RideStart", "RideEnd", "CarCallServed", "HallServed",
	"Strand",
})

-- the rider keep's key among a car's holds
local KEEP = table.freeze({})

local DOORS = table.freeze({
	Idle = "Closed", Riding = "Closed", Landing = "Closed", Opening = "Opening", Open = "Open", Closing = "Closing",
})

local function sign(n: number): number
	return if n > 0 then 1 elseif n < 0 then -1 else 0
end

function Dispatch.new(cfg: Cfg, carIds: { string }, homeFloors: { [string]: string })
	assert(#cfg.floors >= 2, "Dispatch: a bank needs two floors")
	assert(cfg.dwell > 0 and cfg.doorTime > 0, "Dispatch: dwell and doorTime must be positive")
	assert(cfg.reopenLimit >= 0, "Dispatch: reopenLimit must not be negative")
	assert(cfg.strandTimeout > 0, "Dispatch: strandTimeout must be positive")
	assert(cfg.arrivalLoadMax > 0, "Dispatch: arrivalLoadMax must be positive")
	assert(#carIds >= 1, "Dispatch: a bank needs a car")
	local self = setmetatable({
		cfg = cfg,
		floors = cfg.floors,
		index = {}, -- floor key -> position in floors
		cars = {}, -- in carIds order
		byId = {},
		lamps = {}, -- floor position -> index of the car it is assigned to, or 0 unassigned; absent when not lit
		out = {}, -- events since the last step
		t = nil, -- the time the cars have been advanced to
	}, Dispatch)
	for i, key in cfg.floors do
		assert(self.index[key] == nil, "Dispatch: floor listed twice: " .. tostring(key))
		self.index[key] = i
	end
	for _, a in cfg.floors do
		for _, b in cfg.floors do
			if a ~= b then
				assert(self:_rideBetween(self.index[a], self.index[b]) > 0, "Dispatch: no ride time " .. a .. " to " .. b)
			end
		end
	end
	for n, id in carIds do
		local home = homeFloors[id]
		assert(home and self.index[home], "Dispatch: no home floor for car " .. tostring(id))
		assert(self.byId[id] == nil, "Dispatch: car listed twice: " .. tostring(id))
		local car = {
			id = id,
			n = n, -- index in the bank: the tie-break
			idx = self.index[home], -- floor position (a ride's start floor while riding)
			state = "Idle",
			since = 0, -- when the state began
			deadline = nil, -- when the state ends, if it has a timer
			doorFrom = 0, -- the fraction open when the door state began
			dir = 0,
			calls = {}, -- floor position -> true
			occupied = false,
			players = false, -- a player is aboard (the rider keep's)
			pending = false, -- the ride's destination is still loading for a player aboard
			arrived = false, -- the doors opened at the end of a ride, and have not begun to close since
			openedAt = 0, -- when the doors last opened fully
			reserved = false,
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

function Dispatch._rideBetween(self, a: number, b: number): number
	local ride = self.cfg.ride
	local from, to = self.floors[a], self.floors[b]
	if type(ride) == "function" then
		return ride(from, to)
	end
	return ride[from][to]
end

function Dispatch._car(self, id: string)
	local car = self.byId[id]
	assert(car, "Dispatch: unknown car " .. tostring(id))
	return car
end

function Dispatch._floor(self, key: string): number
	local i = self.index[key]
	assert(i, "Dispatch: unknown floor " .. tostring(key))
	return i
end

function Dispatch._emit(self, kind: string, car, fields)
	local e = fields or {}
	e.kind, e.car, e.t = kind, car.id, self.t
	table.insert(self.out, e)
end

-- the car's stops as a set of floor positions: its car calls and the hall calls assigned to it
function Dispatch._stopsOf(self, car): { [number]: boolean }
	local stops = table.clone(car.calls)
	for i, n in self.lamps do
		if n == car.n then
			stops[i] = true
		end
	end
	return stops
end

-- the stop a car at pos going dir takes next: the nearest ahead, else the nearest behind (the reversal); a car with no
-- direction takes the nearer by ride time, the upper on a tie. Returns a floor position, or nil with no stops.
function Dispatch._nextStop(self, pos: number, dir: number, stops: { [number]: boolean }): number?
	local function nearest(way: number): number?
		local last = if way > 0 then #self.floors else 1
		for i = pos + way, last, way do
			if stops[i] then
				return i
			end
		end
		return nil
	end
	local up, down = nearest(1), nearest(-1)
	if dir > 0 then
		return up or down
	elseif dir < 0 then
		return down or up
	elseif up and down then
		return if self:_rideBetween(pos, up) <= self:_rideBetween(pos, down) then up else down
	end
	return up or down
end

-- a car with nothing left to serve forgets its direction, so its next stop is the nearer one
function Dispatch._rest(self, car)
	if self:_nextStop(car.idx, car.dir, self:_stopsOf(car)) == nil then
		car.dir = 0
	end
end

-- seconds a stop takes from the doors starting to open until the car can leave
function Dispatch._stopTime(self): number
	return self.cfg.doorTime + self.cfg.dwell + self.cfg.doorTime
end

-- the latest time a live hold keeps the car's doors open till, or nil with none live
function Dispatch._holdEnd(self, car): number?
	local last = nil
	for _, untilT in car.holds do
		if untilT > self.t and (last == nil or untilT > last) then
			last = untilT
		end
	end
	return last
end

-- whether the rider keep is live on the car
function Dispatch._kept(self, car): boolean
	local untilT = car.holds[KEEP]
	return untilT ~= nil and untilT > self.t
end

-- the rider keep begins, if it applies: the car has opened fully at a ride's end with a player aboard, no car call is
-- left and no rider has overruled; it lasts till cfg.strandTimeout after the doors opened, and the hall calls assigned
-- to the car go back to the bank
function Dispatch._keep(self, car)
	local untilT = car.openedAt + self.cfg.strandTimeout
	if car.state ~= "Open" or not car.arrived or not car.players or car.go or next(car.calls) ~= nil
		or car.holds[KEEP] ~= nil or untilT <= self.t then
		return
	end
	car.holds[KEEP] = untilT
	for i, n in self.lamps do
		if n == car.n then
			self.lamps[i] = 0
		end
	end
end

-- seconds until the car would start opening its doors at floor position f, with f as one more of its stops
function Dispatch._eta(self, car, f: number): number
	local stops = self:_stopsOf(car)
	stops[f] = true
	local pos, dir, t = car.idx, car.dir, 0 -- the car's position and direction when its doors start to open there, at t
	local state = car.state
	if state == "Riding" then
		pos, t = car.ride.to, car.deadline - self.t
	elseif state == "Landing" then
		t = car.deadline - self.t
	end
	if pos == f then
		return t
	end
	-- t is now the time it can leave pos (an open or opening car's doors stay open to its last hold's end)
	local hold = self:_holdEnd(car) or -math.huge
	if state == "Riding" or state == "Landing" then
		t += self:_stopTime()
	elseif state == "Idle" then
		if stops[pos] then
			t += self:_stopTime()
		end
	elseif state == "Opening" then
		t += math.max(car.deadline + self.cfg.dwell, hold) - self.t + self.cfg.doorTime
	elseif state == "Open" then
		t += math.max(car.deadline, hold) - self.t + self.cfg.doorTime
	else
		t += car.deadline - self.t
	end
	stops[pos] = nil
	while true do
		local target = self:_nextStop(pos, dir, stops)
		assert(target, "Dispatch: an estimate lost its stop")
		t += self:_rideBetween(pos, target)
		if target == f then
			return t
		end
		stops[target] = nil
		t += self:_stopTime()
		dir = sign(target - pos)
		pos = target
	end
end

-- ---------------------------------------------------------------- the machine

-- the doors start opening at floor position car.idx; from is the fraction already open
function Dispatch._beginOpening(self, car, from: number)
	local duration = self.cfg.doorTime * (1 - from)
	car.state, car.since, car.deadline, car.doorFrom = "Opening", self.t, self.t + duration, from
	self:_emit("DoorsOpening", car, { floor = self.floors[car.idx], from = from, duration = duration })
end

-- the doors, closing, slide open again from where they are (held till they next begin to close)
function Dispatch._reopen(self, car)
	local open = car.doorFrom - (self.t - car.since) / self.cfg.doorTime
	self:_beginOpening(car, math.clamp(open, 0, 1))
	car.reopened = true
end

-- the car has opened at its floor: its car call there is served, and the bank's hall lamp goes out
function Dispatch._serve(self, car)
	local i = car.idx
	if car.calls[i] then
		car.calls[i] = nil
		self:_emit("CarCallServed", car, { floor = self.floors[i] })
	end
	if self.lamps[i] ~= nil then
		self.lamps[i] = nil
		self:_emit("HallServed", car, { floor = self.floors[i] })
	end
end

function Dispatch._beginRide(self, car, target: number)
	local duration = self:_rideBetween(car.idx, target)
	car.ride = { from = car.idx, to = target, t0 = self.t, duration = duration }
	car.dir = sign(target - car.idx)
	car.state, car.since, car.deadline = "Riding", self.t, self.t + duration
	self:_emit("RideStart", car, {
		from = self.floors[car.idx], to = self.floors[target], t0 = self.t, duration = duration, dir = car.dir,
	})
end

-- an idle car with something to serve acts: it opens at its own floor if that is a stop, else rides to the next stop
function Dispatch._depart(self, car)
	local stops = self:_stopsOf(car)
	if stops[car.idx] then
		self:_beginOpening(car, 0)
		self:_serve(car)
	else
		self:_beginRide(car, self:_nextStop(car.idx, car.dir, stops))
	end
end

-- a timer of the car's has run out (or, when Idle, it has work), at self.t
function Dispatch._fire(self, car)
	local cfg = self.cfg
	local state = car.state
	if state == "Idle" then
		self:_depart(car)
	elseif state == "Opening" then
		car.state, car.since, car.doorFrom = "Open", self.t, 1
		car.deadline = self.t + (if car.cut then math.min(cfg.dwell, cfg.doorTime) else cfg.dwell)
		car.plainEnd = car.deadline
		car.cut = false
		car.openedAt = self.t
		self:_emit("DoorsOpen", car, { floor = self.floors[car.idx] })
		self:_keep(car)
	elseif state == "Open" then
		self:_rest(car)
		-- a keep still on the car ran out with a player aboard: the runtime sets them out
		if car.holds[KEEP] ~= nil and car.players then
			car.players = false
			self:_emit("Strand", car, { floor = self.floors[car.idx] })
		end
		-- every hold has ended by now (the doors close at the last one's end at the earliest)
		car.holds, car.reopened, car.arrived = {}, false, false
		car.state, car.since, car.deadline, car.doorFrom = "Closing", self.t, self.t + cfg.doorTime, 1
		self:_emit("DoorsClosing", car, { floor = self.floors[car.idx], from = 1, duration = cfg.doorTime })
	elseif state == "Closing" then
		car.state, car.since, car.deadline, car.doorFrom, car.reopens = "Idle", self.t, nil, 0, 0
		car.go = false
		self:_emit("DoorsClosed", car, { floor = self.floors[car.idx] })
		self:_rest(car)
	elseif state == "Riding" then
		car.idx, car.ride = car.ride.to, nil
		self:_emit("RideEnd", car, { at = self.floors[car.idx] })
		self:_land(car)
	else -- Landing: loaded, or its time is up
		self:_land(car)
	end
end

-- the car at the end of a ride (or of its landing): it opens if its floor is still a stop, once loaded; else it is
-- idle or goes on
function Dispatch._land(self, car)
	if self:_stopsOf(car)[car.idx] then
		if car.pending and car.state == "Riding" then
			-- the riders' destination is still loading: the doors stay shut, cfg.arrivalLoadMax at most
			car.state, car.since, car.deadline = "Landing", self.t, self.t + self.cfg.arrivalLoadMax
		else
			car.pending = false
			car.arrived = true
			self:_beginOpening(car, 0)
			self:_serve(car)
		end
	else
		-- nothing left to serve here (another car opened at this floor and cleared its hall call): the doors stay
		-- shut and the car is idle, or goes on to its next stop
		car.pending = false
		car.state, car.since, car.deadline, car.doorFrom, car.reopens = "Idle", self.t, nil, 0, 0
		self:_rest(car)
	end
end

-- when the car's next transition is due: its deadline (an open car's last live hold's end, when that is later); now
-- for an idle car with work; never for a reserved car that is open (held) or idle with no car call of its own
function Dispatch._due(self, car): number
	if car.reserved and (car.state == "Open" or (car.state == "Idle" and next(car.calls) == nil)) then
		return math.huge
	end
	if car.state == "Idle" then
		return if next(self:_stopsOf(car)) ~= nil then self.t else math.huge
	end
	if car.state == "Open" then
		return math.max(car.deadline, self:_holdEnd(car) or car.deadline)
	end
	return car.deadline
end

-- serve the lit hall call at floor position f now, or hand it to the cheapest car; true when it was served at once
function Dispatch._placeHall(self, f: number): boolean
	for _, car in self.cars do
		if not car.reserved and not self:_kept(car) and car.idx == f
			and (car.state == "Open" or car.state == "Opening" or car.state == "Closing") then
			if car.state == "Open" then
				car.deadline = self.t + self.cfg.dwell
			elseif car.state == "Closing" then
				self:_reopen(car)
			end
			self.lamps[f] = nil
			self:_emit("HallServed", car, { floor = self.floors[f] })
			return true
		end
	end
	local best, cost = nil, math.huge
	for _, car in self.cars do
		if not car.reserved and not self:_kept(car) then
			local c = self:_eta(car, f)
			if c < cost then
				best, cost = car, c
			end
		end
	end
	self.lamps[f] = if best then best.n else 0
	return false
end

-- every unassigned hall call looks again for a car
function Dispatch._assignHalls(self)
	for f = 1, #self.floors do
		if self.lamps[f] == 0 then
			self:_placeHall(f)
		end
	end
end

-- advances to now: fires every transition due by then in time order (the lower car index first on a tie). An idle
-- car whose work arose at now itself leaves only on a step (final), so inputs made at the same instant (two hall
-- calls, a row of car calls) all count before it chooses where to go.
function Dispatch._settle(self, now: number, final: boolean?)
	assert(self.t == nil or now >= self.t, "Dispatch: time went backwards")
	if self.t == nil then
		self.t = now
	end
	while true do
		self:_assignHalls()
		local due, which = math.huge, nil
		for _, car in self.cars do
			local at = self:_due(car)
			if at == now and car.state == "Idle" and not final then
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

function Dispatch.step(self, now: number): { Event }
	self:_settle(now, true)
	local events = self.out
	self.out = {}
	return events
end

function Dispatch.hall(self, floor: string, now: number)
	local f = self:_floor(floor)
	self:_settle(now)
	if self.lamps[f] == nil then
		self.lamps[f] = 0
		self:_placeHall(f)
	end
	self:_settle(now)
end

function Dispatch.car(self, id: string, floor: string, now: number)
	local car, f = self:_car(id), self:_floor(floor)
	self:_settle(now)
	local here = car.state ~= "Riding" and car.state ~= "Idle" and car.idx == f
	if here then
		-- the car's own floor: the doors reopen or hold
		if car.state == "Closing" then
			self:_reopen(car)
		elseif car.state == "Open" then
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

function Dispatch.doorOpen(self, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	local state = car.state
	if state == "Idle" then
		self:_beginOpening(car, 0)
	elseif state == "Open" then
		car.deadline = self.t + self.cfg.dwell
	elseif state == "Closing" then
		self:_reopen(car)
	elseif state == "Opening" then
		car.cut = false
	end
	self:_settle(now)
end

function Dispatch.doorClose(self, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.holds[KEEP] = nil
	if not car.reserved then
		if car.state == "Open" then
			car.deadline = math.min(car.deadline, self.t + self.cfg.doorTime)
		elseif car.state == "Opening" then
			car.cut = true
		end
	end
	self:_settle(now)
end

function Dispatch.blocked(self, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	local state = car.state
	if state == "Closing" then
		if car.reopens < self.cfg.reopenLimit then
			car.reopens += 1
			self:_reopen(car)
		end
	elseif state == "Open" then
		-- the dwell restarts; once a rider has overruled, only the cut dwell (never shortening the one running)
		if car.go then
			car.deadline = math.max(car.deadline, self.t + math.min(self.cfg.dwell, self.cfg.doorTime))
		else
			car.deadline = self.t + self.cfg.dwell
		end
	elseif state == "Opening" then
		car.cut = false
	end
	self:_settle(now)
end

function Dispatch.summon(self, floor: string, now: number): string?
	local f = self:_floor(floor)
	self:_settle(now)
	local best, cost = nil, math.huge
	for _, car in self.cars do
		if car.state == "Idle" and not car.reserved and not car.occupied and next(self:_stopsOf(car)) == nil then
			local c = if car.idx == f then 0 else self:_rideBetween(car.idx, f)
			if c < cost then
				best, cost = car, c
			end
		end
	end
	if not best then
		return nil
	end
	best.idx, best.dir, best.reserved = f, 0, true
	return best.id
end

function Dispatch.open(self, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	if car.state == "Idle" then
		self:_beginOpening(car, 0)
	end
	self:_settle(now)
end

function Dispatch.release(self, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	if car.reserved then
		car.reserved = false
		if car.state == "Open" then
			car.deadline = self.t + self.cfg.dwell
		end
	end
	self:_settle(now)
end

function Dispatch.occupied(self, id: string, inside: boolean)
	self:_car(id).occupied = inside
end

function Dispatch.aboard(self, id: string, players: boolean, now: number)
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

function Dispatch.loading(self, id: string, pending: boolean, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.pending = pending
	if not pending and car.state == "Landing" then
		car.deadline = self.t -- loaded: the doors open now
	end
	self:_settle(now)
end

function Dispatch.hold(self, id: string, key: any, untilT: number, now: number): boolean
	local car = self:_car(id)
	self:_settle(now)
	local state = car.state
	local taken = not car.go and untilT > self.t and (state == "Opening" or state == "Open" or state == "Closing")
	if taken then
		car.holds[key] = untilT
		if state == "Closing" then
			self:_reopen(car)
		elseif state == "Opening" then
			car.cut = false
		end
	end
	self:_settle(now)
	return taken
end

function Dispatch.unhold(self, id: string, key: any, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.holds[key] = nil
	self:_settle(now)
end

function Dispatch.holding(self, id: string, key: any): boolean
	local untilT = self:_car(id).holds[key]
	return untilT ~= nil and untilT > self.t
end

function Dispatch.overrule(self, id: string, now: number)
	local car = self:_car(id)
	self:_settle(now)
	car.holds = {}
	if car.state == "Opening" or car.state == "Open" or car.state == "Closing" then
		car.go = true
	end
	self:_settle(now)
end

-- ---------------------------------------------------------------- outputs

function Dispatch.lit(self, floor: string): boolean
	return self.lamps[self:_floor(floor)] ~= nil
end

function Dispatch.state(self, id: string): State
	local car = self:_car(id)
	local doors = DOORS[car.state]
	local moving = doors == "Opening" or doors == "Closing"
	local calls = {}
	for i, key in self.floors do
		if car.calls[i] then
			table.insert(calls, key)
		end
	end
	local held = (car.state == "Opening" or car.state == "Open") and (car.reserved or car.reopened
		or self:_holdEnd(car) ~= nil or (car.state == "Open" and self.t >= car.plainEnd))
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
		loading = car.state == "Landing",
		from = ride and self.floors[ride.from],
		to = ride and self.floors[ride.to],
		t0 = ride and ride.t0,
		duration = ride and ride.duration,
		doors = doors,
		doorT0 = if doors == "Closed" then nil else car.since,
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
