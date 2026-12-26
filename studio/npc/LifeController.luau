--!strict
-- The house life's controller (6b3-L, the Life split): the pass Life.server runs every Kit.Npc.ControlTick, mirroring
-- the offline evening (studio/npc/tests/run.luau), and the house's teardown. A pass: a new Building taken (everyone
-- out, the walks' kept plans dropped (NpcWalk.forgetPlans), the trays reset (Food.resetTrays: the new kitchen's ticket ids start again), the books replaced, the tables found
-- again, the house filled again), the crowd folder excluded from the floor raycasts, the seat groups' view
-- (SeatGroups.view), the customers and the club event's dancers counted apart (the event's count written on the club
-- state), a waiting celebrity visit brought in (Population.starArrival, its handle
-- given to the runtime; one whose party can't be made is warned about and dropped), an arrival (Population.arrival), an event dancer's party (Population.eventArrival), early
-- leavers for players' tables (Population.leavers, Seating.evictions), a visit sent home, its fans let in and out, the
-- event's dancers sent out once it is over; then each server's step, the kitchen, the servers' tidy (LifeTidy.step),
-- the grills, the host, the posted staff's greetings (LifeSpeech.postStep), each party's step (one that errors is
-- warned about and sent out of the house), visits and walla, and the doors. Each step runs in a pcall, so one that errors is warned about and the rest
-- go on.
--
--   LifeController.pass()        -- one controller pass
--   LifeController.newBuilding(b) -- take a new Building (the Building counts as taken only once its scan and warm
--                                -- start succeed, so a failure is tried again next pass)
--   LifeController.isParty(owner) -- whether a Claims owner is one of the house's parties
--   LifeController.teardown()    -- Life.server destroyed: the house stops (S.alive), FoodBus.postJob is cleared
--                                -- (LifeJobs.teardown) after the trays reset (Food.resetTrays: none is left on the
--                                -- service car's rack), its connections go, the doors it
--                                -- holds open are let go, its parties' claims freed, their waiting sky cars and lift tickets handed back and
--                                -- a visit's place freed (Celeb.gone), its folders destroyed, the event dancers' count 0
-- Kit values: Kit.Npc (CrowdFolder, Event).
-- Mirror of studio/npc/LifeController.luau in the project folder.
local Players = game:GetService("Players")

local DalbitNpcs = script.Parent
local WorkerShift = require("./WorkerShift")
local D = require(DalbitNpcs.LifeDeps) :: any
local LifeState = require(DalbitNpcs.LifeState)
local S = LifeState :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local LifeBuilding = require(DalbitNpcs.LifeBuilding) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeClub = require(DalbitNpcs.LifeClub) :: any
local LifeParties = require(DalbitNpcs.LifeParties) :: any
local Visit = require(DalbitNpcs.LifeCelebParty) :: any
local Food = require(DalbitNpcs.LifeFood) :: any
local LifeArrive = require(DalbitNpcs.LifeArrive) :: any
local LifePartyStep = require(DalbitNpcs.LifePartyStep) :: any
local LifeWarm = require(DalbitNpcs.LifeWarm) :: any
local LifeStaff = require(DalbitNpcs.LifeStaff) :: any
local LifeHost = require(DalbitNpcs.LifeHost) :: any
local LifeSpeech = require(DalbitNpcs.LifeSpeech) :: any
local LifeVisits = require(DalbitNpcs.LifeVisits) :: any
local LifeJobs = require(DalbitNpcs.LifeJobs) :: any
local LifeTidy = require(DalbitNpcs.LifeTidy)

local Kit, Machine, Service, Seating, Population = D.Kit, D.Machine, D.Service, D.Seating, D.Population
local Claims, SeatGroups = D.Claims, D.SeatGroups
local Kitchen, FoodBus = D.Kitchen, D.FoodBus
local C = Kit.Npc
local State, Event = N.State, N.Event
local celeb = LifeLinks.celeb
local isClub = LifeBuilding.isClub
local PIT, VIP = LifePlaces.PIT, LifePlaces.VIP
local freeSpots = LifeClub.freeSpots
local finishArrival, newParty = LifeParties.finishArrival, LifeParties.newParty
local removeParty = LifeParties.removeParty
local scan = LifeBuilding.scan
local arriveThread = LifeArrive.arriveThread
local stepParty = LifePartyStep.stepParty
local warm = LifeWarm.warm
local serverStep = LifeStaff.serverStep
local hostStep = LifeHost.hostStep
local visitsAndWalla, releaseDoors = LifeVisits.visitsAndWalla, LifeVisits.releaseDoors
local CLUB_EVENT = C.Event

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifeController = {}

-- a new Building (a rebuild or a swap): everyone out, the tables found again, the house filled again; the Building
-- counts as taken only once both succeed, so a failure is tried again next pass
local function newBuilding(b: any)
	for _, p: LifeState.Record in table.clone(S.parties :: { LifeState.Record }) do
		removeParty(p)
	end
	for door in S.held do
		pcall(door.SetAttribute, door, N.Attr.HoldOpen, nil)
	end
	table.clear(S.held)
	-- the walks' kept plans were found on the old Building's navmesh
	D.NpcWalk.forgetPlans()
	-- the new kitchen's ticket ids start again at 1: no old tray set, load or hand may meet a new ticket of its id
	local reset, why = pcall(Food.resetTrays)
	if not reset then
		warn("Life: the trays' reset for the new Building: " .. tostring(why))
	end
	S.q = Service.new()
	S.kitchen = Kitchen.new(S.q, Food.FOOD)
	FoodBus.kitchen = S.kitchen
	table.clear(S.ticketGroup)
	table.clear(S.visitOpen)
	table.clear(S.visitGroup)
	table.clear(S.tableJobs)
	local ok, err = pcall(scan, b)
	if not ok then
		warn("Life: the new Building's seat groups: " .. tostring(err))
		return
	end
	ok, err = pcall(warm, os.clock())
	if not ok then
		warn("Life: the warm start: " .. tostring(err))
		return
	end
	S.building = b
end

local function isParty(owner: any): boolean
	return S.partySet[owner] == true
end

-- a waiting celebrity visit brought in as a party, its handle given to the runtime; a visit whose party can't be made
-- is warned about and dropped (Celeb.gone frees its place), so it is not tried again every pass and the rest of the
-- pass goes on
local function visitIn(cm: any, visit: any, now: number)
	local ok, made = pcall(newParty, visit, now)
	if not ok then
		warn("Life: celebrity visit " .. tostring(visit.act) .. " could not come in, dropped: " .. tostring(made))
		local gone, err = pcall(cm.gone, visit)
		if not gone then
			warn("Life: celebrity visit " .. tostring(visit.act) .. ": " .. tostring(err))
		end
		return
	end
	cm.entered(visit, Visit.handleFor(made))
	task.spawn(arriveThread, made)
end

local function pass()
	local now = os.clock()
	local b = S.dalbit:FindFirstChild(N.Inst.Building)
	if not b then
		return
	end
	if b ~= S.building then
		newBuilding(b)
		if b ~= S.building then
			return
		end
	end
	S.cfg.FloorExclude[2] = workspace:FindFirstChild(C.CrowdFolder)
	local players = Players:GetPlayers()
	local view = SeatGroups.view(S.groups, players, isParty, C)
	-- the customers and the club event's dancers, kept apart: the event's are outside the ceiling and the leavers
	local customers, guests, extras, vipExtras, dancers = 0, {}, 0, 0, 0
	for _, p in S.parties do
		if p.event then
			-- the ones staying count against EventDancers (VipEventDancers on the VIP floor); a party already leaving is
			-- not waited for
			if p.state ~= State.Leave and p.vip then
				vipExtras += #p.members
			elseif p.state ~= State.Leave then
				extras += #p.members
			end
			for _, m in p.members do
				if m.npc and not m.dead and m.npc.model.Parent then
					dancers += 1
				end
			end
		elseif not p.lobby then
			-- a visit's fans and photographer count nowhere (49, 69)
			customers += p.size
			table.insert(guests, p)
		end
	end
	if S.clubState:GetAttribute(CLUB_EVENT.count) ~= dancers then
		S.clubState:SetAttribute(CLUB_EVENT.count, dancers)
	end
	local function canSeat(venue, size, vip)
		if isClub(venue) then
			return #freeSpots(if vip then VIP else PIT) >= size
		end
		return Seating.choose(view, venue, size, C, S.rng) ~= nil
	end
	local popView = {
		players = #players,
		customers = customers,
		seats = S.seatsTotal,
		canSeat = canSeat,
		zoneOf = function(p)
			return p.group and p.group.zone
		end,
		scale = S.crowdScale,
	}
	-- the celebrity visits waiting to come in: their sizes count as in (the house thins for them), and the first its
	-- venue can seat comes in
	local cm = celeb()
	local waiting = if cm then cm.waiting() else {}
	popView.incoming = 0
	for _, v in waiting do
		popView.incoming += v.size
	end
	popView.leaveScale = Population.settle(S.pop, S.crowdScale, popView, C)
	local visit = Population.starArrival(S.pop, {
		visits = waiting,
		canSeat = function(venue, seated, zones, v)
			if isClub(venue) then
				-- the club places every member: the VIP floor's tiles and standing places, else the pit (LifeClub.clubRoom)
				return (LifeClub.clubRoom(v.members)) ~= nil
			end
			return Seating.choose(view, venue, seated, C, S.rng, zones, v.seating) ~= nil
		end,
	}, now, C)
	if visit then
		visitIn(cm, visit, now)
	end
	local a = Population.arrival(S.pop, popView, now, C, S.rng)
	if a then
		task.spawn(arriveThread, newParty(a, now))
	end
	local e = Population.eventArrival(
		S.pop,
		-- the pit's event dancers are ECLIPSE's crowd runner's while it is on: counted as all in, so none come
		{
			event = S.eventOn,
			extras = if C.ClubExtrasRunner then C.EventDancers else extras,
			vipExtras = vipExtras,
			canSeat = canSeat,
		},
		now,
		C,
		S.rng
	)
	if e then
		task.spawn(arriveThread, newParty(e, now, true))
	end
	for _, p in Population.leavers(guests, popView, Seating.evictions(view, C), C) do
		Machine.handle(p, Event.Leave, now, C, S.rng)
	end
	-- a visit sent home leaves as an early party does; its fans come up lobbyDelay after it, and go when it does
	for _, p: LifeState.Record in table.clone(S.parties :: { LifeState.Record }) do
		local going = p.state == State.Leave or p.state == State.Gone
		if p.visit ~= nil and not going and p.visit.home then
			Machine.handle(p, Event.Leave, now, C, S.rng)
		elseif
			p.visit ~= nil
			and not going
			and p.fans == nil
			and #p.visit.lobby > 0
			and cm ~= nil
			and cm.fansDue(p.visit, now)
		then
			p.fans = newParty({ members = p.visit.lobby, starParty = p, itinerary = { LifePlaces.lobbyVenue } }, now)
			task.spawn(arriveThread, p.fans)
		elseif p.lobby and not going then
			local star = p.starParty
			if not S.partySet[star] or star.state == State.Leave or star.state == State.Gone then
				Machine.handle(p, Event.Leave, now, C, S.rng)
			end
		end
	end
	-- the event over: its dancers leave as any club party does (regroup inside the club's door, the lobby, a lift
	-- down), each once out of its arriving lift
	if not S.eventOn then
		for _, p in S.parties do
			if p.event and p.state ~= State.Arrive and p.state ~= State.Leave and p.state ~= State.Gone then
				Machine.handle(p, Event.Leave, now, C, S.rng)
			end
		end
	end
	for _, s in S.servers do
		if WorkerShift.ready(S, s) then
			local ok, err = pcall(serverStep, s, now)
			if not ok then
				warn("Life: server " .. tostring(s.name) .. ": " .. tostring(err))
			end
		end
	end
	local ok, err = pcall(Food.kitchenStep, now)
	if not ok then
		warn("Life: kitchen: " .. tostring(err))
	end
	ok, err = pcall(LifeTidy.step)
	if not ok then
		warn("Life: tidy: " .. tostring(err))
	end
	ok, err = pcall(Food.grillStep)
	if not ok then
		warn("Life: grills: " .. tostring(err))
	end
	ok, err = pcall(hostStep, now)
	if not ok then
		warn("Life: host: " .. tostring(err))
	end
	ok, err = pcall(LifeSpeech.postStep, players)
	if not ok then
		warn("Life: the posted staff's greetings: " .. tostring(err))
	end
	for _, p: LifeState.Record in table.clone(S.parties :: { LifeState.Record }) do
		local fine, why = pcall(stepParty, p, view, now)
		if not fine then
			warn("Life: party " .. p.id .. " sent out: " .. tostring(why))
			removeParty(p)
		end
	end
	ok, err = pcall(visitsAndWalla, players, now)
	if not ok then
		warn("Life: visits and walla: " .. tostring(err))
	end
	ok, err = pcall(releaseDoors)
	if not ok then
		warn("Life: doors: " .. tostring(err))
	end
end

-- Life.server destroyed: the house stops, lets go of what it holds and takes its folders with it
function LifeController.teardown()
	S.alive = false
	local reset, why = pcall(Food.resetTrays)
	if not reset then
		warn("Life: the trays' reset at teardown: " .. tostring(why))
	end
	LifeJobs.teardown()
	for _, connection in S.connections do
		connection:Disconnect()
	end
	for door in S.held do
		pcall(door.SetAttribute, door, N.Attr.HoldOpen, nil)
	end
	for _, p in S.parties do
		LifeParties.releaseCar(p)
		Claims.releaseAll(p)
		for _, m in p.members do
			Claims.releaseAll(m)
		end
		finishArrival(p)
		if p.depart then
			pcall(p.depart.release)
		end
		-- a visit's party is gone with the house: the runtime forgets the visit (its Overlap slot was freed already, once it
		-- was sent home or its party began to leave)
		if p.visit and S.celebModule then
			pcall(S.celebModule.gone, p.visit)
		end
	end
	S.house:Destroy()
	S.config:Destroy()
	S.stats:Destroy()
	S.clubState:SetAttribute(CLUB_EVENT.count, 0)
end

LifeController.newBuilding = newBuilding
LifeController.isParty = isParty
LifeController.pass = pass

return LifeController
