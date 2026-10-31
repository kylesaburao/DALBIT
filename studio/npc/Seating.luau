-- Where a party sits (phase 6a): choosing a free seat group for a party and keeping tables free for players. Pure
-- Luau over a plain view of the seat groups the runtime builds each time it asks, so the offline tests drive it.
--
-- A group is one table's seats (a grill table, a private room's table, a run of counter or bar stools, an UMBRA
-- cluster or booth), described as
--   { key = any, zone = string, venue = string, capacity = number, free = number, kept = number?, npc = boolean,
--     player = boolean, room = any? }
-- free: its seats with no occupant and no claim; kept: its empty seats a player hold reserves (a booked room, a table
-- held for a party on its way: SeatGroups.view); npc: an NPC party holds it; player: a player sits at it or stands
-- next to it; room: the private room it stands in (nil outside one). A free table is one nobody holds or uses:
-- free == capacity, not npc, not player. A reserved table nobody sits at (free + kept == capacity) is taken to an NPC
-- party, a celebrity's too, which picks another table, but counts as free for the seat reserve: a reservation never
-- uses up the zone's floor nor sends a party home (brief 29 answer 5, the user).
--
-- The seat reserve (the user's round 1, rec): players always find a table. Every zone keeps cfg.FreeTablesFloor
-- tables free (or all of them, in a zone that small), so an NPC party takes a table only when one more stays free
-- after it; and NPC customers number at most cfg.Cap and at most the house's seats less cfg.SeatsPerPlayer per player
-- (Population.customersMax). When players sit at a zone's free tables, Seating.evictions names the zones where NPC
-- parties should leave early to give tables back.
--
--   Seating.stats(groups)                     -- { [zone] = { tables, freeTables (free for the reserve), npcTables } }
--   Seating.required(tables, cfg)             -- free tables a zone of that many tables keeps
--   Seating.choose(groups, venue, size, cfg, rng, zones, opts) -- a free group in venue for a party of size, or nil;
--                                             -- zones (nil: any): { [zone] = weight }, the only zones it may take, one
--                                             -- of those with a fit drawn by weight (a celebrity's lower private room
--                                             -- or terrace grill, decision 51); the free tables' floor holds in them
--                                             -- too. opts (nil: one table holding size; a whole celebrity group's,
--                                             -- brief 23 b3): least, a table holding at least that many fits too (the
--                                             -- rest stand); pairs, two free tables of one room (the same room) fit
--                                             -- as one when together they hold size: then the result is
--                                             -- { pair = { a, b }, zone, venue, capacity (theirs together) }, and both
--                                             -- count against the zone's floor
--   Seating.evictions(groups, cfg)            -- { [zone] = parties to send home } where the floor is broken
--   Seating.taken(seats, party, isMember)     -- whether a party's chosen table was taken on its way (brief 29 answer
--                                             -- 7, the user: no party is tied to a table till it sits): seats are
--                                             -- { occupant, owner } (Seat.Occupant, its Claims owner); taken when a seat
--                                             -- is claimed by anyone but the party (a player hold, a booking) or sat on
--                                             -- by anyone isMember(occupant) does not know (a player)
-- Mirror of studio/npc/Seating.luau in the project folder.
local Seating = {}

-- the shared weighted pick: by instance in the place, by path in the offline tests
local Machine = require(if script then script.Parent.Machine else "./Machine")

export type Group = { key: any, zone: string, venue: string, capacity: number, free: number, kept: number?,
	npc: boolean, player: boolean, room: any? }
export type Stat = { tables: number, freeTables: number, npcTables: number }

local function isFree(g: Group): boolean
	return g.free >= g.capacity and not g.npc and not g.player
end

-- free but for a reservation nobody sits at: what the seat reserve counts
local function unsat(g: Group): boolean
	return g.free + (g.kept or 0) >= g.capacity and not g.npc
end

function Seating.stats(groups: { Group }): { [string]: Stat }
	local out = {}
	for _, g in groups do
		local s = out[g.zone]
		if not s then
			s = { tables = 0, freeTables = 0, npcTables = 0 }
			out[g.zone] = s
		end
		s.tables += 1
		if unsat(g) and not g.player then
			s.freeTables += 1
		end
		if g.npc then
			s.npcTables += 1
		end
	end
	return out
end

function Seating.required(tables: number, cfg): number
	return math.min(tables, cfg.FreeTablesFloor)
end

-- The groups that fit best (the fewest seats off the party's size; cfg.SeatSlack more still count as a fit, so
-- parties spread over the floor rather than packing the smallest tables), then one of them at random. With zones,
-- only their groups fit, and the zone is drawn first by weight among those with a fit.
function Seating.choose(groups: { Group }, venue: string, size: number, cfg, rng, zones: { [string]: number }?,
	opts: { least: number?, pairs: boolean? }?): any?
	local stats = Seating.stats(groups)
	local least = opts and opts.least or size
	local function open(g: Group): boolean
		return g.venue == venue and isFree(g) and (not zones or (zones[g.zone] or 0) > 0)
	end
	-- whether taking n more of the zone's free tables keeps its floor
	local function spare(zone: string, n: number): boolean
		local s = stats[zone]
		return s.freeTables - n >= Seating.required(s.tables, cfg)
	end
	local fits = {}
	for _, g in groups do
		if open(g) and g.capacity >= math.min(size, least) and spare(g.zone, 1) then
			table.insert(fits, g)
		end
	end
	if opts and opts.pairs then
		-- each room's free tables, in the groups' order; any two of one room holding size together
		local rooms, order = {}, {}
		for _, g in groups do
			if g.room ~= nil and open(g) then
				if not rooms[g.room] then
					rooms[g.room] = {}
					table.insert(order, g.room)
				end
				table.insert(rooms[g.room], g)
			end
		end
		for _, room in order do
			local list = rooms[room]
			for i = 1, #list - 1 do
				for j = i + 1, #list do
					local a, b = list[i], list[j]
					if a.zone == b.zone and a.capacity + b.capacity >= size and spare(a.zone, 2) then
						table.insert(fits, { pair = { a, b }, key = a.key, zone = a.zone, venue = a.venue,
							capacity = a.capacity + b.capacity })
					end
				end
			end
		end
	end
	if zones and #fits > 0 then
		local weights = {}
		for _, g in fits do
			weights[g.zone] = zones[g.zone]
		end
		local zone = Machine.pick(weights, rng)
		local inZone = {}
		for _, g in fits do
			if g.zone == zone then
				table.insert(inZone, g)
			end
		end
		fits = inZone
	end
	local best = math.huge
	for _, g in fits do
		best = math.min(best, math.abs(g.capacity - size))
	end
	local pool = {}
	for _, g in fits do
		if math.abs(g.capacity - size) <= best + cfg.SeatSlack then
			table.insert(pool, g)
		end
	end
	if #pool == 0 then
		return nil
	end
	return pool[rng:NextInteger(1, #pool)]
end

-- Evictions count only tables players sit at: a player standing by a free table (player, nothing taken) keeps NPCs
-- from choosing it but never sends a party home, so a player walking past a zone at its floor evicts nobody.
function Seating.evictions(groups: { Group }, cfg): { [string]: number }
	local free = {}
	for _, g in groups do
		if unsat(g) then
			free[g.zone] = (free[g.zone] or 0) + 1
		end
	end
	local out = {}
	for zone, s in Seating.stats(groups) do
		local short = Seating.required(s.tables, cfg) - (free[zone] or 0)
		if short > 0 and s.npcTables > 0 then
			out[zone] = math.min(short, s.npcTables)
		end
	end
	return out
end

function Seating.taken(seats: { { occupant: any, owner: any } }, party: any, isMember: (any) -> boolean): boolean
	for _, s in seats do
		if (s.owner ~= nil and s.owner ~= party) or (s.occupant ~= nil and not isMember(s.occupant)) then
			return true
		end
	end
	return false
end

return Seating
