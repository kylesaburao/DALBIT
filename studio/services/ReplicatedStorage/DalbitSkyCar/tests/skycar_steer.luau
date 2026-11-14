--!strict
-- Offline tests for a fleet car steering round a player's car (ReplicatedStorage.DalbitSkyCar.SkyCarSteer; brief 69
-- item 17), with the real Kit.SkyCar. They catch: a car that does not pass a player's car in its way by
-- SteerRound.PassClear, or steers for one out of reach, behind it or far above; a pass that clears one car into
-- another; one that flips sides mid-pass, dives under SteerRound.PassFloor or goes past SteerRound.PassMost; one that
-- stays off its route once the way is clear; an offset or its speed that jumps when an ease replaces another (a jolt
-- for the riders); an ease from an earlier flight applied to this one; a retarget for a change under
-- SteerRound.EaseSettle, or a return to the route held back by it; and, over a whole flight steered as the server does
-- it, any offset in the lift, the descent or at touchdown. Kit comes in as source text with the stubs' host
-- (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_steer.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarSteer = require("../SkyCarSteer")
local SkyCarTypes = require("../SkyCarTypes")

type Config = SkyCarTypes.Config
type Ease = SkyCarSteer.Ease
type Sample = SkyCarSteer.Sample
type Other = SkyCarSteer.Other

local C: Config = Kit.SkyCar
local S = C.SteerRound
-- the tests' own tolerance for a float's last bits
local EPS = 1e-6
-- the test's fine time step for continuity
local DT = 1 / 240
-- a cruise height over the nearer pad, well above Floor plus Most (test data)
local CRUISE = 300
-- a flight's server clock start (any serves)
local START = 1000

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %.17g, got %.17g", what, expected, actual), 2)
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local COUNT = math.floor(S.LookAhead / S.LookStep) + 1
-- the planned route ahead: level at y, height over its pad h, along +x at speed v from x0
local function route(x0: number, y: number, h: number, v: number): { Sample }
	local out = {}
	for k = 1, COUNT do
		out[k] = { x = x0 + v * (k - 1) * S.LookStep, y = y, z = 0, height = h }
	end
	return out
end
local function other(x: number, y: number, z: number, vx: number?): Other
	return { x = x, y = y, z = z, vx = vx or 0, vy = 0, vz = 0 }
end

-- ---------------------------------------------------------------- the decision
test("a player's car in the way is passed by Clear, the nearer side", function()
	local samples = route(0, 500, CRUISE, 10)
	-- slightly below the route: it passes over
	local t = SkyCarSteer.target(samples, COUNT, { other(30, 495, 0) }, 0, C)
	near(t, 495 + S.PassClear - 500, "over a car just below")
	-- slightly above: it passes under
	t = SkyCarSteer.target(samples, COUNT, { other(30, 505, 0) }, 0, C)
	near(t, 505 - S.PassClear - 500, "under a car just above")
	-- a car met later in the window, moving along: still seen
	t = SkyCarSteer.target(samples, COUNT, { other(-200, 500, 0, 10 + 200 / S.LookAhead) }, 0, C)
	check(t ~= 0, "a car closing from behind is seen ahead")
end)

test("nothing in the way rejoins the route", function()
	local samples = route(0, 500, CRUISE, 10)
	near(SkyCarSteer.target(samples, COUNT, {}, 10, C), 0, "no player car")
	near(SkyCarSteer.target(samples, COUNT, { other(30, 500, S.PassReach + 1) }, 10, C), 0, "out of reach flat")
	near(SkyCarSteer.target(samples, COUNT, { other(30, 500 + S.PassClear + 1, 0) }, 10, C), 0, "well above")
end)

test("the side held is kept, a dive under Floor goes over, Most caps it", function()
	local samples = route(0, 500, CRUISE, 10)
	-- just above the route, but already passing over: keeps over
	local t = SkyCarSteer.target(samples, COUNT, { other(30, 505, 0) }, 1, C)
	near(t, 505 + S.PassClear - 500, "keeps over")
	-- just below, already passing under: keeps under
	t = SkyCarSteer.target(samples, COUNT, { other(30, 495, 0) }, -1, C)
	near(t, 495 - S.PassClear - 500, "keeps under")
	-- low over its pad: under would fall below Floor, so it goes over
	local low = route(0, 500, S.PassFloor + 1, 10)
	t = SkyCarSteer.target(low, COUNT, { other(30, 505, 0) }, 0, C)
	check(t > 0, "goes over rather than under Floor")
	-- two cars stacked: the pass is capped at Most
	t = SkyCarSteer.target(samples, COUNT, { other(30, 500 + S.PassClear - 1, 0), other(30, 499, 0) }, 1, C)
	check(t <= S.PassMost + EPS, "capped at Most")
end)

test("a pass clears every car in the way, not just the one on the route", function()
	local samples = route(0, 500, CRUISE, 10)
	-- one just below the route, one above where passing over the first would meet it
	local cars = { other(30, 495, 0), other(30, 500 + S.PassClear + 5, 0) }
	local t = SkyCarSteer.target(samples, COUNT, cars, 0, C)
	for i, o in cars do
		check(math.abs(500 + t - o.y) >= S.PassClear - EPS, "car " .. i .. " passed by " .. math.abs(500 + t - o.y))
	end
	check(math.abs(t) <= S.PassMost + EPS, "within Most")
end)

-- ---------------------------------------------------------------- the ease
test("an ease replacing another keeps the offset and its speed continuous", function()
	local cur, prev = nil :: Ease?, nil :: Ease?
	local targets = { 30, -20, 0, 35, 33, 0 }
	local now = START + C.LiftTime
	local maxStep = 0
	for _, target in targets do
		local e = SkyCarSteer.next(cur, prev, START, now, target, C)
		if e ~= nil then
			prev, cur = cur, e
		end
		-- each decision half an ease after the last, so eases replace each other mid-way
		local stop = now + S.PassEase / 2
		local p0, r0 = SkyCarSteer.offset(cur, prev, START, now, C)
		local t = now
		while t < stop do
			t += DT
			local p1, r1 = SkyCarSteer.offset(cur, prev, START, t, C)
			-- the offset moves by its rate, and the rate changes smoothly: no jump in either
			check(math.abs(p1 - p0) <= math.max(math.abs(r0), math.abs(r1)) * DT + 1e-3, "offset jumped")
			maxStep = math.max(maxStep, math.abs(r1 - r0))
			p0, r0 = p1, r1
		end
		now = stop
	end
	check(maxStep < 1, string.format("the rate jumped by %.3g studs/s in one step", maxStep))
	local final = SkyCarSteer.offset(cur, prev, START, now + S.PassEase + S.EaseLead, C)
	near(final, 0, "rejoined")
end)

test("an ease from an earlier flight is none", function()
	local old: Ease = { at = START - 1, from = 0, rate = 0, to = 30 }
	near(SkyCarSteer.offset(old, nil, START, START + 5, C), 0, "the last flight's ease")
	near(SkyCarSteer.offset(nil, nil, START, START + 5, C), 0, "no ease")
end)

test("Settle holds back small changes, never a return to the route", function()
	local e = SkyCarSteer.next(nil, nil, START, START, 30, C)
	check(e ~= nil, "a first ease goes out")
	local cur = e :: Ease
	check(SkyCarSteer.next(cur, nil, START, START + 1, 30 + S.EaseSettle / 2, C) == nil, "a small change is held")
	local back: Ease = { at = START, from = 0, rate = 0, to = S.EaseSettle / 2 }
	local r = SkyCarSteer.next(back, nil, START, START + S.PassEase, 0, C)
	if r == nil then
		error("a return to the route goes out however small")
	end
	near(r.to, 0, "back to the route")
	near(r.from, S.EaseSettle / 2, "from where the curve stands")
end)

test("over a whole flight steered as the server does, the lift and descent are on the route", function()
	local duration = C.FlightTime
	-- a player's car parked on the route's line for the whole flight
	local others = { other(0, 500, 0) }
	local cur, prev = nil :: Ease?, nil :: Ease?
	local due = START
	local t = START
	local steered = false
	while t <= START + duration do
		local since = t - START
		if t >= due then
			due = t + S.LookEvery
			local held = if cur ~= nil then cur.to else 0
			local want = 0
			if SkyCarSteer.allowed(since, duration, C) then
				want = SkyCarSteer.target(route(0, 500, CRUISE, 0), COUNT, others, held, C)
			end
			local e = SkyCarSteer.next(cur, prev, START, t, want, C)
			if e ~= nil then
				prev, cur = cur, e
			end
		end
		local off = SkyCarSteer.offset(cur, prev, START, t, C)
		steered = steered or math.abs(off) > S.PassClear / 2
		if since < C.LiftTime or since >= duration - C.DescentTime then
			near(off, 0, string.format("offset at %.2f s", since))
		end
		t += 1 / 60
	end
	check(steered, "it steered in the glide")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_steer: " .. table.concat(failed, ", "))
end
