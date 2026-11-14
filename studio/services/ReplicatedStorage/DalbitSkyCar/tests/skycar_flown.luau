--!strict
-- Offline tests for a piloted car's look on every client (ReplicatedStorage.DalbitSkyCar.SkyCarFlown and SkyCarPose's
-- flown targets; brief 69 item 14), with the real Kit.SkyCar and its Flight. They catch: a reading whose landed, low or
-- stopped differs from the pilot's own SkyCarFlight readout (the doors opening where the HUD refuses the step-out); a
-- landed flag without its hysteresis; a lead of the wrong sign or one while hovering; legs that stay folded as the car
-- lands or stay down in flight; doors open in flight or shut when landed or stopped low; a glow that does not rise
-- with speed or is not idle landed; a pushing thruster at the leading end; a hover that rises while piloted (the snap on
-- release); the car's State attribute leaking into a piloted car's look; and a jump in any level as the pilot lets go.
-- Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_flown.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarFlight = require("../SkyCarFlight")
local SkyCarFlown = require("../SkyCarFlown")
local SkyCarNames = require("../SkyCarNames")
local SkyCarPose = require("../SkyCarPose")
local SkyCarTypes = require("../SkyCarTypes")

type Config = SkyCarTypes.Config
type Vec = SkyCarTypes.Vec
type Look = SkyCarPose.Look
type Flown = SkyCarFlown.Flown

local C: Config = Kit.SkyCar
local F: SkyCarFlight.Config = Kit.SkyCar.Flight
local State = SkyCarNames.State
-- the test frame
local DT = 1 / 60
-- the tests' own tolerance for a float's last bits
local EPS = 1e-9
-- Root's look in these tests (any flat unit look serves)
local LOOK: Vec = { x = 0, y = 0, z = -1 }
-- a height far above any threshold (test data)
local HIGH = 200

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

local function vel(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end

local function reading(v: Vec, height: number, landedBefore: boolean?): Flown
	local f = SkyCarFlown.new()
	f.landed = landedBefore == true
	SkyCarFlown.read(f, v, LOOK, height, F)
	return f
end

local function look(state: SkyCarTypes.CarState, flown: Flown?, now: number): Look
	local axes, ranges = {}, {}
	for i = 1, C.Nozzles do
		axes[i], ranges[i] = LOOK, 1
	end
	return {
		state = state,
		motion = nil,
		seated = { [1] = 0 },
		near = false,
		axes = axes,
		ranges = ranges,
		now = now,
		flown = flown,
	}
end

-- ---------------------------------------------------------------- the reading
test("the reading's flags are the pilot's own readout's", function()
	local heights = { 0, F.LandHeight, F.LandHeight + F.BobHeight, F.ExitDrop, F.ExitDrop + 1, HIGH }
	local speeds = { 0, F.StillSpeed, F.StillSpeed * 2 }
	for _, h in heights do
		for _, s in speeds do
			for _, was in { false, true } do
				local low, stopped, landed = SkyCarFlight.classify(s, h, was, F)
				local f = reading(vel(s, 0, 0), h, was)
				check(f.landed == landed, "landed at height " .. h .. ", speed " .. s)
				check(f.down == (landed or (stopped and low)), "down at height " .. h .. ", speed " .. s)
				near(f.height, h, "height")
				near(f.speed, s, "speed")
			end
		end
	end
	-- the classification is the readout's thresholds
	local low, stopped, landed = SkyCarFlight.classify(0, F.LandHeight, false, F)
	check(low and stopped and landed, "a still car at LandHeight has landed")
	low, stopped, landed = SkyCarFlight.classify(0, F.LandHeight + F.BobHeight, false, F)
	check(low and stopped and not landed, "just over LandHeight it has not landed, but is low")
	local _, _, held = SkyCarFlight.classify(0, F.LandHeight + F.BobHeight, true, F)
	check(held, "once landed it stays landed within a bob")
	low = SkyCarFlight.classify(0, F.ExitDrop + 1, false, F)
	check(not low, "past ExitDrop it is not low")
end)

test("the lead follows the flat travel along the look", function()
	check(reading(vel(0, 0, -2 * F.StillSpeed), HIGH).lead == 1, "moving along the look leads +1")
	check(reading(vel(0, 0, 2 * F.StillSpeed), HIGH).lead == -1, "moving against it leads -1")
	check(reading(vel(0, 5 * F.StillSpeed, 0), HIGH).lead == 0, "climbing straight up has no lead")
	check(reading(vel(0, 0, 0), HIGH).lead == 0, "a hover has no lead")
end)

-- ---------------------------------------------------------------- the levels
test("in flight the legs fold up and the doors close; landing lowers the legs and opens the doors", function()
	local flying = reading(vel(0, 0, -F.StillSpeed * 4), HIGH)
	local L = SkyCarPose.settled(look(State.Landed, flying, 0), C)
	near(L.legsUp, 1, "legs folded up in flight")
	near(L.doorOpen, 0, "doors closed in flight")
	-- it comes down under LegsBelow, still moving: legs fold down, doors stay shut
	local descending = reading(vel(0, -F.StillSpeed * 4, 0), C.LegsBelow / 2)
	local t = 0
	while t < C.LegTime + DT do
		t += DT
		SkyCarPose.step(L, look(State.Landed, descending, t), C)
	end
	near(L.legsUp, 0, "legs down as it lands")
	near(L.doorOpen, 0, "doors shut while it still moves")
	-- it stops on the ground: the doors open
	local landed = reading(vel(0, 0, 0), 0)
	check(landed.landed, "the still car on the ground has landed")
	local t0 = t
	while t < t0 + C.DoorTime + DT do
		t += DT
		SkyCarPose.step(L, look(State.Landed, landed, t), C)
	end
	near(L.doorOpen, 1, "doors open landed")
	-- stopped low but not landed (a hover within ExitDrop): the doors open too
	local hover = reading(vel(0, 0, 0), F.ExitDrop)
	check(hover.down and not hover.landed, "a still hover within ExitDrop is down, not landed")
	near(SkyCarPose.settled(look(State.Landed, hover, 0), C).doorOpen, 1, "doors open stopped low")
end)

test("the glow rises with speed and idles landed; the leading thruster stays idle", function()
	local last = -math.huge
	for _, s in { 0, C.Flown.GlowSpeed / 4, C.Flown.GlowSpeed / 2, C.Flown.GlowSpeed, C.Flown.GlowSpeed * 2 } do
		local L = SkyCarPose.settled(look(State.Landed, reading(vel(0, 0, -s), HIGH), 0), C)
		check(L.glow >= last, "the glow does not fall as the speed rises")
		last = L.glow
	end
	near(last, C.GlowSwell, "the glow reaches GlowSwell at GlowSpeed")
	near(SkyCarPose.settled(look(State.Landed, reading(vel(0, 0, 0), HIGH), 0), C).glow, C.GlowCruise, "a hover")
	near(SkyCarPose.settled(look(State.Landed, reading(vel(0, 0, 0), 0), 0), C).glow, C.GlowIdle, "landed: idle")
	local fast = SkyCarPose.settled(look(State.Landed, reading(vel(0, 0, -C.Flown.GlowSpeed), HIGH), 0), C)
	for i = 1, C.Thrusters do
		local leads = SkyCarNames.thrusterEnd(i) == 1
		near(fast.thrust[i], if leads then C.ThrustIdle else C.ThrustCruise, "thruster " .. i)
	end
end)

-- one State attribute under a piloted car: no hover, and every level the reading's
local function ignoresState(state: SkyCarTypes.CarState, f: Flown)
	local L = SkyCarPose.settled(look(state, nil, 0), C)
	local t = 0
	while t < C.SinkTime + DT do
		t += DT
		SkyCarPose.step(L, look(state, f, t), C)
		near(L.hover, 0, "no hover while piloted, " .. state)
	end
	local ref = SkyCarPose.settled(look(State.Landed, f, 0), C)
	near(L.doorOpen, ref.doorOpen, "doors by the reading, " .. state)
	near(L.legsUp, ref.legsUp, "legs by the reading, " .. state)
	near(L.glow, ref.glow, "glow by the reading, " .. state)
end

test("a piloted car never hovers and ignores its State attribute", function()
	local f = reading(vel(0, 0, -F.StillSpeed * 4), HIGH)
	ignoresState(State.Boarding, f)
	ignoresState(State.Flying, f)
	ignoresState(State.Landed, f)
	ignoresState(State.Docked, f)
end)

test("letting go moves no level in a jump", function()
	local f = reading(vel(0, 0, 0), 0)
	local L = SkyCarPose.settled(look(State.Landed, f, 0), C)
	local t = 0
	for _ = 1, 30 do
		t += DT
		SkyCarPose.step(L, look(State.Landed, f, t), C)
	end
	local before = { L.doorOpen, L.legsUp, L.hover, L.glow, L.belts[1] }
	-- the server writes a resting Landed before it clears the pilot: the next frame has no reading
	t += DT
	SkyCarPose.step(L, look(State.Landed, nil, t), C)
	local after = { L.doorOpen, L.legsUp, L.hover, L.glow, L.belts[1] }
	for i, v in before do
		check(math.abs(after[i] - v) <= DT * 2, "level " .. i .. " jumped on release")
	end
	near(L.hover, 0, "the rest pose starts at RestAt with no hover")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_flown: " .. table.concat(failed, ", "))
end
