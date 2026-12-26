--!strict
-- The house life's food (phase 6b1; 6b3-L, the Life split): a seated party's order to the kitchen (Kitchen.partyOrder,
-- on the one service queue), a player's order, ticket move and CHECK (FoodBus.order, move, bill, filled at start), where
-- an order from a seat goes (its seat group, area, floor, ride-along and bar lane), the pass's delivered trays
-- (FoodBus.Delivered; an order's last sends its party Served), the service car's loads and unloads, the seated parties'
-- grilling (FoodBus.npcGrill), and the parked folder a clocked-in player's NPC waits in (LifeClock fills StaffBus).
--
-- Its functions sit on the module's table, read as Food.x by the Life modules that require it:
--   Food.FOOD                     -- Kit.Food.Kitchen
--   Food.served, Food.refresh()   -- live Carry zones, refreshed on post changes and before taking orders
--   Food.postEmpty(machine)       -- recovery exhausted: cancel tickets still needing the lost coverage
--   Food.foodSpec(p), Food.orderFood(p, now) -- a seated party's order (keyed by its grill, its tablet's place or its
--                                 -- table; no raw meat without a grill; its drinks the bar's at a bar place), sent
--   Food.barPlace(place)          -- a place whose bar lane a bartender covers (Kitchen.lane), else nil
--   Food.seatGroup(seat, g)       -- a one-seat table for a seat (a bar ticket's walk, a seat in no seat group)
--   Food.orderAt(seat?, specPlace, destination?) -- where an order or a CHECK from a seat goes: group, area, floor, rides, bar place;
--                                 -- none on a closed floor (Food.closed), so a player's order, move and CHECK refuse
--   Food.openAt(surface, pivot, size, servicePlace?) -- seatless walk shared with LifeJobs
--   Food.closed(floor)            -- whether floor is one the lifts do not serve (Kit.Lifts.isClosed): no order there
--   Food.deliver(tray, now, warm), Food.kitchenStep(now) -- the pass's trays to the food runtime (FoodBus.Delivered:
--                                 -- carried = true for a ticket a server set down on its trays, nothing when none was
--                                 -- laid, as before for one with no trays; TrayCarry.finish); the kitchen's step
--                                 -- (Kitchen.update, S.ticketGroup kept to the kitchen's tickets (TicketGroups), a
--                                 -- warm party's meal laid, the service car's rack with the tickets' visible trays,
--                                 -- TrayCarry's sets)
--   Food.resetTrays()             -- a new Building (its ticket ids start again) or the house going: every server's
--                                 -- and player's (S.staffBook's) hand emptied, every set on the service car's rack released from it
--                                 -- (ServiceLift.release) and every set destroyed (TrayCarry.reset), the car's loads
--                                 -- and unloads forgotten; warned with the counts when there was any
--   Food.grillStep()              -- the seated parties at a grill grill: a guest gestures each act (Kit.Npc.GrillAnim)
--   Food.doorOf(r), Food.freshMachine(r) -- a server's service door on its post's floor; a new Staff machine for it
--   Food.init()                   -- at start: FoodBus.order, move and bill; the parked folder
--   Food.teardown()               -- the parked folder goes with the house
-- Kit values: Kit.Food.Kitchen (PartyOrder, Zone, RideZone, Bar), Kit.Food.Table.HelpChance, Kit.Npc (Staff,
-- Priority.Bill, GrillAnim, GrillActTime, SpotReach, Tick).
-- Mirror of studio/npc/LifeFood.luau in the project folder.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local WorkerShift = require("./WorkerShift")
local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeGeo = require("./LifeGeo")
local LifeLinks = require("./LifeLinks")
local LifePlaces = require("./LifePlaces")
local LifeBodies = require("./LifeBodies")
local TrayCarry = require("./TrayCarry")
local TableJobs = require("./TableJobs")
local FoodBus = require("./FoodBus")
local Coverage = require("./KitchenCoverage")
local TicketGroups = require("./TicketGroups")
local StaffSites = require("./StaffSites")

local Kit, Machine, Service, Staff, HouseRules, Kitchen = D.Kit, D.Machine, D.Service, D.Staff, D.HouseRules, D.Kitchen
local C = Kit.Npc
local MAIN, LOWER = Kit.Lifts.MAIN, Kit.Lifts.LOWER
local State, Event = N.State, N.Event
local planOf = LifeGeo.planOf
local POSTS, PICKUPS = LifePlaces.POSTS, LifePlaces.PICKUPS
local overlay = LifeBodies.overlay

-- a party (Machine's record), a server and a ticket: loose records the party, staff and kitchen modules make
type Party = any
type Staffer = any

local Food = {}
Food.FOOD = Kit.Food.Kitchen

local MODULE = "LifeFood: "

local coverage = Coverage.new()
local served = coverage[N.Job.Carry]
Food.served = served

local function active(r: Staffer): boolean
	if r.retired == true then
		local holder = D.StaffBus.holder(S.staffBook, r)
		return holder ~= nil and holder.Parent == Players
	end
	return WorkerShift.ready(S, r)
end

function Food.refresh()
	Coverage.refresh(coverage, S.servers, C, active)
end

local function notifyLost(ticket: any)
	local player, notify = ticket.owner, FoodBus.cancelled
	if typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players and notify ~= nil then
		notify(player)
	end
end

function Food.postEmpty(machine: any)
	Food.refresh()
	Coverage.cancelLost(coverage, S.kitchen, machine, C, notifyLost)
end

-- a seated party's order (Kitchen.partyOrder), keyed by its grill (FoodBus.keyOf), its tablet's place
-- (FoodBus.placeOf) or its table; no raw meat where there is no grill (decision 30), a drink each instead when that
-- leaves nothing; at a place with a bar its drinks are the bar's (Food.barPlace). Nil when it is not seated in an area
-- or its food would ride to a closed floor (Food.closed)
function Food.foodSpec(p: Party): any
	local g = p.group
	if not g or not p.area or Food.closed(LifePlaces.foodFloor(g)) then
		return nil
	end
	local seat = g.seats[1]
	local keyOf, placeOf, destinationFor = FoodBus.keyOf, FoodBus.placeOf, FoodBus.destinationFor
	p.grillKey = if keyOf ~= nil then keyOf(seat) else nil
	local placeKey, place, destination = nil, nil, nil
	if placeOf ~= nil then
		placeKey, place = placeOf(seat)
	end
	if p.grillKey == nil and placeKey ~= nil then
		destination = if destinationFor ~= nil then destinationFor(placeKey, seat) else nil
		if destination == nil then
			return nil
		end
	end
	local items = Kitchen.partyOrder(Food.FOOD, p.size, S.rng)
	if not p.grillKey then
		items.MeatSet = nil
		if next(items) == nil then
			items.Drink = math.ceil(Food.FOOD.PartyOrder.Drink.perGuest * p.size)
		end
	end
	return {
		owner = p,
		seat = if destination ~= nil then seat else nil,
		destination = destination,
		bus = FoodBus,
		key = p.grillKey or placeKey or g.key,
		zone = p.area,
		floor = LifePlaces.foodFloor(g),
		items = items,
		place = Food.barPlace(place),
	}
end

-- a seated party's order to the kitchen
function Food.orderFood(p: Party, now: number)
	Food.refresh()
	p.pendingFood = Food.foodSpec(p)
	Coverage.resume(coverage, S.kitchen, p, now)
end

-- a place whose bar lane a bartender covers (Kitchen.lane), else nil: an order's place as Kitchen.order takes it, so a
-- bar with nobody on its lane sends its drinks the kitchen's way
function Food.barPlace(place: any): any
	local lane = Kitchen.lane(Food.FOOD, place)
	return if lane and served[lane] then place else nil
end

-- a bar ticket's walk: to the seat it was ordered from, in its table's venue when it has one
function Food.seatGroup(seat: any, g: any): any
	return {
		seats = { seat },
		centre = seat.Position,
		venue = g and g.venue,
		zone = g and g.zone,
		key = if g then g.key else seat:GetFullName(),
	}
end

-- whether the house takes no order whose food rides the service lift to floor (Kit.Lifts.isClosed: the lifts do not
-- serve it)
function Food.closed(floor: string?): boolean
	return floor ~= nil and Kit.Lifts.isClosed(floor)
end

local function ridesTo(floor: string?): boolean
	return select(2, Kitchen.ride(Food.FOOD, floor)) and served[Food.FOOD.RideZone] == true
end

-- A top has its own walk, including when another table in its group has seats.
function Food.openAt(
	key: string,
	pivot: CFrame,
	size: Vector3,
	servicePlace: string?
): (any, string?, string?, boolean, string?)
	local c, right, look = pivot.Position, pivot.RightVector, pivot.LookVector
	local zone, venue, level = TableJobs.service(S.groups, c, servicePlace, LifeGeo.floorAt, Food.closed)
	if level == nil or zone == nil then
		return nil, nil, level, false, "no service area on an open floor"
	end
	local _, y = planOf(c)
	local area = HouseRules.area(zone, y, C)
	local stands = {}
	for _, p in
		TableJobs.standPoints(
			{ x = c.X, y = c.Y, z = c.Z },
			{ x = right.X, z = right.Z },
			{ x = look.X, z = look.Z },
			size.X / 2,
			size.Z / 2,
			C.ServeGap
		)
	do
		local point = LifeGeo.snap(Vector3.new(p.x, p.y, p.z))
		if LifeGeo.floorAt(point) == level then
			table.insert(stands, point)
		end
	end
	if #stands == 0 then
		return nil, nil, nil, false, "no stand on its floor"
	end
	local group = {
		seats = {},
		stands = stands,
		centre = Vector3.new(c.X, stands[1].Y, c.Z),
		venue = venue,
		zone = zone,
		key = key,
	}
	local floor = if level == MAIN then nil else level
	return group, area, floor, ridesTo(floor), nil
end

-- Bind seat and standing routes to the same live surface generation.
function Food.orderAt(
	seat: Seat?,
	specPlace: string?,
	destination: FoodBus.Destination?
): (any, string?, string?, boolean, string?)
	if destination ~= nil then
		local current = FoodBus.current
		if current == nil or not current(destination) or destination.seat ~= seat or destination.place ~= specPlace then
			return nil, nil, nil, false, nil
		end
		if seat == nil then
			if not destination.tablet or destination.size.X <= 0 or destination.size.Z <= 0 then
				return nil, nil, nil, false, nil
			end
			local group, area, floor, rides =
				Food.openAt(destination.surface, destination.pivot, destination.size, specPlace)
			return group, area, floor, rides, Food.barPlace(specPlace)
		end
	end
	if seat == nil then
		return nil, nil, nil, false, nil
	end
	local g = nil
	for _, group in S.groups do
		if table.find(group.seats, seat) then
			g = group
			break
		end
	end
	local area = specPlace
	if g ~= nil then
		local _, y = planOf(g.centre)
		area = HouseRules.area(g.zone, y, C)
	else
		g = Food.seatGroup(seat, nil)
	end
	local floor = LifePlaces.foodFloor(g)
	if Food.closed(floor) then
		return nil, nil, floor, false, nil
	end
	return g, area, floor, ridesTo(floor), Food.barPlace(specPlace)
end

local function walk(ticket: any, group: any): any
	if ticket.seat == nil or (ticket.lane == Food.FOOD.Zone and not ticket.bar) then
		return group
	end
	return Food.seatGroup(ticket.seat, group)
end

local function matches(key: string, seat: Seat?, destination: FoodBus.Destination?): boolean
	if destination ~= nil then
		return destination.key == key
	end
	local keyOf = FoodBus.keyOf
	return seat ~= nil and keyOf ~= nil and keyOf(seat) == key
end

-- a player's order (FoodBus.order): the seat's table, its area and floor, and the place's bar lane (Food.barPlace) for
-- what its bar makes; nil when a ticket would have nobody to carry it (no server covers the table, the floor is not
-- one a server rides to with the tray (Kitchen.ride) from an area some server covers (Kit.Food.Kitchen.RideZone), and
-- the bar does not make it all)
local function order(spec: any): { any }?
	Food.refresh()
	local g, area, floor, rides, place = Food.orderAt(spec.seat, spec.place, spec.destination)
	if g == nil or not matches(spec.key, spec.seat, spec.destination) then
		return nil
	end
	if not Coverage.accepts(coverage, Food.FOOD, spec.items, place, area, floor) then
		return nil
	end
	local tickets = Kitchen.order(S.kitchen, {
		owner = spec.owner,
		key = spec.key,
		zone = area or Kitchen.lane(Food.FOOD, place) or (rides and Food.FOOD.RideZone),
		floor = floor,
		items = spec.items,
		isPlayer = true,
		payload = spec.payload,
		place = place,
		seat = spec.seat,
		destination = spec.destination,
		bus = FoodBus,
	}, os.clock())
	for _, t in tickets do
		S.ticketGroup[t.id] = walk(t, g)
	end
	return if #tickets > 0 then tickets else nil
end

-- a player's ticket going to another table (FoodBus.move, brief 22 item 38): `classes` of it split off first (all of it
-- when nil), then re-keyed to the seat's table as an order there would be (Food.orderAt), its Carry's walk to that
-- table; a server already walking the tray turns for the new table. The moved ticket, or nil when it stays (none of
-- those classes, a part of a ticket whose trays are filled, a plated tray for another floor, or a move across a staff site's edge, StaffSites.mayMove: nothing
-- moves between the park and the restaurant, whoever would carry it; moves between the house's floors are as they were)
local function move(
	t: any,
	classes: { [string]: number }?,
	key: string,
	seat: Seat?,
	specPlace: string?,
	destination: FoodBus.Destination?
): any
	Food.refresh()
	local g, area, floor, rides, place = Food.orderAt(seat, specPlace, destination)
	local current = FoodBus.current
	if t.bar and (current == nil or not current(t.destination)) then
		return nil
	end
	if g == nil or not matches(key, seat, destination) or not StaffSites.mayMove(LifeGeo.SITES, t.floor, floor) then
		return nil
	end
	local now = os.clock()
	local set = S.trays[t.id]
	if set ~= nil and set.laid then
		return nil -- TrayCarry has begun set-down, even if the worker has not finished the Carry yet.
	end
	local filled = set ~= nil and #set.trays > 0
	if classes ~= nil and not Kitchen.canSplit(t, classes, filled) then
		return nil -- its filled trays hold all of its items: they go out on this ticket only
	end
	local zone = area or Kitchen.lane(Food.FOOD, place) or (if rides then Food.FOOD.RideZone else nil)
	if
		zone == nil
		or not served[if t.lane ~= Food.FOOD.Zone then t.lane elseif rides then Food.FOOD.RideZone else zone]
	then
		return nil
	end
	local moving = Kitchen.move(
		S.kitchen,
		t,
		classes,
		{ key = key, seat = seat, zone = zone, floor = floor, place = place, destination = destination, bus = FoodBus },
		now
	)
	if moving == nil then
		return nil
	end
	S.ticketGroup[moving.id] = walk(moving, g)
	local job = moving.job
	if job and job.kind == N.Job.Carry then
		for _, s in S.servers do
			if s.m.state == N.Server.ToTable and table.find(s.m.carry, job) then
				s.since = nil -- its walk is planned again, to the new table
			end
		end
	end
	return moving
end

-- a player's CHECK (FoodBus.bill): a server brings it to the seat's table (Food.orderAt, by the seat's place from
-- FoodBus.placeOf), a Bill job above every other job (Kit.Npc.Priority.Bill: a server walking to a lesser job or back to
-- its post turns for it; its act presents the check). Posted in the table's area where a server covers it; else, on a
-- ride-along floor (Kitchen.ride) whose ride-along area some server covers, in Kit.Food.Kitchen.RideZone with the floor
-- to ride to (job.ride: its taker rides the service car up first, Staff's Riding). False where nobody can bring it
local function bill(seat: Seat?, destination: FoodBus.Destination?): boolean
	Food.refresh()
	local placeOf = FoodBus.placeOf
	local specPlace = if destination ~= nil
		then destination.place
		elseif seat ~= nil and placeOf ~= nil then select(2, placeOf(seat))
		else nil
	local g, area, floor, rides = Food.orderAt(seat, specPlace, destination)
	local zone = if area and served[area] then area elseif rides then Food.FOOD.RideZone else nil
	if g == nil or zone == nil then
		return false
	end
	local key = N.Key.Bill .. g.key
	S.visitGroup[key] = g
	Service.drop(S.q, key)
	Service.post(
		S.q,
		N.Job.Bill,
		key,
		zone,
		os.clock(),
		{ priority = C.Priority.Bill, ride = if zone ~= area then floor else nil }
	)
	return true
end

-- the kitchen's pass: delivered trays to the food runtime (a party record does not cross the event), an order's last
-- tray sends its party Served; loads that ended go into the service lift's car where there is one. A ticket a server
-- carried on its trays (TrayCarry.finish) fires Delivered with carried = true when some tray was set down (the food
-- side laid it then), and fires nothing when none was; one with no trays fires as before
function Food.deliver(tray: any, now: number, warm: boolean)
	local owner = tray.owner
	S.ticketGroup[tray.ticket] = nil
	local delivery = TrayCarry.finish(S.trays, tray.ticket, S.trayOps)
	if tray.bar then
		local laid, lost = FoodBus.finishBar(tray, delivery ~= TrayCarry.DELIVERY.None)
		if lost then
			notifyLost(tray)
		end
		if not laid then
			return
		end
	elseif delivery == TrayCarry.DELIVERY.None then
		return
	end
	if S.partySet[owner] then
		owner.fed = true
		if tray.complete and not warm then
			Machine.handle(owner, Event.Served, now, C, S.rng)
		end
	end
	local out = table.clone(tray)
	out.cancelBar = nil
	local ownerKind = typeof(owner)
	out.owner = if ownerKind == "Instance" then owner else nil
	out.carried = if delivery == TrayCarry.DELIVERY.Carried then true else nil
	FoodBus.Delivered:Fire(out)
end

-- the rack model taken off the service car when it is aboard (ServiceLift.aboard; ServiceLift.release unparents it):
-- whether it was released, and whether it is still aboard (a failed check or release, warned: it counts as aboard, so
-- no server grips a tray the car still holds)
local function release(lift: any, model: any): (boolean, boolean)
	local ok, aboard = pcall(lift.aboard, model)
	if ok and aboard ~= true then
		return false, false
	end
	local why = aboard
	if ok then
		local done, took = pcall(lift.release, model)
		if done and took == true then
			return true, false
		end
		why = took
	end
	warn(MODULE .. "a tray could not be taken off the service car: " .. tostring(why))
	return false, true
end

function Food.resetTrays()
	local reset = FoodBus.resetBars
	if reset ~= nil then
		local notified = {}
		for _, ticket in S.kitchen.tickets do
			if ticket.bar and ticket.isPlayer and not notified[ticket.owner] then
				notified[ticket.owner] = true
				notifyLost(ticket)
			end
		end
		reset()
	end
	local lift = LifeLinks.liftCar()
	local function released(model: any): boolean
		return lift ~= nil and (release(lift, model))
	end
	local hands = {}
	for _, s in S.servers do
		if s.trayHand ~= nil then
			table.insert(hands, s.trayHand)
		end
	end
	-- the players' hands too (StaffBus.carry's), so none keeps a set whose ticket id the next Building gives again
	if S.staffBook ~= nil then
		for _, holder in S.staffBook.hands do
			table.insert(hands, holder.hand)
		end
	end
	local counts = TrayCarry.reset(S.trays, hands, released, S.trayOps)
	-- an aboard tray whose ticket was delivered already has left the book: released and destroyed here
	local orphans = 0
	for _, model in S.aboard do
		if released(model) then
			S.trayOps.destroy(model)
			orphans += 1
		end
	end
	local loads, unloads = 0, 0
	for _ in S.toLoad do
		loads += 1
	end
	for _ in S.toUnload do
		unloads += 1
	end
	table.clear(S.toLoad)
	table.clear(S.rideLoad)
	table.clear(S.aboard)
	table.clear(S.toUnload)
	if counts.sets + counts.held + orphans + loads + unloads > 0 then
		warn(
			string.format(
				"%strays reset: %d sets destroyed, %d out of hands, %d off the service car (%d orphans), %d loads, %d unloads",
				MODULE,
				counts.sets,
				counts.held,
				counts.released + orphans,
				orphans,
				loads,
				unloads
			)
		)
	end
end

function Food.kitchenStep(now: number)
	for _, party in S.parties do
		if party.pendingFood then
			Coverage.resume(coverage, S.kitchen, party, now)
		end
	end
	local delivered, loaded = Kitchen.update(S.kitchen, now)
	for _, tray in delivered do
		Food.deliver(tray, now, false)
	end
	-- a player's ticket that left the kitchen undelivered (Kitchen.drop: the meal closed) takes its seat group with it
	TicketGroups.prune(S.ticketGroup, S.kitchen.tickets)
	-- a warm-started party part-way through its stay has its meal on the table already (Kitchen.served), laid once
	-- the food runtime is up to place it
	if FoodBus.keyOf then
		for _, p in S.parties do
			if p.warmServe then
				p.warmServe = nil
				local spec = p.state == State.Stay and Food.foodSpec(p)
				if spec then
					for _, tray in Kitchen.served(S.kitchen, spec, now) do
						Food.deliver(tray, now, true)
					end
				end
			end
		end
	end
	-- the service car (ServiceLift): a loaded ticket's trays (TrayCarry: the ones its runner carried from the pass, else
	-- filled now; two in one holder) go on its rack, tried each step (load calls the car to the kitchen until it stands
	-- open there; the ride is timed from boarding), and come off at the pickup the same way, back into the ticket's set
	-- for the server who carries them on; a tray the ride timer arrived first, or one whose party left, comes off when
	-- the car next opens there. A ticket with no tray is not loaded: the ride timer arrives it
	local lift = LifeLinks.liftCar()
	if lift then
		for _, t in loaded do
			S.toLoad[t.id] = t.floor
		end
		for id, floor in table.clone(S.toLoad) do
			local t = Kitchen.get(S.kitchen, id)
			if not t or t.stage ~= N.Stage.Ride then
				S.toLoad[id], S.rideLoad[id] = nil, nil
				local set = S.trays[id]
				if set ~= nil and set.rack ~= nil then
					local _, still = release(lift, set.rack)
					if still then
						S.aboard[id], S.toUnload[id] = set.rack, true -- still on the car: unloaded as any aboard tray
					else
						TrayCarry.offRack(set, set.rack, S.trayOps) -- off the car: carried on from here
					end
				end
			elseif t.rider ~= nil and not S.rideLoad[id] then
				-- a ride-along tray waits for its rider's car (LifeWalkers.ride), so both ride in it
				continue
			else
				local set = TrayCarry.fill(S.trays, t, S.trayOps)
				local model = if set.holder == nil then TrayCarry.rackModel(set, S.trayOps) else nil
				local ok, on = false, false
				if model ~= nil then
					ok, on = pcall(lift.load, MAIN, floor, model, tostring(id))
				elseif set.missing then
					S.toLoad[id], S.rideLoad[id] = nil, nil -- nothing to load (warned at the fill)
				end
				if ok and on then
					S.toLoad[id], S.rideLoad[id] = nil, nil
					S.aboard[id] = model
					Kitchen.boarded(S.kitchen, id, now)
				end
			end
		end
		for id in S.aboard do
			if not Kitchen.get(S.kitchen, id) then
				S.toUnload[id] = true -- its party left: off the rack all the same
			end
		end
		for id in table.clone(S.toUnload) do
			local ok, model = pcall(lift.unload, tostring(id))
			if ok and model then
				local set = S.trays[id]
				if set ~= nil and set.rack == model then
					TrayCarry.offRack(set, model, S.trayOps)
				else
					S.trayOps.destroy(model) -- its ticket is gone
				end
				S.toUnload[id], S.aboard[id] = nil, nil
			end
		end
	end
	-- the trays of tickets gone (a party left) that nobody holds and that are off the rack
	TrayCarry.prune(S.trays, function(id: number): boolean
		return Kitchen.get(S.kitchen, id) ~= nil
	end, S.trayOps)
end

-- the seated parties at a grill grill (FoodBus.npcGrill): a guest gestures each act, a laugh at a burn
function Food.grillStep()
	local keyOf, npcGrill = FoodBus.keyOf, FoodBus.npcGrill
	if keyOf == nil or npcGrill == nil then
		return
	end
	for _, p in S.parties do
		if p.grillKey == nil and p.group and (p.state == State.Wait or p.state == State.Stay) then
			p.grillKey = keyOf(p.group.seats[1]) -- one seated before the grills were registered
		end
		if p.grillKey and (p.state == State.Wait or p.state == State.Stay) and #p.members > 0 then
			for _, a in npcGrill(p.grillKey, S.rng) do
				local m = p.members[S.rng:NextInteger(1, #p.members)]
				if m.npc and m.npc.humanoid.SeatPart then
					local g = C.GrillAnim[a.kind]
					overlay(m.npc, if type(g) == "table" then g[S.rng:NextInteger(1, #g)] else g)
					m.nextActivity = os.clock() + C.GrillActTime
				end
			end
		end
	end
end

function Food.doorOf(r: Staffer): any
	return if POSTS[r.entry.post].floor == LOWER
		then LifePlaces.place(PICKUPS.ServiceLift, 1, 1, nil, r.name).at
		else LifePlaces.liftLoad()
end

function Food.freshMachine(r: Staffer)
	r.m = Staff.new(r, r.m.role, r.m.zones, os.clock(), r.m.slots, r.m.trays)
	r.since = r.m.since
end

-- At start: a player's order, ticket move and CHECK, the parked folder
function Food.init()
	FoodBus.order = order
	FoodBus.move = move
	FoodBus.bill = bill
	S.parked = Instance.new("Folder")
	S.parked.Name = N.Inst.DalbitHouseParked
	S.parked.Parent = ServerStorage
end

-- the parked folder goes with the house
function Food.teardown()
	S.parked:Destroy()
end

return Food
