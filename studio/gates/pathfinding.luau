-- Walkability gate (run with execute_luau, datamodel "Server", in Play mode).
-- Paths from each floor's arrival point (Plan.ARRIVAL_MAIN / ARRIVAL_LOWER) to every
-- exported target (Plan.TARGETS) at the NPCs' own walk radius and AgentHeight = AVATAR_H (docs/ops/gates.md
-- "Walkability gate in Play mode"). The radius is the runtime's rule (LifeSetup, LifeWalk): Kit.Npc.AgentRadiusUmbra
-- for a target in a narrow venue (Kit.Npc.NarrowVenues), whose room is its plate box (NARROW_ROOMS: UMBRA's is
-- Kit.umbraPlate), and Kit.Npc.AgentRadius everywhere else. A target's place is its first point's. Its width (Plan.TARGETS)
-- is reported as information only: the layout's widths are render_plan.py's checks, while the navmesh is a world-axis
-- voxel grid that a turned building's passages cross at an angle.
-- A target is judged as the NPCs' walks are (below, from DalbitNpcs): a plan at its radius, then the narrow retry, then
-- the final leg. A plan reaches only when its last waypoint lies within END_TOLERANCE of the goal (horizontally):
-- ComputeAsync can report Success for a path that stops at a barrier, and a walk follows that path, so a short plan
-- fails. Each class is counted and listed apart, so the narrow retries and the final legs stay visible.
-- Plan's points are plate points: they stand in the world through the building frame (Kit.Building, converted by
-- BuildingFrame), so the gate follows the Building wherever it stands.
-- Returns each class's count and its rows (FAIL, narrow, leg); the full table is left in _G.walkRows. A row:
-- level|name|width|class (ok, narrow, leg or FAIL)|the flat distance from the goal of the plan's end, or of the final
-- leg's stand point, or the path status at the target's radius|the first point's x,y|the radius probed.
local END_TOLERANCE = 1 -- studs; a reached goal ends on the target
-- a row's class, best first: a path at the target's radius, a path at the narrow retry's, the final leg, none
local PASS, NARROW, LEG, FAIL = "ok", "narrow", "leg", "FAIL"
local CLASSES = { PASS, NARROW, LEG, FAIL }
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
-- the NPCs' walk rule (NpcWalk.walkTo's plan, required read-only from DalbitNpcs): a plan at the target's radius, then the
-- narrow retry (NpcPlan.plan with NpcPlan.retryRadius), each keeping any path ComputeAsync calls a Success; with neither,
-- the final leg (NpcPlan.finalLeg over NpcCast.legQueries and NpcCast.turnAt). The walks' cfg is a clone of Kit.Npc at
-- the target's radius (as LifeSetup's narrowCfg is for UMBRA's), its floor casts past the NPC body folders
-- (Kit.Npc.BodyFolders) as the house's are past its own
local Npcs = game.ServerScriptService.DalbitNpcs
local NpcPlan = require(Npcs.NpcPlan)
local NpcCast = require(Npcs.NpcCast)
local bodies = {}
for _, name in Kit.Npc.BodyFolders do
	local folder = workspace:FindFirstChild(name)
	if folder ~= nil then
		table.insert(bodies, folder)
	end
end
local cfgs = {}
local function cfgAt(radius)
	local cfg = cfgs[radius]
	if cfg == nil then
		cfg = table.clone(Kit.Npc)
		cfg.AgentRadius = radius
		cfg.FloorExclude = bodies
		cfgs[radius] = cfg
	end
	return cfg
end
-- a path from `from` at radius to floor point `to`: its waypoints and the path on a Success, else nil and the path
local function pathTo(from, to, radius)
	local path = PFS:CreatePath({ AgentRadius = radius, AgentHeight = Plan.AVATAR_H, AgentCanJump = false })
	pcall(function()
		path:ComputeAsync(from, to + lift)
	end)
	if path.Status ~= Enum.PathStatus.Success then
		return nil, path
	end
	return path:GetWaypoints(), path
end
-- how far (flat) point p lies from point q
local function flat(p, q)
	return Vector2.new(p.X - q.X, p.Z - q.Z).Magnitude
end
-- the walks' plan to floor point `to`: its waypoints, the path and how (nil at the cfg's radius, else a NpcPlan.Plan
-- value), or nil and nil when neither radius finds a path. No widening: the gate has no pockets to step round
local function planTo(from, to, cfg)
	return NpcPlan.plan(cfg.AgentRadius, nil, NpcPlan.retryRadius(cfg), function(r)
		return pathTo(from, to, r)
	end, function()
		return false
	end)
end
-- one goal's class and what its row shows: the plan's end distance (PASS or NARROW within END_TOLERANCE, else FAIL: the
-- walk follows the short path), else the final leg's stand distance (LEG, when its path ends on the stand point), else
-- FAIL with the path status at the target's radius
local function judge(from, goal, cfg)
	local w, _, how = planTo(from, goal, cfg)
	if w ~= nil then
		local d = flat(w[#w].Position, goal)
		local class = if d > END_TOLERANCE then FAIL elseif how == nil then PASS else NARROW
		return class, string.format("%.2f", d)
	end
	local q = NpcCast.legQueries(cfg, function(to)
		local lw, lp = planTo(from, to, cfg)
		return lw, lp
	end)
	local stand, lw = NpcPlan.finalLeg(goal, cfg, NpcCast.turnAt(goal, cfg), q)
	if stand ~= nil and lw ~= nil and flat(lw[#lw].Position, stand) <= END_TOLERANCE then
		return LEG, string.format("%.2f", flat(stand, goal))
	end
	local _, path = pathTo(from, goal, cfg.AgentRadius)
	return FAIL, path.Status.Name
end
local levels = { main = Plan.Z_MAIN, lower = Plan.Z_LOWER }
local arrivals = { main = Plan.ARRIVAL_MAIN, lower = Plan.ARRIVAL_LOWER }
local rows = {}
local listed = { [NARROW] = {}, [LEG] = {}, [FAIL] = {} }
for i, t in Plan.TARGETS do
	local a = arrivals[t.level]
	local from = floorAt(a[1], a[2], levels[t.level]) + lift
	local radius = radiusAt(t.points[1][1], t.points[1][2], levels[t.level])
	local cfg = cfgAt(radius)
	-- the target's class: its best point's (CLASSES' order), the first point of that class shown
	local class, shown = nil, ""
	for _, pt in t.points do
		local c, s = judge(from, floorAt(pt[1], pt[2], levels[t.level]), cfg)
		if class == nil or table.find(CLASSES, c) < table.find(CLASSES, class) then
			class, shown = c, s
		end
		if class == PASS then
			break
		end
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
	if listed[class] ~= nil then
		table.insert(listed[class], line)
	end
	if i % 20 == 0 then
		task.wait()
	end
end
_G.walkRows = rows
local out = { string.format("%d targets, %d ok", #rows, #rows - #listed[NARROW] - #listed[LEG] - #listed[FAIL]) }
for _, class in { FAIL, NARROW, LEG } do
	table.insert(out, string.format("%s: %d", class, #listed[class]))
	table.insert(out, table.concat(listed[class], "\n"))
end
return table.concat(out, "\n")
