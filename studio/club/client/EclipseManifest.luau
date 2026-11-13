--!strict
-- ECLIPSE's moving heads as the show core's manifest (brief 41 item 11), built from the Plan and Kit values the Build
-- builds the halo's heads from (Build/init.luau clubRig, Club.halo, Club.oval, Club.movingHead with ringMount), never
-- from loaded Instances (invariant I02). Pure Luau, no Roblox API: the caller passes Plan and Kit in.
--   EclipseManifest.build(plan, kit) -> ShowTypes.Manifest
--     12 fixtures in build order (Club.halo's: the outer ring's heads, the inner ring's, then the floods round the
--     outer ring), each:
--       id          EclipseShowNames.Fixture.<ring> .. Sep .. its angle round its ring in degrees: stable when a Plan
--                   or Kit angle list is reordered (the build number is not)
--       bindingKey  the built head's Instance name, EclipseShowNames.HeadPrefix .. its build number
--       position    the tilt axis's world point (the aim origin; the beam line passes through it), studs
--       rotation    the mount's plan yaw (Kit.yaw of Club.oval's tangent): mount-local +X along the halo's run, +Y up
--                   and -Z the ring's inward normal; the core's neutral beam is mount -Z, pan positive toward +X,
--                   tilt positive up. ClubRig's pose (phi, theta) is the core's (-phi, theta - pi/2) for theta >= 0
--                   and (-phi - pi, -theta - pi/2) for theta < 0 (its mirror branch), so ClubRig's zero pose (straight
--                   down) is the core's tilt -pi/2 and ClubRig's TiltMax from down is the core's top tilt
--       limits      pan +-Kit.ClubLife.Show.PanHalfTurns half turns (ClubRig's pan has no stop); tilt from straight
--                   down to HEAD_TILT_MAX from down; per-axis velocity the heads' caps times the moments' share
--                   (Rave.Cones.MomentSpeed: MomentPanSpeed and MomentTiltSpeed), acceleration MomentAccel; no jerk cap
--       rest        straight down
--       phase       its scan phase in cycles, (N - 1) / #heads with N its build number: ClubRig sorts its heads by
--                   number and phases its scan by place (ClubRig 590). Built for Kit.ClubLife.Rave.Cones.Enabled on:
--                   off, ClubRig drops the floods (the last #HALO_FLOODS) and phases the ring heads over their count
--       coordinate  ringPhase, its angle round its ring in cycles
--       zoneId      its ring's zone; tags hold EclipseShowNames.Tag.Vip on the HEAD_VIP_HEADS ring heads nearest the
--                   VIP ledge's middle in plan, ties to the lower angle (Build/init.luau's rule)
--     zones: each halo ring (its oval at the tilt axes' height), the pit (the box ClubRig scans: Plan.DANCE inset by
--     DANCE_STEP on the pit floor, the Build's PitBox and PitSize), and for each VIP head its ledge box (the Build's
--     VipBox and VipSize: the part of the VIP ledge within Range * HEAD_VIP_REACH of its tilt axis), id
--     vipZoneId(its id).
--     A floor box has no height: its halfExtents.y is 0 and its floor is center.y.
--   EclipseManifest.heights(kit) -> Heights   the pan pivot's and tilt axis's world Y (every head hangs alike)
--   EclipseManifest.speedScale(cones) -> number
--     BASELINE's speed share scale over the manifest build makes with cones (Kit.ClubLife.Rave.Cones, the
--     ShowTypes.BaselineScan.speedScale): 1 / cones.MomentSpeed, as its caps are the moments' (MomentSpeed times
--     ClubRig's own) and BASELINE runs at ClubRig's own
--   EclipseManifest.vipZoneId(fixtureId)      a VIP head's ledge zone id
-- Values: Plan HALO_OUTER, HALO_OUTER_HEADS, HALO_INNER, HALO_INNER_HEADS, DANCE, DANCE_STEP, PIT_DEPTH, Z_LOWER,
-- VIP_LEDGE, VIP_RISE; Kit.Y0, Kit.Detail (HALO_Z, HALO_FLOODS, the hang stack, HEAD_TILT_MAX, HEAD_PAN_SPEED,
-- HEAD_TILT_SPEED, HEAD_VIP_HEADS, HEAD_VIP_REACH), Kit.Light.ClubHead.Range, Kit.ClubLife.Rave.Cones (MomentSpeed,
-- MomentAccel) and Kit.ClubLife.Show. Names from EclipseShowNames and Show/ShowNames.
-- Test: studio/club/tests/show/eclipse_manifest.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.EclipseManifest. Mirror of studio/club/client/EclipseManifest.luau.
local ShowTypes = require("./Show/ShowTypes")
local ShowNames = require("./Show/ShowNames")
local Names = require("./EclipseShowNames")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Manifest = ShowTypes.Manifest

local MODULE = "EclipseManifest"
local QUARTER = math.pi / 2 -- a quarter turn: the core's tilt of a beam straight down is -QUARTER
local DEG_FORMAT = "%g" -- an angle in an id: its shortest exact decimal (22.5, 270)

-- an oval {cx, cy, rx, ry} and a plan rectangle {x0, y0, x1, y1}, as Plan writes them
export type Oval = { number }
export type Rect = { number }

-- the Plan values the manifest reads
export type PlanInput = {
	HALO_OUTER: Oval,
	HALO_OUTER_HEADS: { number },
	HALO_INNER: Oval,
	HALO_INNER_HEADS: { number },
	DANCE: Rect,
	DANCE_STEP: number,
	PIT_DEPTH: number,
	Z_LOWER: number,
	VIP_LEDGE: Rect,
	VIP_RISE: number,
}

-- the Kit values the manifest reads
export type KitInput = {
	Y0: number,
	Detail: {
		HALO_Z: number,
		HALO_FLOODS: { number },
		CLAMP_T: number,
		HANG_BOLT_L: number,
		HEAD_BASE_H: number,
		HEAD_BEARING_H: number,
		HEAD_YOKE_T: number,
		HEAD_ARM_H: number,
		HEAD_ARM_W: number,
		HEAD_TILT_MAX: number,
		HEAD_PAN_SPEED: number,
		HEAD_TILT_SPEED: number,
		HEAD_VIP_HEADS: number,
		HEAD_VIP_REACH: number,
	},
	Light: { ClubHead: { Range: number } },
	ClubLife: {
		Rave: { Cones: { MomentSpeed: number, MomentAccel: number } },
		Show: { Revision: number, MetersPerStud: number, PanHalfTurns: number },
	},
}

-- the world Y of a head's pan pivot (the yoke's top) and of its tilt axis (the aim origin)
export type Heights = { panPivot: number, tiltAxis: number }

-- one head as Club.halo places it: its build number, its ring's prefix and oval, its angle, plan point and yaw
type Head = { n: number, prefix: string, zoneId: string, deg: number, x: number, y: number, yaw: number, ring: boolean }

local EclipseManifest = {}

-- Club.toward and Club.oval (Club.luau 56-58, 291-293): the point of oval o at parametric angle th and its tangent's
-- plan yaw in degrees, running counter-clockwise
local function oval(o: Oval, th: number): (number, number, number)
	local yaw = math.deg(math.atan2(o[4] * math.cos(th), -o[3] * math.sin(th)))
	return o[1] + o[3] * math.cos(th), o[2] + o[4] * math.sin(th), yaw
end

-- Kit.world: a plan point and height to world
local function world(kit: KitInput, x: number, y: number, z: number): Vec3
	return { x = x, y = kit.Y0 + z, z = -y }
end

-- Kit.yaw(deg) = CFrame.Angles(0, rad(deg), 0) as a row-major Mat3
local function yawMat(deg: number): Mat3
	local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

function EclipseManifest.heights(kit: KitInput): Heights
	local d = kit.Detail
	-- Club.movingHead under ringMount: the pan pivot under the clamp, bolt, base and bearing; the tilt axis under the
	-- yoke's crossbar and arm, half the arm's width above its foot
	local zY = -(d.CLAMP_T + d.HANG_BOLT_L + d.HEAD_BASE_H + d.HEAD_BEARING_H)
	local zAxis = zY - d.HEAD_YOKE_T - d.HEAD_ARM_H + d.HEAD_ARM_W / 2
	return { panPivot = kit.Y0 + d.HALO_Z + zY, tiltAxis = kit.Y0 + d.HALO_Z + zAxis }
end

function EclipseManifest.speedScale(cones: { MomentSpeed: number }): number
	return 1 / cones.MomentSpeed
end

function EclipseManifest.vipZoneId(fixtureId: string): string
	return Names.Zone.VipLedge .. Names.Sep .. fixtureId
end

local function fixtureId(h: Head): string
	return h.prefix .. Names.Sep .. string.format(DEG_FORMAT, h.deg)
end

-- the heads in Club.halo's build order
local function heads(plan: PlanInput, kit: KitInput): { Head }
	local out: { Head } = {}
	local function add(o: Oval, degs: { number }, prefix: string, zoneId: string, ring: boolean)
		for _, deg in degs do
			local x, y, yaw = oval(o, math.rad(deg))
			table.insert(
				out,
				{ n = #out + 1, prefix = prefix, zoneId = zoneId, deg = deg, x = x, y = y, yaw = yaw, ring = ring }
			)
		end
	end
	add(plan.HALO_OUTER, plan.HALO_OUTER_HEADS, Names.Fixture.Outer, Names.Zone.Outer, true)
	add(plan.HALO_INNER, plan.HALO_INNER_HEADS, Names.Fixture.Inner, Names.Zone.Inner, true)
	add(plan.HALO_OUTER, kit.Detail.HALO_FLOODS, Names.Fixture.Flood, Names.Zone.Outer, false)
	return out
end

-- the VIP heads (Build/init.luau clubRig): the HEAD_VIP_HEADS ring heads nearest the ledge's middle, ties to the
-- lower angle; their build numbers, as a set
local function vipHeads(plan: PlanInput, kit: KitInput, list: { Head }): { [number]: boolean }
	local v = plan.VIP_LEDGE
	local mx, my = (v[1] + v[3]) / 2, (v[2] + v[4]) / 2
	local near: { { n: number, deg: number, d: number } } = {}
	for _, h in list do
		if h.ring then
			table.insert(near, { n = h.n, deg = h.deg, d = math.sqrt((h.x - mx) ^ 2 + (h.y - my) ^ 2) })
		end
	end
	table.sort(near, function(p, q)
		if p.d ~= q.d then
			return p.d < q.d
		end
		return p.deg < q.deg
	end)
	local count = kit.Detail.HEAD_VIP_HEADS
	assert(#near >= count, MODULE .. ": fewer ring heads than Kit.Detail.HEAD_VIP_HEADS")
	local set: { [number]: boolean } = {}
	for k = 1, count do
		set[near[k].n] = true
	end
	return set
end

-- a plan rectangle at height z as a world box (min, max)
local function box(kit: KitInput, r: Rect, z: number): (Vec3, Vec3)
	local a, b = world(kit, r[1], r[2], z), world(kit, r[3], r[4], z)
	return { x = math.min(a.x, b.x), y = math.min(a.y, b.y), z = math.min(a.z, b.z) }, {
		x = math.max(a.x, b.x),
		y = math.max(a.y, b.y),
		z = math.max(a.z, b.z),
	}
end

-- vipReach's one orientation (Build/init.luau 3536-3547): the span along axis k within r of the origin, then the span
-- along the other axis o within what is left at its far end; and its area
local function reachSpan(ok: number, oo: number, loK: number, hiK: number, loO: number, hiO: number, r: number)
	local k0, k1 = math.max(loK, ok - r), math.min(hiK, ok + r)
	local far = math.max(math.abs(k0 - ok), math.abs(k1 - ok))
	local reach = math.sqrt(math.max(r * r - far * far, 0))
	local o0, o1 = math.max(loO, oo - reach), math.min(hiO, oo + reach)
	return k0, k1, o0, o1, (k1 - k0) * (o1 - o0), k1 > k0 and o1 > o0
end

-- vipReach (Build/init.luau 3528-3551): the largest box of the ledge [lo, hi] whose every point lies within range of
-- origin, X-major first and Z-major only when larger
local function vipReach(origin: Vec3, lo: Vec3, hi: Vec3, range: number): (Vec3, Vec3)
	local up = origin.y - lo.y
	assert(range > up, MODULE .. ": a VIP head's Range does not reach down to the VIP ledge")
	local r = math.sqrt(range * range - up * up)
	local x0, x1, z0, z1, area, ok = reachSpan(origin.x, origin.z, lo.x, hi.x, lo.z, hi.z, r)
	local bestArea = if ok then area else nil
	local zk0, zk1, zx0, zx1, zArea, zOk = reachSpan(origin.z, origin.x, lo.z, hi.z, lo.x, hi.x, r)
	if zOk and not (bestArea ~= nil and bestArea >= zArea) then
		x0, x1, z0, z1, bestArea = zx0, zx1, zk0, zk1, zArea
	end
	assert(bestArea ~= nil, MODULE .. ": no box of the VIP ledge lies within a VIP head's reach")
	return { x = x0, y = lo.y, z = z0 }, { x = x1, y = hi.y, z = z1 }
end

-- a zone from a world box (min, max)
local function boxZone(id: string, lo: Vec3, hi: Vec3, topology: ShowTypes.Topology): Zone
	return {
		id = id,
		center = { x = (lo.x + hi.x) / 2, y = (lo.y + hi.y) / 2, z = (lo.z + hi.z) / 2 },
		halfExtents = { x = (hi.x - lo.x) / 2, y = (hi.y - lo.y) / 2, z = (hi.z - lo.z) / 2 },
		topology = topology,
	}
end

-- a ring's zone: its oval at the tilt axes' height (plan ry runs along world Z)
local function ringZone(kit: KitInput, id: string, o: Oval, y: number): Zone
	local c = world(kit, o[1], o[2], y - kit.Y0)
	return { id = id, center = c, halfExtents = { x = o[3], y = 0, z = o[4] }, topology = ShowNames.Topology.Ring }
end

local function limits(kit: KitInput): ShowTypes.Limits
	local d, cones, show = kit.Detail, kit.ClubLife.Rave.Cones, kit.ClubLife.Show
	local pan = show.PanHalfTurns * math.pi
	return {
		panMin = -pan,
		panMax = pan,
		tiltMin = -QUARTER,
		tiltMax = math.rad(d.HEAD_TILT_MAX) - QUARTER,
		panVelocity = math.rad(d.HEAD_PAN_SPEED * cones.MomentSpeed),
		tiltVelocity = math.rad(d.HEAD_TILT_SPEED * cones.MomentSpeed),
		panAcceleration = math.rad(cones.MomentAccel),
		tiltAcceleration = math.rad(cones.MomentAccel),
	}
end

local function fixture(h: Head, count: number, axisY: number, vip: boolean, lim: ShowTypes.Limits): Fixture
	local ringPhase = (h.deg % 360) / 360
	return {
		id = fixtureId(h),
		family = ShowNames.Family.MovingHead,
		zoneId = h.zoneId,
		bindingKey = Names.HeadPrefix .. h.n,
		position = { x = h.x, y = axisY, z = -h.y },
		rotation = yawMat(h.yaw),
		capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Color, ShowNames.Capability.Aim },
		tags = if vip then { Names.Tag.Vip } else {},
		coordinate = { ringPhase = ringPhase },
		phase = (h.n - 1) / count,
		-- each fixture its own copy, so a caller's edit of one never reaches another
		limits = table.clone(lim),
		rest = { pan = 0, tilt = -QUARTER },
	}
end

function EclipseManifest.build(plan: PlanInput, kit: KitInput): Manifest
	local d, show = kit.Detail, kit.ClubLife.Show
	local axisY = EclipseManifest.heights(kit).tiltAxis
	local list = heads(plan, kit)
	local vip = vipHeads(plan, kit, list)
	local lim = limits(kit)
	local pitRect = plan.DANCE
	local step = plan.DANCE_STEP
	local inner = { pitRect[1] + step, pitRect[2] + step, pitRect[3] - step, pitRect[4] - step }
	local pitLo, pitHi = box(kit, inner, plan.Z_LOWER - plan.PIT_DEPTH)
	local ledgeLo, ledgeHi = box(kit, plan.VIP_LEDGE, plan.Z_LOWER + plan.VIP_RISE)
	local zones: { Zone } = {
		ringZone(kit, Names.Zone.Outer, plan.HALO_OUTER, axisY),
		ringZone(kit, Names.Zone.Inner, plan.HALO_INNER, axisY),
		boxZone(Names.Zone.Pit, pitLo, pitHi, ShowNames.Topology.Surface),
	}
	local fixtures: { Fixture } = {}
	for _, h in list do
		local isVip = vip[h.n] == true
		local f = fixture(h, #list, axisY, isVip, lim)
		table.insert(fixtures, f)
		if isVip then
			local lo, hi = vipReach(f.position, ledgeLo, ledgeHi, kit.Light.ClubHead.Range * d.HEAD_VIP_REACH)
			table.insert(zones, boxZone(EclipseManifest.vipZoneId(f.id), lo, hi, ShowNames.Topology.Surface))
		end
	end
	return {
		schemaVersion = ShowNames.SchemaVersion,
		venueId = Names.Venue,
		revision = show.Revision,
		units = { name = Names.Unit, metersPerUnit = show.MetersPerStud },
		fixtures = fixtures,
		zones = zones,
	}
end

return table.freeze(EclipseManifest)
