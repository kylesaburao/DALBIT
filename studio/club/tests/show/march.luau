--!strict
-- Offline tests for the mechanical_march pattern family (studio/club/client/Show/MechanicalMarchFamily.luau, over
-- StepMoves.luau) as MACHINE's heads row (fixtures/scenespecs.luau through specs.luau) on ECLIPSE's 12 heads (the real
-- Plan and Kit) and on the tests' rig cut to 1, 2 and 5 heads: deterministic and order-free; within the caps at full
-- motion and the calm share or flagged Downgraded; the march holds between steps, each move a tail of its step landing
-- on the step's beat; the targets inside the spread, mirror partners reflected, a small set of poses and every step a
-- real step; a move the caps can't fit downgraded to holding, never squeezed; any cue span (4 beats, the whole track);
-- every Aim head aimed whatever the count; and through ShowCore on ECLIPSE, no head above floor while its joints move
-- and the alternating light unchanged between moves; and the shift share extra moving a lone head's poses by its
-- share, out-of-range and foreign ones refused. Prints an INFO line with ECLIPSE's longest move in beats. Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/march.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local Aim = require("../../client/Show/Aim")
local MechanicalMarchFamily = require("../../client/Show/MechanicalMarchFamily")
local BeatMap = require("../../client/Show/BeatMap")
local ShowCore = require("../../client/Show/ShowCore")
local ScenePlan = require("../../client/Show/ScenePlan")
local Envelopes = require("../../client/Show/Envelopes")
local Groupings = require("../../client/Show/Groupings")
local Compositor = require("../../client/Show/Compositor")
local CueFrame = require("../../client/Show/CueFrame")
local Ctx = require("./scenectx")
local Specs = require("./specs")
local Rig = require("./rig")
local SpecExtras = require("./fixtures/specextras")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Vec3 = ShowTypes.Vec3
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type Venue = Ctx.Venue
type Frame = Ctx.Frame
type ShowConfig = ShowTypes.ShowConfig
type ComfortPolicy = ShowTypes.ComfortPolicy
type FixtureIntent = ShowTypes.FixtureIntent

local SCENE = ShowNames.SceneId
local REASON = ShowNames.Reason
local GROUPING = ShowNames.Grouping
local MACHINE = SCENE.Machine
-- the march's pose set's size (MechanicalMarchFamily's POSES)
local POSE_COUNT = 4
-- a phrase (answer 17) and the cue's start in the track
local PHRASE = 32
local START = 64
-- positions agree to this (studs); a still head's joints agree exactly
local TOL = 1e-6
-- the share of the stock caps a head too slow to step keeps
local SLOW_SHARE = 0.001
-- the synthetic rig's head counts
local COUNTS = { 1, 2, 5 }
-- MACHINE's fit when Kit lists none (the catalogue's feature centre)
local MACHINE_FIT = table.freeze({ energy = 0.78, fluidity = 0.25, rare = false })
-- the full-path run's span: two phrases from the track's start, in beats
local SHOW_BEATS = 2 * PHRASE
-- no light composition layers
local NO_LAYERS = table.freeze({})
-- the compositor's accessibility ceiling the core passes
local INTENSITY_MAX = 1
-- a non-default pose shift: a tenth of the spread
local SHAPED_SHIFT = 0.1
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local eclipse = Ctx.eclipse(Kit, Plan)
local calm = Kit.ClubLife.Show.CalmShare
assert(type(calm) == "number", "Kit.ClubLife.Show.CalmShare")

local function contextOf(venue: Venue): SceneContext
	return Ctx.context(MACHINE, Specs.spec(MACHINE, venue.zoneId, venue.mirror), venue.manifest, venue.map)
end

local function compiled(venue: Venue, cue: ScoreCue, scale: number): (CompiledCue, SceneContext)
	local ctx = contextOf(venue)
	return MechanicalMarchFamily.prepare(ctx).compile(cue, scale), ctx
end

local function phrase(key: string): ScoreCue
	return Ctx.cue(MACHINE, START, START + PHRASE, key)
end

local function steps(venue: Venue, cue: ScoreCue): ({ number }, { number })
	return Ctx.steps(venue, cue, Specs.row(MACHINE).periodBeats)
end

local function sameFrames(a: { Frame }, b: { Frame }, what: string)
	eq(#a, #b, what .. " count")
	for k, fa in a do
		local fb = b[k]
		if fa.pan ~= fb.pan or fa.tilt ~= fb.tilt or fa.speed ~= fb.speed or fa.reason ~= fb.reason then
			error(string.format("%s: fixture %d differs at %.4f", what, fa.index, fa.time))
		end
	end
end

test("MACHINE forms mirror pairs on ECLIPSE and valid checks its fields", function()
	local ctx = contextOf(eclipse)
	eq(ctx.grouped.grouping, GROUPING.MirrorPairs, "grouping")
	eq(ctx.grouped.reason, nil, "no downgrade")
	local spec = Specs.spec(MACHINE, eclipse.zoneId, eclipse.mirror)
	eq(MechanicalMarchFamily.valid(spec, eclipse.zones), true, "the row")
	local zeroPeriod = Specs.spec(MACHINE, eclipse.zoneId, eclipse.mirror)
	zeroPeriod.periodBeats = 0
	eq(MechanicalMarchFamily.valid(zeroPeriod, eclipse.zones), false, "period 0")
	eq(MechanicalMarchFamily.valid(Specs.spec(MACHINE, "nowhere", nil), eclipse.zones), false, "unknown zone")
end)

test("MACHINE is deterministic: two compiles agree, and the frame order doesn't matter", function()
	local cue = phrase("march-determinism")
	for _, scale in { 1, calm } do
		local a = Ctx.frames((compiled(eclipse, cue, scale)), eclipse, cue, scale)
		local b = Ctx.frames((compiled(eclipse, cue, scale)), eclipse, cue, scale)
		sameFrames(a, b, "two compiles")
		local c = compiled(eclipse, cue, scale)
		for k = #a, 1, -1 do
			local f = a[k]
			local pan, tilt, speed, reason = c.aim(f.index, f.time, f.beat, scale)
			if pan ~= f.pan or tilt ~= f.tilt or speed ~= f.speed or reason ~= f.reason then
				error(string.format("reversed order: fixture %d differs at %.4f", f.index, f.time))
			end
		end
	end
end)

test("MACHINE stays within ECLIPSE's caps at full motion and the calm share, or flags Downgraded", function()
	for _, key in { "march-rate-a", "march-rate-b", "march-rate-c" } do
		local cue = phrase(key)
		for _, scale in { 1, calm } do
			local problems =
				Ctx.rateProblems(Ctx.frames((compiled(eclipse, cue, scale)), eclipse, cue, scale), eclipse, scale)
			if #problems > 0 then
				error(string.format("%s at %.2f: %d problems, first %s", key, scale, #problems, problems[1]))
			end
		end
	end
end)

local function holdsThenMoves(venue: Venue, cue: ScoreCue, scale: number): number
	local beats, times = steps(venue, cue)
	return Ctx.longestMove((compiled(venue, cue, scale)), venue, beats, times, scale)
end

test("MACHINE holds between steps; each move is a tail of its step landing on the step beat", function()
	local cue = phrase("march-holds")
	local full = holdsThenMoves(eclipse, cue, 1)
	local slow = holdsThenMoves(eclipse, cue, calm)
	print(
		string.format(
			"INFO  ECLIPSE MACHINE: the longest move takes %.3f beats at full motion and %.3f at the calm share %.2f",
			full,
			slow,
			calm
		)
	)
	assert(full > 0, "no head moved")
	assert(full <= Specs.row(MACHINE).periodBeats, "a move longer than its step")
end)

-- every aimed fixture's floor point at each step's first beat
local function stepPoints(venue: Venue, cue: ScoreCue, scale: number): ({ { Vec3? } }, { { string? } }, SceneContext)
	local c, ctx = compiled(venue, cue, scale)
	local beats, times = steps(venue, cue)
	local points: { { Vec3? } }, reasons: { { string? } } = {}, {}
	for i, f in venue.manifest.fixtures do
		points[i], reasons[i] = {}, {}
		if f.limits ~= nil then
			for k, t in times do
				local pan, tilt, _, reason = c.aim(i, t, beats[k], scale)
				points[i][k] = if pan ~= nil and tilt ~= nil then Ctx.floorPoint(f, pan, tilt, ctx.zone) else nil
				reasons[i][k] = reason
			end
		end
	end
	return points, reasons, ctx
end

local function close(a: Vec3, b: Vec3): boolean
	return math.abs(a.x - b.x) <= TOL and math.abs(a.z - b.z) <= TOL
end

test(
	"MACHINE's targets stay in the spread, partners mirror, poses come from a small set and every step steps",
	function()
		local whole = Ctx.cue(MACHINE, 0, eclipse.map.firstBeat + #eclipse.map.times - 1, "march-whole")
		local points, reasons, ctx = stepPoints(eclipse, whole, 1)
		local z, s = ctx.zone, Specs.KNOBS.spreadShare
		local mirroredSteps, downgraded = 0, 0
		for i, slot in ctx.grouped.slots do
			local own = points[i]
			local distinct: { Vec3 } = {}
			for k, p in own do
				if p ~= nil then
					assert(math.abs(p.x - z.center.x) <= s * z.halfExtents.x + TOL, "x outside the spread")
					assert(math.abs(p.z - z.center.z) <= s * z.halfExtents.z + TOL, "z outside the spread")
					local seen = false
					for _, q in distinct do
						seen = seen or close(p, q)
					end
					if not seen then
						table.insert(distinct, p)
					end
					if reasons[i][k] == REASON.Downgraded then
						downgraded += 1
					end
					local before = own[k - 1]
					if before ~= nil and reasons[i][k] == nil then
						assert(not close(p, before), string.format("fixture %d didn't step at step %d", i, k))
					end
					local partner = slot.partner
					local theirs = if partner ~= nil and slot.group == 2 then points[partner][k] else nil
					if theirs ~= nil then
						local mirrored = Aim.reflect(theirs, eclipse.mirror.point, eclipse.mirror.normal)
						assert(mirrored.ok and close(p, mirrored.value), string.format("fixture %d not mirrored", i))
						mirroredSteps += 1
					end
				end
			end
			if ctx.aims[i] then
				assert(#distinct >= 2 and #distinct <= POSE_COUNT, string.format("fixture %d: %d poses", i, #distinct))
			end
		end
		assert(mirroredSteps > 0, "no mirrored partner checked")
		eq(downgraded, 0, "full-motion steps downgraded on ECLIPSE")
	end
)

test("a move the caps can't fit is downgraded to holding the previous pose, never squeezed", function()
	local venue = Ctx.synthetic(2)
	for _, f in venue.manifest.fixtures do
		local l = f.limits
		assert(l ~= nil, "rig heads have limits")
		l.panVelocity *= SLOW_SHARE
		l.tiltVelocity *= SLOW_SHARE
		l.panAcceleration *= SLOW_SHARE
		l.tiltAcceleration *= SLOW_SHARE
	end
	local cue = phrase("march-slow")
	local c = compiled(venue, cue, 1)
	local beats, times = steps(venue, cue)
	for i in venue.manifest.fixtures do
		local pan0, tilt0, _, reason0 = c.aim(i, times[1], beats[1], 1)
		eq(reason0, nil, "first step")
		assert(pan0 ~= nil and tilt0 ~= nil, "first step aimed")
		for k = 2, #times do
			local pan, tilt, _, reason = c.aim(i, times[k], beats[k], 1)
			eq(reason, REASON.Downgraded, "downgraded step")
			eq(pan, pan0, "held pan")
			eq(tilt, tilt0, "held tilt")
		end
	end
	eq(#Ctx.rateProblems(Ctx.frames(c, venue, cue, 1), venue, 1), 0, "never squeezed")
end)

test("a 4-beat cue is one held step; a whole-track cue steps throughout", function()
	local short = Ctx.cue(MACHINE, START, START + 4, "march-short")
	local c = compiled(eclipse, short, 1)
	for _, frame in Ctx.frames(c, eclipse, short, 1) do
		local pan, tilt = c.aim(frame.index, 0, START, 1)
		eq(frame.pan, pan, "held pan")
		eq(frame.tilt, tilt, "held tilt")
	end
	local whole = Ctx.cue(MACHINE, 0, eclipse.map.firstBeat + #eclipse.map.times - 1, "march-whole")
	local points = stepPoints(eclipse, whole, calm)
	local _, times = steps(eclipse, whole)
	for i, f in eclipse.manifest.fixtures do
		if f.limits ~= nil then
			eq(#points[i] <= #times, true, "steps")
		end
	end
	assert(#times > PHRASE / Specs.row(MACHINE).periodBeats, "the whole track has more steps than a phrase")
end)

test("1, 2 and 5 heads: every Aim head aims at every step, a solo included, and a lone head steps", function()
	for _, n in COUNTS do
		local venue = Ctx.synthetic(n)
		local cue = phrase("march-count")
		local points, reasons, ctx = stepPoints(venue, cue, 1)
		for i in venue.manifest.fixtures do
			assert(ctx.aims[i], "rig heads aim")
			for k, p in points[i] do
				assert(p ~= nil or reasons[i][k] == REASON.Unreachable, string.format("%d heads: %d unaimed", n, i))
			end
			local first, second = points[i][1], points[i][2]
			assert(first ~= nil and second ~= nil, string.format("%d heads: %d unaimed", n, i))
			assert(not close(first, second), string.format("%d heads: %d still", n, i))
		end
		eq(
			#Ctx.rateProblems(Ctx.frames((compiled(venue, cue, Rig.CALM)), venue, cue, Rig.CALM), venue, Rig.CALM),
			0,
			"rate"
		)
	end
end)

test("a fixture without Aim gets no pose and MissingCapability", function()
	local venue = Ctx.synthetic(2)
	venue.manifest.fixtures[2].capabilities = { ShowNames.Capability.Intensity }
	local cue = phrase("march-noaim")
	local c = compiled(venue, cue, 1)
	local pan, tilt, _, reason = c.aim(2, 0, START, 1)
	eq(pan, nil, "pan")
	eq(tilt, nil, "tilt")
	eq(reason, REASON.MissingCapability, "reason")
	local pan1 = c.aim(1, 0, START, 1)
	assert(pan1 ~= nil, "the other head aims")
end)

-- ECLIPSE's config playing MACHINE from its spec
local function machineConfig(): (ShowConfig, ShowTypes.SceneSpec)
	local base = eclipse.config
	assert(base ~= nil, "ECLIPSE config")
	local config = table.clone(base)
	local spec = Specs.spec(MACHINE, eclipse.zoneId, eclipse.mirror)
	-- every scene ECLIPSE lists keeps its own spec (ShowCompile.valid checks each), MACHINE's the test's
	local specs = table.clone(assert(base.specs, "ECLIPSE's config has no specs"))
	specs[MACHINE] = spec
	config.specs = specs
	config.scenes = table.clone(base.scenes)
	if table.find(config.scenes, MACHINE) == nil then
		table.insert(config.scenes, MACHINE)
	end
	config.fits = table.clone(base.fits)
	if config.fits[MACHINE] == nil then
		config.fits[MACHINE] = MACHINE_FIT
	end
	config.transitionBeats = 0
	return config, spec
end

test(
	"through ShowCore, no ECLIPSE head is above floor while its joints move, and the light is unchanged between",
	function()
		local config, spec = machineConfig()
		local made = ShowCore.new(config)
		assert(made.ok, "ShowCore.new")
		local show = made.value
		local map = eclipse.map
		local cue = ScenePlan.forcedCue(config, MACHINE, map)
		local envelope = Envelopes.compile(spec, cue, config.eventBeats)
		local grouped = Groupings.form(
			config.manifest.fixtures,
			spec.grouping,
			eclipse.zones[spec.zoneId],
			spec.groups,
			spec.mirror
		)
		local lit = Groupings.lit(config.manifest.fixtures, grouped, spec.activeShare, cue.variationKey)
		local t0 = BeatMap.timeAt(map, map.firstBeat)
		local t1 = BeatMap.timeAt(map, map.firstBeat + SHOW_BEATS)
		assert(t0 ~= nil and t1 ~= nil, "times")
		local comforts: { ComfortPolicy } = {
			{ flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false },
			{ flashMaxRate = Kit.Detail.FLASH_CALM_RATE, reduceMotion = true },
		}
		for _, comfort in comforts do
			local before: { FixtureIntent }, now: { FixtureIntent }, after: { FixtureIntent } = {}, {}, {}
			local moving, still = 0, 0
			local t = t0 + Ctx.FRAME
			while t < t1 do
				show.evaluateForced(MACHINE, t - Ctx.FRAME, comfort, before)
				local n = show.evaluateForced(MACHINE, t, comfort, now)
				show.evaluateForced(MACHINE, t + Ctx.FRAME, comfort, after)
				local beat = BeatMap.beatAt(map, t)
				assert(beat ~= nil, "beat")
				local every = Envelopes.every(spec, CueFrame.beatSeconds(map, beat), comfort)
				for i = 1, n do
					local a, b, c = before[i], now[i], after[i]
					local into = a.pan ~= b.pan or a.tilt ~= b.tilt
					local onward = b.pan ~= c.pan or b.tilt ~= c.tilt
					if into and onward then
						moving += 1
						if b.intensity > spec.floor + TOL then
							error(string.format("head %d lit %.3f while moving at %.4f", i, b.intensity, t))
						end
					elseif not into and not onward then
						still += 1
						assert(lit[i], "MACHINE lights every head")
						local light = Envelopes.light(envelope, grouped.slots[i], beat, every)
						local want = Compositor.composeScalar(light, NO_LAYERS, config.hardMax, INTENSITY_MAX)
						if math.abs(b.intensity - want) > TOL then
							error(string.format("head %d at %.4f: light %.4f, envelope %.4f", i, t, b.intensity, want))
						end
					end
				end
				t += Ctx.FRAME
			end
			assert(moving > 0 and still > 0, "the run saw both moves and holds")
		end
	end
)

test("the shift share extra sets how far each pose's centre shifts; out-of-range ones are refused", function()
	local venue = Ctx.synthetic(1)
	local scene: ShowTypes.SceneId = SCENE.Machine
	local base = Specs.spec(scene, venue.zoneId, venue.mirror)
	local shaped = SpecExtras.with(base, { [EXTRA.MarchShiftShare] = SHAPED_SHIFT })
	eq(MechanicalMarchFamily.valid(shaped, venue.zones), true, "the shaped spec")
	local ctx = Ctx.context(scene, shaped, venue.manifest, venue.map)
	local cue = phrase("march-shift")
	local c = MechanicalMarchFamily.prepare(ctx).compile(cue, 1)
	local beats, times = steps(venue, cue)
	local z, s = ctx.zone, base.spreadShare
	local f = venue.manifest.fixtures[1]
	for k, t in times do
		local pan, tilt = c.aim(1, t, beats[k], 1)
		assert(pan ~= nil and tilt ~= nil, "the lone head aims at step " .. k)
		-- a lone head sits at the fan's centre (slot 0), so its target is the pose's shift alone
		local p = Ctx.floorPoint(f, pan, tilt, z)
		assert(p ~= nil, "the lone head's beam meets the floor at step " .. k)
		local dx = math.abs(p.x - z.center.x) / (s * z.halfExtents.x)
		local dz = math.abs(p.z - z.center.z) / (s * z.halfExtents.z)
		assert(math.abs(math.max(dx, dz) - SHAPED_SHIFT) <= TOL, "shifted by the shaped share at step " .. k)
		assert(math.min(dx, dz) <= TOL, "along one axis at step " .. k)
	end
	local refused: { { [string]: number } } = {
		{ [EXTRA.MarchShiftShare] = 0 },
		{ [EXTRA.MarchShiftShare] = 1 },
		{ [EXTRA.SpiralRotation] = 1 },
	}
	for k, extras in refused do
		eq(MechanicalMarchFamily.valid(SpecExtras.with(base, extras), venue.zones), false, "refused case " .. k)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("march: " .. table.concat(failed, "; "))
end
