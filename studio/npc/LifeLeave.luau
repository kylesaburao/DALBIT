--!strict
-- A party's walk out (brief 14 section 5 item 6; 6b3-L, the Life split): it gathers on waiting spots claimed for it in
-- its floor's lift hall (by the door of the car assigned to its call, LifePlaces.assignedCar), and only once everyone
-- is there calls a lift (Lifts.depart, toward the street); each guest with a spot steps in while the ticket holds the
-- doors; then whoever is aboard rides (handed to the street at the street floor, StreetGuests, else removed in the
-- shut car) and the stragglers let that car go and call the next (LiftWait at most, LiftTries calls in all). The
-- party carries leaveFloor, waitCar, calling, depart (its ticket), missed, missedAt, liftCalls, boarding.
--
--   LifeLeave.leaveStep(p, now)  -- the Leave state's step (a club party regroups first: LifeSeek.regroupStep); each pass
--                                -- the party may hear its goodbye (LifeSpeech.farewellStep)
--   LifeLeave.gather(p)          -- the party gathers on lobby spots claimed for it (LifeParties.lobbyPoints)
--   LifeLeave.callLift(p), board(p, ticket, now), ride(p, leaving, ticket), setOut(handed, ticket) -- the call, the
--                                -- doors' end of waiting, the ride down, and the set out of the car at the street
-- Kit values: Kit.Npc (LiftWait, LiftTries, StreetFloor, SpotReach, Tick).
-- Mirror of studio/npc/LifeLeave.luau in the project folder.

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeWalk = require(DalbitNpcs.LifeWalk) :: any
local LifeParties = require(DalbitNpcs.LifeParties) :: any
local LifeSeek = require(DalbitNpcs.LifeSeek) :: any
local LifeSpeech = require(DalbitNpcs.LifeSpeech) :: any

local Kit, Machine = D.Kit, D.Machine
local Claims, NpcWalk, HouseRules = D.Claims, D.NpcWalk, D.HouseRules
local Lifts = D.Lifts
local C = Kit.Npc
local Want, What, Event = N.Want, N.What, N.Event
local snap = LifeGeo.snap
local SNAP_ABOVE = LifeGeo.SNAP_ABOVE
local assignedCar, leaveDir = LifePlaces.assignedCar, LifePlaces.leaveDir
local setOnto = LifeWalk.setOnto
local handOver, despawn = LifeParties.handOver, LifeParties.despawn
local setWants, verdict = LifeParties.setWants, LifeParties.verdict
local lobbyPoints, floorOf = LifeParties.lobbyPoints, LifeParties.floorOf
local regroupStep = LifeSeek.regroupStep

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifeLeave = {}

-- the party (or what is left of it) gathers on lobby spots claimed for it, each guest walking there under the stuck rule;
-- a guest past the last free spot (lobbyPoints warns) stands where it is
local function gather(p: Party)
	p.waitCar = assignedCar(p.leaveFloor, leaveDir(p.leaveFloor))
	local pts = lobbyPoints(p, #p.members)
	setWants(p, function(_, k)
		if pts[k] == nil then
			return { kind = Want.Stand }
		end
		return {
			kind = Want.Walk,
			points = { pts[k].at },
			reach = C.SpotReach,
			reset = true,
			face = pts[k].face,
			what = What.Gather,
		}
	end, true)
end

-- call a lift on the party's floor (Lifts.depart yields until its doors are open); then the step in: guest k walks to
-- the ticket's spot k (never set onto it; the walk halts once the doors stop waiting), a guest past the last spot
-- stands. A car with no room for anyone is let go, and the party calls again once it has gone
local function callLift(p: Party)
	local ok, ticket = pcall(Lifts.depart, p.leaveFloor, #p.members, C.LiftWait, C.StreetFloor)
	p.calling = false
	if not ok then
		warn("Life: party " .. p.id .. " could not call a lift: " .. tostring(ticket))
		ticket = nil
	end
	if not S.partySet[p] then
		if ticket then
			pcall(ticket.release)
		end
		return
	end
	p.liftCalls = (p.liftCalls or 0) + 1
	if not ticket then
		return
	end
	if #ticket.spots == 0 then
		ticket.release()
		p.missed, p.missedAt = ticket, os.clock()
		return
	end
	-- out of the lobby to the lift: its lobby spots are free for the next party
	Claims.releaseAll(p)
	p.depart = ticket
	setWants(p, function(_, k)
		local spot = ticket.spots[k]
		if not spot then
			return { kind = Want.Stand }
		end
		return {
			kind = Want.Walk,
			points = { snap(spot.Position) },
			reach = C.SpotReach,
			halt = true,
			manners = false,
			face = spot.Position + spot.LookVector,
			what = What.Board,
		}
	end)
end

-- guests handed to the street still in their car once it no longer stands open at the street (its doors held
-- Kit.Lifts.ExitHold at most, or less on a rider's request: the ticket's exiting): each is set once onto a landing
-- point in front of its doors (the ticket's exits), warned, so none rides on with the car, a player's ride included
local function setOut(handed: { any }, ticket: any)
	local deadline = os.clock() + C.LiftWait
	while S.alive and ticket.exiting() and os.clock() < deadline do
		task.wait(C.Tick)
	end
	local exits = ticket.exits
	if not S.alive or #exits == 0 then
		return
	end
	for k, h in handed do
		local npc = h.npc
		if npc.model.Parent and ticket.aboard(npc.root.Position) then
			local spot = exits[(k - 1) % #exits + 1]
			local feet = NpcWalk.floorUnder(spot.Position, SNAP_ABOVE, S.cfg) or spot.Position
			warn(
				"Life: "
					.. tostring(h.name)
					.. " set out of the lift at the street: still in the car as its doors closed"
			)
			NpcWalk.setOnto(npc, feet, spot.Rotation)
		end
	end
end

-- guests riding down: the ticket's close shuts the doors on them; at the street (the ticket's landed, with the street
-- there to take them) they are handed to it, and any still in the car once its doors stop waiting on the step out are
-- set out (setOut); else they are removed in the car. Any of the party's stragglers (p.members) found in the shut car
-- after all rides with them
local function ride(p: Party, leaving: { Member }, ticket: any)
	local guests = if ticket.landed then LifeLinks.streetGuests() else nil
	task.spawn(function()
		local ok, err = pcall(ticket.close)
		if not ok then
			warn("Life: party " .. p.id .. "'s lift would not close: " .. tostring(err))
		end
		if S.partySet[p] and ticket.gone() then
			for i = #p.members, 1, -1 do
				local m = p.members[i]
				if m.npc and m.npc.model.Parent and ticket.aboard(m.npc.root.Position) then
					table.remove(p.members, i)
					m.want = { kind = Want.Stand }
					table.insert(leaving, m)
				end
			end
		end
		if guests ~= nil and guests.room(#leaving) then
			local landedOk, landed = pcall(ticket.landed, C.LiftWait)
			local handed = {}
			if landedOk and landed then
				for _, m in leaving do
					local npc = m.npc
					if handOver(m, guests) then
						table.insert(handed, { name = m.name, npc = npc })
					end
				end
			end
			for _, m in leaving do
				despawn(m)
			end
			if #handed == 0 then
				-- nobody steps out: the doors need not wait (with guests out, Lifts holds them till no NPC is in the cab)
				pcall(ticket.out)
			else
				local setOk: boolean, setErr: unknown = pcall(setOut, handed, ticket)
				if not setOk then
					warn("Life: party " .. p.id .. "'s step out at the street: " .. tostring(setErr))
				end
			end
			return
		end
		for _, m in leaving do
			despawn(m)
		end
	end)
end

-- The doors stop waiting (the ticket's hold is over, or every step is): whoever is aboard rides; a guest still
-- stepping there stops where it stands. The rest are stragglers: they stand back on the lobby's spots and take the
-- next car once this one has gone. An NPC never holds the doors past the hold: a guest still holding them
-- (the ticket's inDoor, Lifts' door-line test) is set once, warned (HouseRules.unblock), onto its spot in the car when
-- aboard, else onto its lobby point; no other guest is set onto a spot in a car, so nobody lands in a closing one
local function board(p: Party, ticket: any, now: number)
	local toLobby = {}
	for k, m in p.members do
		local npc = m.npc
		if npc and npc.model.Parent then
			local fix = HouseRules.unblock(ticket.inDoor(npc.root), ticket.aboard(npc.root.Position))
			local spot = ticket.spots[k]
			if fix == N.Unblock.Cab and spot then
				warn(
					"Life: "
						.. tostring(m.name)
						.. " set onto its lift spot: in the doorway as the doors stopped waiting"
				)
				NpcWalk.setOnto(npc, snap(spot.Position), spot.Rotation)
			elseif fix then
				toLobby[m] = true
			end
		end
	end
	local aboard, left = {}, {}
	for _, m in p.members do
		if m.npc and m.npc.model.Parent and ticket.aboard(m.npc.root.Position) then
			m.want = { kind = Want.Stand }
			table.insert(aboard, m)
		else
			table.insert(left, m)
		end
	end
	-- the party is its stragglers from here (ride's check for any in the shut car sees only them)
	p.depart, p.members = nil, left
	if #aboard > 0 then
		ride(p, aboard, ticket)
	else
		ticket.release()
	end
	if #left == 0 then
		p.boarding = true
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		return
	end
	p.missed, p.missedAt = ticket, now
	gather(p)
	for _, m in left do
		local w = m.want
		if toLobby[m] and m.npc and w.points then
			setOnto(m, w.points[1], nil, "in the lift's doorway as its doors stopped waiting", w.what)
		end
	end
end

-- The walk out (brief 14 §5 item 6): the party gathers in its floor's lift lobby, each guest walking under the stuck
-- rule (reset onto its place only when stuck); only once everyone is there does it call a lift. The lift come, each
-- guest with a spot steps in; the doors wait on the step while the ticket holds them (BoardHold at most, or till a
-- rider's request), then close with whoever is aboard (board). Stragglers let that car go before they call the next
-- (LiftWait at most), LiftTries calls in all
local function leaveStep(p: Party, now: number)
	LifeSpeech.farewellStep(p) -- a staff member near says goodbye, once
	if not p.entered or regroupStep(p, now) then
		return
	end
	if #p.members == 0 and not p.calling and not p.depart then
		-- nobody left to take: no lift needed
		Machine.handle(p, Event.Arrived, now, C, S.rng)
		return
	end
	if not p.depart then
		if p.calling then
			-- its call's car assigned (or another): over to that car's door
			local car = assignedCar(p.leaveFloor, leaveDir(p.leaveFloor))
			if car and car ~= p.waitCar then
				Claims.releaseAll(p)
				gather(p)
			end
			return
		end
		if not p.leaveFloor then
			Claims.releaseAll(p)
			p.group, p.area = nil, nil
			p.leaveFloor = floorOf(p)
			gather(p)
			return
		end
		if not verdict(p, now, math.huge) then
			return -- still gathering in the lobby
		end
		if p.missed and not p.missed.gone() and now - p.missedAt < C.LiftWait then
			return -- letting the car it missed go
		end
		p.missed = nil
		if (p.liftCalls or 0) >= C.LiftTries then
			-- no lift took it: the last resort, out of the house where it stands
			warn("Life: no lift took party " .. p.id .. "; removed where it stood")
			Machine.handle(p, Event.Failed, now, C, S.rng)
			return
		end
		p.calling = true
		task.spawn(callLift, p)
		return
	end
	-- the step in: the doors wait while the ticket holds them and a guest is still stepping
	if p.depart.holding() and not verdict(p, now, math.huge) then
		return
	end
	board(p, p.depart, now)
end

LifeLeave.gather = gather
LifeLeave.callLift = callLift
LifeLeave.setOut = setOut
LifeLeave.ride = ride
LifeLeave.board = board
LifeLeave.leaveStep = leaveStep

return LifeLeave
