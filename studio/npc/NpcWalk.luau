-- An NPC's walking (phases 6a and 6e): paths, stepping round players and finding where to stand to take a seat,
-- shared by every NPC script on the server. It knows no place or Kit: values come from cfg, the npc record's own (or
-- passed in where there is no npc), so each caller sets its own.
--
--   NpcWalk.playerRoots()            -- every player character's HumanoidRootPart
--   NpcWalk.newPath(cfg)             -- a PathfindingService path for an NPC: no jumping or climbing
--   NpcWalk.sidestep(npc, toward)    -- a step aside from the nearest player just ahead, or nil
--   NpcWalk.walkTo(npc, goal, reach) -- walk to goal (a floor point); true on arrival within reach
--   NpcWalk.floorUnder(p, above, cfg) -- the floor under a point (cfg.FloorExclude ignored, a Seat not a floor), or nil
--   NpcWalk.approaches(seat, cfg)    -- the floor points to stand on to take seat: its front, then either side
--
-- Walking uses PathfindingService (AgentRadius and AgentHeight, no jumping). A walker with no progress (a new
-- waypoint, or ProgressMin closer to this one) for BlockedTime re-plans; after Replans re-plans, or with no path, it
-- gives up; past WalkTimeout it is reset onto its goal. It steps AvoidStep aside from the nearest player within
-- AvoidRadius ahead of it (the dot product over AvoidCone). It updates every Tick seconds.
--
-- cfg: AgentRadius, AgentHeight, Replans, WalkTimeout, WaypointReach, ProgressMin, BlockedTime, Tick, AvoidRadius,
-- AvoidCone, AvoidStep, ApproachGap (past a seat's edge), FloorProbe (the floor raycast's depth under a point),
-- FloorExclude (the instances the floor raycast ignores: the caller's NPCs), and NpcBody's.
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

-- where to stand to take a seat: ApproachGap past its front edge (its LookVector, the way a sitter faces), else
-- past either side, on the floor
function NpcWalk.approaches(seat, cfg)
	local cf, size = seat.CFrame, seat.Size
	local out = {}
	for _, q in { { cf.LookVector, size.Z }, { cf.RightVector, size.X }, { -cf.RightVector, size.X } } do
		local dir = flat(q[1])
		if dir.Magnitude > 0 then
			local p = NpcWalk.floorUnder(seat.Position + dir.Unit * (q[2] / 2 + cfg.ApproachGap), size.Y, cfg)
			if p then
				table.insert(out, p)
			end
		end
	end
	return out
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

-- Walk to goal (a floor point) along a path; true on arrival within reach. Re-plans when blocked; false after
-- Replans re-plans or when no path is found; resets onto the goal past WalkTimeout. A seated walker is unseated (its
-- seat's claim is the caller's to release).
function NpcWalk.walkTo(npc, goal, reach)
	local cfg = npc.cfg
	if npc.humanoid.SeatPart then
		NpcBody.unseat(npc)
	end
	NpcBody.hold(npc, false)
	local started = os.clock()
	local path = NpcWalk.newPath(cfg)
	for _ = 0, cfg.Replans do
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
			if os.clock() - started > cfg.WalkTimeout then
				conn:Disconnect()
				NpcBody.unseat(npc)
				npc.model:PivotTo(CFrame.new(goal + Vector3.new(0, NpcBody.rootHeight(npc), 0)) * npc.root.CFrame.Rotation)
				return true
			end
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
			-- progress: a new waypoint, or ProgressMin closer to this one, within BlockedTime
			local d = (flat(npc.root.Position) - flat(wp)).Magnitude
			if index ~= lastIndex or d < lastDist - cfg.ProgressMin then
				lastIndex, lastDist, lastTime = index, d, os.clock()
			elseif os.clock() - lastTime > cfg.BlockedTime then
				blocked = true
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
	npc.humanoid:MoveTo(npc.root.Position)
	return false
end

return NpcWalk
