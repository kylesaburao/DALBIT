--!strict
-- The show core's path-rate check (brief 41 item 5): how fast a head's joints turn to follow a moving target, and how
-- much of a path's size its rate caps allow, so a scene lowers its spread explicitly (reason Downgraded, I12) instead
-- of asking for a path the head can't follow. Used at compile time by BaselineScan, Orbit, Tide, RingPath and
-- DriftingArcsFamily.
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
--   PathRate.ratio(limits, panRate, tiltRate) -> number
--       max(panRate / panVelocity, tiltRate / tiltVelocity): the share of the caps the rates use
--   PathRate.worstShare(fixture, limits, worst, px, py, pz, vx, vy, vz) -> number
--       worst, or the ratio of the exact derivative's rates at the point and velocity (no difference step, no wrap, the
--       same on both branches) when that is larger and the sample counts: the target is reachable, off the pan axis and
--       outside the SINGULAR_COSINE cone. A fixture's footprint moves the point (Aim.footprintXZ) and scales the
--       velocity's plan x and z the same way, as Aim.aimAt moves the target; without one both are used as given. Those
--       are asked only of a ratio above worst, the one case they can change the result, so a loop over samples returns
--       the same worst as testing every sample. Allocates nothing, so a scene can measure a dense mesh at compile time
--   PathRate.worstWorldShare(fixture, limits, worst, px, py, pz, vx, vy, vz) -> number
--       worstShare with the point and velocity taken as final (no footprint applied), for a caller that has already
--       moved them, as BaselineScan does before its reach bound
--   PathRate.worstSumShare(fixture, limits, worst, px, py, pz, ax, ay, az, bx, by, bz) -> number
--       worstShare with each joint's rate the sum of its rates along the velocities a and b at one point
--   PathRate.worstPairShare(fixture, limits, worstA, worstB, px, py, pz, ax, ay, az, bx, by, bz) -> (number, number)
--       worstShare at one point along the velocity a from worstA and along the velocity b from worstB, the point moved
--       and measured once. Whether the point counts doesn't depend on the velocity, so it is asked at most once
--   PathRate.headroom(limits, panRate, tiltRate) -> number
--       min(panVelocity / panRate, tiltVelocity / tiltRate), math.huge for a still path: a path scaled by s turns
--       about s times as fast, so a scale up to headroom * speed share fits the caps the renderer may use (the linear
--       approximation is exact for small paths and documented, not a guarantee near the foot point, where a smaller
--       path can turn faster; the scenes measure per level instead, below)
--   PathRate.levelShares(levels, shareAt) -> { number }
--       a path's worst share of the caps per size level, measured: shares[1] = 0 (a still target) and shares[k + 1] =
--       the max of shares[k] and shareAt(k / levels, shares[k]), so the table is nondecreasing in the size (a smaller
--       path's targets lie inside a larger one's and its velocities are smaller, so its true worst share is no larger);
--       frozen. The second argument is the floor: a shareAt that is a plain max over samples starts from it as its worst
--       (PathRate.worstShare), since only a sample above it can change the level
--   PathRate.allowedScale(shares, wanted, speed) -> number
--       the largest size up to wanted whose share (linear between levels) is at most speed; wanted for an empty table
-- exactRates and rates allocate what Aim.aimAt returns. Pure: no Roblox API, no Kit; requires ShowTypes, Aim and Vec.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.PathRate. Mirror of studio/club/client/Show/PathRate.luau.
local ShowTypes = require("./ShowTypes")
local Aim = require("./Aim")
local Vec = require("./Vec")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose

local PathRate = {}

-- the per-sample route's calls, read once here instead of through Aim's table on each sample
local footprintXZ = Aim.footprintXZ
local reachable = Aim.reachable

-- the forward difference's step in seconds: short against any beat, long against rounding
PathRate.STEP = 1e-3
-- |cos tilt| below this is within about 5.7 degrees of the pan axis, where the pan rate is skipped
local SINGULAR_COSINE = 0.1
PathRate.SINGULAR_COSINE = SINGULAR_COSINE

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

-- a world point in the fixture's mount frame
local function mountPoint(fixture: Fixture, px: number, py: number, pz: number): (number, number, number)
	local r, l = fixture.rotation, fixture.position
	local ox, oy, oz = px - l.x, py - l.y, pz - l.z
	return r.r00 * ox + r.r10 * oy + r.r20 * oz,
		r.r01 * ox + r.r11 * oy + r.r21 * oz,
		r.r02 * ox + r.r12 * oy + r.r22 * oz
end

-- whether the aim's derivative exists at a mount-frame point: off the pan axis and away from the fixture
local function offAxis(rho: number, length: number): boolean
	return not (rho < Aim.SINGULAR_HORIZONTAL * length or length <= 0)
end

-- the exact |dpan/dt| and |dtilt/dt| at a mount-frame point (flat = x^2 + z^2, rho = sqrt(flat)) for a world velocity
local function jointRates(
	r: Mat3,
	x: number,
	y: number,
	z: number,
	flat: number,
	rho: number,
	wx: number,
	wy: number,
	wz: number
): (number, number)
	local vx = r.r00 * wx + r.r10 * wy + r.r20 * wz
	local vy = r.r01 * wx + r.r11 * wy + r.r21 * wz
	local vz = r.r02 * wx + r.r12 * wy + r.r22 * wz
	local rhoRate = (x * vx + z * vz) / rho
	return math.abs(x * vz - z * vx) / flat, math.abs(rho * vy - y * rhoRate) / (flat + y * y)
end

local function ratio(limits: Limits, panRate: number, tiltRate: number): number
	return math.max(panRate / limits.panVelocity, tiltRate / limits.tiltVelocity)
end
PathRate.ratio = ratio

-- whether a mount-frame point counts for a worst share: off the pan axis and outside the SINGULAR_COSINE cone (>=, so a
-- NaN cosine doesn't count)
local function outsideCone(rho: number, length: number): boolean
	return offAxis(rho, length) and rho / length >= SINGULAR_COSINE
end

-- whether a mount-frame point (squared = x^2 + y^2 + z^2, rho = sqrt(x^2 + z^2)) counts for a worst share: outside the
-- cone and reachable. Asked only of a share above worst, the one case it can change the result, since a sample's result
-- is worst unless all three hold; so a sample at or below worst takes no square root, division or reach check here
local function counts(limits: Limits, x: number, y: number, z: number, rho: number, squared: number): boolean
	return outsideCone(rho, math.sqrt(squared)) and reachable(limits, math.atan2(x, -z), math.atan2(y, rho))
end

function PathRate.worstWorldShare(
	fixture: Fixture,
	limits: Limits,
	worst: number,
	px: number,
	py: number,
	pz: number,
	vx: number,
	vy: number,
	vz: number
): number
	local x, y, z = mountPoint(fixture, px, py, pz)
	local flat = x * x + z * z
	local rho = math.sqrt(flat)
	local pan, tilt = jointRates(fixture.rotation, x, y, z, flat, rho, vx, vy, vz)
	local share = ratio(limits, pan, tilt)
	if share > worst and counts(limits, x, y, z, rho, flat + y * y) then
		return share
	end
	return worst
end

function PathRate.worstShare(
	fixture: Fixture,
	limits: Limits,
	worst: number,
	px: number,
	py: number,
	pz: number,
	vx: number,
	vy: number,
	vz: number
): number
	local footprint = fixture.footprint
	if footprint ~= nil then
		local scale = footprint.scale
		px, pz = footprintXZ(footprint, px, pz)
		vx, vz = vx * scale, vz * scale
	end
	-- Each target of Orbit's, Tide's and RingPath's families at each level comes through here, so this writes out
	-- mountPoint and jointRates, which the compiler won't inline, with their operand order; they stay the formula's
	-- owners. flat + y * y is computed once.
	local r, l = fixture.rotation, fixture.position
	local r00, r01, r02 = r.r00, r.r01, r.r02
	local r10, r11, r12 = r.r10, r.r11, r.r12
	local r20, r21, r22 = r.r20, r.r21, r.r22
	local ox, oy, oz = px - l.x, py - l.y, pz - l.z
	local x = r00 * ox + r10 * oy + r20 * oz
	local y = r01 * ox + r11 * oy + r21 * oz
	local z = r02 * ox + r12 * oy + r22 * oz
	local flat = x * x + z * z
	local rho = math.sqrt(flat)
	local squared = flat + y * y
	local mx = r00 * vx + r10 * vy + r20 * vz
	local my = r01 * vx + r11 * vy + r21 * vz
	local mz = r02 * vx + r12 * vy + r22 * vz
	local rhoRate = (x * mx + z * mz) / rho
	local pan, tilt = math.abs(x * mz - z * mx) / flat, math.abs(rho * my - y * rhoRate) / squared
	local share = ratio(limits, pan, tilt)
	if share > worst and counts(limits, x, y, z, rho, squared) then
		return share
	end
	return worst
end

function PathRate.worstSumShare(
	fixture: Fixture,
	limits: Limits,
	worst: number,
	px: number,
	py: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number
): number
	local footprint = fixture.footprint
	if footprint ~= nil then
		local scale = footprint.scale
		px, pz = footprintXZ(footprint, px, pz)
		ax, az, bx, bz = ax * scale, az * scale, bx * scale, bz * scale
	end
	-- Written out as worstShare is, for DriftingArcsFamily's mesh at each level.
	local r, l = fixture.rotation, fixture.position
	local r00, r01, r02 = r.r00, r.r01, r.r02
	local r10, r11, r12 = r.r10, r.r11, r.r12
	local r20, r21, r22 = r.r20, r.r21, r.r22
	local ox, oy, oz = px - l.x, py - l.y, pz - l.z
	local x = r00 * ox + r10 * oy + r20 * oz
	local y = r01 * ox + r11 * oy + r21 * oz
	local z = r02 * ox + r12 * oy + r22 * oz
	local flat = x * x + z * z
	local rho = math.sqrt(flat)
	local squared = flat + y * y
	local mx = r00 * ax + r10 * ay + r20 * az
	local my = r01 * ax + r11 * ay + r21 * az
	local mz = r02 * ax + r12 * ay + r22 * az
	local rhoRate = (x * mx + z * mz) / rho
	local panA, tiltA = math.abs(x * mz - z * mx) / flat, math.abs(rho * my - y * rhoRate) / squared
	mx = r00 * bx + r10 * by + r20 * bz
	my = r01 * bx + r11 * by + r21 * bz
	mz = r02 * bx + r12 * by + r22 * bz
	rhoRate = (x * mx + z * mz) / rho
	local panB, tiltB = math.abs(x * mz - z * mx) / flat, math.abs(rho * my - y * rhoRate) / squared
	local share = ratio(limits, panA + panB, tiltA + tiltB)
	if share > worst and counts(limits, x, y, z, rho, squared) then
		return share
	end
	return worst
end

function PathRate.worstPairShare(
	fixture: Fixture,
	limits: Limits,
	worstA: number,
	worstB: number,
	px: number,
	py: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number
): (number, number)
	local footprint = fixture.footprint
	if footprint ~= nil then
		local scale = footprint.scale
		px, pz = footprintXZ(footprint, px, pz)
		ax, az, bx, bz = ax * scale, az * scale, bx * scale, bz * scale
	end
	-- Written out as worstShare is, for ConvergingSpiralFamily's mesh.
	local r, l = fixture.rotation, fixture.position
	local r00, r01, r02 = r.r00, r.r01, r.r02
	local r10, r11, r12 = r.r10, r.r11, r.r12
	local r20, r21, r22 = r.r20, r.r21, r.r22
	local ox, oy, oz = px - l.x, py - l.y, pz - l.z
	local x = r00 * ox + r10 * oy + r20 * oz
	local y = r01 * ox + r11 * oy + r21 * oz
	local z = r02 * ox + r12 * oy + r22 * oz
	local flat = x * x + z * z
	local rho = math.sqrt(flat)
	local squared = flat + y * y
	local mx = r00 * ax + r10 * ay + r20 * az
	local my = r01 * ax + r11 * ay + r21 * az
	local mz = r02 * ax + r12 * ay + r22 * az
	local rhoRate = (x * mx + z * mz) / rho
	local shareA = ratio(limits, math.abs(x * mz - z * mx) / flat, math.abs(rho * my - y * rhoRate) / squared)
	mx = r00 * bx + r10 * by + r20 * bz
	my = r01 * bx + r11 * by + r21 * bz
	mz = r02 * bx + r12 * by + r22 * bz
	rhoRate = (x * mx + z * mz) / rho
	local shareB = ratio(limits, math.abs(x * mz - z * mx) / flat, math.abs(rho * my - y * rhoRate) / squared)
	local aboveA, aboveB = shareA > worstA, shareB > worstB
	if (aboveA or aboveB) and counts(limits, x, y, z, rho, squared) then
		return if aboveA then shareA else worstA, if aboveB then shareB else worstB
	end
	return worstA, worstB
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

function PathRate.levelShares(levels: number, shareAt: (scale: number, floor: number) -> number): { number }
	local shares: { number } = { 0 }
	for k = 1, levels do
		shares[k + 1] = math.max(shares[k], shareAt(k / levels, shares[k]))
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
