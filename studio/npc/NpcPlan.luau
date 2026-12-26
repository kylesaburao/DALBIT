--!strict
-- A walk's plan past the cfg's path agent (NpcWalk.walkTo's plan): which agent radii a walk plans at and which path it
-- keeps. Pure: the planning itself is the caller's (compute), so the offline tests drive it. NpcWalk re-exports the
-- names (its header lists them). It knows no place or Kit: values come from cfg (NpcWalk's cfg).
--
--   NpcPlan.Plan                     -- how a plan was found past the cfg's radius: Widened, Narrowed; each value is
--                                    -- also the count it adds to (WalkStats.stats: widened, narrowPlans)
--   NpcPlan.retryRadius(cfg)         -- the narrow agent's radius a walk plans again at when the cfg's finds no path:
--                                    -- cfg.AgentRadiusUmbra (Kit.Npc's, UMBRA's 3-wide aisles) when under
--                                    -- cfg.AgentRadius, else nil (a cfg already that narrow, or without it)
--   NpcPlan.plan(radius, widen, narrow, compute, isPocket, keep?) -- the plan (below): its points, path and how (a Plan
--                                    -- value, nil at radius), or nil when no plan finds a path
--   NpcPlan.ring(dirs, turn)         -- dirs flat unit directions { dx, dz } round a centre, the first along the +X
--                                    -- of a frame turned turn (radians about world +Y, NpcCast.turnAt; world +X at 0)
--   NpcPlan.legReach(cfg)            -- how far from a goal no plan reaches a final leg's stand point may be (below)
--   NpcPlan.finalLeg(goal, cfg, turn, q, keep?) -- the final leg to a goal no plan reaches (below): its stand point, the
--                                    -- path's points there and the path, or nil
--   NpcPlan.reached(at, goal, reach, step, rootHeight?) -- within flat reach and step of the goal's floor
--                                    -- at is feet or a path endpoint unless the root's height is supplied
--   NpcPlan.Way                      -- how a way reaches its goal past a plan (NpcPlan.way): Leg, Short; each value is
--                                    -- also the count it adds to (WalkStats.stats: finalLegs, shortPaths)
--   NpcPlan.way(goal, tolerance, cfg, turn, at, plan, q, keep?) -- a walk's way to goal (below): its points, path, how (a
--                                    -- Plan or Way value, nil at radius) and the leg's start (a Leg's), or nil
-- A supplied keep() cancels the plan after a yielding query, before another probe or fallback.
-- The final leg: a goal the navmesh misses (a table's approach on a turned Building, where the world-axis cells by the
-- table hold no walkable floor while floor a stud or two off does) is reached by a path to the nearest stand point
-- that one reaches within legReach, then a straight walk in, when that leg is clear. NpcWalk.walkTo and the
-- pathfinding gate take it through the way (below), after every radius of plan finds no path or a short one.
-- The way: plan() (the caller's NpcPlan.plan to goal) is kept when its path ends within flat tolerance and StandStep of goal (the
-- walk's reach; the gate's END_TOLERANCE), since a walk arrives there. A path ending short of goal (PathfindingService
-- reports Success for a path that stops a voxel off a goal its cells miss) takes the leg in from its end when that end
-- is a stand point (on goal's floor within StandStep, within legReach, its leg in clear: Leg); else, as with no path,
-- finalLeg's stand search, each stand's path held to end within tolerance of it (Leg); else the short path itself
-- (Short: the walk follows it as far as it goes, the gate fails it).
-- Mirror of studio/npc/NpcPlan.luau in the project folder. Tested offline by studio/npc/tests/npcplan.luau.

local NpcPlan = {}

-- a point with X, Y and Z: a Vector3, or a plain table in the offline tests (NpcCast's Point)
export type Point = Vector3 | { X: number, Y: number, Z: number }

-- the final leg's queries (the caller's): floorOf(x, y, z), the floor point under (x, z) cast from over height y (the
-- goal's floor height; the caller adds its lift), or nil; legClear(from, goal), whether the straight leg from floor
-- point from to goal is clear; pathTo(to), a path's points (and the path) to floor point to, or nil
export type LegQueries<W, P> = {
	floorOf: (number, number, number) -> Point?,
	legClear: (Point, Point) -> boolean,
	pathTo: (Point) -> ({ W }?, P?),
}

local PLAN = table.freeze({ Widened = "widened", Narrowed = "narrowPlans" })
NpcPlan.Plan = PLAN

function NpcPlan.retryRadius(cfg: { [string]: any }): number?
	local r: number? = cfg.AgentRadiusUmbra
	if r ~= nil and r < cfg.AgentRadius then
		return r
	end
	return nil
end

-- compute(r) plans at agent radius r and gives the path's points and the path, or nil; isPocket(points) is whether
-- they pass a pocket narrower than a body. At radius (the cfg's) first: a path through a pocket is planned again at
-- widen (nil: not, a walk without manners) and that one kept when it finds a path (Widened), else the first; no path
-- is planned again at narrow (nil: not) and kept when that finds one (Narrowed)
function NpcPlan.plan<W, P>(
	radius: number,
	widen: number?,
	narrow: number?,
	compute: (number) -> ({ W }?, P?),
	isPocket: ({ W }) -> boolean,
	keep: (() -> boolean)?
): ({ W }?, P?, string?)
	local points, path = compute(radius)
	if keep ~= nil and not keep() then
		return nil, nil, nil
	end
	if points ~= nil then
		if widen ~= nil and isPocket(points) then
			local wide, widePath = compute(widen)
			if keep ~= nil and not keep() then
				return nil, nil, nil
			end
			if wide ~= nil then
				return wide, widePath, PLAN.Widened
			end
		end
		return points, path, nil
	end
	if narrow ~= nil then
		local slim, slimPath = compute(narrow)
		if keep ~= nil and not keep() then
			return nil, nil, nil
		end
		if slim ~= nil then
			return slim, slimPath, PLAN.Narrowed
		end
	end
	return nil, nil, nil
end

function NpcPlan.ring(dirs: number, turn: number): { { number } }
	local out = {}
	for k = 0, dirs - 1 do
		local angle = 2 * math.pi * k / dirs - turn
		out[k + 1] = { math.cos(angle), math.sin(angle) }
	end
	return out
end

-- half a navmesh cell's diagonal (cfg.VoxelSize across): the farthest a point inside the cell that misses the goal
-- lies from its middle, so a stand point this near is in the goal's cell or the next one, and the leg in from it short
function NpcPlan.legReach(cfg: { [string]: any }): number
	return cfg.VoxelSize * math.sqrt(2) / 2
end

-- the stand point: on StandRings rings legReach / StandRings apart, out to legReach, StandDirs points each (ring,
-- turned by turn), nearest ring first; a candidate whose floor (floorOf, from over goal.Y) is within StandStep of the
-- goal's height, whose leg in is clear (legClear) and to which a path is found (pathTo: asked for every such
-- candidate, StandRings * StandDirs at most, since the nearest ring can lie wholly in the goal's own cell); nil when
-- none is
function NpcPlan.finalLeg<W, P>(
	goal: Point,
	cfg: { [string]: any },
	turn: number,
	q: LegQueries<W, P>,
	keep: (() -> boolean)?
): (Point?, { W }?, P?)
	local step = NpcPlan.legReach(cfg) / cfg.StandRings
	local dirs = NpcPlan.ring(cfg.StandDirs, turn)
	for i = 1, cfg.StandRings do
		local r = i * step
		for _, d in dirs do
			local f = q.floorOf(goal.X + d[1] * r, goal.Y, goal.Z + d[2] * r)
			if f ~= nil and math.abs(f.Y - goal.Y) <= cfg.StandStep and q.legClear(f, goal) then
				local points, path = q.pathTo(f)
				if keep ~= nil and not keep() then
					return nil, nil, nil
				end
				if points ~= nil then
					return f, points, path
				end
			end
		end
	end
	return nil, nil, nil
end

local WAY = table.freeze({ Leg = "finalLegs", Short = "shortPaths" })
NpcPlan.Way = WAY

local function gap(p: Point, q: Point): number
	return math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2)
end

function NpcPlan.reached(at: Point, goal: Point, reach: number, step: number, rootHeight: number?): boolean
	return math.abs(at.Y - (rootHeight or 0) - goal.Y) <= step and gap(at, goal) <= reach
end

-- at(w) is a waypoint's point; plan() the plan to goal (its points, path and how, NpcPlan.plan's); q the final leg's
-- queries (pathTo the plan to a stand point)
function NpcPlan.way<W, P>(
	goal: Point,
	tolerance: number,
	cfg: { [string]: any },
	turn: number,
	at: (W) -> Point,
	plan: () -> ({ W }?, P?, string?),
	q: LegQueries<W, P>,
	keep: (() -> boolean)?
): ({ W }?, P?, string?, Point?)
	local points, path, how = plan()
	if keep ~= nil and not keep() then
		return nil, nil, nil, nil
	end
	if points ~= nil then
		local last = at(points[#points])
		if NpcPlan.reached(last, goal, tolerance, cfg.StandStep) then
			return points, path, how, nil
		end
		local f = q.floorOf(last.X, goal.Y, last.Z)
		local onFloor = f ~= nil and math.abs(f.Y - goal.Y) <= cfg.StandStep and math.abs(last.Y - f.Y) <= cfg.StandStep
		if f ~= nil and onFloor and gap(f, goal) <= NpcPlan.legReach(cfg) and q.legClear(f, goal) then
			return points, path, WAY.Leg, f
		end
	end
	local held: LegQueries<W, P> = {
		floorOf = q.floorOf,
		legClear = q.legClear,
		pathTo = function(to: Point): ({ W }?, P?)
			local found, foundPath = q.pathTo(to)
			if found ~= nil and NpcPlan.reached(at(found[#found]), to, tolerance, cfg.StandStep) then
				return found, foundPath
			end
			return nil, nil
		end,
	}
	local stand, found, foundPath = NpcPlan.finalLeg(goal, cfg, turn, held, keep)
	if keep ~= nil and not keep() then
		return nil, nil, nil, nil
	end
	if stand ~= nil and found ~= nil then
		return found, foundPath, WAY.Leg, stand
	end
	if points ~= nil then
		return points, path, WAY.Short, nil
	end
	return nil, nil, nil, nil
end

return table.freeze(NpcPlan)
