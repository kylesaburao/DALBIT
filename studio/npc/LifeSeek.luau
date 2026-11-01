--!strict
-- A party finding its places (6b3-L, the Life split): a club party regrouping inside the club's door before it goes on;
-- Seek, a whole table claimed for the party (Seating.choose, a room's two for a whole celebrity group, SeatGroups.join),
-- its guests walking to their seats together (a bench seat taken from its open end as an exact move), or its pit spots
-- in a club (a visit's: Visit.clubSeek); ToSeats, its walk's verdict (a table taken on the way: Seek again); and its
-- stragglers set onto their seats once. The party carries group, area, regroup, regrouping, and its guests seatTarget,
-- forcedSeat, spot.
--
--   LifeSeek.regroupStep(p, now)  -- a club party gathers inside the club's door (LifePlaces.regroupAt), a visit's
--                                 -- bodyguards following its leader (Visit.withGuards) and then on to their own points;
--                                 -- true while it is still gathering
--   LifeSeek.seek(p, view, now)   -- the Seek state's step (view: SeatGroups.view of this pass)
--   LifeSeek.toSeatsStep(p, now)  -- the ToSeats state's step
--   LifeSeek.seatStragglers(p)    -- a guest of a seated party not in its seat once its walk is over is set onto it, once
--                                 -- per seat; a star away from its table (Visit.away) is left where it went
-- Kit values: Kit.Npc (SpotReach, RegroupWait).
-- Mirror of studio/npc/LifeSeek.luau in the project folder.

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeBuilding = require(DalbitNpcs.LifeBuilding) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeClub = require(DalbitNpcs.LifeClub) :: any
local LifeParties = require(DalbitNpcs.LifeParties) :: any
local Visit = require(DalbitNpcs.LifeCelebParty) :: any
local LifeWalk = require("./LifeWalk")

local Kit, Machine, Seating = D.Kit, D.Machine, D.Seating
local Claims, SeatGroups, HouseRules = D.Claims, D.SeatGroups, D.HouseRules
local C = Kit.Npc
local Want, What, Event = N.Want, N.What, N.Event
local planOf = LifeGeo.planOf
local isClub = LifeBuilding.isClub
local PIT, spotSet, djAt = LifePlaces.PIT, LifePlaces.spotSet, LifePlaces.djAt
local regroupAt, regroupDir, CLUB_FLOOR = LifePlaces.regroupAt, LifePlaces.regroupDir, LifePlaces.CLUB_FLOOR
local freeSpots, takeSpot = LifeClub.freeSpots, LifeClub.takeSpot
local setWants, verdict = LifeParties.setWants, LifeParties.verdict
local standing = LifeParties.standing

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifeSeek = {}

-- a club party gathers inside the club's door before it goes on; true while it is still gathering. A visit's
-- bodyguards follow its leader there (Visit.withGuards), then each walks on to its own point (with no point of its own
-- a guard would stop wherever its leader's walk ended, in the others' way)
local function regroupStep(p: Party, now: number): boolean
	if not p.regroup then
		return false
	end
	if not p.regrouping then
		p.regrouping = true
		local pts = standing(regroupAt, regroupDir, #p.members, CLUB_FLOOR)
		local venue = p.clubVenue
		local function pointWant(_, k: number): WantRecord
			return {
				kind = Want.Walk,
				points = { pts[k] },
				reach = C.SpotReach,
				reset = true,
				to = venue,
				what = What.Regroup,
			}
		end
		setWants(p, Visit.withGuards(p, pointWant, pointWant))
		return true
	end
	if verdict(p, now, C.RegroupWait) then
		p.regroup, p.regrouping = false, false
		Claims.releaseAll(p)
		return false
	end
	return true
end

local function seek(p: Party, view: any, now: number)
	if regroupStep(p, now) then
		return
	end
	Claims.releaseAll(p)
	p.group, p.area = nil, nil
	local venue = Machine.venue(p)
	if isClub(venue) and p.visit then
		Visit.clubSeek(p, venue, now)
		return
	end
	if isClub(venue) then
		local set = spotSet(p)
		local free = freeSpots(set)
		if #free < #p.members then
			Machine.handle(p, Event.NoSeats, now, C, S.rng)
			return
		end
		setWants(p, function(m)
			local i = takeSpot(free, m.clubber and set == PIT)
			Claims.claim(set.key(i), p)
			m.spot = i
			return {
				kind = Want.Walk,
				points = { set.spots[i] },
				reach = C.SpotReach,
				reset = true,
				to = venue,
				face = djAt,
				what = What.Spot,
			}
		end)
		Machine.handle(p, Event.Found, now, C, S.rng)
		return
	end
	local g = Seating.choose(view, venue, p.seated or p.size, C, S.rng, p.zones, p.visit and p.visit.seating)
	if not g then
		LifeParties.loss(p, "no table in " .. tostring(venue) .. " for " .. tostring(p.seated or p.size))
		Machine.handle(p, Event.NoSeats, now, C, S.rng)
		return
	end
	-- the whole table is the party's (a room's two, for a whole celebrity group: one group joined from both); the
	-- view sees it taken for the rest of this pass
	local group
	if g.pair then
		for _, t in g.pair do
			t.npc, t.free = true, 0
		end
		group = SeatGroups.join(g.pair[1].group, g.pair[2].group)
	else
		g.npc, g.free = true, 0
		group = g.group
	end
	for _, s in group.seats do
		Claims.claim(s, p)
	end
	p.group = group
	local _, y = planOf(group.centre)
	p.area = HouseRules.area(group.zone, y, C)
	local seats = SeatGroups.seats(group)
	-- together to the table; a bench seat taken from the bench's open end (SeatGroups.bench, then the slide) is an
	-- exact move, without manners or the formation. The bench lookup is the sitting's (LifeWalk.benchOf), found here
	-- once and read again as the guest takes the seat and stands up
	local function seatWant(m, seat)
		m.seatTarget, m.forcedSeat = seat, nil
		local bench = LifeWalk.benchOf(m, seat, true)
		return { kind = Want.Seat, seat = seat, to = venue, manners = if bench then false else nil }
	end
	if not p.visit then
		setWants(p, function(m, k)
			return seatWant(m, seats[k])
		end, true)
		Machine.handle(p, Event.Found, now, C, S.rng)
		return
	end
	-- a visit: its first seated members who are no bodyguards sit, the rest stand at the table's posts (the bodyguards
	-- following the leader there first)
	local stands = Visit.standsAt(p, group, venue)
	local sat = 0
	local function standWant(m)
		return stands[m.index] or { kind = Want.Stand, stand = true }
	end
	setWants(
		p,
		Visit.withGuards(p, function(m)
			if not m.guard and sat < math.min(p.seated, #seats) then
				sat += 1
				return seatWant(m, seats[sat])
			end
			m.seatTarget = nil
			return standWant(m)
		end, standWant),
		true
	)
	Machine.handle(p, Event.Found, now, C, S.rng)
end

local function toSeatsStep(p: Party, now: number)
	-- the table taken on the way (a player sat on one of its seats, or a player hold or booking claimed one): the party
	-- picks again (Seek, no try spent; NoSeats there moves it on), never failing or being set onto a taken seat
	if p.group then
		local mine, seats = {}, {}
		for _, m in p.members do
			if m.npc then
				mine[m.npc.humanoid] = true
			end
		end
		for _, s in p.group.seats do
			table.insert(seats, { occupant = s.Occupant, owner = Claims.owner(s) })
		end
		if Seating.taken(seats, p, function(h)
			return mine[h] == true
		end) then
			Machine.handle(p, Event.Taken, now, C, S.rng)
			return
		end
	end
	local v = verdict(p, now, C.RegroupWait)
	if not v then
		return
	end
	if v == Event.Failed then
		LifeParties.loss(p, "nobody got to its places in " .. tostring(Machine.venue(p)))
	end
	if v == Event.Arrived then
		-- a guest who could not get to its seat is set onto it, so the party sits together
		for _, m in p.members do
			local w = m.want
			if w and w.epoch == p.epoch and w.done and not w.ok and w.kind == Want.Seat then
				m.forcedSeat = w.seat
				m.want = { kind = Want.Seat, seat = w.seat, force = true, to = w.to }
			end
		end
	end
	Machine.handle(p, v, now, C, S.rng)
end

-- a guest of a seated party who is not in its seat once its walk is over (a straggler whose walk ended badly after the
-- party sat down) is set onto it, once per seat; a star away from its table (Visit.away) is left where it went
local function seatStragglers(p: Party)
	if not (p.group and Machine.seated(p)) then
		return
	end
	for _, m in p.members do
		local w, seat = m.want, m.seatTarget
		if
			seat
			and m.entered
			and m.forcedSeat ~= seat
			and w
			and w.done
			and not w.away
			and not m.npc.humanoid.SeatPart
		then
			m.forcedSeat = seat
			m.want = { kind = Want.Seat, seat = seat, force = true, to = Machine.venue(p) }
		end
	end
end

LifeSeek.regroupStep = regroupStep
LifeSeek.seek = seek
LifeSeek.toSeatsStep = toSeatsStep
LifeSeek.seatStragglers = seatStragglers

return LifeSeek
