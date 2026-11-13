-- Offline tests for a walk's plan past the cfg's path agent (studio/npc/NpcPlan.luau, NpcWalk.walkTo's plan): the
-- cfg's radius first, a path through a pocket planned again wider, no path planned again at the narrow agent's radius
-- (UMBRA's), and a first plan that finds a clear path planned once, as before the retry. Run from the repo root:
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

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
