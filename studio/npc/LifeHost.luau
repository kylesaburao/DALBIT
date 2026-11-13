--!strict
-- The house's host (6b3-L, the Life split): the host greets parties in turn and players stepping out of the main lift
-- core onto the hall (Staff's host machine, S.host.m): a bow and the line over the host on every client (HostLine), not
-- while it leads; and it leads players the host desk holds a table for (HostDesk.setLeader, brief 29) to the seat on
-- its floor and back to its post. Its body is LifeStaff's (S.host.npc); S.inCore is who stood in the core last pass.
--
--   LifeHost.init()          -- at start: a player leaving is forgotten, dropped from the host's queue and clocked out
--                            -- (StaffBus.clockOut); the host desk's lead set (a host desk that fails to load is warned
--                            -- about and the house runs on without the lead)
--   LifeHost.hostStep(now)   -- the host's step in the pass: players stepping out of the core queued (one out of
--                            -- GreetReach skipped), the greeting's end (its party Greeted), a new greeting's bow and line;
--                            -- no greeting timer while a player stands in for the host (S.host.record retired)
--   LifeHost.prune()         -- the host's queue without the arrivals gone on: a party no longer in Greet, a player gone
--   LifeHost.greet(taker)    -- StaffBus.greet: the player standing in for the host greets the next arrival still waiting
--                            -- (its party Greeted: an ignored one seeks its own table after Kit.Npc.GreetWait, as ever)
--                            -- and HostLine goes up over the player's head; the party's size, 0 for a player, nil for none
--                            -- or for a taker who is not the host's stand-in
-- Kit values: Kit.Npc (GreetReach, TargetTries, SitReach, SpotReach), Kit.Party.LeadPause.
-- Mirror of studio/npc/LifeHost.luau in the project folder.
local Players = game:GetService("Players")

local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeGeo = require("./LifeGeo")
local LifePlaces = require("./LifePlaces")
local LifeBodies = require("./LifeBodies")
local LifeWalk = require("./LifeWalk")

local Kit, Machine, Staff, SeatGroups, NpcBody, NpcWalk, StaffBus =
	D.Kit, D.Machine, D.Staff, D.SeatGroups, D.NpcBody, D.NpcWalk, D.StaffBus
local C = Kit.Npc
local What, Event = N.What, N.Event
local hold, animate = NpcBody.hold, NpcBody.animate
local flat, within = LifeGeo.flat, LifeGeo.within
local overlay = LifeBodies.overlay
local go, setOnto, face = LifeWalk.go, LifeWalk.setOnto, LifeWalk.face

local LifeHost = {}

local function hostStep(now: number)
	-- a player stepping out of the main lift core onto the hall is queued; one who walked on out of reach is skipped
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild(N.Inst.HumanoidRootPart)
		if root then
			local inside = within(root.Position, LifePlaces.coreMin, LifePlaces.coreMax)
			if S.inCore[player] and not inside then
				Staff.arrive(S.host.m, player, nil)
			end
			S.inCore[player] = inside
			if (flat(root.Position) - flat(S.hostPost.at)).Magnitude > C.GreetReach then
				Staff.leave(S.host.m, player)
			end
		end
	end
	-- while a player stands in for the host, the player's GREET (StaffBus.greet) is the greeting, not a timer
	local record = S.host.record
	local done = if record ~= nil and record.retired == true then nil else Staff.updateHost(S.host.m, now, C)
	if done then
		if S.partySet[done.party] then
			Machine.handle(done.party, Event.Greeted, now, C, S.rng)
		end
		if S.host.npc then
			overlay(S.host.npc, nil)
		end
	end
	-- a greeting begins: the bow, and the line over the host on every client (not while it leads a party away)
	local current = S.host.m.current
	if current and current ~= S.host.greeting and S.host.npc and not S.host.leading then
		overlay(S.host.npc, N.Anim.Bow)
		local head = S.host.npc.model:FindFirstChild(N.Inst.Head)
		if head then
			S.hostLine:FireAllClients(head)
		end
	end
	S.host.greeting = current
end

function LifeHost.prune()
	local queue = S.host.m.queue
	for i = #queue, 1, -1 do
		local a = queue[i]
		local gone = if a.party ~= nil then a.party.state ~= N.State.Greet else a.key.Parent == nil
		if gone then
			table.remove(queue, i)
		end
	end
end

function LifeHost.greet(taker: Player): number?
	local record = S.host.record
	if record == nil or record.retired ~= true or StaffBus.holder(S.staffBook, record) ~= taker then
		return nil
	end
	LifeHost.prune()
	local m = S.host.m
	local arrival = m.current or table.remove(m.queue, 1)
	m.current, m.deadline, m.state = nil, nil, Staff.STATE.AtPost
	if arrival == nil then
		return nil
	end
	local head = if taker.Character ~= nil then taker.Character:FindFirstChild(N.Inst.Head) else nil
	if head ~= nil then
		S.hostLine:FireAllClients(head)
	end
	if S.partySet[arrival.party] then
		Machine.handle(arrival.party, Event.Greeted, os.clock(), C, S.rng)
		return arrival.party.size
	end
	return 0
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

	-- the host's lead (brief 29, HostDesk): asked to lead a party or an invitee to a seat on its floor, the host walks to
	-- the seat's approach and stands there LeadPause, then walks back to its post (set onto it when no walk gets there),
	-- facing the greeting spot again, one lead at a time; no host, or one already leading, sends instead (false). A host
	-- desk that fails to load is warned about and the house runs on without the lead
	xpcall(function()
		require("./HostDesk").setLeader(function(seat)
			local npc = S.host.npc
			if not npc or S.host.leading or not npc.model.Parent then
				return false
			end
			S.host.leading = true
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
					if not go(r, S.hostPost.at, C.SpotReach) then
						setOnto(r, S.hostPost.at, S.hostPost.face, "no walk back", What.Post)
					end
					face(r, S.hostPost.face)
				end)
				if not fine then
					warn("Life: the host's lead: " .. tostring(err))
				end
				if npc.model.Parent then
					hold(npc, true)
					animate(npc)
				end
				S.host.leading = false
			end)
			return true
		end)
	end, function(err)
		warn("Life: the host desk's lead: " .. tostring(err))
	end)
end

LifeHost.hostStep = hostStep

return LifeHost
