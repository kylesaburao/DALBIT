--!strict
-- The show core's ring paths (brief 41 item 15): a target on an ellipse round a zone's floor centre at an angle (in
-- turns) and a radius share, and the share of a head's rate caps that following it takes when both the angle and the
-- radius move. The orbit-based families (converging_spiral, breathing_crown, radial_crown) place and rate-check their
-- targets through it, so the radius derivative counts in the motor demand (archive docs/07, "Breathing crown").
--
-- A ring is a zone's floor centre (c.x, c.y - h.y, c.z) with radii h.x and h.z (radius share 1 is the zone's rim). At
-- angle a turns and radius share rho the target is Patterns.orbit(centre, rho h.x, rho h.z, a, 0), and its velocity
-- with angle rate a' (turns per second) and radius rate rho' (shares per second) is
-- (h.x (rho' cos A - rho A' sin A), 0, h.z (rho' sin A + rho A' cos A)) with A = 2 pi a, A' = 2 pi a'.
--
-- API:
--   RingPath.of(zone) -> Ring                                                the zone's floor ring
--   RingPath.point(ring, turns, rho) -> Vec3                                 the target (allocates Patterns.orbit's)
--   RingPath.share(fixture, ring, turns, turnRate, rho, rhoRate) -> number
--       max(pan rate / pan cap, tilt rate / tilt cap) following the moving target, by PathRate.instantRates (exact,
--       linear in the rates); 0 without limits, for an unreachable target and inside PathRate.SINGULAR_COSINE's cone
--       round the pan axis (that pass is the renderer's caps', as Orbit's). Allocates one velocity record and the
--       point: compile time only.
--   RingPath.worstShare(fixture, ring, turns, turnRate, rho, rhoRate, worst) -> number
--       worst, or the same share when it is larger (PathRate.worstShare, so an unreachable target costs a reach check
--       only when its share would raise worst); worst without limits. Allocates nothing
--   RingPath.rateScale(worst, budget, motionScale) -> (number, boolean)
--       the largest factor up to motionScale whose rates (worst share times the factor, rates being linear in the
--       path's speed) stay within budget, and whether it is below motionScale (the caller's reason Downgraded, I12)
--   RingPath.aim(fixture, rest, ring, turns, rho, motionScale, reason) -> (pan?, tilt?, speed, reason?)
--       the pose at the target nearest the rest (Aim.aimAt), speed share motionScale; an unreachable target gives nil
--       with Aim's reason, never a clamped pose (I12). Allocates Patterns.orbit's records and Aim.aimAt's result.
-- Pure: no Roblox API, no Kit; requires ShowTypes, Aim, PathRate, Patterns and Vec. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.RingPath. Mirror of studio/club/client/Show/RingPath.luau.
local ShowTypes = require("./ShowTypes")
local Aim = require("./Aim")
local PathRate = require("./PathRate")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type Vec3 = ShowTypes.Vec3
type Zone = ShowTypes.Zone
type Fixture = ShowTypes.Fixture
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason

-- a zone's floor ring: its centre and its radii at radius share 1
export type Ring = { center: Vec3, radiusX: number, radiusZ: number }

local TAU = 2 * math.pi

local RingPath = {}

function RingPath.of(zone: Zone): Ring
	local c, h = zone.center, zone.halfExtents
	return table.freeze({ center = Vec.new(c.x, c.y - h.y, c.z), radiusX = h.x, radiusZ = h.z })
end

function RingPath.point(ring: Ring, turns: number, rho: number): Vec3
	return Patterns.orbit(ring.center, ring.radiusX * rho, ring.radiusZ * rho, turns, 0)
end

function RingPath.share(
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
	local pan, tilt, cosTilt = PathRate.instantRates(fixture, RingPath.point(ring, turns, rho), velocity)
	if pan == nil or tilt == nil or cosTilt < PathRate.SINGULAR_COSINE then
		return 0
	end
	return PathRate.ratio(limits, pan, tilt)
end

function RingPath.worstShare(
	fixture: Fixture,
	ring: Ring,
	turns: number,
	turnRate: number,
	rho: number,
	rhoRate: number,
	worst: number
): number
	local limits = fixture.limits
	if limits == nil then
		return worst
	end
	local a, w = TAU * turns, TAU * turnRate
	local c, s = math.cos(a), math.sin(a)
	local center, rx, rz = ring.center, ring.radiusX, ring.radiusZ
	-- RingPath.point's target (Patterns.orbit at height 0), with its operand order
	local px, py, pz = center.x + rx * rho * c, center.y + 0, center.z + rz * rho * s
	local vx, vz = rx * (rhoRate * c - rho * w * s), rz * (rhoRate * s + rho * w * c)
	return PathRate.worstShare(fixture, limits, worst, px, py, pz, vx, 0, vz)
end

function RingPath.rateScale(worst: number, budget: number, motionScale: number): (number, boolean)
	if worst <= 0 then
		return motionScale, false
	end
	local factor = math.clamp(budget / worst, 0, motionScale)
	return factor, factor < motionScale
end

function RingPath.aim(
	fixture: Fixture,
	rest: RestPose,
	ring: Ring,
	turns: number,
	rho: number,
	motionScale: number,
	reason: Reason?
): (number?, number?, number, Reason?)
	local pose = Aim.aimAt(fixture, RingPath.point(ring, turns, rho), rest)
	if not pose.ok then
		return nil, nil, motionScale, pose.reason
	end
	return pose.value.pan, pose.value.tilt, motionScale, reason
end

return table.freeze(RingPath)
