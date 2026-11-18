--!strict
-- A party's arrival (6b3-L, the Life split): its guests built, a lift called up from the street (Lifts.arrive, the
-- ticket's ready and open; as many cars as its guests need, ArriveSpots, joined into one ticket), each guest set on
-- its own spot in a car and entering (never two on one spot), the doors opened once everyone is in;
-- then out of the lift to the host desk's greeting spot for the bow (or straight on where its venue has no host, its
-- fans to their places). A visit's bodyguards stand in rows of their own behind the rest (HouseRules.guardsBehind), so
-- none stands on another member's place; its star (Visit.leaderOf) takes the front row's centre and walks there last,
-- holding where it stands in its car until the rest stand (or StarHold at most), so nobody walks past it. The party
-- carries arrival (its ticket), entered, greetWalk; each guest its carStep (LifeWalk.carOut's step out of the car).
-- A party the sky car takes (LifeSkyCar.arrive) comes from the Sky Garden instead, with its own deadline (arriveLimit).
--
--   LifeArrive.arriveThread(p)    -- the lift up (arrive) in a pcall: if it errors, every guest not yet in the house
--                                 -- fails and the party goes on with the rest
--   LifeArrive.arriveStep(p, now) -- the Arrive state's step: removed when its stage overruns its limit (ArriveRules: the
--                                 -- lift stage ArriveLiftLimit, then the walk ArriveWalkLimit; one limit for the whole,
--                                 -- p.arriveLimit, Kit.Npc.SkyCar.ArriveLimit, for a party the car took), then the
--                                 -- greeting walk and its verdict (RegroupWait)
--   LifeArrive.inArrivalCar(p)    -- whether any of its guests still stands in its arrival's cars (the ticket's aboard)
-- Kit values: Kit.Npc (Venues, LiftWait, StreetFloor, ArriveEntryWait, Tick, ArriveLiftLimit, ArriveWalkLimit,
-- SpotReach, RegroupWait, PartyGap, PartyRow, StarHold).
-- Mirror of studio/npc/LifeArrive.luau in the project folder.

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeParties = require(DalbitNpcs.LifeParties) :: any
local Visit = require(DalbitNpcs.LifeCelebParty) :: any
local LifeWalkers = require(DalbitNpcs.LifeWalkers) :: any
local LifeSkyCar = require("./LifeSkyCar")
local ArriveSpots = require("./ArriveSpots")
local FillOrder = require("./FillOrder")
local ArriveRules = require("./ArriveRules")

local Kit, Machine = D.Kit, D.Machine
local NpcWalk = D.NpcWalk
local HouseRules = D.HouseRules
local Lifts = D.Lifts
local C = Kit.Npc
local Want, What, Event = N.Want, N.What, N.Event
local SNAP_ABOVE, floorPoint = LifeGeo.SNAP_ABOVE, LifeGeo.floorPoint
local celeb = LifeLinks.celeb
local greetAt, greetDir, greetFrom, POSTS =
	LifePlaces.greetAt, LifePlaces.greetDir, LifePlaces.greetFrom, LifePlaces.POSTS
local finishArrival = LifeParties.finishArrival
local setWants, verdict = LifeParties.setWants, LifeParties.verdict
local guestThread = LifeWalkers.guestThread

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifeArrive = {}

local ARRIVE_LIMITS: ArriveRules.Limits = { Lift = C.ArriveLiftLimit, Walk = C.ArriveWalkLimit }

-- the cars for n guests (Lifts.arrive's tickets): one more while the spots so far leave guests out (ArriveSpots;
-- a car's spots as its ticket first gives them), so no two share a spot; it stops at a car that does not come or has
-- no room. Each call returns once its car is summoned; then every car is made ready (called up from the street, standing
-- shut at the party's floor) at once, so a second car's ride never waits on the first's
local function callCars(p: Party, n: number): { any }
	local tickets = {}
	local left = n
	while left > 0 and S.alive and S.partySet[p] do
		local ok, res = pcall(Lifts.arrive, C.Venues[p.itinerary[1]].arrive, left, C.LiftWait, C.StreetFloor)
		if not ok then
			warn("Life: party " .. p.id .. " could not call a lift: " .. tostring(res))
			break
		end
		if res == nil then
			break
		end
		table.insert(tickets, res)
		if #res.spots == 0 then
			break
		end
		left -= #res.spots
	end
	-- the car at the floor with its doors shut (ticket.ready); a Lifts without it opens first. Each wait is bounded by
	-- its own call's timeout (LiftWait)
	local pending = #tickets
	for _, t in tickets do
		task.spawn(function()
			if t.ready then
				pcall(t.ready)
			else
				pcall(t.open)
			end
			pending -= 1
		end)
	end
	while pending > 0 and S.alive do
		task.wait(C.Tick)
	end
	return tickets
end

-- each ready guest onto its own spot in the party's cars (ArriveSpots.assign), facing as the spot does, with its step
-- out of that car (m.carStep: the ticket's stepOut for its spot while the party holds the arrival and it stands
-- aboard); a guest past the last spot, or whose spot has no floor under it (its car is not there: its doors did not
-- open at the floor within LiftWait), fails and never enters, warned
local function placeGuests(p: Party, ready: { Member }, ticket: any)
	local counts = {}
	for i, t in ticket.tickets do
		counts[i] = #t.spots
	end
	local places = ArriveSpots.assign(counts, #ready)
	local short = ArriveSpots.short(counts, #ready)
	if short > 0 then
		warn(
			string.format(
				"Life: party %s's lift cars hold %d of its %d guests; the rest never come up",
				tostring(p.id),
				#ready - short,
				#ready
			)
		)
	end
	for k, m in ready do
		local place = places[k]
		if place == nil then
			m.failed = "no spot in its lift cars"
			continue
		end
		local car, at = ticket.tickets[place.ticket], place.spot
		local spot = car.spots[at]
		local feet = NpcWalk.floorUnder(spot.Position, SNAP_ABOVE, S.cfg)
		if feet then
			m.enterAt = CFrame.new(feet) * spot.Rotation
			-- its step out of the car while the party holds the arrival and it stands in the car (LifeWalk.carOut
			-- walks it first)
			m.carStep = function(): { Vector3 }?
				local npc = m.npc
				if p.arrival ~= ticket or npc == nil or not car.aboard(npc.root.Position) then
					return nil
				end
				return car.stepOut(at)
			end
		else
			m.failed = "no floor under its lift spot"
		end
	end
end

-- the lift up: build the guests, call a lift when they are ready, open it and set them on its spots; a call that times
-- out leaves the party with nobody in the house, so it fails unseen
local function arrive(p: Party)
	if LifeSkyCar.arrive(p) then
		return
	end
	for _, m in p.members do
		task.spawn(guestThread, m)
	end
	while S.alive and S.partySet[p] do
		local waiting = false
		for _, m in p.members do
			if not m.built and not m.failed then
				waiting = true
			end
		end
		if not waiting then
			break
		end
		task.wait(C.Tick)
	end
	if not S.alive or not S.partySet[p] then
		return
	end
	local ready = {}
	for _, m in p.members do
		if m.built then
			table.insert(ready, m)
		end
	end
	local ticket: any = nil
	if #ready > 0 then
		local tickets = callCars(p, #ready)
		if #tickets > 0 then
			ticket = ArriveSpots.join(tickets)
			p.arrival = ticket
		end
	end
	if not S.alive or not S.partySet[p] then
		-- removed (or the script stopped) while its lift came, before it held the ticket: the ticket goes back here
		finishArrival(p)
		return
	end
	if ticket then
		placeGuests(p, ready, ticket)
	else
		for _, m in ready do
			m.failed = "no lift came"
		end
	end
	if ticket and ticket.ready then
		-- the doors open once every guest has entered (or failed), so nobody appears in an open car; Lifts opens the
		-- car anyway at its own cap, and ArriveEntryWait bounds the wait here
		local deadline = os.clock() + C.ArriveEntryWait
		local waiting = true
		while waiting and S.alive and os.clock() < deadline do
			waiting = false
			for _, m in ready do
				if not (m.entered or m.failed or m.dead) then
					waiting = true
				end
			end
			if waiting then
				task.wait(C.Tick)
			end
		end
		pcall(ticket.open)
	end
	p.entered = true
end

-- arrive in a pcall: if it errors, every guest not yet in the house fails and the party goes on with the rest
local function arriveThread(p: Party)
	local ok: boolean, err: unknown = pcall(arrive, p)
	if not ok then
		warn("Life: party " .. p.id .. "'s arrival: " .. tostring(err))
		for _, m in p.members do
			if not m.entered then
				m.failed = "its arrival failed"
			end
		end
		p.entered = true
	end
end

-- a visit's star's hold at its greeting (want.hold, LifeWalk.walkWant): it goes once every other member's greeting
-- walk is done, or after StarHold (FillOrder.starGoes; warned once, as the star then walks with the rest not all
-- in place)
local function starHold(p: Party, star: Member): { ready: (number) -> boolean }
	local warned = false
	return {
		ready = function(waited: number): boolean
			local done: { boolean } = {}
			for _, m in p.members do
				if m ~= star then
					local w = m.want
					table.insert(done, w ~= nil and w.epoch == p.epoch and w.done == true)
				end
			end
			if FillOrder.starGoes(done, 0, C.StarHold) then
				return true
			end
			local go = FillOrder.starGoes(done, waited, C.StarHold)
			if go and not warned then
				warned = true
				warn("Life: party " .. p.id .. "'s star walks to its greeting place before the rest stand (StarHold)")
			end
			return go
		end,
	}
end

-- the greeting walk: each member onto its place round the greeting spot, the bodyguards on theirs behind the rest;
-- places by member, so a guest removed from the party never shifts another's. The members take their places farthest
-- from the core door first (FillOrder.byGroup, the guards among theirs), as they arrive about in order, so none walks
-- into a row already standing; a visit's star takes the front row's centre (the place nearest greetAt) and holds until
-- the rest stand (starHold), walking alone, out of the others' formation
local function greetWants(p: Party): (Member, number) -> WantRecord
	local star = if p.visit then Visit.leaderOf(p) else nil
	local guards: { boolean } = {}
	local starAt: number? = nil
	for k, m in p.members do
		guards[k] = m.guard == true
		if m == star then
			starAt = k
		end
	end
	local rows = HouseRules.guardsBehind(guards, greetAt, greetDir, C.PartyGap, C.PartyRow)
	local places = FillOrder.byGroup(rows, guards, greetFrom, starAt, greetAt)
	local at: { [Member]: any } = {}
	for k, m in p.members do
		at[m] = floorPoint(places[k], POSTS.HostDesk.floor)
	end
	local function greetWant(m: Member): WantRecord
		return {
			kind = Want.Walk,
			points = { at[m] },
			reach = C.SpotReach,
			reset = true,
			face = S.hostPost.at,
			what = What.Greet,
			hold = if m == star and #p.members > 1 then starHold(p, m) else nil,
		}
	end
	return greetWant
end

local function arriveStep(p: Party, now: number)
	-- the stage the party is in overran its own limit (ArriveRules): failed and removed. The walk stage counts from the
	-- step that first sees the party out of its lift
	if p.entered and p.enteredAt == nil then
		p.enteredAt = now
	end
	local stage = ArriveRules.overrun(p.since, p.enteredAt, now, ARRIVE_LIMITS, p.arriveLimit)
	if stage then
		warn("Life: party " .. p.id .. " overran its arrival's " .. stage .. " limit; removed")
		Machine.handle(p, Event.Failed, now, C, S.rng)
		return
	end
	if not p.entered then
		return
	end
	if #p.members == 0 then
		LifeParties.loss(p, "nobody came out of the lift")
		Machine.handle(p, Event.Failed, now, C, S.rng)
		return
	end
	-- out of the lift only once every guest is in the house (each enters or fails)
	for _, m in p.members do
		if not m.entered then
			return
		end
	end
	-- a visit's fans come up its lobbyDelay after this (Celeb.leftLift)
	local cm = p.visit and celeb()
	if cm then
		cm.leftLift(p.visit, now)
	end
	if p.lobby then
		-- the fans skip the host: straight to their places (Seek, Visit.lobbyStep)
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		Machine.handle(p, Event.Greeted, now, C, S.rng)
		return
	end
	if not C.Venues[Machine.venue(p)].host then
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		return
	end
	if not p.greetWalk then
		p.greetWalk = true
		setWants(p, greetWants(p), true)
		return
	end
	-- a visit's star walks to its place last (its hold): no verdict before its greeting walk is done
	local star = if p.visit then Visit.leaderOf(p) else nil
	local sw = if star then star.want else nil
	if sw and sw.hold ~= nil and sw.epoch == p.epoch and not sw.done then
		return
	end
	local v = verdict(p, now, C.RegroupWait)
	if v then
		Machine.handle(p, v, now, C, S.rng)
	end
end

-- whether any of the party's guests still stands in its arrival's car (the ticket's aboard)
local function inArrivalCar(p: Party): boolean
	local ticket = p.arrival
	for _, m in p.members do
		local npc = m.npc
		if npc and npc.model.Parent and not m.lost and ticket.aboard(npc.root.Position) then
			return true
		end
	end
	return false
end

LifeArrive.arrive = arrive
LifeArrive.arriveThread = arriveThread
LifeArrive.arriveStep = arriveStep
LifeArrive.inArrivalCar = inArrivalCar

return LifeArrive
