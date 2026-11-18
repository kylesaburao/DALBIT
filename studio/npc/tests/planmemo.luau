-- Offline tests for PlanMemo (the NPC efficiency review's B2): a walk's plan kept once walked to arrival and read by
-- the next walk from the same spot to the same goal, never for a different goal, agent, reach, start or cfg, dropped
-- when a plan that was read fails, and bounded by the goal cells. Run from the repo root:
--     luau studio/npc/tests/planmemo.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cfg values below
-- are the tests' own (Kit.Npc's names, not its values).
local PlanMemo = require("../PlanMemo")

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local Outcome = PlanMemo.Outcome

local function newCfg()
	return { VoxelSize = 4, WaypointReach = 2, StandStep = 0.5 }
end

local function pt(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

-- a walk's query from start to goal
local function query(start, goal, wide: boolean?, reach: number?)
	return { wide = wide == true, start = start, goal = goal, reach = reach or 1.5 }
end

local ROUTE = { pt(0, 0, 0), pt(10, 0, 0), pt(20, 0, 5) }
local START, GOAL = ROUTE[1], ROUTE[3]

-- a memo holding ROUTE as START's plan to GOAL for cfg, kept the way a walk keeps it
local function kept(cfg)
	local memo = PlanMemo.new()
	local q = query(START, GOAL)
	PlanMemo.settle(memo, cfg, q, { points = ROUTE, read = false, plans = 1 }, Outcome.Arrived)
	return memo, q
end

-- ---------------------------------------------------------------- keeping
test("a plan walked to arrival is read by the next walk from that spot to that goal", function()
	local cfg = newCfg()
	local memo, q = kept(cfg)
	local got = PlanMemo.lookup(memo, cfg, q)
	assert(got ~= nil, "kept plan read")
	eq(#got, #ROUTE, "its points")
	eq(got[2].X, 10, "second point")
end)

test("a plan whose walk did not arrive, or re-planned, is never kept (a path that failed is not reused)", function()
	local cfg = newCfg()
	for _, outcome in { Outcome.Replanned, Outcome.Stuck, Outcome.Other } do
		local memo = PlanMemo.new()
		PlanMemo.settle(memo, cfg, query(START, GOAL), { points = ROUTE, read = false, plans = 1 }, outcome)
		eq(PlanMemo.size(memo), 0, outcome)
	end
	local memo = PlanMemo.new()
	PlanMemo.settle(memo, cfg, query(START, GOAL), { points = ROUTE, read = false, plans = 2 }, Outcome.Arrived)
	eq(PlanMemo.size(memo), 0, "arrived after a re-plan: its first plan did not get there")
end)

test("the points read are a copy: a walk changing them leaves the kept plan as it was", function()
	local cfg = newCfg()
	local memo, q = kept(cfg)
	local got = PlanMemo.lookup(memo, cfg, q)
	assert(got ~= nil, "lookup hit")
	got[2] = pt(99, 99, 99)
	local again = PlanMemo.lookup(memo, cfg, q)
	assert(again ~= nil, "lookup hit again")
	eq(again[2].X, 10, "still the kept point")
end)

-- ---------------------------------------------------------------- what a plan is read for
test("a start farther than WaypointReach from the kept plan's start plans afresh", function()
	local cfg = newCfg()
	local memo = kept(cfg)
	eq(PlanMemo.lookup(memo, cfg, query(pt(cfg.WaypointReach - 0.1, 0, 0), GOAL)) ~= nil, true, "within")
	eq(PlanMemo.lookup(memo, cfg, query(pt(cfg.WaypointReach + 0.1, 0, 0), GOAL)), nil, "beyond")
end)

test("a start on another floor (more than StandStep up or down) plans afresh", function()
	local cfg = newCfg()
	local memo = kept(cfg)
	eq(PlanMemo.lookup(memo, cfg, query(pt(0, cfg.StandStep + 0.1, 0), GOAL)), nil, "up")
	eq(PlanMemo.lookup(memo, cfg, query(pt(0, -cfg.StandStep - 0.1, 0), GOAL)), nil, "down")
end)

test("a goal that is not exactly the kept one plans afresh: the kept plan ends at its own goal", function()
	local cfg = newCfg()
	local memo = kept(cfg)
	eq(PlanMemo.lookup(memo, cfg, query(START, pt(GOAL.X + 0.01, GOAL.Y, GOAL.Z))), nil, "a goal in the same cell")
	eq(PlanMemo.lookup(memo, cfg, query(START, pt(GOAL.X + 40, GOAL.Y, GOAL.Z))), nil, "a goal in another cell")
end)

test("a plan for another kind of walk (wide or not) or another reach plans afresh", function()
	local cfg = newCfg()
	local memo = kept(cfg)
	eq(PlanMemo.lookup(memo, cfg, query(START, GOAL, true)), nil, "a walk with manners plans a wider retry")
	eq(PlanMemo.lookup(memo, cfg, query(START, GOAL, false, 3)), nil, "a plan ends within its walk's reach")
end)

test("another cfg (the narrow agent's) never reads a plan found for this one", function()
	local cfg, narrow = newCfg(), newCfg()
	local memo, q = kept(cfg)
	eq(PlanMemo.lookup(memo, narrow, q), nil, "narrow cfg")
	eq(PlanMemo.lookup(memo, cfg, q) ~= nil, true, "own cfg")
end)

-- ---------------------------------------------------------------- dropping
test("a plan that was read and then re-planned or got stuck is dropped; one that arrived stays", function()
	for _, outcome in { Outcome.Replanned, Outcome.Stuck } do
		local cfg = newCfg()
		local memo, q = kept(cfg)
		PlanMemo.settle(memo, cfg, q, { points = ROUTE, read = true, plans = 1 }, outcome)
		eq(PlanMemo.lookup(memo, cfg, q), nil, outcome)
		eq(PlanMemo.size(memo), 0, "count after " .. outcome)
	end
	local cfg = newCfg()
	local memo, q = kept(cfg)
	PlanMemo.settle(memo, cfg, q, { points = ROUTE, read = true, plans = 1 }, Outcome.Arrived)
	PlanMemo.settle(memo, cfg, q, { points = ROUTE, read = true, plans = 1 }, Outcome.Other)
	eq(PlanMemo.lookup(memo, cfg, q) ~= nil, true, "kept")
end)

test("dropping a plan another goal in the cell owns leaves it", function()
	local cfg = newCfg()
	local memo = kept(cfg)
	PlanMemo.retire(memo, cfg, query(START, pt(GOAL.X + 0.01, GOAL.Y, GOAL.Z)))
	eq(PlanMemo.size(memo), 1, "still kept")
end)

test("clear drops every plan (a new Building's navmesh)", function()
	local cfg = newCfg()
	local memo, q = kept(cfg)
	PlanMemo.clear(memo)
	eq(PlanMemo.size(memo), 0, "size")
	eq(PlanMemo.lookup(memo, cfg, q), nil, "lookup")
end)

-- ---------------------------------------------------------------- bounds
test("one plan is kept per goal cell, so the memo cannot grow past the floor's cells", function()
	local cfg = newCfg()
	local memo = PlanMemo.new()
	for i = 1, 50 do
		local goal = pt(GOAL.X + i * 0.01, GOAL.Y, GOAL.Z)
		PlanMemo.settle(memo, cfg, query(START, goal), { points = ROUTE, read = false, plans = 1 }, Outcome.Arrived)
	end
	eq(PlanMemo.size(memo), 1, "one goal cell")
	PlanMemo.settle(
		memo,
		cfg,
		query(START, pt(GOAL.X, GOAL.Y + cfg.VoxelSize, GOAL.Z)),
		{ points = ROUTE, read = false, plans = 1 },
		Outcome.Arrived
	)
	eq(PlanMemo.size(memo), 2, "the floor above is its own cell")
end)

test("a walk without the memo opt never uses the memo (club, stadium, street walks)", function()
	eq(PlanMemo.memoable(false, true, false), false, "no opt")
	eq(PlanMemo.memoable(true, true, false), true, "house walk, planned")
	eq(PlanMemo.memoable(true, false, false), false, "kept-path, direct or legacy walk")
	eq(PlanMemo.memoable(true, true, true), false, "formation member")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
