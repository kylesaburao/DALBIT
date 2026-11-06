--!strict
-- The show core's path-rate check (brief 41 item 5): how fast a head's joints turn to follow a moving target, and how
-- much of a path's size its rate caps allow, so a scene lowers its spread explicitly (reason Downgraded, I12) instead
-- of asking for a path the head can't follow. Used at compile time by BaselineScan and Orbit.
--
-- A rate is measured by a forward difference: the pose at the target (the 2 pi candidate nearest the fixture's rest)
-- and the pose a STEP seconds later along the target's velocity, the second solved nearest the first, and the pan
-- difference taken wrapped into (-pi, pi] (Aim.wrapAngle), so a wrap never reads as a turn. A pose is stateless, so two
-- emitted pans may differ by 2 pi where the nearest-rest candidate changes behind the head; the renderer moves by the
-- wrapped difference, which is what every rate here measures. rates skips a sample whose beam lies within the
-- SINGULAR_COSINE cone of the pan axis: there the pan rate is unbounded for any path that passes the head's foot point
-- (docs/07 "Periodic bounds and singularities"), and the renderer's caps carry that pass; exactRates measures it.
-- Unreachable samples are skipped by both; the scene reports them per frame.
--
-- API:
--   PathRate.STEP, PathRate.SINGULAR_COSINE                 the difference step (seconds) and the skipped cone
--   PathRate.exactRates(fixture, rest, point, velocity) -> (number?, number?)
--       |dpan/dt| and |dtilt/dt| (rad/s) following a target at point moving at velocity (units/s), the pan wrapped;
--       nil when either end is unreachable
--   PathRate.rates(fixture, rest, point, velocity) -> (number?, number?)
--       exactRates, and nil too when the beam is inside the singular cone
--   PathRate.instantRates(fixture, point, velocity) -> (number?, number?, number)
--       the same rates by the exact derivative of the aim (no difference step, no wrap, the same on both branches)
--       and |cos tilt|; nil rates when the target is unreachable, on the pan axis or at the fixture. A fixture's
--       footprint moves the point (Aim.footprintXZ) and scales the velocity's plan x and z the same way, as Aim.aimAt
--       moves the target; without one both are used as given. Allocates nothing, so a scene can measure a dense mesh at
--       compile time
--   PathRate.worldRates(fixture, point, velocity) -> (number?, number?, number)
--       instantRates with the point and velocity taken as final (no footprint applied), for a caller that has already
--       moved them, as BaselineScan does before its reach bound
--   PathRate.ratio(limits, panRate, tiltRate) -> number
--       max(panRate / panVelocity, tiltRate / tiltVelocity): the share of the caps the rates use
--   PathRate.headroom(limits, panRate, tiltRate) -> number
--       min(panVelocity / panRate, tiltVelocity / tiltRate), math.huge for a still path: a path scaled by s turns
--       about s times as fast, so a scale up to headroom * speed share fits the caps the renderer may use (the linear
--       approximation is exact for small paths and documented, not a guarantee near the foot point, where a smaller
--       path can turn faster; the scenes measure per level instead, below)
--   PathRate.levelShares(levels, shareAt) -> { number }
--       a path's worst share of the caps per size level, measured: shares[1] = 0 (a still target) and shares[k + 1] =
--       the max of shares[k] and shareAt(k / levels), so the table is nondecreasing in the size (a smaller path's
--       targets lie inside a larger one's and its velocities are smaller, so its true worst share is no larger); frozen
--   PathRate.allowedScale(shares, wanted, speed) -> number
--       the largest size up to wanted whose share (linear between levels) is at most speed; wanted for an empty table
-- exactRates and rates allocate what Aim.aimAt returns. Pure: no Roblox API, no Kit; requires ShowTypes, Aim and Vec.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.PathRate. Mirror of studio/club/client/Show/PathRate.luau.
local ShowTypes = require("./ShowTypes")
local Aim = require("./Aim")
local Vec = require("./Vec")

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose

local PathRate = {}

-- the forward difference's step in seconds: short against any beat, long against rounding
PathRate.STEP = 1e-3
-- |cos tilt| below this is within about 5.7 degrees of the pan axis, where the pan rate is skipped
PathRate.SINGULAR_COSINE = 0.1

-- the pose at point and the rates following it, or nil when either end is unreachable
local function measured(fixture: Fixture, rest: RestPose, point: Vec3, velocity: Vec3): (RestPose?, number, number)
	local here = Aim.aimAt(fixture, point, rest)
	if not here.ok then
		return nil, 0, 0
	end
	local there = Aim.aimAt(fixture, Vec.add(point, Vec.scale(velocity, PathRate.STEP)), here.value)
	if not there.ok then
		return nil, 0, 0
	end
	local pan = math.abs(Aim.wrapAngle(there.value.pan - here.value.pan)) / PathRate.STEP
	local tilt = math.abs(there.value.tilt - here.value.tilt) / PathRate.STEP
	return here.value, pan, tilt
end

function PathRate.exactRates(fixture: Fixture, rest: RestPose, point: Vec3, velocity: Vec3): (number?, number?)
	local pose, pan, tilt = measured(fixture, rest, point, velocity)
	if pose == nil then
		return nil, nil
	end
	return pan, tilt
end

function PathRate.rates(fixture: Fixture, rest: RestPose, point: Vec3, velocity: Vec3): (number?, number?)
	local pose, pan, tilt = measured(fixture, rest, point, velocity)
	if pose == nil or math.abs(math.cos(pose.tilt)) < PathRate.SINGULAR_COSINE then
		return nil, nil
	end
	return pan, tilt
end

-- the exact rates at a target (px, py, pz) moving at (wx, wy, wz)
local function ratesAt(
	fixture: Fixture,
	px: number,
	py: number,
	pz: number,
	wx: number,
	wy: number,
	wz: number
): (number?, number?, number)
	local limits = fixture.limits
	if limits == nil then
		return nil, nil, 0
	end
	local r, l = fixture.rotation, fixture.position
	local ox, oy, oz = px - l.x, py - l.y, pz - l.z
	local x = r.r00 * ox + r.r10 * oy + r.r20 * oz
	local y = r.r01 * ox + r.r11 * oy + r.r21 * oz
	local z = r.r02 * ox + r.r12 * oy + r.r22 * oz
	local vx = r.r00 * wx + r.r10 * wy + r.r20 * wz
	local vy = r.r01 * wx + r.r11 * wy + r.r21 * wz
	local vz = r.r02 * wx + r.r12 * wy + r.r22 * wz
	local flat = x * x + z * z
	local rho = math.sqrt(flat)
	local length = math.sqrt(flat + y * y)
	if rho < Aim.SINGULAR_HORIZONTAL * length or length <= 0 then
		return nil, nil, 0
	end
	local pan, tilt = math.atan2(x, -z), math.atan2(y, rho)
	if not Aim.reachable(limits, pan, tilt) then
		return nil, nil, rho / length
	end
	local rhoRate = (x * vx + z * vz) / rho
	return math.abs(x * vz - z * vx) / flat, math.abs(rho * vy - y * rhoRate) / (flat + y * y), rho / length
end

function PathRate.worldRates(fixture: Fixture, point: Vec3, velocity: Vec3): (number?, number?, number)
	return ratesAt(fixture, point.x, point.y, point.z, velocity.x, velocity.y, velocity.z)
end

function PathRate.instantRates(fixture: Fixture, point: Vec3, velocity: Vec3): (number?, number?, number)
	local footprint = fixture.footprint
	if footprint == nil then
		return ratesAt(fixture, point.x, point.y, point.z, velocity.x, velocity.y, velocity.z)
	end
	local x, z = Aim.footprintXZ(footprint, point.x, point.z)
	local scale = footprint.scale
	return ratesAt(fixture, x, point.y, z, velocity.x * scale, velocity.y, velocity.z * scale)
end

function PathRate.ratio(limits: Limits, panRate: number, tiltRate: number): number
	return math.max(panRate / limits.panVelocity, tiltRate / limits.tiltVelocity)
end

function PathRate.headroom(limits: Limits, panRate: number, tiltRate: number): number
	local room = math.huge
	if panRate > 0 then
		room = math.min(room, limits.panVelocity / panRate)
	end
	if tiltRate > 0 then
		room = math.min(room, limits.tiltVelocity / tiltRate)
	end
	return room
end

function PathRate.levelShares(levels: number, shareAt: (scale: number) -> number): { number }
	local shares: { number } = { 0 }
	for k = 1, levels do
		shares[k + 1] = math.max(shares[k], shareAt(k / levels))
	end
	return table.freeze(shares)
end

function PathRate.allowedScale(shares: { number }, wanted: number, speed: number): number
	local levels = #shares - 1
	if levels < 1 then
		return wanted
	end
	for k = levels, 1, -1 do
		local lo, hi = shares[k], shares[k + 1]
		local s0 = (k - 1) / levels
		if s0 < wanted and lo <= speed then
			local top = if hi > lo then s0 + (math.min(speed, hi) - lo) / (hi - lo) / levels else k / levels
			return math.min(wanted, top)
		end
	end
	return 0
end

return table.freeze(PathRate)
