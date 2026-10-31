-- The host desk's rules (brief 29; 6c-design decisions 32-33): party seating and private-room booking, pure Luau over
-- plain values so the offline tests drive them (studio/npc/tests/hostdesk.luau). HostDesk is their runtime; values
-- come from cfg (Kit.Party, passed in, never required).
--
-- Player holds: a table or seat held for players (a party on its way and dining, an invitee, a booking) is held in
-- Claims by an owner made here, marked as a player hold. SeatGroups.view counts such a seat taken and not an NPC
-- party's, so NPC parties skip its table; SeatPrompt.shown leaves the Sit prompt shown on it, so anyone may sit there.
--   HostRules.hold(kind, fields)        -- a new owner record: fields copied, kind set, marked a player hold
--   HostRules.isPlayerHold(owner)       -- whether a Claims owner is one (any other value, an Instance too, is not)
--
-- Groups (decision 32): entries are the players at the desk, each { id, party (their PartyId, "" or nil for none),
-- at (when they reached the desk) }, in a stable order; friends(a, b) says whether two ids are friends. Two entries
-- are linked when they share a party, or are friends who reached the desk within cfg.Window of each other; a group is
-- a chain of links (a connected set) of at least cfg.MinGroup, its ids in entry order, the groups ordered by their
-- first member.
--   HostRules.groups(entries, friends, cfg) -- { { id } }
--
-- Tables: a table is { key, seats = { { occupied, disabled, owner } }, held (a player's place is held there,
-- Setting.held) }. It is free when it has seats, no place is held there and every seat is unoccupied, enabled and
-- unclaimed (no NPC party, player hold or booking holds it).
--   HostRules.tableFree(t)
--   HostRules.fits(tables, size)        -- the free tables seating at least size, by fewest spare seats, then key
--
-- The lead: the host leads a party only to a table on its own floor, within cfg.LeadRise (studs) of the desk's height;
-- any other is sent (the party walks, the marker on the table).
--   HostRules.leads(deskY, goalY, cfg)
--
-- Holds: a hold is { key, at (when it began), members = { id }, arrived }. Each pass gives each member's facts
-- { present (still in the server), place (the grill key of their place, Setting.placeOf, or nil) }. A member who left
-- or whose place is at another table drops out; a member whose place is at the hold's key marks it arrived. It ends:
-- "gone" when no member is left, "done" once arrived and no member's place is there any more (the places ended: the
-- check, Kit.Food.Place.Hold away, a seat at another table), "timeout" when nobody arrived within cfg.ArriveTimeout.
--   HostRules.holdStep(hold, facts, now, cfg) -- the reason it ends, or nil while it holds
--
-- Requests: pending is the list of { id, players, party, size, at } in arrival order.
--   HostRules.handover(pending, picker) -- the requests the NPC host takes now: all of them, in order, when no picker
--                                       -- (a player host's tablet) is set; none while one is
--   HostRules.expired(request, now, cfg) -- whether it has waited past cfg.RequestTimeout
--   HostRules.mayInvite(last, now, cfg)  -- whether a player whose last invite was at last (nil: none) may invite now
--
-- Bookings (decision 33): bookings maps a room id to its booker's id; rooms is the set of room ids.
--   HostRules.bookingOf(bookings, who)  -- the room who has booked, or nil
--   HostRules.book(bookings, who, room, rooms) -- true, or false and why: "NoRoom" (not a room), "Booked" (someone has
--                                       -- it), "HaveOne" (one booking per player); books it on true
--   HostRules.release(bookings, who)    -- frees who's booking (RELEASE, or leaving the server); its room, or nil
--   HostRules.plateLine(wide, room, line, minLine) -- a door plate's name (DECISIONS b29-plates-4): wide, its width at
--                                       -- line high; room, the width the plate gives it: the line it is set at (line
--                                       -- when it fits, else shrunk to fit, not under minLine) and whether it is cut
-- Mirror of studio/npc/HostRules.luau in the project folder.
local HostRules = {}

-- the field marking a player hold among Claims' owners (a code name, not a tunable)
local MARK = "PlayerHold"

function HostRules.hold(kind: string, fields: { [string]: any }?): { [string]: any }
	local owner = table.clone(fields or {})
	owner.kind = kind
	owner[MARK] = true
	return owner
end

function HostRules.isPlayerHold(owner: any): boolean
	return type(owner) == "table" and owner[MARK] == true
end

-- ---------------------------------------------------------------- groups
function HostRules.groups(entries: { { id: any, party: string?, at: number } }, friends: (any, any) -> boolean, cfg)
	: { { any } }
	local n = #entries
	local root = {}
	for i = 1, n do
		root[i] = i
	end
	local function find(i: number): number
		while root[i] ~= i do
			root[i] = root[root[i]]
			i = root[i]
		end
		return i
	end
	for i = 1, n - 1 do
		for j = i + 1, n do
			local a, b = entries[i], entries[j]
			local party = a.party ~= nil and a.party ~= "" and a.party == b.party
			if party or (math.abs(a.at - b.at) <= cfg.Window and friends(a.id, b.id)) then
				local ra, rb = find(i), find(j)
				if ra ~= rb then
					root[math.max(ra, rb)] = math.min(ra, rb)
				end
			end
		end
	end
	local byRoot, out = {}, {}
	for i = 1, n do
		local r = find(i)
		if not byRoot[r] then
			byRoot[r] = {}
			table.insert(out, byRoot[r])
		end
		table.insert(byRoot[r], entries[i].id)
	end
	local groups = {}
	for _, g in out do
		if #g >= cfg.MinGroup then
			table.insert(groups, g)
		end
	end
	return groups
end

-- ---------------------------------------------------------------- tables
function HostRules.tableFree(t): boolean
	if t.held or #t.seats == 0 then
		return false
	end
	for _, s in t.seats do
		if s.occupied or s.disabled or s.owner ~= nil then
			return false
		end
	end
	return true
end

function HostRules.fits(tables, size: number): { string }
	local list = {}
	for _, t in tables do
		if #t.seats >= size and HostRules.tableFree(t) then
			table.insert(list, t)
		end
	end
	table.sort(list, function(a, b)
		if #a.seats ~= #b.seats then
			return #a.seats < #b.seats
		end
		return a.key < b.key
	end)
	local keys = {}
	for _, t in list do
		table.insert(keys, t.key)
	end
	return keys
end

function HostRules.leads(deskY: number, goalY: number, cfg): boolean
	return math.abs(goalY - deskY) <= cfg.LeadRise
end

-- ---------------------------------------------------------------- holds
function HostRules.holdStep(hold, facts: { [any]: { present: boolean, place: string? } }, now: number, cfg): string?
	local kept, seated = {}, false
	for _, id in hold.members do
		local f = facts[id]
		if f and f.present and (f.place == nil or f.place == hold.key) then
			table.insert(kept, id)
			if f.place == hold.key then
				seated = true
			end
		end
	end
	hold.members = kept
	if seated then
		hold.arrived = true
	end
	if #kept == 0 then
		return "gone"
	end
	if hold.arrived and not seated then
		return "done"
	end
	if not hold.arrived and now - hold.at > cfg.ArriveTimeout then
		return "timeout"
	end
	return nil
end

-- ---------------------------------------------------------------- requests
function HostRules.handover(pending: { any }, picker: any?): { any }
	if picker ~= nil then
		return {}
	end
	return table.clone(pending)
end

function HostRules.expired(request, now: number, cfg): boolean
	return now - request.at > cfg.RequestTimeout
end

function HostRules.mayInvite(last: number?, now: number, cfg): boolean
	return last == nil or now - last >= cfg.InviteGap
end

-- ---------------------------------------------------------------- bookings
function HostRules.bookingOf(bookings: { [string]: any }, who: any): string?
	for room, by in bookings do
		if by == who then
			return room
		end
	end
	return nil
end

function HostRules.book(bookings: { [string]: any }, who: any, room: string, rooms: { [string]: boolean })
	: (boolean, string?)
	if not rooms[room] then
		return false, "NoRoom"
	end
	if bookings[room] ~= nil then
		return false, "Booked"
	end
	if HostRules.bookingOf(bookings, who) then
		return false, "HaveOne"
	end
	bookings[room] = who
	return true, nil
end

function HostRules.release(bookings: { [string]: any }, who: any): string?
	local room = HostRules.bookingOf(bookings, who)
	if room then
		bookings[room] = nil
	end
	return room
end

function HostRules.plateLine(wide: number, room: number, line: number, minLine: number): (number, boolean)
	if wide <= room then
		return line, false
	end
	local size = math.max(minLine, line * room / wide)
	return size, wide * size / line > room
end

return HostRules
