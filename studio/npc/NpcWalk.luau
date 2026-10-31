-- An NPC's walking (phases 6a and 6e): paths, stepping round players and finding where to stand to take a seat,
-- shared by every NPC script on the server. It knows no place or Kit: values come from cfg, the npc record's own (or
-- passed in where there is no npc), so each caller sets its own.
--
--   NpcWalk.playerRoots()            -- every player character's HumanoidRootPart
--   NpcWalk.newPath(cfg)             -- a PathfindingService path for an NPC: no jumping or climbing
--   NpcWalk.sidestep(npc, toward)    -- a step aside from the nearest player just ahead, or nil
--   NpcWalk.walkTo(npc, goal, reach, through, points, keep, direct) -- walk to goal (a floor point); true on arrival
--                                    -- within reach, else false and why ("NoPath", "Stuck", or "Halted": keep() came
--                                    -- false); through: arrive still walking; points: a kept path's waypoints to goal,
--                                    -- followed instead of planning one; keep: asked every update, the walk stops where
--                                    -- it is once it answers false; direct: with no path, walk straight to goal instead
--                                    -- of giving up (unplanned)
--   NpcWalk.unplanned(goal, direct)  -- the waypoints a walk follows when it finds no path: goal alone (walked
--                                    -- straight) when direct, else nil (it gives up, "NoPath")
--   NpcWalk.waypoints(cfg, from, to) -- a path's waypoints from from to to, for a caller to keep, or nil when none
--   NpcWalk.stats                    -- counts since the server started (below), for the Play run
--   NpcWalk.count(name, group)       -- one more of stats[name], and of stats[name .. "_" .. group] for a group
--   NpcWalk.publish(folder, period)  -- write stats onto folder's attributes every period seconds while it is parented
--   NpcWalk.walkBack(npc, goal, reach, face) -- walk back to a spot as a plain walk (a dancer pushed off its spot),
--                                    -- set onto it only when stuck; true when it walked there, else false and why
--   NpcWalk.setOnto(npc, goal, face) -- the reset: set onto goal (a floor point) facing face (a rotation), or as it is
--   NpcWalk.floorUnder(p, above, cfg) -- the floor under a point (cfg.FloorExclude ignored, a Seat not a floor), or nil
--   NpcWalk.roomNear(npc)            -- where to step out to when npc stands in a pocket narrower than the path agent
--                                    -- (a stool's side): the nearest floor point round it with the path agent's room,
--                                    -- in sight; nil when it has that room where it stands, or none is near (below)
--   NpcWalk.clear(p, cfg, room)      -- whether a body can stand at p (a floor point): no collidable part but the
--                                    -- caller's NPCs in a box room wide (StandRoom when nil) from StandStep over the
--                                    -- floor to AgentHeight
--   NpcWalk.floorBy(seat, off, cfg)  -- the floor point off (a flat offset) from seat where a body could stand to reach
--                                    -- it: below the seat's bottom, the way to the seat open; or nil. Found once per
--                                    -- seat, offset and cfg against the fixed geometry alone (below)
--   NpcWalk.approaches(seat, cfg, extra) -- where a body stands to take seat or after getting up from it: floorBy
--                                    -- points with room for a body (clear), at the offsets extra (flat, from the
--                                    -- seat: a curved bench's opening, SeatGroups.mouth) and past its front, either
--                                    -- side and its back, else the nearest on rings round it, those with room for the
--                                    -- path agent first (below); empty when there is none. Its floorBy points are
--                                    -- kept; the room is checked on every call
--   NpcWalk.choose(sides, rings, ring, fit) -- approaches' choice, pure: fit(c) is a candidate's point and its room (2
--                                    -- the path agent's, 1 a body's, 0 none); the sides' points with room, the path
--                                    -- agent's first, else the first ring's (ring(i), i = 1 to rings) with any, its
--                                    -- first with the path agent's room or else its first with a body's
--   NpcWalk.stepOff(npc, seat, point) -- off seat to point, the approach it walked up from (its first approach when
--                                    -- nil): walked for StandTime, else set onto it
--   NpcWalk.slide(npc, from, to, path) -- seated on from: slide along the bench to to (SeatGroups.bench) over
--                                    -- SlideTime, through the seats of path (the bench's, either way; nil: straight
--                                    -- to to), seated all the way, and sit in to; true when seated there, false at
--                                    -- once if it leaves from on the way (a player jumping off; npc may be any
--                                    -- { humanoid, cfg })
--
-- Walking uses PathfindingService (AgentRadius, AgentHeight and WaypointSpacing, no jumping). The walker heads for the
-- next waypoint once it is within WaypointLookahead of the current one, so it walks through the path's waypoints
-- without stopping at any; only goal is reached within reach. A walker with no progress (a new waypoint, or ProgressMin
-- closer to this one) for BlockedTime re-plans. It gives up only when it is truly stuck: no path (a direct walk walks
-- straight instead), or no progress for StuckTime (one clock across its re-plans). However long a walk takes, a walker
-- making progress keeps walking; nothing
-- here moves an NPC without walking except setOnto, which callers use only after a walk gave up, and slide, which moves
-- a sitter along a bench. It steps AvoidStep aside from the nearest player within AvoidRadius ahead of it (the dot
-- product over AvoidCone). It updates every Tick seconds.
--
-- A seat's floorBy points come from its furniture, floor and walls, which stay put, so each is found once (SeatMemo, per
-- seat, offset and cfg) and kept while the seat's CFrame and Size are unchanged; a moved seat's are found again, and a
-- new Building's seats are new instances, found afresh. Their raycasts see the fixed geometry alone: they pass
-- cfg.FloorExclude, every player's character and any other body (a model with a Humanoid: another script's NPCs) they
-- meet, so nothing that moves is kept. Bodies are checked live, by clear, each time.
--
-- An approach point with room for the path agent (a 2 * AgentRadius box clear, so it is on the navmesh) is preferred to
-- one with room for a body alone (StandRoom): a walk from a point in a pocket narrower than the agent (a stool's side
-- against a rail) finds no path. A walker that found none from such a pocket steps out of it to roomNear's point
-- (stepOff), counted as stepOuts, and plans again from there. Waits that are meant (a curb, a lift lobby, a dancer's drift) happen outside walkTo,
-- so they are never counted slow.
--
-- stats: walkTicks (walk updates) and slowTicks (those of them, after a path's first, with the walker under MovingSpeed
-- short of its goal: stopped mid-walk, by a blocker or a stall), stuck and noPath (walks given up so), direct (plans
-- that found no path and walked straight to the goal instead, a walk's first or a re-plan); each of those five also
-- per group, as <name>_<group>, for a body whose spawner set npc.group ("street", "club", "house" or
-- "staff"); paths (ComputeAsync calls: a walk's first and each
-- re-plan, and waypoints'), pathHits (walks begun on a kept path instead), stepOuts (steps out of a pocket to
-- roomNear's point, a caller's), raycasts (floorUnder's, floorBy's and roomNear's),
-- floorHits (floorBy calls answered from what was kept), overlaps (clear's box queries) and approaches (calls).
--
-- cfg: AgentRadius, AgentHeight, WaypointSpacing, WaypointLookahead, StuckTime, WaypointReach (a step off a seat's
-- arrival), ProgressMin, BlockedTime, Tick, AvoidRadius, AvoidCone, AvoidStep, MovingSpeed, ApproachGap (past a seat's
-- edge), FloorProbe (the floor raycast's depth under a point), FloorExclude (the instances the floor raycast and the
-- clearance check ignore: the caller's NPCs), StandRoom and StandStep (the clearance box), StandTime, StandRings and
-- StandDirs (the rings searched for a place to stand by a seat), SlideTime (seconds a slide along a bench takes),
-- SlidingAttribute (the body's mark while it slides), and NpcBody's.
-- Mirror of studio/npc/NpcWalk.luau in the project folder.
-- outside Roblox (the offline tests) there are no services: only the pure parts (count, choose) run there
local PathfindingService = if game then game:GetService("PathfindingService") else nil
local Players = if game then game:GetService("Players") else nil
local RunService = if game then game:GetService("RunService") else nil

local NpcBody = require(if script then script.Parent:WaitForChild("NpcBody") else "./NpcBody")
local SeatMemo = require(if script then script.Parent:WaitForChild("SeatMemo") else "./SeatMemo")

local NpcWalk = {}

NpcWalk.stats = {
	walkTicks = 0,
	slowTicks = 0,
	stuck = 0,
	noPath = 0,
	direct = 0,
	paths = 0,
	pathHits = 0,
	raycasts = 0,
	floorHits = 0,
	overlaps = 0,
	approaches = 0,
	stepOuts = 0,
}

-- every seat's floorBy points, as found
local nearby = SeatMemo.new()

function NpcWalk.count(name: string, group: string?)
	local stats = NpcWalk.stats
	stats[name] += 1
	if group then
		local key = name .. "_" .. group
		stats[key] = (stats[key] or 0) + 1
	end
end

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

-- a floor raycast's hit as a floor point: a Seat is not a floor
local function floorAt(hit)
	if hit and not hit.Instance:IsA("Seat") then
		return hit.Position
	end
	return nil
end

-- the floor under a point, or nil (cfg.FloorExclude ignored)
function NpcWalk.floorUnder(p, above, cfg)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = cfg.FloorExclude
	NpcWalk.stats.raycasts += 1
	local down = Vector3.new(0, -(above + cfg.FloorProbe), 0)
	return floorAt(workspace:Raycast(p + Vector3.new(0, above, 0), down, rayParams))
end

-- the body (a model with a Humanoid: a player's character or an NPC) a part belongs to, or nil
local function bodyOf(part)
	local m = part:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			return m
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-- a raycast that sees the fixed geometry alone: past cfg.FloorExclude, every player's character and any other body it
-- meets (cast again without it), so what floorBy keeps does not depend on who was by the seat when it was found
local function castFixed(from, dir, cfg, respectCanCollide)
	local skip = table.clone(cfg.FloorExclude)
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = respectCanCollide
	while true do
		params.FilterDescendantsInstances = skip
		NpcWalk.stats.raycasts += 1
		local hit = workspace:Raycast(from, dir, params)
		local body = hit and bodyOf(hit.Instance)
		if not body then
			return hit
		end
		table.insert(skip, body)
	end
end

function NpcWalk.clear(p, cfg, room: number?): boolean
	room = room or cfg.StandRoom
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = cfg.FloorExclude
	params.RespectCanCollide = true
	local h = cfg.AgentHeight - cfg.StandStep
	local box = CFrame.new(p + Vector3.new(0, cfg.StandStep + h / 2, 0))
	NpcWalk.stats.overlaps += 1
	return #workspace:GetPartBoundsInBox(box, Vector3.new(room, h, room), params) == 0
end

-- whether nothing tall (a wall, glass, a column) stands between seat and p (a floor point), at the height of a standing
-- body's middle: a point behind a booth against the glass is outside the building
local function sees(seat, p, cfg)
	local up = Vector3.new(0, cfg.AgentHeight / 2, 0)
	local from = seat.Position + up
	return castFixed(from, p + up - from, cfg, true) == nil
end

-- the floor point off (a flat offset) from seat where a body could stand to reach it: the floor there, below the seat's
-- bottom (a hit higher up is a table, counter or chair top, not a place to stand), with nothing tall between it and the
-- seat (a point behind a booth against the glass is outside the building); nil otherwise. Found once per seat, offset
-- and cfg, against the fixed geometry alone (SeatMemo, castFixed)
function NpcWalk.floorBy(seat, off, cfg)
	local p, kept = SeatMemo.get(nearby, seat, cfg, off.X .. "," .. off.Y .. "," .. off.Z, function()
		local above = seat.Size.Y
		local at = seat.Position + off
		local f = floorAt(castFixed(at + Vector3.new(0, above, 0), Vector3.new(0, -(above + cfg.FloorProbe), 0), cfg, false))
		if f and f.Y <= seat.Position.Y - seat.Size.Y / 2 and sees(seat, f, cfg) then
			return f
		end
		return nil
	end)
	if kept then
		NpcWalk.stats.floorHits += 1
	end
	return p
end

function NpcWalk.choose(sides, rings: number, ring, fit)
	local roomy, tight = {}, {}
	for _, c in sides do
		local p, room = fit(c)
		if room == 2 then
			table.insert(roomy, p)
		elseif room == 1 then
			table.insert(tight, p)
		end
	end
	if #roomy + #tight > 0 then
		table.move(tight, 1, #tight, #roomy + 1, roomy)
		return roomy
	end
	for i = 1, rings do
		local first = nil
		for _, c in ring(i) do
			local p, room = fit(c)
			if room == 2 then
				return { p }
			elseif room == 1 and not first then
				first = p
			end
		end
		if first then
			return { first }
		end
	end
	return {}
end

-- where a body stands to take a seat, or to step off it: the floorBy points where a body fits (NpcWalk.clear), at the
-- offsets extra (the caller's: a curved bench's opening) and ApproachGap past its front edge (its LookVector, the way
-- a sitter faces), either side and its back, in that order (a
-- front under a table, a side against the next chair or a back against the bench's own back has no room), those with
-- room for the path agent (a 2 * AgentRadius box) first; with none of those, the nearest ring round it with one
-- (StandRings of them, the first ApproachGap past its longest half-side, each next StandRoom further out, StandDirs
-- points each: a seat inside a bench or booth is reached from its open end), its first point with room for the path
-- agent, else its first with room for a body (NpcWalk.choose). Empty when there is none.
function NpcWalk.approaches(seat, cfg, extra)
	NpcWalk.stats.approaches += 1
	local cf, size = seat.CFrame, seat.Size
	local wide = 2 * cfg.AgentRadius
	local function fit(off)
		local p = NpcWalk.floorBy(seat, off, cfg)
		if not p or not NpcWalk.clear(p, cfg) then
			return nil, 0
		end
		return p, if NpcWalk.clear(p, cfg, wide) then 2 else 1
	end
	local sides = table.clone(extra or {})
	for _, q in { { cf.LookVector, size.Z }, { cf.RightVector, size.X }, { -cf.RightVector, size.X }, { -cf.LookVector, size.Z } } do
		local dir = flat(q[1])
		if dir.Magnitude > 0 then
			table.insert(sides, dir.Unit * (q[2] / 2 + cfg.ApproachGap))
		end
	end
	local reach = math.max(size.X, size.Z) / 2 + cfg.ApproachGap
	local function ring(i)
		local out = {}
		for k = 0, cfg.StandDirs - 1 do
			local angle = 2 * math.pi * k / cfg.StandDirs
			out[k + 1] = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (reach + (i - 1) * cfg.StandRoom)
		end
		return out
	end
	return NpcWalk.choose(sides, cfg.StandRings, ring, fit)
end

-- where to step out to from a pocket narrower than the path agent, where a walk finds no path (a stool's side against
-- a rail or the next stool): nil when npc has room for the path agent (a 2 * AgentRadius box clear) where it stands, so
-- the pocket is not why; else the nearest floor point round it with that room, no higher than StandStep over its feet
-- and nothing tall between, on StandRings rings StandRoom apart from StandRoom out, StandDirs points each
-- (NpcWalk.choose: the first ring's first with that room), or nil when there is none
function NpcWalk.roomNear(npc)
	local cfg = npc.cfg
	local at = npc.root.Position
	local feet = at - Vector3.new(0, NpcBody.rootHeight(npc), 0)
	local wide = 2 * cfg.AgentRadius
	if NpcWalk.clear(feet, cfg, wide) then
		return nil
	end
	local up = Vector3.new(0, cfg.AgentHeight / 2, 0)
	local function ring(i)
		local out = {}
		for k = 0, cfg.StandDirs - 1 do
			local angle = 2 * math.pi * k / cfg.StandDirs
			out[k + 1] = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (i * cfg.StandRoom)
		end
		return out
	end
	local function fit(off)
		local p = NpcWalk.floorUnder(feet + off, cfg.AgentHeight / 2, cfg)
		if p and p.Y <= feet.Y + cfg.StandStep and NpcWalk.clear(p, cfg, wide)
			and castFixed(at, p + up - at, cfg, true) == nil
		then
			return p, 2
		end
		return nil, 0
	end
	return NpcWalk.choose({}, cfg.StandRings, ring, fit)[1]
end

-- step off seat to point, the approach it walked up from (a path got it there, so the next one starts from it), or its
-- first approach when nil: walked for StandTime; a body that has not got there by then (on the furniture, or still
-- above the floor there) is set onto it, so the next walk starts on the floor. True when it walked there.
function NpcWalk.stepOff(npc, seat, point): boolean
	local cfg = npc.cfg
	point = point or NpcWalk.approaches(seat, cfg)[1]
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

-- Slide a sitter on seat from along its bench to seat to (SeatGroups.bench) over SlideTime, through path's seats
-- (from to to, or to to from, both included; nil is straight from from to to): its seat weld's seat side eased along
-- the seats' frames in turn (each relative to from: a straight bench's a shift, a curved one's a turn too) at an even
-- pace by distance, so it stays seated the whole way and turns with a curved bench, then sat in to there. True when
-- seated in to; a sitter that leaves from on the way (its weld gone: a player jumping off) ends the slide there,
-- false, and is not sat in to. The body carries cfg.SlidingAttribute for the slide (the food's Setting claims no seat
-- for a diner on the way).
local function slideAlong(npc, from, to, path): boolean
	local weld = from:FindFirstChild("SeatWeld")
	if npc.humanoid.SeatPart ~= from or not weld then
		return false
	end
	local key = if weld.Part0 == from then "C0" else "C1"
	local base = weld[key]
	local way = path or { from, to }
	if way[1] ~= from then
		way = table.clone(way)
		for i = 1, #way // 2 do
			way[i], way[#way + 1 - i] = way[#way + 1 - i], way[i]
		end
	end
	-- each seat's frame relative to from, and the distance along the way to it
	local frames, at = {}, { 0 }
	for i, s in way do
		frames[i] = from.CFrame:ToObjectSpace(s.CFrame)
		if i > 1 then
			at[i] = at[i - 1] + (s.Position - way[i - 1].Position).Magnitude
		end
	end
	local total = at[#way]
	local t0 = os.clock()
	while true do
		if npc.humanoid.SeatPart ~= from or weld.Parent == nil then
			return false
		end
		local u = math.min((os.clock() - t0) / npc.cfg.SlideTime, 1)
		local d = total * (1 - math.cos(math.pi * u)) / 2
		local k = 1
		while k < #way - 1 and at[k + 1] < d do
			k += 1
		end
		local span = at[k + 1] - at[k]
		weld[key] = frames[k]:Lerp(frames[k + 1], if span > 0 then (d - at[k]) / span else 1) * base
		if u >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	-- off from and into to in one step, with no frame between for the body to drop
	NpcBody.unseat(npc)
	NpcBody.sitDown(npc, to)
	-- the seat hand-off settles a tick later, as every sit's does
	task.wait(npc.cfg.Tick)
	return npc.humanoid.SeatPart == to
end

function NpcWalk.slide(npc, from, to, path): boolean
	local body = npc.humanoid.Parent
	local mark = npc.cfg.SlidingAttribute
	body:SetAttribute(mark, true)
	local ok, seated = pcall(slideAlong, npc, from, to, path)
	body:SetAttribute(mark, nil)
	if not ok then
		error(seated, 0)
	end
	return seated
end

function NpcWalk.newPath(cfg)
	return PathfindingService:CreatePath({
		AgentRadius = cfg.AgentRadius,
		AgentHeight = cfg.AgentHeight,
		WaypointSpacing = cfg.WaypointSpacing,
		AgentCanJump = false,
		AgentCanClimb = false,
	})
end

-- a path's waypoints from from to to (floor points), or nil when there is none: for a caller that walks the same way
-- again and keeps them (walkTo's points)
function NpcWalk.waypoints(cfg, from, to)
	local path = NpcWalk.newPath(cfg)
	NpcWalk.stats.paths += 1
	local ok = pcall(path.ComputeAsync, path, from, to)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	return path:GetWaypoints()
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
-- walking. A seated walker is unseated (its seat's claim is the caller's to release). Arrival stops the walker, except
-- through: it walks on toward goal, so a caller walking on at once (the next piece of a longer way) never stops it.
-- points (a kept path to goal, NpcWalk.waypoints) is followed first instead of a planned path; having no live path, it
-- is re-planned only by the no-progress rule (BlockedTime), not by a path's Blocked event. keep (optional) is asked
-- before each plan and every update: once it answers false the walker stops where it stands, false and "Halted".
-- direct (the caller's: its way is clear, so a straight walk is safe): a plan that finds no path walks straight to
-- goal instead (NpcWalk.unplanned; counted as direct), re-issuing MoveTo every update, stepping round players, and
-- re-planning and giving up by the same progress rules, so a walk that finds a path again follows it and one that
-- is stuck still gives up after StuckTime.
function NpcWalk.unplanned(goal, direct)
	if direct then
		return { { Position = goal } }
	end
	return nil
end

function NpcWalk.walkTo(npc, goal, reach, through, points, keep, direct)
	local cfg = npc.cfg
	if npc.humanoid.SeatPart then
		NpcBody.unseat(npc)
	end
	NpcBody.hold(npc, false)
	local path = nil
	-- the stuck clock: the last progress, kept across re-plans
	local progressed = os.clock()
	while true do
		if keep and not keep() then
			npc.humanoid:MoveTo(npc.root.Position)
			return false, "Halted"
		end
		-- the path whose Blocked event counts: one planned here, not a kept or a straight walk
		local planned = nil
		if points then
			NpcWalk.stats.pathHits += 1
		else
			path = path or NpcWalk.newPath(cfg)
			NpcWalk.stats.paths += 1
			local ok = pcall(path.ComputeAsync, path, npc.root.Position, goal)
			if ok and path.Status == Enum.PathStatus.Success then
				points, planned = path:GetWaypoints(), path
			else
				points = NpcWalk.unplanned(goal, direct)
				if not points then
					NpcWalk.count("noPath", npc.group)
					npc.humanoid:MoveTo(npc.root.Position)
					return false, "NoPath"
				end
				NpcWalk.count("direct", npc.group)
			end
		end
		local index, blocked = math.min(2, #points), false
		local conn = planned and planned.Blocked:Connect(function(at)
			if at >= index then
				blocked = true
			end
		end)
		-- a new path's first distance is where it starts, not progress
		local lastIndex, lastDist, lastTime = index, nil, os.clock()
		local arrived, first = false, true
		while not blocked do
			if keep and not keep() then
				if conn then
					conn:Disconnect()
				end
				npc.humanoid:MoveTo(npc.root.Position)
				return false, "Halted"
			end
			if (flat(npc.root.Position) - flat(goal)).Magnitude <= reach then
				arrived = true
				break
			end
			NpcWalk.count("walkTicks", npc.group)
			if not first and flat(npc.root.AssemblyLinearVelocity).Magnitude < cfg.MovingSpeed then
				NpcWalk.count("slowTicks", npc.group)
			end
			first = false
			-- the next waypoint once within WaypointLookahead of this one (several at a tight corner); the last one only
			-- by the goal's reach above
			local at = flat(npc.root.Position)
			while index < #points and (at - flat(points[index].Position)).Magnitude <= cfg.WaypointLookahead do
				index += 1
			end
			local wp = points[index].Position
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
				if conn then
					conn:Disconnect()
				end
				NpcWalk.count("stuck", npc.group)
				npc.humanoid:MoveTo(npc.root.Position)
				return false, "Stuck"
			end
			task.wait(cfg.Tick)
		end
		if conn then
			conn:Disconnect()
		end
		-- a re-plan plans afresh from where it stands
		points = nil
		if arrived then
			if not through then
				npc.humanoid:MoveTo(npc.root.Position)
			end
			NpcBody.animate(npc)
			return true
		end
	end
end

function NpcWalk.publish(folder, period)
	task.spawn(function()
		while folder.Parent do
			for name, n in NpcWalk.stats do
				folder:SetAttribute(name, n)
			end
			task.wait(period)
		end
	end)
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
