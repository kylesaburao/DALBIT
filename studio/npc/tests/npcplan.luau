-- Offline tests for a walk's plan past the cfg's path agent (studio/npc/NpcPlan.luau, NpcWalk.walkTo's plan): the
-- cfg's radius first, a path through a pocket planned again wider, no path planned again at the narrow agent's radius
-- (UMBRA's), and a first plan that finds a clear path planned once, as before the retry; and the final leg to a goal
-- no plan reaches (the nearest stand point within legReach with a path to it and a clear leg in); and the way, a path
-- ending short of its goal taking the leg in from its end or a stand point, else kept short. Run from the repo root:
--     luau studio/npc/tests/npcplan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The radii below are
-- the tests' own (not Kit's).
local NpcPlan = require("../NpcPlan")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- the tests' radii and planner
local R, WIDE, NARROW = 2, 3, 1.5

-- a planner finding a path at the radii in found (radius -> true), its points { radius }, its path "path<radius>";
-- asked records the radii planned at, in order
local function planner(found: { [number]: boolean })
	local asked: { number } = {}
	local function compute(r: number): ({ number }?, string?)
		table.insert(asked, r)
		if found[r] then
			return { r }, "path" .. r
		end
		return nil, nil
	end
	return compute, asked
end

local function never(_: { number }): boolean
	return false
end

local function always(_: { number }): boolean
	return true
end

-- ---------------------------------------------------------------- retryRadius
test("retryRadius: the narrow agent's radius when under the cfg's, else none", function()
	eq(NpcPlan.retryRadius({ AgentRadius = R, AgentRadiusUmbra = NARROW }), NARROW, "a wider cfg")
	eq(NpcPlan.retryRadius({ AgentRadius = NARROW, AgentRadiusUmbra = NARROW }), nil, "a cfg already that narrow")
	eq(NpcPlan.retryRadius({ AgentRadius = NARROW / 2, AgentRadiusUmbra = NARROW }), nil, "a narrower cfg")
	eq(NpcPlan.retryRadius({ AgentRadius = R }), nil, "a cfg without the narrow radius")
end)

-- ---------------------------------------------------------------- plan
test("plan: a clear path at the cfg's radius is planned once and kept, retry or not", function()
	for _, narrow in { NARROW, nil :: number? } do
		local compute, asked = planner({ [R] = true, [NARROW] = true, [WIDE] = true })
		local points, path, how = NpcPlan.plan(R, WIDE, narrow, compute, never)
		eq(points ~= nil and points[1], R, "the points")
		eq(path, "path" .. R, "the path")
		eq(how, nil, "how")
		eq(table.concat(asked, ","), tostring(R), "the radii planned")
	end
end)

test("plan: a path through a pocket is planned again wider, kept when found, else the first", function()
	local compute, asked = planner({ [R] = true, [WIDE] = true })
	local points, path, how = NpcPlan.plan(R, WIDE, NARROW, compute, always)
	eq(points ~= nil and points[1], WIDE, "the wider points")
	eq(path, "path" .. WIDE, "the wider path")
	eq(how, NpcPlan.Plan.Widened, "how")
	eq(table.concat(asked, ","), R .. "," .. WIDE, "the radii planned")
	compute, asked = planner({ [R] = true })
	points, path, how = NpcPlan.plan(R, WIDE, NARROW, compute, always)
	eq(points ~= nil and points[1], R, "the first points when the wider finds none")
	eq(how, nil, "how")
	eq(table.concat(asked, ","), R .. "," .. WIDE, "the radii planned (no narrow: the first found a path)")
	compute, asked = planner({ [R] = true, [WIDE] = true })
	points = NpcPlan.plan(R, nil, NARROW, compute, always)
	eq(points ~= nil and points[1], R, "a walk without manners keeps the first")
	eq(table.concat(asked, ","), tostring(R), "the radii planned without manners")
end)

test("plan: no path at the cfg's radius is planned again at the narrow radius, kept when found", function()
	local compute, asked = planner({ [NARROW] = true })
	local points, path, how = NpcPlan.plan(R, WIDE, NARROW, compute, always)
	eq(points ~= nil and points[1], NARROW, "the narrow points")
	eq(path, "path" .. NARROW, "the narrow path")
	eq(how, NpcPlan.Plan.Narrowed, "how")
	eq(table.concat(asked, ","), R .. "," .. NARROW, "the radii planned (no wider: the first found none)")
end)

test("plan: none when neither finds a path, and no retry without a narrow radius", function()
	local compute, asked = planner({})
	local points, path, how = NpcPlan.plan(R, WIDE, NARROW, compute, always)
	eq(points, nil, "the points")
	eq(path, nil, "the path")
	eq(how, nil, "how")
	eq(table.concat(asked, ","), R .. "," .. NARROW, "the radii planned")
	compute, asked = planner({ [NARROW] = true })
	points = NpcPlan.plan(R, WIDE, nil, compute, always)
	eq(points, nil, "no narrow radius: none")
	eq(table.concat(asked, ","), tostring(R), "the radii planned without a narrow radius")
end)

-- ---------------------------------------------------------------- finalLeg
-- the tests' walking values: 4-stud cells, 4 rings of 16 points, a 0.5 step
local CFG = { VoxelSize = 4, StandRings = 4, StandDirs = 16, StandStep = 0.5 }
local GOAL = { X = 10, Y = 3, Z = -20 }

local function flatFrom(p: NpcPlan.Point, q: NpcPlan.Point): number
	return math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2)
end

-- the final leg's queries over a flat floor at the goal's height: a path reaches a point at least pathFrom from the
-- goal, and every leg in is clear when isClear; asks records the points a path was asked to
local function legWorld(pathFrom: number, isClear: boolean)
	local asks: { NpcPlan.Point } = {}
	local q: NpcPlan.LegQueries<string, string> = {
		floorOf = function(x: number, y: number, z: number): NpcPlan.Point?
			return { X = x, Y = y, Z = z }
		end,
		legClear = function(_: NpcPlan.Point, _: NpcPlan.Point): boolean
			return isClear
		end,
		pathTo = function(to: NpcPlan.Point): ({ string }?, string?)
			table.insert(asks, to)
			if flatFrom(to, GOAL) >= pathFrom then
				return { "stand" }, "standPath"
			end
			return nil, nil
		end,
	}
	return q, asks
end

test("legReach: half a navmesh cell's diagonal", function()
	eq(math.abs(NpcPlan.legReach(CFG) - CFG.VoxelSize * math.sqrt(2) / 2) < 1e-12, true, "the reach")
end)

test("finalLeg: a goal in a cell no path reaches, clear floor a stud or two off: the nearest ring's point", function()
	local step = NpcPlan.legReach(CFG) / CFG.StandRings
	local q, asks = legWorld(1, true)
	local stand, points, path = NpcPlan.finalLeg(GOAL, CFG, 0, q)
	eq(stand ~= nil, true, "a stand point")
	local s = stand :: NpcPlan.Point
	-- the first ring at least a stud out (the second, 2 * step), its first point along world +X at turn 0
	eq(math.abs(flatFrom(s, GOAL) - 2 * step) < 1e-9, true, "on the second ring")
	eq(math.abs(s.X - (GOAL.X + 2 * step)) < 1e-9 and math.abs(s.Z - GOAL.Z) < 1e-9, true, "along +X")
	eq(points ~= nil and points[1], "stand", "the path's points")
	eq(path, "standPath", "the path")
	eq(#asks, CFG.StandDirs + 1, "asked the first ring's points, then the second's first")
	eq(flatFrom(s, GOAL) <= NpcPlan.legReach(CFG) + 1e-9, true, "within legReach")
end)

test("finalLeg: a turned frame's ring starts along its +X", function()
	local turn = math.rad(-30.928)
	local q = legWorld(0, true)
	local stand = NpcPlan.finalLeg(GOAL, CFG, turn, q) :: NpcPlan.Point
	local r = NpcPlan.legReach(CFG) / CFG.StandRings
	-- the frame's +X in world: (cos turn, 0, -sin turn)
	eq(math.abs(stand.X - (GOAL.X + r * math.cos(turn))) < 1e-9, true, "x")
	eq(math.abs(stand.Z - (GOAL.Z - r * math.sin(turn))) < 1e-9, true, "z")
end)

test("finalLeg: a goal behind a part (no clear leg in) gets none, and no path is asked", function()
	local q, asks = legWorld(0, false)
	local stand, points, path = NpcPlan.finalLeg(GOAL, CFG, 0, q)
	eq(stand, nil, "the stand point")
	eq(points, nil, "the points")
	eq(path, nil, "the path")
	eq(#asks, 0, "paths asked")
end)

test("finalLeg: no path to any point gets none after each is asked once; off the goal's floor none is asked", function()
	local q, asks = legWorld(math.huge, true)
	eq(NpcPlan.finalLeg(GOAL, CFG, 0, q), nil, "no path anywhere: none")
	eq(#asks, CFG.StandRings * CFG.StandDirs, "asked every candidate once")
	q, asks = legWorld(0, true)
	q.floorOf = function(x: number, y: number, z: number): NpcPlan.Point?
		return { X = x, Y = y + 2 * CFG.StandStep, Z = z }
	end
	eq(NpcPlan.finalLeg(GOAL, CFG, 0, q), nil, "a floor a step up: none")
	eq(#asks, 0, "paths asked off the floor")
end)

-- ---------------------------------------------------------------- way
-- the tests' tolerance (a walk's reach), and waypoints that are their own points
local TOL = 1
local function pointAt(w: NpcPlan.Point): NpcPlan.Point
	return w
end

-- a world for way: a flat floor at the goal's height, every leg clear when isClear, a stand path asked to any point
-- ending endOff along +X from it (nil: no stand path), and a plan to goal ending at last (nil: none); asks records the
-- stand points asked
local function wayWorld(last: NpcPlan.Point?, isClear: boolean, endOff: number?)
	local asks: { NpcPlan.Point } = {}
	local q: NpcPlan.LegQueries<NpcPlan.Point, string> = {
		floorOf = function(x: number, y: number, z: number): NpcPlan.Point?
			return { X = x, Y = y, Z = z }
		end,
		legClear = function(_: NpcPlan.Point, _: NpcPlan.Point): boolean
			return isClear
		end,
		pathTo = function(to: NpcPlan.Point): ({ NpcPlan.Point }?, string?)
			table.insert(asks, to)
			if endOff == nil then
				return nil, nil
			end
			return { { X = to.X + endOff, Y = to.Y, Z = to.Z } }, "standPath"
		end,
	}
	local function plan(): ({ NpcPlan.Point }?, string?, string?)
		if last == nil then
			return nil, nil, nil
		end
		return { { X = 0, Y = GOAL.Y, Z = 0 }, last }, "goalPath", NpcPlan.Plan.Narrowed
	end
	return q, plan, asks
end

local function off(dx: number): NpcPlan.Point
	return { X = GOAL.X + dx, Y = GOAL.Y, Z = GOAL.Z }
end

test("stacked goal: neither an overhead path nor an overhead stand path reaches the lower floor", function()
	local above = { X = GOAL.X, Y = GOAL.Y + 20, Z = GOAL.Z }
	local q, plan = wayWorld(above, true, nil)
	q.pathTo = function(to: NpcPlan.Point)
		return { { X = to.X, Y = above.Y, Z = to.Z } }, "upstairs"
	end
	local _, _, how = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q)
	eq(how, NpcPlan.Way.Short, "no final leg through the ceiling")
	local down = wayWorld(nil, true, 0)
	local _, path, retry = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, down)
	eq(retry, NpcPlan.Way.Leg, "reroute via the lower floor")
	eq(path, "standPath", "correct level")
end)

test("walkers of different heights pass over a goal and reach it after the stairs", function()
	for _, height in { 2, 3.5 } do
		local function arrives(rise: number): boolean
			local root = { X = GOAL.X, Y = GOAL.Y + height + rise, Z = GOAL.Z }
			return NpcPlan.reached(root, GOAL, TOL, CFG.StandStep, height)
		end
		eq(arrives(20), false, "overhead")
		eq(arrives(2 * CFG.StandStep), false, "stairs")
		eq(arrives(CFG.StandStep), true, "slope")
		eq(arrives(CFG.StandStep / 2), true, "rug")
		eq(arrives(0), true, "floor")
	end
end)

test("a superseded walk stops before another radius, stand search or fallback", function()
	local q, asks = legWorld(math.huge, true)
	local probes = 0
	local function keep(): boolean
		return probes == 0
	end
	local function compute(): ({ NpcPlan.Point }?, string?)
		probes += 1
		return nil, nil
	end
	local function plan()
		return NpcPlan.plan(2, nil, 1, compute, function()
			return false
		end, keep)
	end
	local points, _, how = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q, keep)
	eq(probes, 1, "no narrow retry")
	eq(#asks, 0, "no stand probe")
	eq(points, nil, "no stale placement")
	eq(how, nil, "no fallback")
	local function stillSearching(): boolean
		return #asks == 0
	end
	eq(NpcPlan.finalLeg(GOAL, CFG, 0, q, stillSearching), nil, "cancelled final leg")
	eq(#asks, 1, "stopped at first cancelled candidate")
end)

test("way: a path ending within tolerance is kept as planned, and no stand point is asked", function()
	local q, plan, asks = wayWorld(off(TOL / 2), true, 0)
	local points, path, how, start = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q)
	eq(points ~= nil and #points, 2, "the plan's points")
	eq(path, "goalPath", "the path")
	eq(how, NpcPlan.Plan.Narrowed, "how: the plan's")
	eq(start, nil, "no leg")
	eq(#asks, 0, "stand points asked")
end)

test("way: a short path whose end is within legReach with a clear leg in takes the leg from its end", function()
	local d = (TOL + NpcPlan.legReach(CFG)) / 2
	local q, plan, asks = wayWorld(off(d), true, nil)
	local points, path, how, start = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q)
	eq(points ~= nil and #points, 2, "the short path's points")
	eq(path, "goalPath", "the path")
	eq(how, NpcPlan.Way.Leg, "how")
	eq(start ~= nil and math.abs(flatFrom(start, GOAL) - d) < 1e-9, true, "the leg starts at the path's end")
	eq(#asks, 0, "stand points asked")
end)

test("way: a short path beyond legReach, with a blocked leg or no goal's floor under its end stays short", function()
	local inside = (TOL + NpcPlan.legReach(CFG)) / 2
	for what, case in
		{
			["beyond legReach"] = { last = off(NpcPlan.legReach(CFG) + TOL), clear = true },
			["a blocked leg"] = { last = off(inside), clear = false },
			["a floor a step up"] = { last = off(inside), clear = true, up = 2 * CFG.StandStep },
		}
	do
		local q, plan = wayWorld(case.last, case.clear, nil)
		local up: number = case.up or 0
		q.floorOf = function(x: number, y: number, z: number): NpcPlan.Point?
			return { X = x, Y = y + up, Z = z }
		end
		local points, path, how, start = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q)
		eq(points ~= nil and #points, 2, what .. ": the short path's points")
		eq(path, "goalPath", what .. ": the path")
		eq(how, NpcPlan.Way.Short, what .. ": how")
		eq(start, nil, what .. ": no leg")
	end
end)

test("way: a short path beyond legReach takes a stand point's leg when one is found", function()
	local q, plan = wayWorld(off(NpcPlan.legReach(CFG) + TOL), true, 0)
	local points, path, how, start = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q)
	eq(points ~= nil and #points, 1, "the stand path's points")
	eq(path, "standPath", "the path")
	eq(how, NpcPlan.Way.Leg, "how")
	eq(start ~= nil and flatFrom(start, GOAL) <= NpcPlan.legReach(CFG) + 1e-9, true, "a stand point within legReach")
end)

test("way: no path takes a stand point's leg; a stand path ending past tolerance of it is none", function()
	local q, plan = wayWorld(nil, true, TOL / 2)
	local points, path, how = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q)
	eq(points ~= nil and #points, 1, "the stand path's points")
	eq(path, "standPath", "the path")
	eq(how, NpcPlan.Way.Leg, "how")
	local asks
	q, plan, asks = wayWorld(nil, true, 2 * TOL)
	points, path, how = NpcPlan.way(GOAL, TOL, CFG, 0, pointAt, plan, q)
	eq(points, nil, "the points")
	eq(path, nil, "the path")
	eq(how, nil, "how")
	eq(#asks, CFG.StandRings * CFG.StandDirs, "asked every candidate once")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
