-- ECLIPSE's crowd (phase 6e, README section on ECLIPSE): publishes the club's client values and runs the club's
-- NPCs, the 12 dancers and Hina, the DJ, in Workspace.DalbitCrowd (outside the Building, so its snapshot is
-- unchanged). Values come from Kit.ClubLife; geometry from Plan, never typed.
--
-- Client values: ReplicatedStorage.ClubLife (a Configuration) carries one attribute per Kit.ClubLife.Client entry
-- (same name and value), the club's geometry in world space (ClubMin and ClubMax: ClubMuffle's club box from the pit
-- floor to the ceiling; VestibuleMin and VestibuleMax: the vestibule with its walls, which the club box contains;
-- PitCenter: the pit floor's centre; PitRadii: the pit's world x and z half-extents, the semi-axes of its inscribed
-- oval) and one attribute Anim_<Name> per Kit.ClubLife.Anim id. They are all set before any NPC spawns.
--
-- Dancers: each cycles dance -> sit -> dance for ever. It dances at a free spot in the pit (spots on a SpotSpacing
-- grid inside the pit floor's oval, SpotInset in from its edges) for DanceTime seconds, then walks to a free Seat in
-- the ECLIPSE zone (Workspace.Dalbit.Building.Lower.Eclipse, the VIP ledge included; a seat with an Occupant or one
-- another NPC is heading for is skipped), sits for SitTime seconds, and walks back to a free spot. At start about
-- StartDancing of them dance and the rest sit, each part-way through its time, so they come and go one at a time.
-- Walking uses PathfindingService (AgentRadius from Kit, no jumping; the pit is reached by its steps). A walker with
-- no progress for BlockedTime re-plans, after Replans re-plans it tries another seat or spot, and past WalkTimeout it
-- is reset onto its goal, the only time an NPC moves without walking after it spawns. A walker steps aside from a
-- player just ahead of it.
--
-- While it dances a dancer drifts: every DriftGap seconds it walks at DriftSpeed to a free spot DriftReach from its
-- own (giving up its old spot), its dance playing over the walk. Pushed more than SpotReach off its spot, it eases
-- back after SettleTime. It faces the DJ the whole time (an AlignOrientation, AutoRotate off), so it shuffles across
-- the floor rather than turning round, and a new spot's facing is a smooth turn, not a jump.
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
-- updates at Tick, not per frame. Destroying this script removes the crowd and the client values.
-- Mirror of studio/club/ClubLife.server.luau in the project folder.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))
local ClubLooks = require(script.Parent:WaitForChild("ClubLooks"))

local C = Kit.ClubLife
local rng = Random.new()

-- ---------------------------------------------------------------- geometry (as Build derives it)
local zL = Plan.Z_LOWER
local zPit = zL - Plan.PIT_DEPTH
local dn = Plan.DANCE
local pitX, pitY = (dn[1] + dn[3]) / 2, (dn[2] + dn[4]) / 2
-- the pit floor inside its DANCE_STEP-wide step
local st = Plan.DANCE_STEP
local floorRect = { dn[1] + st, dn[2] + st, dn[3] - st, dn[4] - st }

local function box(x0, y0, z0, x1, y1, z1)
	local a, b = Kit.world(x0, y0, z0), Kit.world(x1, y1, z1)
	return a:Min(b), a:Max(b)
end

-- the club with its vestibule, as ClubMuffle's box (east of INT_X's wall, north of the partition), from the pit
-- floor to the lower ceiling
local clubMin, clubMax = box(Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y + Plan.PARTITION_T, zPit, Plan.PLATE,
	Plan.PLATE, Plan.Z_LOWER_CEIL)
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
cleanOld(workspace, "DalbitCrowd")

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
crowd.Name = "DalbitCrowd"
crowd.Parent = workspace

script.Destroying:Connect(function()
	crowd:Destroy()
	config:Destroy()
end)

-- ---------------------------------------------------------------- pit spots and seats
-- spots on a SpotSpacing grid from the pit's centre, inside the floor's oval SpotInset in from its edges
local spots = {}
do
	local a = (floorRect[3] - floorRect[1]) / 2 - C.SpotInset
	local b = (floorRect[4] - floorRect[2]) / 2 - C.SpotInset
	local s = C.SpotSpacing
	for i = -math.floor(a / s), math.floor(a / s) do
		for j = -math.floor(b / s), math.floor(b / s) do
			local dx, dy = i * s, j * s
			if (dx / a) ^ 2 + (dy / b) ^ 2 <= 1 then
				table.insert(spots, Kit.world(pitX + dx, pitY + dy, zPit))
			end
		end
	end
end

local zone = workspace:WaitForChild("Dalbit"):WaitForChild("Building"):WaitForChild("Lower"):WaitForChild("Eclipse")
local seats = {}
for _, d in zone:GetDescendants() do
	if d:IsA("Seat") then
		table.insert(seats, d)
	end
end

local reserved = {} -- spot index or Seat -> the NPC heading for or using it

local function playerRoots()
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(out, root)
		end
	end
	return out
end

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end

-- reserve a random free spot (no player within half a SpotSpacing) for npc; near (a point) limits it to the spots
-- DriftReach from near
local function freeSpot(npc, near)
	local roots, free = playerRoots(), {}
	for i, p in spots do
		local d = near and (flat(p) - flat(near)).Magnitude
		if not reserved[i] and (not near or (d >= C.DriftReach[1] and d <= C.DriftReach[2])) then
			local clear = true
			for _, r in roots do
				if (flat(r.Position) - flat(p)).Magnitude < C.SpotSpacing / 2 then
					clear = false
					break
				end
			end
			if clear then
				table.insert(free, i)
			end
		end
	end
	if #free == 0 then
		return nil
	end
	local i = free[rng:NextInteger(1, #free)]
	reserved[i] = npc
	return i
end

local function freeSeats()
	local out = {}
	for _, s in seats do
		if not reserved[s] and not s.Occupant and not s.Disabled and s.Parent then
			table.insert(out, s)
		end
	end
	return out
end

-- the floor under a point, or nil (the crowd ignored)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = { crowd }
local function floorUnder(p, above)
	local hit = workspace:Raycast(p + Vector3.new(0, above, 0), Vector3.new(0, -(above + C.FloorProbe), 0), rayParams)
	if hit and not hit.Instance:IsA("Seat") then
		return hit.Position
	end
	return nil
end

-- where to stand to take a seat: ApproachGap past its front edge (its LookVector, the way a sitter faces), else
-- past either side, on the floor
local function approaches(seat)
	local cf, size = seat.CFrame, seat.Size
	local out = {}
	for _, q in { { cf.LookVector, size.Z }, { cf.RightVector, size.X }, { -cf.RightVector, size.X } } do
		local dir = flat(q[1])
		if dir.Magnitude > 0 then
			local p = floorUnder(seat.Position + dir.Unit * (q[2] / 2 + C.ApproachGap), size.Y)
			if p then
				table.insert(out, p)
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- animation
local function loadTrack(animator, id, priority, looped)
	if not id or id == 0 then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. id
	local ok, track = pcall(animator.LoadAnimation, animator, anim)
	if not ok then
		warn("ClubLife: cannot load animation " .. id .. ": " .. tostring(track))
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	return track
end

local function loadSet(animator, names, priority, looped)
	local out = {}
	for _, name in names do
		local t = loadTrack(animator, C.Anim[name], priority, looped)
		if t then
			out[name] = t
		end
	end
	return out
end

-- The state animator: the base track (Walk, Idle or Sit) by what the humanoid is doing, none while an action
-- (a dance or a DJ loop) plays.
local function setBase(npc, name)
	if npc.base == name then
		return
	end
	if npc.base and npc.baseTracks[npc.base] then
		npc.baseTracks[npc.base]:Stop(C.Fade)
	end
	npc.base = name
	local t = name and npc.baseTracks[name]
	if t then
		t:Play(C.Fade)
		if name == "Walk" then
			t:AdjustSpeed(npc.humanoid.WalkSpeed / C.WalkAnimRef)
		end
	end
end

local function animate(npc)
	if npc.acting then
		setBase(npc, nil)
	elseif npc.humanoid.Sit then
		setBase(npc, "Sit")
	elseif flat(npc.root.AssemblyLinearVelocity).Magnitude > C.MovingSpeed then
		setBase(npc, "Walk")
	else
		setBase(npc, "Idle")
	end
end

local function setAction(npc, track)
	if npc.action == track then
		return
	end
	if npc.action then
		npc.action:Stop(C.Fade)
	end
	npc.action = track
	npc.acting = track ~= nil
	if track then
		track:Play(C.Fade)
	end
	animate(npc)
end

-- ---------------------------------------------------------------- bodies
local function rootHeight(npc)
	return npc.humanoid.HipHeight + npc.root.Size.Y / 2
end

local function own(npc)
	if not npc.root.Anchored then
		pcall(npc.root.SetNetworkOwner, npc.root, nil)
	end
end

local function hold(npc, anchored)
	npc.root.Anchored = anchored
	own(npc)
end

local function facing(feet, toward)
	local t = Vector3.new(toward.X, feet.Y, toward.Z)
	return CFrame.lookAt(feet, t)
end

-- a dancer faces the DJ, give or take FaceJitter
local function danceFacing(feet)
	return facing(feet, djFeet) * CFrame.Angles(0, math.rad(rng:NextNumber(-C.FaceJitter, C.FaceJitter)), 0)
end

-- off any seat it is in, with seating disabled again (a Seat seats any Humanoid that touches it, so an NPC can sit
-- only while sitDown enables it)
local function unseat(npc)
	local seat = npc.humanoid.SeatPart
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	npc.humanoid.Sit = false
	npc.humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
end

-- seat it in seat deliberately, the only time seating is enabled
local function sitDown(npc, seat)
	npc.humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	seat:Sit(npc.humanoid)
end

-- unseat and give up its seat
local function standUp(npc)
	unseat(npc)
	if npc.seat then
		reserved[npc.seat] = nil
		npc.seat = nil
	end
end

local function spawnNpc(look)
	local ok, model = pcall(ClubLooks.build, look)
	if not ok then
		warn("ClubLife: skipping " .. tostring(look.name) .. ": " .. tostring(model))
		return nil
	end
	model:ScaleTo(C.NpcScale)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.WalkSpeed = C.WalkSpeed
	humanoid.BreakJointsOnDeath = false
	for _, s in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing,
		Enum.HumanoidStateType.Swimming, Enum.HumanoidStateType.Dead, Enum.HumanoidStateType.Seated } do
		humanoid:SetStateEnabled(s, false)
	end
	-- NpcHeft times each part's material density, its other properties the material's own
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local m = PhysicalProperties.new(p.Material)
			p.CustomPhysicalProperties = PhysicalProperties.new(m.Density * C.NpcHeft, m.Friction, m.Elasticity,
				m.FrictionWeight, m.ElasticityWeight)
		end
	end
	-- the dancer's facing (on only while it dances): root upright, turned to align.CFrame at FaceResponsiveness
	local attachment = Instance.new("Attachment")
	attachment.Name = "Facing"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = math.huge
	align.Responsiveness = C.FaceResponsiveness
	align.Enabled = false
	align.Parent = root
	return { name = look.name, model = model, humanoid = humanoid, root = root, animator = animator, baseTracks = {},
		align = align }
end

-- parent at cf (feet), then load the base tracks (an Animator loads only in the DataModel); the engine settles the
-- rig a frame after it is parented, so nothing is anchored before then
local function enter(npc, cf)
	npc.model:PivotTo(cf + Vector3.new(0, rootHeight(npc), 0))
	npc.model.Parent = crowd
	task.wait()
	own(npc)
	for _, name in { "Walk", "Idle", "Sit" } do
		npc.baseTracks[name] = loadTrack(npc.animator, C.Default[name],
			name == "Walk" and Enum.AnimationPriority.Movement or Enum.AnimationPriority.Idle, true)
	end
end

-- ---------------------------------------------------------------- walking
local function newPath()
	return PathfindingService:CreatePath({
		AgentRadius = C.AgentRadius,
		AgentHeight = Plan.AVATAR_H,
		AgentCanJump = false,
		AgentCanClimb = false,
	})
end

-- a step aside from the nearest player within AvoidRadius ahead of the walker, or nil
local function sidestep(npc, toward)
	local pos = flat(npc.root.Position)
	local dir = flat(toward) - pos
	if dir.Magnitude < 1e-3 then
		return nil
	end
	dir = dir.Unit
	local best, bestD
	for _, r in playerRoots() do
		local off = flat(r.Position) - pos
		local d = off.Magnitude
		if d < C.AvoidRadius and d > 1e-3 and off.Unit:Dot(dir) > C.AvoidCone and (not bestD or d < bestD) then
			best, bestD = off, d
		end
	end
	if not best then
		return nil
	end
	local side = Vector3.new(-dir.Z, 0, dir.X)
	if side:Dot(best) > 0 then
		side = -side
	end
	return npc.root.Position + side * C.AvoidStep + dir
end

-- Walk to goal (a floor point) along a path; true on arrival within reach. Re-plans when blocked; false after
-- Replans re-plans or when no path is found; resets onto the goal past WalkTimeout.
local function walkTo(npc, goal, reach)
	if npc.humanoid.SeatPart then
		unseat(npc)
	end
	hold(npc, false)
	local started = os.clock()
	local path = newPath()
	for _ = 0, C.Replans do
		local ok = pcall(path.ComputeAsync, path, npc.root.Position, goal)
		if not ok or path.Status ~= Enum.PathStatus.Success then
			return false
		end
		local points = path:GetWaypoints()
		local index, blocked = math.min(2, #points), false
		local conn = path.Blocked:Connect(function(at)
			if at >= index then
				blocked = true
			end
		end)
		local lastIndex, lastDist, lastTime = index, math.huge, os.clock()
		local arrived = false
		while not blocked do
			if os.clock() - started > C.WalkTimeout then
				conn:Disconnect()
				unseat(npc)
				npc.model:PivotTo(CFrame.new(goal + Vector3.new(0, rootHeight(npc), 0)) * npc.root.CFrame.Rotation)
				return true
			end
			if (flat(npc.root.Position) - flat(goal)).Magnitude <= reach then
				arrived = true
				break
			end
			local wp = points[index].Position
			if (flat(npc.root.Position) - flat(wp)).Magnitude <= C.WaypointReach and index < #points then
				index += 1
				wp = points[index].Position
			end
			npc.humanoid:MoveTo(sidestep(npc, wp) or wp)
			animate(npc)
			-- progress: a new waypoint, or ProgressMin closer to this one, within BlockedTime
			local d = (flat(npc.root.Position) - flat(wp)).Magnitude
			if index ~= lastIndex or d < lastDist - C.ProgressMin then
				lastIndex, lastDist, lastTime = index, d, os.clock()
			elseif os.clock() - lastTime > C.BlockedTime then
				blocked = true
			end
			task.wait(C.Tick)
		end
		conn:Disconnect()
		if arrived then
			npc.humanoid:MoveTo(npc.root.Position)
			animate(npc)
			return true
		end
	end
	npc.humanoid:MoveTo(npc.root.Position)
	return false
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

-- Dance on npc.spot for duration, facing the DJ: the move changes every MoveChange seconds; every DriftGap seconds it
-- drifts to a free spot DriftReach away; pushed SpotReach off its spot, it eases back after SettleTime. A drift or
-- ease-back ends on arrival within SpotReach or past DriftTimeout.
local function dance(npc, duration)
	local h = npc.humanoid
	hold(npc, false)
	h.AutoRotate = false
	h.WalkSpeed = C.DriftSpeed
	npc.align.CFrame = danceFacing(spots[npc.spot]).Rotation
	npc.align.Enabled = true
	danceTrack(npc)
	local now = os.clock()
	local stop, nextMove, nextDrift = now + duration, now + rng:NextNumber(C.MoveChange[1], C.MoveChange[2]), driftGap()
	local movingSince, offSince = nil, nil
	while os.clock() < stop and npc.model.Parent do
		task.wait(C.Tick)
		now = os.clock()
		if now >= nextMove then
			danceTrack(npc)
			nextMove = now + rng:NextNumber(C.MoveChange[1], C.MoveChange[2])
		end
		local goal = spots[npc.spot]
		local off = (flat(npc.root.Position) - flat(goal)).Magnitude
		if movingSince then
			if off <= C.SpotReach or now - movingSince > C.DriftTimeout then
				movingSince = nil
				h:MoveTo(npc.root.Position)
				nextDrift = driftGap()
			else
				h:MoveTo(goal)
			end
		elseif now >= nextDrift then
			local i = freeSpot(npc, goal)
			if i then
				reserved[npc.spot] = nil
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
		reserved[npc.spot] = nil
		npc.spot = nil
	end
end

-- walk to a free pit spot (TargetTries spots), else reset onto one; true when standing on a spot
local function goDance(npc)
	if npc.humanoid.SeatPart then
		standUp(npc)
	end
	for _ = 1, C.TargetTries do
		local i = freeSpot(npc)
		if not i then
			break
		end
		npc.spot = i
		if walkTo(npc, spots[i], C.SpotReach) then
			return true
		end
		release(npc)
	end
	local i = freeSpot(npc)
	if not i then
		return false
	end
	npc.spot = i
	unseat(npc)
	npc.model:PivotTo(danceFacing(spots[i]) + Vector3.new(0, rootHeight(npc), 0))
	return true
end

-- walk to a free seat (TargetTries seats, nearest first) and sit; true when seated
local function goSit(npc)
	local candidates = freeSeats()
	local pos = npc.root.Position
	table.sort(candidates, function(a, b)
		return (a.Position - pos).Magnitude < (b.Position - pos).Magnitude
	end)
	-- a random one of the nearest SeatChoice, so dancers spread over the club
	local tries = 0
	while #candidates > 0 and tries < C.TargetTries do
		tries += 1
		local seat = table.remove(candidates, rng:NextInteger(1, math.min(C.SeatChoice, #candidates)))
		if not reserved[seat] and not seat.Occupant then
			reserved[seat] = npc
			npc.seat = seat
			for _, p in approaches(seat) do
				if walkTo(npc, p, C.SitReach) then
					npc.approach = p
					break
				end
			end
			if (flat(npc.root.Position) - flat(seat.Position)).Magnitude <= C.SitReach + seat.Size.Magnitude / 2
				and not seat.Occupant
			then
				sitDown(npc, seat)
				task.wait(C.Tick)
				if npc.humanoid.SeatPart == seat then
					animate(npc)
					return true
				end
				unseat(npc)
			end
			reserved[seat] = nil
			npc.seat = nil
		end
	end
	return false
end

local function sit(npc, duration)
	local stop = os.clock() + duration
	while os.clock() < stop and npc.humanoid.SeatPart do
		task.wait(C.Tick)
		animate(npc)
	end
	standUp(npc)
	-- step back off the seat to where it walked up from, so the next path starts on the floor
	if npc.approach then
		hold(npc, false)
		npc.humanoid:MoveTo(npc.approach)
		local t0 = os.clock()
		while os.clock() - t0 < C.StandTime
			and (flat(npc.root.Position) - flat(npc.approach)).Magnitude > C.WaypointReach
		do
			task.wait(C.Tick)
			animate(npc)
		end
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
		if goSit(npc) then
			sit(npc, rng:NextNumber(C.SitTime[1], C.SitTime[2]))
		end
		dancing = goDance(npc)
	end
end

-- ---------------------------------------------------------------- Hina
local function hinaLoop(npc)
	local loops = loadSet(npc.animator, C.DjLoops, Enum.AnimationPriority.Action, true)
	local reacts = loadSet(npc.animator, C.DjReacts, Enum.AnimationPriority.Action2, false)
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
local dancerLooks, hinaLook = {}, nil
for _, look in ClubLooks.LOOKS do
	if look.role == ClubLooks.DJ then
		hinaLook = look
	elseif look.role == ClubLooks.DANCER and #dancerLooks < C.Dancers then
		table.insert(dancerLooks, look)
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

-- shuffle the looks so who starts dancing differs each server; StartDancing of them dance, the rest sit
for i = #dancerLooks, 2, -1 do
	local j = rng:NextInteger(1, i)
	dancerLooks[i], dancerLooks[j] = dancerLooks[j], dancerLooks[i]
end
local dancingCount = math.round(#dancerLooks * C.StartDancing)
for k, look in dancerLooks do
	local npc = spawnNpc(look)
	if npc then
		-- a dancer with no free spot sits, a sitter with no free seat dances, and one with neither is skipped
		local spot = k <= dancingCount and freeSpot(npc) or nil
		local list = spot and {} or freeSeats()
		if #list == 0 and not spot then
			spot = freeSpot(npc)
		end
		local dancing, first = spot ~= nil, nil
		if #list > 0 then
			local seat = list[rng:NextInteger(1, #list)]
			reserved[seat] = npc
			npc.seat = seat
			local at = approaches(seat)[1]
			npc.approach = at
			enter(npc, at and facing(at, seat.Position)
				or CFrame.new(seat.Position - Vector3.new(0, seat.Size.Y / 2, 0)))
			sitDown(npc, seat)
			first = rng:NextNumber(C.StartMin, C.SitTime[2])
		elseif spot then
			npc.spot = spot
			enter(npc, danceFacing(spots[spot]))
			first = rng:NextNumber(C.StartMin, C.DanceTime[2])
		else
			warn("ClubLife: skipping " .. tostring(npc.name) .. ": no free spot or seat")
			npc.model:Destroy()
			continue
		end
		-- favourites: FavouriteCount of the Favourites; the rest of the dances are the others; only loaded ones kept
		npc.dances = loadSet(npc.animator, DANCES, Enum.AnimationPriority.Action, true)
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
		task.spawn(dancerLoop, npc, dancing, first)
	end
end
