--!strict
-- Offline tests for a venue rig's fixture poses and lights (studio/club/client/FixturePose.luau): the rest pose, the
-- joints' signs against the show core's frame (Show/Aim.direction: the built head straight down turned by the Pan
-- model about Y and the Tilt model about X lands on the core's beam for every pan and tilt), the slew under the
-- limits (velocity and acceleration caps, the speed share, a target past a limit clamped), a nil pan or tilt keeping
-- the last aim, an intent that isn't valid keeping the aim and going dark, the light's steps, the colour it's
-- given and the angle, and a laser's ray levels and its yaw across the built fan. Run from the repo root:
--     luau studio/club/tests/show/fixture_pose.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The limits, steps
-- and colours are the test's own values.
local FixturePose = require("../../client/FixturePose")
local Aim = require("../../client/Show/Aim")
local ShowTypes = require("../../client/Show/ShowTypes")

type FixtureIntent = ShowTypes.FixtureIntent
type Limits = ShowTypes.Limits
type Vec3 = ShowTypes.Vec3

local TOLERANCE = 1e-9
local STEPS = 50
-- the test's limits: a pan range of three half turns either way, tilt from straight down to 30 degrees above level
local LIMITS: Limits = {
	panMin = -3 * math.pi,
	panMax = 3 * math.pi,
	tiltMin = -math.pi / 2,
	tiltMax = math.pi / 6,
	panVelocity = 2 * math.pi,
	tiltVelocity = 1.5 * math.pi,
	panAcceleration = 10 * math.pi,
	tiltAcceleration = 10 * math.pi,
}
local REST = { pan = 0, tilt = -math.pi / 2 }
local COLOUR: Vec3 = { x = 1, y = 0.9, z = 0.8 }
local FRAME = 1 / 60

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

local function intent(pan: number?, tilt: number?, speed: number?): FixtureIntent
	return { fixtureId = "h1", pan = pan, tilt = tilt, speed = speed, intensity = 1, valid = true }
end

-- the built beam (straight down, local -Y) turned by the Tilt model's Rx(theta) and then the Pan model's Ry(phi), in
-- the mount frame, as Roblox composes CFrame.Angles
local function beamOf(phi: number, theta: number): Vec3
	local y, z = -math.cos(theta), -math.sin(theta)
	return { x = z * math.sin(phi), y = y, z = z * math.cos(phi) }
end

-- steps pose toward the intent until it rests (at most limit frames); the frames taken
local function settle(pose: FixturePose.Pose, i: FixtureIntent, limit: number): number
	for n = 1, limit do
		if not FixturePose.step(pose, i, LIMITS, FRAME) then
			return n
		end
	end
	return limit
end

test("the rest pose is the manifest's, standing still", function()
	local p = FixturePose.rest(REST)
	eq(p.pan, REST.pan, "pan")
	eq(p.tilt, REST.tilt, "tilt")
	eq(p.panVel, 0, "pan speed")
	eq(p.tiltVel, 0, "tilt speed")
	local phi, theta = FixturePose.joints(p, REST)
	eq(phi, 0, "phi at rest")
	eq(theta, 0, "theta at rest")
end)

test("the joints land the built beam on the core's beam for every pan and tilt", function()
	for pan = -3, 3, 0.5 do
		for tilt = -1.5, 0.5, 0.25 do
			local phi, theta = FixturePose.joints({ pan = pan, tilt = tilt, panVel = 0, tiltVel = 0 }, REST)
			local got, want = beamOf(phi, theta), Aim.direction(pan, tilt)
			near(got.x, want.x, string.format("x at pan %g tilt %g", pan, tilt))
			near(got.y, want.y, string.format("y at pan %g tilt %g", pan, tilt))
			near(got.z, want.z, string.format("z at pan %g tilt %g", pan, tilt))
		end
	end
end)

test("the signs: tilt 0 aims along -Z, a positive pan toward +X, a positive tilt up", function()
	local level = beamOf(FixturePose.joints({ pan = 0, tilt = 0, panVel = 0, tiltVel = 0 }, REST))
	near(level.z, -1, "tilt 0 is the mount's forward")
	local panned = beamOf(FixturePose.joints({ pan = 0.3, tilt = 0, panVel = 0, tiltVel = 0 }, REST))
	truthy(panned.x > 0, "a positive pan turns toward +X")
	local up = beamOf(FixturePose.joints({ pan = 0, tilt = 0.3, panVel = 0, tiltVel = 0 }, REST))
	truthy(up.y > 0, "a positive tilt rises")
end)

test("the slew keeps under the velocity and acceleration caps and arrives", function()
	local p = FixturePose.rest(REST)
	local target = intent(math.pi, 0)
	local lastVel = 0
	for _ = 1, 30 do
		local before = p.pan
		FixturePose.step(p, target, LIMITS, FRAME)
		truthy(math.abs(p.pan - before) <= LIMITS.panVelocity * FRAME + TOLERANCE, "pan within its velocity")
		truthy(
			math.abs(p.panVel - lastVel) <= LIMITS.panAcceleration * FRAME + TOLERANCE,
			"pan speed within its acceleration"
		)
		lastVel = p.panVel
	end
	local frames = settle(p, target, 600)
	truthy(frames < 600, "the head comes to rest")
	near(p.pan, math.pi, "pan arrives")
	near(p.tilt, 0, "tilt arrives")
end)

test("the speed share scales the caps; nil is the full caps", function()
	local half, full = FixturePose.rest(REST), FixturePose.rest(REST)
	for _ = 1, 30 do
		FixturePose.step(half, intent(math.pi, nil, 0.5), LIMITS, FRAME)
		FixturePose.step(full, intent(math.pi, nil, nil), LIMITS, FRAME)
		truthy(math.abs(half.panVel) <= LIMITS.panVelocity * 0.5 + TOLERANCE, "half share under half the cap")
	end
	truthy(full.pan > half.pan, "the full caps move further")
	local still = FixturePose.rest(REST)
	eq(FixturePose.step(still, intent(1, nil, 0), LIMITS, FRAME), false, "a share of 0 holds")
end)

test("a target past a limit is clamped into the range", function()
	local p = FixturePose.rest(REST)
	settle(p, intent(10 * math.pi, 2), 6000)
	near(p.pan, LIMITS.panMax, "pan held at its max")
	near(p.tilt, LIMITS.tiltMax, "tilt held at its max")
end)

test("a nil pan or tilt keeps that axis' last aim", function()
	local p = FixturePose.rest(REST)
	settle(p, intent(1, -0.5), 600)
	settle(p, intent(nil, 0), 600)
	near(p.pan, 1, "pan kept")
	near(p.tilt, 0, "tilt moved")
	settle(p, intent(-1, nil), 600)
	near(p.pan, -1, "pan moved")
	near(p.tilt, 0, "tilt kept")
	eq(FixturePose.step(p, intent(nil, nil), LIMITS, FRAME), false, "no aim holds")
end)

test("an intent that isn't valid keeps the aim and is dark", function()
	local p = FixturePose.rest(REST)
	local bad: FixtureIntent = { fixtureId = "h1", pan = 1, tilt = 0, intensity = 1, valid = false }
	eq(FixturePose.step(p, bad, LIMITS, FRAME), false, "holds")
	local out = FixturePose.light(bad, COLOUR, STEPS, { on = true, level = 1, r = 0, g = 0, b = 0, angle = nil })
	eq(out.on, false, "dark")
	eq(out.level, 0, "level 0")
end)

test("the light: intensity 0 is off, levels in steps, the colour given, the angle from beamWidth", function()
	local out: FixturePose.Light = { on = false, level = 0, r = 0, g = 0, b = 0, angle = nil }
	local i = intent(nil, nil)
	i.intensity = 0
	eq(FixturePose.light(i, COLOUR, STEPS, out), out, "fills the caller's record")
	eq(out.on, false, "intensity 0 is off")
	i.intensity = 0.503
	FixturePose.light(i, COLOUR, STEPS, out)
	eq(out.on, true, "on")
	near(out.level, 0.5, "the level in steps")
	near(out.r, COLOUR.x, "given red")
	near(out.g, COLOUR.y, "given green")
	near(out.b, COLOUR.z, "given blue")
	eq(out.angle, nil, "no beamWidth keeps the built angle")
	i.intensity, i.color, i.beamWidth = 2, { x = 0, y = 0, z = 1 }, math.rad(30)
	FixturePose.light(i, { x = 0.111, y = 0.5, z = -1 }, STEPS, out)
	eq(out.level, 1, "an intensity past 1 is full")
	near(out.r, 0.12, "red in steps")
	near(out.g, 0.5, "green")
	eq(out.b, 0, "a channel under 0 is 0")
	near(out.angle :: number, 30, "the angle in degrees")
	i.beamWidth = 4 * math.pi
	FixturePose.light(i, COLOUR, STEPS, out)
	eq(out.angle, 180, "the angle held to the SpotLight's range")
end)

test("a boost takes a level past 1, in steps; no boost holds it at 1", function()
	eq(FixturePose.level(1, STEPS), 1, "held to 1")
	eq(FixturePose.level(2, STEPS, 1.5), 1.5, "the intensity held first, then the boost")
	eq(FixturePose.level(0, STEPS, 1.5), 0, "dark stays dark")
	local out = { on = false, level = 0, r = 0, g = 0, b = 0, angle = nil }
	FixturePose.light({ fixtureId = "a", intensity = 1, valid = true }, COLOUR, STEPS, out, 1.5)
	eq(out.level, 1.5, "the light takes the boost")
	truthy(out.on, "and is on")
end)

test("a laser's ray levels", function()
	eq(FixturePose.rayLevel(nil, STEPS), 0, "no ray is dark")
	eq(FixturePose.rayLevel({ intensity = 1, valid = false }, STEPS), 0, "an invalid ray is dark")
	near(FixturePose.rayLevel({ intensity = 0.257, valid = true }, STEPS), 0.26, "a ray in steps")
end)

test("a laser's fan: the first and last beams' yaws at x -1 and 1, the centre at 0, the short way round", function()
	local centre, half = FixturePose.fan(0.2, 0.9)
	near(FixturePose.rayYaw(-1, centre, half), 0.2, "x -1 is the first beam")
	near(FixturePose.rayYaw(1, centre, half), 0.9, "x 1 is the last beam")
	near(FixturePose.rayYaw(0, centre, half), 0.55, "x 0 is the centre")
	near(FixturePose.rayYaw(5, centre, half), 0.9, "x is held to the fan")
	local c2, h2 = FixturePose.fan(math.pi - 0.1, -math.pi + 0.1)
	near(h2, 0.1, "across the half turn the span is the short way")
	near(Aim.wrapAngle(FixturePose.rayYaw(1, c2, h2)), -math.pi + 0.1, "the last beam across the half turn")
end)

test("the module is frozen", function()
	eq(table.isfrozen(FixturePose), true, "FixturePose frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " fixture pose test(s) failed: " .. table.concat(failed, "; "))
end
