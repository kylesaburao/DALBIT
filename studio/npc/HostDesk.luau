-- The host desk (brief 29; 6c-design decisions 32-33, the user's; README section 14 "HOUSE LIFE", "Host desk"): party
-- seating, JOIN MY TABLE and private-room booking, on the server. Values: Kit.Party; the pure rules: HostRules (tested
-- offline in studio/npc/tests/hostdesk.luau). Started once by the Script HostDeskRun (HostDesk.start); Life gives it
-- the host's lead walk (setLeader); builder5's player host (6c2) builds on the hook below.
--
-- The hook (agreed with builder5, binding names):
--   HostDesk.request(players) -> id      -- a party asks for a table (players: a list, the asker first); fires Changed
--   HostDesk.pending()                    -- { { id, players, party, size, at } } in arrival order; party is the first
--                                         -- player's DisplayName, size #players, at the os.clock() it was asked
--   HostDesk.freeTables(size, members?)   -- the grill keys a party of size can take now: every seat unoccupied and
--                                         -- unclaimed (no NPC party, player hold or booking), no player's place held
--                                         -- there, at least size seats; fewest spare seats first (HostRules.fits). With
--                                         -- members (a request's players), a room booked by one of them counts as free
--                                         -- for them and comes first
--   HostDesk.assign(id, key) -> true | false, reason -- holds the table through Claims (a player hold), counts each
--                                         -- member there (Setting.lead, the LedAttribute) and leads them (the NPC host,
--                                         -- when the table is on its floor and it is free to walk) or sends them (each
--                                         -- member's client marks the table); reasons NoRequest, NotFree
--   HostDesk.setPicker(fn | nil)          -- fires Changed. While a picker is set, requests stay pending for the player
--                                         -- host (fn(id) is called on each new request, in its own thread); when it
--                                         -- goes nil every pending request goes to the NPC host at once
--   HostDesk.vipBound(isVip) -> { Request } -- the pending requests whose first player isVip (holds the VIP pass): the
--                                         -- guests bound for the VIP booths, in arrival order (HostRules.vipBound)
--   HostDesk.seatVip(id, key, at) -> true | false, reason -- the VIP host's SEAT: request id is walked to a VIP booth (key
--                                         -- names it, at its world point): each member's client marks the booth as a table
--                                         -- (ArriveTimeout), the request ends and its members are free. Nothing is claimed,
--                                         -- moved or released: the booth keeps VipBooths' hold, which lets a VIP pass holder
--                                         -- sit and nobody seated is ever moved; reason NoRequest
--   HostDesk.isHost(player) -> boolean    -- false by default; 6c2 replaces it
--   HostDesk.openHost(player)             -- nothing by default; 6c2 replaces it (the HOST panel). The desk tablet's
--                                         -- prompt calls it when isHost(player), else opens the DESK panel
--   HostDesk.Changed                      -- a BindableEvent
-- Also:
--   HostDesk.setLeader(fn)                -- Life's host: fn(seat) walks to the table and back, true when it set off
--   HostDesk.book(player, room) / release(player) / rooms() -- the private rooms (below)
--   HostDesk.invite(from, to) / accept(player, id) / decline(player, id) -- JOIN MY TABLE (below)
--   HostDesk.isPlayerHold(owner)          -- HostRules.isPlayerHold
--   HostDesk.start()                      -- the runtime, once
-- The booking trail (brief 38): HostTrail, started by start, runs as the pass's last phase; it reads bookings,
-- bookedSeat and holds (written here alone) and draws each booking party member's way to the room on their client.
--
-- Who may ask (decision 32): every Tick, the players at the desk (within DeskReach, flat, of the desk point, on its
-- floor) who are not already waiting or held for, each with when they reached it, are grouped by HostRules.groups:
-- a shared Roblox party (Player.PartyId, read under pcall: "" when unreadable) or friends (Player:IsFriendsWith,
-- asked once per pair in its own thread and cached; a failed ask counts as not friends and is asked again after
-- FriendRetry) who reached the desk within Window of each other. Each member of a group gets OfferAttribute = the
-- group's size, so their client shows TABLE FOR N at the desk (PartyHud); the press sends ("table") and the server asks
-- for that group as it stands, the presser first. The members wait (WaitAttribute) until a table is held, or until
-- RequestTimeout drops the request (whether or not a picker is set: dropped, never assigned).
-- With no picker the NPC host serves each request at once and every Tick after (HostRules.handover): the first of
-- freeTables(size, its players), else it keeps waiting; a room one of them booked counts as free for them and comes
-- first.
-- A hold (HostRules.holdStep) judges each member alone: one who left, sat elsewhere, finished their place there (paid,
-- or away past Kit.Food.Place.Hold) or never sat within ArriveTimeout drops out, and is no longer led or busy; the hold
-- ends when no member is left: its claims go and the clients drop the marker.
-- JOIN MY TABLE: a seated player at a grill or trench table invites a named player (PartyClient's picker sends
-- ("invite", userId); one every InviteGap); the invitee's card (PartyHud) shows "<NAME> INVITES YOU TO TABLE 12" with
-- JOIN and NOT NOW for CardTimeout; an invitee has one pending invite (a newer one replaces it), and a player whose
-- place is already at that table is not invited. JOIN, refused while the invitee is waiting or held for ("Busy") or
-- has a place at any table ("Place"), and while the inviter still sits there: a free chair of the table (unoccupied,
-- enabled, unclaimed or held for players) is held for them by a Join hold (claimed when it was free), the table counts
-- as theirs (Setting.lead), their client marks the seat, and the host leads them when they are at the desk.
-- The Party remote's messages: HostRules.admit drops any whose verb is not one of Kit.Party.Verbs' client-to-server
-- verbs (warned once per reason, never naming the client's value, and never recorded), then the shared limiter
-- (DalbitShared.Limiter, its gaps HostRules.requestGaps) lets each player send one message of a verb per
-- Kit.Party.RequestGap; a leaving player's record is forgotten. Each pass runs its phases (holds first, the desk, the offers, the
-- requests, the invites, the rooms) each in its own pcall, so one failing phase never stops the others.
-- Private rooms (decision 33; Kit.Party.Rooms): the DESK panel (DeskPanel) books one room per player (HostRules.book),
-- only from the desk; the booking holds every seat of the room's grill tables (those whose grill stands in the room's
-- plan rect on the lower floor) through Claims with a Book owner, taking each seat a party or another hold frees after
-- (Claims.watch and every Tick), so NPC parties and celebrity parties (Seating.choose takes only free tables) keep out
-- while anyone may still walk in and sit; it writes the booker's DisplayName on the room's door plates (parts tagged
-- Plate.Tag, Plate.RoomAttribute = the room's id, every one of them; one line, shrunk to Plate.MinLine then cut; each
-- washed by a Plate.WashLight on an Attachment Plate.WashOut in front of its face; none: nothing to write) and lights
-- the room's screens warm (the
-- occupancy glow, LS12: a Kit.Light GlowLight on each GlowParts part of the room's screens chunk, shining toward the
-- corridor). RELEASE, or the booker leaving the server, ends it and destroys exactly what it added, drops the booker
-- from every hold at the room's tables (a hold nobody is left in ends) and ends their place there (Setting.unassign, no
-- CHECK mark), as if they had never sat there (HostRules.clearRoom). The room's state is
-- published on ReplicatedStorage.DalbitFood.<RoomsConfig> (<id>: the booker's name or "", <id>By: their UserId or 0).
-- The command bar's bridge: ServerStorage.<ServerFolder>.<CallName>, Invoke(name, ...) runs HostDesk.CALLS[name] (a
-- command-bar require is not the game's module), players named by UserId: request, pending, freeTables, assign, picker,
-- holds, book, release, rooms, seats, invite, accept.
-- ModuleScript at ServerScriptService.DalbitNpcs.HostDesk. Mirror of studio/npc/HostDesk.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TextService = game:GetService("TextService")

local build = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(build:WaitForChild("Kit"))
local Plan = require(build:WaitForChild("Plan"))
local Claims = require(script.Parent:WaitForChild("Claims"))
local HostRules = require(script.Parent:WaitForChild("HostRules"))
local FriendCache = require("./FriendCache")
local HostTrail = require("./HostTrail")
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)

local P = Kit.Party
local V = P.Verbs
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
type Request = { id: number, players: { Player }, party: string, size: number, at: number }
type Hold = {
	id: number,
	kind: string,
	key: string,
	at: number,
	members: { Player },
	arrived: boolean,
	owner: any,
	seat: Seat?,
}

local nextId = 0
local pending: { Request } = {}
local holds: { Hold } = {}
local picker: any = nil
local leader: ((Seat) -> boolean)? = nil
local busy: { [Player]: boolean } = {} -- waiting or held for: no TABLE FOR N
local reached: { [Player]: number } = {} -- when each player at the desk reached it
local groupOf: { [Player]: { Player } } = {} -- each offered player's group at the last pass
local friendsCache = FriendCache.new() -- each pair of players' friend answer (FriendCache), pruned as they leave
local invites: { [number]: { from: Player, to: Player, key: string, at: number } } = {}
local lastInvite: { [Player]: number } = {}
-- the Party remote's gaps and per-player limiter (onMessage), keyed by the verb; a dropped message's warning, once per
-- reason; start forgets a leaving player
local messageGaps = HostRules.requestGaps(V, P.RequestGap)
local messages: Limiter.Limiter<Player> = Limiter.new(messageGaps, SayOnce.new(warn))
local sayDropped = SayOnce.new(warn)
local bookings: { [string]: Player } = {} -- room id -> its booker
local bookOwner: { [string]: any } = {} -- room id -> its Claims owner
local bookedSeat: { [any]: string } = {} -- a booked room's seat -> its room id
local looks: { [string]: { added: { Instance }, building: Instance? } } = {} -- room id -> what the booking added
local roomById: { [string]: any } = {}
local roomSet: { [string]: boolean } = {}
for _, room in P.Rooms do
	roomById[room.id] = room
	roomSet[room.id] = true
end
local remote: RemoteEvent? = nil
local roomsConfig: Configuration? = nil
local deskPoint: Attachment? = nil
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

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function seatPartOf(player: Player): Instance?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.SeatPart
end

-- ---------------------------------------------------------------- the desk point
local function deskTablet(): BasePart?
	local dalbit = workspace:FindFirstChild("Dalbit")
	local building = dalbit and dalbit:FindFirstChild("Building")
	local chunk = building and building:FindFirstChild(P.DeskChunk, true)
	local tablet = chunk and chunk:FindFirstChild(P.DeskTablet)
	return if tablet and tablet:IsA("BasePart") then tablet else nil
end

local function deskPrompt(at: Attachment)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = P.DeskPrompt
	prompt.ActionText = P.DeskAction
	prompt.HoldDuration = Kit.Seats.HoldDuration
	prompt.MaxActivationDistance = P.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Triggered:Connect(function(player: Player)
		local root = rootOf(player)
		if not (root and (root.Position - at.WorldPosition).Magnitude <= P.PromptDistance + P.PromptReach) then
			return
		end
		if HostDesk.isHost(player) then
			HostDesk.openHost(player)
		else
			send(player, V.Desk)
		end
	end)
	prompt.Parent = at
end

-- the desk point on the reservation tablet (made again when a new Building brings a new tablet), else over the desk's
-- top at Plan.HOST_DESK's middle
local function refreshDesk()
	local tablet = deskTablet()
	local want = tablet or workspace.Terrain
	if deskPoint and deskPoint.Parent == want then
		return
	end
	if deskPoint then
		deskPoint:Destroy()
	end
	local at = Instance.new("Attachment")
	at.Name = P.DeskPoint
	if tablet then
		at.Parent = tablet
	else
		local d = Plan.HOST_DESK
		at.Parent = workspace.Terrain
		at.WorldPosition = Kit.world((d[1] + d[3]) / 2, (d[2] + d[4]) / 2, Plan.Z_MAIN + Plan.COUNTER_Z)
	end
	at:AddTag(P.DeskTag)
	deskPrompt(at)
	deskPoint = at
end

local function atDesk(player: Player): boolean
	local root = rootOf(player)
	if not (root and deskPoint) then
		return false
	end
	local d = root.Position - deskPoint.WorldPosition
	return Vector2.new(d.X, d.Z).Magnitude <= P.DeskReach
		and HostRules.leads(deskPoint.WorldPosition.Y, root.Position.Y, P)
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

-- the plan point (x, y) of a world position
local function planOf(v: Vector3): (number, number)
	local o = Kit.world(0, 0, 0)
	return v.X - o.X, -(v.Z - o.Z)
end

-- a room's grill keys: those whose grill stands in its plan rect on the lower floor
local function roomTables(room): { string }
	local m, out = M(), {}
	local lo, hi = Kit.world(0, 0, P.RoomFloor[1]).Y, Kit.world(0, 0, P.RoomFloor[2]).Y
	for _, key in tableKeys() do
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

-- the NPC host walks to the seat when it is on the host's floor and the host is free to (leader's answer)
local function lead(seat: Seat?): boolean
	if not (leader and seat and deskPoint) or not HostRules.leads(deskPoint.WorldPosition.Y, seat.Position.Y, P) then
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
	Claims.releaseAll(h.owner)
	for _, player in h.members do
		letGo(player)
	end
	local i = table.find(holds, h)
	if i then
		table.remove(holds, i)
	end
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
		table.insert(out, { id = r.id, players = table.clone(r.players), party = r.party, size = r.size, at = r.at })
	end
	return out
end

function HostDesk.assign(id: number, key: string): (boolean, string?)
	local r = requestOf(id)
	if not r then
		return false, "NoRequest"
	end
	if not table.find(HostDesk.freeTables(r.size, r.players), key) then
		return false, "NotFree"
	end
	local m = M()
	local owner = HostRules.hold("Party", { id = id, key = key })
	local seats = m.Tables.seatsOf(key)
	for _, seat in seats do
		Claims.claim(seat, owner) -- a seat the party's own booking holds stays the booking's
	end
	local i = table.find(pending, r)
	if i then
		table.remove(pending, i)
	end
	local members = {}
	for _, player in r.players do
		if present(player) then
			table.insert(members, player)
			busy[player] = true
			setAttr(player, P.WaitAttribute, nil)
			heldFor(player, key)
		end
	end
	table.insert(
		holds,
		{ id = id, kind = "Party", key = key, at = os.clock(), members = members, arrived = false, owner = owner }
	)
	markLead(members, key, nil)
	lead(seats[1])
	changed()
	return true, nil
end

function HostDesk.vipBound(isVip: (Player) -> boolean): { Request }
	return HostRules.vipBound(HostDesk.pending(), isVip)
end

function HostDesk.seatVip(id: number, key: string, at: Vector3): (boolean, string?)
	local r = requestOf(id)
	if not r then
		return false, "NoRequest"
	end
	dropRequest(r)
	for _, player in r.players do
		if present(player) then
			send(player, V.Lead, key, at + Vector3.new(0, P.MarkerLift, 0), P.MarkerText)
			task.delay(P.ArriveTimeout, send, player, V.Lead)
		end
	end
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

function HostDesk.request(players: { Player }): number?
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
	local r = { id = nextId, players = list, party = list[1].DisplayName, size = #list, at = os.clock() }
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

function HostDesk.setLeader(fn: ((Seat) -> boolean)?)
	leader = fn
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
		return nil, "NoPlayer"
	end
	local seat = seatPartOf(from)
	local key = seat and M().Tables.grillKeyOf(seat)
	if not key then
		return nil, "NotSeated"
	end
	local refusal = HostRules.inviteRefusal((M().Setting.placeOf(to)), key)
	if refusal then
		return nil, refusal
	end
	if not HostRules.mayInvite(lastInvite[from], now, P) then
		return nil, "TooSoon"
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
		return false, "NoInvite"
	end
	invites[id] = nil
	local m = M()
	local fromSeat = seatPartOf(inv.from)
	if not (present(inv.from) and fromSeat and m.Tables.grillKeyOf(fromSeat) == inv.key) then
		return false, "Gone"
	end
	-- one hold each: a player already waiting or held for, or with a place, keeps theirs
	local refusal = HostRules.acceptRefusal(busy[player] == true, (m.Setting.placeOf(player)))
	if refusal then
		return false, refusal
	end
	local chair = nil
	for _, seat in m.Tables.seatsOf(inv.key) do
		local owner = Claims.owner(seat)
		if seat.Occupant == nil and not seat.Disabled and (owner == nil or HostRules.isPlayerHold(owner)) then
			chair = seat
			break
		end
	end
	if not chair then
		return false, "Full"
	end
	local owner = HostRules.hold("Join", { key = inv.key })
	if Claims.owner(chair) == nil then
		Claims.claim(chair, owner)
	end
	busy[player] = true
	heldFor(player, inv.key)
	table.insert(holds, {
		id = id,
		kind = "Join",
		key = inv.key,
		at = os.clock(),
		members = { player },
		arrived = false,
		owner = owner,
		seat = chair,
	})
	markLead({ player }, inv.key, chair)
	if atDesk(player) then
		lead(chair)
	end
	changed()
	return true, nil
end

-- ---------------------------------------------------------------- private rooms
local function building(): Instance?
	local dalbit = workspace:FindFirstChild("Dalbit")
	return dalbit and dalbit:FindFirstChild("Building")
end

-- the world direction from a room to its corridor, and the face of part looking most that way
local function outOf(room): Vector3
	return Kit.world(room.out[1], room.out[2], 0) - Kit.world(0, 0, 0)
end
local function faceToward(part: BasePart, dir: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -math.huge
	for _, n in Enum.NormalId:GetEnumItems() do
		local d = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n)):Dot(dir)
		if d > bestDot then
			best, bestDot = n, d
		end
	end
	return best
end
-- a part's depth along a face's normal, in studs
local function faceDepth(part: BasePart, face: Enum.NormalId): number
	local s = part.Size
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		return s.Z
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return s.X
	end
	return s.Y
end
-- a face's width and height in studs
local function faceSize(part: BasePart, face: Enum.NormalId): (number, number)
	local s = part.Size
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		return s.X, s.Y
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return s.Z, s.Y
	end
	return s.X, s.Z
end

-- the booker's name on a door plate: one line in LabelFont, Plate.Margin in from every edge, Plate.Line high; a name
-- wider than the plate shrinks to Plate.MinLine, then is cut at the plate's edge with no ellipsis (b29-plates-4). The
-- width is measured in SIGN_FONT, LabelFont's family at its weight (TextService.GetTextSize takes an Enum.Font)
local function plateText(part: BasePart, room, name: string): (SurfaceGui, Attachment)
	local Q = P.Plate
	local face = faceToward(part, outOf(room))
	local w, h = faceSize(part, face)
	local words = string.upper(name)
	local innerW, innerH = (w - 2 * Q.Margin) * Q.Pps, (h - 2 * Q.Margin) * Q.Pps
	local line = math.min(Q.Line * Q.Pps, innerH)
	local wide = TextService:GetTextSize(words, line, Kit.Detail.SIGN_FONT, Vector2.new(math.huge, math.huge)).X
	local size, cut = HostRules.plateLine(wide, innerW, line, Q.MinLine * Q.Pps)
	local gui = Instance.new("SurfaceGui")
	gui.Name = Q.GuiName
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = Q.Pps
	gui.LightInfluence = Q.Light
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = Kit.Palette.Invisible.Transparency
	inner.Size = UDim2.new(1, -2 * Q.Margin * Q.Pps, 1, -2 * Q.Margin * Q.Pps)
	inner.Position = UDim2.fromOffset(Q.Margin * Q.Pps, Q.Margin * Q.Pps)
	inner.ClipsDescendants = true -- a name past the minimum is cut here
	inner.Parent = gui
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = Kit.Palette.Invisible.Transparency
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new(Kit.Display.LabelFont, Enum.FontWeight[Kit.Display.LabelFontWeight])
	label.TextColor3 = Q.Color
	label.TextSize = size
	label.TextScaled = false
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.None
	label.TextXAlignment = if cut then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	label.Text = words
	label.Parent = inner
	-- the plate's washer, WashOut in front of the named face: an Attachment in the plate, released with the name; both
	-- made before either is parented, so a failure leaves nothing on the plate
	local wash = Instance.new("Attachment")
	wash.Name = Q.WashName
	wash.Position = Vector3.FromNormalId(face) * (faceDepth(part, face) / 2 + Q.WashOut)
	Kit.light(wash, Q.WashLight)
	gui.Parent = part
	wash.Parent = part
	return gui, wash
end

local function unlook(id: string)
	local look = looks[id]
	if look then
		for _, inst in look.added do
			inst:Destroy()
		end
		looks[id] = nil
	end
end

-- the glow on the room's screens and the name on its plates, made again on a new Building
local function relook(id: string)
	local booker = bookings[id]
	local b = building()
	if not booker then
		unlook(id)
		return
	end
	if looks[id] and looks[id].building == b then
		return
	end
	unlook(id)
	local room = roomById[id]
	-- recorded before anything is made, so whatever is made is destroyed on release even if a step fails
	local added = {}
	looks[id] = { added = added, building = b }
	local screens = b and b:FindFirstChild(room.screens, true)
	if screens then
		local dir = outOf(room)
		for _, part in screens:GetDescendants() do
			if part:IsA("BasePart") and P.GlowParts[part.Name] then
				local light = Kit.light(part, P.GlowLight, faceToward(part, dir))
				light.Name = P.GlowName
				table.insert(added, light)
			end
		end
	end
	for _, plate in CollectionService:GetTagged(P.Plate.Tag) do
		if
			plate:IsA("BasePart")
			and plate:IsDescendantOf(workspace)
			and plate:GetAttribute(P.Plate.RoomAttribute) == id
		then
			local ok, gui, wash = pcall(plateText, plate, room, booker.DisplayName)
			if ok then
				table.insert(added, gui)
				table.insert(added, wash)
			else
				warn("HostDesk: the plate " .. plate:GetFullName() .. ": " .. tostring(gui))
			end
		end
	end
end

local function publishRoom(id: string)
	local booker = bookings[id]
	if roomsConfig then
		roomsConfig:SetAttribute(id, if booker then booker.DisplayName else "")
		roomsConfig:SetAttribute(string.format(P.ByAttribute, id), if booker then booker.UserId else 0)
	end
end

-- every seat of a booked room's tables held by its booking, those free now (the rest as they free)
local function holdRoom(id: string)
	local m = M() -- first: it may wait for the food scripts, and the booking may end meanwhile
	local owner = bookOwner[id]
	if not owner then
		return
	end
	for _, key in roomTables(roomById[id]) do
		for _, seat in m.Tables.seatsOf(key) do
			bookedSeat[seat] = id
			if Claims.isFree(seat) then
				Claims.claim(seat, owner)
			end
		end
	end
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
		return false, "NoPlayer"
	end
	local ok, why = HostRules.book(bookings, player, id, roomSet)
	if not ok then
		return false, why
	end
	bookOwner[id] = HostRules.hold("Book", { room = id, booker = player })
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
	if owner then
		Claims.releaseAll(owner)
	end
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
	unlook(id)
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
local function offers(now: number)
	local entries = {}
	for _, player in Players:GetPlayers() do
		if atDesk(player) then
			reached[player] = reached[player] or now
			if not busy[player] then
				table.insert(entries, { id = player, party = partyOf(player), at = reached[player] })
			end
		else
			reached[player] = nil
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
		local kept = {}
		for _, player in r.players do
			if present(player) then
				table.insert(kept, player)
			end
		end
		r.players, r.size = kept, #kept
		if #kept == 0 then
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

local function stepRooms()
	for seat in bookedSeat do
		if not seat:IsDescendantOf(workspace) then
			bookedSeat[seat] = nil
		end
	end
	for id in bookings do
		holdRoom(id)
		relook(id)
	end
end

-- each phase alone, the holds first, so one failing phase never keeps holds from ending
local PHASES = {
	{ "holds", stepHolds },
	{ "desk", refreshDesk },
	{ "offers", offers },
	{
		"requests",
		function()
			prunePending()
			serve()
		end,
	},
	{ "invites", stepInvites },
	{ "rooms", stepRooms },
}
local function pass()
	local now = os.clock()
	for _, phase in PHASES do
		local ok, err = pcall(phase[2], now)
		if not ok then
			warn("HostDesk: " .. phase[1] .. ": " .. tostring(err))
		end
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
			HostDesk.request(list)
		end
	elseif verb == V.Book and type(arg) == "string" then
		local root = rootOf(player)
		if
			root
			and deskPoint
			and (root.Position - deskPoint.WorldPosition).Magnitude <= P.PromptDistance + P.PromptReach
		then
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
local function byId(userId: any): Player?
	return if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end
local function ids(list: { Player }): { number }
	local out = {}
	for _, player in list do
		table.insert(out, player.UserId)
	end
	return out
end
HostDesk.CALLS = {
	request = function(...)
		local list = {}
		for _, userId in { ... } do
			table.insert(list, byId(userId))
		end
		return HostDesk.request(list)
	end,
	pending = function()
		local out = {}
		for _, r in HostDesk.pending() do
			table.insert(out, { id = r.id, players = ids(r.players), party = r.party, size = r.size })
		end
		return out
	end,
	freeTables = function(size)
		return HostDesk.freeTables(size)
	end,
	assign = function(id, key)
		return HostDesk.assign(id, key)
	end,
	-- true: a stand-in player host's picker (requests stay pending); false: none (they go to the NPC host)
	picker = function(on)
		HostDesk.setPicker(if on then function() end else nil)
		return on == true
	end,
	holds = function()
		local out = {}
		for _, h in holds do
			table.insert(out, { id = h.id, kind = h.kind, key = h.key, members = ids(h.members), arrived = h.arrived })
		end
		return out
	end,
	book = function(userId, room)
		local player = byId(userId)
		if not player then
			return false, "NoPlayer"
		end
		return HostDesk.book(player, room)
	end,
	release = function(userId)
		local player = byId(userId)
		return player and HostDesk.release(player)
	end,
	rooms = function()
		local out = {}
		for _, r in HostDesk.rooms() do
			local look = looks[r.id]
			local lights, plates, washes = 0, 0, 0
			for _, inst in (look and look.added) or {} do
				if inst:IsA("SurfaceGui") then
					plates += 1
				elseif inst:IsA("Attachment") then
					washes += 1
				else
					lights += 1
				end
			end
			table.insert(out, {
				id = r.id,
				booker = r.booker and r.booker.UserId,
				tables = roomTables(roomById[r.id]),
				lights = lights,
				plates = plates,
				washes = washes,
			})
		end
		return out
	end,
	-- a table's seats as Claims and the seat see them: { name, occupied, owner } (owner: a player hold's kind, "Other"
	-- for any other claim, an NPC party's included, or nil)
	seats = function(key)
		local out = {}
		for _, seat in M().Tables.seatsOf(key) do
			local owner = Claims.owner(seat)
			table.insert(out, {
				name = seat.Name,
				occupied = seat.Occupant ~= nil,
				owner = if HostRules.isPlayerHold(owner) then owner.kind elseif owner ~= nil then "Other" else nil,
			})
		end
		return out
	end,
	invite = function(fromId, toId)
		local from, to = byId(fromId), byId(toId)
		if not (from and to) then
			return nil, "NoPlayer"
		end
		return HostDesk.invite(from, to)
	end,
	accept = function(userId, id)
		local player = byId(userId)
		if not player then
			return false, "NoPlayer"
		end
		return HostDesk.accept(player, id)
	end,
}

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
			return roomTables(roomById[id])
		end,
	})
	table.insert(PHASES, { "trail", trailStep })
	r.OnServerEvent:Connect(function(player, action, arg)
		local ok, err = pcall(onMessage, player, action, arg)
		if not ok then
			warn("HostDesk: a Party message: " .. tostring(err))
		end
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
	local function replate()
		for _, look in looks do
			look.building = nil
		end
	end
	local function watchPlate(plate: Instance)
		plate:GetAttributeChangedSignal(P.Plate.RoomAttribute):Connect(replate)
		replate()
	end
	CollectionService:GetInstanceAddedSignal(P.Plate.Tag):Connect(watchPlate)
	for _, plate in CollectionService:GetTagged(P.Plate.Tag) do
		watchPlate(plate)
	end
	Players.PlayerRemoving:Connect(function(player)
		HostDesk.release(player)
		reached[player], groupOf[player], lastInvite[player] = nil, nil, nil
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
			local ok, err = pcall(pass)
			if not ok then
				warn("HostDesk: " .. tostring(err))
			end
			task.wait(P.Tick)
		end
	end)
end

return HostDesk
