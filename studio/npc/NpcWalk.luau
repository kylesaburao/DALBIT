-- An NPC's walking (phases 6a and 6e): paths, stepping round players and finding where to stand to take a seat,
-- shared by every NPC script on the server. It knows no place or Kit: values come from cfg, the npc record's own (or
-- passed in where there is no npc), so each caller sets its own.
--
--   NpcWalk.playerRoots()            -- every player character's HumanoidRootPart
--   NpcWalk.newPath(cfg)             -- a PathfindingService path for an NPC: no jumping or climbing
--   NpcWalk.sidestep(npc, toward)    -- a step aside from the nearest player just ahead, or nil
--   NpcWalk.walkTo(npc, goal, reach) -- walk to goal (a floor point); true on arrival within reach, else false and
--                                    -- why ("NoPath" or "Stuck")
--   NpcWalk.walkBack(npc, goal, reach, face) -- walk back to a spot as a plain walk (a dancer pushed off its spot),
--                                    -- set onto it only when stuck; true when it walked there, else false and why
--   NpcWalk.setOnto(npc, goal, face) -- the reset: set onto goal (a floor point) facing face (a rotation), or as it is
--   NpcWalk.floorUnder(p, above, cfg) -- the floor under a point (cfg.FloorExclude ignored, a Seat not a floor), or nil
--   NpcWalk.clear(p, cfg)            -- whether a body can stand at p (a floor point): no collidable part but the caller's
--                                    -- NPCs in a StandRoom-wide box from StandStep over the floor to AgentHeight
--   NpcWalk.approaches(seat, cfg)    -- the floor points (below the seat) to stand on to take seat: its front, then
--                                    -- either side, else behind it; the clear ones first (a front under a table, or a
--                                    -- side against the next chair, last)
--   NpcWalk.standPoint(seat, cfg)    -- where to stand after getting up from seat: its first approach where a body fits
--                                    -- and the way is open, else the nearest such floor point on rings round it, or nil
--   NpcWalk.stepOff(npc, seat, point) -- off seat to its standPoint (point, the approach it walked up from, when it
--                                    -- has none): walked for StandTime, else set onto it
--
-- Walking uses PathfindingService (AgentRadius and AgentHeight, no jumping). A walker with no progress (a new
-- waypoint, or ProgressMin closer to this one) for BlockedTime re-plans. It gives up only when it is truly stuck: no
-- path, or no progress for StuckTime (one clock across its re-plans). However long a walk takes, a walker making
-- progress keeps walking; nothing here moves an NPC without walking except setOnto, which callers use only after a
-- walk gave up. It steps AvoidStep aside from the nearest player within AvoidRadius ahead of it (the dot product over
-- AvoidCone). It updates every Tick seconds.
--
-- cfg: AgentRadius, AgentHeight, StuckTime, WaypointReach, ProgressMin, BlockedTime, Tick, AvoidRadius,
-- AvoidCone, AvoidStep, ApproachGap (past a seat's edge), FloorProbe (the floor raycast's depth under a point),
-- FloorExclude (the instances the floor raycast and the clearance check ignore: the caller's NPCs), StandRoom and
-- StandStep (the clearance box), StandTime, StandRings and StandDirs (the rings searched for a place to stand after a
-- seat), and NpcBody's.
-- Mirror of studio/npc/NpcWalk.luau in the project folder.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")

local NpcBody = require(script.Parent:WaitForChild("NpcBody"))

local NpcWalk = {}

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end

function NpcWalk.playerRoots()
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(out, root)
		end
	end
	return out
end

-- the floor under a point, or nil (cfg.FloorExclude ignored)
function NpcWalk.floorUnder(p, above, cfg)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = cfg.FloorExclude
	local hit = workspace:Raycast(p + Vector3.new(0, above, 0), Vector3.new(0, -(above + cfg.FloorProbe), 0), rayParams)
	if hit and not hit.Instance:IsA("Seat") then
		return hit.Position
	end
	return nil
end

function NpcWalk.clear(p, cfg): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = cfg.FloorExclude
	params.RespectCanCollide = true
	local h = cfg.AgentHeight - cfg.StandStep
	local box = CFrame.new(p + Vector3.new(0, cfg.StandStep + h / 2, 0))
	return #workspace:GetPartBoundsInBox(box, Vector3.new(cfg.StandRoom, h, cfg.StandRoom), params) == 0
end

-- whether nothing tall (a wall, glass, a column) stands between seat and p (a floor point), at the height of a standing
-- body's middle: a point behind a booth against the glass is outside the building
local function sees(seat, p, cfg)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = cfg.FloorExclude
	params.RespectCanCollide = true
	local up = Vector3.new(0, cfg.AgentHeight / 2, 0)
	local from = seat.Position + up
	return workspace:Raycast(from, p + up - from, params) == nil
end

-- where to stand to take a seat: ApproachGap past its front edge (its LookVector, the way a sitter faces), else
-- past either side, on the floor; behind it only when none of those is, and then only where the way is open (a seat
-- against the glass has nothing behind it but the outside); the clear ones first, in that order. A floor is below the
-- seat's bottom: a hit higher up is a table or counter top, not a place to stand.
function NpcWalk.approaches(seat, cfg)
	local cf, size = seat.CFrame, seat.Size
	local bottom = seat.Position.Y - size.Y / 2
	local out = {}
	local function try(q, open)
		local dir = flat(q[1])
		if dir.Magnitude > 0 then
			local p = NpcWalk.floorUnder(seat.Position + dir.Unit * (q[2] / 2 + cfg.ApproachGap), size.Y, cfg)
			if p and p.Y <= bottom and (not open or sees(seat, p, cfg)) then
				table.insert(out, p)
			end
		end
	end
	for _, q in { { cf.LookVector, size.Z }, { cf.RightVector, size.X }, { -cf.RightVector, size.X } } do
		try(q)
	end
	if #out == 0 then
		try({ -cf.LookVector, size.Z }, true)
	end
	local clear, blocked = {}, {}
	for _, p in out do
		table.insert(if NpcWalk.clear(p, cfg) then clear else blocked, p)
	end
	table.move(blocked, 1, #blocked, #clear + 1, clear)
	return clear
end

-- where to stand after getting up from seat: the first of its approaches where a body fits and the way is open (a
-- front under the table is not one: the body would stand on the table top), else the nearest such floor point on the
-- rings round the seat, StandRoom apart, StandDirs of them each (StandRings rings); nil with none
function NpcWalk.standPoint(seat, cfg)
	for _, p in NpcWalk.approaches(seat, cfg) do
		if NpcWalk.clear(p, cfg) and sees(seat, p, cfg) then
			return p
		end
	end
	local bottom = seat.Position.Y - seat.Size.Y / 2
	local reach = math.max(seat.Size.X, seat.Size.Z) / 2 + cfg.ApproachGap
	for ring = 1, cfg.StandRings do
		for k = 0, cfg.StandDirs - 1 do
			local angle = 2 * math.pi * k / cfg.StandDirs
			local around = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (reach + ring * cfg.StandRoom)
			local p = NpcWalk.floorUnder(seat.Position + around, seat.Size.Y, cfg)
			if p and p.Y <= bottom and NpcWalk.clear(p, cfg) and sees(seat, p, cfg) then
				return p
			end
		end
	end
	return nil
end

-- step off seat to its standPoint (point, the floor point it was taken from, when it has none): walked for StandTime;
-- a body that has not got there by then (on the furniture, or still above the floor there) is set onto it, so the
-- next walk starts on the floor. True when it walked there.
function NpcWalk.stepOff(npc, seat, point): boolean
	local cfg = npc.cfg
	point = NpcWalk.standPoint(seat, cfg) or point
	local level = point.Y + NpcBody.rootHeight(npc)
	if npc.humanoid.SeatPart then
		NpcBody.unseat(npc)
	end
	NpcBody.hold(npc, false)
	npc.humanoid:MoveTo(point)
	local t0 = os.clock()
	while os.clock() - t0 < cfg.StandTime do
		local at = npc.root.Position
		if (flat(at) - flat(point)).Magnitude <= cfg.WaypointReach and math.abs(at.Y - level) <= cfg.StandStep then
			NpcBody.animate(npc)
			return true
		end
		task.wait(cfg.Tick)
		NpcBody.animate(npc)
	end
	NpcWalk.setOnto(npc, point)
	return false
end

function NpcWalk.newPath(cfg)
	return PathfindingService:CreatePath({
		AgentRadius = cfg.AgentRadius,
		AgentHeight = cfg.AgentHeight,
		AgentCanJump = false,
		AgentCanClimb = false,
	})
end

-- a step aside from the nearest player within AvoidRadius ahead of the walker, or nil
function NpcWalk.sidestep(npc, toward)
	local cfg = npc.cfg
	local pos = flat(npc.root.Position)
	local dir = flat(toward) - pos
	if dir.Magnitude < 1e-3 then
		return nil
	end
	dir = dir.Unit
	local best, bestD
	for _, r in NpcWalk.playerRoots() do
		local off = flat(r.Position) - pos
		local d = off.Magnitude
		if d < cfg.AvoidRadius and d > 1e-3 and off.Unit:Dot(dir) > cfg.AvoidCone and (not bestD or d < bestD) then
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
	return npc.root.Position + side * cfg.AvoidStep + dir
end

-- Walk to goal (a floor point) along a path; true on arrival within reach. Re-plans when blocked; false and "NoPath"
-- when no path is found, false and "Stuck" after StuckTime without progress. It never moves the walker without
-- walking. A seated walker is unseated (its seat's claim is the caller's to release).
function NpcWalk.walkTo(npc, goal, reach)
	local cfg = npc.cfg
	if npc.humanoid.SeatPart then
		NpcBody.unseat(npc)
	end
	NpcBody.hold(npc, false)
	local path = NpcWalk.newPath(cfg)
	-- the stuck clock: the last progress, kept across re-plans
	local progressed = os.clock()
	while true do
		local ok = pcall(path.ComputeAsync, path, npc.root.Position, goal)
		if not ok or path.Status ~= Enum.PathStatus.Success then
			npc.humanoid:MoveTo(npc.root.Position)
			return false, "NoPath"
		end
		local points = path:GetWaypoints()
		local index, blocked = math.min(2, #points), false
		local conn = path.Blocked:Connect(function(at)
			if at >= index then
				blocked = true
			end
		end)
		-- a new path's first distance is where it starts, not progress
		local lastIndex, lastDist, lastTime = index, nil, os.clock()
		local arrived = false
		while not blocked do
			if (flat(npc.root.Position) - flat(goal)).Magnitude <= reach then
				arrived = true
				break
			end
			local wp = points[index].Position
			if (flat(npc.root.Position) - flat(wp)).Magnitude <= cfg.WaypointReach and index < #points then
				index += 1
				wp = points[index].Position
			end
			npc.humanoid:MoveTo(NpcWalk.sidestep(npc, wp) or wp)
			NpcBody.animate(npc)
			-- progress: a new waypoint, or ProgressMin closer to this one; none for BlockedTime re-plans
			local d = (flat(npc.root.Position) - flat(wp)).Magnitude
			if index ~= lastIndex or (lastDist and d < lastDist - cfg.ProgressMin) then
				lastIndex, lastDist, lastTime, progressed = index, d, os.clock(), os.clock()
			elseif not lastDist then
				lastDist = d
			elseif os.clock() - lastTime > cfg.BlockedTime then
				blocked = true
			end
			if os.clock() - progressed > cfg.StuckTime then
				conn:Disconnect()
				npc.humanoid:MoveTo(npc.root.Position)
				return false, "Stuck"
			end
			task.wait(cfg.Tick)
		end
		conn:Disconnect()
		if arrived then
			npc.humanoid:MoveTo(npc.root.Position)
			NpcBody.animate(npc)
			return true
		end
	end
end

-- the reset: set onto goal (a floor point), facing face (a rotation) or as it stands; off any seat first
function NpcWalk.setOnto(npc, goal, face)
	NpcBody.unseat(npc)
	npc.model:PivotTo(CFrame.new(goal + Vector3.new(0, NpcBody.rootHeight(npc), 0)) * (face or npc.root.CFrame.Rotation))
end

-- Walk back to goal (a dancer's spot it was pushed or drifted off) on the navmesh as a plain walk: its facing
-- AlignOrientation off, AutoRotate on, at cfg.WalkSpeed, then all three as they were (the caller stops and restarts
-- its dance). Set onto goal facing face only when the walk gave up (truly stuck); true when it walked there, else
-- false and why. An error is raised again once its posture is restored.
function NpcWalk.walkBack(npc, goal, reach, face)
	local h = npc.humanoid
	local aligned, autoRotate, speed = npc.align.Enabled, h.AutoRotate, h.WalkSpeed
	npc.align.Enabled, h.AutoRotate, h.WalkSpeed = false, true, npc.cfg.WalkSpeed
	local ok, arrived, why = pcall(NpcWalk.walkTo, npc, goal, reach)
	npc.align.Enabled, h.AutoRotate, h.WalkSpeed = aligned, autoRotate, speed
	if not ok then
		error(arrived, 0)
	end
	if not arrived then
		NpcWalk.setOnto(npc, goal, face)
	end
	return arrived, why
end

return NpcWalk
