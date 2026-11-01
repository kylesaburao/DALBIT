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
--                            -- GreetReach skipped), the greeting's end (its party Greeted), a new greeting's bow and line,
--                            -- and a goodbye (LifeStaff.speak, StaffLines' Goodbye) to each party walking out past the
--                            -- host's post on its floor (within GreetReach), once
-- Kit values: Kit.Npc (GreetReach, TargetTries, SitReach, SpotReach), Kit.Party.LeadPause.
-- Mirror of studio/npc/LifeHost.luau in the project folder.
local Players = game:GetService("Players")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeBodies = require(DalbitNpcs.LifeBodies) :: any
local LifeWalk = require(DalbitNpcs.LifeWalk) :: any
local LifeStaff = require(DalbitNpcs.LifeStaff) :: any

local Kit, Machine, Staff, SeatGroups, NpcBody, NpcWalk, StaffBus =
	D.Kit, D.Machine, D.Staff, D.SeatGroups, D.NpcBody, D.NpcWalk, D.StaffBus
local C = Kit.Npc
local What, Event = N.What, N.Event
local GOODBYE = D.StaffLines.ACTION.Goodbye
local hold, animate = NpcBody.hold, NpcBody.animate
local flat, within = LifeGeo.flat, LifeGeo.within
local overlay = LifeBodies.overlay
local go, setOnto, face = LifeWalk.go, LifeWalk.setOnto, LifeWalk.face

local LifeHost = {}

-- a party walking out (Leave) within GreetReach of the host's post on its floor hears the host's goodbye
-- (LifeStaff.speak), once: a party the rate limit holds back is tried again on the next pass while it is still there
local function farewellStep()
	local npc = S.host.npc
	if npc == nil or S.host.leading then
		return
	end
	local post, floor = S.hostPost.at, LifeGeo.floorAt(S.hostPost.at)
	for _, p in S.parties do
		local m = if p.members ~= nil then p.members[1] else nil
		local root = if m ~= nil and m.npc ~= nil then m.npc.root else nil
		if
			p.state == N.State.Leave
			and p.farewell == nil
			and root ~= nil
			and LifeGeo.floorAt(root.Position) == floor
			and (flat(root.Position) - flat(post)).Magnitude <= C.GreetReach
			and LifeStaff.speak(S.host, npc, GOODBYE)
		then
			p.farewell = true
		end
	end
end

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
	local done = Staff.updateHost(S.host.m, now, C)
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
	farewellStep()
end

function LifeHost.init()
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
		require(DalbitNpcs:WaitForChild(N.Module.HostDesk)).setLeader(function(seat)
			local npc = S.host.npc
			if not npc or S.host.leading or not npc.model.Parent then
				return false
			end
			S.host.leading = true
			task.spawn(function()
				local r = { name = N.Role.Host, npc = npc }
				local fine, err = pcall(function()
					hold(npc, false)
					local points = SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches)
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
