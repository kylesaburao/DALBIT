--!strict
-- The show core's BASELINE aim (brief 41 item 5, answer 7): today's ClubRig scan as a pure function of song time, the
-- same on every client, as ShowTypes.BaselineScan defines it. At song time t, with E the smoothed energy:
--   - spread = spreadMin + (1 - spreadMin) E and speed share = (speedMin + (1 - speedMin) E) * speedScale (nil: 1),
--     a share of the fixture's own limits;
--   - a zone's target is (c.x + h.x spread sin(2 pi t / period + phi), c.y - h.y, c.z + h.z spread
--     sin(2 pi t / (period ratio) + phi)), at the zone's floor, phi = 2 pi Fixture.phase;
--   - a fixture listed in alternates blends toward its alternate zone's target by the weight w(t): with u = t mod
--     alternatePeriod and d = alternateDuty alternatePeriod, w = smooth5(u / alternateBlend) for u < d, else
--     1 - smooth5((u - d) / alternateBlend) (Motion.smooth5). w is continuous when alternateBlend <= d and
--     alternateBlend <= alternatePeriod - d; a duty of 0 never alternates and a duty of 1 always does;
--   - the reach bound, when scan.reach is set: with o the fixture's position, dy = y - o.y, d the plan distance from o
--     to the target and r = sqrt(max(reach^2 - dy^2, 0)), a target with d > r moves along the floor plane, toward the
--     fixture's floor point (o.x, y, o.z) in its own plan direction, to plan distance r, so its beam is exactly reach
--     long. Where |dy| >= reach no floor point is in reach and the target is the fixture's floor point, the nearest
--     the floor offers. A fixture's footprint (Aim.footprintXZ) moves the target after the alternate blend and before
--     this bound, so the aim takes the bounded point as final (Aim.aimAtWorld) and the footprint applies once. The
--     bound applies to the final target, after the alternate blend, on every zone; a target
--     already in reach is untouched. This is ClubRig's HeadRange floor approach (ClubRig.client.luau: a pit target
--     beyond the head's Range comes in along the floor to sqrt(Range^2 - reach.Y^2) from the point under the head,
--     same strict comparison, same height kept); ClubRig skips it for a VIP target, which its box keeps in reach, so
--     the two agree wherever the alternate zone is in reach. scan.reach nil leaves every target as it is;
--   - pan and tilt are Aim.aimAt's pose nearest the fixture's rest, so the pose is stateless: the same target gives
--     the same pose whatever came before. Two consecutive poses may differ by 2 pi in pan where the nearest-rest
--     candidate changes behind the head; the renderer moves by the wrapped difference (Aim.wrapAngle), and every rate
--     here is measured that way. An unreachable target gives pan and tilt nil with reason Unreachable, never a
--     clamped pose (I12); another aim failure passes its own reason through;
--   - the rate check, an opt-in on while scan.limitSpread is true: at prepare, each zone's scan is measured at LEVELS
--     spreads k / LEVELS, each over a GRID by GRID mesh of the two sine phases with the path's analytic velocity
--     (the footprint applied as the aim applies it, then PathRate.worldRates; samples inside PathRate.SINGULAR_COSINE's cone round the pan axis are skipped, so those
--     passes are left to the renderer, and unreachable samples are skipped as aim reports them), and
--     keeps the worst share of the caps per level, made nondecreasing in the spread (PathRate.levelShares). Per frame
--     the allowed spread is PathRate.allowedScale: the largest whose share (linear between levels) is at most speed,
--     speed = speed share * the comfort motion scale; the spread is min(wanted, allowed), and reason Downgraded means
--     exactly that the allowed spread is below the wanted one. During the alternate blend the allowed spread is the
--     two zones' allowed spreads blended by w, so the spread stays continuous; the blend's own travel between zones
--     is left to the renderer's caps. With scan.reach set the mesh measures the bounded path: a bounded point's
--     velocity is its plan velocity less the part along its plan direction, scaled by r / d. For a mount whose local
--     up is world up the bounded target keeps the unbounded one's bearing, so the pan rate is unchanged and the tilt
--     holds while bounded: the bound never raises a joint rate there (other mounts are measured, not assumed);
--   - scan.limitSpread nil or false (the default) leaves the rate check off: the spread is always the wanted spread,
--     never Downgraded, and the renderer's caps (the fixture's limits times the speed share) carry the whole path.
-- The energy (Energy.smoothed over energySmooth seconds) is computed once per frame by the caller.
--
-- API:
--   BaselineScan.GRID, BaselineScan.LEVELS                     the rate mesh's steps per phase and its spread levels
--   BaselineScan.valid(scan, zones) -> boolean                 every value in range and every zone id known (reach
--                                                              nil or positive)
--   BaselineScan.prepare(fixture, rest, scan, zones) -> ScanFixture   a fixture's constants (after valid)
--   BaselineScan.spread(scan, energy) -> number / BaselineScan.speedShare(scan, energy) -> number
--   BaselineScan.alternateWeight(scan, time) -> number         w(t) in [0, 1]
--   BaselineScan.appliedSpread(prepared, scan, time, energy, motionScale) -> (number, boolean)
--       the spread aim uses and whether it is lowered below the wanted one (allocates nothing)
--   BaselineScan.aim(prepared, scan, time, energy, motionScale) -> (pan?, tilt?, speed, reason?)
-- aim allocates its target record and what Aim.aimAt returns. Pure: no Roblox API, no Kit; requires ShowTypes,
-- ShowNames, Aim, Motion, PathRate and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.BaselineScan. Mirror of
-- studio/club/client/Show/BaselineScan.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Aim = require("./Aim")
local Motion = require("./Motion")
local PathRate = require("./PathRate")
local Vec = require("./Vec")

type ScanParams = ShowTypes.BaselineScan
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3

-- one fixture's scan constants: its rest, phase angle, zones and each zone's worst share of the caps per spread level
-- (shares[k + 1] at spread k / LEVELS, shares[1] = 0 for a still target; empty when the rate check is off)
export type ScanFixture = {
	fixture: Fixture,
	rest: RestPose,
	phi: number,
	primary: Zone,
	alternate: Zone?,
	shares: { number },
	alternateShares: { number },
}

local REASON = ShowNames.Reason
local TAU = 2 * math.pi
-- shares are in [0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

local BaselineScan = {}

BaselineScan.GRID = 32
BaselineScan.LEVELS = 16

local function inShare(x: number): boolean
	return x >= SHARE_MIN and x <= SHARE_MAX
end

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

function BaselineScan.valid(scan: ScanParams, zones: { [string]: Zone }): boolean
	local ranges = positive(scan.period)
		and positive(scan.ratio)
		and inShare(scan.spreadMin)
		and inShare(scan.speedMin)
		and (scan.speedScale == nil or (positive(scan.speedScale) and scan.speedScale <= 1))
		and Vec.finite(scan.energySmooth)
		and scan.energySmooth >= 0
		and positive(scan.alternatePeriod)
		and inShare(scan.alternateDuty)
		and Vec.finite(scan.alternateBlend)
		and scan.alternateBlend >= 0
		and (scan.reach == nil or positive(scan.reach))
	if not ranges or zones[scan.zoneId] == nil then
		return false
	end
	for _, zoneId in scan.alternates do
		if zones[zoneId] == nil then
			return false
		end
	end
	return true
end

-- the plan distance from origin within which a point at height y is at most reach from origin
local function flatReach(origin: Vec3, y: number, reach: number): number
	local dy = y - origin.y
	return math.sqrt(math.max(reach * reach - dy * dy, 0))
end

-- the target (x, y, z) under the reach bound (the header's rule); reach nil returns it unchanged
local function bounded(origin: Vec3, x: number, y: number, z: number, reach: number?): (number, number, number)
	if reach == nil then
		return x, y, z
	end
	local dx, dz = x - origin.x, z - origin.z
	local d = math.sqrt(dx * dx + dz * dz)
	local r = flatReach(origin, y, reach)
	if d <= r then
		return x, y, z
	end
	return origin.x + dx * r / d, y, origin.z + dz * r / d
end

-- a mesh point and its velocity under the reach bound: the bounded point moves round the fixture's floor point at
-- plan distance r, at the plan velocity less its part along the plan direction, scaled by r / d
local function boundedMesh(origin: Vec3, point: Vec3, velocity: Vec3, reach: number?): (Vec3, Vec3)
	if reach == nil then
		return point, velocity
	end
	local dx, dz = point.x - origin.x, point.z - origin.z
	local d = math.sqrt(dx * dx + dz * dz)
	local r = flatReach(origin, point.y, reach)
	if d <= r then
		return point, velocity
	end
	local ux, uz = dx / d, dz / d
	local along = velocity.x * ux + velocity.z * uz
	local k = r / d
	return Vec.new(origin.x + ux * r, point.y, origin.z + uz * r),
		Vec.new((velocity.x - along * ux) * k, velocity.y, (velocity.z - along * uz) * k)
end

-- the zone's target at the given spread and its velocity, for phases (a, b) of the two sines, under the reach bound
local function meshPoint(
	fixture: Fixture,
	scan: ScanParams,
	zone: Zone,
	a: number,
	b: number,
	spread: number
): (Vec3, Vec3)
	local c, h = zone.center, zone.halfExtents
	local wx, wz = TAU / scan.period, TAU / (scan.period * scan.ratio)
	local point = Vec.new(c.x + h.x * spread * math.sin(a), c.y - h.y, c.z + h.z * spread * math.sin(b))
	local velocity = Vec.new(h.x * spread * wx * math.cos(a), 0, h.z * spread * wz * math.cos(b))
	local footprint = fixture.footprint
	if footprint ~= nil then
		local x, z = Aim.footprintXZ(footprint, point.x, point.z)
		point = Vec.new(x, point.y, z)
		velocity = Vec.new(velocity.x * footprint.scale, velocity.y, velocity.z * footprint.scale)
	end
	return boundedMesh(fixture.position, point, velocity, scan.reach)
end

-- the worst share of the caps over the mesh at one spread
local function shareAt(fixture: Fixture, scan: ScanParams, zone: Zone, spread: number): number
	local limits = fixture.limits
	if limits == nil then
		return 0
	end
	local worst = 0
	for i = 0, BaselineScan.GRID - 1 do
		for j = 0, BaselineScan.GRID - 1 do
			local a, b = TAU * i / BaselineScan.GRID, TAU * j / BaselineScan.GRID
			local point, velocity = meshPoint(fixture, scan, zone, a, b, spread)
			local pan, tilt, cosTilt = PathRate.worldRates(fixture, point, velocity)
			if pan ~= nil and tilt ~= nil and cosTilt >= PathRate.SINGULAR_COSINE then
				worst = math.max(worst, PathRate.ratio(limits, pan, tilt))
			end
		end
	end
	return worst
end

-- the zone's shares per spread level (PathRate.levelShares); empty when the rate check is off
local function sharesOf(fixture: Fixture, scan: ScanParams, zone: Zone?): { number }
	if zone == nil or scan.limitSpread ~= true then
		return table.freeze({})
	end
	return PathRate.levelShares(BaselineScan.LEVELS, function(spread: number): number
		return shareAt(fixture, scan, zone, spread)
	end)
end

function BaselineScan.prepare(
	fixture: Fixture,
	rest: RestPose,
	scan: ScanParams,
	zones: { [string]: Zone }
): ScanFixture
	local primary = zones[scan.zoneId]
	local alternateId = scan.alternates[fixture.id]
	local alternate = if alternateId ~= nil then zones[alternateId] else nil
	return table.freeze({
		fixture = fixture,
		rest = rest,
		phi = TAU * fixture.phase,
		primary = primary,
		alternate = alternate,
		shares = sharesOf(fixture, scan, primary),
		alternateShares = sharesOf(fixture, scan, alternate),
	})
end

function BaselineScan.spread(scan: ScanParams, energy: number): number
	return scan.spreadMin + (1 - scan.spreadMin) * energy
end

function BaselineScan.speedShare(scan: ScanParams, energy: number): number
	local scale = scan.speedScale
	return (scan.speedMin + (1 - scan.speedMin) * energy) * (if scale == nil then 1 else scale)
end

function BaselineScan.alternateWeight(scan: ScanParams, time: number): number
	local duty = scan.alternateDuty
	if duty <= SHARE_MIN then
		return 0
	end
	if duty >= SHARE_MAX then
		return 1
	end
	local u = time % scan.alternatePeriod
	local d = duty * scan.alternatePeriod
	local blend = scan.alternateBlend
	if u < d then
		return if blend > 0 then Motion.smooth5(u / blend) else 1
	end
	return if blend > 0 then 1 - Motion.smooth5((u - d) / blend) else 0
end

function BaselineScan.appliedSpread(
	prepared: ScanFixture,
	scan: ScanParams,
	time: number,
	energy: number,
	motionScale: number
): (number, boolean)
	local speed = BaselineScan.speedShare(scan, energy) * motionScale
	local wanted = BaselineScan.spread(scan, energy)
	local w = if prepared.alternate ~= nil then BaselineScan.alternateWeight(scan, time) else 0
	local room = PathRate.allowedScale(prepared.shares, wanted, speed)
	if w > SHARE_MIN then
		room += (PathRate.allowedScale(prepared.alternateShares, wanted, speed) - room) * w
	end
	local spread = math.min(wanted, room)
	return spread, spread < wanted
end

function BaselineScan.aim(
	prepared: ScanFixture,
	scan: ScanParams,
	time: number,
	energy: number,
	motionScale: number
): (number?, number?, number, Reason?)
	local speed = BaselineScan.speedShare(scan, energy) * motionScale
	local alternate = prepared.alternate
	local w = if alternate ~= nil then BaselineScan.alternateWeight(scan, time) else 0
	local spread, lowered = BaselineScan.appliedSpread(prepared, scan, time, energy, motionScale)
	local reason: Reason? = if lowered then REASON.Downgraded else nil
	local sx = math.sin(TAU * time / scan.period + prepared.phi) * spread
	local sz = math.sin(TAU * time / (scan.period * scan.ratio) + prepared.phi) * spread
	local p = prepared.primary
	local x, y, z = p.center.x + p.halfExtents.x * sx, p.center.y - p.halfExtents.y, p.center.z + p.halfExtents.z * sz
	if alternate ~= nil and w > SHARE_MIN then
		local c, h = alternate.center, alternate.halfExtents
		x += (c.x + h.x * sx - x) * w
		y += (c.y - h.y - y) * w
		z += (c.z + h.z * sz - z) * w
	end
	local footprint = prepared.fixture.footprint
	if footprint ~= nil then
		x, z = Aim.footprintXZ(footprint, x, z)
	end
	x, y, z = bounded(prepared.fixture.position, x, y, z, scan.reach)
	local pose = Aim.aimAtWorld(prepared.fixture, Vec.new(x, y, z), prepared.rest)
	if not pose.ok then
		return nil, nil, speed, pose.reason
	end
	return pose.value.pan, pose.value.tilt, speed, reason
end

return table.freeze(BaselineScan)
