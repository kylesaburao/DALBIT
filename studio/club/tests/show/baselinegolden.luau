--!strict
-- Offline golden tests of the show core's BASELINE aim (studio/club/client/Show/BaselineScan.luau) against today's
-- ECLIPSE head scan (ClubRig's scan and inverse, as b1's heads_golden.luau computes them), on ECLIPSE's 12 heads and
-- today's Kit values (fixtures/eclipseheads.luau, which names its sources). Run from the repo root:
--     luau studio/club/tests/show/baselinegolden.luau
-- It prints one line per test and its measured numbers, and ends with the totals; it exits with an error when a test
-- fails. The checks:
--   1. the target formula: BaselineScan's pose against ClubRig's scan point and inverse (mapped to the core's pan and
--      tilt), at energy 1 and 0, within ANGLE_TOLERANCE and LENGTH_TOLERANCE, and golden cases A, B, D1, D2, G and H;
--   2. option A (the director's ruling on brief 41 answer 7): under the default (limitSpread nil) the spread is the
--      wanted spread exactly and never Downgraded, and the speed share is today's times speedScale, over a dense
--      sweep. The heads carry b1's moment caps and the scan speedScale 1 / MomentSpeed, as the adapter passes, so the
--      renderer's caps (the limits times the speed share) are today's everyday caps times today's share. The emitted
--      path's joint rates (the wrapped pan difference and the tilt difference over PathRate.STEP) against those caps
--      are asserted within them only away from each head's nadir (outside NADIR_CONE) and outside the VIP blends;
--      inside the cone and in the blends the renderer's caps limit the motion, so the worst ratios there are printed
--      as diagnostics, not asserted;
--   3. VIP alternation: ledge for the first half of each VipPeriod, pit for the rest, the blend continuous;
--   4. the reach bound (scan.reach = HEAD_RANGE, the Range ClubRig's floor approach uses, which b1 passes as
--      Kit.ClubLife.Show.Throw): a target past reach lands on the floor exactly reach from the head in the same plan
--      direction, as ClubRig's floor approach puts it; a target inside reach gets the unbounded pose exactly; over the
--      sweep every beam is at most reach long and the bound never raises a joint rate on these mounts; at b1's times
--      (EclipseHardstyle 12.0-12.3, 75.0-75.2, 106.6-106.8 s, EclipseDarkMatter 180.1-180.3 s) Head_2's unbounded beam
--      passes reach and every beam of Head_2 and Head_4 is within it at every energy;
--   5. determinism: the same time gives the same intent in any evaluation order, with and without the reach bound.
-- The heads mirror b1's EclipseManifest (b1-41:studio/club/client/EclipseManifest.luau): tilt axis origin, plan-yaw
-- mount, rest straight down, phase (n - 1) / 12, tilt from straight down to HEAD_TILT_MAX, pan PanHalfTurns half turns
-- each way, rate caps the moments' (HEAD speeds times MomentSpeed).
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Aim = require("../../client/Show/Aim")
local Motion = require("../../client/Show/Motion")
local PathRate = require("../../client/Show/PathRate")
local BaselineScan = require("../../client/Show/BaselineScan")
local Vec = require("../../client/Show/Vec")
local Eclipse = require("./fixtures/eclipseheads")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type ScanParams = ShowTypes.BaselineScan
type ScanFixture = BaselineScan.ScanFixture
type Head = Eclipse.Head

local K = Eclipse.kit
local TURN = 2 * math.pi
local QUARTER = math.pi / 2
-- b1's golden: doubles, compared to about 1e-5 rad; lengths to the fixture's six printed places
local ANGLE_TOLERANCE = 1e-5
local LENGTH_TOLERANCE = 1e-4
-- the nadir cone the rate diagnostics report apart from the rest (PathRate's own skipped cone is about 5.7 degrees),
-- and the width of the printed bands from the nadir, in degrees
local NADIR_CONE = math.rad(15)
local BAND_DEGREES = 5
-- the sweeps: several of the scan's joint periods (period * ratio covers both sines) at this step
local SWEEP_PERIODS = 2
local SWEEP_STEP = 0.01
local ENERGIES = { 0, 0.5, 1 }
-- the times check 1 samples per head, spread over the sweep
local GOLDEN_SAMPLES = 97
local REASON = ShowNames.Reason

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

local function wrap(x: number): number
	return (x + math.pi) % TURN - math.pi
end

-- ---------------------------------------------------------------- the manifest, as b1's EclipseManifest builds it

local function yawMat(deg: number): Mat3
	local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

local function limits(panVelocity: number, tiltVelocity: number): Limits
	local pan = K.PAN_HALF_TURNS * math.pi
	return {
		panMin = -pan,
		panMax = pan,
		tiltMin = -QUARTER,
		tiltMax = math.rad(K.HEAD_TILT_MAX) - QUARTER,
		panVelocity = panVelocity,
		tiltVelocity = tiltVelocity,
		panAcceleration = math.rad(K.MOMENT_ACCEL),
		tiltAcceleration = math.rad(K.MOMENT_ACCEL),
	}
end

-- b1's caps (the moments'), and caps no path reaches (check 1 isolates the formula from any rate limit that way)
local MOMENT_LIMITS = limits(math.rad(K.HEAD_PAN_SPEED * K.MOMENT_SPEED), math.rad(K.HEAD_TILT_SPEED * K.MOMENT_SPEED))
local OPEN_LIMITS = limits(math.huge, math.huge)
-- the adapter's speed scale: today's everyday caps over the moments'
local SPEED_SCALE = 1 / K.MOMENT_SPEED

local PIT = "pit"
local REST: RestPose = { pan = 0, tilt = -QUARTER }

local function vipZoneId(h: Head): string
	return "vip-" .. h.name
end

local function fixtureOf(h: Head, lim: Limits): Fixture
	return {
		id = h.name,
		family = ShowNames.Family.MovingHead,
		zoneId = PIT,
		bindingKey = h.name,
		position = h.origin,
		rotation = yawMat(h.yaw),
		capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Aim },
		tags = {},
		coordinate = {},
		phase = (h.n - 1) / #Eclipse.heads,
		limits = table.clone(lim),
		rest = REST,
	}
end

local function boxZone(id: string, lo: Vec3, hi: Vec3): Zone
	return {
		id = id,
		center = Vec.scale(Vec.add(lo, hi), 0.5),
		halfExtents = Vec.scale(Vec.sub(hi, lo), 0.5),
		topology = ShowNames.Topology.Surface,
	}
end

local ZONES: { [string]: Zone } = { [PIT] = boxZone(PIT, Eclipse.pitMin, Eclipse.pitMax) }
local ALTERNATES: { [string]: string } = {}
for _, h in Eclipse.heads do
	local lo, hi = h.vipLo, h.vipHi
	if lo ~= nil and hi ~= nil then
		ZONES[vipZoneId(h)] = boxZone(vipZoneId(h), lo, hi)
		ALTERNATES[h.name] = vipZoneId(h)
	end
end

-- EclipseShow's BASELINE scan from today's values
local SCAN: ScanParams = {
	zoneId = PIT,
	period = K.HEAD_SCAN_PERIOD,
	ratio = K.HEAD_SCAN_RATIO,
	spreadMin = K.HEAD_SPREAD_MIN,
	speedMin = K.HEAD_SPEED_MIN,
	energySmooth = K.MOTION_SMOOTH,
	alternates = ALTERNATES,
	alternatePeriod = K.HEAD_VIP_PERIOD,
	alternateDuty = K.ALTERNATE_DUTY,
	alternateBlend = K.HEAD_EASE,
	speedScale = SPEED_SCALE,
}
local SWEEP_END = SWEEP_PERIODS * SCAN.period * SCAN.ratio
-- the same scan with the reach bound at today's HeadRange
local SCAN_REACH: ScanParams = table.clone(SCAN)
SCAN_REACH.reach = K.HEAD_RANGE
-- a bounded beam is reach long to this much (doubles through Aim's inverse and back)
local REACH_TOLERANCE = 1e-9
-- b1's times (seconds) where Head_2's beam met the floor past Throw (Head_4's, its mirror, is bounded at other times of
-- the sweep), the heads checked there, and the energies sampled (the track's own energy is not offline, so every
-- energy in [0, 1] at this step is checked)
local B1_WINDOWS = { { 12.0, 12.3 }, { 75.0, 75.2 }, { 106.6, 106.8 }, { 180.1, 180.3 } }
local B1_HEADS = { 2, 4 }
local B1_ENERGY_STEP = 0.1

local function prepareAll(lim: Limits, scan: ScanParams?): { ScanFixture }
	local out = {}
	for _, h in Eclipse.heads do
		table.insert(out, BaselineScan.prepare(fixtureOf(h, lim), REST, if scan ~= nil then scan else SCAN, ZONES))
	end
	return out
end

-- ---------------------------------------------------------------- today's maths (ClubRig, via heads_golden.luau)

-- ClubRig's scan (ClubRig 340-344): the box lo..hi at lo's height
local function todayScan(lo: Vec3, hi: Vec3, t: number, phase: number, spread: number): Vec3
	local c, h = Vec.scale(Vec.add(lo, hi), 0.5), Vec.scale(Vec.sub(hi, lo), 0.5)
	return Vec.new(
		c.x + h.x * spread * math.sin(TURN * t / K.HEAD_SCAN_PERIOD + phase),
		lo.y,
		c.z + h.z * spread * math.sin(TURN * t / (K.HEAD_SCAN_PERIOD * K.HEAD_SCAN_RATIO) + phase)
	)
end

-- ClubRig's inverse from the current pose (0, 0) without its clamps (ClubRig 603-610), and whether its range or tilt
-- clamp would move the target (597-602, 605)
local function todayInverse(h: Head, target: Vec3, vip: boolean): (number, number, boolean)
	local reach = Vec.sub(target, h.origin)
	local flat = math.sqrt(reach.x * reach.x + reach.z * reach.z)
	local reachFlat = math.sqrt(math.max(K.HEAD_RANGE * K.HEAD_RANGE - reach.y * reach.y, 0))
	local d = Aim.toLocal(yawMat(h.yaw), reach)
	local phi = math.atan2(-d.x, -d.z)
	local raw = math.atan2(math.sqrt(d.x * d.x + d.z * d.z), -d.y)
	local clamped = (not vip and flat > reachFlat) or raw > math.rad(K.HEAD_TILT_MAX)
	local theta = raw
	local phi2 = wrap(phi + math.pi)
	if math.abs(wrap(phi2)) + math.abs(theta) < math.abs(wrap(phi)) + math.abs(theta) then
		phi, theta = phi2, -theta
	end
	return phi, theta, clamped
end

-- b1's mapping of ClubRig's (phi, theta) to the core's (pan, tilt)
local function mapped(phi: number, theta: number): (number, number)
	if theta >= 0 then
		return -phi, theta - QUARTER
	end
	return wrap(-phi - math.pi), -theta - QUARTER
end

-- where the beam of (pan, tilt) from fixture f crosses the plane y = floorY, and its unit direction
local function floorPoint(f: Fixture, pan: number, tilt: number, floorY: number): (Vec3, Vec3)
	local beam = Aim.toWorld(f.rotation, Aim.direction(pan, tilt))
	return Vec.add(f.position, Vec.scale(beam, (floorY - f.position.y) / beam.y)), beam
end

local function planDistance(a: Vec3, b: Vec3): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- the contract's target: the primary zone's Lissajous blended toward the alternate's by w
local function contractTarget(p: ScanFixture, t: number, spread: number): Vec3
	local sx = math.sin(TURN * t / SCAN.period + p.phi) * spread
	local sz = math.sin(TURN * t / (SCAN.period * SCAN.ratio) + p.phi) * spread
	local function at(z: Zone): Vec3
		return Vec.new(
			z.center.x + z.halfExtents.x * sx,
			z.center.y - z.halfExtents.y,
			z.center.z + z.halfExtents.z * sz
		)
	end
	local target = at(p.primary)
	local alternate = p.alternate
	if alternate ~= nil then
		local w = BaselineScan.alternateWeight(SCAN, t)
		target = Vec.add(target, Vec.scale(Vec.sub(at(alternate), target), w))
	end
	return target
end

-- the distance from point q to the beam's line through f
local function offBeam(f: Fixture, pan: number, tilt: number, q: Vec3): number
	local beam = Aim.toWorld(f.rotation, Aim.direction(pan, tilt))
	local r = Vec.sub(q, f.position)
	return Vec.norm(Vec.sub(r, Vec.scale(beam, Vec.dot(r, beam))))
end

-- ---------------------------------------------------------------- 1. the target formula

test("the manifest and scan are valid", function()
	assert(BaselineScan.valid(SCAN, ZONES), "scan valid")
	assert(#Eclipse.heads == 12, "twelve heads")
end)

test("golden cases: BaselineScan's aim reproduces ClubRig's inverse, mapped", function()
	local worst = 0
	for _, c in Eclipse.cases do
		local h = Eclipse.heads[c.head]
		local f = fixtureOf(h, MOMENT_LIMITS)
		local pose = Aim.aimAt(f, c.target, REST)
		if c.clamped then
			-- today clamps E's range and F's tilt silently; the core never clamps (I12), so only F is unreachable
			if c.name == Eclipse.cases[6].name then
				assert(not pose.ok and pose.reason == REASON.Unreachable, c.name .. ": unreachable, not clamped")
			end
		else
			assert(pose.ok, c.name .. ": aimable")
			local pan, tilt = mapped(c.phi, c.theta)
			local dp, dt = math.abs(wrap(pose.value.pan - pan)), math.abs(pose.value.tilt - tilt)
			worst = math.max(worst, dp, dt)
			assert(dp <= ANGLE_TOLERANCE and dt <= ANGLE_TOLERANCE, string.format("%s: pan %g tilt %g", c.name, dp, dt))
		end
	end
	print(string.format("      golden cases: max angle error %.3e rad", worst))
end)

-- whether t is inside one of the VIP blends, [0, blend) or [duty, duty + blend) of each alternate period: there
-- BaselineScan eases between the zones where today's target switches at once (and its ease follows)
local function inBlend(t: number): boolean
	local u, d = t % SCAN.alternatePeriod, SCAN.alternateDuty * SCAN.alternatePeriod
	return u < SCAN.alternateBlend or (u >= d and u < d + SCAN.alternateBlend)
end

-- the times check 1 samples, outside the VIP blends (check 3's)
local function goldenTimes(): { number }
	local out = {}
	for i = 0, GOLDEN_SAMPLES - 1 do
		local t = SWEEP_END * i / GOLDEN_SAMPLES
		if not inBlend(t) then
			table.insert(out, t)
		end
	end
	return out
end

test("BaselineScan's target is today's scan point at energy 1 and 0 (no rate downgrade)", function()
	local prepared = prepareAll(OPEN_LIMITS)
	local times = goldenTimes()
	local worstAngle, worstLength, clamped, samples = 0, 0, 0, 0
	for energy = 1, 0, -1 do
		local spread = BaselineScan.spread(SCAN, energy)
		for i, h in Eclipse.heads do
			local p = prepared[i]
			local phase = TURN * (h.n - 1) / #Eclipse.heads
			for _, t in times do
				local lo, hi, vip = Eclipse.pitMin, Eclipse.pitMax, false
				local vipLo, vipHi = h.vipLo, h.vipHi
				if vipLo ~= nil and vipHi ~= nil and t % K.HEAD_VIP_PERIOD < K.HEAD_VIP_PERIOD / 2 then
					lo, hi, vip = vipLo, vipHi, true
				end
				local want = todayScan(lo, hi, t, phase, spread)
				local pan, tilt, _, reason = BaselineScan.aim(p, SCAN, t, energy, 1)
				assert(pan ~= nil and tilt ~= nil, string.format("%s t=%g: %s", h.name, t, tostring(reason)))
				assert(reason == nil, h.name .. ": no downgrade under open caps")
				local hit = floorPoint(p.fixture, pan, tilt, want.y)
				worstLength = math.max(worstLength, planDistance(hit, want))
				local phi, theta, moved = todayInverse(h, want, vip)
				if moved then
					clamped += 1
				end
				local mp, mt = mapped(phi, theta)
				worstAngle = math.max(worstAngle, math.abs(wrap(pan - mp)), math.abs(tilt - mt))
				samples += 1
			end
		end
	end
	print(
		string.format(
			"      %d samples: max angle error %.3e rad, max target error %.3e studs; today's range or tilt clamp moves %d",
			samples,
			worstAngle,
			worstLength,
			clamped
		)
	)
	assert(worstAngle <= ANGLE_TOLERANCE, string.format("angle error %g", worstAngle))
	assert(worstLength <= LENGTH_TOLERANCE, string.format("target error %g", worstLength))
end)

-- ---------------------------------------------------------------- 2. spread, speed and the rate caps

type RateStats = {
	worstOut: number,
	whereOut: string,
	worstIn: number,
	whereIn: string,
	inside: number,
	worstBlend: number,
	whereBlend: string,
	blend: number,
	samples: number,
	bands: { [number]: number },
	downgraded: number,
	unreachable: number,
}

-- under the default, the spread is the wanted spread exactly, never lowered, and the speed share today's times the
-- scale; the emitted path's joint rates against the renderer's caps (the fixture's limits times the speed share),
-- inside and outside the nadir cone and in the VIP blends
local function sweepRates(prepared: { ScanFixture }): RateStats
	local s: RateStats = {
		worstOut = 0,
		whereOut = "",
		worstIn = 0,
		whereIn = "",
		inside = 0,
		worstBlend = 0,
		whereBlend = "",
		blend = 0,
		samples = 0,
		bands = {},
		downgraded = 0,
		unreachable = 0,
	}
	local dt = PathRate.STEP
	for _, energy in ENERGIES do
		for i, h in Eclipse.heads do
			local p = prepared[i]
			local lim = p.fixture.limits :: Limits
			for k = 0, math.floor(SWEEP_END / SWEEP_STEP) do
				local t = k * SWEEP_STEP
				local pan0, tilt0, speed, reason = BaselineScan.aim(p, SCAN, t, energy, 1)
				local pan1, tilt1 = BaselineScan.aim(p, SCAN, t + dt, energy, 1)
				local share, wanted = BaselineScan.speedShare(SCAN, energy), BaselineScan.spread(SCAN, energy)
				local spread, lowered = BaselineScan.appliedSpread(p, SCAN, t, energy, 1)
				local at = string.format("%s t=%.2f energy=%g", h.name, t, energy)
				assert(wanted >= SCAN.spreadMin and wanted <= 1, "spread in [spreadMin, 1]")
				assert(spread == wanted and not lowered, at .. ": the wanted spread, not lowered")
				assert(
					share >= SCAN.speedMin * SPEED_SCALE and share <= SPEED_SCALE and speed == share,
					at .. ": speed share in [speedMin, 1] times the scale"
				)
				if reason == REASON.Downgraded then
					s.downgraded += 1
				end
				if pan0 == nil or tilt0 == nil or pan1 == nil or tilt1 == nil then
					s.unreachable += 1
					continue
				end
				local ratio = math.max(
					math.abs(wrap(pan1 - pan0)) / dt / (lim.panVelocity * speed),
					math.abs(tilt1 - tilt0) / dt / (lim.tiltVelocity * speed)
				)
				local where = at
				s.samples += 1
				local nadir = math.min(tilt0, tilt1) + QUARTER
				if p.alternate ~= nil and (inBlend(t) or inBlend(t + dt)) then
					s.blend += 1
					if ratio > s.worstBlend then
						s.worstBlend, s.whereBlend = ratio, where
					end
					continue
				end
				local band = math.floor(math.deg(nadir) / BAND_DEGREES)
				s.bands[band] = math.max(s.bands[band] or 0, ratio)
				if nadir < NADIR_CONE then
					s.inside += 1
					if ratio > s.worstIn then
						s.worstIn, s.whereIn = ratio, where
					end
				elseif ratio > s.worstOut then
					s.worstOut, s.whereOut = ratio, where
				end
			end
		end
	end
	return s
end

local function printRates(label: string, s: RateStats)
	local bands, top = {}, 0
	for band in s.bands do
		top = math.max(top, band)
	end
	for band = 0, top do
		local worst = s.bands[band]
		if worst ~= nil then
			table.insert(bands, string.format("%d-%d %.2f", band * BAND_DEGREES, (band + 1) * BAND_DEGREES, worst))
		end
	end
	print(
		string.format(
			"      %s: %d samples, %d downgraded, %d unreachable; outside the %.2f deg nadir cone worst %.3f x cap (%s); "
				.. "inside (%d samples) worst %.3f x cap (%s); VIP blends (%d samples) worst %.3f x cap (%s)",
			label,
			s.samples,
			s.downgraded,
			s.unreachable,
			math.deg(NADIR_CONE),
			s.worstOut,
			s.whereOut,
			s.inside,
			s.worstIn,
			s.whereIn,
			s.blend,
			s.worstBlend,
			s.whereBlend
		)
	)
	print("      worst x cap by degrees from the nadir (outside the blends): " .. table.concat(bands, ", "))
end

-- one sweep serves both of b1's options for the limits: under option A the path doesn't depend on them (no rate check
-- lowers the spread), and the moment caps times the scale are today's caps, so today's caps as the limits measure the
-- same rates
test("option A: the wanted spread, never Downgraded, speed in today's share; rates printed", function()
	local s = sweepRates(prepareAll(MOMENT_LIMITS))
	printRates("b1's moment caps, speedScale 1 / MomentSpeed", s)
	assert(s.downgraded == 0, s.downgraded .. " samples Downgraded under the default")
	assert(s.samples > 0, "some samples aimed")
end)

-- ---------------------------------------------------------------- 3. VIP alternation

test("VIP heads scan the ledge for the first half of each VipPeriod, the pit for the rest, continuously", function()
	local prepared = prepareAll(MOMENT_LIMITS)
	local blend, d = SCAN.alternateBlend, SCAN.alternateDuty * SCAN.alternatePeriod
	-- the steepest slope of the blend: smooth5's, sampled
	local slope = 0
	for k = 1, 1000 do
		slope = math.max(slope, (Motion.smooth5(k / 1000) - Motion.smooth5((k - 1) / 1000)) * 1000)
	end
	local step = SWEEP_STEP / 2
	local worstJump, worstOff, vipCount = 0, 0, 0
	for i, h in Eclipse.heads do
		local p = prepared[i]
		local alternate = p.alternate
		if alternate == nil then
			continue
		end
		vipCount += 1
		local a, b = p.primary, alternate
		-- the target's top speed: both zones' sines plus the blend's travel between them
		local function sineSpeed(z: Zone): number
			return z.halfExtents.x * TURN / SCAN.period + z.halfExtents.z * TURN / (SCAN.period * SCAN.ratio)
		end
		local apart = Vec.norm(Vec.sub(a.center, b.center)) + Vec.norm(a.halfExtents) + Vec.norm(b.halfExtents)
		local bound = (sineSpeed(a) + sineSpeed(b) + apart * slope / blend) * step
		local previous: Vec3? = nil
		for k = 0, math.floor(2 * SCAN.alternatePeriod / step) do
			local t = k * step
			local u = t % SCAN.alternatePeriod
			local w = BaselineScan.alternateWeight(SCAN, t)
			if u >= blend and u < d then
				assert(w == 1, string.format("%s t=%g: on the ledge", h.name, t))
			elseif u >= d + blend then
				assert(w == 0, string.format("%s t=%g: on the pit", h.name, t))
			end
			-- today's switch (t % VipPeriod < VipPeriod / 2) runs ledge first, as BaselineScan's duty does
			assert((u < d) == (u < K.HEAD_VIP_PERIOD / 2), "ledge first, for half the period")
			local energy = 1
			local pan, tilt = BaselineScan.aim(p, SCAN, t, energy, 1)
			assert(pan ~= nil and tilt ~= nil, h.name .. ": aimable")
			local target = contractTarget(p, t, BaselineScan.spread(SCAN, energy))
			worstOff = math.max(worstOff, offBeam(p.fixture, pan, tilt, target))
			if previous ~= nil then
				local jump = Vec.norm(Vec.sub(target, previous))
				worstJump = math.max(worstJump, jump / bound)
				assert(
					jump <= bound,
					string.format("%s t=%g: target jumps %.3f studs (bound %.3f)", h.name, t, jump, bound)
				)
			end
			previous = target
		end
	end
	print(
		string.format(
			"      %d VIP heads: worst step %.3f of the bound, beam off the contract's target %.3e studs",
			vipCount,
			worstJump,
			worstOff
		)
	)
	assert(vipCount == 2, "two VIP heads")
	assert(worstOff <= LENGTH_TOLERANCE, "the beam passes through the contract's target")
end)

-- ---------------------------------------------------------------- 4. the reach bound

-- ClubRig's floor approach, written out apart from BaselineScan: a target farther than range comes in along the floor
-- to sqrt(range^2 - dy^2) from the point under the head
local function clubRigApproach(origin: Vec3, target: Vec3, range: number): Vec3
	local r = Vec.sub(target, origin)
	local flat = math.sqrt(r.x * r.x + r.z * r.z)
	local reachFlat = math.sqrt(math.max(range * range - r.y * r.y, 0))
	if flat <= reachFlat then
		return target
	end
	return Vec.new(origin.x + r.x / flat * reachFlat, target.y, origin.z + r.z / flat * reachFlat)
end

local function bearing(origin: Vec3, p: Vec3): number
	return math.atan2(p.z - origin.z, p.x - origin.x)
end

-- one still target in a box with no extent, for a fixture, with or without the reach bound
local function stillAim(h: Head, at: Vec3, reach: number?): (number, number, Fixture)
	local id = "still"
	local zones =
		{ [id] = { id = id, center = at, halfExtents = Vec.new(0, 0, 0), topology = ShowNames.Topology.Surface } }
	local scan = table.clone(SCAN)
	scan.zoneId, scan.alternates, scan.reach = id, {}, reach
	assert(BaselineScan.valid(scan, zones), "the still scan is valid")
	local f = fixtureOf(h, OPEN_LIMITS)
	local pan, tilt, _, reason = BaselineScan.aim(BaselineScan.prepare(f, REST, scan, zones), scan, 0, 1, 1)
	assert(pan ~= nil and tilt ~= nil, "still target aimable: " .. tostring(reason))
	return pan, tilt, f
end

test(
	"reach: a target past reach lands on the floor exactly reach away in its plan direction; inside, unchanged",
	function()
		local h = Eclipse.heads[Eclipse.cases[5].head]
		local far = Eclipse.cases[5].target
		local pan, tilt, f = stillAim(h, far, K.HEAD_RANGE)
		local hit = floorPoint(f, pan, tilt, far.y)
		local length = Vec.norm(Vec.sub(hit, f.position))
		assert(math.abs(length - K.HEAD_RANGE) <= REACH_TOLERANCE, string.format("beam %.12f long", length))
		assert(math.abs(wrap(bearing(f.position, hit) - bearing(f.position, far))) <= REACH_TOLERANCE, "same bearing")
		assert(math.abs(hit.y - far.y) <= REACH_TOLERANCE, "on the floor plane")
		local today = clubRigApproach(f.position, far, K.HEAD_RANGE)
		assert(planDistance(hit, today) <= LENGTH_TOLERANCE, "where ClubRig's floor approach puts it")
		local inside = Eclipse.cases[1].target
		local p0, t0 = stillAim(h, inside, nil)
		local p1, t1 = stillAim(h, inside, K.HEAD_RANGE)
		assert(p0 == p1 and t0 == t1, "a target inside reach keeps its pose exactly")
		-- a reach shorter than the drop to the floor: the fixture's floor point, the nearest the floor offers
		local drop = f.position.y - far.y
		local sp, st = stillAim(h, far, drop / 2)
		assert(planDistance(floorPoint(f, sp, st, far.y), f.position) <= REACH_TOLERANCE, "straight down")
		print(string.format("      case E: beam %.12f, ClubRig's point off by %.3e", length, planDistance(hit, today)))
	end
)

test(
	"reach: over the sweep every beam is within reach, bounded where ClubRig's approach moves it, else exact",
	function()
		local open, bound = prepareAll(OPEN_LIMITS), prepareAll(OPEN_LIMITS, SCAN_REACH)
		local counts, worstOpen, worstBound, worstOff, samples = {}, 0, 0, 0, 0
		for _, energy in ENERGIES do
			local spread = BaselineScan.spread(SCAN, energy)
			for i, h in Eclipse.heads do
				local f = bound[i].fixture
				for k = 0, math.floor(SWEEP_END / SWEEP_STEP) do
					local t = k * SWEEP_STEP
					local target = contractTarget(open[i], t, spread)
					local pan, tilt, _, reason = BaselineScan.aim(bound[i], SCAN_REACH, t, energy, 1)
					assert(pan ~= nil and tilt ~= nil, string.format("%s t=%g: %s", h.name, t, tostring(reason)))
					local hit = floorPoint(f, pan, tilt, target.y)
					local length = Vec.norm(Vec.sub(hit, f.position))
					local openLength = Vec.norm(Vec.sub(target, f.position))
					worstOpen, worstBound = math.max(worstOpen, openLength), math.max(worstBound, length)
					assert(
						length <= K.HEAD_RANGE + REACH_TOLERANCE,
						string.format("%s t=%g: beam %.6f", h.name, t, length)
					)
					local today = clubRigApproach(f.position, target, K.HEAD_RANGE)
					if today ~= target then
						counts[h.name] = (counts[h.name] or 0) + 1
						worstOff = math.max(worstOff, planDistance(hit, today))
					else
						local p0, t0 = BaselineScan.aim(open[i], SCAN, t, energy, 1)
						assert(
							p0 == pan and t0 == tilt,
							string.format("%s t=%g: inside reach, the unbounded pose", h.name, t)
						)
					end
					samples += 1
				end
			end
		end
		local list = {}
		for _, h in Eclipse.heads do
			table.insert(list, string.format("%s %d", h.name, counts[h.name] or 0))
		end
		print(
			string.format(
				"      %d samples: unbounded beams up to %.3f, bounded up to %.12f, off ClubRig's point %.3e; bounded: %s",
				samples,
				worstOpen,
				worstBound,
				worstOff,
				table.concat(list, ", ")
			)
		)
		assert(worstOff <= LENGTH_TOLERANCE, "bounded targets sit where ClubRig's floor approach puts them")
		for _, n in B1_HEADS do
			assert((counts[Eclipse.heads[n].name] or 0) > 0, Eclipse.heads[n].name .. " is bounded somewhere")
		end
	end
)

test("reach: at b1's times Head_2's and Head_4's beams are within reach at every energy", function()
	local open, bound = prepareAll(OPEN_LIMITS), prepareAll(OPEN_LIMITS, SCAN_REACH)
	for _, n in B1_HEADS do
		local h = Eclipse.heads[n]
		local f = bound[n].fixture
		local worstOpen, worstBound = 0, 0
		for _, window in B1_WINDOWS do
			for k = 0, math.floor((window[2] - window[1]) / SWEEP_STEP + 0.5) do
				local t = window[1] + k * SWEEP_STEP
				for e = 0, math.floor(1 / B1_ENERGY_STEP + 0.5) do
					local energy = e * B1_ENERGY_STEP
					local target = contractTarget(open[n], t, BaselineScan.spread(SCAN, energy))
					local pan, tilt = BaselineScan.aim(bound[n], SCAN_REACH, t, energy, 1)
					assert(pan ~= nil and tilt ~= nil, string.format("%s t=%g: aimable", h.name, t))
					local length = Vec.norm(Vec.sub(floorPoint(f, pan, tilt, target.y), f.position))
					worstOpen = math.max(worstOpen, Vec.norm(Vec.sub(target, f.position)))
					worstBound = math.max(worstBound, length)
				end
			end
		end
		print(string.format("      %s: unbounded up to %.3f, bounded up to %.12f", h.name, worstOpen, worstBound))
		if n == B1_HEADS[1] then
			assert(worstOpen > K.HEAD_RANGE, h.name .. ": b1's case reproduces unbounded")
		end
		assert(worstBound <= K.HEAD_RANGE + REACH_TOLERANCE, h.name .. ": within reach")
	end
end)

test("reach: under option A the bound never raises a joint rate on ECLIPSE's mounts", function()
	local open, bound = prepareAll(MOMENT_LIMITS), prepareAll(MOMENT_LIMITS, SCAN_REACH)
	local dt, slower, samples = PathRate.STEP, 0, 0
	for _, energy in ENERGIES do
		for i, h in Eclipse.heads do
			local lim = open[i].fixture.limits :: Limits
			for k = 0, math.floor(SWEEP_END / SWEEP_STEP) do
				local t = k * SWEEP_STEP
				local a0, b0, speed = BaselineScan.aim(open[i], SCAN, t, energy, 1)
				local a1, b1 = BaselineScan.aim(open[i], SCAN, t + dt, energy, 1)
				local c0, d0, boundSpeed, reason = BaselineScan.aim(bound[i], SCAN_REACH, t, energy, 1)
				local c1, d1 = BaselineScan.aim(bound[i], SCAN_REACH, t + dt, energy, 1)
				assert(
					reason ~= REASON.Downgraded and boundSpeed == speed,
					"option A: never Downgraded, the same speed"
				)
				if
					a0 == nil
					or b0 == nil
					or a1 == nil
					or b1 == nil
					or c0 == nil
					or d0 == nil
					or c1 == nil
					or d1 == nil
				then
					continue
				end
				local function ratio(p0: number, q0: number, p1: number, q1: number): number
					return math.max(
						math.abs(wrap(p1 - p0)) / dt / (lim.panVelocity * speed),
						math.abs(q1 - q0) / dt / (lim.tiltVelocity * speed)
					)
				end
				local was, now = ratio(a0, b0, a1, b1), ratio(c0, d0, c1, d1)
				assert(now <= was + REACH_TOLERANCE, string.format("%s t=%g: %.6f over %.6f", h.name, t, now, was))
				slower += if now < was then 1 else 0
				samples += 1
			end
		end
	end
	print(string.format("      %d steps: none faster, %d slower under the bound", samples, slower))
	assert(slower > 0, "the bound holds some tilt")
end)

-- ---------------------------------------------------------------- 5. determinism

test("the same time gives the same intent in any evaluation order", function()
	for _, scan in { SCAN, SCAN_REACH } do
		local prepared = prepareAll(MOMENT_LIMITS, scan)
		local times = {}
		for k = 0, 400 do
			table.insert(times, (k * 7919) % 401 * SWEEP_END / 401)
		end
		local function run(order: { number }): { [number]: string }
			local out = {}
			for _, t in order do
				local row = {}
				for i = 1, #prepared do
					local pan, tilt, speed, reason = BaselineScan.aim(prepared[i], scan, t, 0.5, 1)
					table.insert(
						row,
						string.format("%.17g %.17g %.17g %s", pan or 0 / 0, tilt or 0 / 0, speed, tostring(reason))
					)
				end
				out[t] = table.concat(row, ";")
			end
			return out
		end
		local forward = run(times)
		local reversed = {}
		for k = #times, 1, -1 do
			table.insert(reversed, times[k])
		end
		local back = run(reversed)
		for _, t in times do
			assert(forward[t] == back[t], string.format("t=%g differs by order", t))
		end
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " BASELINE golden test(s) failed: " .. table.concat(failed, "; "))
end
