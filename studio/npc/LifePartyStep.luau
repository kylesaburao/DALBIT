--!strict
-- One party's step in the controller's pass (6b3-L, the Life split): its guests pruned, its arrival's ticket handed
-- back once it has moved on, a state changed outside the step caught up, then the step of its state (Arrive: LifeArrive,
-- Greet: the host's queue, Seek: LifeSeek or a visit's lobby, ToSeats: LifeSeek, Leave: LifeLeave, else Machine.tick
-- but for an event party's or a lent star's stay, held at most Kit.Celeb.LentLimit), what changes with its state, and its stragglers seated.
--
--   LifePartyStep.stepParty(p, view, now) -- the party's step (view: SeatGroups.view of this pass)
--   LifePartyStep.changed(p, before, now) -- what changes with the party's state: the host's queue, the service queue
--                                 -- (Service.JOB), its food (ordered entering Wait, its tickets dropped past its meal,
--                                 -- what its guests hold put back as they leave, and on leaving its bodies lent to the
--                                 -- club and its stars' away walks let go: Visit.takeBack), the club's regroup and
--                                 -- dancing, a visit's arrival wave, its removal once Gone
-- Kit values: Kit.Celeb.ArriveAnim.
-- Mirror of studio/npc/LifePartyStep.luau in the project folder.

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local LifeBuilding = require(DalbitNpcs.LifeBuilding) :: any
local LifeParties = require(DalbitNpcs.LifeParties) :: any
local Visit = require(DalbitNpcs.LifeCelebParty) :: any
local Food = require(DalbitNpcs.LifeFood) :: any
local LifeArrive = require(DalbitNpcs.LifeArrive) :: any
local LifeSeek = require(DalbitNpcs.LifeSeek) :: any
local LifeLeave = require(DalbitNpcs.LifeLeave) :: any

local Kit, Machine, Service, Staff = D.Kit, D.Machine, D.Service, D.Staff
local Kitchen = D.Kitchen
local C = Kit.Npc
local CELEB = Kit.Celeb
local Want, State, Event = N.Want, N.State, N.Event
local clubberStay = LifeLinks.clubberStay
local isClub = LifeBuilding.isClub
local finishArrival = LifeParties.finishArrival
local removeParty, setWants, prune = LifeParties.removeParty, LifeParties.setWants, LifeParties.prune
local arriveStep, inArrivalCar = LifeArrive.arriveStep, LifeArrive.inArrivalCar
local seek, toSeatsStep, seatStragglers = LifeSeek.seek, LifeSeek.toSeatsStep, LifeSeek.seatStragglers
local leaveStep = LifeLeave.leaveStep

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifePartyStep = {}

-- what changes with the party's state: the host's queue, the service queue, the club's guests, removal
local function changed(p: Party, before: string, now: number)
	p.seen = p.state
	if before == State.Greet then
		Staff.leave(S.host.m, p)
	end
	Service.drop(S.q, p)
	local kind = Service.JOB[p.state]
	if kind and p.area then
		Service.post(S.q, kind, p, p.area, now)
	end
	-- the food: ordered on entering Wait; its tickets dropped once the party is past its meal, and what its guests
	-- hold put back as they leave
	if p.state == State.Wait and before ~= State.Wait then
		Food.orderFood(p, now)
	elseif (before == State.Wait or before == State.Stay) and p.state ~= State.Wait and p.state ~= State.Stay then
		Kitchen.drop(S.kitchen, p)
	end
	if p.state == State.Leave then
		for _, m in p.members do
			LifeLinks.eatDrop(m)
		end
		-- no body lent to the club and no star's away walk holds the party's gather (Visit.takeBack)
		if before ~= State.Leave then
			Visit.takeBack(p)
		end
	end
	if before == State.Stay and p.clubVenue then
		p.regroup, p.regrouping = true, false
	end
	if p.state == State.Greet and p.visit then
		Visit.gesture(p, CELEB.ArriveAnim)
	end
	if p.state == State.Stay and isClub(Machine.venue(p)) then
		local venue = Machine.venue(p)
		p.clubVenue = venue
		clubberStay(p, now)
		-- a visit's bodyguards stand on their places (Visit.clubSeek) while the rest dance
		setWants(p, function(m)
			return if m.guard then { kind = Want.Stand, stand = true } else { kind = Want.Club }
		end)
	elseif p.state ~= State.Stay and not p.regroup then
		p.clubVenue = nil
	end
	if p.state == State.Gone then
		removeParty(p, p.boarding)
	end
end

local function stepParty(p: Party, view: any, now: number)
	prune(p)
	-- the party has moved on from the lift and none of its guests is still in the car: its doors may close (the
	-- ticket's OpenHold lets the car go regardless)
	if p.arrival and p.state ~= State.Arrive and not inArrivalCar(p) then
		finishArrival(p)
	end
	-- a state changed outside this step (an early leave) is caught up first
	if p.state ~= (p.seen or State.Arrive) then
		changed(p, p.seen or State.Arrive, now)
	end
	if
		p.entered
		and #p.members == 0
		and p.state ~= State.Arrive
		and p.state ~= State.Leave
		and p.state ~= State.Gone
	then
		Machine.handle(p, Event.Leave, now, C, S.rng)
		if p.state ~= p.seen then
			changed(p, p.seen, now)
		end
	end
	-- a star lent to the club past Kit.Celeb.LentLimit goes back to its party, whose stay then runs again
	if p.state == State.Stay and Visit.lent(p) then
		Visit.reclaim(p, now)
	end
	local before = p.state
	if before == State.Arrive then
		arriveStep(p, now)
	elseif before == State.Greet then
		Staff.arrive(S.host.m, p, p)
		Machine.tick(p, now, C, S.rng)
	elseif before == State.Seek then
		if p.lobby then
			Visit.lobbyStep(p)
		else
			seek(p, view, now)
		end
	elseif before == State.ToSeats then
		toSeatsStep(p, now)
	elseif before == State.Leave then
		leaveStep(p, now)
	elseif
		before ~= State.Gone
		and not (p.event and before == State.Stay)
		and not (before == State.Stay and Visit.lent(p))
	then
		-- an event party stays till the event ends (the controller then sends it out); a celebrity party while the club
		-- has its star's body (the guest set) till it is back
		Machine.tick(p, now, C, S.rng)
	end
	if p.state ~= before then
		changed(p, before, now)
	end
	seatStragglers(p)
end

LifePartyStep.changed = changed
LifePartyStep.stepParty = stepParty

return LifePartyStep
