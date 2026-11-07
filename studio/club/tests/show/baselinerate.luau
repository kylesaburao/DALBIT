--!strict
-- Offline tests for BASELINE's rate check (studio/club/client/Show/BaselineScan.luau, PathRate.luau and Aim.luau) on
-- the tests' synthetic rig (rig.luau): the wrapped angular difference, the emitted path sampled at FRAME over several
-- scan periods at energy 1 and measured by wrapped joint rates against the caps times the speed share, the
-- the analytic rate against the difference measure, the default and limitSpread false (the wanted spread, never
-- lowered), the opt-in limitSpread true (the Downgraded flag set exactly where the spread is lowered, the lowered path
-- within the caps, the spread continuous through the alternate blend), and Aim.worldPointInto (no allocation, the same
-- values as worldPoint), and the reach bound (scan.reach) under both: a reach that bounds part of the path keeps the
-- stock heads within the caps with the check off, and with it on flags Downgraded exactly where the spread is lowered
-- and keeps the lowered path within the caps; reach nil or positive. Run from the repo root:
--     luau studio/club/tests/show/baselinerate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Aim = require("../../client/Show/Aim")
local BaselineScan = require("../../client/Show/BaselineScan")
local PathRate = require("../../client/Show/PathRate")
local Vec = require("../../client/Show/Vec")
local RateReference = require("./rate_reference")
local Rig = require("./rig")

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type BaselineScanParams = ShowTypes.BaselineScan
type RestPose = ShowTypes.RestPose

local REASON = ShowNames.Reason
-- the scan with the opt-in rate check on
local function limited(scan: BaselineScanParams): BaselineScanParams
	local copy = table.clone(scan)
	copy.limitSpread = true
	return copy
end

-- the renderer's frame rate the emitted path is sampled at, and how many scan periods are sampled
local FRAME = 1 / 60
local PERIODS = 10
-- a frame-difference ratio may pass 1 by this much: the table is sampled, the frames are finite differences
local RATE_SLACK = 0.05
-- the share of the stock caps a slow head keeps, so its full spread can't fit and the spread is lowered
local SLOW_SHARE = 0.3
-- the blend test's share of the stock caps, where the pit and the ledge allow spreads at least BLEND_GAP apart
local BLEND_SHARE = 0.1
local BLEND_GAP = 0.05
local TOLERANCE = 1e-12
-- a reach that bounds part of every head's pit scan: past the rig's nearest floor point (Rig.HEIGHT below the heads)
-- and short of its farthest pit corner
local BITING_REACH = Rig.HEIGHT + 4

-- the scan with the reach bound set
local function reaching(scan: BaselineScanParams, reach: number): BaselineScanParams
	local copy = table.clone(scan)
	copy.reach = reach
	return copy
end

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

local function near(a: number, b: number, what: string, tolerance: number?)
	local tol = if tolerance ~= nil then tolerance else TOLERANCE
	if not (math.abs(a - b) <= tol) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function zones(): { [string]: Zone }
	local out: { [string]: Zone } = {}
	for _, z in Rig.manifest().zones do
		out[z.id] = z
	end
	return out
end

-- how many of a fixture's frames the reach bound moves (the bounded and unbounded poses differ)
local function boundedFrames(f: Fixture, scan: BaselineScanParams, reach: number): number
	local open = BaselineScan.prepare(f, f.rest :: RestPose, scan, zones())
	local bound = reaching(scan, reach)
	local held = BaselineScan.prepare(f, f.rest :: RestPose, bound, zones())
	local count = 0
	for i = 0, math.floor(PERIODS * scan.period / FRAME) do
		local t = i * FRAME
		local p0, t0 = BaselineScan.aim(open, scan, t, 1, 1)
		local p1, t1 = BaselineScan.aim(held, bound, t, 1, 1)
		count += if p0 ~= p1 or t0 ~= t1 then 1 else 0
	end
	return count
end

local function slowed(f: Fixture, share: number): Fixture
	local copy = table.clone(f)
	local limits = table.clone(f.limits :: ShowTypes.Limits)
	limits.panVelocity *= share
	limits.tiltVelocity *= share
	copy.limits = limits
	return copy
end

-- one fixture's emitted path at energy 1, measured frame to frame: the worst wrapped rate ratio on flagged and on
-- unflagged frames, the frame counts, and how many unflagged frames pass the caps (outside the documented exclusions)
type Measure = {
	flagged: number,
	unflagged: number,
	flaggedFrames: number,
	frames: number,
	overUnflagged: number,
	overFlagged: number,
	rawWorst: number,
}

-- whether a frame step is one BASELINE documents as left to the renderer: inside PathRate's singular cone or during
-- the alternate blend
local function excluded(scan: BaselineScanParams, t: number, tilt: number, previousTilt: number): boolean
	local w0, w1 = BaselineScan.alternateWeight(scan, t - FRAME), BaselineScan.alternateWeight(scan, t)
	if (w0 > 0 and w0 < 1) or (w1 > 0 and w1 < 1) or w0 ~= w1 then
		return true
	end
	local c = PathRate.SINGULAR_COSINE
	return math.abs(math.cos(tilt)) < c or math.abs(math.cos(previousTilt)) < c
end

local function measure(f: Fixture, scan: BaselineScanParams): Measure
	local prepared = BaselineScan.prepare(f, f.rest :: RestPose, scan, zones())
	local limits = f.limits :: ShowTypes.Limits
	local m: Measure = {
		flagged = 0,
		unflagged = 0,
		flaggedFrames = 0,
		frames = 0,
		overUnflagged = 0,
		overFlagged = 0,
		rawWorst = 0,
	}
	local previousPan: number?, previousTilt: number? = nil, nil
	for i = 0, math.floor(PERIODS * scan.period / FRAME) do
		local t = i * FRAME
		local pan, tilt, speed, reason = BaselineScan.aim(prepared, scan, t, 1, 1)
		if pan ~= nil and tilt ~= nil and previousPan ~= nil and previousTilt ~= nil then
			local panRate = math.abs(Aim.wrapAngle(pan - previousPan)) / FRAME
			local tiltRate = math.abs(tilt - previousTilt) / FRAME
			local ratio = math.max(panRate / (limits.panVelocity * speed), tiltRate / (limits.tiltVelocity * speed))
			m.rawWorst = math.max(m.rawWorst, math.abs(pan - previousPan) / FRAME / (limits.panVelocity * speed))
			if not excluded(scan, t, tilt, previousTilt) then
				m.frames += 1
				local over = ratio > 1 + RATE_SLACK
				if reason == REASON.Downgraded then
					m.flaggedFrames += 1
					m.flagged = math.max(m.flagged, ratio)
					m.overFlagged += if over then 1 else 0
				else
					m.unflagged = math.max(m.unflagged, ratio)
					m.overUnflagged += if over then 1 else 0
				end
			end
		end
		previousPan, previousTilt = pan, tilt
	end
	return m
end

local function report(id: string, m: Measure): string
	return string.format(
		"%s flagged %.3f (%d frames, %d over) unflagged %.3f (%d over) raw %.1f",
		id,
		m.flagged,
		m.flaggedFrames,
		m.overFlagged,
		m.unflagged,
		m.overUnflagged,
		m.rawWorst
	)
end

test("Aim.wrapAngle wraps into (-pi, pi]", function()
	near(Aim.wrapAngle(0), 0, "zero")
	near(Aim.wrapAngle(math.pi), math.pi, "pi stays")
	near(Aim.wrapAngle(-math.pi), math.pi, "-pi is pi")
	near(Aim.wrapAngle(3.136 - -3.112), 6.248 - 2 * math.pi, "the probe's step behind the head", 1e-9)
	near(Aim.wrapAngle(5 * math.pi + 0.25), -math.pi + 0.25, "several turns", 1e-9)
	near(Aim.wrapAngle(-0.5), -0.5, "small negative")
end)

test("PathRate measures a target crossing behind the head by the wrapped difference", function()
	local f = Rig.fixture("probe", Rig.RING_OUTER, Rig.OUTER, 0, 0)
	-- mount-local +Z is world +X here: a point beyond the head at pan near +-pi, moving across the seam
	local pan, tilt = PathRate.rates(f, { pan = math.pi, tilt = -0.5 }, Vec.new(12, 0, 0), Vec.new(0, 0, 4))
	assert(pan ~= nil and tilt ~= nil, "measured")
	assert(pan < 2, "a small pan rate, not a 2 pi jump: " .. pan)
end)

test("the reference instantRates agrees with the difference measure and skips what aim can't reach", function()
	local f = Rig.fixture("probe", Rig.RING_INNER, Rig.INNER, 135, 0)
	local rest = f.rest :: RestPose
	local cases = { { Vec.new(2, 0, 1), Vec.new(3, 0, -1) }, { Vec.new(-3, 0, 3.2), Vec.new(-1, 0, 4) } }
	for k, case in cases do
		local pan, tilt = PathRate.exactRates(f, rest, case[1], case[2])
		local ip, it = RateReference.instantRates(f, case[1], case[2])
		assert(pan ~= nil and tilt ~= nil and ip ~= nil and it ~= nil, "measured " .. k)
		near(ip, pan, "pan rate " .. k, 1e-2 * math.max(1, pan))
		near(it, tilt, "tilt rate " .. k, 1e-2 * math.max(1, tilt))
	end
	local up = RateReference.instantRates(f, Vec.new(0, 20, 0), Vec.new(1, 0, 0))
	assert(up == nil, "a target above the tilt range is unreachable")
	assert(not Aim.reachable(f.limits :: ShowTypes.Limits, 0, 0.5), "tilt up is outside the limits")
	assert(Aim.reachable(f.limits :: ShowTypes.Limits, 0, -0.5), "tilt down is inside")
end)

test(
	"a footprint: instantRates follows Aim.aimAt's moved target, and none leaves the rates exactly as worldRates",
	function()
		local plain = Rig.fixture("probe", Rig.RING_INNER, Rig.INNER, 135, 0)
		local f = table.clone(plain)
		f.footprint = { pivot = Vec.new(0, 0, 0), centre = Vec.new(-5, 0, 3), scale = 1 / 2 }
		local rest = f.rest :: RestPose
		for k, case in { { Vec.new(2, 0, 1), Vec.new(3, 0, -1) }, { Vec.new(-3, 0, 3.2), Vec.new(-1, 0, 4) } } do
			local pan, tilt = PathRate.exactRates(f, rest, case[1], case[2])
			local ip, it = RateReference.instantRates(f, case[1], case[2])
			assert(pan ~= nil and tilt ~= nil and ip ~= nil and it ~= nil, "measured " .. k)
			near(ip, pan, "pan rate " .. k, 1e-2 * math.max(1, pan))
			near(it, tilt, "tilt rate " .. k, 1e-2 * math.max(1, tilt))
			local p0, t0, c0 = RateReference.instantRates(plain, case[1], case[2])
			local p1, t1, c1 = RateReference.worldRates(plain, case[1], case[2])
			assert(p0 == p1 and t0 == t1 and c0 == c1, "no footprint, the same rates " .. k)
		end
	end
)

test("the worst-share forms match testing every sample, with an unreachable sample the largest", function()
	local plain = Rig.fixture("probe", Rig.RING_INNER, Rig.INNER, 135, 0)
	local moved = table.clone(plain)
	moved.footprint = { pivot = Vec.new(0, 0, 0), centre = Vec.new(-5, 0, 3), scale = 1 / 2 }
	local limits = plain.limits :: ShowTypes.Limits
	local open = table.clone(limits)
	open.panMin, open.panMax, open.tiltMin, open.tiltMax = -2 * math.pi, 2 * math.pi, -math.pi, math.pi
	local p = plain.position
	local samples = {
		{ Vec.new(2, 0, 1), Vec.new(3, 0, -1) },
		{ Vec.new(p.x + 2, p.y + 2, p.z), Vec.new(4, 40, 40) }, -- above the head, and far the fastest
		{ Vec.new(-3, 0, 3.2), Vec.new(-1, 0, 4) },
	}
	-- the worst by testing every sample, the rates from any of the fixture's forms
	local function everySample(rates: (Vec3, Vec3) -> (number?, number?, number)): number
		local worst = 0
		for _, sample in samples do
			local pan, tilt, cosTilt = rates(sample[1], sample[2])
			if pan ~= nil and tilt ~= nil and cosTilt >= PathRate.SINGULAR_COSINE then
				worst = math.max(worst, PathRate.ratio(limits, pan, tilt))
			end
		end
		return worst
	end
	local fixtures: { [string]: Fixture } = { plain = plain, moved = moved }
	for name, f in fixtures do
		local worldForm, footprintForm, sumForm = 0, 0, 0
		for _, sample in samples do
			local a, v = sample[1], sample[2]
			worldForm = PathRate.worstWorldShare(f, limits, worldForm, a.x, a.y, a.z, v.x, v.y, v.z)
			footprintForm = PathRate.worstShare(f, limits, footprintForm, a.x, a.y, a.z, v.x, v.y, v.z)
			sumForm = PathRate.worstSumShare(f, limits, sumForm, a.x, a.y, a.z, v.x, 0, 0, 0, v.y, v.z)
		end
		local wantWorld = everySample(function(a: Vec3, v: Vec3)
			return RateReference.worldRates(f, a, v)
		end)
		local wantFootprint = everySample(function(a: Vec3, v: Vec3)
			return RateReference.instantRates(f, a, v)
		end)
		local wantSum = everySample(function(a: Vec3, v: Vec3)
			local panA, tiltA, cosTilt = RateReference.instantRates(f, a, Vec.new(v.x, 0, 0))
			local panB, tiltB = RateReference.instantRates(f, a, Vec.new(0, v.y, v.z))
			if panA == nil or tiltA == nil or panB == nil or tiltB == nil then
				return nil, nil, cosTilt
			end
			return panA + panB, tiltA + tiltB, cosTilt
		end)
		assert(worldForm == wantWorld, name .. ": the world form")
		assert(footprintForm == wantFootprint, name .. ": the footprint form")
		assert(sumForm == wantSum, name .. ": the sum form")

		local unlimited = table.clone(f)
		unlimited.limits = open
		local fast = samples[2]
		local pan, tilt = RateReference.instantRates(unlimited, fast[1], fast[2])
		assert(pan ~= nil and tilt ~= nil, name .. ": measured with open limits")
		assert(
			RateReference.instantRates(f, fast[1], fast[2]) == nil,
			name .. ": unreachable under the fixture's limits"
		)
		assert(
			PathRate.ratio(limits, pan, tilt) > footprintForm,
			name .. ": its ratio is above the worst it didn't set"
		)
		assert(footprintForm > 0, name .. ": the reachable samples set the worst")
	end
end)

test("levelShares hands each level the level below as its floor, and a lower measure can't lower the table", function()
	local measured = { 0.5, 0.25, 0.75 }
	local floors: { number } = {}
	local shares = PathRate.levelShares(#measured, function(scale: number, floor: number): number
		local k = math.round(scale * #measured)
		floors[k] = floor
		return measured[k]
	end)
	for k, want in { 0, 0.5, 0.5 } do
		assert(floors[k] == want, "the floor of level " .. k)
	end
	for k, want in { 0, 0.5, 0.5, 0.75 } do
		assert(shares[k] == want, "the share of level " .. k)
	end
end)

test("a footprint applies once, before the reach bound", function()
	local plain = Rig.fixture("probe", Rig.RING_INNER, Rig.INNER, 135, 0)
	local f = table.clone(plain)
	local footprint: ShowTypes.Footprint =
		{ pivot = Vec.new(0, 0, 0), centre = Vec.new(f.position.x, 0, f.position.z), scale = 1 / 2 }
	f.footprint = footprint
	local stock = Rig.config({}).baselineScan
	local scan = reaching(stock, Rig.HEIGHT + 0.2)
	local rest = f.rest :: RestPose
	local pit = zones()[scan.zoneId]
	local c, h = pit.center, pit.halfExtents
	local prepared = BaselineScan.prepare(f, rest, scan, zones())
	local bounded = 0
	for i = 0, 60 do
		local t = i * scan.period / 60
		local pan, tilt = BaselineScan.aim(prepared, scan, t, 1, 1)
		assert(pan ~= nil and tilt ~= nil, "aimed at " .. i)
		local spread = BaselineScan.spread(scan, 1)
		local sx = math.sin(2 * math.pi * t / scan.period + prepared.phi) * spread
		local sz = math.sin(2 * math.pi * t / (scan.period * scan.ratio) + prepared.phi) * spread
		local x, z = Aim.footprintXZ(footprint, c.x + h.x * sx, c.z + h.z * sz)
		local y = c.y - h.y
		-- by hand: the moved target, then the bound round the head's floor point
		local dx, dz = x - f.position.x, z - f.position.z
		local d = math.sqrt(dx * dx + dz * dz)
		local dy = y - f.position.y
		local r = math.sqrt(math.max((scan.reach :: number) ^ 2 - dy * dy, 0))
		if d > r then
			x, z = f.position.x + dx * r / d, f.position.z + dz * r / d
			bounded += 1
		end
		local direct = Aim.aimAtWorld(plain, Vec.new(x, y, z), rest)
		assert(direct.ok, "direct " .. i)
		near(pan, direct.value.pan, "pan " .. i, TOLERANCE)
		near(tilt, direct.value.tilt, "tilt " .. i, TOLERANCE)
	end
	assert(bounded > 0, "the reach bound never bit")
end)

test("BASELINE's emitted path keeps every stock head within the caps outside the documented exclusions", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	for _, f in config.manifest.fixtures do
		local m = measure(f, config.baselineScan)
		print("      " .. report(f.id, m))
		assert(m.overFlagged == 0 and m.overUnflagged == 0, f.id .. " passes the caps: " .. report(f.id, m))
	end
end)

test("limitSpread true: a slow head's lowered spread is flagged Downgraded and its path fits the caps", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local scan = limited(config.baselineScan)
	local lowered = 0
	for _, f in config.manifest.fixtures do
		local m = measure(slowed(f, SLOW_SHARE), scan)
		print("      " .. report(f.id, m))
		lowered += m.flaggedFrames
		assert(m.overFlagged == 0, f.id .. " flagged yet over the caps: " .. report(f.id, m))
		assert(m.overUnflagged == 0, f.id .. " over the caps unflagged: " .. report(f.id, m))
	end
	assert(lowered > 0, "some spread lowered")
end)

test("limitSpread true: a head that fits is never flagged", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local scan = limited(config.baselineScan)
	for _, f in config.manifest.fixtures do
		local fast = slowed(f, 100)
		local m = measure(fast, scan)
		assert(m.flaggedFrames == 0, f.id .. " flagged with caps to spare: " .. report(f.id, m))
	end
end)

test(
	"the default and limitSpread false keep the wanted spread, never Downgraded, the path left to the renderer",
	function()
		local config = Rig.config({ ShowNames.SceneId.Baseline })
		local off = table.clone(config.baselineScan)
		off.limitSpread = false
		local default = table.clone(config.baselineScan)
		default.limitSpread = nil
		for _, scan in { default, off } do
			local setting = scan.limitSpread
			for _, f in config.manifest.fixtures do
				local slow = slowed(f, SLOW_SHARE)
				local prepared = BaselineScan.prepare(slow, slow.rest :: RestPose, scan, zones())
				for t = 0, 3 * scan.period, 0.5 do
					for _, energy in { 0, 0.5, 1 } do
						local spread, lowered = BaselineScan.appliedSpread(prepared, scan, t, energy, 1)
						local what = string.format("%s %s spread at %g energy %g", tostring(setting), f.id, t, energy)
						assert(spread == BaselineScan.spread(scan, energy), what)
						assert(not lowered, what .. " lowered")
					end
				end
				local m = measure(slow, scan)
				print("      " .. tostring(setting) .. " " .. report(f.id, m))
				assert(m.flaggedFrames == 0, f.id .. " flagged with the check off")
			end
		end
	end
)

test("limitSpread true: BASELINE's spread stays continuous through the alternate blend", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local scan = limited(config.baselineScan)
	local blends = 0
	for id in scan.alternates do
		local f: Fixture? = nil
		for _, g in config.manifest.fixtures do
			if g.id == id then
				f = slowed(g, BLEND_SHARE)
			end
		end
		assert(f ~= nil, "alternating fixture " .. id)
		local prepared = BaselineScan.prepare(f, f.rest :: RestPose, scan, zones())
		local previous = BaselineScan.appliedSpread(prepared, scan, 0, 1, 1)
		local held = BaselineScan.appliedSpread(prepared, scan, scan.alternateBlend, 1, 1)
		assert(math.abs(held - previous) > BLEND_GAP, string.format("%s zones allow %.3f and %.3f", id, previous, held))
		local step = FRAME / 12
		for i = 1, math.floor(scan.alternatePeriod / step) do
			local spread = BaselineScan.appliedSpread(prepared, scan, i * step, 1, 1)
			assert(
				math.abs(spread - previous) < 0.01,
				string.format("%s spread steps at %.4f: %.3f to %.3f", id, i * step, previous, spread)
			)
			previous = spread
		end
		blends += 1
	end
	assert(blends > 0, "some fixture alternates")
end)

test("Aim.worldPointInto writes worldPoint's values into the given table and returns it", function()
	local f = Rig.fixture("probe", Rig.RING_INNER, Rig.INNER, 135, 0)
	local out = Vec.new(0, 0, 0)
	for _, pose in { { 0, -0.5 }, { 2.5, -1.2 }, { -7, -0.1 } } do
		local want = Aim.worldPoint(f, pose[1], pose[2], 9.5)
		local got = Aim.worldPointInto(f, pose[1], pose[2], 9.5, out)
		assert(rawequal(got, out), "the same table")
		near(got.x, want.x, "x")
		near(got.y, want.y, "y")
		near(got.z, want.z, "z")
	end
end)

test("speedScale scales the speed share and must sit in (0, 1]", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local scan = table.clone(config.baselineScan)
	local SCALE = 1 / 3 -- ECLIPSE's today-over-moment cap ratio, the adapter's value
	local base = BaselineScan.speedShare(scan, 0.5)
	scan.speedScale = SCALE
	near(BaselineScan.speedShare(scan, 0.5), base * SCALE, "scaled share")
	assert(BaselineScan.valid(scan, zones()), "a scale in (0, 1] is valid")
	for _, bad in { 0, -0.5, 1.5 } do
		scan.speedScale = bad
		assert(not BaselineScan.valid(scan, zones()), "speedScale " .. tostring(bad) .. " is refused")
	end
end)

test("reach: with the check off, a reach that bounds the path keeps the stock heads within the caps", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local scan = reaching(config.baselineScan, BITING_REACH)
	local moved = 0
	for _, f in config.manifest.fixtures do
		local m = measure(f, scan)
		moved += boundedFrames(f, config.baselineScan, BITING_REACH)
		print("      reach " .. report(f.id, m))
		assert(m.flaggedFrames == 0, f.id .. " flagged with the check off")
		assert(m.overFlagged == 0 and m.overUnflagged == 0, f.id .. " passes the caps: " .. report(f.id, m))
	end
	print(string.format("      %d frames bounded", moved))
	assert(moved > 0, "the reach bounds some frames")
end)

test("reach: limitSpread true flags Downgraded exactly where lowered and the lowered path fits the caps", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local scan = reaching(limited(config.baselineScan), BITING_REACH)
	local lowered, moved = 0, 0
	for _, f in config.manifest.fixtures do
		local slow = slowed(f, SLOW_SHARE)
		local m = measure(slow, scan)
		print("      reach " .. report(f.id, m))
		lowered += m.flaggedFrames
		moved += boundedFrames(slow, limited(config.baselineScan), BITING_REACH)
		assert(m.overFlagged == 0, f.id .. " flagged yet over the caps: " .. report(f.id, m))
		assert(m.overUnflagged == 0, f.id .. " over the caps unflagged: " .. report(f.id, m))
		local prepared = BaselineScan.prepare(slow, slow.rest :: RestPose, scan, zones())
		for t = 0, 3 * scan.period, 0.25 do
			local _, _, _, reason = BaselineScan.aim(prepared, scan, t, 1, 1)
			local _, flag = BaselineScan.appliedSpread(prepared, scan, t, 1, 1)
			if reason ~= REASON.Unreachable then
				assert((reason == REASON.Downgraded) == flag, string.format("%s t=%g: Downgraded iff lowered", f.id, t))
			end
		end
	end
	print(string.format("      %d frames bounded", moved))
	assert(lowered > 0, "some spread lowered")
	assert(moved > 0, "the reach bounds some frames")
end)

test("reach must be nil or positive and finite", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local scan = table.clone(config.baselineScan)
	assert(BaselineScan.valid(scan, zones()), "nil is valid")
	scan.reach = BITING_REACH
	assert(BaselineScan.valid(scan, zones()), "a positive reach is valid")
	for _, bad in { 0, -1, math.huge, 0 / 0 } do
		scan.reach = bad
		assert(not BaselineScan.valid(scan, zones()), "reach " .. tostring(bad) .. " is refused")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("baselinerate tests failed: " .. table.concat(failed, ", "))
end
