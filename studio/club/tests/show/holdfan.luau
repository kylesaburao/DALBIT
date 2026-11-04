--!strict
-- Offline tests for the hold_fan pattern family (studio/club/client/Show/HoldFanFamily.luau, over Hammer.luau) as
-- FRACTURE's (neighbor_groups) and IGNITION's (all) heads rows (fixtures/scenespecs.luau through specs.luau) on
-- ECLIPSE's 12 heads (the real Plan and Kit) and the tests' rig cut to 1, 2 and 5 heads, and HAMMER's: FRACTURE forms
-- its neighbour groups and fans every head on its slot (o = 2u - 1) along one keyed bearing per hold, held between
-- moves that land on the hold's beat, within the caps or Downgraded; IGNITION's 4-beat cue is one hold spanning the
-- whole cue, its heads fanned across the zone on their slots along one bearing (the all grouping ranks u by id, as
-- distributed); a rig the groups can't fit falls back to distributed (Downgraded) and still aims every head;
-- deterministic and order-free; and HAMMER through its spec gives exactly Hammer's plan (the same pan, tilt, speed and
-- reason as Hammer.compile and Hammer.aim over Hammer.groups), on the rig and on ECLIPSE. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/holdfan.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local Hammer = require("../../client/Show/Hammer")
local HoldFanFamily = require("../../client/Show/HoldFanFamily")
local Ctx = require("./scenectx")
local Specs = require("./specs")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Vec3 = ShowTypes.Vec3
type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type ScoreCue = ShowTypes.ScoreCue
type RestPose = ShowTypes.RestPose
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type Venue = Ctx.Venue

local SCENE = ShowNames.SceneId
local REASON = ShowNames.Reason
local GROUPING = ShowNames.Grouping
local FRACTURE = SCENE.Fracture
local IGNITION = SCENE.Ignition
local HAMMER = SCENE.Hammer
-- a phrase (answer 17), the cue's start in the track, and IGNITION's cue (a drop's first 4 beats, answer 12)
local PHRASE = 32
local START = 64
local IGNITION_BEATS = 4
-- positions agree to this (studs)
local TOL = 1e-6
-- the synthetic rig's head counts
local COUNTS = { 1, 2, 5 }
-- the rig's full head count
local RIG_HEADS = 12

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

local eclipse = Ctx.eclipse(Kit, Plan)
local calm = Kit.ClubLife.Show.CalmShare
assert(type(calm) == "number", "Kit.ClubLife.Show.CalmShare")

local function contextOf(venue: Venue, scene: SceneId, spec: SceneSpec?): SceneContext
	local s = if spec ~= nil then spec else Specs.spec(scene, venue.zoneId, nil)
	return Ctx.context(scene, s, venue.manifest, venue.map)
end

local function compiled(venue: Venue, scene: SceneId, cue: ScoreCue, scale: number): (CompiledCue, SceneContext)
	local ctx = contextOf(venue, scene, nil)
	return HoldFanFamily.prepare(ctx).compile(cue, scale), ctx
end

local function sameAims(a: CompiledCue, b: CompiledCue, venue: Venue, cue: ScoreCue, scale: number, what: string)
	local frames = Ctx.frames(a, venue, cue, scale)
	assert(#frames > 0, what .. ": no frames")
	for k = #frames, 1, -1 do
		local f = frames[k]
		local pan, tilt, speed, reason = b.aim(f.index, f.time, f.beat, scale)
		if pan ~= f.pan or tilt ~= f.tilt or speed ~= f.speed or reason ~= f.reason then
			error(string.format("%s: fixture %d differs at %.4f", what, f.index, f.time))
		end
	end
end

-- each Aim fixture's floor point at a song time and beat, nil when unaimed
local function pointsAt(c: CompiledCue, ctx: SceneContext, t: number, beat: number, scale: number): { [number]: Vec3 }
	local out: { [number]: Vec3 } = {}
	for i, f in ctx.fixtures do
		if ctx.aims[i] then
			local pan, tilt = c.aim(i, t, beat, scale)
			if pan ~= nil and tilt ~= nil then
				local p = Ctx.floorPoint(f, pan, tilt, ctx.zone)
				assert(p ~= nil, "beam above the floor")
				out[i] = p
			end
		end
	end
	return out
end

-- whether every aimed head of a hold sits on its fan slot o = 2u - 1 along one bearing
local function fanned(points: { [number]: Vec3 }, ctx: SceneContext): boolean
	local z, s = ctx.zone, Specs.KNOBS.spreadShare
	local cosA, sinA = nil, nil
	for i, p in points do
		local o = 2 * ctx.grouped.slots[i].u - 1
		local nx = (p.x - z.center.x) / (s * z.halfExtents.x)
		local nz = (p.z - z.center.z) / (s * z.halfExtents.z)
		if math.abs(o) > TOL then
			if cosA == nil or sinA == nil then
				cosA, sinA = nx / o, nz / o
			elseif math.abs(nx / o - cosA) > TOL or math.abs(nz / o - sinA) > TOL then
				return false
			end
		elseif math.abs(nx) > TOL or math.abs(nz) > TOL then
			return false
		end
	end
	return cosA == nil or sinA == nil or math.abs(cosA * cosA + sinA * sinA - 1) <= TOL
end

test("FRACTURE forms neighbour groups on ECLIPSE and fans every head on its slot each hold", function()
	local cue = Ctx.cue(FRACTURE, START, START + PHRASE, "fracture-fan")
	local c, ctx = compiled(eclipse, FRACTURE, cue, 1)
	eq(ctx.grouped.grouping, GROUPING.NeighborGroups, "grouping")
	eq(ctx.grouped.reason, nil, "no downgrade")
	eq(HoldFanFamily.valid(ctx.spec, eclipse.zones), true, "valid")
	local beats, times = Ctx.steps(eclipse, cue, Specs.row(FRACTURE).periodBeats)
	for k, t in times do
		local points = pointsAt(c, ctx, t, beats[k], 1)
		assert(next(points) ~= nil, "no head aimed")
		assert(fanned(points, ctx), string.format("hold %d is not one fan", k))
	end
end)

test(
	"FRACTURE holds between moves landing on the hold beat, within the caps or Downgraded, deterministically",
	function()
		local cue = Ctx.cue(FRACTURE, START, START + PHRASE, "fracture-holds")
		local beats, times = Ctx.steps(eclipse, cue, Specs.row(FRACTURE).periodBeats)
		for _, scale in { 1, calm } do
			local c = compiled(eclipse, FRACTURE, cue, scale)
			Ctx.longestMove(c, eclipse, beats, times, scale)
			local problems = Ctx.rateProblems(Ctx.frames(c, eclipse, cue, scale), eclipse, scale)
			eq(#problems, 0, "rate problems " .. (problems[1] or ""))
			sameAims(c, (compiled(eclipse, FRACTURE, cue, scale)), eclipse, cue, scale, "two compiles")
		end
	end
)

test("IGNITION's 4-beat cue is one hold over the whole cue, its heads fanned across the zone", function()
	local cue = Ctx.cue(IGNITION, START, START + IGNITION_BEATS, "ignition-hit")
	for _, scale in { 1, calm } do
		local c, ctx = compiled(eclipse, IGNITION, cue, scale)
		eq(ctx.grouped.grouping, GROUPING.All, "grouping")
		local beats = Ctx.steps(eclipse, cue, Specs.row(IGNITION).periodBeats)
		eq(#beats, 1, "holds")
		for _, frame in Ctx.frames(c, eclipse, cue, scale) do
			local pan, tilt, _, reason = c.aim(frame.index, 0, START, scale)
			eq(frame.pan, pan, "held pan")
			eq(frame.tilt, tilt, "held tilt")
			eq(frame.reason, reason, "held reason")
		end
		local points = pointsAt(c, ctx, 0, START, scale)
		assert(fanned(points, ctx), "not one fan")
		-- the fan spans the zone: its two ends sit on the outermost slots, apart by their slots' share of the spread
		local z, s = ctx.zone, Specs.KNOBS.spreadShare
		local lowest, highest = math.huge, -math.huge
		local reach, aimed = 0, 0
		for i, p in points do
			local o = 2 * ctx.grouped.slots[i].u - 1
			lowest, highest = math.min(lowest, o), math.max(highest, o)
			local nx = (p.x - z.center.x) / (s * z.halfExtents.x)
			local nz = (p.z - z.center.z) / (s * z.halfExtents.z)
			reach = math.max(reach, math.sqrt(nx * nx + nz * nz))
			aimed += 1
		end
		assert(aimed > 1, "fewer than two heads aimed")
		assert(highest - lowest > 1, "the aimed slots don't span the fan")
		assert(math.abs(reach - math.max(-lowest, highest)) <= TOL, "the fan's end is off its slot")
		sameAims(c, (compiled(eclipse, IGNITION, cue, scale)), eclipse, cue, scale, "two compiles")
	end
end)

test("1, 2 and 5 heads: FRACTURE falls back to distributed (Downgraded), both scenes aim every head", function()
	for _, n in COUNTS do
		local venue = Ctx.synthetic(n)
		for _, scene in { FRACTURE, IGNITION } do
			local span = if scene == IGNITION then IGNITION_BEATS else PHRASE
			local cue = Ctx.cue(scene, START, START + span, "holdfan-count")
			local c, ctx = compiled(venue, scene, cue, 1)
			if scene == FRACTURE then
				eq(ctx.grouped.grouping, GROUPING.Distributed, "fallback")
				eq(ctx.grouped.reason, REASON.Downgraded, "fallback reason")
			end
			local beats, times = Ctx.steps(venue, cue, Specs.row(scene).periodBeats)
			for k, t in times do
				for i in venue.manifest.fixtures do
					local pan, tilt, _, reason = c.aim(i, t, beats[k], 1)
					assert(
						(pan ~= nil and tilt ~= nil) or reason == REASON.Unreachable,
						string.format("%d heads: %s head %d unaimed", n, scene, i)
					)
				end
			end
			eq(#Ctx.rateProblems(Ctx.frames(c, venue, cue, 1), venue, 1), 0, "rate")
		end
	end
end)

-- HAMMER's params as a SceneSpec
local function hammerSpec(venue: Venue): SceneSpec
	local h = venue.hammer
	local spec = Specs.spec(HAMMER, h.zoneId, {
		point = h.planePoint,
		normal = h.planeNormal,
		centerTolerance = h.centerTolerance,
		maximumMismatch = h.maximumMismatch,
	})
	spec.periodBeats = h.holdBeats
	spec.spreadShare = h.spreadShare
	spec.floor, spec.peak = h.floor, h.peak
	spec.pulseEvery, spec.pulseWidth = h.every, h.width
	return spec
end

-- Hammer's own plan for the cue, as a CompiledCue
local function plainHammer(venue: Venue, ctx: SceneContext, cue: ScoreCue, scale: number): CompiledCue
	local groups = Hammer.groups(venue.manifest.fixtures, venue.hammer)
	assert(groups.ok, "Hammer.groups")
	local rests: { RestPose } = ctx.rests
	local plan = Hammer.compile(
		venue.manifest.fixtures,
		rests,
		groups.value,
		venue.hammer,
		venue.zones[venue.hammer.zoneId],
		venue.map,
		cue,
		scale
	)
	return {
		aim = function(i: number, t: number, b: number, s: number): (number?, number?, number, ShowTypes.Reason?)
			return Hammer.aim(plan, i, t, b, s)
		end,
	}
end

test("HAMMER through its spec is exactly Hammer's plan, on the rig and on ECLIPSE", function()
	for _, venue in { Ctx.synthetic(RIG_HEADS), eclipse } do
		local spec = hammerSpec(venue)
		local ctx = contextOf(venue, HAMMER, spec)
		eq(ctx.grouped.grouping, GROUPING.MirrorPairs, "grouping")
		local prepared = HoldFanFamily.prepare(ctx)
		for _, key in { "hammer-a", "hammer-b" } do
			local cue = Ctx.cue(HAMMER, START, START + PHRASE, key)
			for _, scale in { 1, calm } do
				sameAims(prepared.compile(cue, scale), plainHammer(venue, ctx, cue, scale), venue, cue, scale, key)
			end
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("holdfan: " .. table.concat(failed, "; "))
end
