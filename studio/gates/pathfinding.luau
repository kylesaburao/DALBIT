-- Walkability gate (run with execute_luau, datamodel "Server", in Play mode).
-- Paths from each floor's arrival point (Plan.ARRIVAL_MAIN / ARRIVAL_LOWER) to every
-- exported target (Plan.TARGETS) at the NPCs' own walk radius and AgentHeight = AVATAR_H (docs/ops/gates.md
-- "Walkability gate in Play mode"). The radius is the runtime's rule (LifeSetup, LifeWalk): Kit.Npc.AgentRadiusUmbra
-- for a target in a narrow venue (Kit.Npc.NarrowVenues), whose room is its plate box (NARROW_ROOMS: UMBRA's is
-- Kit.umbraPlate), and Kit.Npc.AgentRadius everywhere else. A target's place is its first point's. Its width (Plan.TARGETS)
-- is reported as information only: the layout's widths are render_plan.py's checks, while the navmesh is a world-axis
-- voxel grid that a turned building's passages cross at an angle.
-- A target passes only when the path's last waypoint lies within END_TOLERANCE of the goal
-- (horizontally): ComputeAsync can report Success for a path that stops at a barrier.
-- Plan's points are plate points: they stand in the world through the building frame (Kit.Building, converted by
-- BuildingFrame), so the gate follows the Building wherever it stands.
-- Returns the failures; the full table is left in _G.walkRows. A row: level|name|width|ok or FAIL|the last waypoint's
-- distance from the goal (or the path status)|the first point's x,y|the radius probed.
local END_TOLERANCE = 1 -- studs; a reached goal ends on the target
local PROBE_UP, PROBE_DOWN = 4, 8 -- studs; the floor under a target is found by a ray from above
-- Kit requires its sibling Plan, so copy the whole kit folder (fresh, as clearances.luau)
local kit = game.ServerStorage.DalbitBuild:Clone()
local Plan = require(kit.Plan)
local Kit = require(kit.Kit)
local BuildingFrame = require(kit.BuildingFrame)
local frame = Kit.Building
local PFS = game:GetService("PathfindingService")
local function world(x, y, z)
	return BuildingFrame.toWorld(frame, x, y, z)
end
local params = RaycastParams.new()
local chars = {}
for _, p in game.Players:GetPlayers() do
	if p.Character then
		table.insert(chars, p.Character)
	end
end
params.FilterDescendantsInstances = chars
params.FilterType = Enum.RaycastFilterType.Exclude
local function floorAt(x, y, zLevel)
	local r =
		workspace:Raycast(world(x, y, zLevel + PROBE_UP), BuildingFrame.toWorldVector(frame, 0, 0, -PROBE_DOWN), params)
	return r and r.Position or world(x, y, zLevel)
end
local lift = BuildingFrame.toWorldVector(frame, 0, 0, Plan.AVATAR_H / 2) -- path ends at body height above the floor
-- each narrow venue's room as a plate box (lo, hi: { X, Y, Z } in plan terms)
local NARROW_ROOMS = { Umbra = Kit.umbraPlate }
local narrowBoxes = {}
for venue in Kit.Npc.NarrowVenues do
	local room = NARROW_ROOMS[venue]
	assert(room ~= nil, "pathfinding: the narrow venue " .. venue .. " has no plate box in NARROW_ROOMS")
	local lo, hi = room()
	table.insert(narrowBoxes, { lo = lo, hi = hi })
end
-- the NPC walk radius for a goal at plate point (x, y, z)
local function radiusAt(x, y, z)
	for _, b in narrowBoxes do
		local inX = x >= b.lo.X and x <= b.hi.X
		if inX and y >= b.lo.Y and y <= b.hi.Y and z >= b.lo.Z and z <= b.hi.Z then
			return Kit.Npc.AgentRadiusUmbra
		end
	end
	return Kit.Npc.AgentRadius
end
local levels = { main = Plan.Z_MAIN, lower = Plan.Z_LOWER }
local arrivals = { main = Plan.ARRIVAL_MAIN, lower = Plan.ARRIVAL_LOWER }
local rows, fails = {}, {}
for i, t in Plan.TARGETS do
	local a = arrivals[t.level]
	local from = floorAt(a[1], a[2], levels[t.level]) + lift
	local best, status = math.huge, ""
	local radius = radiusAt(t.points[1][1], t.points[1][2], levels[t.level])
	for _, pt in t.points do
		local goal = floorAt(pt[1], pt[2], levels[t.level])
		local path = PFS:CreatePath({ AgentRadius = radius, AgentHeight = Plan.AVATAR_H, AgentCanJump = false })
		pcall(function()
			path:ComputeAsync(from, goal + lift)
		end)
		if path.Status == Enum.PathStatus.Success then
			local w = path:GetWaypoints()
			local e = w[#w].Position
			best = math.min(best, Vector2.new(e.X - goal.X, e.Z - goal.Z).Magnitude)
		elseif best == math.huge then
			status = path.Status.Name
		end
	end
	local ok = best <= END_TOLERANCE
	local line = string.format(
		"%s|%s|%d|%s|%s|%s,%s|%g",
		t.level,
		t.name,
		t.width,
		ok and "ok" or "FAIL",
		best < math.huge and string.format("%.2f", best) or status,
		t.points[1][1],
		t.points[1][2],
		radius
	)
	table.insert(rows, line)
	if not ok then
		table.insert(fails, line)
	end
	if i % 20 == 0 then
		task.wait()
	end
end
_G.walkRows = rows
return #rows .. " targets, " .. #fails .. " failed\n" .. table.concat(fails, "\n")
