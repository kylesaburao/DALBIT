--!strict
-- The house's host (6b3-L, the Life split): the host greets parties in turn and players stepping out of the main lift
-- core onto the hall (Staff's host machine, S.host.m): a bow and the line over the host on every client (HostLine, sent
-- and stamped by StaffSpeech.send), not while it leads; and it leads players the host desk holds a table for
-- (HostDesk.setLeader, brief 29) to the seat on its floor and back to its post. Its body is LifeStaff's (S.host.npc); S.inCore is who stood in the core last pass.
-- Each sky car bay's host (LifeSkyCar.hosts: a greeting record of its own, posted by LifeStaff) greets the parties the
-- car brought (p.skyCarBay), taken from the house host's queue to its bay's, the same way; the house bay's host leads
-- for desk LifeSkyCar.HOUSE_DESK (Kit.Party.Desks.SkyCar) as the house's host does for the main desk.
--
--   LifeHost.init()          -- at start: a player leaving is forgotten, dropped from the host's queue and clocked out
--                            -- (StaffBus.clockOut); the desks' leads set, the main desk's and the house bay's (a host desk
--                            -- that fails to load is warned about and the house runs on without the lead)
--   LifeHost.hostStep(now)   -- the hosts' step in the pass: players stepping out of the core queued (one out of
--                            -- GreetReach skipped), the car's parties moved to their bay host's queue, and for each host
--                            -- the greeting's end (its party Greeted), a new greeting's bow and line; no greeting timer
--                            -- while a player stands in for a host (its record retired)
--   LifeHost.prune()         -- the host's queue without the arrivals gone on: a party no longer in Greet or out of the
--                            -- house, a player gone (a bay host's is pruned each pass)
--   LifeHost.greet(taker)    -- StaffBus.greet: the player standing in for the host greets the next arrival still waiting
--                            -- (its party Greeted: an ignored one seeks its own table after Kit.Npc.GreetWait, as ever)
--                            -- and HostLine goes up over the player's head; the party's size, 0 for a player, nil for none
--                            -- or for a taker who is not the host's stand-in
-- Kit values: Kit.Npc (GreetReach, TargetTries, SitReach, SpotReach, SkyCar.HouseBay), Kit.Party.LeadPause.
-- Mirror of studio/npc/LifeHost.luau in the project folder.
local Players = game:GetService("Players")

local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeGeo = require("./LifeGeo")
local LifePlaces = require("./LifePlaces")
local LifeBodies = require("./LifeBodies")
local LifeWalk = require("./LifeWalk")
local LifeSkyCar = require("./LifeSkyCar")
local StaffSpeech = require("./StaffSpeech")

local Kit, Machine, Staff, SeatGroups, NpcBody, NpcWalk, StaffBus =
	D.Kit, D.Machine, D.Staff, D.SeatGroups, D.NpcBody, D.NpcWalk, D.StaffBus
local C = Kit.Npc
local What, Event = N.What, N.Event
local hold, animate = NpcBody.hold, NpcBody.animate
local flat, within = LifeGeo.flat, LifeGeo.within
local overlay = LifeBodies.overlay
local go, setOnto, face = LifeWalk.go, LifeWalk.setOnto, LifeWalk.face

local LifeHost = {}

-- a host's greeting record: S.host, or a sky car bay's (LifeSkyCar.hosts)
type Host = { [string]: any }

-- Distinguish a hall exit from a lift leaving the same horizontal footprint.
local function location(player: Player): (boolean?, boolean)
	local root = player.Character and player.Character:FindFirstChild(N.Inst.HumanoidRootPart)
	if player.Parent ~= Players or not root or not root:IsA("BasePart") then
		return nil, false
	end
	local pos = root.Position
	local lo, hi = LifePlaces.coreMin, LifePlaces.coreMax
	local _, _, z = LifeGeo.planOf(pos)
	return within(pos, lo, hi), z >= lo.Z and z <= hi.Z and (flat(pos) - flat(S.hostPost.at)).Magnitude <= C.GreetReach
end

local function waiting(key: any, party: any): boolean
	if party ~= nil then
		return S.partySet[party] == true
			and party.state == N.State.Greet
			and (party.deadline == nil or os.clock() < party.deadline)
	end
	local inside, atDesk = location(key)
	return inside == false and atDesk
end

local function holder(): Player?
	local record = S.host.record
	return if record then StaffBus.holder(S.staffBook, record) else nil
end

local function endBow(h: Host)
	if h.greeting and (h.greeting ~= h.m.current or (h.record and h.record.retired)) then
		if h.npc then
			overlay(h.npc, nil)
		end
		h.greeting = nil
	end
end

-- the car's parties (p.skyCarBay) queued for the house's host go to their bay host's queue instead
local function toBays(bays: { [string]: Host })
	local queue = S.host.m.queue
	for i = #queue, 1, -1 do
		local p = queue[i].party
		local h = if p ~= nil and p.skyCarBay ~= nil then bays[p.skyCarBay] else nil
		if h ~= nil then
			table.remove(queue, i)
			Staff.arrive(h.m, p, p)
		end
	end
end

-- one host's greetings in the pass: the greeting's end (its party Greeted), a new greeting's bow and line; no greeting
-- timer while a player stands in for it (its record retired)
local function greetWith(h: Host, now: number)
	local record = h.record
	local done = if record ~= nil and record.retired == true then nil else Staff.updateHost(h.m, now, C)
	if done and S.partySet[done.party] then
		Machine.handle(done.party, Event.Greeted, now, C, S.rng)
	end
	endBow(h)
	if record and record.retired then
		return
	end
	-- a greeting begins: the bow, and the line over the host on every client (not while it leads a party away)
	local current = h.m.current
	if current and current ~= h.greeting and h.npc and not h.leading then
		overlay(h.npc, N.Anim.Bow)
		local head = h.npc.model:FindFirstChild(N.Inst.Head)
		if head then
			StaffSpeech.send(S.hostLine, head)
		end
	end
	h.greeting = current
end

local function hostStep(now: number)
	-- a player stepping out of the main lift core onto the hall is queued; one who walked on out of reach is skipped
	local taker = holder()
	for _, player in Players:GetPlayers() do
		local inside, atDesk = location(player)
		Staff.crossCore(S.host.m, player, taker, S.inCore[player], inside, atDesk)
		S.inCore[player] = inside == true
	end
	local bays = LifeSkyCar.hosts()
	toBays(bays)
	greetWith(S.host, now)
	for _, h in bays do
		Staff.pruneHost(h.m, nil, waiting)
		greetWith(h, now)
	end
end

function LifeHost.prune()
	Staff.pruneHost(S.host.m, holder(), waiting)
	endBow(S.host)
end

function LifeHost.greet(taker: Player): number?
	local record = S.host.record
	if record == nil or record.retired ~= true or holder() ~= taker then
		return nil
	end
	toBays(LifeSkyCar.hosts())
	local size = Staff.takeGuest(S.host.m, taker, waiting, function(party: any): boolean
		return Machine.handle(party, Event.Greeted, os.clock(), C, S.rng)
	end)
	endBow(S.host)
	if size == nil then
		return nil
	end
	local head = if taker.Character ~= nil then taker.Character:FindFirstChild(N.Inst.Head) else nil
	if head ~= nil then
		StaffSpeech.send(S.hostLine, head)
	end
	return size
end

-- a host's lead (brief 29, HostDesk): asked to lead a party or an invitee to a seat on its floor, the host walks to
-- the seat's approach and stands there LeadPause, then walks back to its post (set onto it when no walk gets there),
-- facing the greeting spot again, one lead at a time; no host, or one already leading, sends instead (false)
local function leader(h: Host, postOf: () -> any): (Seat) -> boolean
	return function(seat: Seat): boolean
		local npc, post = h.npc, postOf()
		if not npc or h.leading or not npc.model.Parent or post == nil then
			return false
		end
		h.leading = true
		task.spawn(function()
			local r = { name = N.Role.Host, npc = npc }
			local fine, err = pcall(function()
				hold(npc, false)
				-- a bench seat is led to where it is taken from (SeatGroups.bench: a U booth's open end)
				local bench = SeatGroups.bench(seat, S.cfg, NpcWalk.approaches)
				local points = if bench ~= nil
					then bench.points
					else SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches)
				for k = 1, math.min(#points, C.TargetTries) do
					if go(r, points[k], C.SitReach) then
						break
					end
				end
				task.wait(Kit.Party.LeadPause)
				if not go(r, post.at, C.SpotReach) then
					setOnto(r, post.at, post.face, "no walk back", What.Post)
				end
				face(r, post.face)
			end)
			if not fine then
				warn("Life: the host's lead: " .. tostring(err))
			end
			if npc.model.Parent then
				hold(npc, true)
				animate(npc)
			end
			h.leading = false
		end)
		return true
	end
end

function LifeHost.init()
	StaffBus.greet = LifeHost.greet
	local connection: any = Players.PlayerRemoving:Connect(function(player)
		S.inCore[player] = nil
		Staff.leave(S.host.m, player)
		if StaffBus.clockOut then
			pcall(StaffBus.clockOut, player)
		end
	end)
	table.insert(S.connections, connection)

	-- the hosts' leads (brief 29, HostDesk): the house's host for the main desk, the house bay's host for its desk
	-- (LifeSkyCar.HOUSE_DESK). A host desk that fails to load is warned about and the house runs on without the lead
	xpcall(function()
		local HostDesk = require("./HostDesk")
		S.host.bookingOf = HostDesk.bookingOf
		HostDesk.setLeader(leader(S.host, function()
			return S.hostPost
		end))
		local bay = LifeSkyCar.hosts()[C.SkyCar.HouseBay]
		HostDesk.setLeader(
			leader(bay, function()
				return bay.post
			end),
			LifeSkyCar.HOUSE_DESK
		)
	end, function(err)
		warn("Life: the host desk's lead: " .. tostring(err))
	end)
end

LifeHost.hostStep = hostStep

return LifeHost
