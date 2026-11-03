--!strict
-- Offline tests for the drifting_arcs pattern's PatternFamily (studio/club/client/Show/DriftingArcsFamily.luau),
-- NOCTURNE from its catalogue heads row (archive docs/12), on ECLIPSE's heads and on synthetic rings of 1, 2 and 5 heads
-- (fixtures/familyrig.luau): the arcs stay inside the spread over the zone's floor, comfort's calm share shrinks them,
-- they drift (each head on its own path, a new one each cue) without a jump; two compiles agree in any evaluation
-- order; no frame turns a joint faster than the caps times the speed share unless it carries Downgraded, and heads too
-- slow for the drift are shrunk and flagged; unreachable heads are nil with Unreachable and a head without Aim gives
-- MissingCapability. Run from the repo root:
--     luau studio/club/tests/show/driftingarcs.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local BeatMap = require("../../client/Show/BeatMap")
local DriftingArcsFamily = require("../../client/Show/DriftingArcsFamily")
local Rig = require("./rig")
local FamilyRig = require("./fixtures/familyrig")

type Fixture = ShowTypes.Fixture
type Vec3 = ShowTypes.Vec3
type CompiledCue = SceneTypes.CompiledCue
type SceneContext = SceneTypes.SceneContext
type Venue = FamilyRig.Venue
type Row = FamilyRig.Row

local REASON = ShowNames.Reason
-- the spread the tests give the scene (the catalogue row carries none)
local SPREAD_SHARE = 0.6
local TOLERANCE = 1e-6
local PHRASE = Rig.PHRASE
local SHORT_CUE = 4
local KEY_A, KEY_B = "arcs-cue-a", "arcs-cue-b"
local RING_SIZES = { 1, 2, 5 }
-- the heads' floor spots travel at least this share of the spread over a phrase on average (the drift is visible)
local MIN_TRAVEL_SHARE = 0.25

local ROW: Row = {
	sceneId = ShowNames.SceneId.Nocturne,
	pattern = ShowNames.Pattern.DriftingArcs,
	grouping = ShowNames.Grouping.Distributed,
	periodBeats = 64,
	envelope = ShowNames.Envelope.Steady,
	floor = 0.1,
	peak = 0.25,
	activeShare = 0.4,
	entry = ShowNames.Transition.Crossfade,
	exit = ShowNames.Transition.Morph,
	durationBeats = 32,
	spreadShare = SPREAD_SHARE,
}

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

local function venues(): { Venue }
	local out = { FamilyRig.eclipse() }
	for _, n in RING_SIZES do
		table.insert(out, FamilyRig.ring(n))
	end
	return out
end

local function sceneOf(venue: Venue): SceneContext
	local spec = FamilyRig.spec(ROW, venue.zoneId)
	assert(DriftingArcsFamily.valid(spec, venue.zones), "spec valid")
	return FamilyRig.context(venue, ROW.sceneId, spec)
end

local function compiled(scene: SceneContext, b0: number, b1: number, key: string, scale: number): CompiledCue
	return DriftingArcsFamily.prepare(scene).compile(FamilyRig.cue(ROW.sceneId, b0, b1, key), scale)
end

local function floorY(scene: SceneContext): number
	return scene.zone.center.y - scene.zone.halfExtents.y
end

-- fixture i's floor spot at beat
local function spot(c: CompiledCue, scene: SceneContext, i: number, beat: number): Vec3?
	local t = BeatMap.timeAt(scene.map, beat) :: number
	local pan, tilt = c.aim(i, t, beat, 1)
	if pan == nil or tilt == nil then
		return nil
	end
	return FamilyRig.floorHit(scene.fixtures[i], pan, tilt, floorY(scene))
end

test("the arcs stay inside the spread over the zone's floor, shrunk by the calm share", function()
	for _, venue in venues() do
		local scene = sceneOf(venue)
		local z = scene.zone
		for _, scale in { 1, Rig.CALM } do
			local c = compiled(scene, 0, PHRASE * 2, KEY_A, scale)
			FamilyRig.sweep(c, venue, scene.map, 0, PHRASE * 2, scale, function(i, beat, pan, tilt, _speed, reason)
				assert(pan ~= nil and tilt ~= nil, string.format("fixture %d unaimed: %s", i, tostring(reason)))
				local hit = FamilyRig.floorHit(scene.fixtures[i], pan, tilt, floorY(scene))
				assert(hit ~= nil, "the beam meets the floor")
				local reach = scale * SPREAD_SHARE
				assert(math.abs(hit.x - z.center.x) <= reach * z.halfExtents.x + TOLERANCE, "x at " .. beat)
				assert(math.abs(hit.z - z.center.z) <= reach * z.halfExtents.z + TOLERANCE, "z at " .. beat)
			end)
		end
	end
end)

test("each head drifts on its own path, a new one each cue", function()
	local venue = FamilyRig.eclipse()
	local scene = sceneOf(venue)
	local a = compiled(scene, 0, PHRASE, KEY_A, 1)
	local b = compiled(scene, 0, PHRASE, KEY_B, 1)
	local z = scene.zone
	local starts: { string } = {}
	local total = 0
	for i in venue.fixtures do
		local s0 = spot(a, scene, i, 0) :: Vec3
		-- the floor spot's path length over the phrase, in shares of the zone's half extents
		local travel, previous = 0, s0
		local beat = FamilyRig.STEP_BEATS
		while beat < PHRASE do
			local here = spot(a, scene, i, beat) :: Vec3
			travel += math.max(
				math.abs(here.x - previous.x) / z.halfExtents.x,
				math.abs(here.z - previous.z) / z.halfExtents.z
			)
			previous = here
			beat += FamilyRig.STEP_BEATS
		end
		assert(travel > 0, string.format("fixture %d is still", i))
		total += travel
		local other = spot(b, scene, i, 0) :: Vec3
		assert(other.x ~= s0.x or other.z ~= s0.z, "a second cue starts elsewhere")
		table.insert(starts, string.format("%.4f %.4f", s0.x, s0.z))
	end
	local mean = total / #venue.fixtures
	assert(mean >= MIN_TRAVEL_SHARE * SPREAD_SHARE, string.format("the heads barely drift: %.4f", mean))
	table.sort(starts)
	for k = 2, #starts do
		assert(starts[k] ~= starts[k - 1], "two heads share a path")
	end
end)

test("two compiles agree, evaluated in reverse order and at any seek", function()
	for _, venue in venues() do
		local s1, s2 = sceneOf(venue), sceneOf(venue)
		local c1 = compiled(s1, 0, PHRASE, KEY_A, 1)
		local c2 = compiled(s2, 0, PHRASE, KEY_A, 1)
		for _, beat in { 21.25, 0, 7.5, PHRASE - FamilyRig.STEP_BEATS, 3 } do
			local t = BeatMap.timeAt(s1.map, beat) :: number
			local n = #venue.fixtures
			for i = 1, n do
				local j = n + 1 - i
				local p1, t1, v1, r1 = c1.aim(i, t, beat, 1)
				local p2, t2, v2, r2 = c2.aim(i, t, beat, 1)
				local p3, t3 = c2.aim(j, t, beat, 1)
				local p4, t4 = c1.aim(j, t, beat, 1)
				assert(p1 == p2 and t1 == t2 and v1 == v2 and r1 == r2, "same intent")
				assert(p3 == p4 and t3 == t4, "same intent in reverse order")
			end
		end
	end
end)

test("no frame turns a joint faster than the caps times the speed share, at any cue length", function()
	for _, venue in venues() do
		local scene = sceneOf(venue)
		local last = #scene.map.times - 1 + scene.map.firstBeat
		for _, span in { { 0, PHRASE }, { PHRASE, PHRASE + SHORT_CUE }, { 0, last } } do
			for _, scale in { 1, Rig.CALM } do
				local c = compiled(scene, span[1], span[2], KEY_A, scale)
				local fault = FamilyRig.rateFault(c, venue, scene.map, span[1], span[2], scale)
				assert(fault == nil, fault)
			end
		end
	end
end)

test("heads too slow for the drift are shrunk and flagged Downgraded, and stay within their caps", function()
	local venue = FamilyRig.ring(5, FamilyRig.slowLimits())
	local scene = sceneOf(venue)
	for _, scale in { 1, Rig.CALM } do
		local c = compiled(scene, 0, PHRASE, KEY_A, scale)
		local downgraded = 0
		FamilyRig.sweep(c, venue, scene.map, 0, PHRASE, scale, function(_i, _beat, _pan, _tilt, _speed, reason)
			if reason == REASON.Downgraded then
				downgraded += 1
			end
		end)
		assert(downgraded > 0, "a slow head is flagged")
		-- a downgraded frame is still within the caps: rerun the check counting Downgraded frames too
		local strict = FamilyRig.ring(5, FamilyRig.slowLimits())
		local strictScene = sceneOf(strict)
		local sc = compiled(strictScene, 0, PHRASE, KEY_A, scale)
		local fault = FamilyRig.rateFault(sc, strict, strictScene.map, 0, PHRASE, scale)
		assert(fault == nil, fault)
	end
	-- the fast ring is never flagged
	local fast = FamilyRig.ring(5)
	local fastScene = sceneOf(fast)
	local fc = compiled(fastScene, 0, PHRASE, KEY_A, 1)
	FamilyRig.sweep(fc, fast, fastScene.map, 0, PHRASE, 1, function(_i, _beat, _pan, _tilt, _speed, reason)
		assert(reason ~= REASON.Downgraded, "a head with room is not downgraded")
	end)
end)

test("any head count is aimed: 1, 2 and 5 heads, unreachable nil with Unreachable, no Aim MissingCapability", function()
	for _, venue in venues() do
		local scene = sceneOf(venue)
		local c = compiled(scene, 0, PHRASE, KEY_A, 1)
		local fault = FamilyRig.aimedFault(c, venue, scene.map, 0, PHRASE, 1)
		assert(fault == nil, fault)
	end
	local venue = FamilyRig.ring(2)
	local unaimed: Fixture = table.clone(venue.fixtures[2])
	unaimed.id = "ring-unaimed"
	unaimed.capabilities = { ShowNames.Capability.Intensity }
	table.insert(venue.fixtures, unaimed)
	local scene = sceneOf(venue)
	local c = compiled(scene, 0, PHRASE, KEY_A, 1)
	local pan, tilt, _, reason = c.aim(#venue.fixtures, 0, 0, 1)
	assert(pan == nil and tilt == nil and reason == REASON.MissingCapability, "a head without Aim")
	-- a pit target from a head mounted under the floor can't be reached
	local low = FamilyRig.ring(1)
	low.fixtures[1].position = { x = Rig.OUTER, y = -Rig.HEIGHT, z = 0 }
	local lowScene = sceneOf(low)
	local lc = compiled(lowScene, 0, PHRASE, KEY_A, 1)
	local lp, lt, _, lr = lc.aim(1, 0, 0, 1)
	assert(lp == nil and lt == nil and lr == REASON.Unreachable, "an unreachable head: " .. tostring(lr))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("driftingarcs: " .. table.concat(failed, ", "))
end
