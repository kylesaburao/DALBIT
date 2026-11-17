--!strict
-- The walkability sweep's navmesh queries (brief 70 item 2; the gate's contract is docs/ops/gates.md "Walkability gate
-- in Play mode"): paths from each floor's arrival point (Plan.ARRIVAL_MAIN, Plan.ARRIVAL_LOWER) to every exported target
-- (Plan.TARGETS) at the NPCs' own walk radius and AgentHeight = Plan.AVATAR_H, each judged as the NPCs' walks are
-- (NpcPlan.way at END_TOLERANCE over a plan at the radius, the narrow retry, then the leg in), and the negative controls
-- (doorways the gate must find shut once narrowed for the probe alone). Server only, in Play. It holds no run state:
-- PlayKitWalk keeps the rows. Built inside the detached worker, since it clones the kit folder and requires the NPC
-- modules.
--   PlayKitWalkProbe.new() -> Probe     reads Kit and Plan from a fresh copy of ServerStorage.DalbitBuild (Kit requires
--                                       its sibling Plan) and the NPC modules read-only from DalbitNpcs
--   probe.targets, probe.controls       how many targets and controls there are
--   probe.holdWait                      seconds to wait after the swing doors are held: Kit.Detail.SWING_TIME plus
--                                       Kit.Npc.DoorSettle
--   probe.target(i) -> TargetResult     judges target i: { class, line } (PlayKitWalkRules.targetLine)
--   probe.control(i, record) -> ControlResult   runs control i, yielding Kit.Npc.DoorSettle after the doorways are narrowed
--                                       and after they are restored: { held, line } (PlayKitWalkRules.controlLine).
--                                       record(folder) is called with the probe's blockers' Folder just before it is
--                                       parented, for the undo registry
-- The radius is the runtime's rule (LifeSetup, LifeWalk): Kit.Npc.AgentRadiusUmbra for a target in a narrow venue
-- (Kit.Npc.NarrowVenues, whose room is its plate box: NARROW_ROOMS), else Kit.Npc.AgentRadius. A target's place is its
-- first point's. A target's class is its best point's. A plan reaches when its last waypoint lies within END_TOLERANCE
-- of the goal (horizontally); ComputeAsync can report Success for a path that stops short, which reaches by the leg in
-- from its end or a stand point and else fails.
-- Test: the rules are tests/playkit_walk_rules.luau's; the queries are proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitWalkProbe. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitWalkProbe.luau.

local PlayKitWalkRules = require("./PlayKitWalkRules")

-- Kit requires its sibling Plan, so the whole kit folder is copied (fresh)
type PlanApi = typeof(require(game.ServerStorage.DalbitBuild.Plan))
type KitApi = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type FrameApi = typeof(require(game.ServerStorage.DalbitBuild.BuildingFrame))

local Npcs = game.ServerScriptService.DalbitNpcs
local NpcPlan = require(Npcs.NpcPlan)
local NpcCast = require(Npcs.NpcCast)
local NpcBody = require(Npcs.NpcBody)

type Point = NpcPlan.Point
type Class = PlayKitWalkRules.Class
export type TargetResult = { class: Class, line: string }
export type ControlResult = { held: boolean, line: string }
export type Probe = {
	targets: number,
	controls: number,
	holdWait: number,
	target: (i: number) -> TargetResult,
	control: (i: number, record: (Folder) -> ()) -> ControlResult,
}
-- a doorway a control narrows: its span along the wall (a Plan door; plan x when alongX, else plan y) and the wall's
-- extent across it
type Door = { span: { number }, wall: { number }, alongX: boolean }
type Control = { name: string, level: string, goal: { number }, doors: { Door } }

local Class = PlayKitWalkRules.NAMES.Class
local END_TOLERANCE = 1 -- studs; a reached goal ends on the target
local PROBE_UP, PROBE_DOWN = 4, 8 -- studs; the floor under a target is found by a ray from above

local PlayKitWalkProbe = {}

-- the Building's stand-in rule: a point's flat distance
local function flat(p: Point, q: Point): number
	return Vector2.new(p.X - q.X, p.Z - q.Z).Magnitude
end

local function asVector(p: Point): Vector3
	if typeof(p) == "Vector3" then
		return p
	end
	return Vector3.new(p.X, p.Y, p.Z)
end

-- a path waypoint's point (NpcPlan.way's at)
local function waypointAt(w: PathWaypoint): Point
	return w.Position
end

function PlayKitWalkProbe.new(): Probe
	local kit = game.ServerStorage.DalbitBuild:Clone()
	local Plan = require(kit.Plan) :: PlanApi
	local Kit = require(kit.Kit) :: KitApi
	local BuildingFrame = require(kit.BuildingFrame) :: FrameApi
	local frame = Kit.Building
	local pathfinding = game:GetService("PathfindingService")

	local function world(x: number, y: number, z: number): Vector3
		return BuildingFrame.toWorld(frame, x, y, z)
	end

	local params = RaycastParams.new()
	local chars: { Instance } = {}
	for _, p in game.Players:GetPlayers() do
		if p.Character ~= nil then
			table.insert(chars, p.Character)
		end
	end
	params.FilterDescendantsInstances = chars
	params.FilterType = Enum.RaycastFilterType.Exclude

	local function floorAt(x: number, y: number, zLevel: number): Vector3
		local r = workspace:Raycast(
			world(x, y, zLevel + PROBE_UP),
			BuildingFrame.toWorldVector(frame, 0, 0, -PROBE_DOWN),
			params
		)
		return if r ~= nil then r.Position else world(x, y, zLevel)
	end
	local lift = BuildingFrame.toWorldVector(frame, 0, 0, Plan.AVATAR_H / 2) -- path ends at body height above the floor

	-- each narrow venue's room as a plate box (lo, hi: { X, Y, Z } in plan terms)
	local NARROW_ROOMS = { Umbra = Kit.umbraPlate }
	local narrowBoxes: { PlayKitWalkRules.Box } = {}
	for venue in Kit.Npc.NarrowVenues do
		local room = NARROW_ROOMS[venue]
		assert(room ~= nil, "PlayKitWalkProbe: the narrow venue " .. venue .. " has no plate box in NARROW_ROOMS")
		local lo, hi = room()
		table.insert(narrowBoxes, { lo = lo, hi = hi })
	end
	local radii: PlayKitWalkRules.Radii = { narrow = Kit.Npc.AgentRadiusUmbra, normal = Kit.Npc.AgentRadius }

	-- the walks' cfg is a clone of Kit.Npc at the target's radius (as LifeSetup's narrowCfg is for UMBRA's), its floor
	-- casts past the NPC body folders (Kit.Npc.BodyFolders) as the house's are past its own
	local bodies: { Instance } = {}
	for _, name in Kit.Npc.BodyFolders do
		local folder = workspace:FindFirstChild(name)
		if folder ~= nil then
			table.insert(bodies, folder)
		end
	end
	local cfgs: { [number]: NpcBody.Cfg } = {}
	local function cfgAt(radius: number): NpcBody.Cfg
		local cfg = cfgs[radius]
		if cfg == nil then
			local made = table.clone(Kit.Npc)
			made.AgentRadius = radius
			made.FloorExclude = bodies
			cfg = made :: NpcBody.Cfg
			cfgs[radius] = cfg
		end
		return cfg
	end

	-- a path from `from` at radius to floor point `to`: its waypoints and the path on a Success, else nil and the path
	local function pathTo(from: Vector3, to: Vector3, radius: number): ({ PathWaypoint }?, Path)
		local path = pathfinding:CreatePath({ AgentRadius = radius, AgentHeight = Plan.AVATAR_H, AgentCanJump = false })
		pcall(function()
			path:ComputeAsync(from, to + lift)
		end)
		if path.Status ~= Enum.PathStatus.Success then
			return nil, path
		end
		return path:GetWaypoints(), path
	end

	-- the walks' plan to floor point `to`: its waypoints, the path and how (nil at the cfg's radius, else a NpcPlan.Plan
	-- value), or nil when neither radius finds a path. No widening: the gate has no pockets to step round
	local function planTo(from: Vector3, to: Point, cfg: NpcBody.Cfg): ({ PathWaypoint }?, Path?, string?)
		return NpcPlan.plan(
			cfg.AgentRadius,
			nil,
			NpcPlan.retryRadius(cfg),
			function(r: number): ({ PathWaypoint }?, Path?)
				return pathTo(from, asVector(to), r)
			end,
			function(): boolean
				return false
			end
		)
	end

	-- one goal's class (NpcPlan.way at END_TOLERANCE) and what its row shows: the plan's end distance (ok or narrow), the
	-- leg's start distance (leg), a short plan's end distance (FAIL), else FAIL with the path status at the target's radius
	local function judge(from: Vector3, goal: Vector3, cfg: NpcBody.Cfg): (Class, string)
		local q = NpcCast.legQueries(cfg, function(to: Point): ({ PathWaypoint }?, Path?)
			local lw, lp = planTo(from, to, cfg)
			return lw, lp
		end)
		local w, _, how, start = NpcPlan.way(goal, END_TOLERANCE, cfg, NpcCast.turnAt(goal, cfg), waypointAt, function()
			return planTo(from, goal, cfg)
		end, q)
		if w == nil then
			local _, path = pathTo(from, goal, cfg.AgentRadius)
			return Class.Fail, path.Status.Name
		elseif how == NpcPlan.Way.Leg then
			return Class.Leg, string.format("%.2f", flat(start :: Point, goal))
		end
		local class: Class = if how == NpcPlan.Way.Short
			then Class.Fail
			elseif how == nil then Class.Pass
			else Class.Narrow
		return class, string.format("%.2f", flat(w[#w].Position, goal))
	end

	local levels: { [string]: number } = { main = Plan.Z_MAIN, lower = Plan.Z_LOWER }
	local arrivals: { [string]: { number } } = { main = Plan.ARRIVAL_MAIN, lower = Plan.ARRIVAL_LOWER }

	local function target(i: number): TargetResult
		local t = Plan.TARGETS[i]
		local z = levels[t.level]
		local a = arrivals[t.level]
		local from = floorAt(a[1], a[2], z) + lift
		local first = t.points[1]
		local radius = PlayKitWalkRules.radiusAt(narrowBoxes, radii, first[1], first[2], z)
		local cfg = cfgAt(radius)
		-- the target's class: its best point's, the first point of that class shown
		local class: Class? = nil
		local shown = ""
		for _, pt in t.points do
			local c: Class, s: string = judge(from, floorAt(pt[1], pt[2], z), cfg)
			if class == nil or PlayKitWalkRules.better(c, class) then
				class, shown = c, s
			end
			if class == Class.Pass then
				break
			end
		end
		local best: Class = if class ~= nil then class else Class.Fail
		local line = PlayKitWalkRules.targetLine({
			level = t.level,
			name = t.name,
			width = t.width,
			class = best,
			shown = shown,
			x = first[1],
			y = first[2],
			radius = radius,
		})
		return { class = best, line = line }
	end

	-- the negative controls: doorways that are the only way to a goal, narrowed for the probe alone to a gap of the
	-- control's radius (radius at its goal), under the 2 * radius a walk needs. Each goal must be reached with the
	-- doorways open and must FAIL with them narrowed; anything else is a FAIL row of its own. A door: its span along the
	-- wall and the wall's extent across it, from the floor to Plan.DOOR_H
	local CONTROLS: { Control } = {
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
				{
					span = Plan.SPEAK_DOOR,
					wall = { Plan.PARTITION_Y, Plan.PARTITION_Y + Plan.PARTITION_T },
					alongX = true,
				},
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
		local w0, w1 = door.wall[1], door.wall[2]
		for _, run in PlayKitWalkRules.jambs(door.span, gap) do
			if door.alongX then
				blocker(parent, { run[1], w0, z }, { run[2], w1, z + Plan.DOOR_H })
			else
				blocker(parent, { w0, run[1], z }, { w1, run[2], z + Plan.DOOR_H })
			end
		end
	end

	local function control(i: number, record: (Folder) -> ()): ControlResult
		local c = CONTROLS[i]
		local z = levels[c.level]
		local a = arrivals[c.level]
		local from = floorAt(a[1], a[2], z) + lift
		local goal = floorAt(c.goal[1], c.goal[2], z)
		local radius = PlayKitWalkRules.radiusAt(narrowBoxes, radii, c.goal[1], c.goal[2], z)
		local open: Class = judge(from, goal, cfgAt(radius))
		local probe = Instance.new("Folder")
		probe.Name = PlayKitWalkRules.NAMES.Probe -- the probe's own blockers, destroyed before the next control
		for _, door in c.doors do
			narrow(probe, door, z, radius)
		end
		record(probe)
		probe.Parent = workspace
		task.wait(Kit.Npc.DoorSettle) -- the navmesh takes the narrowed doorways
		local shut: Class? = nil
		local ran = pcall(function()
			shut = (judge(from, goal, cfgAt(radius)))
		end)
		probe:Destroy()
		task.wait(Kit.Npc.DoorSettle) -- and the restored ones
		local held = PlayKitWalkRules.controlHeld(open, ran, shut)
		local line = PlayKitWalkRules.controlLine({
			level = c.level,
			name = c.name,
			open = open,
			shut = if shut ~= nil then shut else PlayKitWalkRules.NAMES.ShutError,
			held = held,
			radius = radius,
		})
		return { held = held, line = line }
	end

	return {
		targets = #Plan.TARGETS,
		controls = #CONTROLS,
		holdWait = Kit.Detail.SWING_TIME + Kit.Npc.DoorSettle,
		target = target,
		control = control,
	}
end

return table.freeze(PlayKitWalkProbe)
