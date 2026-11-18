--!strict
-- A party's walk out (brief 14 section 5 item 6; 6b3-L, the Life split): it gathers on waiting spots claimed for it in
-- its floor's lift hall (by the door of the car assigned to its call, LifePlaces.assignedCar), and calls a lift
-- (Lifts.depart, toward the street) once everyone is there, or at LeaveGatherLimit after the gather began without the
-- guests still on their way (HouseRules.lateGuests: warned by name, they stay where they are and are removed with the
-- party, LifeParties.removeParty); each guest with a spot steps in while the ticket holds the doors; then whoever is
-- aboard rides (handed to the street at the street floor, StreetGuests, else removed in the shut car) and the
-- stragglers let that car go and call the next (LiftWait at most, LiftTries calls in all). Before the gather, while the
-- hall has too few free spots for it, the party stays where it is (WaitHold, Kit.Npc.Waiting.Hold at most). The party
-- carries holdFrom, leaveFloor, waitCar, gatherAt, lateGuests, calling, depart (its ticket), boardSpots (member -> its car spot), missed, missedAt, liftCalls,
-- boarding. A party the sky car takes (LifeSkyCar.leaveStep) walks to MOONLIGHT's bay instead and flies out.
--
--   LifeLeave.leaveStep(p, now)  -- the Leave state's step (a club party regroups first: LifeSeek.regroupStep); each pass
--                                -- the party may hear its goodbye (LifeSpeech.farewellStep)
--   LifeLeave.gather(p)          -- the party gathers on lobby spots claimed for it (LifeParties.lobbyPoints), from now
--                                -- (gatherAt)
--   LifeLeave.dropLate(p, now)   -- the gather cut at LeaveGatherLimit: the guests still walking leave the party's walk
--   LifeLeave.callLift(p), board(p, ticket, now), ride(p, leaving, ticket), setOut(handed, ticket) -- the call, the
--                                -- doors' end of waiting, the ride down, and the set out of the car at the street
-- Kit values: Kit.Npc (LiftWait, LiftTries, LeaveGatherLimit, StreetFloor, SpotReach, Tick, Waiting.Hold).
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
local LifeSkyCar = require("./LifeSkyCar")
local WaitHold = require("./WaitHold")
local BoardSpots = require("./BoardSpots")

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
local setWants, verdict, results = LifeParties.setWants, LifeParties.verdict, LifeParties.results
local lobbyPoints, lobbyRoom, floorOf = LifeParties.lobbyPoints, LifeParties.lobbyRoom, LifeParties.floorOf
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
	p.gatherAt = os.clock()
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

-- a late guest seated with its gather walk never started: the Play run's clue to what held it (its want, whether the
-- walker started it, the party's state, whether its body is lent to the club)
local function diagnose(p: Party, m: Member)
	local npc, w = m.npc, m.want
	local seated = npc ~= nil and (npc.humanoid.SeatPart ~= nil or m.seat ~= nil)
	if not seated or (w ~= nil and w.started == true) then
		return
	end
	warn(
		"LifeLeave: "
			.. tostring(m.name)
			.. " still seated, its gather walk not started: want "
			.. (if w ~= nil then tostring(w.kind) .. " " .. tostring(w.what) else "none")
			.. ", started "
			.. tostring(if w ~= nil then w.started else nil)
			.. ", epoch "
			.. tostring(if w ~= nil then w.epoch else nil)
			.. " of "
			.. tostring(p.epoch)
			.. ", party "
			.. tostring(p.state)
			.. ", lent "
			.. tostring(m.lent ~= nil)
	)
end

-- the gather cut at Kit.Npc.LeaveGatherLimit after it began (HouseRules.lateGuests): the guests still on their way
-- leave the party's walk for p.lateGuests, warned once by name, and stand where they are till the party is removed
-- (LifeParties.removeParty despawns them); the party goes on with the guests there
local function dropLate(p: Party, now: number)
	if p.gatherAt == nil then
		return
	end
	local late = HouseRules.lateGuests(results(p), #p.members, p.gatherAt, now, C.LeaveGatherLimit)
	if #late == 0 then
		return
	end
	if p.lateGuests == nil then
		p.lateGuests = {}
	end
	local names = {}
	for i = #late, 1, -1 do
		local m = table.remove(p.members, late[i])
		diagnose(p, m)
		table.insert(p.lateGuests, m)
		table.insert(names, 1, tostring(m.name))
	end
	warn(
		"LifeLeave: party "
			.. p.id
			.. " calls its lift without "
			.. table.concat(names, ", ")
			.. ": still on their way to the lift hall at the gather's limit; removed with the party"
	)
end

-- call a lift on the party's floor (Lifts.depart yields until its doors are open); then the step in: guest k walks to
-- the ticket's spot k (never set onto it; the walk halts once the doors stop waiting), straight through the doorway
-- from its front point (the ticket's stepIn, LifeWalk's), a guest past the last spot stands. A car with no room for
-- anyone is let go, and the party calls again once it has gone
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
	-- each member keeps its own spot: the member list is compacted as members are pruned, so board looks a spot up by member
	p.boardSpots = BoardSpots.assign(p.members, ticket.spots)
	setWants(p, function(_, k)
		local spot = ticket.spots[k]
		if not spot then
			return { kind = Want.Stand }
		end
		local read, step = pcall(ticket.stepIn, k)
		local into: { Vector3 }? = nil
		if read then
			local points = {}
			for i, at in step do
				points[i] = snap(at)
			end
			into = points
		else
			warn("Life: party " .. p.id .. "'s step into its lift car: " .. tostring(step))
		end
		return {
			kind = Want.Walk,
			points = { snap(spot.Position) },
			stepIn = into,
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
					-- its step out of the car (the ticket's stepOut), which the street walks first
					local read, out = pcall(ticket.stepOut, #handed + 1)
					if not read then
						warn("Life: party " .. p.id .. "'s step out at the street: " .. tostring(out))
					end
					if handOver(m, guests, if read then out else nil) then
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
	for _, m in p.members do
		local npc = m.npc
		if npc and npc.model.Parent then
			local fix = HouseRules.unblock(ticket.inDoor(npc.root), ticket.aboard(npc.root.Position))
			local spot = if p.boardSpots ~= nil then p.boardSpots[m] else nil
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
	p.depart, p.boardSpots, p.members = nil, nil, left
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
-- rule (reset onto its place only when stuck); once everyone is there it calls a lift, or at the gather's limit
-- without the guests still on their way (dropLate). The lift come, each
-- guest with a spot steps in; the doors wait on the step while the ticket holds them (BoardHold at most, or till a
-- rider's request), then close with whoever is aboard (board). Stragglers let that car go before they call the next
-- (LiftWait at most), LiftTries calls in all
local function leaveStep(p: Party, now: number)
	LifeSpeech.farewellStep(p) -- a staff member near says goodbye, once
	if not p.entered or regroupStep(p, now) or LifeSkyCar.leaveStep(p, now) then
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
			-- too few free waiting spots in its floor's lift hall (another party gathering, a visit's fans): it stays
			-- where it is, at its table, until there are, Kit.Npc.Waiting.Hold at most (WaitHold)
			local floor = floorOf(p)
			p.holdFrom = p.holdFrom or now
			local free, total = lobbyRoom(floor)
			if not WaitHold.ready(free, #p.members, total, now - p.holdFrom, C.Waiting.Hold) then
				return
			end
			Claims.releaseAll(p)
			p.group, p.area = nil, nil
			p.leaveFloor = floor
			gather(p)
			return
		end
		dropLate(p, now)
		if #p.members == 0 then
			-- nobody got there in time: no lift needed
			Machine.handle(p, Event.Arrived, now, C, S.rng)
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
LifeLeave.dropLate = dropLate
LifeLeave.callLift = callLift
LifeLeave.setOut = setOut
LifeLeave.ride = ride
LifeLeave.board = board
LifeLeave.leaveStep = leaveStep

return LifeLeave
