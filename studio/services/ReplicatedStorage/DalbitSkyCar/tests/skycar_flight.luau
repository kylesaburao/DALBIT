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
-- holds on after all its legs are over deck, or moves a resting car or a hands-off hover by itself; the belly (item
-- 69): a car that rests on a rail straddled between its legs, along the hull or across it, or touches down with that
-- rail still under its footprint; and the bays' deck Guard as MOONLIGHT's Play met it (the front legs inside, on or past
-- the outer Guard, the side legs past the side Guard, the corner): a car that comes to rest on its rail or glass, or
-- lands with any of it under a pad or the hull; and item 73: a car with all four pads past the Guard or a railless
-- edge that eases outward instead of back over the deck, open air held instead of descending, a character (a player
-- or an NPC, or a crowd more than one cast looks past) under the hull or a pad that holds the car off, or a prop that
-- doesn't. The stand-in car has the real car's legs, pads and hull, reads the world as the glue does (a ray under Root
-- and each pad's centre, a cast under each pad's footprint and each hull cell of SkyCarFlight.cells, each looking past
-- people through SkyCarProbe.past) and rests on whatever solid lies under its pads or its hull (people are pushed
-- aside), so a surface the reads miss shows as a car resting on it. Kit comes in as source text with the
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
local SkyCarProbe = require("../SkyCarProbe")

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
-- the world under the stand-in car: slabs, each a flat-topped box over world x0..x1 and z0..z1 (math.huge for
-- unbounded) with its top's height, whether that top is flat, and whether it is a person (a player's or an NPC's
-- character: the reads look past it through SkyCarProbe.past, as the glue's do, and the car pushes it aside); nothing
-- lies outside them
type Slab = { x0: number, x1: number, z0: number, z1: number, y: number, flat: boolean, person: boolean? }
type World = { Slab }
-- the people the reads have looked past, kept as the glue's RaycastParams keeps them excluded
type Skip = { [Slab]: boolean }
-- a cast's box over world x0..x1 and z0..z1, one record reused
type Area = { x0: number, x1: number, z0: number, z1: number }
type Sim = {
	state: State,
	out: Out,
	input: Input,
	car: Car,
	env: Env,
	yaw: number,
	world: World,
	skip: Skip,
	area: Area,
}

-- the real car's footing (docs/detail-notes/68/sky-car-lens-recipes.json, in Root's frame at the leg pads' soles): the
-- leg pads' centres LEG_X across and LEG_Z along (the recipes' legs at x 4.4, z 2.6), each pad PAD across (its
-- Cylinder's 1.5); the belly shell's footprint HULL_X by HULL_Z either side (its 11 by 27 box); its lowest hull piece
-- UNDER over the soles (a pod nozzle's cut underside at y -5.3 over the soles' -6.2)
local LEG_X, LEG_Z, PAD = 2.6, 4.4, 1.5
local LEGS = { { -LEG_X, -LEG_Z }, { LEG_X, -LEG_Z }, { -LEG_X, LEG_Z }, { LEG_X, LEG_Z } }
local HULL_X, HULL_Z, UNDER = 5.5, 13.5, 0.9
-- the hull's cells as the glue lays them
local CELLS = SkyCarFlight.cells(HULL_X, HULL_Z)

-- the highest slab under the point (x, z) that skip doesn't hold, nil with none: a ray's hit
local function slabAt(world: World, x: number, z: number, skip: Skip): Slab?
	local top: Slab? = nil
	for _, s in world do
		if x >= s.x0 and x < s.x1 and z >= s.z0 and z < s.z1 and skip[s] == nil and (top == nil or s.y > top.y) then
			top = s
		end
	end
	return top
end

local function overlaps(s: Slab, a: Area): boolean
	return a.x0 < s.x1 and a.x1 > s.x0 and a.z0 < s.z1 and a.z1 > s.z0
end

-- the highest slab over the area that skip doesn't hold, nil with none: a box cast's hit
local function slabIn(world: World, area: Area, _: nil, skip: Skip): Slab?
	local top: Slab? = nil
	for _, s in world do
		if overlaps(s, area) and skip[s] == nil and (top == nil or s.y > top.y) then
			top = s
		end
	end
	return top
end

-- the person a hit is, nil for anything else, and the person's exclusion from the casts after it
local function personOf(slab: Slab): Slab?
	return if slab.person == true then slab else nil
end
local function exclude(skip: Skip, slab: Slab)
	skip[slab] = true
end

-- the reads as the glue makes them, looking past people (SkyCarProbe.past, Kit's ProbePeople a cast)
local function readAt(s: Sim, x: number, z: number): (number, boolean)
	local hit = SkyCarProbe.past(slabAt, s.world, x, z, s.skip, personOf, exclude, Kit.SkyCar.Flight.ProbePeople)
	if hit == nil then
		return -math.huge, false
	end
	return hit.y, hit.flat
end
local function readIn(s: Sim, area: Area): number
	local hit = SkyCarProbe.past(slabIn, s.world, area, nil, s.skip, personOf, exclude, Kit.SkyCar.Flight.ProbePeople)
	return if hit ~= nil then hit.y else -math.huge
end

-- the box of half extents (hx, hz) in Root's frame at the flat offset (ox, oz) from Root in world axes, into s.area:
-- the turned box's bounds, a little wider than the box when the car is turned
local function areaOf(s: Sim, ox: number, oz: number, hx: number, hz: number): Area
	local cos, sin = math.abs(math.cos(s.yaw)), math.abs(math.sin(s.yaw))
	local ax, az = cos * hx + sin * hz, sin * hx + cos * hz
	local x, z, a = s.car.pos.x + ox, s.car.pos.z + oz, s.area
	a.x0, a.x1, a.z0, a.z1 = x - ax, x + ax, z - az, z + az
	return a
end

-- the highest solid slab top over the box (people are pushed aside), -math.huge with none: where the car rests
local function solidTop(s: Sim, ox: number, oz: number, hx: number, hz: number): number
	local area, y = areaOf(s, ox, oz, hx, hz), -math.huge
	for _, slab in s.world do
		if slab.person ~= true and overlaps(slab, area) then
			y = math.max(y, slab.y)
		end
	end
	return y
end

-- a flat offset (u, w) in Root's frame turned into world axes
local function turned(s: Sim, u: number, w: number): (number, number)
	local cos, sin = math.cos(s.yaw), math.sin(s.yaw)
	return u * cos + w * sin, -u * sin + w * cos
end

-- what the glue reads into the car: the ray under Root and each pad's centre (to HeightProbe), and the casts under each
-- pad's footprint and each hull cell (to SkyCarFlight.depth under Root)
local function sense(s: Sim)
	local c = s.car
	local cy = readAt(s, c.pos.x, c.pos.z)
	c.height = math.min(c.pos.y - cy, Kit.SkyCar.Flight.HeightProbe)
	local low = c.pos.y - SkyCarFlight.depth(F)
	local function cast(ox: number, oz: number, hx: number, hz: number): number
		local y = readIn(s, areaOf(s, ox, oz, hx, hz))
		return if y >= low then y else -math.huge
	end
	for i, at in LEGS do
		local leg = c.legs[i]
		leg.x, leg.z = turned(s, at[1], at[2])
		local mid, flat = readAt(s, c.pos.x + leg.x, c.pos.z + leg.z)
		if mid < c.pos.y - Kit.SkyCar.Flight.HeightProbe then
			mid, flat = -math.huge, false
		end
		leg.y, leg.mid, leg.flat = math.max(cast(leg.x, leg.z, PAD / 2, PAD / 2), mid), mid, flat
	end
	for i, cell in CELLS do
		local b = c.belly[i]
		b.x, b.z = turned(s, cell.x, cell.z)
		b.y = cast(b.x, b.z, cell.halfX, cell.halfZ)
	end
end

-- where the stand-in car comes to rest: its soles on the highest solid surface under a pad, or its hull's lowest piece
-- on the highest under the hull's footprint
local function restY(s: Sim): number
	local top = solidTop(s, 0, 0, HULL_X, HULL_Z) - UNDER
	for _, at in LEGS do
		local x, z = turned(s, at[1], at[2])
		top = math.max(top, solidTop(s, x, z, PAD / 2, PAD / 2))
	end
	return top
end

-- a slab over all of x and z at height y
local function ground(y: number): Slab
	return { x0 = -math.huge, x1 = math.huge, z0 = -math.huge, z1 = math.huge, y = y, flat = true }
end

local function sim(y: number, height: number): Sim
	local legs, belly = {}, {}
	for _ = 1, #LEGS do
		table.insert(legs, { x = 0, z = 0, y = 0, mid = 0, flat = true })
	end
	for _ = 1, #CELLS do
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
			height = y - height,
			hit = nil,
			legs = legs,
			belly = belly,
		},
		env = { cruise = CRUISE, weather = 0, limits = nil, street = nil, now = 0 },
		yaw = 0,
		world = { ground(height) },
		skip = {},
		area = { x0 = 0, x1 = 0, z0 = 0, z1 = 0 },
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

-- the deck at height 0; the house balustrade's guard, a strip RAIL_W wide (the Guard's top rail's 0.4), flat on top
local RAIL_H, RAIL_W = Plan.BALUSTRADE_H, 0.4
-- the descent's start over the deck: within reach of the footing, well above its floor
local START = F.SettleEase + F.HoldAbove
-- the longest a held descent may take to ease clear and touch down
local SETTLE_TIME = 20
local HUGE = math.huge

-- the deck with the rail along Z at x = at
local function railAt(at: number): World
	return { ground(0), { x0 = at - RAIL_W / 2, x1 = at + RAIL_W / 2, z0 = -HUGE, z1 = HUGE, y = RAIL_H, flat = true } }
end

-- the deck for x below edge, nothing past it
local function edgeAt(edge: number): World
	return { { x0 = -HUGE, x1 = edge, z0 = -HUGE, z1 = HUGE, y = 0, flat = true } }
end

-- the deck at its level throughout, sloped (not flat) from x = from on
local function slopeFrom(from: number): World
	return {
		{ x0 = -HUGE, x1 = from, z0 = -HUGE, z1 = HUGE, y = 0, flat = true },
		{ x0 = from, x1 = HUGE, z0 = -HUGE, z1 = HUGE, y = 0, flat = false },
	}
end

-- descends with DOWN held until touchdown or SETTLE_TIME: (whether it touched down, the lowest Root came over where it
-- would rest while the footing held, how many touchdowns fired, and the highest Root came to rest at)
local function descend(s: Sim): (boolean, number, number, number)
	s.input.down = true
	local lowest, downs, perch = math.huge, 0, -math.huge
	for _ = 1, math.floor(SETTLE_TIME / DT) do
		tick(s)
		local rest = restY(s)
		if s.state.floor ~= nil then
			lowest = math.min(lowest, s.car.pos.y - rest)
		end
		if s.car.pos.y <= rest + EPS then
			perch = math.max(perch, rest)
		end
		downs += if s.out.touchdown then 1 else 0
		if downs > 0 and s.out.landed then
			break
		end
	end
	return downs > 0, lowest, downs, perch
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
	s.world = railAt(LEG_X)
	sense(s)
	local down, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it came to rest on the rail: " .. lowest)
	check(s.car.pos.x + HULL_X < LEG_X - RAIL_W / 2, "it eased the wrong way or not clear: x " .. s.car.pos.x)
	check(down, "it never touched down once all its legs were over deck")
	check(math.abs(s.car.pos.y) < F.LandHeight, "it touched down off the deck")
end)

test("the pilot's stick overrides the ease, and the hold stays", function()
	local s = sim(START, 0)
	s.world = railAt(LEG_X)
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
	s.world = slopeFrom(LEG_X / 2)
	sense(s)
	local _, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it settled with a leg on a slope: " .. lowest)
	check(s.car.pos.x < 0, "it didn't ease toward the flat side")
end)

test("two legs past the deck's edge hold, then touch down once all four are over deck, hands off", function()
	-- the edge between the legs: Root over the deck, its +X legs over nothing, the car at its hold
	local s = sim(F.HoldAbove, 0)
	s.world = edgeAt(LEG_X / 2)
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
	t.world = edgeAt(-LEG_X / 2)
	sense(t)
	local down = descend(t)
	check(down and t.car.pos.x + LEG_X < -LEG_X / 2, "Root past the edge: no ease onto the deck and touchdown")
end)

test("a car at rest with a leg on a slope stays put, and a hands-off hover by an edge never eases by itself", function()
	-- set down where a leg stands on a slope (a summoned set-down takes any slope): no rise, no slide
	local s = sim(0, 0)
	s.world = slopeFrom(LEG_X / 2)
	sense(s)
	s.state.landed = true
	run(s, 3)
	check(math.abs(s.car.pos.y) < F.LandHeight and s.out.landed, "a resting car rose off its set-down spot")
	check(math.abs(s.car.pos.x) < EPS, "a resting car slid by itself")
	-- hovering hands off with two legs past the edge: the hold lifts it clear, but only DOWN starts the ease
	local t = sim(F.HoldAbove, 0)
	t.world = edgeAt(LEG_X / 2)
	sense(t)
	run(t, 3)
	check(not t.state.onto and math.abs(t.car.pos.x) < EPS, "a hands-off hover eased by itself")
	check(not t.out.landed, "a hover with legs past the edge reads landed")
end)

-- ---------------------------------------------------------------- the belly (item 69)

-- the guard's rail across Z (a strip RAIL_W wide at z = at), the other way to railAt's
local function railAcross(at: number): World
	return { ground(0), { x0 = -HUGE, x1 = HUGE, z0 = at - RAIL_W / 2, z1 = at + RAIL_W / 2, y = RAIL_H, flat = true } }
end

test("a rail along the hull between the legs holds the hover, eases off across it, then touches down", function()
	-- all four legs over deck, the rail under the hull's length
	local s = sim(START, 0)
	s.world = railAt(0)
	sense(s)
	local down, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it came to rest on the rail: " .. lowest)
	check(down, "it never touched down off the rail")
	check(math.abs(s.car.pos.y) < F.LandHeight, "it touched down off the deck: y " .. s.car.pos.y)
	check(math.abs(s.car.pos.x) > HULL_X + RAIL_W / 2, "the rail is still under the hull: x " .. s.car.pos.x)
end)

test("a rail across the hull under its centre alone holds the hover, eases off along it, then touches down", function()
	-- the rail under the hull's middle cells only: its ends and all four legs over deck
	local s = sim(START, 0)
	s.world = railAcross(0)
	sense(s)
	local down, lowest = descend(s)
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it came to rest on the rail: " .. lowest)
	check(down, "it never touched down off the rail")
	check(math.abs(s.car.pos.y) < F.LandHeight, "it touched down off the deck: y " .. s.car.pos.y)
	check(math.abs(s.car.pos.z) > HULL_Z + RAIL_W / 2, "the rail is still under the hull: z " .. s.car.pos.z)
	check(s.car.pos.z < 0, "it eased against the pilot's forward: z " .. s.car.pos.z)
end)

-- ---------------------------------------------------------------- the bays' deck Guard (item 68's Play)

-- MOONLIGHT's bay deck as tools/rs/seoul-facades/data/skycar_pieces.json builds it (the moonlight bays; its Deck and
-- Guard groups' boxes, world studs): the walking top at y 32.6 out to x 79 and z 246, a trim strip 0.06 wide just
-- below it past each edge, and the Guard 0.3 inside the edges: its shoe 0.5 wide to 32.9, its glass 0.2 wide to 35.8,
-- its Metal top rail 0.4 wide to 36.1; past the trim nothing (the street is far below the footing's reach)
local DECK = 32.6
local GUARD: World = {
	{ x0 = 79, x1 = 179, z0 = 185.6, z1 = 246, y = DECK, flat = true },
	{ x0 = 78.94, x1 = 179.06, z0 = 246, z1 = 246.06, y = 32.4, flat = true },
	{ x0 = 78.94, x1 = 79, z0 = 185.6, z1 = 246, y = 32.4, flat = true },
	{ x0 = 79.3, x1 = 178.7, z0 = 245.45, z1 = 245.95, y = 32.9, flat = true },
	{ x0 = 79.3, x1 = 178.7, z0 = 245.6, z1 = 245.8, y = 35.8, flat = true },
	{ x0 = 79.3, x1 = 178.7, z0 = 245.5, z1 = 245.9, y = 36.1, flat = true },
	{ x0 = 79.05, x1 = 79.55, z0 = 186.3, z1 = 245.5, y = 32.9, flat = true },
	{ x0 = 79.2, x1 = 79.4, z0 = 186.3, z1 = 245.5, y = 35.8, flat = true },
	{ x0 = 79.1, x1 = 79.5, z0 = 186.3, z1 = 245.5, y = 36.1, flat = true },
}
-- the front Guard's line (z) and the side Guard's (x)
local FRONT, SIDE = 245.7, 79.3

-- descends with DOWN held over the Guard world from Root at (x, z), the hull along z: it never comes to rest above
-- the deck, eases clear, and touches down on the deck with nothing above it under any pad or the hull
local function overGuard(x: number, z: number): Sim
	local s = sim(DECK + START, DECK)
	s.world = GUARD
	s.car.pos.x, s.car.pos.z = x, z
	sense(s)
	local down, lowest, _, perch = descend(s)
	check(perch <= DECK + EPS, string.format("it came to rest on the Guard at y %.2f", perch))
	check(lowest > F.LandHeight + 2 * F.BobHeight, "it sank onto the Guard while held: " .. lowest)
	check(down, "it never touched down")
	check(math.abs(s.car.pos.y - DECK) < F.LandHeight, "it touched down off the deck: y " .. s.car.pos.y)
	local over = restY(s)
	check(over <= DECK + EPS, string.format("the Guard (y %.2f) is still under a pad or the hull", over))
	return s
end

test(
	"the Play's pose A: the front legs just inside the outer Guard, the hull over its rail, eases back and lands",
	function()
		-- the front pads' centres 1.1 inside the rail's line: every pad's ray reads deck
		local x, z = 129, FRONT - 1.1 - LEG_Z
		local s = overGuard(x, z)
		check(
			s.car.pos.z + HULL_Z <= FRONT - RAIL_W / 2,
			"it didn't ease the hull back off the rail: z " .. s.car.pos.z
		)
		check(math.abs(s.car.pos.x - x) < EPS, "it eased along the Guard: x " .. s.car.pos.x)
	end
)

test("the front legs over the outer Guard's line, or past it, ease back onto the deck and land", function()
	for _, past in { 0, 0.3, 1.8 } do
		local s = overGuard(129, FRONT + past - LEG_Z)
		check(s.car.pos.z + HULL_Z <= FRONT - RAIL_W / 2, "pads " .. past .. " past: the rail is under the hull")
	end
end)

test("the Play's pose B: the side legs past the side Guard ease in onto the deck and land", function()
	-- the -X pads' centres 1.9 past the side rail's line, over nothing
	local s = overGuard(SIDE - 1.9 + LEG_X, 215)
	check(s.car.pos.x - HULL_X >= SIDE + RAIL_W / 2, "it didn't ease the hull in off the rail: x " .. s.car.pos.x)
end)

test("at the Guard's corner, pads straddling both rails ease in and back onto the deck and land", function()
	-- the front pads on the front rail's line, the -X pads on the side rail's: three pads over a rail
	local s = overGuard(SIDE + LEG_X, FRONT - LEG_Z)
	check(s.car.pos.x - HULL_X >= SIDE + RAIL_W / 2 or s.car.pos.z + HULL_Z <= FRONT - RAIL_W / 2, "still over a rail")
end)

-- ---------------------------------------------------------------- back to the deck, open air and people (item 73)

-- descends with DOWN held over the Guard world from Root at (x, z) as overGuard does, checking each step that the car
-- never moves farther out than it started along the outward way (ox, oz)
local function backOver(x: number, z: number, ox: number, oz: number): Sim
	local s = sim(DECK + START, DECK)
	s.world = GUARD
	s.car.pos.x, s.car.pos.z = x, z
	sense(s)
	s.input.down = true
	local out0 = x * ox + z * oz
	for _ = 1, math.floor(SETTLE_TIME / DT) do
		tick(s)
		local out = s.car.pos.x * ox + s.car.pos.z * oz
		check(
			out <= out0 + EPS,
			string.format("all four pads past the Guard eased outward instead of back: %.2f", out - out0)
		)
		if s.out.landed then
			break
		end
	end
	check(s.out.landed, "all four pads past the Guard: it never came back over the deck and touched down")
	check(math.abs(s.car.pos.y - DECK) < F.LandHeight, "it touched down off the deck: y " .. s.car.pos.y)
	check(restY(s) <= DECK + EPS, "it touched down with the Guard still under a pad or the hull")
	return s
end

test("all four pads past the front or side Guard ease back over the deck, then touch down", function()
	-- the pads' centres past the front rail's line, the hull's inner end still over the rail
	for _, past in { 1.8, 4, 8 } do
		local s = backOver(129, FRONT + past + LEG_Z, 0, 1)
		check(s.car.pos.z + HULL_Z <= FRONT - RAIL_W / 2, "pads " .. past .. " past: the rail is under the hull")
	end
	-- and past the side rail's line
	local s = backOver(SIDE - 1.8 - LEG_X, 215, -1, 0)
	check(s.car.pos.x - HULL_X >= SIDE + RAIL_W / 2, "past the side: the rail is under the hull: x " .. s.car.pos.x)
end)

test("all four pads past a railless edge ease back over the deck the hull reads, then touch down", function()
	local edge = 0
	local s = sim(START, 0)
	s.world = edgeAt(edge)
	s.car.pos.x = edge + LEG_X + 1
	sense(s)
	local x0 = s.car.pos.x
	s.input.down = true
	for _ = 1, math.floor(SETTLE_TIME / DT) do
		tick(s)
		check(s.car.pos.x <= x0 + EPS, "all four pads past the edge eased outward instead of back: x " .. s.car.pos.x)
		if s.out.landed then
			break
		end
	end
	check(s.out.landed and math.abs(s.car.pos.y) < F.LandHeight, "it never touched down on the deck")
	-- every pad's centre over the deck (a cell partly over it reads it)
	check(s.car.pos.x + LEG_X < edge, "it touched down with a pad past the edge: x " .. s.car.pos.x)
end)

test("open air: DOWN descends freely with no hold", function()
	-- nothing within the footing's reach: the street far below
	local s = sim(START + 200, 0)
	s.input.down = true
	run(s, 3)
	check(s.state.floor == nil and not s.state.onto, "open air held instead of descending")
	check(math.abs(s.car.vel.y + F.Climb) < F.Climb * SHARE, "open air held instead of descending: vy " .. s.car.vel.y)
	check(math.abs(s.car.pos.x) < EPS and math.abs(s.car.pos.z) < EPS, "open air eased the car sideways")
	-- and nothing at all below
	local t = sim(START, 0)
	t.world = {}
	sense(t)
	t.input.down = true
	run(t, 3)
	check(
		t.state.floor == nil and t.car.pos.y < START - F.Climb,
		"open air held instead of descending: y " .. t.car.pos.y
	)
end)

-- a person standing on the deck at world (x, z): a character's footprint, taller than the hold over the deck
local function personAt(x: number, z: number): Slab
	return { x0 = x - 1, x1 = x + 1, z0 = z - 0.5, z1 = z + 0.5, y = 5, flat = true, person = true }
end

test("people under the hull or a pad never hold the car off: it settles and touches down in place", function()
	local s = sim(START, 0)
	-- one under the hull's centre, one under a pad, one under an end cell
	s.world = { ground(0), personAt(0, 0), personAt(LEG_X, LEG_Z), personAt(0, HULL_Z - 2) }
	sense(s)
	local down, lowest, downs = descend(s)
	check(down and downs == 1, "a character under the hull held the car off: no single touchdown")
	check(lowest == math.huge, "a character under the hull held the car off: the footing held it")
	check(math.abs(s.car.pos.x) < EPS and math.abs(s.car.pos.z) < EPS, "a character under the hull eased the car")
	-- a crowd under one cell, more than one cast looks past: each read passes ProbePeople more, so the hold lasts no
	-- more steps than the crowd needs reads after the first (the sim's own), and the car lands
	local reads = 2
	local c = sim(START, 0)
	for _ = 1, reads * Kit.SkyCar.Flight.ProbePeople do
		table.insert(c.world, personAt(-1, -HULL_Z + 2))
	end
	sense(c)
	c.input.down = true
	local held = 0
	for _ = 1, math.floor(SETTLE_TIME / DT) do
		tick(c)
		held += if c.state.floor ~= nil then 1 else 0
		if c.out.landed then
			break
		end
	end
	check(c.out.landed, "a crowd under the hull held the car off")
	check(held <= reads - 1, "a crowd under the hull held the car off for " .. held .. " steps")
	-- a prop of the same size is not a person: it still holds the car off
	local t = sim(START, 0)
	local prop = personAt(0, 0)
	prop.person = nil
	t.world = { ground(0), prop }
	sense(t)
	local _, lowest2 = descend(t)
	check(lowest2 < math.huge, "a prop under the hull didn't hold the car off")
	check(math.abs(t.car.pos.x) > EPS or math.abs(t.car.pos.z) > EPS, "the car didn't ease off a prop under the hull")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_flight: " .. table.concat(failed, ", "))
end
