--!strict
-- Offline tests for the show core's crown families (studio/club/client/Show/BreathingCrownFamily.luau and
-- RadialCrownFamily.luau): BLOOM's and FINALE's breathing_crown and SUPERNOVA's radial_crown from their catalogue
-- rows (fixtures/ringscenes.luau) on the tests' synthetic rig (rig.luau, 1, 2, 5 and 12 heads) and on ECLIPSE's
-- heads: deterministic in any evaluation order; every frame within the caps times the speed share, full and calm; a
-- slow rig downgraded and still within its caps (for the breathing crown, whose angle holds, that is the radius
-- derivative's demand alone); the breathing crown on its sector angle, closed at the cue's start and each period,
-- open to the spread half a period on, its breath motionScale as deep under comfort; the radial crown on the spread's
-- rim at its sector angle, turning slowly and in order, motionScale as fast under comfort; every head aimed
-- whatever their count; and the crowns' extras (the breath's inner share, the radial crown's rotation, 0 holding it)
-- shaping them, out-of-range and foreign ones refused. Run from the repo root:
--     luau studio/club/tests/show/crowns.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local RingPath = require("../../client/Show/RingPath")
local BreathingCrownFamily = require("../../client/Show/BreathingCrownFamily")
local RadialCrownFamily = require("../../client/Show/RadialCrownFamily")
local RingScenes = require("./fixtures/ringscenes")
local SpecExtras = require("./fixtures/specextras")
local Rig = require("./rig")

type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type ScoreCue = ShowTypes.ScoreCue
type CompiledCue = SceneTypes.CompiledCue
type PatternFamily = SceneTypes.PatternFamily
type Venue = RingScenes.Venue

local BLOOM: SceneId = ShowNames.SceneId.Bloom
local FINALE: SceneId = ShowNames.SceneId.Finale
local SUPERNOVA: SceneId = ShowNames.SceneId.Supernova
local REASON = ShowNames.Reason
local TOLERANCE = 1e-6
-- a frame-difference ratio may pass 1 by this much (the check is a bound on sampled rates, the frames differences)
local RATE_SLACK = 0.05
-- the slow rigs: a share of the stock caps each crown can't follow on the synthetic rig and on ECLIPSE
local SLOW_RIG_SHARE = 0.005
local SLOW_ECLIPSE_SHARE = 0.03
-- the beats the property checks sample a cue at
local STEP = 0.25
local CUE_KEYS = { "crown-a", "crown-b", "crown-c" }
local BREATHING: { SceneId } = { BLOOM, FINALE }
local ALL: { SceneId } = { BLOOM, FINALE, SUPERNOVA }
-- non-default crowns: a breath closing to most of the spread, and a radial crown turning a sixteenth a period
local SHAPED_INNER = 0.8
local SHAPED_ROTATION = 1 / 16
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

local function familyOf(scene: SceneId): PatternFamily
	return if scene == SUPERNOVA then RadialCrownFamily else BreathingCrownFamily
end

local function compiled(v: Venue, scene: SceneId, cue: ScoreCue, motionScale: number): CompiledCue
	local spec = RingScenes.spec(scene, v.zoneId)
	local family = familyOf(scene)
	assert(family.valid(spec, v.zones), "spec valid")
	return family.prepare(RingScenes.context(v, scene, spec)).compile(cue, motionScale)
end

local function phraseCue(scene: SceneId, key: string): ScoreCue
	return RingScenes.cue(scene, Rig.PHRASE, 2 * Rig.PHRASE, key)
end

-- a head's floor point's radius share and angle at beat
local function polarAt(v: Venue, c: CompiledCue, index: number, beat: number, motionScale: number): (number, number)
	local ring = RingPath.of(v.zones[v.zoneId])
	local pan, tilt = c.aim(index, 0, beat, motionScale)
	assert(pan ~= nil and tilt ~= nil, "aimed")
	return RingScenes.polar(ring, RingScenes.floorPoint(v.fixtures[index], pan, tilt, ring.center.y))
end

local function turnBetween(a: number, b: number): number
	return (b - a + 0.5) % 1 - 0.5
end

test("each crown is deterministic: two compiles, any evaluation order", function()
	local v = RingScenes.rig()
	for _, scene: SceneId in ALL do
		local cue = phraseCue(scene, CUE_KEYS[1])
		local a, b = compiled(v, scene, cue, 1), compiled(v, scene, cue, 1)
		for beat = cue.startBeat, cue.endBeat, STEP do
			for k = 1, #v.fixtures do
				local i = #v.fixtures + 1 - k
				local p1, t1, s1, r1 = a.aim(k, 0, beat, 1)
				local p2, t2, s2, r2 = b.aim(k, 0, beat, 1)
				assert(p1 == p2 and t1 == t2 and s1 == s2 and r1 == r2, scene .. " same intent at " .. beat)
				local p3, t3 = b.aim(i, 0, beat, 1)
				local p4, t4 = a.aim(i, 0, beat, 1)
				assert(p3 == p4 and t3 == t4, scene .. " reverse order agrees at " .. beat)
			end
		end
	end
end)

test("every frame is within the caps times the speed share, on the rig and on ECLIPSE, full and calm", function()
	for _, v in { RingScenes.rig(), RingScenes.eclipse() } do
		for _, scene: SceneId in ALL do
			for _, key in CUE_KEYS do
				local cue = phraseCue(scene, key)
				for _, m in { 1, Rig.CALM } do
					local sweep = RingScenes.sweep(v, compiled(v, scene, cue, m), cue, m)
					assert(sweep.worst <= 1 + RATE_SLACK, string.format("%s worst share %.3f", scene, sweep.worst))
					assert(sweep.unreachable == 0, scene .. ": every head reaches the crown")
					assert(sweep.downgraded == 0, scene .. ": the stock caps follow the crown")
				end
			end
		end
	end
end)

test("a slow rig's crowns are lowered with Downgraded and still within its caps (the breath's derivative)", function()
	local slow = {
		RingScenes.slowed(RingScenes.rig(), SLOW_RIG_SHARE),
		RingScenes.slowed(RingScenes.eclipse(), SLOW_ECLIPSE_SHARE),
	}
	for _, v in slow do
		for _, scene: SceneId in ALL do
			local cue = phraseCue(scene, CUE_KEYS[2])
			local sweep = RingScenes.sweep(v, compiled(v, scene, cue, 1), cue, 1)
			assert(sweep.downgraded == sweep.frames, scene .. ": every frame Downgraded")
			assert(sweep.worst <= 1 + RATE_SLACK, string.format("%s worst share %.3f", scene, sweep.worst))
		end
	end
end)

test("the breathing crown holds its sector angle, closed at each period, open to the spread between", function()
	for _, scene: SceneId in BREATHING do
		local v = RingScenes.rig()
		local spec: SceneSpec = RingScenes.spec(scene, v.zoneId)
		local slots = RingScenes.context(v, scene, spec).grouped.slots
		local cue = RingScenes.cue(scene, 0, 2 * spec.periodBeats, CUE_KEYS[3])
		local c = compiled(v, scene, cue, 1)
		for i = 1, #v.fixtures do
			local closed = polarAt(v, c, i, 0, 1)
			assert(closed > 0 and closed < spec.spreadShare, "closed inside the spread, never a point")
			near(polarAt(v, c, i, spec.periodBeats, 1), closed, "closed again after a period")
			near(polarAt(v, c, i, spec.periodBeats / 2, 1), spec.spreadShare, "open to the spread half a period on")
			for beat = 0, cue.endBeat, STEP do
				local rho, angle = polarAt(v, c, i, beat, 1)
				assert(rho >= closed - TOLERANCE and rho <= spec.spreadShare + TOLERANCE, "between closed and open")
				near(math.abs(turnBetween(slots[i].u, angle)), 0, "on its sector angle")
			end
		end
	end
end)

test("comfort makes the breath motionScale as deep, never deeper", function()
	for _, scene: SceneId in BREATHING do
		local v = RingScenes.rig()
		local spec = RingScenes.spec(scene, v.zoneId)
		local cue = phraseCue(scene, CUE_KEYS[1])
		local full, calm = compiled(v, scene, cue, 1), compiled(v, scene, cue, Rig.CALM)
		local open = cue.startBeat + spec.periodBeats / 2
		local closed = polarAt(v, full, 1, cue.startBeat, 1)
		near(polarAt(v, calm, 1, cue.startBeat, Rig.CALM), closed, "the same closed crown")
		local fullDepth = polarAt(v, full, 1, open, 1) - closed
		local calmDepth = polarAt(v, calm, 1, open, Rig.CALM) - closed
		near(calmDepth, fullDepth * Rig.CALM, "calm breath depth")
		local _, _, speed = calm.aim(1, 0, open, Rig.CALM)
		near(speed, Rig.CALM, "speed share is the motion scale")
	end
end)

test("the radial crown sits on the spread's rim by sector and turns slowly, in order", function()
	local v = RingScenes.rig()
	local spec = RingScenes.spec(SUPERNOVA, v.zoneId)
	local slots = RingScenes.context(v, SUPERNOVA, spec).grouped.slots
	local cue = RingScenes.cue(SUPERNOVA, 0, 8 * spec.periodBeats, CUE_KEYS[1])
	local c = compiled(v, SUPERNOVA, cue, 1)
	local turn = nil :: number?
	for i = 1, #v.fixtures do
		local rho0, angle0 = polarAt(v, c, i, 0, 1)
		near(rho0, spec.spreadShare, "on the rim")
		near(math.abs(turnBetween(slots[i].u, angle0)), 0, "starts on its sector angle")
		local _, angle1 = polarAt(v, c, i, spec.periodBeats, 1)
		local step = turnBetween(angle0, angle1)
		assert(step ~= 0 and math.abs(step) < 1 / (2 * spec.groups), "turns slowly: under half a sector a period")
		if turn ~= nil then
			near(step, turn, "the crown turns as one")
		end
		turn = step
		for beat = 0, cue.endBeat, STEP do
			near(polarAt(v, c, i, beat, 1), spec.spreadShare, "holds the rim at " .. beat)
		end
	end
	local calm = compiled(v, SUPERNOVA, cue, Rig.CALM)
	local _, a0 = polarAt(v, calm, 1, 0, Rig.CALM)
	local _, a1 = polarAt(v, calm, 1, spec.periodBeats, Rig.CALM)
	near(turnBetween(a0, a1), (turn :: number) * Rig.CALM, "comfort turns it motionScale as fast")
end)

test("every head is aimed for one head, two, five and twelve", function()
	for _, count in { 1, 2, 5, 12 } do
		local v = RingScenes.rig(count)
		for _, scene: SceneId in ALL do
			local cue = phraseCue(scene, CUE_KEYS[1])
			local c = compiled(v, scene, cue, 1)
			for i = 1, count do
				for beat = cue.startBeat, cue.endBeat, 1 do
					local pan, tilt, speed, reason = c.aim(i, 0, beat, 1)
					assert(pan ~= nil and tilt ~= nil, string.format("%s %d heads: head %d aimed", scene, count, i))
					near(speed, 1, "speed share")
					assert(reason == nil, "no reason on the stock rig")
				end
			end
		end
	end
end)

test("a fixture without Aim gets nil and MissingCapability", function()
	local v = RingScenes.rig(2)
	local f = table.clone(v.fixtures[2])
	f.capabilities = { ShowNames.Capability.Intensity }
	v.fixtures[2] = f
	for _, scene: SceneId in ALL do
		local cue = phraseCue(scene, CUE_KEYS[1])
		local pan, tilt, _, reason = compiled(v, scene, cue, 1).aim(2, 0, cue.startBeat, 1)
		assert(pan == nil and tilt == nil and reason == REASON.MissingCapability, scene .. ": MissingCapability")
	end
end)

local function compiledWith(v: Venue, scene: SceneId, spec: SceneSpec, cue: ScoreCue): CompiledCue
	local family = familyOf(scene)
	assert(family.valid(spec, v.zones), "the shaped spec is valid")
	return family.prepare(RingScenes.context(v, scene, spec)).compile(cue, 1)
end

test("the breathing crown's inner share sets its closed radius; out-of-range ones are refused", function()
	local v = RingScenes.rig()
	local base = RingScenes.spec(BLOOM, v.zoneId)
	local shaped = SpecExtras.with(base, { [EXTRA.BreathingInnerShare] = SHAPED_INNER })
	local cue = RingScenes.cue(BLOOM, 0, 2 * base.periodBeats, CUE_KEYS[2])
	local c = compiledWith(v, BLOOM, shaped, cue)
	for i = 1, #v.fixtures do
		near(polarAt(v, c, i, 0, 1), base.spreadShare * SHAPED_INNER, "closed at the shaped inner radius")
		near(polarAt(v, c, i, base.periodBeats / 2, 1), base.spreadShare, "open to the spread half a period on")
	end
	local refused: { { [string]: number } } = {
		{ [EXTRA.BreathingInnerShare] = 0 },
		{ [EXTRA.BreathingInnerShare] = 1 },
		{ [EXTRA.RadialRotation] = SHAPED_ROTATION },
	}
	for k, extras in refused do
		assert(not BreathingCrownFamily.valid(SpecExtras.with(base, extras), v.zones), "refused case " .. k)
	end
end)

test("the radial crown's rotation sets its turn, 0 holding it; out-of-range ones are refused", function()
	local v = RingScenes.rig()
	local base = RingScenes.spec(SUPERNOVA, v.zoneId)
	local cue = RingScenes.cue(SUPERNOVA, 0, 4 * base.periodBeats, CUE_KEYS[3])
	for _, rotation in { 0, SHAPED_ROTATION } do
		local c = compiledWith(v, SUPERNOVA, SpecExtras.with(base, { [EXTRA.RadialRotation] = rotation }), cue)
		for i = 1, #v.fixtures do
			local _, a0 = polarAt(v, c, i, 0, 1)
			local _, a1 = polarAt(v, c, i, base.periodBeats, 1)
			near(math.abs(turnBetween(a0, a1)), rotation, "turns the shaped rotation a period")
			local _, _, _, reason = c.aim(i, 0, base.periodBeats, 1)
			assert(reason == nil, "the shaped crown fits the stock rig")
		end
	end
	local refused: { { [string]: number } } = {
		{ [EXTRA.RadialRotation] = -SHAPED_ROTATION },
		{ [EXTRA.RadialRotation] = math.huge },
		{ [EXTRA.BreathingInnerShare] = SHAPED_INNER },
	}
	for k, extras in refused do
		assert(not RadialCrownFamily.valid(SpecExtras.with(base, extras), v.zones), "refused case " .. k)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("crowns: " .. #failed .. " failed")
end
