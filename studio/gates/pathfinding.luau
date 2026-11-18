--!strict
-- Walkability gate (run with execute_luau, datamodel "Server", in Play mode).
-- Paths from each floor's arrival point (Plan.ARRIVAL_MAIN / ARRIVAL_LOWER) to every
-- exported target (Plan.TARGETS) at the NPCs' own walk radius and AgentHeight = AVATAR_H (docs/ops/gates.md
-- "Walkability gate in Play mode"). The radius is the runtime's rule (LifeSetup, LifeWalk): Kit.Npc.AgentRadiusUmbra
-- for a target in a narrow venue (Kit.Npc.NarrowVenues), whose room is its plate box (NARROW_ROOMS: UMBRA's is
-- Kit.umbraPlate), and Kit.Npc.AgentRadius everywhere else. A target's place is its first point's. Its width (Plan.TARGETS)
-- is reported as information only: the layout's widths are render_plan.py's checks, while the navmesh is a world-axis
-- voxel grid that a turned building's passages cross at an angle.
-- A target is judged as the NPCs' walks are (below, from DalbitNpcs): NpcPlan.way at END_TOLERANCE, a plan at its
-- radius, then the narrow retry, then the leg in. A plan reaches when its last waypoint lies within END_TOLERANCE of the
-- goal (horizontally); ComputeAsync can report Success for a path that stops short, which reaches by the leg in from
-- its end or a stand point (leg) and else fails. Each class is counted and listed apart, so the narrow retries and the
-- legs stay visible.
-- Plan's points are plate points: they stand in the world through the building frame (Kit.Building, converted by
-- BuildingFrame), so the gate follows the Building wherever it stands.
-- Then the negative controls (CONTROLS below): doorways the gate must find shut once narrowed for the probe alone.
-- Returns each class's count and its rows (FAIL, narrow, leg; a failed control counts and is listed as a FAIL), then
-- the controls; the full table is left in _G.walkRows. A target's row: level|name|width|class (ok, narrow, leg or
-- FAIL)|the flat distance from the goal of the plan's end, or of the leg's start, or the path status at the
-- target's radius|the first point's x,y|the radius probed. A control's row: level|name|open <class>|narrowed
-- <class>|ok or FAIL|the radius probed.
local END_TOLERANCE = 1 -- studs; a reached goal ends on the target
-- a row's class, best first: a path at the target's radius, a path at the narrow retry's, the final leg, none
local PASS, NARROW, LEG, FAIL = "ok", "narrow", "leg", "FAIL"
local CLASSES = { PASS, NARROW, LEG, FAIL }
local PROBE_UP, PROBE_DOWN = 4, 8 -- studs; the floor under a target is found by a ray from above
-- Kit requires its sibling Plan, so copy the whole kit folder (fresh, as clearances.luau)
type PlanApi = typeof(require(game.ServerStorage.DalbitBuild.Plan))
type KitApi = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type FrameApi = typeof(require(game.ServerStorage.DalbitBuild.BuildingFrame))
local kit = game.ServerStorage.DalbitBuild:Clone()
local Plan = require(kit.Plan) :: PlanApi
local Kit = require(kit.Kit) :: KitApi
local BuildingFrame = require(kit.BuildingFrame) :: FrameApi
local frame = Kit.Building
local PFS = game:GetService("PathfindingService")
local function world(x: number, y: number, z: number)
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
local function floorAt(x: number, y: number, zLevel: number): Vector3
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
local function radiusAt(x: number, y: number, z: number)
	for _, b in narrowBoxes do
		local inX = x >= b.lo.X and x <= b.hi.X
		if inX and y >= b.lo.Y and y <= b.hi.Y and z >= b.lo.Z and z <= b.hi.Z then
			return Kit.Npc.AgentRadiusUmbra
		end
	end
	return Kit.Npc.AgentRadius
end
-- the NPCs' walk rule (NpcWalk.walkTo's way, required read-only from DalbitNpcs): NpcPlan.way over a plan at the
-- target's radius, then the narrow retry (NpcPlan.plan with NpcPlan.retryRadius), each keeping any path ComputeAsync
-- calls a Success, and the leg in (NpcCast.legQueries and NpcCast.turnAt). The walks' cfg is a clone of Kit.Npc at
-- the target's radius (as LifeSetup's narrowCfg is for UMBRA's), its floor casts past the NPC body folders
-- (Kit.Npc.BodyFolders) as the house's are past its own
local Npcs = game.ServerScriptService.DalbitNpcs
local NpcPlan = require(Npcs.NpcPlan)
local NpcCast = require(Npcs.NpcCast)
type Point = NpcPlan.Point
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
local function pathTo(from: Vector3, to: Vector3, radius: number)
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
local function flat(p: Point, q: Point)
	return Vector2.new(p.X - q.X, p.Z - q.Z).Magnitude
end
local function asVector(p: Point): Vector3
	if typeof(p) == "Vector3" then
		return p
	end
	return Vector3.new(p.X, p.Y, p.Z)
end
-- the walks' plan to floor point `to`: its waypoints, the path and how (nil at the cfg's radius, else a NpcPlan.Plan
-- value), or nil and nil when neither radius finds a path. No widening: the gate has no pockets to step round
local function planTo(from: Vector3, to: Point, cfg)
	return NpcPlan.plan(cfg.AgentRadius, nil, NpcPlan.retryRadius(cfg), function(r)
		return pathTo(from, asVector(to), r)
	end, function()
		return false
	end)
end
-- a path waypoint's point (NpcPlan.way's at)
local function waypointAt(w: PathWaypoint): Point
	return w.Position
end
-- one goal's class (NpcPlan.way at END_TOLERANCE) and what its row shows: the plan's end distance (PASS or NARROW), the
-- leg's start distance (LEG), a short plan's end distance (FAIL), else FAIL with the path status at the target's radius
local function judge(from: Vector3, goal: Vector3, cfg)
	local q = NpcCast.legQueries(cfg, function(to)
		local lw, lp = planTo(from, to, cfg)
		return lw, lp
	end)
	local w, _, how, start = NpcPlan.way(goal, END_TOLERANCE, cfg, NpcCast.turnAt(goal, cfg), waypointAt, function()
		return planTo(from, goal, cfg)
	end, q)
	if w == nil then
		local _, path = pathTo(from, goal, cfg.AgentRadius)
		return FAIL, path.Status.Name
	elseif how == NpcPlan.Way.Leg then
		return LEG, string.format("%.2f", flat(start :: Point, goal))
	end
	local class = if how == NpcPlan.Way.Short then FAIL elseif how == nil then PASS else NARROW
	return class, string.format("%.2f", flat(w[#w].Position, goal))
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
local okTargets = #Plan.TARGETS - #listed[NARROW] - #listed[LEG] - #listed[FAIL]
-- the negative controls: doorways that are the only way to a goal, narrowed for the probe alone to a gap of the
-- control's radius (radiusAt at its goal), under the 2 * radius a walk needs. Each goal must be reached with the
-- doorways open and must FAIL with them narrowed; anything else is a FAIL row of its own. A door: its span along the
-- wall (a Plan door, plan x when alongX, else plan y) and the wall's extent across it, from the floor to Plan.DOOR_H
type Door = { span: { number }, wall: { number }, alongX: boolean }
local CONTROLS = {
	{
		name = "control: the main core door",
		level = "main",
		goal = {
			(Plan.CORE_DOOR[1] + Plan.CORE_DOOR[2]) / 2,
			Plan.CORE[2] - (Plan.CORE_DOOR[2] - Plan.CORE_DOOR[1]) / 2,
		},
		doors = { { span = Plan.CORE_DOOR, wall = { Plan.CORE[2], Plan.CORE[2] + Plan.CORE_WALL }, alongX = true } },
	},
	{
		name = "control: UMBRA's two doors",
		level = "lower",
		goal = {
			Plan.INT_X + Plan.INT_WALL + (Plan.UMBRA_DOOR[2] - Plan.UMBRA_DOOR[1]) / 2,
			(Plan.UMBRA_DOOR[1] + Plan.UMBRA_DOOR[2]) / 2,
		},
		doors = {
			{ span = Plan.UMBRA_DOOR, wall = { Plan.INT_X, Plan.INT_X + Plan.INT_WALL }, alongX = false },
			{ span = Plan.SPEAK_DOOR, wall = { Plan.PARTITION_Y, Plan.PARTITION_Y + Plan.PARTITION_T }, alongX = true },
		},
	},
}
-- an anchored blocking part over the plate box lo..hi ({ x, y, z } corners), on the building frame
local onFrame = BuildingFrame.cframe(frame, Kit.Y0)
local function blocker(parent: Instance, lo: { number }, hi: { number })
	local a, b = Kit.world(lo[1], lo[2], lo[3]), Kit.world(hi[1], hi[2], hi[3])
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = true
	part.Size = Vector3.new(math.abs(b.X - a.X), math.abs(b.Y - a.Y), math.abs(b.Z - a.Z))
	part.CFrame = onFrame * CFrame.new((a + b) / 2)
	part.Parent = parent
end
-- a door's two jamb blockers, leaving a gap at its middle
local function narrow(parent: Instance, door: Door, z: number, gap: number)
	local mid = (door.span[1] + door.span[2]) / 2
	local w0, w1 = door.wall[1], door.wall[2]
	for _, run in { { door.span[1], mid - gap / 2 }, { mid + gap / 2, door.span[2] } } do
		if door.alongX then
			blocker(parent, { run[1], w0, z }, { run[2], w1, z + Plan.DOOR_H })
		else
			blocker(parent, { w0, run[1], z }, { w1, run[2], z + Plan.DOOR_H })
		end
	end
end
local controls = {}
for _, c in CONTROLS do
	local z = levels[c.level]
	local a = arrivals[c.level]
	local from = floorAt(a[1], a[2], z) + lift
	local goal = floorAt(c.goal[1], c.goal[2], z)
	local radius = radiusAt(c.goal[1], c.goal[2], z)
	local open = judge(from, goal, cfgAt(radius))
	local probe = Instance.new("Folder")
	probe.Name = "PathGateControl" -- the probe's own blockers, destroyed before the next control
	for _, door in c.doors do
		narrow(probe, door, z, radius)
	end
	probe.Parent = workspace
	task.wait(Kit.Npc.DoorSettle) -- the navmesh takes the narrowed doorways
	local ok, shut = pcall(judge, from, goal, cfgAt(radius))
	probe:Destroy()
	task.wait(Kit.Npc.DoorSettle) -- and the restored ones
	local held = open ~= FAIL and ok and shut == FAIL
	local line = string.format(
		"%s|%s|open %s|narrowed %s|%s|%g",
		c.level,
		c.name,
		open,
		if ok then shut else "error",
		if held then PASS else FAIL,
		radius
	)
	table.insert(controls, line)
	table.insert(rows, line)
	if not held then
		table.insert(listed[FAIL], line)
	end
end
_G.walkRows = rows
local out = { string.format("%d targets, %d ok", #Plan.TARGETS, okTargets) }
for _, class in { FAIL, NARROW, LEG } do
	table.insert(out, string.format("%s: %d", class, #listed[class]))
	table.insert(out, table.concat(listed[class], "\n"))
end
table.insert(out, "controls:")
table.insert(out, table.concat(controls, "\n"))
return table.concat(out, "\n")
