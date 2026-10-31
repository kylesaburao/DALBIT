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
-- a new one. Hina stays at the decks. The event's extra dancers are the Life script's (by lift, as the club's
-- customers come), which writes their count, EventDancers, on the same folder; this script's dancers are a fixed cast at
-- every crowd level.
--
-- Physics: the NPCs are solid, unanchored and server-owned, their parts NpcHeft times their material's density, so a
-- player walking into one pushes it a little; FallingDown and Ragdoll are off, so a push never topples one. A sitter is
-- welded to its anchored seat. Hina's root is anchored behind the club console, facing the pit.
--
-- Animation runs here, so it replicates: dances from Kit.ClubLife.Anim (each dancer favours FavouriteCount of the
-- Favourites, changing move every MoveChange seconds at a free tempo in DanceSpeed); walk, idle and sit from
-- Kit.ClubLife.Default by a small state animator (sitting -> Sit, moving -> Walk, else Idle), since the built
-- characters have no Animate script. Hina rotates the DjLoops every DjLoopTime seconds and now and then plays one of
-- the DjReacts; her drop hands-up is ClubShake's, on each client. An id of 0 (not uploaded yet) is skipped. Every NPC
-- updates at Tick, not per frame. Destroying this script removes the crowd and the client values and frees its NPCs'
-- seats and spots.
--
-- Bodies, animation and walking are the shared modules in ServerScriptService.DalbitNpcs (NpcBody, NpcWalk), given
-- Kit.ClubLife's values; the pit spots are ClubSpots'; seats and pit spots are reserved in its Claims, which every NPC
-- script shares, so the house's NPCs and the dancers never head for the same one.
-- Mirror of studio/club/ClubLife.server.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))
local ClubLooks = require(script.Parent:WaitForChild("ClubLooks"))
local EventLooks = require(script.Parent:WaitForChild("EventLooks"))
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

-- Hina's spot: the DJ's spot the booth monitors aim at, midway between the club console's back (DJ_CLUB) and the
-- DJ platform's east edge, on the console's middle, on the DJ_PLINTH
local dj = Plan.DJ_CLUB
local djFeet = Kit.world((dj[3] + Plan.DJ_PLATFORM[3]) / 2, (dj[2] + dj[4]) / 2, zL + Plan.DJ_PLINTH)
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
clubState:GetAttributeChangedSignal(EVENT.event):Connect(function()
	eventOn = clubState:GetAttribute(EVENT.event) == true
end)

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

local function pickDance(npc)
	local pool = rng:NextNumber() < C.FavouriteShare and npc.favourites or npc.others
	if #pool == 0 then
		pool = npc.favourites
	end
	if #pool == 0 then
		return nil
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function danceTrack(npc)
	local name = pickDance(npc)
	local t = name and npc.dances[name]
	if t then
		setAction(npc, t)
		t:AdjustSpeed(rng:NextNumber(C.DanceSpeed[1], C.DanceSpeed[2]))
	else
		setAction(npc, nil)
	end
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
-- drifts to a free spot DriftReach away; pushed SpotReach off its spot, it shuffles back after SettleTime. A drift or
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
end

-- ---------------------------------------------------------------- the cycle
local function release(npc)
	if npc.spot then
		Claims.release(npc.area.key(npc.spot), npc)
		npc.spot = nil
	end
end

-- walk to a free spot in its area (TargetTries spots), else (stuck on every try) reset onto one, the reason warned;
-- true when standing on a spot
local function goDance(npc)
	if npc.humanoid.SeatPart then
		standUp(npc)
	end
	local spots = npc.area.spots
	local why
	for _ = 1, C.TargetTries do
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
			local points = if bench then bench.points else NpcWalk.approaches(seat, cfg)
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
				if npc.humanoid.SeatPart == first and (not bench or NpcWalk.slide(npc, first, seat)) then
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
	if bench and SeatGroups.clear(bench, npc.humanoid) and NpcWalk.slide(npc, seat, bench.from) then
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

-- favourites: FavouriteCount of the Favourites; the rest of the dances are the others; only loaded ones kept
local function learnDances(npc)
	npc.dances = NpcBody.loadSet(npc, DANCES, Enum.AnimationPriority.Action, true)
	local favs = table.clone(C.Favourites)
	npc.favourites, npc.others = {}, {}
	while #npc.favourites < C.FavouriteCount and #favs > 0 do
		local name = table.remove(favs, rng:NextInteger(1, #favs))
		if npc.dances[name] then
			table.insert(npc.favourites, name)
		end
	end
	for _, name in DANCES do
		if npc.dances[name] and not table.find(npc.favourites, name) then
			table.insert(npc.others, name)
		end
	end
end

-- ---------------------------------------------------------------- Hina
local function hinaLoop(npc)
	local loops = NpcBody.loadSet(npc, C.DjLoops, Enum.AnimationPriority.Action, true)
	local reacts = NpcBody.loadSet(npc, C.DjReacts, Enum.AnimationPriority.Action2, false)
	local loopNames, reactNames = {}, {}
	for _, n in C.DjLoops do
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
	local current
	while npc.model.Parent do
		if #loopNames > 0 then
			local choices = {}
			for _, n in loopNames do
				if n ~= current or #loopNames == 1 then
					table.insert(choices, n)
				end
			end
			current = choices[rng:NextInteger(1, #choices)]
			setAction(npc, loops[current])
		end
		local stop = os.clock() + rng:NextNumber(C.DjLoopTime[1], C.DjLoopTime[2])
		while os.clock() < stop do
			task.wait(math.min(rng:NextNumber(C.DjReactGap[1], C.DjReactGap[2]), math.max(stop - os.clock(), 0)))
			if os.clock() < stop and #reactNames > 0 and rng:NextNumber() < C.DjReactChance then
				reacts[reactNames[rng:NextInteger(1, #reactNames)]]:Play(C.Fade)
			end
		end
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

if hinaLook then
	local npc = spawnNpc(hinaLook)
	if npc then
		enter(npc, facing(djFeet, pitCenter))
		hold(npc, true)
		task.spawn(hinaLoop, npc)
	end
end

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
		learnDances(npc)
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
		learnDances(npc)
		task.spawn(vipLoop, npc)
	end
end
