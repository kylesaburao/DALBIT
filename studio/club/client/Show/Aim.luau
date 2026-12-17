--!strict
-- The show core's moving-head aim (brief 41 item 4): the forward direction of a pan and tilt, the mount transforms,
-- and the inverse aim that picks the nearest reachable pan and tilt for a target, a port of the archive's
-- reference/psc/geometry.py (docs/07-moving-head-solvers.md "Optical direction and inverse aim").
--
-- Conventions (ShowTypes): mount-local neutral beam -Z, pan positive toward +X about local Y, tilt positive up;
-- direction(pan, tilt) = (sin pan cos tilt, sin tilt, -cos pan cos tilt); v_world = R * v_local, so a world target
-- P seen from a fixture at L has the local direction normalize(R^T (P - L)). Fixture.position is the aim origin.
--
-- API:
--   Aim.direction(pan, tilt) -> Vec3                       mount-local unit direction
--   Aim.toLocal(rotation, v) -> Vec3 / Aim.toWorld(rotation, v) -> Vec3   R^T v and R v
--   Aim.localTarget(fixture, worldPoint) -> Outcome<Vec3>   the local unit direction; UndefinedDirection when the
--                                                           point is at the fixture, InvalidInput when non-finite
--   Aim.inverse(localDir, previous, limits) -> Outcome<RestPose>
--       every equivalent branch (pan, tilt) and (pan + pi, pi - tilt), each wrapped by 2 pi inside the limits with a
--       WRAP_SLACK margin, then the one nearest previous by (dpan^2 + dtilt^2), ties to the smaller (pan, tilt).
--       Within SINGULAR_HORIZONTAL of straight up or down the pan stays at previous pan clipped to the pan range.
--       No branch inside the limits is Unreachable: the pose is never clamped to point somewhere else (I12).
--   Aim.reachable(limits, pan, tilt) -> boolean            whether inverse finds a pose for the direction of
--                                                           (pan, tilt): a wrap of either branch inside the limits
--                                                           (valid limits; allocates nothing)
--   Aim.footprintXZ(footprint, x, z) -> (x, z)              a target's plan x and z inside a head's own floor area
--                                                           (ShowTypes.Footprint); the height stays; allocates nothing
--   Aim.aimAt(fixture, worldPoint, previous) -> Outcome<RestPose>   aimAtWorld at the target, moved by footprintXZ when
--                                                           the fixture has a footprint; without one the very point
--   Aim.worldPose(fixture, x, y, z, previous) -> pan?, tilt?, reason?  aimAtWorld's scalar result, no allocations
--   Aim.aimAtWorld(fixture, worldPoint, previous) -> Outcome<RestPose>   localTarget then inverse with the fixture's
--                                                           limits, the point taken as final (no footprint applied);
--                                                           MissingCapability without Aim or limits
--   Aim.wrapAngle(angle) -> number                          the angle wrapped into (-pi, pi]: the turn a pan
--                                                           difference stands for, since poses may differ by 2 pi
--   Aim.worldPoint(fixture, pan, tilt, throw) -> Vec3       the point throw units along the beam from the fixture
--   Aim.worldPointInto(fixture, pan, tilt, throw, out) -> Vec3   the same point written into out, which it returns;
--                                                           allocates nothing
--   Aim.reflect(point, planePoint, normal) -> Outcome<Vec3> the mirror image across a plane; InvalidInput for a
--                                                           zero or non-finite normal
-- Each other call allocates only its result record. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames and Vec.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Aim. Mirror of studio/club/client/Show/Aim.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Vec = require("./Vec")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Footprint = ShowTypes.Footprint
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason
type Outcome<T> = ShowTypes.Outcome<T>

local REASON = ShowNames.Reason
local TAU = 2 * math.pi

local Aim = {}

-- the margin a wrapped angle may sit outside a limit and still count as inside it, in radians
Aim.WRAP_SLACK = 1e-12
-- the horizontal length of a unit direction below which it is straight up or down (the pan is then free)
Aim.SINGULAR_HORIZONTAL = 1e-10
-- the most 2 pi wraps one axis range may hold; a broader range is invalid input
Aim.MAX_WRAPS = 10000

function Aim.wrapAngle(angle: number): number
	local wrapped = angle - TAU * math.floor((angle + math.pi) / TAU)
	return if wrapped <= -math.pi then wrapped + TAU else wrapped
end

function Aim.direction(pan: number, tilt: number): Vec3
	return Vec.new(math.sin(pan) * math.cos(tilt), math.sin(tilt), -math.cos(pan) * math.cos(tilt))
end

-- R^T v: a world vector in the mount's local frame
local function toLocal(r: Mat3, x: number, y: number, z: number): (number, number, number)
	return r.r00 * x + r.r10 * y + r.r20 * z, r.r01 * x + r.r11 * y + r.r21 * z, r.r02 * x + r.r12 * y + r.r22 * z
end

function Aim.toLocal(r: Mat3, v: Vec3): Vec3
	return Vec.new(toLocal(r, v.x, v.y, v.z))
end

-- R v: a mount-local vector in world
function Aim.toWorld(r: Mat3, v: Vec3): Vec3
	return Vec.new(
		r.r00 * v.x + r.r01 * v.y + r.r02 * v.z,
		r.r10 * v.x + r.r11 * v.y + r.r12 * v.z,
		r.r20 * v.x + r.r21 * v.y + r.r22 * v.z
	)
end

local function localTarget(fixture: Fixture, x: number, y: number, z: number): (number?, number, number, Reason?)
	local p = fixture.position
	local dx, dy, dz = x - p.x, y - p.y, z - p.z
	if not Vec.finite(dx) or not Vec.finite(dy) or not Vec.finite(dz) then
		return nil, 0, 0, REASON.InvalidInput
	end
	local ux, uy, uz = Vec.unitXYZ(toLocal(fixture.rotation, dx, dy, dz))
	return ux, uy, uz, if ux == nil then REASON.UndefinedDirection else nil
end

function Aim.localTarget(fixture: Fixture, worldPoint: Vec3): Outcome<Vec3>
	local x, y, z, reason = localTarget(fixture, worldPoint.x, worldPoint.y, worldPoint.z)
	if x == nil then
		return { ok = false, reason = reason :: Reason }
	end
	return { ok = true, value = Vec.new(x, y, z) }
end

-- the first and last 2 pi wrap counts k with lo <= angle + k tau <= hi (within WRAP_SLACK); nil for a range too broad.
-- The caller has checked the angle and limits are finite and ordered. k0 > k1 means no wrap is inside.
local function wrapRange(angle: number, lo: number, hi: number): (number?, number)
	local k0 = math.ceil((lo - angle - Aim.WRAP_SLACK) / TAU)
	local k1 = math.floor((hi - angle + Aim.WRAP_SLACK) / TAU)
	if k1 - k0 > Aim.MAX_WRAPS then
		return nil, 0
	end
	return k0, k1
end

-- whether candidate (pan, tilt) beats the best so far: nearer previous, then the smaller pan, then the smaller tilt
local function better(
	pan: number,
	tilt: number,
	cost: number,
	bestPan: number?,
	bestTilt: number,
	bestCost: number
): boolean
	if bestPan == nil or cost < bestCost then
		return true
	end
	if cost > bestCost then
		return false
	end
	return pan < bestPan or (pan == bestPan and tilt < bestTilt)
end

local function limitsValid(l: Limits): boolean
	return Vec.finite(l.panMin)
		and Vec.finite(l.panMax)
		and Vec.finite(l.tiltMin)
		and Vec.finite(l.tiltMax)
		and l.panMin <= l.panMax
		and l.tiltMin <= l.tiltMax
end

-- the nearest of the candidates (pan + kp tau, tilt + kt tau) for kp in [p0, p1], kt in [t0, t1], against best so far
local function scan(
	pan: number,
	p0: number,
	p1: number,
	tilt: number,
	t0: number,
	t1: number,
	previous: RestPose,
	bestPan: number?,
	bestTilt: number,
	bestCost: number
): (number?, number, number)
	for kp = p0, p1 do
		local candidatePan = pan + kp * TAU
		for kt = t0, t1 do
			local candidateTilt = tilt + kt * TAU
			local dp, dt = candidatePan - previous.pan, candidateTilt - previous.tilt
			local cost = dp * dp + dt * dt
			if better(candidatePan, candidateTilt, cost, bestPan, bestTilt, bestCost) then
				bestPan, bestTilt, bestCost = candidatePan, candidateTilt, cost
			end
		end
	end
	return bestPan, bestTilt, bestCost
end

-- the nearest reachable pose: at the singularity the clipped previous pan with every tilt wrap of straight up or down,
-- elsewhere both branches with every wrap of each axis; nil best when none is inside, false when a range is too broad
local function nearest(x: number, y: number, z: number, previous: RestPose, limits: Limits): (boolean, number?, number)
	local horizontal = math.sqrt(x * x + z * z)
	if horizontal < Aim.SINGULAR_HORIZONTAL then
		local pan = math.clamp(previous.pan, limits.panMin, limits.panMax)
		local tilt = if y < 0 then -math.pi / 2 else math.pi / 2
		local t0, t1 = wrapRange(tilt, limits.tiltMin, limits.tiltMax)
		if t0 == nil then
			return false, nil, 0
		end
		local bestPan, bestTilt = scan(pan, 0, 0, tilt, t0, t1, previous, nil, 0, math.huge)
		return true, bestPan, bestTilt
	end
	local pan, tilt = math.atan2(x, -z), math.atan2(y, horizontal)
	local flipPan, flipTilt = pan + math.pi, math.pi - tilt
	local p0, p1 = wrapRange(pan, limits.panMin, limits.panMax)
	local t0, t1 = wrapRange(tilt, limits.tiltMin, limits.tiltMax)
	local q0, q1 = wrapRange(flipPan, limits.panMin, limits.panMax)
	local s0, s1 = wrapRange(flipTilt, limits.tiltMin, limits.tiltMax)
	if p0 == nil or t0 == nil or q0 == nil or s0 == nil then
		return false, nil, 0
	end
	local bestPan, bestTilt, bestCost = scan(pan, p0, p1, tilt, t0, t1, previous, nil, 0, math.huge)
	bestPan, bestTilt = scan(flipPan, q0, q1, flipTilt, s0, s1, previous, bestPan, bestTilt, bestCost)
	return true, bestPan, bestTilt
end

local function inverse(x: number, y: number, z: number, previous: RestPose, limits: Limits): (number?, number?, Reason?)
	if
		not Vec.finite(x)
		or not Vec.finite(y)
		or not Vec.finite(z)
		or not Vec.finite(previous.pan)
		or not Vec.finite(previous.tilt)
		or not limitsValid(limits)
	then
		return nil, nil, REASON.InvalidInput
	end
	local dx, dy, dz = Vec.unitXYZ(x, y, z)
	if dx == nil then
		return nil, nil, REASON.UndefinedDirection
	end
	local searched, pan, tilt = nearest(dx, dy, dz, previous, limits)
	if not searched then
		return nil, nil, REASON.InvalidInput
	end
	if pan == nil then
		return nil, nil, REASON.Unreachable
	end
	return pan, tilt, nil
end

local function outcome(pan: number?, tilt: number?, reason: Reason?): Outcome<RestPose>
	if reason ~= nil then
		return { ok = false, reason = reason }
	end
	return { ok = true, value = { pan = pan :: number, tilt = tilt :: number } }
end

function Aim.inverse(localDir: Vec3, previous: RestPose, limits: Limits): Outcome<RestPose>
	return outcome(inverse(localDir.x, localDir.y, localDir.z, previous, limits))
end

-- whether some 2 pi wrap of (pan, tilt) lies inside the limits on both axes
local function inside(limits: Limits, pan: number, tilt: number): boolean
	local p0, p1 = wrapRange(pan, limits.panMin, limits.panMax)
	local t0, t1 = wrapRange(tilt, limits.tiltMin, limits.tiltMax)
	return p0 ~= nil and t0 ~= nil and p0 <= p1 and t0 <= t1
end

function Aim.reachable(limits: Limits, pan: number, tilt: number): boolean
	return inside(limits, pan, tilt) or inside(limits, pan + math.pi, math.pi - tilt)
end

function Aim.footprintXZ(footprint: Footprint, x: number, z: number): (number, number)
	local pivot, centre, scale = footprint.pivot, footprint.centre, footprint.scale
	return centre.x + (x - pivot.x) * scale, centre.z + (z - pivot.z) * scale
end

function Aim.worldPose(
	fixture: Fixture,
	x: number,
	y: number,
	z: number,
	previous: RestPose
): (number?, number?, Reason?)
	local limits = fixture.limits
	if limits == nil or table.find(fixture.capabilities, ShowNames.Capability.Aim) == nil then
		return nil, nil, REASON.MissingCapability
	end
	local dx, dy, dz, reason: Reason? = localTarget(fixture, x, y, z)
	if dx == nil then
		return nil, nil, reason
	end
	return inverse(dx, dy, dz, previous, limits)
end

function Aim.aimAtWorld(fixture: Fixture, worldPoint: Vec3, previous: RestPose): Outcome<RestPose>
	return outcome(Aim.worldPose(fixture, worldPoint.x, worldPoint.y, worldPoint.z, previous))
end

function Aim.aimAt(fixture: Fixture, worldPoint: Vec3, previous: RestPose): Outcome<RestPose>
	local footprint = fixture.footprint
	if footprint == nil then
		return Aim.aimAtWorld(fixture, worldPoint, previous)
	end
	local x, z = Aim.footprintXZ(footprint, worldPoint.x, worldPoint.z)
	return Aim.aimAtWorld(fixture, Vec.new(x, worldPoint.y, z), previous)
end

function Aim.worldPointInto(fixture: Fixture, pan: number, tilt: number, throw: number, out: Vec3): Vec3
	local ct = math.cos(tilt)
	local dx, dy, dz = math.sin(pan) * ct, math.sin(tilt), -math.cos(pan) * ct
	local r, p = fixture.rotation, fixture.position
	out.x = p.x + (r.r00 * dx + r.r01 * dy + r.r02 * dz) * throw
	out.y = p.y + (r.r10 * dx + r.r11 * dy + r.r12 * dz) * throw
	out.z = p.z + (r.r20 * dx + r.r21 * dy + r.r22 * dz) * throw
	return out
end

function Aim.worldPoint(fixture: Fixture, pan: number, tilt: number, throw: number): Vec3
	return Aim.worldPointInto(fixture, pan, tilt, throw, Vec.new(0, 0, 0))
end

function Aim.reflect(point: Vec3, planePoint: Vec3, normal: Vec3): Outcome<Vec3>
	local n = Vec.unit(normal)
	if n == nil or not Vec.isFinite(point) or not Vec.isFinite(planePoint) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	return { ok = true, value = Vec.sub(point, Vec.scale(n, 2 * Vec.dot(Vec.sub(point, planePoint), n))) }
end

return table.freeze(Aim)
