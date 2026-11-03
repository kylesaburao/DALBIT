--!strict
-- Offline tests for the show core's scenes and their helpers (studio/club/client/Show/Energy.luau, PathRate.luau,
-- BaselineScan.luau, Orbit.luau and Hammer.luau) on the tests' synthetic rig (rig.luau): the energy signal and its
-- smoothing, BASELINE's scan formula, alternation and rate downgrade, ORBIT's circle, comfort scale and measured rate
-- check (a slow head's circle shrunk, flagged and within the caps frame to frame), HAMMER's mirror
-- groups, flash subdivisions, held fans and downgraded moves, and unreachable targets reported, never clamped. Run
-- from the repo root:
--     luau studio/club/tests/show/scenes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Aim = require("../../client/Show/Aim")
local BeatMap = require("../../client/Show/BeatMap")
local Energy = require("../../client/Show/Energy")
local PathRate = require("../../client/Show/PathRate")
local BaselineScan = require("../../client/Show/BaselineScan")
local Orbit = require("../../client/Show/Orbit")
local Hammer = require("../../client/Show/Hammer")
local KeyedRandom = require("../../client/Show/KeyedRandom")
local Patterns = require("../../client/Show/Patterns")
local Vec = require("../../client/Show/Vec")
local Rig = require("./rig")

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type ScoreCue = ShowTypes.ScoreCue

-- the aim tolerance (brief 41: a forward aim within 1e-6 of the target direction)
local TOLERANCE = 1e-6
local REASON = ShowNames.Reason
-- ORBIT's rate test: the share of the stock caps a slow head keeps (its full circle can't fit) and a fast one gets,
-- and how far a frame-difference ratio may pass 1 (the table is sampled, the frames are finite differences)
local ORBIT_SLOW_SHARE = 0.05
local ORBIT_FAST_SHARE = 100
local ORBIT_RATE_SLACK = 0.05
-- the foot-point case: cap shares, mount radii inside the full circle's radius (the rig's pit at its orbit share),
-- the mount's angle round the pit and a rest tilt near straight down
local ORBIT_FOOT_SHARES = { 0.1, 0.05 }
local ORBIT_FOOT_RADII = { 1, 1.5, 2, 2.5 }
local ORBIT_FOOT_DEGREES = 30
local ORBIT_FOOT_TILT = -1.4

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string, tolerance: number?)
	local tol = if tolerance ~= nil then tolerance else TOLERANCE
	if not (math.abs(a - b) <= tol) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

-- the beam of (pan, tilt) points at target within TOLERANCE
local function aimsAt(f: Fixture, pan: number, tilt: number, target: Vec3, what: string)
	local beam = Aim.toWorld(f.rotation, Aim.direction(pan, tilt))
	local want = Vec.unit(Vec.sub(target, f.position))
	assert(want ~= nil, what .. ": target at the fixture")
	near(beam.x, want.x, what .. " x")
	near(beam.y, want.y, what .. " y")
	near(beam.z, want.z, what .. " z")
end

local function zones(): { [string]: Zone }
	local out: { [string]: Zone } = {}
	for _, z in Rig.manifest().zones do
		out[z.id] = z
	end
	return out
end

local function beatMap(bpm: number): BeatMap.BeatMap
	local map = BeatMap.fromAnalysis(Rig.analysis(bpm))
	assert(map.ok, "beat map")
	return map.value
end

test("Energy steps the sections' energies and means them over a span", function()
	local map = beatMap(Rig.BPM)
	local track = Energy.build(Rig.analysis(Rig.BPM), map)
	local phrase = Rig.PHRASE * 60 / Rig.BPM
	near(Energy.at(track, phrase * 0.5), Rig.ENERGIES[1], "first phrase")
	near(Energy.at(track, phrase * 3.5), Rig.ENERGIES[4], "fourth phrase")
	near(Energy.mean(track, phrase * 3, phrase * 4), Rig.ENERGIES[4], "phrase mean")
	near(Energy.mean(track, phrase * 2.5, phrase * 3.5), (Rig.ENERGIES[3] + Rig.ENERGIES[4]) / 2, "straddling mean")
	near(Energy.smoothed(track, phrase * 3, 2), (Rig.ENERGIES[3] + Rig.ENERGIES[4]) / 2, "centred window")
	near(Energy.at(track, -1), 0, "before the track is calm")
	near(Energy.at(track, phrase * 99), 0, "after the track is calm")
end)

test("Energy reads the energy curve when present: clamped, gaps calm", function()
	local analysis = Rig.analysis(Rig.BPM)
	analysis.curves = {
		energy = {
			hop = 1,
			start = 0,
			values = { 0.2, 0.4, 2, 0.6 },
			units = "share",
			gaps = { { startTime = 3, endTime = 4 } },
		},
	}
	local track = Energy.build(analysis, beatMap(Rig.BPM))
	near(Energy.at(track, 0.5), 0.3, "between samples")
	near(Energy.at(track, 2), 1, "clamped to 1")
	near(Energy.at(track, 2.5), 0.5, "towards the gap's calm")
	near(Energy.mean(track, 0, 1), 0.3, "trapezoid mean")
end)

test("PathRate measures a still target as still and a fast one against the caps", function()
	local f = Rig.fixture("probe", Rig.RING_OUTER, Rig.OUTER, 0, 0)
	local pan, tilt = PathRate.rates(f, f.rest :: ShowTypes.RestPose, Vec.new(2, 0, 0), Vec.new(0, 0, 0))
	near(pan :: number, 0, "pan still")
	near(tilt :: number, 0, "tilt still")
	local limits = f.limits :: ShowTypes.Limits
	eq(PathRate.headroom(limits, 0, 0), math.huge, "still path, unlimited headroom")
	near(PathRate.headroom(limits, 2 * limits.panVelocity, 0), 0.5, "twice the cap, half the size")
end)

test("BASELINE aims at the Lissajous over the pit floor and reports its speed share", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local z = zones()
	local scan = config.baselineScan
	local f = config.manifest.fixtures[6]
	local prepared = BaselineScan.prepare(f, f.rest :: ShowTypes.RestPose, scan, z)
	for _, t in { 0, 1.7, 12.25, 40 } do
		local energy = 0.5
		local pan, tilt, speed, reason = BaselineScan.aim(prepared, scan, t, energy, 1)
		local spread, lowered = BaselineScan.appliedSpread(prepared, scan, t, energy, 1)
		eq(lowered, reason == REASON.Downgraded, "flagged exactly when lowered")
		local pit = z[Rig.PIT]
		local phi = 2 * math.pi * f.phase
		local target = Vec.new(
			pit.center.x + pit.halfExtents.x * spread * math.sin(2 * math.pi * t / scan.period + phi),
			pit.center.y - pit.halfExtents.y,
			pit.center.z + pit.halfExtents.z * spread * math.sin(2 * math.pi * t / (scan.period * scan.ratio) + phi)
		)
		assert(pan ~= nil and tilt ~= nil, "reachable at " .. t)
		aimsAt(f, pan, tilt, target, "t " .. t)
		near(speed, BaselineScan.speedShare(scan, energy), "speed share")
	end
end)

test("BASELINE's alternate weight runs 0 to 1 and back, continuously", function()
	local scan = Rig.config({}).baselineScan
	near(BaselineScan.alternateWeight(scan, 0), 0, "start")
	near(BaselineScan.alternateWeight(scan, scan.alternateBlend), 1, "blended in")
	near(BaselineScan.alternateWeight(scan, scan.alternatePeriod * scan.alternateDuty - 0.01), 1, "held")
	local out = scan.alternatePeriod * scan.alternateDuty + scan.alternateBlend
	near(BaselineScan.alternateWeight(scan, out), 0, "blended out")
	local previous = BaselineScan.alternateWeight(scan, 0)
	for i = 1, 4000 do
		local w = BaselineScan.alternateWeight(scan, i * 0.01)
		assert(math.abs(w - previous) < 0.02, "continuous at " .. i)
		previous = w
	end
end)

test(
	"BASELINE with limitSpread lowers its spread explicitly where the caps can't follow; reduce motion lowers more",
	function()
		local config = Rig.config({})
		local f = Rig.fixture("slow", Rig.RING_OUTER, Rig.OUTER, 45, 0)
		local limits = f.limits :: ShowTypes.Limits
		limits.panVelocity, limits.tiltVelocity = 0.05, 0.05
		local scan = table.clone(config.baselineScan)
		scan.limitSpread = true
		local prepared = BaselineScan.prepare(f, f.rest :: ShowTypes.RestPose, scan, zones())
		assert(prepared.shares[#prepared.shares] > 1, "slow head's full spread passes its caps")
		local _, _, speed, reason = BaselineScan.aim(prepared, scan, 3, 1, 1)
		eq(reason, REASON.Downgraded, "reason")
		local _, _, calmSpeed = BaselineScan.aim(prepared, scan, 3, 1, Rig.CALM)
		local unlimited = BaselineScan.prepare(f, f.rest :: ShowTypes.RestPose, config.baselineScan, zones())
		local _, _, _, defaultReason = BaselineScan.aim(unlimited, config.baselineScan, 3, 1, 1)
		eq(defaultReason, nil, "the default never lowers")
		assert(calmSpeed < speed, "reduce motion lowers speed")
	end
)

test("an unreachable target is reported with nil aim, never clamped", function()
	local config = Rig.config({})
	local f = Rig.fixture("up", Rig.RING_OUTER, Rig.OUTER, 0, 0)
	local limits = f.limits :: ShowTypes.Limits
	limits.tiltMin, limits.tiltMax = 0.2, 1
	f.rest = { pan = 0, tilt = 0.5 }
	local prepared = BaselineScan.prepare(f, f.rest :: ShowTypes.RestPose, config.baselineScan, zones())
	local pan, tilt, _, reason = BaselineScan.aim(prepared, config.baselineScan, 1, 0.5, 1)
	eq(pan, nil, "pan")
	eq(tilt, nil, "tilt")
	eq(reason, REASON.Unreachable, "reason")
end)

test("ORBIT circles the pit floor at its phase, and reduce motion shrinks the circle", function()
	local config = Rig.config({ ShowNames.SceneId.Orbit })
	local z = zones()
	local f = config.manifest.fixtures[2]
	local prepared = Orbit.prepare(f, f.rest :: ShowTypes.RestPose, config.orbit, z[Rig.PIT], 60 / Rig.BPM)
	local pit = z[Rig.PIT]
	for _, beat in { 32, 40, 47.5 } do
		local pan, tilt, speed = Orbit.aim(prepared, config.orbit, 32, 1, beat, 1)
		local f0 = Orbit.radiusFactor(prepared, 1)
		local target = Patterns.orbit(
			Vec.new(pit.center.x, pit.center.y - pit.halfExtents.y, pit.center.z),
			pit.halfExtents.x * config.orbit.radiusShare * f0,
			pit.halfExtents.z * config.orbit.radiusShare * f0,
			(beat - 32) / config.orbit.periodBeats + f.phase,
			0
		)
		assert(pan ~= nil and tilt ~= nil, "reachable")
		aimsAt(f, pan, tilt, target, "beat " .. beat)
		eq(speed, 1, "speed")
	end
	local _, calmTilt, calmSpeed = Orbit.aim(prepared, config.orbit, 32, 1, 40, Rig.CALM)
	eq(calmSpeed, Rig.CALM, "calm speed")
	assert(calmTilt ~= nil, "calm reachable")
	near(Orbit.light(config.orbit, 32, 32), config.orbit.floor, "breath floor")
	near(Orbit.light(config.orbit, 32, 32 + config.orbit.breathBeats / 2), config.orbit.peak, "breath peak")
	local d = Orbit.direction("abc")
	assert(d == 1 or d == -1, "direction")
	eq(Orbit.direction("abc"), d, "keyed direction")
end)

-- a copy of f with its rate caps times share
local function slowedBy(f: ShowTypes.Fixture, share: number): ShowTypes.Fixture
	local copy = table.clone(f)
	local limits = table.clone(f.limits :: ShowTypes.Limits)
	limits.panVelocity *= share
	limits.tiltVelocity *= share
	copy.limits = limits
	return copy
end

-- ORBIT's emitted path over one circle at the shortest beat, sampled at the renderer's frame: the worst wrapped rate
-- ratio against the caps times the speed outside PathRate's singular cone, and how many frames were flagged
local function orbitRates(f: ShowTypes.Fixture, motionScale: number): (number, number)
	local config = Rig.config({ ShowNames.SceneId.Orbit })
	local beatSeconds = 60 / Rig.BPM
	local prepared = Orbit.prepare(f, f.rest :: ShowTypes.RestPose, config.orbit, zones()[Rig.PIT], beatSeconds)
	local limits = f.limits :: ShowTypes.Limits
	local frame = 1 / 60
	local worst, flagged = 0, 0
	local previousPan: number?, previousTilt: number? = nil, nil
	for i = 0, math.ceil(config.orbit.periodBeats * beatSeconds / frame) do
		local beat = i * frame / beatSeconds
		local pan, tilt, speed, reason = Orbit.aim(prepared, config.orbit, 0, 1, beat, motionScale)
		local factor, lowered = Orbit.radiusFactor(prepared, motionScale)
		eq(lowered, reason == REASON.Downgraded, f.id .. " flagged exactly when shrunk")
		assert(factor <= motionScale, f.id .. " factor within the comfort scale")
		flagged += if lowered then 1 else 0
		if pan ~= nil and tilt ~= nil and previousPan ~= nil and previousTilt ~= nil then
			local cone = PathRate.SINGULAR_COSINE
			if math.abs(math.cos(tilt)) >= cone and math.abs(math.cos(previousTilt)) >= cone then
				local panRate = math.abs(Aim.wrapAngle(pan - previousPan)) / frame
				local tiltRate = math.abs(tilt - previousTilt) / frame
				worst =
					math.max(worst, panRate / (limits.panVelocity * speed), tiltRate / (limits.tiltVelocity * speed))
			end
		end
		previousPan, previousTilt = pan, tilt
	end
	return worst, flagged
end

test(
	"ORBIT's measured rate check shrinks a slow head's circle, flagged, within the caps; a fast head keeps it",
	function()
		local config = Rig.config({ ShowNames.SceneId.Orbit })
		local shrunk = 0
		for _, f in config.manifest.fixtures do
			for _, motionScale in { 1, Rig.CALM } do
				local worst, flagged = orbitRates(slowedBy(f, ORBIT_SLOW_SHARE), motionScale)
				print(
					string.format(
						"      %s motion %.2f: worst %.3f x cap, %d frames shrunk",
						f.id,
						motionScale,
						worst,
						flagged
					)
				)
				assert(worst <= 1 + ORBIT_RATE_SLACK, string.format("%s over the caps: %.3f", f.id, worst))
				shrunk += flagged
				local _, fastFlagged = orbitRates(slowedBy(f, ORBIT_FAST_SHARE), motionScale)
				eq(fastFlagged, 0, f.id .. " flagged with caps to spare")
			end
		end
		assert(shrunk > 0, "some circle shrunk")
	end
)

-- heads mounted over the pit whose foot point lies on a smaller circle than the full one: there the shrunk circle can
-- pass close to the foot point, so its rate doesn't drop with the radius (the linear headroom model's flaw), and only
-- the measured levels keep the shrunk path within the caps
test("ORBIT's shrunk circle stays within the caps when it passes near a head's foot point", function()
	local shrunk = 0
	for _, share in ORBIT_FOOT_SHARES do
		for _, radius in ORBIT_FOOT_RADII do
			local f = Rig.fixture("foot", Rig.PIT, radius, ORBIT_FOOT_DEGREES, 0)
			f.rest = { pan = 0, tilt = ORBIT_FOOT_TILT }
			local worst, flagged = orbitRates(slowedBy(f, share), 1)
			print(string.format("      caps x %.2f, mount radius %.1f: worst %.3f x cap", share, radius, worst))
			assert(
				worst <= 1 + ORBIT_RATE_SLACK,
				string.format("radius %g share %g over the caps: %.3f", radius, share, worst)
			)
			shrunk += flagged
		end
	end
	assert(shrunk > 0, "some circle shrunk")
end)

test("HAMMER pairs mirror images, solos join A, an odd count included (A02)", function()
	local config = Rig.config({ ShowNames.SceneId.Hammer })
	local grouped = Hammer.groups(config.manifest.fixtures, config.hammer)
	assert(grouped.ok, "groups")
	local a, b = 0, 0
	for _, f in config.manifest.fixtures do
		local g = grouped.value.group[f.id]
		if g == Patterns.PairGroup.A then
			a += 1
		elseif g == Patterns.PairGroup.B then
			b += 1
			assert(grouped.value.partner[f.id] ~= nil, "a B fixture has a partner")
		end
	end
	eq(a + b, #config.manifest.fixtures, "every head grouped")
	eq(a - b, 2, "the two heads on the plane are solo in A")
	local odd = table.clone(config.manifest.fixtures)
	table.remove(odd, 1)
	local oddGrouped = Hammer.groups(odd, config.hammer)
	assert(oddGrouped.ok, "odd groups")
	local count = 0
	for _ in oddGrouped.value.group do
		count += 1
	end
	eq(count, #odd, "every head of an odd rig grouped")
	local none = Hammer.groups({}, config.hammer)
	assert(none.ok, "zero fixtures (A01)")
end)

test("HAMMER's flashes stay at or under the cap at 150 and 200 BPM and hold at floor under reduce motion", function()
	local params = Rig.config({}).hammer
	for _, bpm in { 150, 200 } do
		local beatSeconds = 60 / bpm
		local every = Hammer.every(params, beatSeconds, { flashMaxRate = 3, reduceMotion = false })
		assert(every ~= nil, "every")
		assert(1 / (every * beatSeconds) <= 3, "rate at " .. bpm)
		eq(every, if bpm == 200 then 2 * params.every else params.every, "subdivision at " .. bpm)
	end
	local calm = Hammer.every(params, 0.4, { flashMaxRate = 3, reduceMotion = true })
	eq(calm, nil, "no pulses under reduce motion")
	for beat = 0, 8, 0.125 do
		eq(Hammer.light(params, Patterns.PairGroup.A, 0, beat, calm), params.floor, "floor at " .. beat)
	end
	eq(Hammer.every(params, 0.4, { flashMaxRate = 0 / 0, reduceMotion = false }), nil, "bad cap holds floor")
end)

local function hammerCue(): ScoreCue
	return {
		id = "1",
		sceneId = ShowNames.SceneId.Hammer,
		startBeat = 96,
		endBeat = 128,
		variation = 0,
		variationKey = "0000abcd",
	}
end

test("HAMMER holds fans and moves inside each hold, aimed at the mirrored fan", function()
	local config = Rig.config({ ShowNames.SceneId.Hammer })
	local fixtures = config.manifest.fixtures
	local grouped = Hammer.groups(fixtures, config.hammer)
	assert(grouped.ok, "groups")
	local rests = {}
	for i, f in fixtures do
		rests[i] = f.rest :: ShowTypes.RestPose
	end
	local map = beatMap(Rig.BPM)
	local plan = Hammer.compile(fixtures, rests, grouped.value, config.hammer, zones()[Rig.PIT], map, hammerCue(), 1)
	eq(#plan.holdStarts, 4, "four holds of eight beats")
	for i, holds in plan.fixtures do
		for k, hold in holds do
			if k > 1 and hold.moveDuration > 0 then
				local holdStart = BeatMap.timeAt(map, plan.holdStarts[k]) :: number
				local previousStart = BeatMap.timeAt(map, plan.holdStarts[k - 1]) :: number
				near(hold.moveStart + hold.moveDuration, holdStart, "arrives on the hold " .. i)
				assert(hold.moveStart >= previousStart - 1e-9, "starts inside the previous hold " .. i)
			end
		end
		-- mid-hold the pose is the hold's own
		local beat = plan.holdStarts[2] + 1
		local pan, tilt = Hammer.aim(plan, i, BeatMap.timeAt(map, beat) :: number, beat, 1)
		eq(pan, holds[2].pan, "held pan " .. i)
		eq(tilt, holds[2].tilt, "held tilt " .. i)
	end
	-- a B fixture's floor spot is its partner's reflected across the plane
	local floorY = zones()[Rig.PIT].center.y - zones()[Rig.PIT].halfExtents.y
	local index: { [string]: number } = {}
	for i, f in fixtures do
		index[f.id] = i
	end
	local function spot(i: number, k: number): Vec3
		local f, hold = fixtures[i], plan.fixtures[i][k]
		local beam = Aim.toWorld(f.rotation, Aim.direction(hold.pan :: number, hold.tilt :: number))
		return Vec.add(f.position, Vec.scale(beam, (floorY - f.position.y) / beam.y))
	end
	local checked = 0
	for right, left in grouped.value.partner do
		for k = 1, #plan.holdStarts do
			local l, r = index[left], index[right]
			if plan.fixtures[l][k].reason == nil and plan.fixtures[r][k].reason == nil then
				local a, b = spot(l, k), spot(r, k)
				near(b.x, -a.x, "mirrored x " .. right, 1e-6)
				near(b.z, a.z, "mirrored z " .. right, 1e-6)
				checked += 1
			end
		end
	end
	assert(checked > 0, "some pairs checked")
	-- an A fixture's beam points at its fan slot within 1e-6
	local pit = zones()[Rig.PIT]
	local cue = hammerCue()
	local aimedA = 0
	for id, slot in grouped.value.slot do
		local i = index[id]
		for k, hold in plan.fixtures[i] do
			if hold.reason == nil then
				local a = 2 * math.pi * KeyedRandom.unit({ cue.variationKey, KeyedRandom.fromInt(k - 1) })
				local s = config.hammer.spreadShare
				local point = Vec.new(
					pit.center.x + s * pit.halfExtents.x * slot * math.cos(a),
					pit.center.y - pit.halfExtents.y,
					pit.center.z + s * pit.halfExtents.z * slot * math.sin(a)
				)
				aimsAt(fixtures[i], hold.pan :: number, hold.tilt :: number, point, id .. " hold " .. k)
				aimedA += 1
			end
		end
	end
	assert(aimedA > 0, "some A fixtures checked")
end)

test("HAMMER downgrades a move that can't fit instead of squeezing it (I12)", function()
	local config = Rig.config({ ShowNames.SceneId.Hammer })
	local fixtures = table.clone(config.manifest.fixtures)
	for i, f in fixtures do
		local slow = table.clone(f)
		local limits = table.clone(f.limits :: ShowTypes.Limits)
		limits.panVelocity, limits.tiltVelocity = 0.01, 0.01
		slow.limits = limits
		fixtures[i] = slow
	end
	local grouped = Hammer.groups(fixtures, config.hammer)
	assert(grouped.ok, "groups")
	local rests = {}
	for i, f in fixtures do
		rests[i] = f.rest :: ShowTypes.RestPose
	end
	local map = beatMap(Rig.BPM)
	local plan = Hammer.compile(fixtures, rests, grouped.value, config.hammer, zones()[Rig.PIT], map, hammerCue(), 1)
	local downgraded = 0
	for _, holds in plan.fixtures do
		for k, hold in holds do
			if hold.reason == REASON.Downgraded then
				downgraded += 1
				eq(hold.pan, holds[k - 1].pan, "held the previous pose")
				eq(hold.moveDuration, 0, "no squeezed move")
			end
		end
	end
	assert(downgraded > 0, "some moves downgraded")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("scenes tests failed: " .. table.concat(failed, ", "))
end
