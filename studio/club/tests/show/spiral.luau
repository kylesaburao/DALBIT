--!strict
-- Offline tests for the show core's ring paths (studio/club/client/Show/RingPath.luau) and the converging_spiral
-- family (studio/club/client/Show/ConvergingSpiralFamily.luau), CONVERGENCE's catalogue row on the tests' synthetic
-- rig (rig.luau, 1, 2, 5 and 12 heads) and on ECLIPSE's heads (fixtures/ringscenes.luau): RingPath's worst share
-- against the reference (rate_reference.luau) and that against a finite difference, its rate scale; the spiral
-- deterministic in any evaluation order, every frame within the caps times the speed share (or Downgraded), a slow rig
-- downgraded and still within them, comfort only lowering, the radius falling monotonically from the spread to a floor
-- above zero and holding it after the scene's duration, the heads spaced round the circle by their slot, every head
-- aimed whatever their count, and the spiral's extras (a wider floor, a still ring, a tiny shrink budget downgraded)
-- shaping it, out-of-range and foreign ones refused. Run
-- from the repo root:
--     luau studio/club/tests/show/spiral.luau
-- It prints one line per test, each venue's sweep (its worst share and Downgraded frames: ECLIPSE's four inner heads
-- sit near the floor ring, so its spiral turns slower, explicitly), and ends with the totals; it exits with an error
-- when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local PathRate = require("../../client/Show/PathRate")
local RingPath = require("../../client/Show/RingPath")
local Family = require("../../client/Show/ConvergingSpiralFamily")
local RingScenes = require("./fixtures/ringscenes")
local SpecExtras = require("./fixtures/specextras")
local RateReference = require("./rate_reference")
local Rig = require("./rig")

type Fixture = ShowTypes.Fixture
type SceneSpec = ShowTypes.SceneSpec
type ScoreCue = ShowTypes.ScoreCue
type CompiledCue = SceneTypes.CompiledCue
type Venue = RingScenes.Venue

local SCENE: ShowTypes.SceneId = ShowNames.SceneId.Convergence
local REASON = ShowNames.Reason
local TOLERANCE = 1e-6
-- the finite difference's step (seconds) and its agreement with the analytic share
local DIFF_STEP = 1e-6
local DIFF_TOLERANCE = 1e-4
-- a frame-difference ratio may pass 1 by this much (the check is a bound on sampled rates, the frames differences)
local RATE_SLACK = 0.05
-- the slow rig: a share of the stock caps its spiral can't follow
local SLOW_SHARE = 0.03
-- the beats the property checks sample a cue at
local STEP = 0.25
local CUE_KEYS = { "spiral-a", "spiral-b", "spiral-c" }
-- a non-default spiral: a wider floor, a still ring, and a shrink budget too small for the stock rig's shrink
local SHAPED_FLOOR = 0.6
local TINY_BUDGET = 1e-3
local EXTRA = ShowNames.Extra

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

local function specOf(v: Venue): SceneSpec
	return RingScenes.spec(SCENE, v.zoneId)
end

local function compiled(v: Venue, cue: ScoreCue, motionScale: number): CompiledCue
	local spec = specOf(v)
	assert(Family.valid(spec, v.zones), "spec valid")
	return Family.prepare(RingScenes.context(v, SCENE, spec)).compile(cue, motionScale)
end

local function phraseCue(key: string): ScoreCue
	return RingScenes.cue(SCENE, Rig.PHRASE, 2 * Rig.PHRASE, key)
end

test("the reference ring share matches a finite difference along the moving ring", function()
	local v = RingScenes.rig()
	local ring = RingPath.of(v.zones[v.zoneId])
	local f = v.fixtures[1]
	for _, case in { { 0.1, 0.2, 0.5, 0 }, { 0.6, -0.15, 0.3, 0.4 }, { 0.35, 0, 0.8, -0.9 } } do
		local turns, turnRate, rho, rhoRate = case[1], case[2], case[3], case[4]
		local a = RingPath.point(ring, turns, rho)
		local b = RingPath.point(ring, turns + turnRate * DIFF_STEP, rho + rhoRate * DIFF_STEP)
		local velocity = { x = (b.x - a.x) / DIFF_STEP, y = (b.y - a.y) / DIFF_STEP, z = (b.z - a.z) / DIFF_STEP }
		local pan, tilt = RateReference.instantRates(f, a, velocity)
		assert(pan ~= nil and tilt ~= nil, "reachable")
		local want = PathRate.ratio(f.limits :: ShowTypes.Limits, pan, tilt)
		near(RateReference.ringShare(f, ring, turns, turnRate, rho, rhoRate), want, "share", DIFF_TOLERANCE)
		-- worstShare writes the point out without RingPath.point's records, so any change in rounding fails this
		assert(
			RingPath.worstShare(f, ring, turns, turnRate, rho, rhoRate, 0)
				== RateReference.ringShare(f, ring, turns, turnRate, rho, rhoRate),
			"worstShare from 0 is exactly the reference share"
		)
		near(
			RateReference.ringShare(f, ring, turns, 2 * turnRate, rho, 2 * rhoRate),
			2 * want,
			"linear",
			DIFF_TOLERANCE
		)
	end
end)

test("RingPath's rate scale keeps a path within budget and flags exactly a lowered one", function()
	local s, lowered = RingPath.rateScale(0.5, 1, 1)
	near(s, 1, "fits")
	assert(not lowered, "not lowered")
	s, lowered = RingPath.rateScale(4, 1, 1)
	near(s, 0.25, "slowed to fit")
	assert(lowered, "lowered")
	s, lowered = RingPath.rateScale(0, 1, Rig.CALM)
	near(s, Rig.CALM, "a still path takes the motion scale")
	assert(not lowered, "still not lowered")
	s, lowered = RingPath.rateScale(1, -1, 1)
	near(s, 0, "no budget holds")
	assert(lowered, "held is lowered")
end)

test("the spiral is deterministic: two compiles, any evaluation order", function()
	local v = RingScenes.rig()
	local cue = phraseCue(CUE_KEYS[1])
	local a, b = compiled(v, cue, 1), compiled(v, cue, 1)
	for beat = cue.startBeat, cue.endBeat, STEP do
		for k = 1, #v.fixtures do
			local i = #v.fixtures + 1 - k
			local p1, t1, s1, r1 = a.aim(k, 0, beat, 1)
			local p2, t2, s2, r2 = b.aim(k, 0, beat, 1)
			assert(p1 == p2 and t1 == t2 and s1 == s2 and r1 == r2, "same intent at " .. beat)
			local p3, t3 = b.aim(i, 0, beat, 1)
			local p4, t4 = a.aim(i, 0, beat, 1)
			assert(p3 == p4 and t3 == t4, "reverse order agrees at " .. beat)
		end
	end
end)

test("every frame is within the caps times the speed share, on the rig and on ECLIPSE, full and calm", function()
	local venues: { { name: string, venue: Venue } } = {
		{ name = "rig", venue = RingScenes.rig() },
		{ name = "eclipse", venue = RingScenes.eclipse() },
	}
	for _, named in venues do
		local name, v = named.name, named.venue
		for _, key in CUE_KEYS do
			local cue = phraseCue(key)
			for _, m in { 1, Rig.CALM } do
				local sweep = RingScenes.sweep(v, compiled(v, cue, m), cue, m)
				assert(sweep.worst <= 1 + RATE_SLACK, string.format("worst share %.3f at %s", sweep.worst, key))
				assert(sweep.unreachable == 0, "every head reaches the spiral")
				if key == CUE_KEYS[1] then
					print(
						string.format(
							"      %s at motion %.2f: worst share %.3f, Downgraded %d of %d frames, %d near the nadir",
							name,
							m,
							sweep.worst,
							sweep.downgraded,
							sweep.frames,
							sweep.nadir
						)
					)
				end
			end
		end
	end
end)

test("a slow rig's spiral is lowered with Downgraded and still within its caps", function()
	local v = RingScenes.slowed(RingScenes.rig(), SLOW_SHARE)
	local cue = phraseCue(CUE_KEYS[2])
	local sweep = RingScenes.sweep(v, compiled(v, cue, 1), cue, 1)
	assert(sweep.downgraded == sweep.frames, "every frame Downgraded")
	assert(sweep.worst <= 1 + RATE_SLACK, string.format("worst share %.3f", sweep.worst))
	local fast = RingScenes.rig()
	local free = RingScenes.sweep(fast, compiled(fast, cue, 1), cue, 1)
	assert(free.downgraded == 0, "the stock rig is never Downgraded")
end)

-- each Aim head's floor point's radius share and angle at beat
local function polarAt(v: Venue, c: CompiledCue, index: number, beat: number): (number, number)
	local zone = v.zones[v.zoneId]
	local ring = RingPath.of(zone)
	local f: Fixture = v.fixtures[index]
	local pan, tilt = c.aim(index, 0, beat, 1)
	assert(pan ~= nil and tilt ~= nil, "aimed")
	return RingScenes.polar(ring, RingScenes.floorPoint(f, pan, tilt, ring.center.y))
end

test("the radius falls monotonically from the spread to a floor above zero, then holds; the angle runs on", function()
	local v = RingScenes.rig()
	local spec = specOf(v)
	local cue = RingScenes.cue(SCENE, 0, 3 * spec.durationBeats, CUE_KEYS[3])
	local c = compiled(v, cue, 1)
	for i = 1, #v.fixtures do
		local first, firstAngle = polarAt(v, c, i, 0)
		near(first, spec.spreadShare, "starts at the spread")
		local previous, previousAngle = first, firstAngle
		local floor = 0
		for beat = STEP, cue.endBeat, STEP do
			local rho, angle = polarAt(v, c, i, beat)
			assert(rho <= previous + TOLERANCE, "never grows at " .. beat)
			local turned = math.abs((angle - previousAngle + 0.5) % 1 - 0.5)
			assert(turned > 0 and turned < STEP / spec.periodBeats + TOLERANCE, "turns steadily at " .. beat)
			if beat == spec.durationBeats then
				floor = rho
			elseif beat > spec.durationBeats then
				near(rho, floor, "holds the floor after the duration")
			end
			previous, previousAngle = rho, angle
		end
		assert(floor > 0 and floor < spec.spreadShare, "the floor is a ring inside the spread, never a point")
	end
end)

test("the heads share the circle by slot: one head, two, five and twelve, none unaimed", function()
	for _, count in { 1, 2, 5, 12 } do
		local v = RingScenes.rig(count)
		local cue = phraseCue(CUE_KEYS[1])
		local c = compiled(v, cue, 1)
		local angles: { number } = {}
		for i = 1, count do
			local _, angle = polarAt(v, c, i, cue.startBeat)
			table.insert(angles, angle)
			local _, _, speed, reason = c.aim(i, 0, cue.startBeat, 1)
			near(speed, 1, "speed share")
			assert(reason == nil, "no reason on the stock rig")
		end
		table.sort(angles)
		for k = 2, count do
			near(angles[k] - angles[k - 1], 1 / count, count .. " heads evenly spaced", 1e-3)
		end
	end
end)

test("comfort lowers the spiral's turn, never raises it, and keeps the convergence", function()
	local v = RingScenes.rig()
	local cue = phraseCue(CUE_KEYS[1])
	local full, calm = compiled(v, cue, 1), compiled(v, cue, Rig.CALM)
	local beat = cue.startBeat + 1
	local _, a0 = polarAt(v, full, 1, cue.startBeat)
	local _, a1 = polarAt(v, full, 1, beat)
	local _, c0 = polarAt(v, calm, 1, cue.startBeat)
	local _, c1 = polarAt(v, calm, 1, beat)
	local fullTurn = math.abs((a1 - a0 + 0.5) % 1 - 0.5)
	local calmTurn = math.abs((c1 - c0 + 0.5) % 1 - 0.5)
	near(calmTurn, fullTurn * Rig.CALM, "calm turns at the calm share", 1e-4)
	local rFull = polarAt(v, full, 1, cue.endBeat)
	local rCalm = polarAt(v, calm, 1, cue.endBeat)
	near(rCalm, rFull, "the same floor at the cue's end")
	local _, _, speed = calm.aim(1, 0, beat, Rig.CALM)
	near(speed, Rig.CALM, "speed share is the motion scale")
end)

test("a fixture without Aim gets nil and MissingCapability", function()
	local v = RingScenes.rig(2)
	local f = table.clone(v.fixtures[2])
	f.capabilities = { ShowNames.Capability.Intensity }
	v.fixtures[2] = f
	local cue = phraseCue(CUE_KEYS[1])
	local pan, tilt, _, reason = compiled(v, cue, 1).aim(2, 0, cue.startBeat, 1)
	assert(pan == nil and tilt == nil and reason == REASON.MissingCapability, "MissingCapability")
end)

test("the spiral's extras set its floor, its turn and its shrink budget; out-of-range ones are refused", function()
	local v = RingScenes.rig()
	local base = specOf(v)
	local shaped = SpecExtras.with(base, { [EXTRA.SpiralFloorShare] = SHAPED_FLOOR, [EXTRA.SpiralRotation] = 0 })
	assert(Family.valid(shaped, v.zones), "the shaped spec is valid")
	local cue = RingScenes.cue(SCENE, 0, 2 * base.durationBeats, CUE_KEYS[1])
	local c = Family.prepare(RingScenes.context(v, SCENE, shaped)).compile(cue, 1)
	for i = 1, #v.fixtures do
		local first, angle = polarAt(v, c, i, 0)
		near(first, base.spreadShare, "starts at the spread")
		local last, lastAngle = polarAt(v, c, i, cue.endBeat)
		near(last, base.spreadShare * SHAPED_FLOOR, "lands on the shaped floor")
		near(math.abs((lastAngle - angle + 0.5) % 1 - 0.5), 0, "a still ring holds its angle")
		local _, _, _, reason = c.aim(i, 0, cue.endBeat, 1)
		assert(reason == nil, "the shaped spiral fits the stock rig")
	end
	local tight = SpecExtras.with(base, { [EXTRA.SpiralRadialBudget] = TINY_BUDGET })
	local t = Family.prepare(RingScenes.context(v, SCENE, tight)).compile(cue, 1)
	local start = polarAt(v, t, 1, 0)
	assert(start < base.spreadShare - TOLERANCE, "a tiny budget shrinks the span")
	local _, _, _, reason = t.aim(1, 0, 0, 1)
	assert(reason == REASON.Downgraded, "and flags it Downgraded")
	local refused: { { [string]: number } } = {
		{ [EXTRA.SpiralFloorShare] = 0 },
		{ [EXTRA.SpiralFloorShare] = 1 },
		{ [EXTRA.SpiralRadialBudget] = 0 },
		{ [EXTRA.SpiralRadialBudget] = 1 + SHAPED_FLOOR },
		{ [EXTRA.SpiralRotation] = -1 },
		{ [EXTRA.RadialRotation] = 1 },
	}
	for k, extras in refused do
		assert(not Family.valid(SpecExtras.with(base, extras), v.zones), "refused case " .. k)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("spiral: " .. #failed .. " failed")
end
