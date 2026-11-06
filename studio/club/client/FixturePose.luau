--!strict
-- A venue rig's fixtures as the show core asks for them (brief 42 answers 143 and 144): the pure half of the renderer
-- for a rig with no ClubRig script (StadiumRig, VenueRigSession). It turns one frame's intents into what a fixture
-- shows: a moving head's pan and tilt, slewed under its manifest limits, and its light; a laser beam's level and its
-- yaw across its built fan. Pure Luau, no Roblox API: the intents, limits and values are passed in.
-- Conventions (Show/Aim): mount-local neutral beam -Z, pan positive toward +X about local Y, tilt positive up, in
-- radians; the mount frame is the head's built Pan and Tilt Pivots (Kit.yaw of the fixture's Yaw).
--   FixturePose.rest(rest) -> Pose
--     a head's pose at its manifest rest (rest.pan, rest.tilt), standing still
--   FixturePose.step(pose, intent, limits, dt) -> boolean
--     moves pose toward the intent's aim for dt seconds and says whether it moved. Each axis slews by the shared slew
--     (RaveMoments.slew, ClubRave.slew) at its limit's velocity times the intent's speed share (1 when the intent
--     gives none, held to 0..1) under its limit's acceleration. A nil pan or tilt keeps that axis' last aim; the aim is
--     clamped into the limits' range. An intent that isn't valid keeps the whole aim
--   FixturePose.joints(pose, rest) -> (number, number)
--     the turns that pose the built head from its rest: the Pan model about its Pivot's Y (phi = -(pan - rest.pan), so
--     a positive pan turns the beam toward +X) and the Tilt model about its Pivot's X (theta = tilt - rest.tilt). True
--     for a head built at its rest with its Pivots in the mount frame, as the stadium's heads are (rest pan 0, straight
--     down)
--   FixturePose.light(intent, colour, steps, out, boost?) -> Light
--     the head's light into out (no allocation), returned: level the intent's intensity held to 0..1 in 1 / steps
--     steps, times boost (the level's FlashBoost on a flash, so over 1 then; nil: 1) (0 for an intent that isn't valid), on while level > 0, the colour (r, g, b) the one given (linear RGB, the
--     caller's resolved colour: VenueColours.head) in the same steps per channel, angle the SpotLight angle in degrees
--     from the intent's beamWidth (radians, its full cone, held to 0..180), nil when the intent gives none (the built
--     angle stays)
--   FixturePose.level(intensity, steps, boost?) -> number
--     an intensity held to 0..1, times boost (nil: 1), in 1 / steps steps
--   FixturePose.rayLevel(ray, steps) -> number
--     a laser ray's level: level(ray.intensity, steps), 0 for no ray or one that isn't valid
--   FixturePose.fan(first, last) -> (centre, half)
--     a laser's built fan from its first and last beams' plan yaws (radians): its centre and half its span, signed so
--     centre - half is the first beam's yaw and centre + half the last's (the span the shorter way round)
--   FixturePose.rayYaw(x, centre, half) -> number
--     a ray's yaw across the fan: centre + x * half, x held to -1..1, so x = -1 is the first beam's built yaw and 1 the
--     last's
-- Allocation: step, joints, level, rayLevel, fan and rayYaw allocate nothing; light writes into the caller's record.
-- Test: studio/club/tests/show/fixture_pose.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.FixturePose. Mirror of studio/club/client/FixturePose.luau.
local Aim = require("./Show/Aim")
local RaveMoments = require("./RaveMoments")
local ShowTypes = require("./Show/ShowTypes")

type FixtureIntent = ShowTypes.FixtureIntent
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type Vec3 = ShowTypes.Vec3
type LaserRay = { intensity: number, valid: boolean }

-- a head's shown pose: its pan and tilt (radians, the mount frame) and each axis' speed (rad/s), kept for the slew
export type Pose = { pan: number, tilt: number, panVel: number, tiltVel: number }
-- a head's light this frame
export type Light = { on: boolean, level: number, r: number, g: number, b: number, angle: number? }

-- the SpotLight angle's range, degrees (Roblox's)
local ANGLE_MAX = 180

local FixturePose = {}

function FixturePose.rest(rest: RestPose): Pose
	return { pan = rest.pan, tilt = rest.tilt, panVel = 0, tiltVel = 0 }
end

-- one axis: from the shown angle toward target, its velocity kept; the new angle and velocity
local function axis(at: number, vel: number, target: number, rate: number, accel: number, dt: number): (number, number)
	local d, v = RaveMoments.slew(target - at, vel, rate, accel, dt)
	return at + d, v
end

function FixturePose.step(pose: Pose, intent: FixtureIntent, limits: Limits, dt: number): boolean
	local pan, tilt = pose.pan, pose.tilt
	local wantPan, wantTilt = pan, tilt
	if intent.valid then
		if intent.pan ~= nil then
			wantPan = intent.pan
		end
		if intent.tilt ~= nil then
			wantTilt = intent.tilt
		end
	end
	wantPan = math.clamp(wantPan, limits.panMin, limits.panMax)
	wantTilt = math.clamp(wantTilt, limits.tiltMin, limits.tiltMax)
	local share = math.clamp(if intent.speed ~= nil then intent.speed else 1, 0, 1)
	pose.pan, pose.panVel = axis(pan, pose.panVel, wantPan, limits.panVelocity * share, limits.panAcceleration, dt)
	pose.tilt, pose.tiltVel =
		axis(tilt, pose.tiltVel, wantTilt, limits.tiltVelocity * share, limits.tiltAcceleration, dt)
	return pose.pan ~= pan or pose.tilt ~= tilt
end

function FixturePose.joints(pose: Pose, rest: RestPose): (number, number)
	return -(pose.pan - rest.pan), pose.tilt - rest.tilt
end

function FixturePose.level(intensity: number, steps: number, boost: number?): number
	local held = math.clamp(intensity, 0, 1)
	return math.round((if boost ~= nil then held * boost else held) * steps) / steps
end

function FixturePose.light(intent: FixtureIntent, colour: Vec3, steps: number, out: Light, boost: number?): Light
	local level = if intent.valid then FixturePose.level(intent.intensity, steps, boost) else 0
	out.on, out.level = level > 0, level
	out.r, out.g, out.b =
		FixturePose.level(colour.x, steps), FixturePose.level(colour.y, steps), FixturePose.level(colour.z, steps)
	local width = intent.beamWidth
	out.angle = if width ~= nil then math.clamp(math.deg(width), 0, ANGLE_MAX) else nil
	return out
end

function FixturePose.rayLevel(ray: LaserRay?, steps: number): number
	if ray == nil or not ray.valid then
		return 0
	end
	return FixturePose.level(ray.intensity, steps)
end

function FixturePose.fan(first: number, last: number): (number, number)
	local half = Aim.wrapAngle(last - first) / 2
	return first + half, half
end

function FixturePose.rayYaw(x: number, centre: number, half: number): number
	return centre + math.clamp(x, -1, 1) * half
end

return table.freeze(FixturePose)
