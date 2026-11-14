--!strict
-- Offline tests for the player-flown sky car's flight (ReplicatedStorage.DalbitSkyCar.SkyCarFlight; brief 69) with the
-- real Kit.SkyCar.Flight, flying a stand-in car whose drive meets the step's targets exactly. They catch: a cruise off
-- the fleet's speed or not along the pilot's forward; a boost that doesn't roughly double it; a hands-off car that
-- keeps drifting, loses its height or doesn't bob; a car that crosses the edge or the ceiling, stops without the
-- TURN BACK flag, or is slowed flying back in or down from the ceiling; a gust low down, in dry weather or missing up
-- high in rain; a hit that keeps its speed, sends no bounce, gives no jolt or jolts twice in the gap, or a street
-- car that can't push a still car; a hover at the landing line that touches down again and again; an exit allowed
-- high up or refused low; a bench sign that doesn't flip the forward, the pitch and the roll while keeping the turn's
-- way; a lean away from the turn; flew and touchdown edges that miss or repeat, a landing that strikes the ground,
-- and a rooftop read from the street; the cruise and limits derivations; the low and stopped classification a
-- passenger's HUD shares; and the deck's edge (item 68): a car that won't land on open deck, comes to rest on a rail,
-- touches down with a leg over a slope or past the edge, doesn't ease toward open deck, overrides the pilot's stick,
-- holds on after all its legs are over deck, or moves a resting car or a hands-off hover by itself; and the belly
-- (item 69): a car that rests on a rail straddled between its legs, along the hull or across it, or touches down with
-- that rail still under its footprint. The stand-in car rests on whatever lies under its whole footprint, so a rail
-- under the belly that the rays miss shows as a car held off the deck. Kit comes in as source text with the
-- stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_flight.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarFlight = require("../SkyCarFlight")

type Out = SkyCarFlight.Out
type State = SkyCarFlight.State
type Input = SkyCarFlight.Input
type Car = SkyCarFlight.Car
type Env = SkyCarFlight.Env

local F: SkyCarFlight.Config = Kit.SkyCar.Flight
-- the test's own cruise speed: any fleet speed serves, the step scales by it
local CRUISE = 30
local DT = 1 / 60
-- the tests' tolerances: a float's rounding, and a share of a speed
local EPS = 1e-9
local SHARE = 0.02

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
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- the stand-in car
-- the surface under a world (x, z): its height (-math.huge for none) and whether it is flat
type Surface = (x: number, z: number) -> (number, boolean)
type Sim = {
	state: State,
	out: Out,
	input: Input,
	car: Car,
	env: Env,
	yaw: number,
	surface: Surface,
}

-- the stand-in car's leg pads, their flat offsets from Root in Root's frame (any car's four corners serve)
local LEG_X, LEG_Z = 2, 4
local LEGS = { { -LEG_X, -LEG_Z }, { LEG_X, -LEG_Z }, { -LEG_X, LEG_Z }, { LEG_X, LEG_Z } }
-- its hull, longer than the legs' spread along Z, and its belly points: the centre and each end along Z
local HULL_Z = 6
local BELLY = { { 0, 0 }, { 0, -HULL_Z }, { 0, HULL_Z } }
-- the footprint's sample spacing where the stand-in car comes to rest: finer than the thinnest surface laid down
local FOOT_STEP = 0.1

-- the surface under Root and each leg into the car: the probes the glue reads
local function sense(s: Sim)
	local c = s.car
	local cy = s.surface(c.pos.x, c.pos.z)
	c.height = math.min(c.pos.y - cy, Kit.SkyCar.Flight.HeightProbe)
	local cos, sin = math.cos(s.yaw), math.sin(s.yaw)
	for i, at in LEGS do
		local leg = c.legs[i]
		leg.x, leg.z = at[1] * cos + at[2] * sin, -at[1] * sin + at[2] * cos
		leg.y, leg.flat = s.surface(c.pos.x + leg.x, c.pos.z + leg.z)
	end
	for i, at in BELLY do
		local b = c.belly[i]
		b.x, b.z = at[1] * cos + at[2] * sin, -at[1] * sin + at[2] * cos
		b.y = s.surface(c.pos.x + b.x, c.pos.z + b.z)
	end
end

-- the highest surface under the car's whole footprint (the legs' span across, the hull's along): where the stand-in
-- car comes to rest
local function restY(s: Sim): number
	local c = s.car
	local cos, sin = math.cos(s.yaw), math.sin(s.yaw)
	local top = -math.huge
	for i = 0, math.ceil(2 * LEG_X / FOOT_STEP) do
		local u = math.min(-LEG_X + i * FOOT_STEP, LEG_X)
		for j = 0, math.ceil(2 * HULL_Z / FOOT_STEP) do
			local w = math.min(-HULL_Z + j * FOOT_STEP, HULL_Z)
			local y = s.surface(c.pos.x + u * cos + w * sin, c.pos.z - u * sin + w * cos)
			top = math.max(top, y)
		end
	end
	return top
end

local function sim(y: number, ground: number): Sim
	local legs, belly = {}, {}
	for _ = 1, #LEGS do
		table.insert(legs, { x = 0, z = 0, y = 0, flat = true })
	end
	for _ = 1, #BELLY do
		table.insert(belly, { x = 0, z = 0, y = 0 })
	end
	local s: Sim = {
		state = SkyCarFlight.new(),
		out = SkyCarFlight.newOut(),
		input = { move = 0, turn = 0, up = false, down = false, boost = false },
		car = {
			pos = { x = 0, y = y, z = 0 },
			vel = { x = 0, y = 0, z = 0 },
			look = { x = 0, y = 0, z = -1 },
			sign = 1,
			height = y - ground,
			hit = nil,
			legs = legs,
			belly = belly,
		},
		env = { cruise = CRUISE, weather = 0, limits = nil, street = nil, now = 0 },
		yaw = 0,
		surface = function(_x: number, _z: number): (number, boolean)
			return ground, true
		end,
	}
	sense(s)
	return s
end

-- one step: the drive meets the targets, the car moves and turns, the ground stops it
local function tick(s: Sim)
	SkyCarFlight.step(s.state, s.input, s.car, s.env, F, DT, s.out)
	local c, v = s.car, s.out.vel
	c.vel.x, c.vel.y, c.vel.z = v.x, v.y, v.z
	c.pos.x += v.x * DT
	c.pos.y += v.y * DT
	c.pos.z += v.z * DT
	local rest = restY(s)
	if c.pos.y < rest then
		c.pos.y = rest
		c.vel.y = 0
	end
	s.yaw += s.out.yawRate * DT
	c.look.x, c.look.z = -math.sin(s.yaw), -math.cos(s.yaw)
	s.env.now += DT
	sense(s)
end

local function run(s: Sim, seconds: number)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		tick(s)
	end
end

local function flatSpeed(s: Sim): number
	return math.sqrt(s.car.vel.x ^ 2 + s.car.vel.z ^ 2)
end

-- ---------------------------------------------------------------- tests

test("cruise reaches the fleet's speed along the pilot's forward", function()
	local s = sim(500, 0)
	s.input.move = 1
	run(s, 10)
	check(math.abs(flatSpeed(s) - CRUISE) < CRUISE * SHARE, "speed " .. flatSpeed(s))
	check(s.car.vel.z < 0 and math.abs(s.car.vel.x) < EPS, "not along -Z, Root's look")
end)

test("boost roughly doubles the cruise", function()
	local s = sim(500, 0)
	s.input.move, s.input.boost = 1, true
	run(s, 15)
	check(math.abs(flatSpeed(s) - CRUISE * F.Boost) < CRUISE * SHARE, "speed " .. flatSpeed(s))
end)

test("hands off it slows to a stop and holds its height, bobbing gently", function()
	local s = sim(500, 0)
	s.input.move, s.input.up = 1, true
	run(s, 5)
	s.input.move, s.input.up = 0, false
	run(s, 6)
	local held = s.car.pos.y
	check(flatSpeed(s) < F.StillSpeed, "still drifting " .. flatSpeed(s))
	local lo, hi = math.huge, -math.huge
	for _ = 1, math.floor(F.BobPeriod * 2 / DT) do
		tick(s)
		lo, hi = math.min(lo, s.car.pos.y), math.max(hi, s.car.pos.y)
	end
	check(hi - lo > F.BobHeight * 0.5, "no bob: " .. (hi - lo))
	check(hi - lo < F.BobHeight * 3, "more than a gentle bob: " .. (hi - lo))
	check(math.abs((hi + lo) / 2 - held) < F.BobHeight * 2, "the held height drifted")
	check(s.out.stopped, "a bobbing hover reads as moving")
end)

local LIMITS: SkyCarFlight.Limits = { ceiling = 900, minX = -1000, maxX = 1000, minZ = -1000, maxZ = 1000 }

test("an edge eases the car to a stop with the TURN BACK flag", function()
	local s = sim(500, 0)
	s.env.limits = LIMITS
	s.car.pos.z = -800
	s.input.move, s.input.boost = 1, true
	local flagged = false
	run(s, 30)
	flagged = s.out.limit
	check(s.car.pos.z > LIMITS.minZ, "crossed the edge: " .. s.car.pos.z)
	check(flatSpeed(s) < F.StillSpeed, "not stopped at the edge: " .. flatSpeed(s))
	check(flagged, "no limit flag while pushing at the edge")
	-- turning back: the reverse stick is never slowed
	s.input.move = -1
	tick(s)
	check(s.car.vel.z > 0, "not flying back in")
	check(not s.out.limit, "the flag stays up flying back in")
end)

test("the ceiling eases a climb to a stop, and descending from it is unimpeded", function()
	local s = sim(LIMITS.ceiling - 200, 0)
	s.env.limits = LIMITS
	s.input.up = true
	run(s, 40)
	check(s.car.pos.y < LIMITS.ceiling, "crossed the ceiling")
	check(math.abs(s.car.vel.y) < F.StillSpeed, "still climbing at the ceiling")
	check(s.out.limit, "no flag at the ceiling")
	s.input.up, s.input.down = false, true
	run(s, F.Climb / F.ClimbAccel + 0.1)
	check(math.abs(s.car.vel.y + F.Climb) < EPS, "the descent is slowed: " .. s.car.vel.y)
	check(not s.out.limit, "the flag stays up descending")
end)

test("past a limit the car is drawn back in", function()
	local s = sim(500, 0)
	s.env.limits = LIMITS
	s.car.pos.x = LIMITS.maxX + 10
	tick(s)
	check(s.out.vel.x < 0, "not drawn back")
end)

-- the most sideways (x) speed over a few gust periods, hovering still at y over ground 0
local function gustAt(y: number, weather: number): number
	local s = sim(y, 0)
	s.env.weather = weather
	local most = 0
	for _ = 1, math.floor(F.GustPeriod * 3 / DT) do
		tick(s)
		most = math.max(most, math.abs(s.out.vel.x))
	end
	return most
end

test("gusts only up high and in rain", function()
	check(gustAt(F.GustFull + 100, 1) > F.GustSpeed * 0.5, "no gust up high in rain")
	check(gustAt(F.GustFrom * 0.5, 1) < EPS, "a gust low down")
	check(gustAt(F.GustFull + 100, 0) < EPS, "a gust in dry weather")
end)

test("a hit slows the car, bounces it back and jolts once", function()
	local s = sim(500, 0)
	s.input.move = 1
	run(s, 10)
	-- a wall stops it dead
	s.car.vel.x, s.car.vel.y, s.car.vel.z = 0, 0, 0
	SkyCarFlight.step(s.state, s.input, s.car, s.env, F, DT, s.out)
	check(s.out.jolt, "no jolt")
	check(s.out.vel.z > 0, "no bounce back out of the wall")
	check(math.abs(s.state.h.z) <= CRUISE * F.BumpSlow + EPS, "kept its speed into the wall")
	s.env.now += DT
	s.car.vel.z = -CRUISE
	SkyCarFlight.step(s.state, s.input, s.car, s.env, F, DT, s.out)
	s.env.now += DT
	s.car.vel.z = 0
	SkyCarFlight.step(s.state, s.input, s.car, s.env, F, DT, s.out)
	check(not s.out.jolt, "jolted twice within BumpGap")
	-- the glue's own contact (a street car)
	s.env.now += F.BumpGap
	s.car.hit = { x = 1, y = 0, z = 0 }
	s.car.vel.x = -CRUISE
	SkyCarFlight.step(s.state, s.input, s.car, s.env, F, DT, s.out)
	check(s.out.jolt, "no jolt from the glue's contact")
	check(s.state.bounce.x > 0, "no bounce along the contact's normal")
end)

test("a street car pushes a still car aside", function()
	local s = sim(0, 0)
	tick(s)
	s.car.hit = { x = 0, y = 0, z = 1 }
	tick(s)
	check(s.out.jolt, "no jolt from a street car at rest")
	check(s.out.vel.z > 0, "not pushed aside")
end)

test("a hands-off hover at the landing line touches down once", function()
	local s = sim(F.LandHeight * 0.8, 0)
	local downs = 0
	for _ = 1, math.floor(F.BobPeriod * 4 / DT) do
		tick(s)
		downs += if s.out.touchdown then 1 else 0
	end
	check(downs <= 1, "touchdown fired " .. downs .. " times")
end)

test("stepping out only when low", function()
	local s = sim(F.ExitDrop * 0.5, 0)
	tick(s)
	check(s.out.low, "refused low")
	local t = sim(F.ExitDrop * 4, 0)
	tick(t)
	check(not t.out.low, "allowed high up")
end)

test("the bench sign flips the forward, the pitch and the roll, not the turn's way", function()
	local a, b = sim(500, 0), sim(500, 0)
	b.car.sign = -1
	for _, s in { a, b } do
		s.input.move, s.input.turn = 1, 1
	end
	run(a, 1)
	run(b, 1)
	check(a.car.vel.z < 0 and b.car.vel.z > 0, "the forward did not flip")
	check(a.out.yawRate < 0 and math.abs(a.out.yawRate - b.out.yawRate) < EPS, "the turn's way changed")
	check(math.abs(a.out.roll + b.out.roll) < EPS and a.out.roll ~= 0, "the roll did not flip")
	check(math.abs(a.out.pitch + b.out.pitch) < EPS and a.out.pitch ~= 0, "the pitch did not flip")
end)

test("it leans into the turn and dips its nose speeding up", function()
	local s = sim(500, 0)
	s.input.move = 1
	tick(s)
	check(s.out.pitch < 0, "the nose did not dip")
	run(s, 8)
	s.input.turn = 1
	run(s, 2)
	-- a right turn rolls right: a negative turn about Root's back (+Z)
	check(s.out.roll < 0, "leaned out of the right turn")
	check(math.abs(s.out.roll) <= math.rad(F.LeanMax) + EPS, "past LeanMax")
end)

test("flew and touchdown fire once each, and a rooftop is read over the street", function()
	local s = sim(0, 0)
	s.env.street = -F.RoofAbove * 3
	tick(s)
	check(s.out.landed, "a car on the ground reads as flying")
	s.input.up = true
	local flew = 0
	for _ = 1, 120 do
		tick(s)
		flew += if s.out.flew then 1 else 0
	end
	check(flew == 1, "flew fired " .. flew .. " times")
	s.input.up, s.input.down = false, true
	local downs, roof, jolts = 0, false, 0
	for _ = 1, 600 do
		tick(s)
		jolts += if s.out.jolt then 1 else 0
		if s.out.touchdown then
			downs += 1
			roof = s.out.roof
		end
	end
	check(downs == 1, "touchdown fired " .. downs .. " times")
	check(jolts == 0, "the landing struck the ground: no settle")
	check(roof, "a landing high over the street is not a rooftop")
	local t = sim(0, 0)
	t.env.street = 0
	t.state.landed = false
	tick(t)
	check(t.out.touchdown and not t.out.roof, "the street read as a rooftop")
end)

test("cruise is the fleet's mean glide speed; limits widen the city", function()
	check(SkyCarFlight.cruise({}, 18) == nil, "a cruise with no route")
	check(SkyCarFlight.cruise({ 500 }, 0) == nil, "a cruise with no glide time")
	check(math.abs((SkyCarFlight.cruise({ 500, 600 }, 10) :: number) - 55) < EPS, "not the mean over the glide")
	local l = SkyCarFlight.limits(
		{ { minX = 0, maxX = 10, minZ = -5, maxZ = 5 }, { minX = -20, maxX = 0, minZ = 0, maxZ = 30 } },
		{ 100, 300 },
		F
	)
	check(l ~= nil, "no limits")
	local lim = l :: SkyCarFlight.Limits
	check(lim.ceiling == 300 + F.CeilingAbove, "the ceiling")
	check(lim.minX == -20 - F.EdgeBeyond and lim.maxX == 10 + F.EdgeBeyond, "the X edge")
	check(lim.minZ == -5 - F.EdgeBeyond and lim.maxZ == 30 + F.EdgeBeyond, "the Z edge")
	check(SkyCarFlight.limits({}, { 1 }, F) == nil, "limits with no footprint")
end)

test(
	"classify's low and stopped are the one classification a passenger's HUD shares: ExitDrop and StillSpeed, edges included",
	function()
		local lowAt, stoppedAt = SkyCarFlight.classify(F.StillSpeed, F.ExitDrop, false, F)
		local lowOver, stoppedOver = SkyCarFlight.classify(F.StillSpeed + 0.01, F.ExitDrop + 0.01, false, F)
		check(lowAt and not lowOver, "low at ExitDrop")
		check(stoppedAt and not stoppedOver, "stopped at StillSpeed")
	end
)

-- ---------------------------------------------------------------- the deck's edge (item 68)

-- the deck at height 0; the house balustrade's glass guard, a strip RAIL_W wide at x = RAIL_AT, flat on top
local RAIL_H, RAIL_W = Plan.BALUSTRADE_H, 0.3
-- the descent's start over the deck: within reach of the footing, well above its floor
local START = F.SettleEase + F.HoldAbove
-- the longest a held descent may take to ease clear and touch down
local SETTLE_TIME = 20

local function railAt(at: number): Surface
	return function(x: number, _z: number): (number, boolean)
		return (if math.abs(x - at) <= RAIL_W / 2 then RAIL_H else 0), true
	end
end

-- the deck for x below edge, nothing past it
local function edgeAt(edge: number): Surface
	return function(x: number, _z: number): (number, boolean)
		if x < edge then
			return 0, true
		end
		return -math.huge, false
	end
end

-- descends with DOWN held until touchdown or SETTLE_TIME: (whether it touched down, the lowest Root came over the
-- highest surface under a leg while a leg was off the deck, and how many touchdowns fired)
local function descend(s: Sim): (boolean, number, number)
	s.input.down = true
	local lowest, downs = math.huge, 0
	for _ = 1, math.floor(SETTLE_TIME / DT) do
		tick(s)
		if s.state.floor ~= nil then
			lowest = math.min(lowest, s.car.pos.y - restY(s))
		end
		downs += if s.out.touchdown then 1 else 0
		if downs > 0 and s.out.landed then
			break
		end
	end
	return downs > 0, lowest, downs
end

test("four legs over open deck settle and touch down with no hold", function()
	local s = sim(START, 0)
	local down, lowest, downs = descend(s)
	check(down and downs == 1, "no single touchdown on open deck")
	check(lowest == math.huge, "the footing held a car whose legs were all over deck")
	check(math.abs(s.car.pos.x) < EPS and math.abs(s.car.pos.z) < EPS, "the car eased with nothing to ease from")
end)

test("a leg over the guard's rail holds the hover, eases toward the open deck, then touches down", function()
	local s = sim(START, 0)
	s.surface = railAt(LEG_X)
	sense(s)
	local down, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it came to rest on the rail: " .. lowest)
	check(s.car.pos.x < LEG_X - RAIL_W, "it eased the wrong way or not at all: x " .. s.car.pos.x)
	check(down, "it never touched down once all its legs were over deck")
	check(math.abs(s.car.pos.y) < F.LandHeight, "it touched down off the deck")
end)

test("the pilot's stick overrides the ease, and the hold stays", function()
	local s = sim(START, 0)
	s.surface = railAt(LEG_X)
	sense(s)
	-- forward along the rail with DOWN held: the hold stays, the ease never takes over the stick
	s.input.down, s.input.move = true, 1
	run(s, 3)
	check(s.state.floor ~= nil, "no hold over the rail")
	check(s.car.vel.z < 0, "the stick doesn't fly the car forward")
	check(math.abs(s.car.pos.x) < EPS, "the ease fights the stick: x " .. s.car.pos.x)
	check(not s.out.landed, "landed on the rail under the stick")
end)

test("no touchdown while a leg's surface isn't flat", function()
	local s = sim(START, 0)
	-- a slope under the +X legs at the deck's level: the normal fails, the height doesn't
	s.surface = function(x: number, _z: number): (number, boolean)
		return 0, x < LEG_X / 2
	end
	sense(s)
	local _, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it settled with a leg on a slope: " .. lowest)
	check(s.car.pos.x < 0, "it didn't ease toward the flat side")
end)

test("two legs past the deck's edge hold, then touch down once all four are over deck, hands off", function()
	-- the edge between the legs: Root over the deck, its +X legs over nothing, the car at its hold
	local s = sim(F.HoldAbove, 0)
	s.surface = edgeAt(LEG_X / 2)
	sense(s)
	s.input.down = true
	tick(s)
	check(s.state.onto and s.state.floor ~= nil, "the descent didn't latch at the hold")
	-- the pilot lets go: the latch still eases it clear and sets it down
	s.input.down = false
	local downs = 0
	for _ = 1, math.floor(SETTLE_TIME / DT) do
		tick(s)
		check(not s.out.landed or s.state.floor == nil, "landed with a leg past the edge")
		downs += if s.out.touchdown then 1 else 0
	end
	check(downs == 1, "touchdown fired " .. downs .. " times once all its legs were over deck")
	check(s.car.pos.x + LEG_X < LEG_X / 2, "a leg is still past the edge")
	-- Root itself past the edge: its own height reads nothing below, the legs over deck still lead it in
	local t = sim(START, 0)
	t.surface = edgeAt(-LEG_X / 2)
	sense(t)
	local down = descend(t)
	check(down and t.car.pos.x + LEG_X < -LEG_X / 2, "Root past the edge: no ease onto the deck and touchdown")
end)

test("a car at rest with a leg on a slope stays put, and a hands-off hover by an edge never eases by itself", function()
	-- set down where a leg stands on a slope (a summoned set-down takes any slope): no rise, no slide
	local s = sim(0, 0)
	s.surface = function(x: number, _z: number): (number, boolean)
		return 0, x < LEG_X / 2
	end
	sense(s)
	s.state.landed = true
	run(s, 3)
	check(math.abs(s.car.pos.y) < F.LandHeight and s.out.landed, "a resting car rose off its set-down spot")
	check(math.abs(s.car.pos.x) < EPS, "a resting car slid by itself")
	-- hovering hands off with two legs past the edge: the hold lifts it clear, but only DOWN starts the ease
	local t = sim(F.HoldAbove, 0)
	t.surface = edgeAt(LEG_X / 2)
	sense(t)
	run(t, 3)
	check(not t.state.onto and math.abs(t.car.pos.x) < EPS, "a hands-off hover eased by itself")
	check(not t.out.landed, "a hover with legs past the edge reads landed")
end)

-- ---------------------------------------------------------------- the belly (item 69)

-- the guard's rail across Z (a strip RAIL_W wide at z = at), the other way to railAt's
local function railAcross(at: number): Surface
	return function(_x: number, z: number): (number, boolean)
		return (if math.abs(z - at) <= RAIL_W / 2 then RAIL_H else 0), true
	end
end

test("a rail along the hull between the legs holds the hover, eases off across it, then touches down", function()
	-- all four legs over deck, the rail under every belly point
	local s = sim(START, 0)
	s.surface = railAt(0)
	sense(s)
	local down, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it came to rest on the rail: " .. lowest)
	check(down, "it never touched down off the rail")
	check(math.abs(s.car.pos.y) < F.LandHeight, "it touched down off the deck: y " .. s.car.pos.y)
	check(math.abs(s.car.pos.x) > LEG_X + RAIL_W / 2, "the rail is still between its legs: x " .. s.car.pos.x)
end)

test("a rail across the hull under its centre alone holds the hover, eases off along it, then touches down", function()
	-- the rail under the centre point only: the ends and all four legs over deck
	local s = sim(START, 0)
	s.surface = railAcross(0)
	sense(s)
	local down, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it came to rest on the rail: " .. lowest)
	check(down, "it never touched down off the rail")
	check(math.abs(s.car.pos.y) < F.LandHeight, "it touched down off the deck: y " .. s.car.pos.y)
	check(math.abs(s.car.pos.z) > HULL_Z + RAIL_W / 2, "the rail is still under the hull: z " .. s.car.pos.z)
	check(s.car.pos.z < 0, "it eased against the pilot's forward: z " .. s.car.pos.z)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_flight: " .. table.concat(failed, ", "))
end
