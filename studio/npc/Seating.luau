-- Where a party sits (phase 6a): choosing a free seat group for a party and keeping tables free for players. Pure
-- Luau over a plain view of the seat groups the runtime builds each time it asks, so the offline tests drive it.
--
-- A group is one table's seats (a grill table, a private room's table, a run of counter or bar stools, an UMBRA
-- cluster or booth), described as
--   { key = any, zone = string, venue = string, capacity = number, free = number, kept = number?, npc = boolean,
--     player = boolean }
-- free: its seats with no occupant and no claim; kept: its empty seats a player hold reserves (a booked room, a table
-- held for a party on its way: SeatGroups.view); npc: an NPC party holds it; player: a player sits at it or stands
-- next to it. A free table is one nobody holds or uses: free == capacity, not npc, not player. A reserved table nobody
-- sits at (free + kept == capacity) is taken to an NPC party, which picks another table, but counts as free for the
-- seat reserve: a reservation never uses up the zone's floor nor sends a party home (brief 29 answer 5, the user).
--
-- The seat reserve (the user's round 1, rec): players always find a table. Every zone keeps cfg.FreeTablesFloor
-- tables free (or all of them, in a zone that small), so an NPC party takes a table only when one more stays free
-- after it; and NPC customers number at most cfg.Cap and at most the house's seats less cfg.SeatsPerPlayer per player
-- (Population.customersMax). When players sit at a zone's free tables, Seating.evictions names the zones where NPC
-- parties should leave early to give tables back.
--
--   Seating.stats(groups)                     -- { [zone] = { tables, freeTables (free for the reserve), npcTables } }
--   Seating.required(tables, cfg)             -- free tables a zone of that many tables keeps
--   Seating.choose(groups, venue, size, cfg, rng) -- a free group in venue for a party of size, or nil
--   Seating.evictions(groups, cfg)            -- { [zone] = parties to send home } where the floor is broken
--   Seating.taken(seats, party, isMember)     -- whether a party's chosen table was taken on its way (brief 29 answer
--                                             -- 7, the user: no party is tied to a table till it sits): seats are
--                                             -- { occupant, owner } (Seat.Occupant, its Claims owner); taken when a seat
--                                             -- is claimed by anyone but the party (a player hold, a booking) or sat on
--                                             -- by anyone isMember(occupant) does not know (a player)
-- Mirror of studio/npc/Seating.luau in the project folder.
local Seating = {}

export type Group = { key: any, zone: string, venue: string, capacity: number, free: number, kept: number?,
	npc: boolean, player: boolean }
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

-- The groups that fit best (the least spare seats; cfg.SeatSlack more spare seats still count as a fit, so parties
-- spread over the floor rather than packing the smallest tables), then one of them at random.
function Seating.choose(groups: { Group }, venue: string, size: number, cfg, rng): Group?
	local stats = Seating.stats(groups)
	local fits, best = {}, math.huge
	for _, g in groups do
		if g.venue == venue and g.capacity >= size and isFree(g) then
			local s = stats[g.zone]
			if s.freeTables - 1 >= Seating.required(s.tables, cfg) then
				table.insert(fits, g)
				best = math.min(best, g.capacity - size)
			end
		end
	end
	local pool = {}
	for _, g in fits do
		if g.capacity - size <= best + cfg.SeatSlack then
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
