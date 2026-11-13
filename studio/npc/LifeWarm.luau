--!strict
-- The house's warm start (6b3-L, the Life split): at server start, and on a new Building, the house fills at once, each
-- party placed in its seats (or on its pit spots) part-way through its stay (HouseRules.warm), without walking: as
-- many arrivals as the crowd level's cap allows (Population.customersMax and arrival's warm draw), each placed or
-- removed; a party in Wait orders, one in Stay has its meal laid once the food runtime is up (warmServe); the guests'
-- builds are spread SpawnGap apart.
--
--   LifeWarm.warm(now)
-- Kit values: Kit.Npc (SpawnGap).
-- Mirror of studio/npc/LifeWarm.luau in the project folder.
local Players = game:GetService("Players")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local LifeBuilding = require(DalbitNpcs.LifeBuilding) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeClub = require(DalbitNpcs.LifeClub) :: any
local LifeParties = require(DalbitNpcs.LifeParties) :: any
local LifeWalkers = require(DalbitNpcs.LifeWalkers) :: any
local Food = require(DalbitNpcs.LifeFood) :: any

local Kit, Seating, Population = D.Kit, D.Seating, D.Population
local Claims, SeatGroups, NpcBody, NpcWalk, HouseRules = D.Claims, D.SeatGroups, D.NpcBody, D.NpcWalk, D.HouseRules
local ClubSpots = D.ClubSpots
local C = Kit.Npc
local Want, State = N.Want, N.State
local facing = NpcBody.facing
local planOf = LifeGeo.planOf
local clubberStay = LifeLinks.clubberStay
local isClub = LifeBuilding.isClub
local spots, djAt = LifePlaces.spots, LifePlaces.djAt
local freeSpots, takeSpot = LifeClub.freeSpots, LifeClub.takeSpot
local newParty = LifeParties.newParty
local removeParty, setWants = LifeParties.removeParty, LifeParties.setWants
local guestThread = LifeWalkers.guestThread

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifeWarm = {}

-- the house fills at once, each party in its seats (or on its pit spots) part-way through its stay, without walking
local function warm(now: number)
	local view = SeatGroups.view(S.groups, Players:GetPlayers(), function(owner)
		return S.partySet[owner] == true
	end, C)
	local starts = {}
	-- at most the level's Cap parties fit (each holds a guest at least); a draw that can't be placed is another try
	for _ = 1, Population.customersMax(0, S.seatsTotal, C, S.crowdScale) do
		local customers = 0
		for _, p in S.parties do
			customers += p.size
		end
		local a = Population.arrival(S.pop, {
			players = #Players:GetPlayers(),
			customers = customers,
			seats = S.seatsTotal,
			canSeat = function(venue, size)
				if isClub(venue) then
					return #freeSpots() >= size
				end
				return Seating.choose(view, venue, size, C, S.rng) ~= nil
			end,
			scale = S.crowdScale,
		}, now, C, S.rng, true)
		if a then
			local p = newParty(a, now)
			local venue = a.itinerary[1]
			local placed = false
			if isClub(venue) then
				local free = freeSpots()
				if #free >= #p.members then
					for _, m in p.members do
						local i = takeSpot(free, m.clubber)
						Claims.claim(ClubSpots.key(Kit.ClubLife.Venue, i), p)
						m.spot, m.at = i, venue
						m.enterAt = facing(spots[i], djAt)
					end
					placed = true
				end
			else
				local g = Seating.choose(view, venue, p.size, C, S.rng)
				if g then
					g.npc, g.free = true, 0
					for _, s in g.group.seats do
						Claims.claim(s, p)
					end
					p.group = g.group
					local _, y = planOf(g.group.centre)
					p.area = HouseRules.area(g.group.zone, y, C)
					local seats = SeatGroups.seats(g.group)
					for k, m in p.members do
						local seat = seats[k]
						-- a bench seat is entered where it is taken from (SeatGroups.bench: a U booth's open end)
						local bench = SeatGroups.bench(seat, S.cfg, NpcWalk.approaches)
						local first = if bench ~= nil then bench.from else seat
						local points = if bench ~= nil
							then bench.points
							else SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches)
						local at = points[1] or (first.Position - Vector3.new(0, first.Size.Y / 2, 0))
						m.enterAt = facing(at, seat.Position)
						m.at = venue
						m.seatTarget, m.forcedSeat = seat, seat
						m.want = { kind = Want.Seat, seat = seat, force = true, to = venue }
					end
					placed = true
				end
			end
			if placed then
				HouseRules.warm(p, now, C, S.rng)
				p.entered, p.seen = true, p.state
				if p.state == State.Wait then
					Food.orderFood(p, now)
				elseif p.state == State.Stay then
					p.warmServe = true -- its food is laid by kitchenStep once the food runtime is up (FoodBus.keyOf)
				end
				if isClub(venue) then
					p.clubVenue = venue
					clubberStay(p, now)
					setWants(p, function()
						return { kind = Want.Club }
					end)
				end
				for _, m in p.members do
					table.insert(starts, m)
				end
			else
				removeParty(p)
			end
		end
	end
	-- the guests' builds, spread out
	task.spawn(function()
		for _, m in starts do
			if not S.alive then
				return
			end
			task.spawn(guestThread, m)
			task.wait(C.SpawnGap)
		end
	end)
end

LifeWarm.warm = warm

return LifeWarm
