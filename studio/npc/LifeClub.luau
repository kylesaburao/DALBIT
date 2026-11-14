--!strict
-- The house life's club (6b3-L, the Life split): ECLIPSE's guests on the pit's (or a set's) spots, dancing facing the
-- DJ, now and then sitting at a free club seat, and a celebrity visit's places across the VIP floor, the ledge's
-- standing places and the pit. The spots are claimed in Claims by the spot set's key (shared with ClubLife); a guest
-- carries spot, spotSet, dances, danceNames and clubSeat.
--
--   LifeClub.freeSpots(set)        -- the free spots of a set (the pit's when none is given): unclaimed, no player on them
--   LifeClub.takeSpot(free, clubber) -- take one of free (removed from it) at random; a clubber's from those nearest
--                                  -- the booth (ClubSpots.nearBooth, Kit.Npc.ClubberBooth) when one is free
--   LifeClub.releaseSpot(r)        -- r's spot claim given up
--   LifeClub.clubCycle(r, want)    -- a guest's evening in the club until its want changes: dance (held while the club
--                                  -- event is on), now and then sit (never during the event), dance again
--   LifeClub.clubRoom(members)     -- a celebrity visit's places in the club (HouseRules.clubRoom, in members' order: each
--                                  -- { guard, star }): the set each takes, the sets by name, the free spots of each set
--                                  -- by name, and the shortfall where even the pit has too few
-- With the clients playing the NPCs (NpcAnimSlots.enabled, brief 61 item 242) a guest's dance is published, not played:
-- a Server-clock record from now at its drawn speed (NpcBody.setAction's third argument), as the club guests' dances
-- keep no beat.
-- Kit values: Kit.Npc (SpotSpacing, ClubberBooth, FaceJitter, StartMin, ClubDanceTime, DanceSpeed, MoveChange,
-- SpotReach, SettleTime, Tick, SeatChoice, TargetTries, ClubSitTime, ClubSitChance, BlockedTime, Dances).
-- Mirror of studio/npc/LifeClub.luau in the project folder.
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeWalk = require(DalbitNpcs.LifeWalk) :: any
local NpcAnimSlots = require(DalbitNpcs.NpcAnimSlots)
local NpcAnimNames = require(DalbitNpcs.NpcAnimNames)

local Plan, NpcBody, NpcWalk, Claims, ClubSpots, Clubbers, HouseRules =
	D.Plan, D.NpcBody, D.NpcWalk, D.Claims, D.ClubSpots, D.Clubbers, D.HouseRules
local C = D.Kit.Npc
local What = N.What
local hold, facing, animate, setAction = NpcBody.hold, NpcBody.facing, NpcBody.animate, NpcBody.setAction
local flat = LifeGeo.flat
local PIT, VIP, spotSet, djAt = LifePlaces.PIT, LifePlaces.VIP, LifePlaces.spotSet, LifePlaces.djAt
local go, lose, placed, setOnto, takeSeat, standUp =
	LifeWalk.go, LifeWalk.lose, LifeWalk.placed, LifeWalk.setOnto, LifeWalk.takeSeat, LifeWalk.standUp

-- a guest and its want: loose records the party modules make
type Member = any
type WantRecord = any
type SpotSet = any

local LifeClub = {}

-- ---------------------------------------------------------------- the club
local function spotClear(set: SpotSet, i: number, roots: { any }): boolean
	for _, root in roots do
		if (flat(root.Position) - flat(set.spots[i])).Magnitude < C.SpotSpacing / 2 then
			return false
		end
	end
	return true
end

-- the free spots of a set (the pit's when none is given): unclaimed, no player standing on them
local function freeSpots(set: SpotSet?): { number }
	set = set or PIT
	local roots, out = NpcWalk.playerRoots(), {}
	for i in set.spots do
		if Claims.isFree(set.key(i)) and spotClear(set, i, roots) then
			table.insert(out, i)
		end
	end
	return out
end

-- take one of free (removed from it) at random; a clubber's from those nearest the booth (PIT_NEAR) when one is free
local PIT_NEAR = ClubSpots.nearBooth(Plan, C, C.ClubberBooth)
local function takeSpot(free: { number }, clubber: boolean?): number
	local choices = if clubber then Clubbers.prefer(free, PIT_NEAR) else free
	local i = choices[S.rng:NextInteger(1, #choices)]
	table.remove(free, table.find(free, i) :: number)
	return i
end

local function releaseSpot(r: Member)
	if r.spot then
		Claims.release(spotSet(r.party, r).key(r.spot), r.party)
		r.spot = nil
	end
end

-- dance on r.spot facing the DJ for duration (held while the club event is on), or until its want changes: a move
-- every MoveChange seconds. Pushed
-- SpotReach off its spot it shuffles back after SettleTime, dancing; pushed off the floor's reach (further than
-- WalkBackReach), or not back by DriftTimeout, it stops dancing and walks back on the navmesh (NpcWalk.walkBack, set onto
-- the spot only when stuck, the reason warned), as ClubLife's dancers do, at most once every BlockedTime
-- (HouseRules.walkBack). A walk back that gives up again under StuckTime after the last set onto the spot
-- (HouseRules.lostOnReset), or a set that did not take, leaves it lost (lose), and it stops
local function dance(r: Member, duration: number, want: WantRecord)
	local npc = r.npc
	local h = npc.humanoid
	local spot = spotSet(r.party, r).spots[r.spot]
	hold(npc, false)
	h.AutoRotate = false
	npc.align.CFrame = (facing(spot, djAt) * CFrame.Angles(
		0,
		math.rad(S.rng:NextNumber(-C.FaceJitter, C.FaceJitter)),
		0
	)).Rotation
	npc.align.Enabled = true
	local stop, nextMove, holding = os.clock() + duration, 0, false
	local offSince: number? = nil
	local backAt, setAt = -math.huge, -math.huge
	while
		(os.clock() < stop or S.eventOn)
		and r.want == want
		and S.alive
		and not r.dead
		and not r.lost
		and npc.model.Parent
	do
		-- the club event holds the stint; when it ends the stint runs on part-way through a new one, so the guests
		-- leave the floor one at a time
		if S.eventOn then
			holding = true
		elseif holding then
			holding = false
			stop = math.max(stop, os.clock() + S.rng:NextNumber(C.StartMin, C.ClubDanceTime[2]))
		end
		if os.clock() >= nextMove then
			local names = r.danceNames
			local name = if #names > 0 then names[S.rng:NextInteger(1, #names)] else nil
			local t = if name ~= nil then r.dances[name] else nil
			if t and NpcAnimSlots.enabled() then
				setAction(npc, t, {
					id = npc.cfg.Anim[name],
					clock = NpcAnimNames.Clock.Server,
					start = workspace:GetServerTimeNow(),
					rate = S.rng:NextNumber(C.DanceSpeed[1], C.DanceSpeed[2]),
					looped = true,
					name = name,
					priority = NpcAnimNames.Priority.Action,
					fade = npc.cfg.Fade,
				})
			else
				setAction(npc, t)
				if t then
					t:AdjustSpeed(S.rng:NextNumber(C.DanceSpeed[1], C.DanceSpeed[2]))
				end
			end
			nextMove = os.clock() + S.rng:NextNumber(C.MoveChange[1], C.MoveChange[2])
		end
		local off, now = (flat(npc.root.Position) - flat(spot)).Magnitude, os.clock()
		if HouseRules.walkBack(off, if offSince ~= nil then now - offSince else nil, now - backAt, C) then
			offSince = nil
			setAction(npc, nil)
			local arrived, why = NpcWalk.walkBack(npc, spot, C.SpotReach, npc.align.CFrame.Rotation)
			backAt = os.clock()
			if not arrived then
				if HouseRules.lostOnReset(backAt - setAt, C) then
					lose(r, "its walk back gave up again soon after it was set onto its spot: " .. tostring(why))
					break
				end
				setAt = backAt
				warn("Life: " .. tostring(r.name) .. " set onto its spot: " .. tostring(why))
				if not placed(r, spot) then
					lose(r, "a set onto its spot did not take")
					break
				end
			end
			nextMove = 0
		elseif off > C.SpotReach then
			local since = if offSince ~= nil then offSince else now
			offSince = since
			if now - since >= C.SettleTime then
				h:MoveTo(spot)
			end
		elseif offSince ~= nil then
			offSince = nil
			h:MoveTo(npc.root.Position)
		end
		animate(npc)
		task.wait(C.Tick)
	end
	h:MoveTo(npc.root.Position)
	npc.align.Enabled = false
	h.AutoRotate = true
	setAction(npc, nil)
end

-- sit at a free ECLIPSE seat (a random one of the nearest SeatChoice, TargetTries of them) for ClubSitTime, or until
-- its want changes or the club event starts. The seat is claimed by the guest itself, so a seat a party-mate holds is never taken or freed.
local function clubSit(r: Member, want: WantRecord)
	local pos = r.npc.root.Position
	local candidates: { any } = {}
	for _, s in S.clubSeats do
		if Claims.isFree(s) and not s.Occupant and not s.Disabled and s.Parent then
			table.insert(candidates, s)
		end
	end
	table.sort(candidates, function(a, b)
		return (a.Position - pos).Magnitude < (b.Position - pos).Magnitude
	end)
	local tries = 0
	while #candidates > 0 and tries < C.TargetTries and r.want == want do
		tries += 1
		local seat = table.remove(candidates, S.rng:NextInteger(1, math.min(C.SeatChoice, #candidates)))
		if Claims.isFree(seat) and not seat.Occupant and Claims.claim(seat, r) then
			if takeSeat(r, seat, false, r.at) then
				r.clubSeat = true
				local stop = os.clock() + S.rng:NextNumber(C.ClubSitTime[1], C.ClubSitTime[2])
				while os.clock() < stop and r.want == want and r.npc.humanoid.SeatPart and not S.eventOn do
					task.wait(C.Tick)
					animate(r.npc)
				end
				standUp(r)
				return
			end
			Claims.release(seat, r)
		end
	end
end

-- a celebrity visit's places in the club (HouseRules.clubRoom, in members' order: each { guard, star }): the set
-- each takes, the free spots of each set by name, and the shortfall where even the pit has too few
local function clubRoom(members: { any }): (any, { [string]: SpotSet }, { [string]: { number } }, any)
	local sets: { [string]: SpotSet } = { Vip = VIP, Stand = LifePlaces.STANDS, Pit = PIT }
	local free: { [string]: { number } }, counts: { [string]: number } = {}, {}
	for name, set in sets do
		free[name] = freeSpots(set)
		counts[name] = #free[name]
	end
	local room, short = HouseRules.clubRoom(members, counts)
	return room, sets, free, short
end

-- a guest's evening in the club until its want changes: dance, now and then sit (never while the club event is on),
-- dance again
local function clubCycle(r: Member, want: WantRecord)
	local npc = r.npc
	if not r.dances then
		r.dances = NpcBody.loadSet(npc, C.Dances, Enum.AnimationPriority.Action, true)
		r.danceNames = {}
		for _, name in C.Dances do
			if r.dances[name] then
				table.insert(r.danceNames, name)
			end
		end
	end
	while r.want == want and S.alive and not r.dead and not r.lost and npc.model.Parent do
		if not r.spot then
			local set = spotSet(r.party, r)
			if r.party.visit then
				-- a visit's dancer (back from a walk away, or between stints) takes the best place free now: a VIP tile,
				-- else a standing place, else the pit (clubRoom); with none it keeps its set and waits
				local room, sets = clubRoom({ r })
				set = if room then sets[room[1]] else set
				r.spotSet = set
			end
			local free = freeSpots(set)
			if #free == 0 then
				-- no spot to be had: wait where it stands, then try again
				task.wait(C.BlockedTime)
				continue
			end
			local i = free[S.rng:NextInteger(1, #free)]
			Claims.claim(set.key(i), r.party)
			r.spot = i
			local arrived, why = go(r, set.spots[i], C.SpotReach, r.at)
			if not arrived and not setOnto(r, set.spots[i], djAt, why, What.Spot) then
				break
			end
		end
		dance(r, S.rng:NextNumber(C.ClubDanceTime[1], C.ClubDanceTime[2]), want)
		releaseSpot(r)
		if r.want == want and not S.eventOn and S.rng:NextNumber() < C.ClubSitChance then
			clubSit(r, want)
		end
	end
	releaseSpot(r)
end

LifeClub.freeSpots = freeSpots
LifeClub.takeSpot = takeSpot
LifeClub.releaseSpot = releaseSpot
LifeClub.clubCycle = clubCycle
LifeClub.clubRoom = clubRoom

return LifeClub
