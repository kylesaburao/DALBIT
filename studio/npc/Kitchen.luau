--!strict
-- The kitchen's tickets (phase 6b1, docs/detail-notes/6b-design.md decisions 10, 11, 13, 45): what a table ordered,
-- from the rail to the table. Pure Luau, no Roblox API, so the offline tests drive it; the runtime (DalbitFood) walks
-- and animates, and passes the time in. Every step is a job in Service's one queue, taken by whoever may take it
-- (cfg.JobRoles: NPC staff now, a clocked-in player in 6c), so Kitchen never names who does what.
--
-- An order is a table's items by class (cfg.Classes: Drink, Banchan, Plate, Stew, MeatSet; the menu's items are
-- mapped to classes elsewhere). Its items are split into up to two tickets, the fast lane (classes with no cook step:
-- they go straight to the pass) and the cooked lane (through a cook first), so a drink never waits for the meat. The
-- tickets of one order are its batch; the order is done when the last of them is served.
--
-- The bars (cfg.Bar, decisions 19 and 24): an order from a place with a bar (spec.place in cfg.Bar.Places) sends what its
-- bar makes (cfg.Bar.Classes; every class at a place in cfg.Bar.All, the cart) to a third lane, the bar's, "Bar:<Place>"
-- (cfg.Bar.Prefix .. place): its ticket is made at the bar (a Plate job, a cooked class's cook and plate times long) and
-- carried to the seat (a Carry), both in the lane's zone, with no cook or lift stage; what the bar does not make keeps
-- the kitchen's lanes. Without cfg.Bar, or with no place, every ticket is the kitchen's.
--
-- The service lift (cfg.LiftRide, read only through Kitchen.ride): a floor with an entry is one whose trays ride the
-- service car from the kitchen. Its entry is the ride's seconds (the lower floor: a server there unloads the tray at the
-- pickup), or { Seconds = n, RideAlong = true } (decision 27: the server who loads the tray rides up with it and
-- carries it on; Kit sets no such floor). A ride-along ticket's Lift job is posted in cfg.RideZone, a main-floor servers' area, so a
-- server takes it rather than the pass (job.ride, for Staff's Riding); when its load ends (Kitchen.loaded) the ticket
-- remembers that server (t.rider) and its Carry is posted at once, already taken by the rider and waiting for the car's
-- report, so no other take sees it and the rider goes from the car to the table.
--
-- A ticket is {} with these fields (read them; only Kitchen changes them): id, batch, owner (the party's key, or the
-- player's), key (the table's), zone (the table's service area; a bar ticket's is its lane), lane (where it is made:
-- cfg.Zone, the kitchen, or a bar's lane), place (the order's, or nil), seat (the caller's, opaque: the seat it goes to),
-- floor (the table's floor, nil for the main floor), rideAlong (its floor's trays ride with a server, Kitchen.ride),
-- rider (the ride-along server, from its load on), isPlayer, priority (cfg.Priority.Player for a player's ticket,
-- else cfg.Priority.Party), items (class ->
-- count), cooks (it has a cook step), lift (it rides the service lift), payload (the caller's, opaque), state, born,
-- times (the milestones' times: released, cooked, plated, loaded, arrived, served).
--
-- A ticket's state is one of Kitchen.STATE's names (Kitchen.STATE.Ready == "Ready"; Kitchen.STATES lists them in
-- order). Compare t.state with Kitchen.STATE, never with Kit.Food.Kitchen or a literal.
--
-- The ticket's life, one job at a time (Service):
--   Held       over the table's soft cap: printed on the rail, not yet released to the cooks   (no job)
--   Rail       released, waiting for a cook                                                   (Cook, open)
--   Cooking    a cook has it                                                                  (Cook, taken)
--   Ready      cooked, or a fast ticket: waiting for the pass                                 (Plate, open)
--   Plating    the pass has it                                                                (Plate, taken)
--   Plated     the tray under the heat lamps                                                  (Carry, open; for a
--              lower-floor tray, Lift, open)
--   Loading    (lift floor) the pass or a runner is loading it into the service lift          (Lift, taken)
--   InLift     (lift floor) the car rides                                                     (none till the car has the
--              tray; from then Carry, waiting: posted as it boards, so a lower server walks to the pickup during the
--              ride and waits there for it; the car's report, or a timer, ends the ride. A ride-along tray's Carry is
--              posted as its load ends, already taken by its rider, who rides with it)
--   Arrived    (lower floor) at the lift's pickup on 150                                      (Carry, open)
--   Carried    a server has the Carry: walking to the pickup, or from it to the table         (Carry, taken)
--   Served     delivered: the ticket is gone
-- A Carry is posted once its tray is ready (under the lamps, or arrived on 150), or for a tray riding the service car
-- as it boards, marked waiting (job.waiting) until the car reports it at the pickup: its taker walks there and waits
-- (Staff's AtPickup). A job given back (its taker could not reach the place) is open again and the ticket is in the
-- state before.
--
-- The soft cap (decision 13): a table has at most cfg.OpenOrders orders released at once; a further order is Held on
-- the rail, with no refusal, and released as the table's earlier ones are served. A player's tickets are taken before
-- the NPCs' at every step, always (the job's priority) and head the rail (Kitchen.rail).
--
--   Kitchen.new(q, cfg)             -- an empty kitchen over the service queue q; cfg is Kit.Food.Kitchen
--   Kitchen.order(k, spec, now)     -- spec { owner, key, zone, floor?, items, isPlayer?, payload?, place?, seat?, destination?, bus? }:
--                                   -- destination identifies a tablet independently of the production lane. Its
--                                   -- bus reserves each ticket before release. Returns {} on admission failure.
--                                   -- prints the order's tickets (the fast lane's, the cooked lane's, the bar's),
--                                   -- returns them; they go to the rail at once unless the table is at its cap (then Held)
--   Kitchen.lane(cfg, place)        -- the bar lane of a place with a bar ("Bar:<Place>"), else nil
--   Kitchen.barMakes(cfg, place, class) -- whether the place's bar makes the class (its tickets go to Kitchen.lane)
--   Kitchen.served(k, spec, now)    -- an order already on the table (a warm-started party's): its trays as update
--                                   -- delivers them, served now, no job posted, nothing kept
--   Kitchen.ride(cfg, floor)        -- a floor's service-lift ride: its seconds and whether a server rides along
--                                   -- (cfg.LiftRide[floor], a number or { Seconds, RideAlong }); nil for no ride
--   Kitchen.loaded(k, id, now)      -- the runner's load has ended: the car takes the tray (InLift); update does this
--                                   -- itself when it sees the Lift job done. A ride-along ticket's Carry is posted
--                                   -- now, taken by the Lift's taker (t.rider) and waiting
--   Kitchen.boarded(k, id, now)     -- the service car has the tray on its rack: the ride timer starts again from now,
--                                   -- and its Carry is posted, waiting, so a lower server sets off for the pickup
--   Kitchen.arrive(k, id, now)      -- the service car reports the tray at the pickup on 150: Arrived, its Carry no
--                                   -- longer waiting (posted now if it was not). With no report the ride timer arrives
--                                   -- it after the floor's ride (Kitchen.ride) + cfg.LiftMargin
--   Kitchen.update(k, now)          -- moves the tickets on by their finished jobs and timers, releases Held orders;
--                                   -- returns the trays delivered since the last call: { { owner, key, ticket, batch,
--                                   -- isPlayer, items, payload, born, lift, lane, place, seat, times, complete } },
--                                   -- complete true for an order's last tray
--                                   -- (send a party its Served then). Call it every step. Its second result is the
--                                   -- tickets whose load into the car it saw end this call
--   Kitchen.claimPlate(k, key, taker, now) -- a guest of the house plates at the pass (6b2's chef, decision 74): takes
--                                   -- the Plate job of the oldest Ready ticket for the table key, as the pass would,
--                                   -- for taker, and marks the ticket chefPlate; the ticket, or nil when none is Ready.
--                                   -- The taker finishes it with Service.finish (update moves it on as any plate)
--   Kitchen.unclaim(k, t)           -- a claimed plate given back to the pass, unmarked
--   Kitchen.move(k, t, classes?, to, now) -- reserves before splitting or rekeying. to also has destination? and bus.
--                                   -- A finished Carry awaits update at its original destination.
--   Kitchen.split(k, t, classes, now) -- moving a place (brief 22 item 38): those classes of t become a ticket of their
--                                   -- own, in a batch of its own, at t's step (its job open, posted now; a riding
--                                   -- tray's arrives by the ride timer), with t's owner, table, seat, payload and
--                                   -- times; t keeps the rest. t itself when classes hold all of it, nil when none
--   Kitchen.canSplit(t, classes, filled) -- whether split may take those classes off t: false when t's trays are
--                                   -- already filled (filled) and the split would leave part of t behind, since the
--                                   -- filled trays hold all of t's items and would be laid at both tables; the whole
--                                   -- ticket (or none of it) always passes
--   Kitchen.rekey(k, t, to, now)    -- t goes to another table: to { key, seat, zone, floor?, place? } (its area and
--                                   -- floor as an order there would have them). A bar ticket keeps its lane's zone. A
--                                   -- new floor changes its lift ride only while its tray is not yet plated; after
--                                   -- that it is refused (false: the tray rides where it was going). A posted Carry
--                                   -- moves to the new zone in place, taken or open (its age and taker kept). The batch
--                                   -- follows when t was its only open ticket; else t takes a batch of its own at the new
--                                   -- table (as split gives one), so a batch's tickets always share its table. True when
--                                   -- moved
--   Kitchen.drop(k, owner, key?, id?)    -- removes the owner's tickets and their jobs (the party left or went on); with
--                                   -- key, only those at that table; id limits it to one ticket (a player's meal ending: the food orders they left
--                                   -- at another table when they moved their place are that table's, item 38). A batch
--                                   -- goes with its last ticket, so the table's open orders count only what is left
--   Kitchen.rail(k)                 -- the kitchen's tickets still on the rail (Held to Plating), in the order they will
--                                   -- be taken: those a worker has first, then a player's tickets, then oldest
--   Kitchen.lamps(k)                -- the kitchen's trays under the lamps (Plated), a player's first, then plated first
--   Kitchen.get(k, id)              -- a ticket by id, or nil
--   Kitchen.of(k, owner)            -- the owner's tickets, oldest first
--   Kitchen.openOrders(k, key)      -- the table's orders released and not yet served
--   Kitchen.counts(k)               -- { [state] = tickets in it }
--   Kitchen.partyOrder(cfg, size, rng) -- the items a party of size orders: per class cfg.PartyOrder
-- Mirror of studio/npc/Kitchen.luau in the project folder.
local Service = require("./Service")

local Kitchen = {}

export type Ticket = {
	id: number,
	batch: number,
	owner: any,
	key: any,
	zone: string,
	lane: string,
	place: string?,
	seat: any,
	destination: any,
	bar: boolean,
	barToken: number?,
	cancelBar: ((number) -> boolean)?,
	floor: string?,
	rideAlong: boolean?,
	rider: any?,
	isPlayer: boolean,
	priority: number,
	items: { [string]: number },
	cooks: boolean,
	lift: boolean,
	payload: any,
	state: string,
	born: number,
	times: { [string]: number },
	stage: string,
	job: Service.Job?,
	arriveAt: number?,
	cookTime: number?,
	plateTime: number,
	chefPlate: boolean?,
}
type Batch = { id: number, owner: any, key: any, released: boolean, open: number }
export type Kitchen = {
	q: Service.Queue,
	cfg: any,
	tickets: { Ticket },
	batches: { Batch },
	nextTicket: number,
	nextBatch: number,
}

local STATE_LIST =
	{ "Held", "Rail", "Cooking", "Ready", "Plating", "Plated", "Loading", "InLift", "Arrived", "Carried", "Served" }
local stateNames: { [string]: string } = {}
for _, name in STATE_LIST do
	stateNames[name] = name
end
Kitchen.STATES = table.freeze(STATE_LIST)
Kitchen.STATE = table.freeze(stateNames)

function Kitchen.new(q: Service.Queue, cfg): Kitchen
	return { q = q, cfg = cfg, tickets = {}, batches = {}, nextTicket = 1, nextBatch = 1 }
end

-- a new batch of the owner's at the table key, counting no tickets yet
local function newBatch(k: Kitchen, owner: any, key: any, released: boolean): Batch
	local batch = { id = k.nextBatch, owner = owner, key = key, released = released, open = 0 }
	k.nextBatch += 1
	table.insert(k.batches, batch)
	return batch
end

local function batchOf(k: Kitchen, id: number): Batch?
	for _, b in k.batches do
		if b.id == id then
			return b
		end
	end
	return nil
end

function Kitchen.get(k: Kitchen, id: number): Ticket?
	for _, t in k.tickets do
		if t.id == id then
			return t
		end
	end
	return nil
end

function Kitchen.of(k: Kitchen, owner: any): { Ticket }
	local out = {}
	for _, t in k.tickets do
		if t.owner == owner then
			table.insert(out, t)
		end
	end
	return out
end

function Kitchen.openOrders(k: Kitchen, key: any): number
	local n = 0
	for _, b in k.batches do
		if b.key == key and b.released then
			n += 1
		end
	end
	return n
end

local STAGE =
	table.freeze({ Held = "held", Cook = "cook", Plate = "plate", Lift = "lift", Ride = "ride", Carry = "carry" })

-- the ticket's state from its stage and whether a worker holds its job
local function stateOf(t: Ticket): string
	local taken = t.job ~= nil and t.job.staff ~= nil
	local stage = t.stage
	if stage == STAGE.Held then
		return Kitchen.STATE.Held
	elseif stage == STAGE.Cook then
		return if taken then Kitchen.STATE.Cooking else Kitchen.STATE.Rail
	elseif stage == STAGE.Plate then
		return if taken then Kitchen.STATE.Plating else Kitchen.STATE.Ready
	elseif stage == STAGE.Lift then
		return if taken then Kitchen.STATE.Loading else Kitchen.STATE.Plated
	elseif stage == STAGE.Ride then
		return Kitchen.STATE.InLift
	end
	-- carry
	if taken then
		return Kitchen.STATE.Carried
	end
	return if t.lift then Kitchen.STATE.Arrived else Kitchen.STATE.Plated
end

-- posts the job for the ticket's stage: a cook or a plate where it is made (its lane), a carry in its zone
local function post(k: Kitchen, t: Ticket, now: number)
	local kind, zone, duration
	if t.stage == STAGE.Cook then
		kind, zone, duration = Service.KIND.Cook, t.lane, t.cookTime
	elseif t.stage == STAGE.Plate then
		kind, zone, duration = Service.KIND.Plate, t.lane, t.plateTime
	elseif t.stage == STAGE.Lift then
		-- a ride-along tray is loaded by a server who rides with it, so its Lift is in the servers' area, not the pass's
		kind, zone =
			Service.KIND.Lift,
			if t.rideAlong then assert(k.cfg.RideZone, "Kitchen: a ride-along floor needs cfg.RideZone") else k.cfg.Zone
	else
		kind, zone = Service.KIND.Carry, t.zone
	end
	-- a Carry posted while its tray still rides waits for the car's report; a ride-along tray's is its rider's
	local opts: Service.PostOpts = {
		ticket = t.id,
		priority = t.priority,
		duration = duration,
		waiting = t.stage == STAGE.Ride or nil,
		ride = kind == Service.KIND.Lift and t.rideAlong or nil,
		taker = if kind == Service.KIND.Carry then t.rider else nil,
	}
	t.job = Service.post(k.q, kind, t.owner, zone, now, opts)
end

function Kitchen.ride(cfg, floor: string?): (number?, boolean)
	local entry: (number | { Seconds: number, RideAlong: boolean? })? = floor and cfg.LiftRide[floor]
	if type(entry) == "table" then
		return entry.Seconds, entry.RideAlong == true
	end
	return entry, false
end

local function release(k: Kitchen, b: Batch, now: number)
	b.released = true
	for _, t in k.tickets do
		if t.batch == b.id then
			t.stage = if t.cooks then STAGE.Cook else STAGE.Plate
			t.times.released = now
			post(k, t, now)
		end
	end
end

local function remove(k: Kitchen, t: Ticket)
	local i = table.find(k.tickets, t)
	if i then
		table.remove(k.tickets, i)
	end
	Service.dropTicket(k.q, t.id)
end

-- a served ticket as the tray update (and served) hands on
local function trayOf(t: Ticket, complete: boolean)
	return {
		owner = t.owner,
		key = t.key,
		ticket = t.id,
		batch = t.batch,
		isPlayer = t.isPlayer,
		items = t.items,
		payload = t.payload,
		born = t.born,
		lift = t.lift,
		lane = t.lane,
		place = t.place,
		seat = t.seat,
		destination = t.destination,
		bar = t.bar,
		barToken = t.barToken,
		cancelBar = t.cancelBar,
		times = t.times,
		complete = complete,
	}
end

type Bar = {
	Prefix: string,
	Places: { [string]: boolean },
	Classes: { [string]: boolean },
	All: { [string]: boolean }?,
}

function Kitchen.lane(cfg: { Bar: Bar? }, place: string?): string?
	local bar = cfg.Bar
	if bar == nil or place == nil or not bar.Places[place] then
		return nil
	end
	return bar.Prefix .. place
end

function Kitchen.barMakes(cfg: { Bar: Bar? }, place: string?, class: string): boolean
	local bar = cfg.Bar
	if not bar or not place or not Kitchen.lane(cfg, place) then
		return false
	end
	return (bar.All ~= nil and bar.All[place] == true) or bar.Classes[class] == true
end

type Bus = {
	reserveBar: ((any) -> number?)?,
	trimBar: ((any) -> ())?,
	cancelBar: ((number) -> boolean)?,
	commitBar: ((any) -> (boolean, boolean?))?,
	resetBars: (() -> ())?,
}

local function reserve(ticket: Ticket, bus: Bus?): boolean
	if not ticket.bar then
		return true
	end
	if
		bus == nil
		or bus.reserveBar == nil
		or bus.cancelBar == nil
		or bus.commitBar == nil
		or bus.resetBars == nil
		or bus.trimBar == nil
	then
		return false
	end
	ticket.destination = table.freeze(table.clone(ticket.destination))
	local ok, token = pcall(bus.reserveBar, ticket)
	if not ok then
		local say: (string) -> () = warn or print
		say("Kitchen: reservation failed for " .. tostring(ticket.key) .. ": " .. tostring(token))
		return false
	end
	ticket.cancelBar, ticket.barToken = bus.cancelBar, token
	return token ~= nil
end

local function cancel(ticket: Ticket)
	local token, releaseToken = ticket.barToken, ticket.cancelBar
	if token ~= nil and releaseToken ~= nil then
		releaseToken(token)
	end
end

export type OrderSpec = {
	owner: any,
	key: any,
	zone: string,
	floor: string?,
	items: { [string]: number },
	isPlayer: boolean?,
	payload: any,
	place: string?,
	seat: any,
	destination: any,
	bus: Bus?,
}

function Kitchen.order(k: Kitchen, spec: OrderSpec, now: number): { Ticket }
	local classes = k.cfg.Classes
	local barLane = Kitchen.lane(k.cfg, spec.place)
	local lanes = { cooked = {}, fast = {}, bar = {} }
	local any = false
	for class, n in spec.items do
		local c = classes[class]
		assert(c, "Kitchen.order: unknown class " .. tostring(class))
		assert(n > 0, "Kitchen.order: " .. class .. " count")
		local lane = if Kitchen.barMakes(k.cfg, spec.place, class) then "bar" elseif c.cook then "cooked" else "fast"
		lanes[lane][class] = n
		any = true
	end
	assert(any, "Kitchen.order: an empty order")
	local batch = newBatch(k, spec.owner, spec.key, false)
	local out: { Ticket } = {}
	for _, lane in { "fast", "cooked", "bar" } do
		local items = lanes[lane]
		if next(items) then
			-- a bar ticket is made at the bar and walked from it: no cook, no lift
			local bar = lane == "bar"
			local cookTime, plateTime = nil, 0
			for class in items do
				local c = classes[class]
				if c.cook and not bar then
					cookTime = math.max(cookTime or 0, c.cook)
				end
				-- at a bar that makes every class (cfg.Bar.All) a cooked class's make is its cook and its plate
				plateTime = math.max(plateTime, c.plate + (if bar then c.cook or 0 else 0))
			end
			local isPlayer = spec.isPlayer == true
			local t: Ticket = {
				id = k.nextTicket,
				batch = batch.id,
				owner = spec.owner,
				key = spec.key,
				zone = if bar then barLane :: string else spec.zone,
				lane = if bar then barLane :: string else k.cfg.Zone,
				place = spec.place,
				seat = spec.seat,
				destination = spec.destination,
				bar = spec.destination ~= nil,
				floor = spec.floor,
				isPlayer = isPlayer,
				priority = if isPlayer then k.cfg.Priority.Player else k.cfg.Priority.Party,
				items = table.clone(items),
				cooks = cookTime ~= nil,
				lift = not bar and Kitchen.ride(k.cfg, spec.floor) ~= nil,
				rideAlong = not bar and select(2, Kitchen.ride(k.cfg, spec.floor)) or nil,
				payload = spec.payload,
				state = Kitchen.STATE.Held,
				born = now,
				times = {},
				stage = STAGE.Held,
				job = nil,
				arriveAt = nil,
				cookTime = cookTime,
				plateTime = plateTime,
			}
			if not reserve(t, spec.bus) then
				for _, pending in out do
					cancel(pending)
				end
				table.remove(k.batches)
				return {}
			end
			k.nextTicket += 1
			batch.open += 1
			table.insert(out, t)
		end
	end
	for _, ticket in out do
		table.insert(k.tickets, ticket)
	end
	-- under the table's cap the order goes straight to the cooks and the pass; else it is Held for update to release
	if Kitchen.openOrders(k, spec.key) < k.cfg.OpenOrders then
		release(k, batch, now)
	end
	for _, t in out do
		t.state = stateOf(t)
	end
	return out
end

-- An order already on the table (a party warm-started part-way through its meal): its trays as update would deliver
-- them, served now, with no job posted and nothing left in the kitchen. The last tray is complete.
function Kitchen.served(k: Kitchen, spec: OrderSpec, now: number): { any }
	local out = Kitchen.order(k, spec, now)
	local trays = {}
	if #out == 0 then
		return trays
	end
	for i, t in out do
		remove(k, t)
		t.times.served = now
		t.state = Kitchen.STATE.Served
		table.insert(trays, trayOf(t, i == #out))
	end
	local b = batchOf(k, out[1].batch)
	if b then
		table.remove(k.batches, table.find(k.batches, b) :: number)
	end
	return trays
end

-- The runner has loaded the tray: the car takes it now, and rides for at most the floor's ride + cfg.LiftMargin.
-- Update calls it when it sees the Lift job done; the runtime may call it at the moment the load ends, and the tray's
-- Lift job is finished then if it is still open or taken. A ride-along ticket's Lift taker becomes its rider, and its
-- Carry is posted now, taken by the rider and waiting for the car. True when the ticket was waiting to be loaded.
function Kitchen.loaded(k: Kitchen, id: number, now: number): boolean
	local t = Kitchen.get(k, id)
	if not t or t.stage ~= STAGE.Lift then
		return false
	end
	local rider = if t.rideAlong and t.job then t.job.staff else nil
	if t.job and not t.job.done then
		Service.finish(k.q, t.job)
	end
	t.times.loaded = now
	t.stage = STAGE.Ride
	t.job = nil
	t.rider = rider
	t.arriveAt = now + (Kitchen.ride(k.cfg, t.floor) :: number) + k.cfg.LiftMargin
	if rider ~= nil then
		post(k, t, now)
	end
	t.state = stateOf(t)
	return true
end

-- The service car took the tray only now (it had to come for it): the ride is timed from here, and the tray's Carry is
-- posted, waiting, so a lower server walks to the pickup during the ride. True when riding.
function Kitchen.boarded(k: Kitchen, id: number, now: number): boolean
	local t = Kitchen.get(k, id)
	if not t or t.stage ~= STAGE.Ride then
		return false
	end
	t.arriveAt = now + (Kitchen.ride(k.cfg, t.floor) :: number) + k.cfg.LiftMargin
	if not t.job then
		post(k, t, now)
	end
	return true
end

-- The service car reports the tray at its pickup: the ticket is Arrived and its Carry no longer waits (posted now if
-- the car never said it boarded). The ride timer does the same when no report comes in time. True when the ticket was
-- riding.
function Kitchen.arrive(k: Kitchen, id: number, now: number): boolean
	local t = Kitchen.get(k, id)
	if not t or t.stage ~= STAGE.Ride then
		return false
	end
	t.times.arrived = now
	t.stage = STAGE.Carry
	local job = t.job
	if job and not job.done and table.find(k.q.jobs, job) then
		job.waiting = nil
	else
		post(k, t, now)
	end
	t.state = stateOf(t)
	return true
end

function Kitchen.update(k: Kitchen, now: number): ({ any }, { Ticket })
	local delivered, loaded = {}, {}
	local q = k.q
	for _, t in table.clone(k.tickets) do
		local job = t.job
		if t.stage ~= STAGE.Held and job and not job.done and not table.find(q.jobs, job) then
			post(k, t, now) -- its job was lost from the queue: raised again
		elseif (t.stage == STAGE.Carry or t.stage == STAGE.Ride) and job and job.done then
			-- served (a taker that did not wait for the car serves it all the same)
			t.times.served = now
			t.state = Kitchen.STATE.Served
			remove(k, t)
			-- a ticket whose batch is gone has nothing of its order left to wait for: its tray is the last
			local b = batchOf(k, t.batch)
			local complete = true
			if b ~= nil then
				b.open -= 1
				complete = b.open == 0
				if complete then
					table.remove(k.batches, table.find(k.batches, b) :: number)
				end
			end
			table.insert(delivered, trayOf(t, complete))
		elseif t.stage == STAGE.Cook and job and job.done then
			t.times.cooked = now
			t.stage = STAGE.Plate
			post(k, t, now)
		elseif t.stage == STAGE.Plate and job and job.done then
			t.times.plated = now
			t.stage = if t.lift then STAGE.Lift else STAGE.Carry
			post(k, t, now)
		elseif t.stage == STAGE.Lift and job and job.done then
			Kitchen.loaded(k, t.id, now)
			table.insert(loaded, t)
		elseif t.stage == STAGE.Ride and now >= (t.arriveAt :: number) then
			Kitchen.arrive(k, t.id, now)
		end
	end
	-- the soft cap: a table's held orders are released, oldest first, while it has fewer than cfg.OpenOrders open
	for _, b in table.clone(k.batches) do
		if not b.released and Kitchen.openOrders(k, b.key) < k.cfg.OpenOrders then
			release(k, b, now)
		end
	end
	for _, t in k.tickets do
		t.state = stateOf(t)
	end
	return delivered, loaded
end

function Kitchen.claimPlate(k: Kitchen, key: any, taker: any, now: number): Ticket?
	local byJob = {}
	for _, t in k.tickets do
		if t.key == key and t.stage == STAGE.Plate and t.job then
			byJob[t.job] = t
		end
	end
	local job = Service.take(k.q, taker, { [k.cfg.Zone] = true }, now, function(j)
		return byJob[j] == nil
	end)
	local t = job and byJob[job]
	if not t then
		return nil
	end
	t.chefPlate = true
	t.state = stateOf(t)
	return t
end

function Kitchen.unclaim(k: Kitchen, t: Ticket)
	if t.job and not t.job.done and t.job.staff ~= nil then
		Service.giveBack(k.q, t.job.staff)
	end
	t.chefPlate = nil
	t.state = stateOf(t)
end

function Kitchen.canSplit(t: Ticket, classes: { [string]: number }, filled: boolean): boolean
	if not filled then
		return true
	end
	for class in t.items do
		if not classes[class] then
			return false
		end
	end
	return true
end

local function partition(t: Ticket, classes: { [string]: number })
	local moved, left = {}, {}
	for class, n in t.items do
		if classes[class] then
			moved[class] = n
		else
			left[class] = n
		end
	end
	return moved, left
end

local function split(
	k: Kitchen,
	t: Ticket,
	moved: { [string]: number },
	left: { [string]: number },
	now: number
): Ticket?
	if next(moved) == nil then
		return nil
	elseif next(left) == nil then
		return t
	end
	local function times(items): (number?, number)
		local cookTime, plateTime = nil, 0
		local bar = t.lane ~= k.cfg.Zone
		for class in items do
			local c = k.cfg.Classes[class]
			if c.cook and not bar then
				cookTime = math.max(cookTime or 0, c.cook)
			end
			plateTime = math.max(plateTime, c.plate + (if bar then c.cook or 0 else 0))
		end
		return cookTime, plateTime
	end
	local old = batchOf(k, t.batch)
	local batch = newBatch(k, t.owner, t.key, old == nil or old.released)
	batch.open = 1
	local cookTime, plateTime = times(moved)
	local n: Ticket = table.clone(t)
	n.id, n.batch, n.items, n.times = k.nextTicket, batch.id, moved, table.clone(t.times)
	n.cooks, n.cookTime, n.plateTime = cookTime ~= nil, cookTime, plateTime
	n.job, n.rider, n.chefPlate = nil, nil, nil
	k.nextTicket += 1
	-- a part with no cook step leaves the line for the pass
	if n.stage == STAGE.Cook and not n.cooks then
		n.stage = STAGE.Plate
	end
	t.items = left
	t.cookTime, t.plateTime = times(left)
	t.cooks = t.cookTime ~= nil
	table.insert(k.tickets, n)
	-- its own job at its step: none while held, and a riding part's Carry comes with its arrival (update's ride timer)
	if n.stage ~= STAGE.Held and n.stage ~= STAGE.Ride then
		post(k, n, now)
	end
	n.state = stateOf(n)
	t.state = stateOf(t)
	return n
end

function Kitchen.split(k: Kitchen, t: Ticket, classes: { [string]: number }, now: number): Ticket?
	if t.bar then
		return nil
	end
	local moved, left = partition(t, classes)
	return split(k, t, moved, left, now)
end

export type Target = {
	key: string,
	seat: any,
	zone: string,
	floor: string?,
	place: string?,
	destination: any?,
	bus: Bus?,
}

local function canRekey(k: Kitchen, t: Ticket, to: Target): boolean
	local job = t.job
	if job ~= nil and job.kind == Service.KIND.Carry and job.done then
		return false
	end
	return t.lane ~= k.cfg.Zone
		or to.floor == t.floor
		or t.stage == STAGE.Held
		or t.stage == STAGE.Cook
		or t.stage == STAGE.Plate
end

local function rekey(k: Kitchen, t: Ticket, to: Target)
	local bar = t.lane ~= k.cfg.Zone
	local floor = if bar then t.floor else to.floor
	if floor ~= t.floor then
		local seconds, rideAlong = Kitchen.ride(k.cfg, floor)
		t.floor, t.lift, t.rideAlong = floor, seconds ~= nil, rideAlong or nil
	end
	t.key, t.seat, t.place = to.key, to.seat, to.place
	if not bar then
		t.zone = to.zone
	end
	local job = t.job
	if job and job.kind == Service.KIND.Carry and not job.done then
		job.zone = t.zone
	end
	local b = batchOf(k, t.batch)
	if b ~= nil then
		local all = true
		for _, other in k.tickets do
			if other.batch == b.id and other.key ~= to.key then
				all = false
				break
			end
		end
		if all then
			b.key = to.key
		else
			-- another of its tickets stays: t's order at the new table is a batch of its own
			b.open -= 1
			local own = newBatch(k, t.owner, to.key, b.released)
			own.open = 1
			t.batch = own.id
		end
	end
end

function Kitchen.rekey(k: Kitchen, t: Ticket, to: Target, _now: number): boolean
	if t.bar or to.destination ~= nil or not canRekey(k, t, to) then
		return false
	end
	rekey(k, t, to)
	return true
end

-- No mutation of the active ticket, its jobs or its reservation until the entire move can succeed.
function Kitchen.move(k: Kitchen, t: Ticket, classes: { [string]: number }?, to: Target, now: number): Ticket?
	if Kitchen.get(k, t.id) ~= t or not canRekey(k, t, to) then
		return nil
	end
	local items, left = t.items, {}
	if classes ~= nil then
		items, left = partition(t, classes)
	end
	if next(items) == nil then
		return nil
	end
	local partial = next(left) ~= nil
	local trim = if to.bus ~= nil then to.bus.trimBar else nil
	if partial and t.bar and trim == nil then
		return nil
	end
	local preview = table.clone(t)
	preview.id = if partial then k.nextTicket else t.id
	preview.items, preview.key, preview.seat, preview.place = items, to.key, to.seat, to.place
	preview.destination, preview.bar = to.destination, to.destination ~= nil
	preview.barToken, preview.cancelBar = nil, nil
	if not reserve(preview, to.bus) then
		return nil
	end
	local moving = t
	if partial then
		moving = assert(split(k, t, items, left, now), "Kitchen.move: a nonempty split must yield a ticket")
		if t.bar and trim ~= nil then
			trim(t)
		end
	else
		cancel(t)
	end
	rekey(k, moving, to)
	moving.destination, moving.bar = preview.destination, preview.bar
	moving.barToken, moving.cancelBar = preview.barToken, preview.cancelBar
	return moving
end

function Kitchen.drop(k: Kitchen, owner: any, key: any?, id: number?)
	for i = #k.tickets, 1, -1 do
		local t = k.tickets[i]
		if t.owner == owner and (key == nil or t.key == key) and (id == nil or t.id == id) then
			cancel(t)
			remove(k, t)
			local b = batchOf(k, t.batch)
			if b ~= nil then
				b.open -= 1
			end
		end
	end
	for i = #k.batches, 1, -1 do
		local b = k.batches[i]
		if b.owner == owner and ((key == nil and id == nil) or b.open <= 0) then
			table.remove(k.batches, i)
		end
	end
end

local ON_RAIL = table.freeze({ Held = true, Rail = true, Cooking = true, Ready = true, Plating = true })

function Kitchen.rail(k: Kitchen): { Ticket }
	local out = {}
	for _, t in k.tickets do
		if ON_RAIL[t.state] and t.lane == k.cfg.Zone then
			table.insert(out, t)
		end
	end
	table.sort(out, function(a, b)
		local ta, tb =
			a.state == Kitchen.STATE.Cooking or a.state == Kitchen.STATE.Plating,
			b.state == Kitchen.STATE.Cooking or b.state == Kitchen.STATE.Plating
		if ta ~= tb then
			return ta
		end
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		return a.id < b.id
	end)
	return out
end

function Kitchen.lamps(k: Kitchen): { Ticket }
	local out = {}
	for _, t in k.tickets do
		if t.state == Kitchen.STATE.Plated and t.lane == k.cfg.Zone then
			table.insert(out, t)
		end
	end
	table.sort(out, function(a, b)
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		local pa, pb = a.times.plated or 0, b.times.plated or 0
		if pa ~= pb then
			return pa < pb
		end
		return a.id < b.id
	end)
	return out
end

function Kitchen.counts(k: Kitchen): { [string]: number }
	local out = {}
	for _, state in Kitchen.STATES do
		out[state] = 0
	end
	for _, t in k.tickets do
		out[t.state] += 1
	end
	return out
end

-- a party of size's items: each class in cfg.PartyOrder is ordered with its chance, perGuest of them per guest
-- (rounded up, at least one); a party that orders nothing orders the likeliest class once
function Kitchen.partyOrder(
	cfg: { PartyOrder: { [string]: { chance: number, perGuest: number } } },
	size: number,
	rng: { NextNumber: (any) -> number }
): { [string]: number }
	local names = {}
	for class in cfg.PartyOrder do
		table.insert(names, class)
	end
	table.sort(names) -- a fixed order, so the same rng draws give the same order on every run
	local items, likeliest = {}, nil
	for _, class in names do
		local p = cfg.PartyOrder[class]
		if rng:NextNumber() < p.chance then
			items[class] = math.max(1, math.ceil(p.perGuest * size))
		end
		if likeliest == nil or p.chance > cfg.PartyOrder[likeliest].chance then
			likeliest = class
		end
	end
	if next(items) == nil and likeliest then
		items[likeliest] = 1
	end
	return items
end

return Kitchen
