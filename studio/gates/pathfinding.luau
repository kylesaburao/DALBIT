-- Walkability gate (run with execute_luau, datamodel "Server", in Play mode).
-- Paths from each floor's arrival point (Plan.ARRIVAL_MAIN / ARRIVAL_LOWER) to every
-- exported target (Plan.TARGETS) at the NPCs' own walk radius and AgentHeight = AVATAR_H (docs/ops/gates.md
-- "Walkability gate in Play mode"). The radius is the runtime's rule (LifeSetup, LifeWalk): Kit.Npc.AgentRadiusUmbra
-- for a target in a narrow venue (Kit.Npc.NarrowVenues), whose room is its plate box (NARROW_ROOMS: UMBRA's is
-- Kit.umbraPlate), and Kit.Npc.AgentRadius everywhere else. A target's place is its first point's. Its width (Plan.TARGETS)
-- is reported as information only: the layout's widths are render_plan.py's checks, while the navmesh is a world-axis
-- voxel grid that a turned building's passages cross at an angle.
-- A target is reached when a path's last waypoint lies within END_TOLERANCE of a goal (horizontally): ComputeAsync can
-- report Success for a path that stops at a barrier. A target no path reaches is judged as the NPCs' walks are: it is
-- reached by the final leg when NpcPlan.finalLeg (ServerScriptService.DalbitNpcs, required read-only) finds a stand
-- point near a goal that a path at the target's radius reaches and whose straight leg in is clear (NpcCast.legQueries),
-- and those rows are their own class so they stay visible.
-- Plan's points are plate points: they stand in the world through the building frame (Kit.Building, converted by
-- BuildingFrame), so the gate follows the Building wherever it stands.
-- Returns the counts, the failures and the final legs; the full table is left in _G.walkRows. A row:
-- level|name|width|class (PASS, LEG or FAIL)|the flat distance from the goal of the path's end (or its status), or of
-- the final leg's stand point|the first point's x,y|the radius probed.
local END_TOLERANCE = 1 -- studs; a reached goal ends on the target
local PASS, LEG, FAIL = "ok", "leg", "FAIL" -- a row's class: pathed at the NPC radius, by the final leg, neither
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
-- the final leg (the NPCs' runtime rule, read-only from DalbitNpcs): NpcPlan.finalLeg over NpcCast's queries and turn,
-- on a clone of Kit.Npc at the target's radius (as LifeSetup's narrowCfg is for UMBRA's); its casts see past the NPC
-- body folders (Kit.Npc.BodyFolders) and the players' characters (CastFilter)
local Npcs = game.ServerScriptService.DalbitNpcs
local NpcPlan = require(Npcs.NpcPlan)
local NpcCast = require(Npcs.NpcCast)
local cfgs = {}
local function cfgAt(radius)
	local cfg = cfgs[radius]
	if cfg == nil then
		cfg = table.clone(Kit.Npc)
		cfg.AgentRadius = radius
		cfg.FloorExclude = {}
		cfgs[radius] = cfg
	end
	return cfg
end
-- a path from `from` at radius to floor point `to`: its waypoints when it ends within END_TOLERANCE of `to` (flat), else
-- nil; the path; and how far (flat) it ended from `to`, math.huge without one
local function pathTo(from, to, radius)
	local path = PFS:CreatePath({ AgentRadius = radius, AgentHeight = Plan.AVATAR_H, AgentCanJump = false })
	pcall(function()
		path:ComputeAsync(from, to + lift)
	end)
	if path.Status ~= Enum.PathStatus.Success then
		return nil, path, math.huge
	end
	local w = path:GetWaypoints()
	local e = w[#w].Position
	local d = Vector2.new(e.X - to.X, e.Z - to.Z).Magnitude
	return if d <= END_TOLERANCE then w else nil, path, d
end
-- the final leg to the first of goals it reaches: how far (flat) its stand point lies from that goal, or nil
local function legTo(from, goals, radius)
	local cfg = cfgAt(radius)
	local q = NpcCast.legQueries(cfg, function(to)
		local w, path = pathTo(from, to, radius)
		return w, path
	end)
	for _, goal in goals do
		local stand = NpcPlan.finalLeg(goal, cfg, NpcCast.turnAt(goal, cfg), q)
		if stand ~= nil then
			return Vector2.new(stand.X - goal.X, stand.Z - goal.Z).Magnitude
		end
	end
	return nil
end
local levels = { main = Plan.Z_MAIN, lower = Plan.Z_LOWER }
local arrivals = { main = Plan.ARRIVAL_MAIN, lower = Plan.ARRIVAL_LOWER }
local rows, fails, legs = {}, {}, {}
for i, t in Plan.TARGETS do
	local a = arrivals[t.level]
	local from = floorAt(a[1], a[2], levels[t.level]) + lift
	local best, status = math.huge, ""
	local radius = radiusAt(t.points[1][1], t.points[1][2], levels[t.level])
	local goals = {}
	for _, pt in t.points do
		local goal = floorAt(pt[1], pt[2], levels[t.level])
		table.insert(goals, goal)
		local _, path, d = pathTo(from, goal, radius)
		best = math.min(best, d)
		if best == math.huge then
			status = path.Status.Name
		end
	end
	local class, shown = PASS, best < math.huge and string.format("%.2f", best) or status
	if best > END_TOLERANCE then
		local leg = legTo(from, goals, radius)
		class = if leg ~= nil then LEG else FAIL
		shown = if leg ~= nil then string.format("%.2f", leg) else shown
	end
	local line = string.format(
		"%s|%s|%d|%s|%s|%s,%s|%g",
		t.level,
		t.name,
		t.width,
		class,
		shown,
		t.points[1][1],
		t.points[1][2],
		radius
	)
	table.insert(rows, line)
	if class == FAIL then
		table.insert(fails, line)
	elseif class == LEG then
		table.insert(legs, line)
	end
	if i % 20 == 0 then
		task.wait()
	end
end
_G.walkRows = rows
return string.format("%d targets, %d by the final leg, %d failed\n", #rows, #legs, #fails)
	.. table.concat(fails, "\n")
	.. "\nby the final leg:\n"
	.. table.concat(legs, "\n")
