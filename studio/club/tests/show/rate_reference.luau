--!strict
-- The show tests' readable rate reference (not a suite; baselinerate.luau and spiral.luau require it): the exact joint
-- rates of a head following a moving target, and a ring path's share of the caps, written out sample by sample. Their
-- values are what the tests hold PathRate.worstShare, PathRate.worstWorldShare, PathRate.worstSumShare and
-- RingPath.worstShare to. Production uses those allocation-free worst-share routes and never requires this module.
--
-- API:
--   RateReference.instantRates(fixture, point, velocity) -> (number?, number?, number)
--       |dpan/dt| and |dtilt/dt| (rad/s) by the exact derivative of the aim (no difference step, no wrap, the same on
--       both branches) and |cos tilt|; nil rates when the target is unreachable, on the pan axis or at the fixture. A
--       fixture's footprint moves the point (Aim.footprintXZ) and scales the velocity's plan x and z the same way, as
--       Aim.aimAt moves the target; without one both are used as given
--   RateReference.worldRates(fixture, point, velocity) -> (number?, number?, number)
--       instantRates with the point and velocity taken as final (no footprint applied)
--   RateReference.ringShare(fixture, ring, turns, turnRate, rho, rhoRate) -> number
--       max(pan rate / pan cap, tilt rate / tilt cap) following the moving ring target, by instantRates (exact, linear
--       in the rates); 0 without limits, for an unreachable target and inside PathRate.SINGULAR_COSINE's cone round the
--       pan axis
-- Pure: no Roblox API, no Kit; requires ShowTypes, Aim, PathRate, RingPath and Vec.
local ShowTypes = require("../../client/Show/ShowTypes")
local Aim = require("../../client/Show/Aim")
local PathRate = require("../../client/Show/PathRate")
local RingPath = require("../../client/Show/RingPath")
local Vec = require("../../client/Show/Vec")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Ring = RingPath.Ring

local TAU = 2 * math.pi

local RateReference = {}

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
	local x, y, z = mountPoint(fixture, px, py, pz)
	local flat = x * x + z * z
	local rho = math.sqrt(flat)
	local length = math.sqrt(flat + y * y)
	if not offAxis(rho, length) then
		return nil, nil, 0
	end
	if not Aim.reachable(limits, math.atan2(x, -z), math.atan2(y, rho)) then
		return nil, nil, rho / length
	end
	local pan, tilt = jointRates(fixture.rotation, x, y, z, flat, rho, wx, wy, wz)
	return pan, tilt, rho / length
end

function RateReference.worldRates(fixture: Fixture, point: Vec3, velocity: Vec3): (number?, number?, number)
	return ratesAt(fixture, point.x, point.y, point.z, velocity.x, velocity.y, velocity.z)
end

function RateReference.instantRates(fixture: Fixture, point: Vec3, velocity: Vec3): (number?, number?, number)
	local footprint = fixture.footprint
	if footprint == nil then
		return ratesAt(fixture, point.x, point.y, point.z, velocity.x, velocity.y, velocity.z)
	end
	local x, z = Aim.footprintXZ(footprint, point.x, point.z)
	local scale = footprint.scale
	return ratesAt(fixture, x, point.y, z, velocity.x * scale, velocity.y, velocity.z * scale)
end

function RateReference.ringShare(
	fixture: Fixture,
	ring: Ring,
	turns: number,
	turnRate: number,
	rho: number,
	rhoRate: number
): number
	local limits = fixture.limits
	if limits == nil then
		return 0
	end
	local a, w = TAU * turns, TAU * turnRate
	local c, s = math.cos(a), math.sin(a)
	local velocity = Vec.new(ring.radiusX * (rhoRate * c - rho * w * s), 0, ring.radiusZ * (rhoRate * s + rho * w * c))
	local pan, tilt, cosTilt = RateReference.instantRates(fixture, RingPath.point(ring, turns, rho), velocity)
	if pan == nil or tilt == nil or cosTilt < PathRate.SINGULAR_COSINE then
		return 0
	end
	return PathRate.ratio(limits, pan, tilt)
end

return table.freeze(RateReference)
