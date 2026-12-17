--!strict
-- The host desk's rules (brief 29; 6c-design decisions 32-33): party seating and private-room booking, pure Luau over
-- plain values so the offline tests drive them (studio/npc/tests/hostdesk.luau). HostDesk is their runtime; values
-- come from cfg (Kit.Party, passed in, never required).
--
-- Player holds: a table or seat held for players (a party on its way and dining, an invitee, a booking) is held in
-- Claims by an owner made here, marked as a player hold. SeatGroups.view counts such a seat taken and not an NPC
-- party's, so NPC parties skip its table; SeatPrompt.shown leaves the Sit prompt shown on it, so anyone may sit there.
--   HostRules.hold(kind, fields)        -- a new owner record: fields copied, kind set, marked a player hold
--   HostRules.isPlayerHold(owner)       -- whether a Claims owner is one (any other value, an Instance too, is not)
--   HostRules.reservations(holds, seatsOf?) -- active Join seats, plus whole parties when releasing a room
--   HostRules.refreshRequest(request, present) -- keep only present members and update the size; false if empty
--   HostRules.vipBound(pending, isVip)  -- the pending requests whose first player isVip, in order (the VIP host's SEAT)
--
-- Desks (brief 68 (a)): the house has a main desk (key cfg.Desks.Main, the default wherever a desk is optional) and
-- others by key, each a spot { key, x, y, z } (its point's world position). Each desk groups, offers and leads alone;
-- rooms, holds and JOIN MY TABLE are the house's, the same from every desk.
--   HostRules.deskKey(desk?, cfg)       -- the desk's key: desk, else cfg.Desks.Main
--   HostRules.deskAt(spots, x, y, z, cfg) -- the key of the desk a player at (x, y, z) stands at: within cfg.DeskReach,
--                                       -- flat, of its spot and on its floor (leads, below), the nearest when two are;
--                                       -- nil at none
--   HostRules.leaderFor(leaders, desk?, deskY, goalY, cfg) -- who leads to a goal at goalY from the desk at deskY:
--                                       -- that desk's own leader (leaders by key), when the goal is on the desk's
--                                       -- floor (leads); nil sends the party (no leader there, or another floor)
--   HostRules.knownDesk(key, cfg, present) -- whether key names a desk: one Kit names (cfg.Desks.Main, SkyCar) or one
--                                       -- in present (the desks there now, by key); HostDesk warns on any other
--   HostRules.deskSites(sites, cfg)     -- the desk sites to use, from sites = { { name, attachment, key } } (each tagged
--                                       -- instance in the Workspace: its full name, whether it is an Attachment, its
--                                       -- key attribute): the chosen site's index by key, and the skipped ones
--                                       -- { { name, reason (one of SiteSkip), other (Twice: the chosen site's name) } }.
--                                       -- A site that is no Attachment, has no string key or the main desk's key is
--                                       -- skipped; of sites sharing a key the one first by name is chosen, the same
--                                       -- every pass, and the rest skipped
--   HostRules.SiteSkip                  -- why a site is skipped: NotAttachment, NoKey, MainKey, Twice
--
-- Groups (decision 32): entries are the players at the desks, each { id, party (their PartyId, "" or nil for none),
-- at (when they reached the desk), desk (its key; nil counts as one desk) }, in a stable order; friends(a, b) says
-- whether two ids are friends. Two entries are linked when they stand at the same desk and share a party, or are
-- friends who reached it within cfg.Window of each other; a group is a chain of links (a connected set) of at least
-- cfg.MinGroup, its ids in entry order, the groups ordered by their first member.
--   HostRules.groups(entries, friends, cfg) -- { { id } }
--
-- Tables: a table is { key, seats = { { occupied, disabled, owner } }, held (a player's place is held there,
-- Setting.held) }. It is free when it has seats, no place is held there and every seat is unoccupied, enabled and
-- unclaimed (no NPC party, player hold or booking holds it), except that for a request whose members include a room's
-- booker the seats their own booking holds count as free (the booker's party may be led to the booker's room).
--   HostRules.tableFree(t, members?)    -- members: the request's ids (nil: nobody's booking is theirs)
--   HostRules.ownBooking(t, members?)   -- whether some seat is held by a booking of one of members
--   HostRules.fits(tables, size, members?) -- the free tables seating at least size: those in members' own booked room
--                                       -- first, then by fewest spare seats, then key
--
-- The lead: the host leads a party only to a table on its own floor, within cfg.LeadRise (studs) of the desk's height;
-- any other is sent (the party walks, the marker on the table).
--   HostRules.leads(deskY, goalY, cfg)
--
-- Holds: a hold is { key, at (when it began), members = { id }, arrived (any member has sat), seated (id -> true for
-- each member whose place has been at the key) }. Each pass gives each member's facts { present (still in the
-- server), place (the grill key of their place, Setting.placeOf, or nil) }, and each member is judged alone:
--   a member who left, or whose place is at another table, drops out;
--   a member whose place is at the key is seated (and the hold arrived);
--   a seated member whose place there has ended (the check, Kit.Food.Place.Hold away) is finished and drops out;
--   a member not yet seated is on the way, and drops out once cfg.ArriveTimeout has passed since the hold began.
-- It ends when no member is left: Ends.Done when someone sat (every seated member finished, nobody still on the
-- way), Ends.Timeout when nobody sat and the wait ran out, Ends.Gone when they all left first. So a member still walking keeps
-- the table after another has paid and left. The caller clears what each dropped member was held for.
--   HostRules.holdStep(hold, facts, now, cfg) -- the reason it ends (one of Ends), or nil while it holds
--   HostRules.Ends                      -- why a hold ends: Done, Timeout, Gone (above) and Released (its last member
--                                       -- left it at RELEASE, clearRoom); Done, Gone and Released are quiet ends
--
-- Requests: pending is the list of { id, players, party, size, at } in arrival order.
--   HostRules.handover(pending, picker) -- the requests the NPC host takes now: all of them, in order, when no picker
--                                       -- (a player host's tablet) is set; none while one is
--   HostRules.expired(request, now, cfg) -- whether it has waited past cfg.RequestTimeout
--   HostRules.expiredOf(pending, now, cfg) -- the expired requests, picker or not (they are dropped, never assigned)
--   HostRules.mayInvite(last, now, cfg)  -- whether a player whose last invite was at last (nil: none) may invite now
--
-- The Party remote (Kit.Party.Remote): a client's message is (verb, arg). Its verbs are Kit.Party.Verbs' client-to-server
-- ones (Table, Book, Release, Invite, Join, Decline); HostDesk's shared limiter (DalbitShared.Limiter) holds each
-- player to one message of a verb per gap.
--   HostRules.requestGaps(verbs, gap)   -- the limiter's gaps: gap for each client-to-server verb, nothing else
--   HostRules.partyVerb(action, gaps)   -- the verb, or nil and why it is dropped (one of Dropped): NotText when the
--                                       -- action is not a string, NoVerb when it is a string with no gap
--   HostRules.admit(action, gaps, allow, say) -- the verb to act on, or nil: a dropped action is warned through
--                                       -- say(reason, message) under its fixed reason (never the client's value) and
--                                       -- never reaches allow; a verb goes to allow(verb) (the limiter, which records
--                                       -- it when it lets it through)
--   HostRules.Dropped                   -- why a message is dropped before the limiter: NotText, NoVerb
--
-- JOIN MY TABLE: invites maps an id to { from, to, key, at }.
--   HostRules.addInvite(invites, id, inv) -- records it as its invitee's one pending invite; the ids it replaced
--   HostRules.inviteRefusal(toPlace, key) -- why an invite to a player whose place is at toPlace is refused: "There"
--                                       -- when it is already at the inviter's key, else nil
--   HostRules.acceptRefusal(busy, place) -- why a JOIN is refused: "Busy" (waiting or held for already), "Place" (they
--                                       -- have a place at a table), else nil: one hold, one lead, one LedTable each
--
-- Bookings (decision 33): bookings maps a room id to its booker's id; rooms is the set of room ids.
--   HostRules.bookingOf(bookings, who)  -- the room who has booked, or nil
--   HostRules.book(bookings, who, room, rooms) -- true, or false and why: "NoRoom" (not a room), "Booked" (someone has
--                                       -- it), "HaveOne" (one booking per player); books it on true
--   HostRules.release(bookings, who)    -- frees who's booking (RELEASE, or leaving the server); its room, or nil
--   HostRules.clearRoom(keys, booker, holds, holdOf, dropOut, unassign) -- RELEASE clears the room (brief 29 item 9,
--                                       -- the user's "Release clears it"): at each of its table keys, the booker
--                                       -- leaves every hold there they are a member of (holdOf(hold): its key and its
--                                       -- own live members list, from which they are removed; then
--                                       -- dropOut(hold, empty), empty when nobody is left, so the caller ends it; the
--                                       -- others keep it) and the booker's place there goes (unassign(key, booker)),
--                                       -- as if they had never sat there
--   HostRules.plateLine(wide, room, line, minLine) -- a door plate's name (DECISIONS b29-plates-4): wide, its width at
--                                       -- line high; room, the width the plate gives it: the line it is set at (line
--                                       -- when it fits, else shrunk to fit, not under minLine; whole px, floored) and whether it
--                                       -- is cut at that size
-- Names: HostRules.Kind (a player hold's kind: Party, Join, Book) and HostRules.Reason (HostDesk's and HostCalls'
-- refusals: NoRequest, NotFree, NoPlayer, NotSeated, TooSoon, NoInvite, Gone, Full).
-- Types: Request and Hold (the records HostDesk keeps, above; HostDesk and HostCalls share them), Seat, TableView,
-- PartyVerbs, Gaps, DeskSpot, DeskSite, SiteSkipped.
-- Mirror of studio/npc/HostRules.luau in the project folder.
local HostRules = {}

-- a table as the desk sees it (the Tables section above)
export type Seat = { occupied: boolean?, disabled: boolean?, owner: any }
export type TableView = { key: string, seats: { Seat }, held: boolean? }

-- the Party remote's client-to-server verbs (Kit.Party.Verbs' names for them) and the limiter's gaps
export type PartyVerbs = {
	Table: string,
	Book: string,
	Release: string,
	Invite: string,
	Join: string,
	Decline: string,
}
export type Gaps = { [string]: number }

-- a desk's place, a tagged desk site and a skipped one (Desks above)
export type DeskSpot = { key: string, x: number, y: number, z: number }
export type DeskSite = { name: string, attachment: boolean, key: unknown }
export type SiteSkipped = { name: string, reason: string, other: string? }

-- a pending request and a hold as HostDesk keeps them (Requests and Holds above): a request's desk is its desk's key; a
-- hold's kind is Party or Join, its owner its Claims owner (hold), seat an invitee's chair
export type Request = { id: number, players: { Player }, party: string, size: number, at: number, desk: string }
-- a hold as holdStep judges it, its members' ids of any kind (the offline tests' are strings)
export type HoldOf<M> = { key: string, at: number, members: { M }, arrived: boolean, seated: { [M]: boolean }? }
export type Hold = {
	id: number,
	kind: string,
	key: string,
	at: number,
	members: { Player },
	arrived: boolean,
	owner: any,
	seat: Instance?,
	seated: { [Player]: boolean }?,
}

HostRules.Dropped = table.freeze({
	NotText = "NotText",
	NoVerb = "NoVerb",
})

-- each drop's warning, said once per reason (the client's value is never in it)
local DROPPED_SAY: { [string]: string } = table.freeze({
	[HostRules.Dropped.NotText] = "HostDesk: a Party message whose verb is not text is dropped",
	[HostRules.Dropped.NoVerb] = "HostDesk: a Party message with no such verb is dropped",
})

HostRules.Kind = table.freeze({
	Party = "Party",
	Join = "Join",
	Book = "Book",
})

HostRules.Reason = table.freeze({
	NoRequest = "NoRequest",
	NotFree = "NotFree",
	NoPlayer = "NoPlayer",
	NotSeated = "NotSeated",
	TooSoon = "TooSoon",
	NoInvite = "NoInvite",
	Gone = "Gone",
	Full = "Full",
})

HostRules.SiteSkip = table.freeze({
	NotAttachment = "NotAttachment",
	NoKey = "NoKey",
	MainKey = "MainKey",
	Twice = "Twice",
})

HostRules.Ends = table.freeze({
	Done = "done",
	Timeout = "timeout",
	Gone = "gone",
	Released = "released",
})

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

-- A Join remains an individual reservation even when a party or booking masks it in Claims.
function HostRules.reservations(holds: { Hold }, seatsOf: ((string) -> { Seat })?): { [any]: any }
	local owners: { [any]: any } = {}
	for _, h in holds do
		if h.kind == HostRules.Kind.Join and h.seat ~= nil then
			owners[h.seat] = h.owner
		elseif seatsOf ~= nil and h.kind == HostRules.Kind.Party then
			for _, seat in seatsOf(h.key) do
				if owners[seat] == nil then
					owners[seat] = h.owner
				end
			end
		end
	end
	return owners
end

function HostRules.refreshRequest(r: Request, present: (Player) -> boolean): boolean
	local kept = {}
	for _, player in r.players do
		if present(player) then
			table.insert(kept, player)
		end
	end
	r.players, r.size = kept, #kept
	return #kept > 0
end

-- ---------------------------------------------------------------- groups
function HostRules.groups(
	entries: { { id: any, party: string?, at: number, desk: string? } },
	friends: (any, any) -> boolean,
	cfg
): { { any } }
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
			-- friends are asked about only for two at one desk
			if a.desk == b.desk and (party or (math.abs(a.at - b.at) <= cfg.Window and friends(a.id, b.id))) then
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
-- whether owner is a booking whose booker is one of members
local function ownBook(owner: any, members: { any }?): boolean
	return members ~= nil
		and HostRules.isPlayerHold(owner)
		and owner.kind == HostRules.Kind.Book
		and owner.booker ~= nil
		and table.find(members, owner.booker) ~= nil
end

function HostRules.tableFree(t: TableView, members: { any }?): boolean
	if t.held or #t.seats == 0 then
		return false
	end
	for _, s in t.seats do
		if s.occupied or s.disabled or (s.owner ~= nil and not ownBook(s.owner, members)) then
			return false
		end
	end
	return true
end

function HostRules.ownBooking(t: TableView, members: { any }?): boolean
	for _, s in t.seats do
		if ownBook(s.owner, members) then
			return true
		end
	end
	return false
end

function HostRules.fits(tables: { TableView }, size: number, members: { any }?): { string }
	local list, own = {}, {}
	for _, t in tables do
		if #t.seats >= size and HostRules.tableFree(t, members) then
			table.insert(list, t)
			own[t] = HostRules.ownBooking(t, members)
		end
	end
	table.sort(list, function(a, b)
		if own[a] ~= own[b] then
			return own[a]
		end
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

-- ---------------------------------------------------------------- desks
function HostRules.deskKey(desk: string?, cfg): string
	return if desk ~= nil then desk else cfg.Desks.Main
end

function HostRules.deskAt(spots: { DeskSpot }, x: number, y: number, z: number, cfg): string?
	local best, bestFlat = nil, math.huge
	for _, d in spots do
		local flat = math.sqrt((x - d.x) ^ 2 + (z - d.z) ^ 2)
		if flat <= cfg.DeskReach and HostRules.leads(d.y, y, cfg) and flat < bestFlat then
			best, bestFlat = d.key, flat
		end
	end
	return best
end

function HostRules.leaderFor<L>(leaders: { [string]: L }, desk: string?, deskY: number, goalY: number, cfg): L?
	if not HostRules.leads(deskY, goalY, cfg) then
		return nil
	end
	return leaders[HostRules.deskKey(desk, cfg)]
end

function HostRules.knownDesk(key: string, cfg, present: { [string]: any }): boolean
	return key == cfg.Desks.Main or key == cfg.Desks.SkyCar or present[key] ~= nil
end

function HostRules.deskSites(sites: { DeskSite }, cfg): ({ [string]: number }, { SiteSkipped })
	local chosen: { [string]: number } = {}
	local skipped: { SiteSkipped } = {}
	local S = HostRules.SiteSkip
	local keyed: { [number]: string } = {} -- each usable site's key
	for i, site in sites do
		local key = site.key
		if not site.attachment then
			table.insert(skipped, { name = site.name, reason = S.NotAttachment })
		elseif type(key) ~= "string" then
			table.insert(skipped, { name = site.name, reason = S.NoKey })
		elseif key == cfg.Desks.Main then
			table.insert(skipped, { name = site.name, reason = S.MainKey })
		else
			keyed[i] = key
			local j = chosen[key]
			if j == nil or site.name < sites[j].name then
				chosen[key] = i
			end
		end
	end
	for i = 1, #sites do
		local key = keyed[i]
		local j = if key ~= nil then chosen[key] else nil
		if j ~= nil and j ~= i then
			table.insert(skipped, { name = sites[i].name, reason = S.Twice, other = sites[j].name })
		end
	end
	return chosen, skipped
end

-- ---------------------------------------------------------------- holds
function HostRules.holdStep<M>(
	hold: HoldOf<M>,
	facts: { [M]: { present: boolean, place: string? } },
	now: number,
	cfg
): string?
	local seated: { [M]: boolean } = hold.seated or {}
	hold.seated = seated
	local late = now - hold.at > cfg.ArriveTimeout
	local kept, timedOut = {}, false
	for _, id in hold.members do
		local f = facts[id]
		if f and f.present and f.place == hold.key then
			seated[id] = true
			hold.arrived = true
			table.insert(kept, id)
		elseif f and f.present and f.place == nil and not seated[id] then
			if late then
				timedOut = true
			else
				table.insert(kept, id) -- on the way
			end
		end
		-- else: left, at another table, or seated and finished
	end
	hold.members = kept
	if #kept > 0 then
		return nil
	end
	local E = HostRules.Ends
	return if hold.arrived then E.Done elseif timedOut then E.Timeout else E.Gone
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

-- the requests whose first player passes isVip (the VIP pass's holders: they are bound for the VIP booths), in the
-- order given (arrival order)
function HostRules.vipBound(pending: { any }, isVip: (any) -> boolean): { any }
	local out = {}
	for _, r in pending do
		if r.players[1] ~= nil and isVip(r.players[1]) then
			table.insert(out, r)
		end
	end
	return out
end

function HostRules.expiredOf(pending: { any }, now: number, cfg): { any }
	local out = {}
	for _, r in pending do
		if HostRules.expired(r, now, cfg) then
			table.insert(out, r)
		end
	end
	return out
end

function HostRules.mayInvite(last: number?, now: number, cfg): boolean
	return last == nil or now - last >= cfg.InviteGap
end

-- ---------------------------------------------------------------- the Party remote
function HostRules.requestGaps(verbs: PartyVerbs, gap: number): Gaps
	return table.freeze({
		[verbs.Table] = gap,
		[verbs.Book] = gap,
		[verbs.Release] = gap,
		[verbs.Invite] = gap,
		[verbs.Join] = gap,
		[verbs.Decline] = gap,
	})
end

function HostRules.partyVerb(action: unknown, gaps: Gaps): (string?, string?)
	if type(action) ~= "string" then
		return nil, HostRules.Dropped.NotText
	end
	if gaps[action] == nil then
		return nil, HostRules.Dropped.NoVerb
	end
	return action, nil
end

function HostRules.admit(
	action: unknown,
	gaps: Gaps,
	allow: (verb: string) -> boolean,
	say: (reason: string, message: string) -> ()
): string?
	local verb, reason = HostRules.partyVerb(action, gaps)
	if verb == nil then
		if reason ~= nil then
			say(reason, DROPPED_SAY[reason])
		end
		return nil
	end
	return if allow(verb) then verb else nil
end

-- ---------------------------------------------------------------- invites
function HostRules.addInvite(invites: { [any]: any }, id: any, inv): { any }
	local replaced = {}
	for other, old in invites do
		if old.to == inv.to then
			table.insert(replaced, other)
		end
	end
	for _, other in replaced do
		invites[other] = nil
	end
	invites[id] = inv
	return replaced
end

function HostRules.inviteRefusal(toPlace: string?, key: string): string?
	return if toPlace == key then "There" else nil
end

function HostRules.acceptRefusal(busy: boolean, place: string?): string?
	if busy then
		return "Busy"
	end
	if place ~= nil then
		return "Place"
	end
	return nil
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

function HostRules.book(
	bookings: { [string]: any },
	who: any,
	room: string,
	rooms: { [string]: boolean }
): (boolean, string?)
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

function HostRules.clearRoom<H>(
	keys: { string },
	booker: any,
	holds: { H },
	holdOf: (H) -> (string, { any }),
	dropOut: (H, boolean) -> (),
	unassign: (string, any) -> boolean
)
	for _, key in keys do
		for _, h in table.clone(holds) do
			local at, members = holdOf(h)
			local i = table.find(members, booker)
			if at == key and i ~= nil then
				table.remove(members, i)
				dropOut(h, #members == 0)
			end
		end
		unassign(key, booker)
	end
end

function HostRules.plateLine(wide: number, room: number, line: number, minLine: number): (number, boolean)
	if wide <= room then
		return math.floor(line), false
	end
	local size = math.floor(math.max(minLine, line * room / wide))
	return size, wide * size / line > room
end

return HostRules
