--!strict
-- Offline tests for the hold pattern's PatternFamily (studio/club/client/Show/HoldFamily.luau), REST and VOID from
-- their catalogue heads rows (archive docs/12), on ECLIPSE's heads and on synthetic rings of 1, 2 and 5 heads
-- (fixtures/familyrig.luau): the pose is held through every beat of a cue, at full motion and the calm share, for a
-- phrase, a 4-beat cue and the whole track; the held targets lie inside the spread over the zone's floor and differ by
-- head and by cue; two compiles agree in any evaluation order; no frame turns a joint faster than the caps allow;
-- unreachable heads are nil with Unreachable and a head without Aim gives MissingCapability. Run from the repo root:
--     luau studio/club/tests/show/hold.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local BeatMap = require("../../client/Show/BeatMap")
local HoldFamily = require("../../client/Show/HoldFamily")
local Rig = require("./rig")
local FamilyRig = require("./fixtures/familyrig")

type Fixture = ShowTypes.Fixture
type SceneSpec = ShowTypes.SceneSpec
type SceneId = ShowTypes.SceneId
type Reason = ShowTypes.Reason
type CompiledCue = SceneTypes.CompiledCue
type SceneContext = SceneTypes.SceneContext
type Venue = FamilyRig.Venue
type Row = FamilyRig.Row

local SCENE = ShowNames.SceneId
local REASON = ShowNames.Reason
local PATTERN = ShowNames.Pattern
local GROUPING = ShowNames.Grouping
local ENVELOPE = ShowNames.Envelope
local TRANSITION = ShowNames.Transition
-- the spread the tests give the scenes (the catalogue rows carry none)
local SPREAD_SHARE = 0.6
-- floor-hit and pose tolerances
local TOLERANCE = 1e-6
local PHRASE = Rig.PHRASE
local SHORT_CUE = 4
local KEY_A, KEY_B = "hold-cue-a", "hold-cue-b"
local RING_SIZES = { 1, 2, 5 }

local ROWS: { Row } = {
	{
		sceneId = SCENE.Rest,
		pattern = PATTERN.Hold,
		grouping = GROUPING.All,
		periodBeats = 64,
		envelope = ENVELOPE.Steady,
		floor = 0.12,
		peak = 0.2,
		activeShare = 0.25,
		entry = TRANSITION.Crossfade,
		exit = TRANSITION.Crossfade,
		durationBeats = 32,
		spreadShare = SPREAD_SHARE,
	},
	{
		sceneId = SCENE.Void,
		pattern = PATTERN.Hold,
		grouping = GROUPING.All,
		periodBeats = 16,
		envelope = ENVELOPE.Steady,
		floor = 0,
		peak = 0.06,
		activeShare = 0.1,
		entry = TRANSITION.LayerRemoval,
		exit = TRANSITION.BlackoutReveal,
		durationBeats = 8,
		spreadShare = SPREAD_SHARE,
	},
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

local function sceneOf(venue: Venue, row: Row): SceneContext
	local spec = FamilyRig.spec(row, venue.zoneId)
	assert(HoldFamily.valid(spec, venue.zones), "spec valid")
	return FamilyRig.context(venue, row.sceneId, spec)
end

local function compiled(
	scene: SceneContext,
	sceneId: SceneId,
	b0: number,
	b1: number,
	key: string,
	s: number
): CompiledCue
	return HoldFamily.prepare(scene).compile(FamilyRig.cue(sceneId, b0, b1, key), s)
end

local function lastBeat(scene: SceneContext): number
	return #scene.map.times - 1 + scene.map.firstBeat
end

-- each Aim fixture's (pan, tilt) at the cue's first beat, or false when it has none
local function firstPoses(c: CompiledCue, scene: SceneContext, beat: number): { [number]: { number } | false }
	local t = BeatMap.timeAt(scene.map, beat) :: number
	local out: { [number]: { number } | false } = {}
	for i in scene.fixtures do
		if scene.aims[i] then
			local pan, tilt = c.aim(i, t, beat, 1)
			out[i] = if pan ~= nil and tilt ~= nil then { pan, tilt } else false
		end
	end
	return out
end

test("each head holds one pose through every beat of the cue, at either motion scale and any cue length", function()
	for _, row in ROWS do
		for _, venue in venues() do
			local scene = sceneOf(venue, row)
			local spans = { { 0, PHRASE }, { PHRASE, PHRASE + SHORT_CUE }, { 0, lastBeat(scene) } }
			for _, span in spans do
				for _, scale in { 1, Rig.CALM } do
					local c = compiled(scene, row.sceneId, span[1], span[2], KEY_A, scale)
					local first = firstPoses(c, scene, span[1])
					FamilyRig.sweep(c, venue, scene.map, span[1], span[2], scale, function(i, beat, pan, tilt, speed)
						local want = first[i]
						assert(speed == scale, "speed is the motion scale")
						if want == false then
							assert(pan == nil and tilt == nil, "an unreachable head stays unreachable")
						else
							local q = want :: { number }
							assert(
								pan == q[1] and tilt == q[2],
								string.format("fixture %d moved at beat %.2f", i, beat)
							)
						end
					end)
				end
			end
		end
	end
end)

test("the held targets lie inside the spread over the zone's floor and differ by head and by cue", function()
	for _, row in ROWS do
		local venue = FamilyRig.eclipse()
		local scene = sceneOf(venue, row)
		local z = scene.zone
		local floorY = z.center.y - z.halfExtents.y
		local a = firstPoses(compiled(scene, row.sceneId, 0, PHRASE, KEY_A, 1), scene, 0)
		local b = firstPoses(compiled(scene, row.sceneId, 0, PHRASE, KEY_B, 1), scene, 0)
		local hits: { string } = {}
		local cueDiffers = false
		for i, f in venue.fixtures do
			local pa, pb = a[i], b[i]
			assert(pa ~= false and pb ~= false, "every ECLIPSE head reaches its pit target")
			local pose = pa :: { number }
			local hit = FamilyRig.floorHit(f, pose[1], pose[2], floorY)
			assert(hit ~= nil, "the beam meets the floor")
			local dx, dz = math.abs(hit.x - z.center.x), math.abs(hit.z - z.center.z)
			assert(dx <= SPREAD_SHARE * z.halfExtents.x + TOLERANCE, "inside the spread on x")
			assert(dz <= SPREAD_SHARE * z.halfExtents.z + TOLERANCE, "inside the spread on z")
			table.insert(hits, string.format("%.3f %.3f", hit.x, hit.z))
			local other = pb :: { number }
			cueDiffers = cueDiffers or other[1] ~= pose[1] or other[2] ~= pose[2]
		end
		table.sort(hits)
		for k = 2, #hits do
			assert(hits[k] ~= hits[k - 1], "two heads hold the same spot")
		end
		assert(cueDiffers, "a second cue holds a different look")
	end
end)

test("two compiles agree, evaluated in reverse order", function()
	for _, row in ROWS do
		for _, venue in venues() do
			local s1, s2 = sceneOf(venue, row), sceneOf(venue, row)
			local c1 = compiled(s1, row.sceneId, 0, PHRASE, KEY_A, 1)
			local c2 = compiled(s2, row.sceneId, 0, PHRASE, KEY_A, 1)
			for _, beat in { 0, 7.5, PHRASE - FamilyRig.STEP_BEATS } do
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
	end
end)

test("no frame turns a joint faster than the caps times the speed share", function()
	for _, row in ROWS do
		for _, venue in venues() do
			local scene = sceneOf(venue, row)
			for _, scale in { 1, Rig.CALM } do
				local c = compiled(scene, row.sceneId, 0, PHRASE, KEY_A, scale)
				local fault = FamilyRig.rateFault(c, venue, scene.map, 0, PHRASE, scale)
				assert(fault == nil, fault)
			end
		end
	end
end)

test("any head count is aimed: 1, 2 and 5 heads, unreachable nil with Unreachable, no Aim MissingCapability", function()
	for _, row in ROWS do
		for _, venue in venues() do
			local scene = sceneOf(venue, row)
			local c = compiled(scene, row.sceneId, 0, PHRASE, KEY_A, 1)
			local fault = FamilyRig.aimedFault(c, venue, scene.map, 0, PHRASE, 1)
			assert(fault == nil, fault)
		end
		local venue = FamilyRig.ring(2)
		local unaimed: Fixture = table.clone(venue.fixtures[2])
		unaimed.id = "ring-unaimed"
		unaimed.capabilities = { ShowNames.Capability.Intensity }
		table.insert(venue.fixtures, unaimed)
		local scene = sceneOf(venue, row)
		local c = compiled(scene, row.sceneId, 0, PHRASE, KEY_A, 1)
		local pan, tilt, _, reason = c.aim(#venue.fixtures, 0, 0, 1)
		assert(pan == nil and tilt == nil and reason == REASON.MissingCapability, "a head without Aim")
		-- a pit target from a head mounted under the floor can't be reached
		local low = FamilyRig.ring(1)
		low.fixtures[1].position = { x = Rig.OUTER, y = -Rig.HEIGHT, z = 0 }
		local lowScene = sceneOf(low, row)
		local lc = compiled(lowScene, row.sceneId, 0, PHRASE, KEY_A, 1)
		local lp, lt, _, lr = lc.aim(1, 0, 0, 1)
		assert(lp == nil and lt == nil and lr == REASON.Unreachable, "an unreachable head: " .. tostring(lr))
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hold: " .. table.concat(failed, ", "))
end
