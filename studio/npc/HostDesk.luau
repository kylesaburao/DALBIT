--!strict
-- The host desk (brief 29; 6c-design decisions 32-33, the user's; README section 14 "HOUSE LIFE", "Host desk"): party
-- seating, JOIN MY TABLE and private-room booking, on the server. Values: Kit.Party; the pure rules: HostRules (tested
-- offline in studio/npc/tests/hostdesk.luau). Started once by the Script HostDeskRun (HostDesk.start); Life gives it the
-- host's lead walk (setLeader); builder5's player host (6c2) builds on the hook below.
-- Desks (brief 68 (a)): the main desk (Kit.Party.Desks.Main, the default wherever a desk is optional) and every desk
-- site (HostDesks: each desk's point and its DESK prompt). Grouping, offers and the lead run per desk: a request
-- carries the desk it was asked at, and its party is led by that desk's leader, or sent when the desk has none. Rooms,
-- holds, JOIN MY TABLE, the picker, the VIP bound and the trail are the house's, the same from every desk. A desk key
-- no desk has (HostDesks.known) given to request or setLeader is warned once per key; its parties are sent.
--
-- The hook (agreed with builder5, binding names):
--   HostDesk.request(players, desk?) -> id -- a party asks for a table (players: a list, the asker first) at a desk;
--                                         -- fires Changed
--   HostDesk.pending()                    -- { { id, players, party, size, at, desk } } in arrival order; party is the
--                                         -- first player's DisplayName, size #players, at the os.clock() it was asked,
--                                         -- desk its desk's key
--   HostDesk.freeTables(size, members?)   -- the grill keys a party of size can take now: every seat unoccupied and
--                                         -- unclaimed (no NPC party, player hold or booking), no player's place held
--                                         -- there, at least size seats; fewest spare seats first (HostRules.fits). With
--                                         -- members (a request's players), a room booked by one of them counts as free
--                                         -- for them and comes first
--   HostDesk.assign(id, key) -> true | false, reason -- holds the table through Claims (a player hold), counts each
--                                         -- member there (Setting.lead, the LedAttribute) and leads them (the request's
--                                         -- desk's NPC host, when the table is on the desk's floor and it is free to
--                                         -- walk) or sends them (each member's client marks the table); reasons
--                                         -- NoRequest, NotFree
--   HostDesk.setPicker(fn | nil)          -- fires Changed. While a picker is set, requests stay pending for the player
--                                         -- host (fn(id) is called on each new request, in its own thread); when it
--                                         -- goes nil every pending request goes to the NPC host at once
--   HostDesk.isHost(player) -> boolean    -- false by default; 6c2 replaces it
--   HostDesk.openHost(player)             -- nothing by default; 6c2 replaces it (the HOST panel). A desk's DESK
--                                         -- prompt calls it when isHost(player), else opens the DESK panel
--   HostDesk.Changed                      -- a BindableEvent
-- Also:
--   HostDesk.setLeader(fn, desk?)         -- a desk's host (Life's for the main desk): fn(seat) walks to the table and
--                                         -- back, true when it set off; one leader per desk
--   HostDesk.bookingOf(seat)              -- the active booking owner, even while an NPC still holds the seat
--   HostDesk.book(player, room) / release(player) / rooms() -- the private rooms (below)
--   HostDesk.invite(from, to) / accept(player, id) / decline(player, id) -- JOIN MY TABLE (below)
--   HostDesk.isPlayerHold(owner) (HostRules'); HostDesk.vipBound / seatVip (HostDeskVip's); HostDesk.start() -- the runtime, once
-- The booking trail (brief 38): HostTrail, started by start, runs as the pass's last phase; it reads bookings,
-- bookedSeat and holds (written here alone) and draws each booking party member's way to the room on their client.
--
-- Who may ask (decision 32): every Tick, the players at a desk (HostDesks.at: within DeskReach, flat, of its point, on
-- its floor; reaching another desk is a new arrival) who are not already waiting or held for, each with when they
-- reached it and the desk, are grouped by HostRules.groups, never across desks: a shared Roblox party (Player.PartyId,
-- read under pcall: "" when unreadable) or friends (Player:IsFriendsWith, asked once per pair in its own thread and
-- cached; a failed ask counts as not friends and is asked again after FriendRetry) who reached the desk within Window
-- of each other. Each member of a group gets OfferAttribute = the group's size, so their client shows TABLE FOR N at
-- the desk (PartyHud); the press sends ("table") and the server asks for that group as it stands, the presser first, at
-- their desk. The members wait (WaitAttribute) until a table is held, or until RequestTimeout drops the request
-- (whether or not a picker is set: dropped, never assigned).
-- With no picker the NPC host serves each request at once and every Tick after (HostRules.handover): the first of
-- freeTables(size, its players), else it keeps waiting; a room one of them booked counts as free for them and comes
-- first.
-- A hold (HostRules.holdStep) judges each member alone: one who left, sat elsewhere, finished their place there (paid,
-- or away past Kit.Food.Place.Hold) or never sat within ArriveTimeout drops out, and is no longer led or busy; the hold
-- ends when no member is left: its claims go and the clients drop the marker.
-- JOIN MY TABLE: a seated player at a grill or trench table invites a named player (PartyClient's picker sends
-- ("invite", userId); one every InviteGap); the invitee's card (PartyHud) shows "<NAME> INVITES YOU TO TABLE 12" with
-- JOIN and NOT NOW for CardTimeout; an invitee has one pending invite (a newer one replaces it), and a player whose
-- place is already at that table is not invited. JOIN, refused while the invitee is waiting or held for ("Busy") or has
-- a place at any table ("Place"), and while the inviter still sits there: a free chair of the table (unoccupied,
-- enabled, unclaimed or held for players) is held for them by a Join hold (claimed when it was free), the table counts
-- as theirs (Setting.lead), their client marks the seat, and the host of the desk they stand at leads them.
-- The Party remote's messages: HostRules.admit drops any whose verb is not one of Kit.Party.Verbs' client-to-server
-- verbs (warned once per reason, never naming the client's value, and never recorded), then the shared limiter
-- (DalbitShared.Limiter, its gaps HostRules.requestGaps) lets each player send one message of a verb per
-- Kit.Party.RequestGap; a leaving player's record is forgotten. Each pass runs its phases (holds first, the desk, the
-- offers, the requests, the invites, the rooms) each in its own pcall, so one failing phase never stops the others.
-- Private rooms (decision 33; Kit.Party.Rooms): the DESK panel (DeskPanel) books one room per player (HostRules.book),
-- only from a desk; the booking holds every seat of the room's grill tables (those whose grill stands in the room's
-- plan rect on the lower floor) through Claims with a Book owner, taking each seat a party or another hold frees after
-- (Claims.watch and every Tick), so NPC parties and celebrity parties (Seating.choose takes only free tables) keep out
-- while anyone may still walk in and sit; it writes the booker's DisplayName on the room's door plates and lights the
-- room's screens warm (HostRooms). RELEASE, or the booker leaving the server, ends it and destroys exactly what it
-- added, drops the booker from every hold at the room's tables (a hold nobody is left in ends) and ends their place
-- there (Setting.unassign, no CHECK mark), as if they had never sat there (HostRules.clearRoom). The room's state is
-- published on ReplicatedStorage.DalbitFood.<RoomsConfig> (<id>: the booker's name or "", <id>By: their UserId or 0).
-- The command bar's bridge: ServerStorage.<ServerFolder>.<CallName>, Invoke(name, ...) runs HostDesk.CALLS[name]
-- (HostCalls' calls, players named by UserId).
-- ModuleScript at ServerScriptService.DalbitNpcs.HostDesk. Mirror of studio/npc/HostDesk.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local build = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(build:WaitForChild("Kit"))
local BuildingFrame = require(build.BuildingFrame) -- Kit's sibling, there with it
local Claims = require(script.Parent:WaitForChild("Claims"))
local HostRules = require("./HostRules")
local FriendCache = require("./FriendCache")
local Vip = require("./HostDeskVip")
local HostTrail = require("./HostTrail")
local HostDesks = require("./HostDesks")
local HostRooms = require("./HostRooms")
local HostCalls = require("./HostCalls")
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)

local P = Kit.Party
local V = P.Verbs
local K, R = HostRules.Kind, HostRules.Reason
local HostDesk = {}

HostDesk.Changed = Instance.new("BindableEvent")
HostDesk.isPlayerHold = HostRules.isPlayerHold

-- the food runtime's registry and setting, required on first use (Life requires this module for setLeader before the
-- food scripts may be up)
local mods
local function M()
	if not mods then
		local food = ServerScriptService:WaitForChild("DalbitFood")
		mods = { Tables = require(food:WaitForChild("Tables")), Setting = require(food:WaitForChild("Setting")) }
	end
	return mods
end

-- ---------------------------------------------------------------- state
type Request = HostRules.Request
type Hold = HostRules.Hold

local nextId = 0
local pending: { Request } = {}
local holds: { Hold } = {}
local picker: any = nil
local leaders: { [string]: ((Seat) -> boolean)? } = {} -- each desk's host's lead walk, by desk key
local busy: { [Player]: boolean } = {} -- waiting or held for: no TABLE FOR N
local reached: { [Player]: number } = {} -- when each player at a desk reached it
local deskOf: { [Player]: string } = {} -- the desk each player at a desk stands at
local groupOf: { [Player]: { Player } } = {} -- each offered player's group at the last pass
local friendsCache = FriendCache.new() -- each pair of players' friend answer (FriendCache), pruned as they leave
local invites: { [number]: { from: Player, to: Player, key: string, at: number } } = {}
local lastInvite: { [Player]: number } = {}
-- the Party remote's gaps and per-player limiter (onMessage), keyed by the verb; a dropped message's warning, once per
-- reason; start forgets a leaving player
local messageGaps = HostRules.requestGaps(V, P.RequestGap)
local messages: Limiter.Limiter<Player> = Limiter.new(messageGaps, SayOnce.new(warn))
local sayDropped = SayOnce.new(warn)
local sayDesk = SayOnce.new(warn) -- an unknown desk key's warning, once per key
local bookings: { [string]: Player } = {} -- room id -> its booker
local bookOwner: { [string]: any } = {} -- room id -> its Claims owner
local bookedSeat: { [any]: string } = {} -- a booked room's seat -> its room id
local roomById: { [string]: any } = {}
local roomSet: { [string]: boolean } = {}
for _, room in P.Rooms do
	roomById[room.id] = room
	roomSet[room.id] = true
end
local remote: RemoteEvent? = nil
local roomsConfig: Configuration? = nil
local started = false

local function changed()
	HostDesk.Changed:Fire()
end

local function present(player: any): boolean
	return typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players
end

local function send(player: Player, ...)
	if remote and present(player) then
		remote:FireClient(player, ...)
	end
end

local function setAttr(player: Player, name: string, value: any)
	if present(player) and player:GetAttribute(name) ~= value then
		player:SetAttribute(name, value)
	end
end

local function seatPartOf(player: Player): Instance?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.SeatPart
end

-- ---------------------------------------------------------------- tables
local function seatFacts(seat: Seat)
	return { occupied = seat.Occupant ~= nil, disabled = seat.Disabled, owner = Claims.owner(seat) }
end

-- the grill tables (a model's grill: trench sections and tablet places are not tables a party is led to)
local function tableKeys(): { string }
	local m, out = M(), {}
	for _, key in m.Tables.all() do
		if m.Tables.modelOf(key) ~= nil then
			table.insert(out, key)
		end
	end
	return out
end

function HostDesk.freeTables(size: number, members: { Player }?): { string }
	local m, list = M(), {}
	for _, key in tableKeys() do
		local seats = {}
		for _, seat in m.Tables.seatsOf(key) do
			table.insert(seats, seatFacts(seat))
		end
		table.insert(list, { key = key, seats = seats, held = m.Setting.held(key) })
	end
	return HostRules.fits(list, size, members)
end

-- the plan point (x, y) of a world position on the Building (its frame)
local function planOf(v: Vector3): (number, number)
	local x, y = BuildingFrame.toPlate(Kit.Building, v)
	return x, y
end

-- a room's grill keys: those whose grill stands in its plan rect on the lower floor
local function roomTables(room, keys: { string }?): { string }
	local m, out = M(), {}
	local lo, hi = Kit.Building.y0 + P.RoomFloor[1], Kit.Building.y0 + P.RoomFloor[2] -- world heights on the frame
	for _, key in keys or tableKeys() do
		local part = m.Tables.partOf(key)
		if part then
			local x, y = planOf(part.Position)
			local r = room.rect
			if
				x >= r[1]
				and x <= r[3]
				and y >= r[2]
				and y <= r[4]
				and part.Position.Y >= lo
				and part.Position.Y < hi
			then
				table.insert(out, key)
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- the lead and the marker
-- the marker: MarkerLift over the table top (the grill's top is the grate, GRATE_DROP under it), over the grill, or
-- over the invitee's seat
local function markLead(members: { Player }, key: string, seat: Seat?)
	local m = M()
	local part = m.Tables.partOf(key)
	if not part then
		return
	end
	local over = if seat then seat.Position else part.Position
	local top = part.Position.Y + part.Size.Y / 2 + Kit.Detail.GRATE_DROP
	local point = Vector3.new(over.X, top + P.MarkerLift, over.Z)
	for _, player in members do
		send(player, V.Lead, key, point, if seat then P.MarkerSeatText else P.MarkerText)
	end
end

-- the desk's NPC host walks to the seat when it is on the desk's floor and the host is free to (its leader's answer);
-- a desk with no leader sends
local function lead(seat: Seat?, desk: string?): boolean
	local point = HostDesks.point(desk)
	local leader = if seat and point
		then HostRules.leaderFor(leaders, desk, point.WorldPosition.Y, seat.Position.Y, P)
		else nil
	if not leader or seat == nil then
		return false
	end
	local ok, went = pcall(leader, seat)
	if not ok then
		warn("HostDesk: the lead: " .. tostring(went))
	end
	return ok and went == true
end

local function heldFor(player: Player, key: string?)
	M().Setting.lead(player, key)
	setAttr(player, P.LedAttribute, key)
end

-- a member who dropped out of a hold, or whose hold ended, is no longer held for
local function letGo(player: Player)
	heldFor(player, nil)
	busy[player] = nil
	send(player, V.Lead)
end

local function endHold(h: Hold, why: string)
	for _, player in h.members do
		letGo(player)
	end
	local i = table.find(holds, h)
	if i then
		table.remove(holds, i)
	end
	Claims.releaseAll(h.owner, HostRules.reservations(holds, M().Tables.seatsOf))
	local E = HostRules.Ends
	if why ~= E.Done and why ~= E.Gone and why ~= E.Released then
		warn("HostDesk: the hold on " .. h.key .. " ended: " .. why)
	end
end

-- ---------------------------------------------------------------- requests
local function dropRequest(r: Request)
	local i = table.find(pending, r)
	if i then
		table.remove(pending, i)
	end
	for _, player in r.players do
		busy[player] = nil
		setAttr(player, P.WaitAttribute, nil)
	end
end

local function requestOf(id: number): Request?
	for _, r in pending do
		if r.id == id then
			return r
		end
	end
	return nil
end

function HostDesk.pending(): { Request }
	local out = {}
	for _, r in pending do
		table.insert(
			out,
			{ id = r.id, players = table.clone(r.players), party = r.party, size = r.size, at = r.at, desk = r.desk }
		)
	end
	return out
end
-- HostDeskVip sees each request as its own Request (no desk): a copy, and dropped by its id
local function vipOf(r: Request): Vip.Request
	return { id = r.id, players = table.clone(r.players), party = r.party, size = r.size, at = r.at }
end
HostDesk.vipBound, HostDesk.seatVip = Vip.new(P, function(): { Vip.Request }
	local out = {}
	for _, r in pending do
		table.insert(out, vipOf(r))
	end
	return out
end, function(id: number): Vip.Request?
	local r = requestOf(id)
	return if r then vipOf(r) else nil
end, function(v: Vip.Request)
	local r = requestOf(v.id)
	if r then
		dropRequest(r)
	end
end, present, send, changed)

function HostDesk.assign(id: number, key: string): (boolean, string?)
	local r = requestOf(id)
	if not r then
		return false, R.NoRequest
	end
	if not HostRules.refreshRequest(r, present) then
		dropRequest(r)
		changed()
		return false, R.NoRequest
	end
	if not table.find(HostDesk.freeTables(r.size, r.players), key) then
		return false, R.NotFree
	end
	local m = M()
	local owner = HostRules.hold(K.Party, { id = id, key = key })
	local seats = m.Tables.seatsOf(key)
	for _, seat in seats do
		Claims.claim(seat, owner) -- a seat the party's own booking holds stays the booking's
	end
	local i = table.find(pending, r)
	if i then
		table.remove(pending, i)
	end
	local members = r.players
	for _, player in members do
		busy[player] = true
		setAttr(player, P.WaitAttribute, nil)
		heldFor(player, key)
	end
	table.insert(
		holds,
		{ id = id, kind = K.Party, key = key, at = os.clock(), members = members, arrived = false, owner = owner }
	)
	markLead(members, key, nil)
	lead(seats[1], r.desk)
	changed()
	return true, nil
end

-- the NPC host's turn: an expired request is dropped (picker or not: dropped only, never assigned); then, with no
-- picker, each pending request takes the best free table there is, in arrival order
local function serve()
	for _, r in HostRules.expiredOf(pending, os.clock(), P) do
		dropRequest(r)
		changed()
	end
	for _, r in HostRules.handover(pending, picker) do
		local key = HostDesk.freeTables(r.size, r.players)[1]
		if key then
			HostDesk.assign(r.id, key)
		end
	end
end

-- a desk key no desk has (HostDesks.known) is warned about, once per key: its parties are sent, not led
local function checkDesk(desk: string?)
	if desk ~= nil and not HostDesks.known(desk) then
		sayDesk(desk, "HostDesk: no desk has the key " .. desk .. ": its parties are sent, not led")
	end
end

function HostDesk.request(players: { Player }, desk: string?): number?
	checkDesk(desk)
	local list = {}
	for _, player in players do
		if present(player) and not busy[player] and not table.find(list, player) then
			table.insert(list, player)
		end
	end
	if #list == 0 then
		return nil
	end
	nextId += 1
	local r = {
		id = nextId,
		players = list,
		party = list[1].DisplayName,
		size = #list,
		at = os.clock(),
		desk = HostRules.deskKey(desk, P),
	}
	table.insert(pending, r)
	for _, player in list do
		busy[player] = true
		groupOf[player] = nil
		setAttr(player, P.OfferAttribute, nil)
		setAttr(player, P.WaitAttribute, true)
	end
	changed()
	if picker ~= nil then
		local fn = picker
		task.spawn(function()
			local ok, err = pcall(fn, r.id)
			if not ok then
				warn("HostDesk: the picker: " .. tostring(err))
			end
		end)
	else
		serve()
	end
	return r.id
end

function HostDesk.setPicker(fn: any?)
	picker = fn
	changed()
	if fn == nil then
		serve()
	end
end

function HostDesk.setLeader(fn: ((Seat) -> boolean)?, desk: string?)
	checkDesk(desk)
	leaders[HostRules.deskKey(desk, P)] = fn
end

-- the player host's hook (6c2 replaces both)
function HostDesk.isHost(_player: Player): boolean
	return false
end
function HostDesk.openHost(_player: Player) end

-- ---------------------------------------------------------------- JOIN MY TABLE
local function tableWords(player: Player): string
	local dine = player:FindFirstChild(Kit.Food.Place.DineFolder)
	local name = dine and dine:GetAttribute(Kit.Food.Place.TableAttribute)
	return if type(name) == "string" and name ~= "" then name else P.InviteTable
end

function HostDesk.invite(from: Player, to: Player): (number?, string?)
	local now = os.clock()
	if not (present(from) and present(to)) or from == to then
		return nil, R.NoPlayer
	end
	local seat = seatPartOf(from)
	local key = seat and M().Tables.grillKeyOf(seat)
	if not key then
		return nil, R.NotSeated
	end
	local refusal = HostRules.inviteRefusal((M().Setting.placeOf(to)), key)
	if refusal then
		return nil, refusal
	end
	if not HostRules.mayInvite(lastInvite[from], now, P) then
		return nil, R.TooSoon
	end
	lastInvite[from] = now
	nextId += 1
	-- the invitee's one pending invite: a newer one replaces it (its card's answer finds none)
	HostRules.addInvite(invites, nextId, { from = from, to = to, key = key, at = now })
	send(to, V.Invite, nextId, string.format(P.InviteFormat, from.DisplayName, tableWords(from)))
	return nextId, nil
end

function HostDesk.decline(player: Player, id: number)
	local inv = invites[id]
	if inv and inv.to == player then
		invites[id] = nil
	end
end

function HostDesk.accept(player: Player, id: number): (boolean, string?)
	local inv = invites[id]
	if not (inv and inv.to == player) then
		return false, R.NoInvite
	end
	invites[id] = nil
	local m = M()
	local fromSeat = seatPartOf(inv.from)
	if not (present(inv.from) and fromSeat and m.Tables.grillKeyOf(fromSeat) == inv.key) then
		return false, R.Gone
	end
	-- one hold each: a player already waiting or held for, or with a place, keeps theirs
	local refusal = HostRules.acceptRefusal(busy[player] == true, (m.Setting.placeOf(player)))
	if refusal then
		return false, refusal
	end
	local chair = nil
	local reserved = HostRules.reservations(holds, nil)
	for _, seat in m.Tables.seatsOf(inv.key) do
		local owner = Claims.owner(seat)
		if
			reserved[seat] == nil
			and seat.Occupant == nil
			and not seat.Disabled
			and (owner == nil or HostRules.isPlayerHold(owner))
		then
			chair = seat
			break
		end
	end
	if not chair then
		return false, R.Full
	end
	local owner = HostRules.hold(K.Join, { key = inv.key })
	if Claims.owner(chair) == nil then
		Claims.claim(chair, owner)
	end
	busy[player] = true
	heldFor(player, inv.key)
	table.insert(holds, {
		id = id,
		kind = K.Join,
		key = inv.key,
		at = os.clock(),
		members = { player },
		arrived = false,
		owner = owner,
		seat = chair,
	})
	markLead({ player }, inv.key, chair)
	local desk = HostDesks.at(player)
	if desk ~= nil then
		lead(chair, desk)
	end
	changed()
	return true, nil
end

-- ---------------------------------------------------------------- private rooms
-- the room's look (HostRooms) for its booker, or none
local function relook(id: string)
	HostRooms.relook(roomById[id], bookings[id])
end

local function publishRoom(id: string)
	local booker = bookings[id]
	if roomsConfig then
		roomsConfig:SetAttribute(id, if booker then booker.DisplayName else "")
		roomsConfig:SetAttribute(string.format(P.ByAttribute, id), if booker then booker.UserId else 0)
	end
end

-- every seat of a booked room's tables held by its booking, those free now (the rest as they free)
local function holdRoom(id: string, keys: { string }?)
	local m = M() -- first: it may wait for the food scripts, and the booking may end meanwhile
	local owner = bookOwner[id]
	if not owner then
		return
	end
	for _, key in keys or roomTables(roomById[id]) do
		for _, seat in m.Tables.seatsOf(key) do
			bookedSeat[seat] = id
			if Claims.isFree(seat) then
				Claims.claim(seat, owner)
			end
		end
	end
end

function HostDesk.bookingOf(seat: any): any
	local id = bookedSeat[seat]
	return if id then bookOwner[id] else nil
end

function HostDesk.rooms(): { { id: string, name: string, booker: Player? } }
	local out = {}
	for _, room in P.Rooms do
		table.insert(out, { id = room.id, name = room.name, booker = bookings[room.id] })
	end
	return out
end

function HostDesk.book(player: Player, id: string): (boolean, string?)
	if not present(player) then
		return false, R.NoPlayer
	end
	local ok, why = HostRules.book(bookings, player, id, roomSet)
	if not ok then
		return false, why
	end
	bookOwner[id] = HostRules.hold(K.Book, { room = id, booker = player })
	holdRoom(id)
	relook(id)
	publishRoom(id)
	changed()
	return true, nil
end

function HostDesk.release(player: Player): string?
	local id = HostRules.release(bookings, player)
	if not id then
		return nil
	end
	local owner = bookOwner[id]
	bookOwner[id] = nil
	for seat, room in bookedSeat do
		if room == id then
			bookedSeat[seat] = nil
		end
	end
	-- the booker leaves the holds at the room's tables and their place there ends (HostRules.clearRoom)
	local function membersAt(h: Hold): (string, { Player })
		return h.key, h.members
	end
	local function dropOut(h: Hold, empty: boolean)
		letGo(player)
		if empty then
			endHold(h, HostRules.Ends.Released)
		end
	end
	HostRules.clearRoom(roomTables(roomById[id]), player, holds, membersAt, dropOut, M().Setting.unassign)
	if owner ~= nil then
		Claims.releaseAll(owner, HostRules.reservations(holds, M().Tables.seatsOf))
	end
	HostRooms.unlook(id)
	publishRoom(id)
	changed()
	return id
end

-- ---------------------------------------------------------------- friends and parties
local function partyOf(player: Player): string
	local ok, id = pcall(function()
		return (player :: any).PartyId
	end)
	return if ok and type(id) == "string" then id else ""
end

local function friends(a: Player, b: Player): boolean
	local value, ask = FriendCache.read(friendsCache, a.UserId, b.UserId, os.clock(), P.FriendRetry)
	if ask then
		task.spawn(function()
			local ok, yes = pcall(a.IsFriendsWithAsync, a, b.UserId)
			FriendCache.answer(friendsCache, a.UserId, b.UserId, ok and yes == true, os.clock())
		end)
	end
	return value
end

-- ---------------------------------------------------------------- the pass
-- the desk prompt's press (HostDesks): the player host's panel, else the DESK panel
local function onDeskPress(player: Player)
	if HostDesk.isHost(player) then
		HostDesk.openHost(player)
	else
		send(player, V.Desk)
	end
end
local function refreshDesk()
	HostDesks.refresh(onDeskPress)
end

local function offers(now: number)
	local entries = {}
	for _, player in Players:GetPlayers() do
		local desk = HostDesks.at(player)
		if desk ~= nil then
			-- reaching another desk is a new arrival
			if deskOf[player] ~= desk then
				reached[player], deskOf[player] = nil, desk
			end
			reached[player] = reached[player] or now
			if not busy[player] then
				table.insert(entries, { id = player, party = partyOf(player), at = reached[player], desk = desk })
			end
		else
			reached[player], deskOf[player] = nil, nil
		end
	end
	table.clear(groupOf)
	for _, g in HostRules.groups(entries, friends, P) do
		for _, player in g do
			groupOf[player] = g
		end
	end
	for _, player in Players:GetPlayers() do
		setAttr(player, P.OfferAttribute, if groupOf[player] then #groupOf[player] else nil)
	end
end

local function stepHolds(now: number)
	local m = M()
	for _, h in table.clone(holds) do
		local facts = {}
		for _, player in h.members do
			facts[player] = { present = present(player), place = m.Setting.placeOf(player) }
		end
		local before = table.clone(h.members)
		local why = HostRules.holdStep(h, facts, now, P)
		-- a member who dropped out is no longer held for
		for _, player in before do
			if not table.find(h.members, player) then
				letGo(player)
			end
		end
		if why then
			endHold(h, why)
		end
	end
end

-- the requests whose players all left go
local function prunePending()
	for _, r in table.clone(pending) do
		if not HostRules.refreshRequest(r, present) then
			dropRequest(r)
			changed()
		end
	end
end

local function stepInvites(now: number)
	for id, inv in invites do
		if now - inv.at > P.CardTimeout + P.Tick then
			invites[id] = nil
		end
	end
end

-- The trail phase consumes the same room membership, rebuilt every desk pass.
local membership: { [string]: { string } } = {}
local function stepRooms()
	table.clear(membership)
	for seat in bookedSeat do
		if not seat:IsDescendantOf(workspace) then
			bookedSeat[seat] = nil
		end
	end
	local keys = if next(bookings) ~= nil then tableKeys() else {}
	for id in bookings do
		local list = roomTables(roomById[id], keys)
		membership[id] = list
		holdRoom(id, list)
		relook(id)
	end
end

-- each phase alone, the holds first, so one failing phase never keeps holds from ending
type Phase = { name: string, step: (now: number) -> () }
local PHASES: { Phase } = {
	{ name = "holds", step = stepHolds },
	{ name = "desk", step = refreshDesk },
	{ name = "offers", step = offers },
	{
		name = "requests",
		step = function()
			prunePending()
			serve()
		end,
	},
	{ name = "invites", step = stepInvites },
	{ name = "rooms", step = stepRooms },
}
local function pass()
	local now = os.clock()
	for _, phase in PHASES do
		xpcall(phase.step, function(err)
			warn("HostDesk: " .. phase.name .. ": " .. tostring(err))
		end, now)
	end
end

-- ---------------------------------------------------------------- the remote
local function onMessage(player: Player, action: unknown, arg: unknown)
	local verb = HostRules.admit(action, messageGaps, function(v: string): boolean
		return messages.allow(player, v, os.clock())
	end, sayDropped)
	if verb == nil then
		return
	end
	if verb == V.Table then
		local g = groupOf[player]
		if g and not busy[player] then
			local list = { player }
			for _, other in g do
				if other ~= player then
					table.insert(list, other)
				end
			end
			HostDesk.request(list, deskOf[player])
		end
	elseif verb == V.Book and type(arg) == "string" then
		if HostDesks.inReach(player) then
			HostDesk.book(player, arg)
		end
	elseif verb == V.Release then
		HostDesk.release(player)
	elseif verb == V.Invite and type(arg) == "number" then
		local to = Players:GetPlayerByUserId(arg)
		if to then
			HostDesk.invite(player, to)
		end
	elseif verb == V.Join and type(arg) == "number" then
		HostDesk.accept(player, arg)
	elseif verb == V.Decline and type(arg) == "number" then
		HostDesk.decline(player, arg)
	end
end

-- ---------------------------------------------------------------- the command bar's bridge
HostDesk.CALLS = HostCalls.new(HostDesk, {
	holds = holds,
	roomTables = function(id: string): { string }
		return roomTables(roomById[id])
	end,
	seatsOf = function(key: string): { Seat }
		return M().Tables.seatsOf(key)
	end,
})

-- ---------------------------------------------------------------- start
function HostDesk.start()
	if started then
		return
	end
	started = true
	local shared = ReplicatedStorage:WaitForChild("DalbitFood")
	local remotes = shared:FindFirstChild(Kit.Food.Eat.RemotesName)
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = Kit.Food.Eat.RemotesName
		remotes.Parent = shared
	end
	local r = remotes:FindFirstChild(P.Remote)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = P.Remote
		r.Parent = remotes
	end
	remote = r :: RemoteEvent
	-- the booking trail (HostTrail): its step runs last in each pass, reading the bookings, seats and holds above
	local trailStep = HostTrail.start({
		remotes = remotes,
		bookings = bookings,
		bookedSeat = bookedSeat,
		holds = holds,
		membersAt = function(h: Hold)
			return h.key, h.members
		end,
		roomTables = function(id: string)
			return membership[id] or roomTables(roomById[id])
		end,
	})
	table.insert(PHASES, { name = "trail", step = trailStep })
	r.OnServerEvent:Connect(function(player, action, arg)
		xpcall(onMessage, function(err)
			warn("HostDesk: a Party message: " .. tostring(err))
		end, player, action, arg)
	end)
	local config = shared:FindFirstChild(P.RoomsConfig)
	if not config then
		config = Instance.new("Configuration")
		config.Name = P.RoomsConfig
		config.Parent = shared
	end
	roomsConfig = config :: Configuration
	for id in roomSet do
		publishRoom(id)
	end
	-- the command bar's bridge
	local folder = ServerStorage:FindFirstChild(P.ServerFolder)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = P.ServerFolder
		folder.Parent = ServerStorage
	end
	local call = folder:FindFirstChild(P.CallName)
	if not call then
		call = Instance.new("BindableFunction")
		call.Name = P.CallName
		call.Parent = folder
	end
	(call :: BindableFunction).OnInvoke = function(name, ...)
		local fn = HostDesk.CALLS[name]
		assert(fn, "HostDesk: no call " .. tostring(name))
		return fn(...)
	end
	-- a seat a booked room's party or hold lets go is the booking's again at once
	Claims.watch(function(key)
		local id = bookedSeat[key]
		if id and bookOwner[id] and Claims.isFree(key) then
			task.defer(function()
				if bookOwner[id] and Claims.isFree(key) then
					Claims.claim(key, bookOwner[id])
				end
			end)
		end
	end)
	-- a door plate built, or given another room, while a room is booked: the booked rooms' looks are made again at the
	-- next pass, with the plates as they stand
	local function watchPlate(plate: Instance)
		plate:GetAttributeChangedSignal(P.Plate.RoomAttribute):Connect(HostRooms.replate)
		HostRooms.replate()
	end
	CollectionService:GetInstanceAddedSignal(P.Plate.Tag):Connect(watchPlate)
	for _, plate in CollectionService:GetTagged(P.Plate.Tag) do
		watchPlate(plate)
	end
	Players.PlayerRemoving:Connect(function(player)
		HostDesk.release(player)
		reached[player], deskOf[player], groupOf[player], lastInvite[player] = nil, nil, nil, nil
		messages.forget(player)
		busy[player] = nil
		FriendCache.forget(friendsCache, player.UserId)
		for id, inv in invites do
			if inv.from == player or inv.to == player then
				invites[id] = nil
			end
		end
	end)
	task.spawn(function()
		while true do
			xpcall(pass, function(err)
				warn("HostDesk: " .. tostring(err))
			end)
			task.wait(P.Tick)
		end
	end)
end

return HostDesk
