--!strict
-- Offline tests for a venue's crowd (the pure modules studio/club/CrowdLevel.luau, studio/club/CrowdFlow.luau and
-- studio/club/FloorSpots.luau) on a synthetic stadium: the levels' counts, an unset or unknown level, the flow ramping
-- up and down without overshooting or going negative, a hitch and a clock going back, the keyed entrances, the nearest
-- exits, and the ring's spots (none in a box, the platform or past the rim, enough for the full level, a fixed order).
-- Run from the repo root:
--     luau studio/club/tests/crowdflow.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own (the venue fields' shapes, not Kit's numbers), so the expectations don't move when Kit is tuned.
local CrowdLevel = require("../CrowdLevel")
local CrowdFlow = require("../CrowdFlow")
local FloorSpots = require("../FloorSpots")
local KeyedRandom = require("../client/Show/KeyedRandom")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

type Point = { x: number, y: number, z: number }

local function pt(x: number, y: number, z: number): Point
	return { x = x, y = y, z = z }
end

-- the synthetic stadium: a ring floor round a platform, 8 compound boxes (8 x 10 m, about 27 x 33 studs) spread round
-- it, 4 entrances and 12 exits past its rim
local LEVELS = { Off = "off", Low = "low", Night = "night", Full = "full" }
local COUNTS = { Low = 60, Night = 90, Full = 120 }
local SPACING, INSET = 4, 2
local BOX_W, BOX_D, BOX_R = 27, 33, 120
local BOXES = 8
local RIM_R = 230
local ENTRANCES, EXITS = 4, 12

local function around(n: number, r: number, z: number): { Point }
	local out = {}
	for k = 0, n - 1 do
		local a = k * 2 * math.pi / n
		table.insert(out, pt(r * math.cos(a), r * math.sin(a), z))
	end
	return out
end

local exclusions = {}
for _, c in around(BOXES, BOX_R, 0) do
	table.insert(
		exclusions,
		{ min = pt(c.x - BOX_W / 2, c.y - BOX_D / 2, 0), max = pt(c.x + BOX_W / 2, c.y + BOX_D / 2, 0) }
	)
end
local FLOOR = { Centre = pt(0, 0, 0), InnerR = 25, OuterR = 223, Z = 0, Exclusions = exclusions }
local ENTRANCE_POINTS = around(ENTRANCES, RIM_R, 0)
local EXIT_POINTS = around(EXITS, RIM_R, 0)

test("levels map to their counts", function()
	eq(CrowdLevel.target(LEVELS.Off, COUNTS, LEVELS), 0, "off")
	eq(CrowdLevel.target(LEVELS.Low, COUNTS, LEVELS), COUNTS.Low, "low")
	eq(CrowdLevel.target(LEVELS.Night, COUNTS, LEVELS), COUNTS.Night, "night")
	eq(CrowdLevel.target(LEVELS.Full, COUNTS, LEVELS), COUNTS.Full, "full")
	local _, reason = CrowdLevel.target(LEVELS.Full, COUNTS, LEVELS)
	eq(reason, nil, "a known level's reason")
end)

test("an unset level is low with a reason", function()
	local n, reason = CrowdLevel.target(nil, COUNTS, LEVELS)
	eq(n, COUNTS.Low, "unset")
	eq(reason, CrowdLevel.Reason.Unset, "unset's reason")
end)

test("an unknown level is low with a reason", function()
	local n, reason = CrowdLevel.target("not-a-level", COUNTS, LEVELS)
	eq(n, COUNTS.Low, "unknown")
	eq(reason, CrowdLevel.Reason.Unknown, "unknown's reason")
end)

local PARAMS = { ArriveRate = 3, LeaveRate = 5 }
local DT = 0.1

-- steps flow from present toward target every DT for up to seconds, checking each step; returns the count and when
-- it reached target (nil when it never did)
local function run(
	flow: CrowdFlow.Flow,
	t0: number,
	present: number,
	target: number,
	seconds: number
): (number, number?)
	local t = t0
	for _ = 1, math.ceil(seconds / DT) do
		local d = flow:step(t, present, target)
		check(d.arrive >= 0 and d.leave >= 0, "a negative delta")
		check(d.arrive == 0 or d.leave == 0, "arrive and leave together")
		if present <= target then
			check(d.arrive <= target - present, "arrivals past the target")
			eq(d.leave, 0, "leavers under the target")
		else
			check(d.leave <= present - target, "leavers past the target")
			eq(d.arrive, 0, "arrivals over the target")
		end
		present += d.arrive - d.leave
		check(present >= 0, "a negative count")
		if present == target then
			return present, t - t0
		end
		t += DT
	end
	return present, nil
end

test("the flow ramps up to the target at its rate", function()
	local flow = CrowdFlow.new(PARAMS)
	local n, took = run(flow, 0, 0, COUNTS.Full, 120)
	eq(n, COUNTS.Full, "the count")
	check(took ~= nil, "never reached the target")
	local t = took :: number
	local least = COUNTS.Full / PARAMS.ArriveRate
	check(t >= least - DT * 2, string.format("ramped in %.1f s, faster than %.1f s", t, least))
	check(t <= least + 2, string.format("ramped in %.1f s, slower than %.1f s", t, least))
end)

test("the flow ramps down to off and never goes negative", function()
	local flow = CrowdFlow.new(PARAMS)
	local n, took = run(flow, 0, COUNTS.Full, 0, 120)
	eq(n, 0, "the count")
	check(took ~= nil, "never reached 0")
	check((took :: number) >= COUNTS.Full / PARAMS.LeaveRate - DT * 2, "ramped down faster than the rate")
end)

test("a level change mid-ramp turns round", function()
	local flow = CrowdFlow.new(PARAMS)
	local n = run(flow, 0, 0, COUNTS.Full, 10)
	check(n > 0 and n < COUNTS.Full, "the ramp should be part way")
	local m = run(flow, 10, n, COUNTS.Low, 60)
	eq(m, COUNTS.Low, "the new target")
end)

test("the first step only starts the clock", function()
	local flow = CrowdFlow.new(PARAMS)
	local d = flow:step(100, 0, COUNTS.Full)
	eq(d.arrive, 0, "the first step's arrivals")
	eq(d.leave, 0, "the first step's leavers")
end)

test("a held count banks nothing", function()
	local flow = CrowdFlow.new(PARAMS)
	flow:step(0, COUNTS.Low, COUNTS.Low)
	flow:step(60, COUNTS.Low, COUNTS.Low)
	local d = flow:step(60 + DT, COUNTS.Low, COUNTS.Full)
	eq(d.arrive, 0, "arrivals from banked time")
end)

test("a hitch spawns at most a second's worth, and time going back none", function()
	local flow = CrowdFlow.new(PARAMS)
	flow:step(0, 0, COUNTS.Full)
	local d = flow:step(30, 0, COUNTS.Full)
	eq(d.arrive, PARAMS.ArriveRate, "a hitch's arrivals")
	local back = flow:step(10, d.arrive, COUNTS.Full)
	eq(back.arrive, 0, "arrivals with time going back")
end)

test("a target of zero or less and a fractional target", function()
	local flow = CrowdFlow.new(PARAMS)
	flow:step(0, 2, -5)
	local d = flow:step(1, 2, -5)
	eq(d.leave, 2, "leavers to a negative target")
	local f = CrowdFlow.new(PARAMS)
	f:step(0, 0, 1.5)
	eq(f:step(1, 0, 1.5).arrive, 1, "arrivals to a fractional target")
end)

test("entrances are a stable keyed choice over all of them", function()
	local seen = {}
	for i = 1, 200 do
		local p, index = CrowdFlow.pickEntrance(ENTRANCE_POINTS, i, 7, KeyedRandom.unit)
		check(p ~= nil and index ~= nil, "no entrance")
		eq(p, ENTRANCE_POINTS[index :: number], "the point and its index")
		local again = select(2, CrowdFlow.pickEntrance(ENTRANCE_POINTS, i, 7, KeyedRandom.unit))
		eq(again, index, "the same arrival's entrance")
		seen[index :: number] = true
	end
	for k = 1, ENTRANCES do
		check(seen[k] == true, "entrance " .. k .. " never chosen")
	end
	local differs = false
	for i = 1, 50 do
		local a = select(2, CrowdFlow.pickEntrance(ENTRANCE_POINTS, i, 7, KeyedRandom.unit))
		local b = select(2, CrowdFlow.pickEntrance(ENTRANCE_POINTS, i, 8, KeyedRandom.unit))
		differs = differs or a ~= b
	end
	check(differs, "the seed changes nothing")
	eq(CrowdFlow.pickEntrance({}, 1, 7, KeyedRandom.unit), nil, "no entrances")
end)

test("exits are the nearest, ties to the lower index", function()
	for k, e in EXIT_POINTS do
		local from = pt(e.x * 0.5, e.y * 0.5, 0)
		local p, index = CrowdFlow.pickExit(EXIT_POINTS, from)
		eq(index, k, "the exit nearest exit " .. k .. "'s side")
		eq(p, e, "its point")
	end
	local _, tie = CrowdFlow.pickExit({ pt(10, 0, 0), pt(-10, 0, 0) }, pt(0, 0, 0))
	eq(tie, 1, "a tie")
	eq(CrowdFlow.pickExit({}, pt(0, 0, 0)), nil, "no exits")
end)

local spots = FloorSpots.ring(FLOOR, SPACING, INSET)

test("the ring's spots stay on the floor and out of the boxes", function()
	check(#spots > 0, "no spots")
	for n, s in spots do
		local r = math.sqrt(s.x * s.x + s.y * s.y)
		check(r >= FLOOR.InnerR + INSET, "spot " .. n .. " on the platform")
		check(r <= FLOOR.OuterR - INSET, "spot " .. n .. " past the rim")
		eq(s.z, FLOOR.Z, "spot " .. n .. "'s height")
		for b, box in exclusions do
			local inside = s.x >= box.min.x - INSET
				and s.x <= box.max.x + INSET
				and s.y >= box.min.y - INSET
				and s.y <= box.max.y + INSET
			check(not inside, "spot " .. n .. " in box " .. b)
		end
	end
end)

test("the boxes cut spots out", function()
	local open =
		FloorSpots.ring({ Centre = FLOOR.Centre, InnerR = 25, OuterR = 223, Z = 0, Exclusions = {} }, SPACING, INSET)
	check(#open > #spots, "the boxes removed nothing")
end)

test("the ring holds the full level", function()
	check(#spots >= COUNTS.Full, string.format("%d spots for %d dancers", #spots, COUNTS.Full))
end)

test("the ring's order is nearest first, then by angle, and fixed", function()
	local function key(s: Point): (number, number)
		return s.x * s.x + s.y * s.y, math.atan2(s.y, s.x) % (2 * math.pi)
	end
	for n = 2, #spots do
		local r0, a0 = key(spots[n - 1])
		local r1, a1 = key(spots[n])
		check(r0 < r1 or (r0 == r1 and a0 < a1), "spots " .. (n - 1) .. " and " .. n .. " out of order")
	end
	local again = FloorSpots.ring(FLOOR, SPACING, INSET)
	eq(#again, #spots, "the count again")
	for n, s in spots do
		check(again[n].x == s.x and again[n].y == s.y, "spot " .. n .. " moved")
	end
end)

test("an offset centre shifts every spot", function()
	local moved =
		FloorSpots.ring({ Centre = pt(100, -50, 0), InnerR = 25, OuterR = 60, Z = 9, Exclusions = {} }, SPACING, INSET)
	check(#moved > 0, "no spots")
	for n, s in moved do
		local r = math.sqrt((s.x - 100) ^ 2 + (s.y + 50) ^ 2)
		check(r >= 25 + INSET and r <= 60 - INSET, "spot " .. n .. " off the shifted ring")
		eq(s.z, 9, "spot " .. n .. "'s height")
	end
end)

test("no room or no spacing gives no spots", function()
	eq(
		#FloorSpots.ring({ Centre = pt(0, 0, 0), InnerR = 10, OuterR = 12, Z = 0, Exclusions = {} }, SPACING, INSET),
		0,
		"no room"
	)
	eq(#FloorSpots.ring(FLOOR, 0, INSET), 0, "no spacing")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("crowdflow: " .. table.concat(failed, ", "))
end
