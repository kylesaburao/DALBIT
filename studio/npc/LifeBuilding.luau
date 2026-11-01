--!strict
-- The Building's tables and doors as the house life sees them (6b3-L, the Life split): the seat groups (SeatGroups.scan)
-- with their private rooms, the seats per zone and in all, ECLIPSE's seats and the swing doors by venue. The results are
-- LifeState's (groups, seatsByZone, seatsTotal, clubSeats, doors), replaced at each scan.
--
--   LifeBuilding.scan(b)          -- scan Building b: S.groups (each private-room table's room, Kit.Npc.PrivateRooms and
--                                 -- HouseRules.roomAt, for a whole celebrity group's room pair), S.seatsByZone,
--                                 -- S.seatsTotal, S.clubSeats (the seats of club venues' groups), S.doors (each door
--                                 -- Kit.Npc.Doors names, found under b, -> its venue)
--   LifeBuilding.isClub(venue)    -- whether venue is a club venue (Kit.Npc.Venues' club)
--   LifeBuilding.doorVenue        -- venue -> true when it has swing doors (Kit.Npc.Doors)
-- Kit values: Kit.Npc (Doors, Venues, PrivateRooms).
-- Mirror of studio/npc/LifeBuilding.luau in the project folder.
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any

local SeatGroups, HouseRules = D.SeatGroups, D.HouseRules
local C = D.Kit.Npc
local planOf = LifeGeo.planOf

local LifeBuilding = {}

local doorVenue: { [string]: boolean } = {} -- venue -> true when it has swing doors
for _, venue in C.Doors do
	doorVenue[venue] = true
end

local function isClub(venue: string?): boolean
	local v = venue and C.Venues[venue]
	return v ~= nil and v.club == true
end

local function scan(b: any)
	S.groups = SeatGroups.scan(b, C)
	S.seatsByZone, S.seatsTotal, S.clubSeats, S.doors = {}, 0, {}, {}
	for _, g in S.groups do
		-- the private room a table stands in (Kit.Npc.PrivateRooms), for a whole celebrity group's room pair
		if g.zone == C.PrivateRooms.zone then
			local x, y = planOf(g.centre)
			g.room = HouseRules.roomAt({ x, y }, C.PrivateRooms.rooms)
		end
		S.seatsByZone[g.zone] = (S.seatsByZone[g.zone] or 0) + g.capacity
		S.seatsTotal += g.capacity
		if isClub(g.venue) then
			for _, s in g.seats do
				table.insert(S.clubSeats, s)
			end
		end
	end
	for name, venue in C.Doors do
		local d = b:FindFirstChild(name, true)
		if d then
			S.doors[d] = venue
		end
	end
end

LifeBuilding.doorVenue = doorVenue
LifeBuilding.isClub = isClub
LifeBuilding.scan = scan

return LifeBuilding
