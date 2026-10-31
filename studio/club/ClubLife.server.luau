-- ECLIPSE's crowd (phase 6e, README section on ECLIPSE): publishes the club's client values and runs the club's
-- NPCs, the pit's Dancers, the VIP floor's VipDancers and Hina, the DJ, in Workspace.DalbitCrowd (outside the
-- Building, so its snapshot is unchanged). Values come from Kit.ClubLife; geometry from Plan, never typed.
--
-- Client values: ReplicatedStorage.ClubLife (a Configuration) carries one attribute per Kit.ClubLife.Client entry
-- (same name and value), the club's geometry in world space (ClubMin and ClubMax: the club box, Kit.clubBox, from the pit
-- floor to the ceiling; VestibuleMin and VestibuleMax: the vestibule with its walls, which the club box contains;
-- PitCenter: the pit floor's centre; PitRadii: the pit's world x and z half-extents, the semi-axes of its inscribed
-- oval) and one attribute Anim_<Name> per Kit.ClubLife.Anim id. They are all set before any NPC spawns.
--
-- VIP floor (phase 5q, the user): VipDancers more dancers, in EventLooks' looks, dance on the VIP ledge's lit dance
-- inlay all the time and never sit: its spots (ClubSpots.vipSpots, the inlay's tile centres, VipPreferred taken first)
-- are claimed, drifted between and walked back to as the pit's are. Each dancer keeps to its own area, the pit or the
-- VIP floor.
-- Dancers: each cycles dance -> sit -> dance for ever (no sitting during the club event, below). It dances at a free spot in the pit (spots on a SpotSpacing
-- grid inside the pit floor's oval, SpotInset in from its edges) for DanceTime seconds, then walks to a free Seat in
-- the ECLIPSE zone (Workspace.Dalbit.Building.Lower.Eclipse, the VIP ledge included, found again after a Building
-- swap; a seat with an Occupant or one another NPC is heading for is skipped; a bench seat with no near place to stand
-- is taken from its bench's open end and slid into, and left the same way: SeatGroups.bench, NpcWalk.slide), sits for
-- SitTime seconds, and walks back to a free spot. At start about
-- StartDancing of them dance and the rest sit, each part-way through its time, so they come and go one at a time.
-- Walking uses PathfindingService (AgentRadius from Kit, no jumping; the pit is reached by its steps). A walker with
-- no progress for BlockedTime re-plans; truly stuck (no path, or no progress for StuckTime) it tries another seat or
-- spot; stuck on every try for a spot, or stuck walking back to its own, it is reset onto the spot, the reason warned:
-- the only time an NPC moves without walking after it spawns, besides a sitter's slide along a bench. A walker making progress is never reset, however long it takes. A walker steps aside from a
-- player just ahead of it.
--
-- While it dances a dancer drifts: every DriftGap seconds it walks at DriftSpeed to a free spot DriftReach from its
-- own (giving up its old spot), its dance playing over the walk. Pushed more than SpotReach off its spot, it shuffles
-- back after SettleTime; pushed off the floor's reach (further than WalkBackReach), or not back by DriftTimeout, it stops
-- dancing and walks back on the navmesh as a plain walk, then dances again. It faces the DJ the whole time (an AlignOrientation, AutoRotate off), so it shuffles across
-- the floor rather than turning round, and a new spot's facing is a smooth turn, not a jump.
--
-- The experienced clubbers (brief 18 item 25): ClubberShare of the Dancers slots (Clubbers.isClubber, so
-- Clubbers.count of them; within the fixed cast, not extra) wear the dancers' part of ClubberLookData's looks
-- (Clubbers.partition, ClubberDancerLooks of them; the Life script's clubber guests wear the rest, so no look is
-- worn twice over); the rest wear the dancer looks. A clubber takes a free pit spot among the ClubberBooth share
-- nearest the DJ booth (ClubSpots.nearBooth) whenever one is free there, for its first spot and each drift, and never
-- a VIP spot. It carries npc.clubber, which b1's ClubDance weights its moves by. The cast dances all night already, so no stay rule applies here (the house's
-- clubber guests' is the Life script's).
-- The club event (phase 5q): while ServerStorage.<Kit.ClubLife.Event.folder>'s Event attribute is true (the folder
-- and its attributes made here when missing), every dancer dances: a sitter stands and walks to a free spot, a stint
-- is held till the event ends, and nobody goes to sit; then the cycle resumes, each stint running on part-way through
-- a new one. The event's extra dancers are the Life script's (by lift, as the club's
-- customers come), which writes their count, EventDancers, on the same folder; this script's dancers are a fixed cast at
-- every crowd level.
--
-- The B2B (brief 18 item 14; values Kit.ClubLife.B2B, the schedule ClubLife's B2B module): when the event starts, the
-- two B2B DJs (ClubLooks.B2B) walk in from the service lift to the booth's waiting spots (trip, below), shoulder to
-- shoulder either side of the deck, and the three share the booth in turn, Hina first:
-- the primary stands at the deck (Hina's spot) and plays the DJ loops; the others dance the club's Dances at their
-- waiting spots, react to the crowd, and play DropMove on each drop; the primary hands over every HandoverPhrases
-- phrases (B2B's grid on the playing track's published tempo, cue map or NominalBpm) and after a track change, once
-- the DJ at the decks has mixed the new track in (B2B.swapAt), round-robin, a short sidestep (the outgoing DJ by the
-- back line to the waiting spot the incoming one left). The next DJ in the rotation (DjNext) stands beside the free
-- player (B2B.handoverSlots) and preps on the free gear (each client's DjGear); the third hypes. Every DJ at a spot
-- faces the crowd exactly (Kit.ClubLife.B2B.Facing, plan -x). When the event ends Hina takes the deck back, and the B2B DJs walk back out to the service lift and are removed there, unseen; an event that changes while
-- they walk turns them round. Each DJ model in the booth carries DjRole, DjSlot and DjNext (Kit.ClubLife.Client) for
-- the clients, and ReplicatedStorage.ClubLife carries DjOnAir, DjMixEnd and DjHandoverAt (dropLoop, b2bLoop).
-- The drop signal: ServerStorage.<Event.folder>.<Kit.ClubLife.DropSignal>, a BindableEvent this script alone fires,
-- once per cue entry of the playing ECLIPSE track's map (Kit.ClubLife.Cues) as its time passes, with { track, kind,
-- time, peak } (CueClock steps the map each Tick at the player's place in its track: Track, TrackStart, PausedAt;
-- a track change or a seek resets it); a track with an empty map fires nothing. The hype DJs' drop move listens; the
-- B2B's track changes are the same clock's. A track's tempo for the B2B is its <TempoAttribute><key> BPM on
-- ReplicatedStorage.ClubLife when published, else its map's or NominalBpm.
--
-- Physics: the NPCs are solid, unanchored and server-owned, their parts NpcHeft times their material's density, so a
-- player walking into one pushes it a little; FallingDown and Ragdoll are off, so a push never topples one. A sitter is
-- welded to its anchored seat. The DJs' roots are anchored at the club console's edge, facing the crowd, and move by
-- CFrame.
--
-- Animation runs here, so it replicates: dances from Kit.ClubLife.Anim, the move changing every MoveChange seconds;
-- ClubDance picks each move (by the set mix for the kind of track, at the track's tempo and on its beat, with the
-- crowd moments on its peaks and the Jumpstyle pairs); walk, idle and sit from
-- Kit.ClubLife.Default by a small state animator (sitting -> Sit, moving -> Walk, else Idle), since the built
-- characters have no Animate script. The primary DJ rotates the DjLoops every DjLoopTime seconds and now and then
-- plays one of the DjReacts; its drop hands-up is ClubShake's, on each client. An id of 0 (not uploaded yet) is skipped. Every NPC
-- updates at Tick, not per frame. Destroying this script removes the crowd and the client values and frees its NPCs'
-- seats and spots.
--
-- Bodies, animation and walking are the shared modules in ServerScriptService.DalbitNpcs (NpcBody, NpcWalk), given
-- Kit.ClubLife's values; the pit spots are ClubSpots'; seats and pit spots are reserved in its Claims, which every NPC
-- script shares, so the house's NPCs and the dancers never head for the same one.
-- Mirror of studio/club/ClubLife.server.luau in the project folder.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))
local ClubLooks = require(script.Parent:WaitForChild("ClubLooks"))
local EventLooks = require(script.Parent:WaitForChild("EventLooks"))
local B2B = require(script.Parent:WaitForChild("B2B"))
local CueClock = require(script.Parent:WaitForChild("CueClock"))
local EarlyDjs = require(script.Parent:WaitForChild("EarlyDjs"))
local ClubCues = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("ClubCues"))
local Transport = require(ReplicatedStorage:WaitForChild("DalbitSound"):WaitForChild("Transport"))
local ClubDance = require(script.Parent:WaitForChild("ClubDance"))
local DanceTempo = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("DanceTempo"))
local DjPlan = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("DjPlan"))
local DjGearTimes = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("DjGearTimes"))
local ClubberLookData = require(script.Parent:WaitForChild("ClubberLookData"))
local DalbitNpcs = ServerScriptService:WaitForChild("DalbitNpcs")
local NpcBody = require(DalbitNpcs:WaitForChild("NpcBody"))
local NpcWalk = require(DalbitNpcs:WaitForChild("NpcWalk"))
local Claims = require(DalbitNpcs:WaitForChild("Claims"))
local HouseRules = require(DalbitNpcs:WaitForChild("HouseRules"))
local ClubSpots = require(DalbitNpcs:WaitForChild("ClubSpots"))
local SeatGroups = require(DalbitNpcs:WaitForChild("SeatGroups"))
local Clubbers = require(DalbitNpcs:WaitForChild("Clubbers"))

local C = Kit.ClubLife
local rng = Random.new()

local hold, facing, unseat, sitDown = NpcBody.hold, NpcBody.facing, NpcBody.unseat, NpcBody.sitDown
local animate, setAction = NpcBody.animate, NpcBody.setAction
local walkTo = NpcWalk.walkTo

-- ---------------------------------------------------------------- geometry (as Build derives it)
local zL = Plan.Z_LOWER
local dn = Plan.DANCE
-- the pit (ClubSpots, shared with the house's club customers): its centre and floor height
local pit = ClubSpots.pit(Plan)
local zPit = pit.z
local pitX, pitY = pit.x, pit.y

local function box(x0, y0, z0, x1, y1, z1)
	local a, b = Kit.world(x0, y0, z0), Kit.world(x1, y1, z1)
	return a:Min(b), a:Max(b)
end

-- the club with its vestibule (Kit.clubBox)
local clubMin, clubMax = Kit.clubBox()
local v, vw = Plan.VESTIBULE, Plan.VESTIBULE_WALL
local vestMin, vestMax = box(v[1], v[2] - vw, zL, v[3] + vw, v[4] + vw, Plan.Z_LOWER_CEIL)

-- the booth's spots (Kit.ClubLife.B2B, from Plan), on the DJ_PLINTH: the deck's centre, Hina's spot, which the booth
-- monitors aim at; a waiting spot each side of it, shoulder to shoulder; the back line a DJ sidesteps along behind the
-- others; the way the booth faces (the crowd's, a plan direction)
local B = C.B2B
local zDj = zL + Plan.DJ_PLINTH
local function djSpot(p)
	return Kit.world(p[1], p[2], zDj)
end
-- a plan direction { dx, dy } as a world direction
local function worldDir(d)
	return Kit.world(d[1], d[2], 0) - Kit.world(0, 0, 0)
end
local boothFacing = worldDir(B.Facing)
local djFeet = djSpot(B.Deck)
local pitCenter = Kit.world(pitX, pitY, zPit)

-- ---------------------------------------------------------------- client values
local function cleanOld(parent, name)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

cleanOld(ReplicatedStorage, "ClubLife")
cleanOld(workspace, C.CrowdFolder)

local config = Instance.new("Configuration")
config.Name = "ClubLife"
for name, value in C.Client do
	config:SetAttribute(name, value)
end
config:SetAttribute("ClubMin", clubMin)
config:SetAttribute("ClubMax", clubMax)
config:SetAttribute("VestibuleMin", vestMin)
config:SetAttribute("VestibuleMax", vestMax)
config:SetAttribute("PitCenter", pitCenter)
config:SetAttribute("PitRadii", Vector2.new((dn[3] - dn[1]) / 2, (dn[4] - dn[2]) / 2))
for name, id in C.Anim do
	config:SetAttribute("Anim_" .. name, id)
end
config.Parent = ReplicatedStorage

local crowd = Instance.new("Folder")
crowd.Name = C.CrowdFolder
crowd.Parent = workspace

-- the modules' values: Kit.ClubLife's, with the floor raycast ignoring the crowd and the
-- house's NPCs (the Life script's Workspace.DalbitHouse, whenever it exists)
local cfg = table.clone(C)
cfg.FloorExclude = { crowd }
local function excludeHouse(child)
	if child.Name == "DalbitHouse" and child:IsA("Folder") then
		cfg.FloorExclude[2] = child
	end
end
local houseFolder = workspace:FindFirstChild("DalbitHouse")
if houseFolder then
	excludeHouse(houseFolder)
end
workspace.ChildAdded:Connect(excludeHouse)

local npcs = {} -- every NPC this script spawned, to free its claims

-- the club event: ServerStorage.<Event.folder>'s Event attribute (the staff's event mode sets it), the folder and its
-- attributes made when missing (false, and no event dancers: the Life script brings those and counts them)
local EVENT = C.Event
local clubState = ServerStorage:FindFirstChild(EVENT.folder)
if not clubState then
	clubState = Instance.new("Folder")
	clubState.Name = EVENT.folder
	clubState.Parent = ServerStorage
end
if clubState:GetAttribute(EVENT.event) == nil then
	clubState:SetAttribute(EVENT.event, false)
end
if clubState:GetAttribute(EVENT.count) == nil then
	clubState:SetAttribute(EVENT.count, 0)
end
local eventOn = clubState:GetAttribute(EVENT.event) == true
local eventGen = 0 -- counts the event's changes: a handover under way gives up when it moves on
local onEventEnd -- the B2B's (eventEnded, below): Hina takes the deck at once
clubState:GetAttributeChangedSignal(EVENT.event):Connect(function()
	local was = eventOn
	eventOn = clubState:GetAttribute(EVENT.event) == true
	eventGen += 1
	if was and not eventOn and onEventEnd then
		task.spawn(onEventEnd)
	end
end)
-- the club's drop signal (Kit.ClubLife.DropSignal), made when missing; its listeners keep it across a restart of
-- this script
local dropSignal = clubState:FindFirstChild(C.DropSignal)
if not (dropSignal and dropSignal:IsA("BindableEvent")) then
	dropSignal = Instance.new("BindableEvent")
	dropSignal.Name = C.DropSignal
	dropSignal.Parent = clubState
end

script.Destroying:Connect(function()
	crowd:Destroy()
	config:Destroy()
	for _, npc in npcs do
		Claims.releaseAll(npc)
	end
end)

-- ---------------------------------------------------------------- dancing spots and seats
-- the two dancing areas, each { spots, key (a spot's key in Claims), first (the spot indices taken before the rest, or
-- nil), near (the spots a clubber takes first, or nil) }: the pit, spots on a SpotSpacing grid from its centre inside
-- the floor's oval SpotInset in from its edges, its near the ClubberBooth share nearest the DJ booth
-- (ClubSpots.nearBooth), and the VIP floor, the dance inlay's tile centres, VipPreferred first (ClubSpots). A dancer
-- dances in its own area (npc.area).
local pitArea = { spots = ClubSpots.spots(Plan, Kit.world, C), key = ClubSpots.key, first = nil,
	near = ClubSpots.nearBooth(Plan, C, C.ClubberBooth) }
local vipArea = { spots = ClubSpots.vipSpots(Plan, Kit.world), key = ClubSpots.vipKey, first = C.VipPreferred,
	near = nil }

-- the ECLIPSE zone's seats, found again whenever Workspace.Dalbit's Building is a new one (a rebuild or a swap), as
-- the Life script finds its tables again
local dalbit = workspace:WaitForChild("Dalbit")
dalbit:WaitForChild("Building"):WaitForChild("Lower"):WaitForChild("Eclipse")
local seatsOf, seats = nil, {}
local function scanSeats()
	local b = dalbit:FindFirstChild("Building")
	if b == seatsOf then
		return
	end
	seatsOf, seats = b, {}
	local lower = b and b:FindFirstChild("Lower")
	local zone = lower and lower:FindFirstChild("Eclipse")
	for _, d in (if zone then zone:GetDescendants() else {}) do
		if d:IsA("Seat") then
			table.insert(seats, d)
		end
	end
end

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end

-- plan x and y of a world point (Kit.world's axes)
local ORIGIN = Kit.world(0, 0, 0)
local EAST, NORTH = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN
local function planOf(v)
	local d = v - ORIGIN
	return d:Dot(EAST), d:Dot(NORTH)
end

-- reserve a random free spot in npc's area (no player within half a SpotSpacing) for npc; near (a point) limits it to
-- the spots DriftReach from near; without near, a free one of the area's first spots is taken before the rest. A
-- clubber takes one of the area's near spots (by the booth) when one is free, for its first spot and each drift.
local function freeSpot(npc, near)
	local area = npc.area
	local roots, free, firsts = NpcWalk.playerRoots(), {}, {}
	for i, p in area.spots do
		local d = near and (flat(p) - flat(near)).Magnitude
		if Claims.isFree(area.key(i))
			and (not near or (d >= C.DriftReach[1] and d <= C.DriftReach[2]))
		then
			local clear = true
			for _, r in roots do
				if (flat(r.Position) - flat(p)).Magnitude < C.SpotSpacing / 2 then
					clear = false
					break
				end
			end
			if clear then
				table.insert(free, i)
				if not near and area.first and table.find(area.first, i) then
					table.insert(firsts, i)
				end
			end
		end
	end
	if #firsts > 0 then
		free = firsts
	end
	if npc.clubber and area.near then
		free = Clubbers.prefer(free, area.near)
	end
	if #free == 0 then
		return nil
	end
	local i = free[rng:NextInteger(1, #free)]
	Claims.claim(area.key(i), npc)
	return i
end

local function freeSeats()
	scanSeats()
	local out = {}
	for _, s in seats do
		if Claims.isFree(s) and not s.Occupant and not s.Disabled and s.Parent then
			table.insert(out, s)
		end
	end
	return out
end

-- ---------------------------------------------------------------- bodies
-- a dancer faces the DJ, give or take FaceJitter
local function danceFacing(feet)
	return facing(feet, djFeet) * CFrame.Angles(0, math.rad(rng:NextNumber(-C.FaceJitter, C.FaceJitter)), 0)
end

-- unseat and give up its seat
local function standUp(npc)
	unseat(npc)
	if npc.seat then
		Claims.release(npc.seat, npc)
		npc.seat = nil
	end
end

local function spawnNpc(look)
	local npc, err = NpcBody.spawn(look, ClubLooks.build, cfg)
	if not npc then
		warn("ClubLife: skipping " .. tostring(look.name) .. ": " .. tostring(err))
		return nil
	end
	-- counted in NpcWalk.stats as the club's
	npc.group = "club"
	table.insert(npcs, npc)
	return npc
end

local function enter(npc, cf)
	NpcBody.enter(npc, cf, crowd)
end

-- ---------------------------------------------------------------- dancing
local DANCES = C.Dances
-- a DJ animation's tempo (DanceTempo: djRate, djStart and djSteer, below); forward declarations, as djLoop uses them
-- before the track's tempo is in reach
local djRate, djStart, djSteer

-- the moves, at the track's tempo and on its beat, the crowd moments, the Jumpstyle pairs and the glowsticks a
-- dancer may carry for a stint (ClubDance); it hears the drop signal, ServerStorage.<Event.folder>.<Kit.ClubLife.DropSignal>, whenever that exists
local clubDance = ClubDance.start({
	Kit = Kit, NpcBody = NpcBody, clubState = clubState, dalbit = dalbit, rng = rng, owner = script,
})

-- npc's next move from ClubDance, at its tempo, beat and hype (a DJ's too), and the track and name playing
local function danceTrack(npc)
	clubDance:play(npc)
	return npc.action, npc.club and npc.club.name
end

local function driftGap()
	return os.clock() + rng:NextNumber(C.DriftGap[1], C.DriftGap[2])
end

-- off its spot further than a shuffle will do: stop dancing, walk back on the navmesh (NpcWalk.walkBack, set onto the
-- spot only when stuck, the reason warned), dance again
local function walkBack(npc, goal)
	setAction(npc, nil)
	local arrived, why = NpcWalk.walkBack(npc, goal, C.SpotReach, npc.align.CFrame.Rotation)
	if not arrived then
		warn("ClubLife: " .. tostring(npc.name) .. " set onto its spot: " .. tostring(why))
	end
	danceTrack(npc)
end

-- Dance on npc.spot for duration (held while the club event is on; when it ends the stint runs on part-way through a
-- new one, so the dancers leave the floor one at a time), facing the DJ: the move changes every MoveChange seconds; every DriftGap seconds it
-- drifts to a free spot DriftReach away; pushed SpotReach off its spot, it shuffles back after SettleTime. While
-- ClubDance holds it in a crowd moment or a Jumpstyle pair (clubDance:held) it neither drifts nor shuffles. The stint
-- may come with glowsticks, held till it ends (clubDance:stint and rest). A drift or
-- shuffle ends on arrival within SpotReach; one that has not got there by DriftTimeout, or a dancer pushed further
-- than WalkBackReach off its spot (off the floor's reach), walks back.
local function dance(npc, duration)
	local h = npc.humanoid
	hold(npc, false)
	h.AutoRotate = false
	h.WalkSpeed = C.DriftSpeed
	local spots, key = npc.area.spots, npc.area.key
	npc.align.CFrame = danceFacing(spots[npc.spot]).Rotation
	npc.align.Enabled = true
	danceTrack(npc)
	clubDance:stint(npc)
	local now = os.clock()
	local stop, nextMove, nextDrift = now + duration, now + rng:NextNumber(C.MoveChange[1], C.MoveChange[2]), driftGap()
	local movingSince, offSince, holding = nil, nil, false
	while (os.clock() < stop or eventOn) and npc.model.Parent do
		task.wait(C.Tick)
		now = os.clock()
		if eventOn then
			holding = true
		elseif holding then
			holding = false
			stop = math.max(stop, now + rng:NextNumber(C.StartMin, C.DanceTime[2]))
		end
		if now >= nextMove then
			danceTrack(npc)
			nextMove = now + rng:NextNumber(C.MoveChange[1], C.MoveChange[2])
		end
		local goal = spots[npc.spot]
		local off = (flat(npc.root.Position) - flat(goal)).Magnitude
		if off > C.WalkBackReach then
			-- off the floor's reach (checked first, so a drift falling due never starts from there)
			movingSince, offSince = nil, nil
			walkBack(npc, goal)
			nextDrift = driftGap()
		elseif movingSince then
			if off <= C.SpotReach then
				movingSince = nil
				h:MoveTo(npc.root.Position)
				nextDrift = driftGap()
			elseif now - movingSince > C.DriftTimeout then
				movingSince = nil
				walkBack(npc, goal)
				nextDrift = driftGap()
			else
				h:MoveTo(goal)
			end
		elseif clubDance:held(npc) then
			-- a moment or pair holds it where it stands until released; a drift falling due waits a fresh gap
			offSince = nil
			if now >= nextDrift then
				nextDrift = driftGap()
			end
		elseif now >= nextDrift then
			local i = freeSpot(npc, goal)
			if i then
				Claims.release(key(npc.spot), npc)
				npc.spot = i
				npc.align.CFrame = danceFacing(spots[i]).Rotation
				movingSince, offSince = now, nil
				h:MoveTo(spots[i])
			else
				nextDrift = driftGap()
			end
		elseif off > C.SpotReach then
			offSince = offSince or now
			if now - offSince >= C.SettleTime then
				movingSince, offSince = now, nil
				h:MoveTo(goal)
			end
		else
			offSince = nil
		end
		animate(npc)
	end
	h:MoveTo(npc.root.Position)
	npc.align.Enabled = false
	h.AutoRotate = true
	h.WalkSpeed = C.WalkSpeed
	setAction(npc, nil)
	clubDance:rest(npc)
end

-- ---------------------------------------------------------------- the cycle
local function release(npc)
	if npc.spot then
		Claims.release(npc.area.key(npc.spot), npc)
		npc.spot = nil
	end
end

-- walk to a free spot in its area (TargetTries spots), else (stuck on every try) reset onto one, the reason warned;
-- true when standing on a spot. A walk that finds no path from a pocket narrower than the path agent (a stool's side,
-- where a dancer steps off its seat) steps out of it once (NpcWalk.roomNear, stepOff) before the next try.
local function goDance(npc)
	if npc.humanoid.SeatPart then
		standUp(npc)
	end
	local spots = npc.area.spots
	local why, out = nil, false
	for try = 1, C.TargetTries do
		local i = freeSpot(npc)
		if not i then
			break
		end
		npc.spot = i
		local arrived
		arrived, why = walkTo(npc, spots[i], C.SpotReach)
		if arrived then
			return true
		end
		release(npc)
		if why == "NoPath" and not out and try < C.TargetTries then
			out = true
			local p = NpcWalk.roomNear(npc)
			if p then
				NpcWalk.count("stepOuts", npc.group)
				NpcWalk.stepOff(npc, nil, p)
			end
		end
	end
	local i = freeSpot(npc)
	if not i then
		return false
	end
	npc.spot = i
	if why then
		local p, s = npc.root.Position, spots[i]
		warn(string.format("ClubLife: %s set onto a dancing spot: %s (from %.0f,%.0f,%.0f to %.0f,%.0f,%.0f)",
			tostring(npc.name), why, p.X, p.Y, p.Z, s.X, s.Y, s.Z))
	end
	NpcWalk.setOnto(npc, spots[i], danceFacing(spots[i]).Rotation)
	return true
end

-- walk to a free seat (TargetTries seats, nearest first; TargetTries of its approaches) and sit; true when seated. A bench seat with no near place to
-- stand (SeatGroups.bench) is taken from its bench's open end and slid into (NpcWalk.slide), when no one sits on the way.
local function goSit(npc)
	local candidates = freeSeats()
	local pos = npc.root.Position
	table.sort(candidates, function(a, b)
		return (a.Position - pos).Magnitude < (b.Position - pos).Magnitude
	end)
	-- a random one of the nearest SeatChoice, so dancers spread over the club
	local tries = 0
	local from, lastWhy, lastSeat = pos, nil, nil
	while #candidates > 0 and tries < C.TargetTries do
		tries += 1
		local seat = table.remove(candidates, rng:NextInteger(1, math.min(C.SeatChoice, #candidates)))
		if Claims.isFree(seat) and not seat.Occupant then
			Claims.claim(seat, npc)
			npc.seat, npc.approach = seat, nil
			local bench = SeatGroups.bench(seat, cfg, NpcWalk.approaches)
			local first = if bench then bench.from else seat
			local points = if bench then bench.points else SeatGroups.approaches(seat, cfg, NpcWalk.approaches)
			for k = 1, math.min(#points, C.TargetTries) do
				local arrived, why = walkTo(npc, points[k], C.SitReach)
				if arrived then
					npc.approach = points[k]
					break
				end
				lastWhy, lastSeat = why, seat
			end
			-- sat from where it stands: within SitReach of the approach it got to
			if npc.approach and (flat(npc.root.Position) - flat(npc.approach)).Magnitude <= C.SitReach
				and not seat.Occupant and (not bench or SeatGroups.clear(bench, nil))
			then
				sitDown(npc, first)
				task.wait(C.Tick)
				if npc.humanoid.SeatPart == first and (not bench or NpcWalk.slide(npc, first, seat, bench.path)) then
					animate(npc)
					return true
				end
				unseat(npc)
			end
			if npc.approach then
				-- got there but could not sit (taken meanwhile, or the bench's way blocked)
				lastWhy, lastSeat = "could not sit down", seat
			end
			Claims.release(seat, npc)
			npc.seat, npc.approach = nil, nil
		end
	end
	-- every try failed: said once, in plan coordinates, as goDance does
	if tries > 0 and lastSeat then
		local fx, fy = planOf(from)
		local tx, ty = planOf(lastSeat.Position)
		warn(string.format("ClubLife: %s could not reach a seat: %s (from %.0f, %.0f to %.0f, %.0f)",
			tostring(npc.name), tostring(lastWhy), fx, fy, tx, ty))
	end
	return false
end

-- sit for duration, or until the club event starts
local function sit(npc, duration)
	local stop = os.clock() + duration
	while os.clock() < stop and npc.humanoid.SeatPart and not eventOn do
		task.wait(C.Tick)
		animate(npc)
	end
	local seat = npc.seat
	-- a bench seat is left the way it was taken: along the bench to its open end, when no one sits on the way
	local bench = seat and npc.humanoid.SeatPart == seat and SeatGroups.bench(seat, cfg, NpcWalk.approaches)
	if bench and SeatGroups.clear(bench, npc.humanoid) and NpcWalk.slide(npc, seat, bench.from, bench.path) then
		seat = bench.from
	end
	standUp(npc)
	-- step off the seat onto the floor, so the next path starts there (NpcWalk.stepOff)
	if seat and npc.approach then
		NpcWalk.stepOff(npc, seat, npc.approach)
		npc.approach = nil
	end
	task.wait(C.Tick)
	animate(npc)
end

-- first: the time left in the state it starts in (seated when not dancing)
local function dancerLoop(npc, dancing, first)
	if not dancing then
		sit(npc, first)
		first = nil
		dancing = goDance(npc)
	end
	while npc.model.Parent do
		-- no spot to be had: wait where it stands, then try again
		while not dancing and npc.model.Parent do
			task.wait(C.BlockedTime)
			dancing = goDance(npc)
		end
		dance(npc, first or rng:NextNumber(C.DanceTime[1], C.DanceTime[2]))
		first = nil
		release(npc)
		if not eventOn and goSit(npc) then
			sit(npc, rng:NextNumber(C.SitTime[1], C.SitTime[2]))
		end
		dancing = goDance(npc)
	end
end

-- a VIP floor dancer dances for ever: stint after stint on its spot, drifting over the floor's spots, never sitting; one
-- with no spot (pushed off and its spot taken) waits where it stands, then walks to another
local function vipLoop(npc)
	while npc.model.Parent do
		if npc.spot then
			dance(npc, rng:NextNumber(C.DanceTime[1], C.DanceTime[2]))
		else
			task.wait(C.BlockedTime)
			goDance(npc)
		end
	end
	release(npc)
end

-- npc.dances: its loaded moves (an id of 0 is left out), which ClubDance draws from
local function loadDances(npc)
	npc.dances = NpcBody.loadSet(npc, DANCES, Enum.AnimationPriority.Action, true)
end

-- ---------------------------------------------------------------- the DJs
local CL = C.Client
local SECONDS_A_MINUTE = 60 -- a BPM's minute, for a beat period
local PRIMARY, HYPE, LEAVING = CL.DjPrimary, CL.DjHype, CL.DjLeaving

local function setRole(npc, role)
	npc.role = role
	npc.model:SetAttribute(CL.DjRole, role)
end

-- where a DJ stands for the clients (DjSlot): its slot, or DjWalking while a scripted walk moves it or it stands
-- aside for the deck DJ's load (standAside: no prep there)
local function showSlot(npc)
	npc.model:SetAttribute(CL.DjSlot, if npc.moving or npc.aside then CL.DjWalking else npc.slot)
end

-- a DJ at a spot faces the crowd exactly (B.Facing, plan -x), so its gear animations' targets hold
local function atSpot(feet)
	return facing(feet, feet + boothFacing)
end

-- A DJ's act, by its role, each Tick: the primary rotates the DjLoops every DjLoopTime seconds (never the same twice
-- running); a hype DJ dances (the club's Dances, its move changing every MoveChange seconds); either reacts now and
-- then (a DjReacts move, DjReactChance at each DjReactGap). A walking DJ (moving) leaves its animation to the walk, and
-- picks again once it stops. These are the base layer: each client's DjGear plays the gear over them (Action3); the
-- deck's DjLoops stop once the gear set is uploaded (B2B.deckLoops), its arms the gear layer's alone.
local function djLoop(npc)
	local loops = NpcBody.loadSet(npc, C.DjLoops, Enum.AnimationPriority.Action, true)
	local reacts = NpcBody.loadSet(npc, C.DjReacts, Enum.AnimationPriority.Action2, false)
	loadDances(npc)
	npc.dropTrack = NpcBody.loadTrack(npc.animator, C.Anim[B.DropMove], Enum.AnimationPriority.Action2, false)
	-- the deck's loops: none once the gear set is uploaded (B2B.deckLoops); the clients' gear layer covers its time
	local loopNames, reactNames = {}, {}
	for _, n in B2B.deckLoops(C.DjLoops, C.Anim, C.Gear.Uploaded) do
		if loops[n] then
			table.insert(loopNames, n)
		end
	end
	for _, n in C.DjReacts do
		if reacts[n] then
			table.insert(reactNames, n)
		end
	end
	animate(npc)
	local current, acting, stop, nextReact, nextLock = nil, nil, 0, 0, 0
	-- the DJ's own loop playing (a DjLoops move), started on the beat and locked to it every LockTick; a
	-- hype DJ's dances are ClubDance's, which plays and locks them
	local playing, playingName = nil, nil
	local function play(track, name)
		setAction(npc, track)
		playing, playingName = track, name
		if track then
			djStart(track, name)
		end
	end
	while npc.model.Parent do
		if npc.moving or npc.role == nil or npc.role == LEAVING then
			-- walking, or on its way in or out: the walk animates it
			acting, playing = nil, nil
		else
			local now = os.clock()
			if npc.role ~= acting or now >= stop then
				acting = npc.role
				if acting == HYPE then
					danceTrack(npc)
					playing, playingName = nil, nil
					stop = now + rng:NextNumber(C.MoveChange[1], C.MoveChange[2])
				else
					if #loopNames == 0 then
						play(nil, nil)
					else
						local choices = {}
						for _, n in loopNames do
							if n ~= current or #loopNames == 1 then
								table.insert(choices, n)
							end
						end
						current = choices[rng:NextInteger(1, #choices)]
						play(loops[current], current)
					end
					stop = now + rng:NextNumber(C.DjLoopTime[1], C.DjLoopTime[2])
				end
				nextReact = now + rng:NextNumber(C.DjReactGap[1], C.DjReactGap[2])
			end
			if now >= nextReact then
				nextReact = now + rng:NextNumber(C.DjReactGap[1], C.DjReactGap[2])
				if #reactNames > 0 and rng:NextNumber() < C.DjReactChance then
					local name = reactNames[rng:NextInteger(1, #reactNames)]
					reacts[name]:Play(C.Fade)
					reacts[name]:AdjustSpeed(djRate(name))
				end
			end
			-- the loop's rate and lock: an event or track change takes at once, drift is pulled back onto the beat
			if playing and now >= nextLock then
				nextLock = now + C.LockTick
				djSteer(playing, playingName)
			end
		end
		task.wait(C.Tick)
	end
end

-- Walk a DJ along pts (feet positions, the first where it stands) at WalkSpeed, its walk playing at the stride's
-- rate, facing the way it goes, or the world direction face throughout when given (a sidestep: the booth is narrower
-- than a body is wide); then it faces the crowd (atSpot). Its root is anchored: it moves by CFrame.
local function djWalk(npc, pts, face)
	local id = (npc.walkId or 0) + 1 -- a later walk (cancelWalk) supersedes this one
	npc.walkId = id
	npc.moving = true
	showSlot(npc)
	setAction(npc, nil)
	local name, rate = NpcBody.gait(C.WalkSpeed, npc.humanoid.HipHeight / C.StrideHipHeight, false, npc.cfg)
	NpcBody.setBase(npc, name)
	local track = npc.baseTracks[name]
	if track then
		track:AdjustSpeed(rate)
	end
	local up = Vector3.new(0, NpcBody.rootHeight(npc), 0)
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local d = (b - a).Magnitude
		if d > 0 and npc.model.Parent then
			local dir = face or (b - a).Unit
			npc.root.CFrame = CFrame.lookAt(a, a + dir) + up
			local tween = TweenService:Create(npc.root, TweenInfo.new(d / C.WalkSpeed, Enum.EasingStyle.Linear),
				{ CFrame = CFrame.lookAt(b, b + dir) + up })
			npc.tween = tween
			tween:Play()
			tween.Completed:Wait()
			if npc.walkId ~= id then
				return
			end
		end
	end
	if npc.model.Parent then
		npc.root.CFrame = atSpot(pts[#pts]) + up
	end
	NpcBody.setBase(npc, "Idle")
	npc.moving = false
	showSlot(npc)
end

-- stop a DJ's scripted walk where it is (the walk returns; the next one takes over)
local function cancelWalk(npc)
	npc.walkId = (npc.walkId or 0) + 1
	if npc.tween then
		npc.tween:Cancel()
		npc.tween = nil
	end
end

-- run each walk at once and wait for them all
local function djWalks(walks)
	local left = #walks
	for _, w in walks do
		task.spawn(function()
			djWalk(w[1], w[2], w[3])
			left -= 1
		end)
	end
	while left > 0 do
		task.wait(C.Tick)
	end
end

-- the B2B (Kit.ClubLife.B2B; the schedule is B2B's): djs[1] is Hina, then the B2B DJs in rotation order, each with its
-- slot, "deck" or the index of its waiting spot (B.Wait)
local DECK = CL.DjDeck
local djs = {}
local primary = 1
-- the player on air (DjOnAir: PLAYERS[1] the south's, A; PLAYERS[2] the north's, B), alternating per track change
local PLAYERS = string.split(CL.DjPlayers, ",")
local onAir = PLAYERS[1]
-- the waiting spot's side beside the player that is free (not on air): side i stands by PLAYERS[i]
local function freeSide()
	return if onAir == PLAYERS[1] then 2 else 1
end

-- the upcoming DJ (B2B.upcoming: the next in the rotation, none when solo) carries DjNext for the clients' prep
local function markNext()
	local up = B2B.upcoming(eventOn, primary, #djs)
	for i, d in djs do
		local want = i == up or nil
		if d.model:GetAttribute(CL.DjNext) ~= want then
			d.model:SetAttribute(CL.DjNext, want)
		end
	end
end

-- hand the deck to djs[to], a short sidestep (B2B.handoverSlots): the outgoing DJ steps back to the back line, then
-- the incoming one sidesteps from its waiting spot to the deck while the outgoing one sidesteps along the back line
-- and in to the waiting spot just freed, all facing the crowd. The next upcoming DJ takes the waiting spot beside the
-- free player: when it stands on the other, it trades with the outgoing DJ, sidestepping along the back line while the
-- outgoing one steps back further, to the lane, and goes along that to the spot it left
local function handover(to)
	local inc, out = djs[to], djs[primary]
	if not inc or inc == out then
		return
	end
	local gen = eventGen
	local slots = {}
	for i, d in djs do
		slots[i] = d.slot
	end
	local up = B2B.nextPrimary(to, #djs)
	local after = B2B.handoverSlots(slots, to, primary, up, freeSide(), DECK)
	local trader = if up ~= to and up ~= primary and after[up] ~= slots[up] then djs[up] else nil
	local deck, wait = B.Deck, B.Wait[slots[to]]
	local line = if trader then B.Lane else B.Back
	local into = B.Wait[after[primary]]
	-- the slots first: each DJ's DjSlot shows its new one as its walk ends
	for i, d in djs do
		d.slot = after[i]
	end
	djWalk(out, { djSpot(deck), djSpot({ line, deck[2] }) }, boothFacing)
	if gen ~= eventGen then
		return -- the event changed under it (eventEnded takes over)
	end
	-- a trading outgoing DJ waits on the lane for the trader to clear the back line, then steps forward
	local outPts = { djSpot({ line, deck[2] }), djSpot({ line, into[2] }) }
	if not trader then
		table.insert(outPts, djSpot(into))
	end
	local walks = {
		{ inc, { djSpot(wait), djSpot(deck) }, boothFacing },
		{ out, outPts, boothFacing },
	}
	if trader then
		local from, to2 = B.Wait[slots[up]], B.Wait[after[up]]
		table.insert(walks, { trader, { djSpot(from), djSpot({ B.Back, from[2] }), djSpot({ B.Back, to2[2] }),
			djSpot(to2) }, boothFacing })
	end
	djWalks(walks)
	if gen ~= eventGen then
		return
	end
	if trader then
		djWalk(out, { djSpot({ line, into[2] }), djSpot(into) }, boothFacing)
		if gen ~= eventGen then
			return
		end
	end
	setRole(inc, PRIMARY)
	setRole(out, HYPE)
	primary = to
	markNext()
end

-- a DJ's feet now, as plan (x, y)
local origin, east, north = Kit.world(0, 0, 0), worldDir({ 1, 0 }), worldDir({ 0, 1 })
local function feetPlan(npc)
	local v = npc.root.Position - origin
	return { v:Dot(east), v:Dot(north) }
end

-- The event ends (B2B.primaryFor, B2B.eventOff): Hina is primary at once, whatever the rotation was; any handover under way stops where it is; the B2B DJs are Leaving. The one holding the deck steps back to the
-- back line and, with the others, sidesteps along it to its waiting spot (the one Hina leaves), facing the crowd, while
-- Hina sidesteps to the deck once the deck's holder is clear of it; then their trips take them out.
local function eventEnded()
	if #djs == 0 then
		return
	end
	local slots = {}
	for i, d in djs do
		slots[i] = d.slot
		cancelWalk(d)
	end
	local after = B2B.eventOff(slots, DECK)
	primary = B2B.primaryFor(false, primary, #djs)
	local hina, clear = djs[1], 0
	setRole(hina, PRIMARY)
	for i, d in djs do
		if i > 1 then
			setRole(d, LEAVING)
			local at, wait = feetPlan(d), B.Wait[after[i]]
			if slots[i] == DECK then
				clear = math.abs(B.Back - at[1]) / C.WalkSpeed
			end
			d.slot = after[i]
			if math.abs(at[1] - wait[1]) + math.abs(at[2] - wait[2]) > 0 then
				task.spawn(djWalk, d, { djSpot(at), djSpot({ B.Back, at[2] }), djSpot({ B.Back, wait[2] }), djSpot(wait) },
					boothFacing)
			else
				NpcBody.setBase(d, "Idle")
				d.moving = false
				showSlot(d)
			end
		end
	end
	markNext()
	hina.slot = DECK
	local at = feetPlan(hina)
	if math.abs(at[1] - B.Deck[1]) + math.abs(at[2] - B.Deck[2]) > 0 then
		hina.moving = true
		task.wait(clear)
		djWalk(hina, { djSpot(at), djSpot(B.Deck) }, boothFacing)
	else
		NpcBody.setBase(hina, "Idle")
		hina.moving = false
		showSlot(hina)
	end
end
onEventEnd = eventEnded

-- the ECLIPSE set's player (Kit.ClubLife.SoundZone's, named by its playlist's first key), found again after a
-- Building swap; and where its track is: key, seconds into it (Transport.at: GetServerTimeNow() - TrackStart, or
-- PausedAt while paused), the server time, whether paused, its length (0 until loaded), its TrackStart and NextStart
local SOUND_ZONE = C.SoundZone
local function music()
	local b = dalbit:FindFirstChild("Building")
	local sound = b and b:FindFirstChild("Sound")
	local zone = sound and sound:FindFirstChild("Sound_" .. SOUND_ZONE)
	local p = zone and zone:FindFirstChild(Kit.Sound.Playlists[SOUND_ZONE][1])
	local key, start = p and p:GetAttribute("Track"), p and p:GetAttribute("TrackStart")
	if not (key and start) then
		return nil
	end
	local paused = p:GetAttribute("PausedAt")
	local now = workspace:GetServerTimeNow()
	return key, Transport.at(start, paused, now), now, paused ~= nil, p.TimeLength, start, p:GetAttribute("NextStart")
end

-- The DJs' tempo, the rule every dancer plays by (DanceTempo, brief 18 item 33) at the track's BPM (its published
-- Tempo_<key>, else Kit.ClubLife.Tempo) and DanceTempo.hyped (the event on, or a hard track): djRate(moveName) is
-- DanceTempo.rate, the speed of a one-shot (the DjReacts, the drop's DropMove), played from its start; djStart(track,
-- moveName) plays a DJ's own loop (the DjLoops) at that rate from DanceTempo.position, on the beat; and
-- djSteer(track, moveName), every LockTick, sets it again and phase-locks it while hyped (DanceTempo.steer). ClubDance
-- plays and locks a hype DJ's dances itself. An animation DanceBeats lacks plays at 1, unlocked.
local function trackTempo()
	local key = music()
	if not key then
		return nil, nil
	end
	local bpm = config:GetAttribute(C.TempoAttribute .. key)
	return key, if type(bpm) == "number" and bpm > 0 then bpm else C.Tempo[key]
end
-- the playing track's bpm, seconds into it, first downbeat (its cue map's first cue, kept per key) and the hype
local djDownbeats = {}
local function djBeat()
	local key, seconds = music()
	local _, bpm = trackTempo()
	if key and djDownbeats[key] == nil then
		djDownbeats[key] = DanceTempo.downbeat(C.Cues[key])
	end
	return bpm, seconds, if key then djDownbeats[key] else 0, DanceTempo.hyped(eventOn, key)
end
djRate = function(moveName)
	local bpm, _, _, hyped = djBeat()
	return DanceTempo.rate(moveName, bpm, hyped)
end
djStart = function(track, moveName)
	local bpm, seconds, downbeat, hyped = djBeat()
	track:AdjustSpeed(DanceTempo.rate(moveName, bpm, hyped))
	local at = seconds and DanceTempo.position(moveName, bpm, seconds, downbeat, hyped)
	if at then
		track.TimePosition = at
	end
end
djSteer = function(track, moveName)
	local bpm, seconds, downbeat, hyped = djBeat()
	DanceTempo.steer(track, moveName, bpm, seconds, downbeat, hyped)
end

-- a track's cues (Kit.ClubLife.Cues, parsed once per key; an unknown or empty map has none)
local parsed = {}
local function cuesOf(key)
	if not parsed[key] then
		parsed[key] = (ClubCues.parse(C.Cues[key]))
	end
	return parsed[key]
end

-- a track's beat period for B2B: its published tempo (the BPM attribute <TempoAttribute><key> on
-- ReplicatedStorage.ClubLife) when there is one, else nil (B2B takes it from the cue map, or NominalBpm)
local function beatOf(key)
	local bpm = config:GetAttribute(C.TempoAttribute .. key)
	return if type(bpm) == "number" and bpm > 0 then SECONDS_A_MINUTE / bpm else nil
end

-- the drop signal (Kit.ClubLife.DropSignal): each Tick the cue clock (CueClock) takes the playing track's cues
-- whose time this tick passed, and the signal fires once for each, in time order, with
-- { track = its Kit.Sound.Assets key, kind = "drop" | "break" | "build" | "burst", time = its seconds, peak = a
-- drop's peak flag, false for the rest }. A track with an empty map fires nothing. The same clock's track changes
-- switch the player on air (DjOnAir, the other one at each new track), in every mode; and each start publishes when
-- its mix completes (DjMixEnd: TrackStart plus Gear.MixPhrases phrases, B2B.swapAt), for the clients' DjGear.
local function dropLoop()
	local clock = CueClock.new()
	local mixFor = nil -- the TrackStart DjMixEnd was published for
	config:SetAttribute(CL.DjOnAir, onAir)
	while script.Parent do
		local key, pos, now, paused, length, start = music()
		if key then
			local cues, change = CueClock.step(clock, key, pos, now, paused, cuesOf(key), CL.SeekJump)
			if change == "new" then
				onAir = if onAir == PLAYERS[1] then PLAYERS[2] else PLAYERS[1]
				config:SetAttribute(CL.DjOnAir, onAir)
			end
			for _, cue in cues do
				dropSignal:Fire({ track = key, kind = cue.kind, time = cue.t, peak = cue.peak == true })
			end
			if not paused and start ~= mixFor then
				mixFor = start
				local _, mixEnd = B2B.swapAt(length or 0, cuesOf(key), beatOf(key), B, C.Gear.MixPhrases)
				config:SetAttribute(CL.DjMixEnd, start + mixEnd)
			end
		end
		task.wait(C.Tick)
	end
end

-- a hype DJ plays its drop move on each drop, from the drop's beat plus its own lag (ClubDance.lag, as a moment's
-- dancers): still to come, it waits for it; passed, it starts that far into the move
dropSignal.Event:Connect(function(cue)
	if type(cue) ~= "table" or cue.kind ~= "drop" then
		return
	end
	local _, seconds = music()
	local function play(d, into: number?)
		if d.role == HYPE and not d.moving and d.dropTrack then
			local rate = djRate(B.DropMove)
			d.dropTrack:Play(C.Fade)
			d.dropTrack:AdjustSpeed(rate)
			if into then
				d.dropTrack.TimePosition = into * rate
			end
		end
	end
	for _, d in djs do
		if d.role == HYPE and not d.moving and d.dropTrack then
			local late = seconds and seconds - (cue.time + ClubDance.lag(C, cue.track, cue.time, d.name))
			if late and late < 0 then
				task.delay(-late, play, d, nil)
			else
				play(d, late)
			end
		end
	end
end)

-- The B2B DJs' way in and out (the user's answer): they appear in front of the lower service lift's door (a fixed
-- closed door: Life's ServiceLift pickup, HouseRules.post on its door's north face, AisleGap out), walk to the club's
-- flush door, through the vestibule and across the club on the navmesh to the front of the booth's entry end, then
-- sidestep through the gap there onto the plinth and on to their waiting spot (scripted: the booth is closed to
-- guests; B2B.route), and leave the same way, removed in front of the service lift. They appear and go only while no player sees that spot (unseen).
local NPC = Kit.Npc
local liftDoor = { Plan.SVC_DOOR_LOWER[1], Plan.CORE[4], Plan.SVC_DOOR_LOWER[2], Plan.CORE[4] }
local liftFront = HouseRules.post(liftDoor, "N", NPC.AisleGap).at

-- a route point's floor: its own feet when given (a lounge spot), else the plinth's for a scripted (booth) point and
-- the lower floor's for a walked one
local function routeFeet(p)
	return p.feet or Kit.world(p.x, p.y, if p.walk then zL else zDj)
end

-- no player's head has a clear line to a body standing at feet (the characters, the NPCs and the lift doors don't
-- block it: every lift door leaf, a landing's or a car's, moves only on the clients, so the server's stay shut while
-- a player may see through them open, as from the service car standing open at the lower floor)
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
local function unseen(feet)
	local chest = feet + Vector3.new(0, C.AgentHeight / 2, 0)
	local ignore = table.clone(cfg.FloorExclude) -- the crowd and the house's NPCs
	for _, leaf in CollectionService:GetTagged(Kit.Lifts.LeafTag) do
		table.insert(ignore, leaf)
	end
	for _, plr in Players:GetPlayers() do
		if plr.Character then
			table.insert(ignore, plr.Character)
		end
	end
	sightParams.FilterDescendantsInstances = ignore
	for _, plr in Players:GetPlayers() do
		local head = plr.Character and plr.Character:FindFirstChild("Head")
		if head and not workspace:Raycast(head.Position, chest - head.Position, sightParams) then
			return false
		end
	end
	return true
end

-- one leg of the route: walked on the navmesh (set onto its end only when truly stuck, the reason warned), or
-- scripted on the anchored root (djWalk), facing the plan direction face when given
local function goLeg(npc, from, to, walk, face)
	npc.moving = true
	setAction(npc, nil)
	if walk then
		local goal = routeFeet(to)
		local ok, why = NpcWalk.walkTo(npc, goal, C.SpotReach)
		if not ok then
			warn("ClubLife: " .. npc.name .. " stuck on the way to the booth (" .. tostring(why) .. "); set onto its goal")
			NpcWalk.setOnto(npc, goal)
		end
		npc.moving = false
	else
		hold(npc, true)
		djWalk(npc, { routeFeet(from), routeFeet(to) }, face and worldDir(face))
	end
end

local trips = {} -- look -> true while its B2B DJ is on its way, lounging or in the booth
local gapLegs = {} -- npc -> { route, from, to }: the leg each B2B DJ is on (B2B.gapBusy: one in the gap at a time)
local function gapLegsBut(npc)
	local out = {}
	for other, leg in gapLegs do
		if other ~= npc then
			table.insert(out, leg)
		end
	end
	return out
end
local early = {} -- look -> true while EarlyDjs wants it in the club before the event
local vipDancing, lounging = 0, 0 -- the VIP dancers on the inlay and the early DJs lounging there (EarlyDjs.mayLounge)

-- the lounge: the VIP floor's dance inlay tiles (standing spots no player sits on), any free one, claimed in Claims
-- as the VIP dancers' are, while the inlay holds under C.VipMax (EarlyDjs.mayLounge); its gestures are Kit.Npc.Anim's
-- LoungeMoves
local loungeArea = { spots = vipArea.spots, key = vipArea.key, first = nil }
local VESTIBULE, FRONT = 3, 4 -- B2B.route's points: the lounge is reached from the vestibule and left for the DJ's front

-- A B2B DJ's trip: appear unseen at the service lift; walk to the booth while the event is on, or to the lounge while
-- it is early (EarlyDjs) and the event not yet on, or out otherwise, turning round at the next route point when that
-- changes; in the booth it is a hype DJ (in djs), leaving it once Hina has the deck back; in the
-- lounge it stands on a claimed VIP spot (one while the inlay is under VipMax) facing the pit and now and then plays a LoungeMoves gesture; out at the lift
-- it is removed once no player sees it.
local function trip(look, side)
	local route = B2B.route(liftFront, side, Plan, B)
	local start = routeFeet(route[1])
	local function wanted()
		return if eventOn then "booth" elseif early[look] then "lounge" else "gone"
	end
	while wanted() ~= "gone" and not unseen(start) do
		task.wait(C.Tick)
	end
	local npc = wanted() ~= "gone" and spawnNpc(look) or nil
	if not npc then
		trips[look] = nil
		return
	end
	enter(npc, facing(start, routeFeet(route[2])))
	npc.area = loungeArea
	local gestures = {}
	for _, name in B.LoungeMoves do
		local t = NpcBody.loadTrack(npc.animator, Kit.Npc.Anim[name], Enum.AnimationPriority.Action, false)
		if t then
			table.insert(gestures, t)
		end
	end
	local pos, looping, loungeSpot, nextGesture = 1, false, nil, 0
	while npc.model.Parent do
		local want = wanted()
		local booth = table.find(djs, npc)
		if loungeSpot then
			if want == "lounge" then
				if os.clock() >= nextGesture then
					nextGesture = os.clock() + rng:NextNumber(B.LoungeGap[1], B.LoungeGap[2])
					if #gestures > 0 then
						gestures[rng:NextInteger(1, #gestures)]:Play(C.Fade)
					end
				end
				task.wait(C.Tick)
			else
				-- off the lounge: to the DJ's front for the booth, to the vestibule on the way out
				Claims.release(loungeArea.key(loungeSpot), npc)
				loungeSpot = nil
				lounging -= 1
				pos = if want == "booth" then FRONT else VESTIBULE
				goLeg(npc, nil, route[pos], true)
			end
		elseif want == "booth" and pos == #route then
			if not booth then
				hold(npc, true)
				npc.root.CFrame = atSpot(routeFeet(route[pos])) + Vector3.new(0, NpcBody.rootHeight(npc), 0)
				npc.slot = side
				showSlot(npc)
				setRole(npc, HYPE)
				table.insert(djs, npc)
				markNext()
				if not looping then
					looping = true
					task.spawn(djLoop, npc)
				end
			end
			task.wait(C.Tick)
		elseif booth and (npc.slot == DECK or npc.moving) then
			-- the controller gives the deck back first
			task.wait(C.Tick)
		elseif want == "gone" and pos == 1 then
			if unseen(start) then
				break
			end
			task.wait(C.Tick)
		elseif want == "lounge" and pos == VESTIBULE then
			local spot = EarlyDjs.mayLounge(vipDancing + lounging, eventOn, C.VipMax) and freeSpot(npc) or nil
			if spot then
				-- counted before the walk's yield, so two DJs at the vestibule together take turns
				loungeSpot, lounging = spot, lounging + 1
				goLeg(npc, nil, { x = 0, y = 0, walk = true, feet = loungeArea.spots[spot] }, true)
				npc.root.CFrame = facing(loungeArea.spots[spot], pitCenter) + Vector3.new(0, NpcBody.rootHeight(npc), 0)
				nextGesture = os.clock() + rng:NextNumber(B.LoungeGap[1], B.LoungeGap[2])
			else
				task.wait(C.Tick) -- the inlay at VipMax or every VIP spot taken: it waits in the vestibule
			end
		else
			if booth then
				-- out from the waiting spot it holds now (a handover may have moved it to the other side)
				if npc.slot ~= side then
					side = npc.slot
					route = B2B.route(liftFront, side, Plan, B)
					pos = #route -- it stands at the new side's waiting spot, its route's last point
				end
				table.remove(djs, booth)
				if primary > booth then
					primary -= 1
				end
				setRole(npc, LEAVING)
				npc.model:SetAttribute(CL.DjNext, nil)
				markNext()
			end
			local inward = want == "booth" or (want == "lounge" and pos < VESTIBULE)
			local to, walk, face = B2B.leg(route, pos, inward)
			if to and B2B.inGap(route, pos, to) and B2B.gapBusy(gapLegsBut(npc)) then
				task.wait(C.Tick) -- another DJ is in the gap: hold until it has cleared the east mouth
			elseif to then
				gapLegs[npc] = { route, pos, to } -- taken before any yield, so two arriving together take turns
				goLeg(npc, route[pos], route[to], walk, face)
				gapLegs[npc] = nil
				pos = to
			else
				task.wait(C.Tick)
			end
		end
	end
	local k = table.find(npcs, npc)
	if k then
		table.remove(npcs, k)
	end
	if loungeSpot then
		lounging -= 1
	end
	Claims.releaseAll(npc)
	gapLegs[npc] = nil
	npc.model:Destroy()
	trips[look] = nil
end

-- The sky's night clock for the early arrivals: NightCount (ReplicatedStorage.DalbitSky.NightCount, b2's), the rule
-- the sky server reads the cycle by: the period, dusk and dawn from Kit.Atmosphere (NightCount.cycle), the sky's place
-- from SkySync's HoldAt and CycleStart (NightCount.at; on the clock during a staff event's own hold,
-- NightCount.onClock) and NightCount.untilEvent on SkySync's NightCount attribute
-- (Kit.Atmosphere.EventNights.CountAttribute). Returns the seconds of running sky to the next event night's dusk and
-- whether an auto event runs (EventNights.LockAttribute); nil when any of it is missing (no auto event nights in this
-- place: every event is a walk-in).
local function nightClock()
	local EN = Kit.Atmosphere.EventNights
	local sky = ReplicatedStorage:FindFirstChild("DalbitSky")
	local module = sky and sky:FindFirstChild("NightCount")
	local sync = ReplicatedStorage:FindFirstChild("SkySync")
	if not (EN and EN.CountAttribute and EN.LockAttribute and EN.Cadence and module and sync) then
		return nil
	end
	local ok, NightCount = pcall(require, module)
	if not ok or type(NightCount) ~= "table" then
		return nil
	end
	for _, fn in { NightCount.cycle, NightCount.at, NightCount.onClock, NightCount.untilEvent } do
		if type(fn) ~= "function" then
			return nil
		end
	end
	local okCycle, period, dusk, dawn = pcall(NightCount.cycle, Kit.Atmosphere)
	local count, cycleStart = sync:GetAttribute(EN.CountAttribute), sync:GetAttribute("CycleStart")
	if not (okCycle and type(period) == "number" and period > 0 and type(dusk) == "number" and type(dawn) == "number"
		and type(count) == "number" and type(cycleStart) == "number") then
		return nil
	end
	-- a staff event's own hold runs the count on the clock (NightCount.onClock), any other hold freezes it
	local onClock = NightCount.onClock(sync:GetAttribute(Kit.Events.EventAttribute) == true,
		sync:GetAttribute(EN.LockAttribute) == true, sync:GetAttribute("Cue"), Kit.Atmosphere.Event.sky)
	local at = NightCount.at(if onClock then nil else sync:GetAttribute("HoldAt"), cycleStart,
		workspace:GetServerTimeNow(), period)
	local okLeft, left = pcall(NightCount.untilEvent, count, at, period, dusk, dawn, EN.Cadence)
	if not okLeft or type(left) ~= "number" then
		return nil
	end
	return left, sync:GetAttribute(EN.LockAttribute) == true
end

-- The B2B, each Tick. Each B2B DJ wanted in the club (the event on, or early: EarlyDjs on nightClock) and without a
-- trip starts one (trip). While the event is on the primary follows B2B's
-- schedule for the playing track (B2B.trackHandovers, on its cue map's drops, or NominalBpm from its start): a new
-- track is mixed in by the DJ at the decks, who hands over (to the next DJ in turn) at the first phrase mark after
-- the mix completes (Gear.MixPhrases phrases from its start, B2B.swapAt), and then every HandoverPhrases phrases,
-- counted from where the track was when its schedule was made; the next swap's server time is published as
-- DjHandoverAt, and the upcoming DJ carries DjNext (markNext). Off the event: Hina takes the deck back, nobody is
-- upcoming and no swap is coming; the B2B DJs' trips take them out.
-- The north waiting DJ stands aside for the deck DJ's laptop load (DjgLoad's side step carries the deck DJ
-- Gear.LoadShift north, into its spot): on the shared clock, from its step back before the load (DjPlan.aside, on the
-- ECLIPSE player's NextStart and the mix's DjGearTimes) it steps back to the back line, facing the crowd, hyping
-- there (DjSlot walking: no prep), and steps in again once the load ends. Only while the load's animation is uploaded.
local NORTH_SIDE = 2 -- B.Wait's north side, by the laptop
local asideWalk = (B.Back - B.Wait[NORTH_SIDE][1]) / C.WalkSpeed
local asideCfg = { stepGap = C.Gear.StepGap, phonesHold = C.Gear.PhonesHold } :: any -- the fields DjPlan.mix reads
local function standAside(nextStart)
	local from, to = DjPlan.aside(nextStart, DjPlan.other(PLAYERS, onAir), DjGearTimes, asideCfg, asideWalk)
	if not from then
		return
	end
	task.wait(math.max(0, from - workspace:GetServerTimeNow()))
	local gen, d = eventGen, nil
	for _, x in djs do
		if x.slot == NORTH_SIDE and not x.moving and x.role == HYPE then
			d = x
		end
	end
	local _, _, _, _, _, _, still = music()
	if not d or still ~= nextStart then
		return -- nobody there, or the next start moved (a skip): its own plan steps aside
	end
	local wait = B.Wait[NORTH_SIDE]
	local back = { B.Back, wait[2] }
	d.aside = true
	djWalk(d, { djSpot(wait), djSpot(back) }, boothFacing)
	task.wait(math.max(0, to - workspace:GetServerTimeNow()))
	if gen == eventGen and d.slot == NORTH_SIDE and not d.moving and d.model.Parent then
		djWalk(d, { djSpot(back), djSpot(wait) }, boothFacing)
	end
	d.aside = nil
	showSlot(d)
end

local function b2bLoop(b2bLooks)
	local clock = CueClock.new() -- the drop signal's timing: its track changes are the B2B's
	local track = nil -- { key, times, base } for the playing track
	local handoverAt = nil -- the DjHandoverAt published
	local asideFor = nil -- the NextStart a stand-aside is scheduled for
	local function publishHandover(at)
		if at ~= handoverAt then
			handoverAt = at
			config:SetAttribute(CL.DjHandoverAt, at)
		end
	end
	local earlyState = EarlyDjs.new()
	while script.Parent do
		-- early arrivals before an auto event night (EarlyDjs; a dark event night with no auto event running is
		-- cancelled); a trip for each DJ wanted in the club
		local left, locked = nightClock()
		local wants = EarlyDjs.step(earlyState, left, left == 0 and not locked, rng, B, #b2bLooks)
		for i, look in b2bLooks do
			early[look] = wants[i]
			if i < B.Djs and (eventOn or early[look]) and not trips[look] then
				trips[look] = true
				task.spawn(trip, look, (i - 1) % #B.Wait + 1)
			end
		end
		if eventOn then
			local key, pos, now, paused, length, _, nextStart = music()
			local n = #djs
			if n > 1 and type(nextStart) == "number" and nextStart ~= asideFor and (C.Anim.DjgLoad or 0) ~= 0 then
				asideFor = nextStart
				task.spawn(standAside, nextStart)
			end
			if track and track.n ~= n then
				track.times = nil -- a DJ joined: the schedule's base again, for the new count
			end
			if key and n > 1 then
				local _, change = CueClock.step(clock, key, pos, now, paused, {}, CL.SeekJump)
				if change or not track then
					track = { key = key, times = nil, base = primary, n = n }
				end
				if not track.times and length > 0 then
					track.times = B2B.trackHandovers(length, cuesOf(key), beatOf(key), B, C.Gear.MixPhrases)
					-- the primary now is the one at pos: the schedule's base is that many handovers back
					track.base = (primary - 1 - B2B.passed(track.times, pos)) % n + 1
					track.n = n
				end
				local nextAt = nil
				if track.times then
					for _, t in track.times do
						if t > pos then
							nextAt = now - pos + t
							break
						end
					end
				end
				publishHandover(nextAt)
				if track.times then
					local want = B2B.primaryAt(track.times, pos, track.base, n)
					if want ~= primary then
						handover(want)
					end
				end
			else
				publishHandover(nil)
			end
			markNext()
		else
			track = nil
			publishHandover(nil)
			clock = CueClock.new()
			-- off the event nobody but Hina is primary (eventEnded runs on the change; this catches a start without one)
			if B2B.primaryFor(false, primary, #djs) ~= primary then
				eventEnded()
			end
			markNext()
		end
		task.wait(C.Tick)
	end
end

-- ---------------------------------------------------------------- start
local dancerPool, hinaLook = {}, nil
for _, look in ClubLooks.LOOKS do
	if look.role == ClubLooks.DJ then
		hinaLook = look
	elseif look.role == ClubLooks.DANCER then
		table.insert(dancerPool, look)
	end
end
-- a look's presentation for HouseRules.roster: the build's head (women's and men's differ)
local function presentation(look)
	return look.head
end
-- C.Dancers slots: the clubbers' (Clubbers.isClubber at ClubberShare, so Clubbers.count of them) in the dancers' part
-- of ClubberLookData's looks (Clubbers.partition, C.ClubberDancerLooks of them; Life's clubber guests wear the rest),
-- the others in the dancer looks; each pool worn again past its size, women and men keeping its share. The clubbers
-- are within the fixed cast, so the club's dancer count is the same at every crowd level.
local clubberPool = Clubbers.partition(ClubberLookData.LOOKS, C.ClubberDancerLooks)
local clubberSlots = if #clubberPool > 0 then Clubbers.count(C.Dancers, C.ClubberShare) else 0
local plainLooks = HouseRules.roster(dancerPool, C.Dancers - clubberSlots, presentation, rng)
local clubberLooks = HouseRules.roster(clubberPool, clubberSlots, presentation, rng)
local dancerLooks = {}
for k = 1, C.Dancers do
	local clubber = clubberSlots > 0 and Clubbers.isClubber(k, C.ClubberShare)
	local look = table.remove(if clubber then clubberLooks else plainLooks, 1)
	if look then
		table.insert(dancerLooks, { look = look, clubber = clubber })
	end
end

-- Hina at the deck, the primary; the drop signal; the B2B on the club event's changes
if hinaLook then
	local npc = spawnNpc(hinaLook)
	if npc then
		enter(npc, atSpot(djFeet))
		hold(npc, true)
		npc.slot = DECK
		showSlot(npc)
		setRole(npc, PRIMARY)
		table.insert(djs, npc)
		task.spawn(djLoop, npc)
		task.spawn(b2bLoop, ClubLooks.B2B)
	end
end
task.spawn(dropLoop)

-- shuffle the slots so who starts dancing differs each server; StartDancing of them dance, the rest sit
for i = #dancerLooks, 2, -1 do
	local j = rng:NextInteger(1, i)
	dancerLooks[i], dancerLooks[j] = dancerLooks[j], dancerLooks[i]
end
local dancingCount = math.round(#dancerLooks * C.StartDancing)
for k, entry in dancerLooks do
	local npc = spawnNpc(entry.look)
	if npc then
		npc.area = pitArea
		-- an experienced clubber: by the booth (freeSpot), its moves weighted by it (b1's ClubDance)
		npc.clubber = entry.clubber
		-- a dancer with no free spot sits, a sitter with no free seat dances, and one with neither is skipped
		local spot = k <= dancingCount and freeSpot(npc) or nil
		local list = spot and {} or freeSeats()
		if #list == 0 and not spot then
			spot = freeSpot(npc)
		end
		local dancing, first = spot ~= nil, nil
		if #list > 0 then
			local seat = list[rng:NextInteger(1, #list)]
			Claims.claim(seat, npc)
			npc.seat = seat
			local at = NpcWalk.approaches(seat, cfg)[1]
			npc.approach = at
			enter(npc, at and facing(at, seat.Position)
				or CFrame.new(seat.Position - Vector3.new(0, seat.Size.Y / 2, 0)))
			sitDown(npc, seat)
			first = rng:NextNumber(C.StartMin, C.SitTime[2])
		elseif spot then
			npc.spot = spot
			enter(npc, danceFacing(pitArea.spots[spot]))
			first = rng:NextNumber(C.StartMin, C.DanceTime[2])
		else
			warn("ClubLife: skipping " .. tostring(npc.name) .. ": no free spot or seat")
			npc.model:Destroy()
			continue
		end
		loadDances(npc)
		task.spawn(dancerLoop, npc, dancing, first)
	end
end

-- the VIP floor's dancers, C.VipDancers of EventLooks' looks (HouseRules.roster: each look once before any twice,
-- women and men keeping the pool's share), each on a free VIP spot (VipPreferred first)
local vipLooks = if #EventLooks.LOOKS > 0
	then HouseRules.roster(EventLooks.LOOKS, C.VipDancers, presentation, rng)
	else {}
for _, look in vipLooks do
	local npc = spawnNpc(look)
	if npc then
		npc.area = vipArea
		local spot = freeSpot(npc)
		if not spot then
			warn("ClubLife: skipping " .. tostring(npc.name) .. ": no free VIP spot")
			npc.model:Destroy()
			continue
		end
		npc.spot = spot
		-- the look's place in EventLooks.LOOKS, for Life's event dancers (Kit.ClubLife.VipLookAttribute)
		npc.model:SetAttribute(C.VipLookAttribute, table.find(EventLooks.LOOKS, look))
		enter(npc, danceFacing(vipArea.spots[spot]))
		loadDances(npc)
		vipDancing += 1
		task.spawn(vipLoop, npc)
	end
end
