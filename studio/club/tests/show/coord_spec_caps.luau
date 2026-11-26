--!strict
-- The accepted spec's head moves (docs/detail-notes/85-coordinated-firing/spec/patterns.py, through CoordOracle) on the
-- real heads, at the real caps and tilt limits (brief 85 round 2; docs/reviews/85-review-verification.md finding 10):
-- the spec's own checker (plots.py head_moves, archived outside git) judged them at fixed caps with no tilt limit, so
-- this reruns its move check in Luau against each venue's manifest under its head limits (EclipseManifest on the Plan
-- and Kit, SeoulManifest on SeoulShowPlan, each through VenueHeadLimits): Kit.ClubLife.Rave.Cones' moment speeds and
-- acceleration for ECLIPSE (Kit.Detail.HEAD_TILT_MAX its tilt), SeoulShowPlan's Production.HeadLimits for the stadium
-- (its TiltMin past straight down). Each head is posed at each lit tick's spec pool by Aim.aimAtWorld under its limits,
-- nearest its previous pose (so a crossing tilts through straight down where the limit allows, else turns), and every
-- move the checker finds (a run of ticks whose pose changes, lit or with dark ticks in it) is timed by Motion.planMove
-- from its start posed again near its end (HeadLooks.ends' rule: a straight-down start takes the end's pan) against the
-- ticks the pattern gives it, at the venue's fastest track (TrackData's BeatMap.meanBpm over its own keys).
-- The one re-timing the user ruled (item 17: the stadium's RINGS <-> SPIRAL over PatternParts.SweepBeats.Stadium) is
-- applied, since those moves can't make the spec's one beat lit at the caps.
-- What each test catches, per pattern, variant, venue and REDUCE MOTION state:
--   - a spec head that isn't the real head it stands for (its plan point off the real pivot's by POOL_SLACK or more);
--   - a spec pool a head can't reach inside its limits (the tilt limit, the pan range);
--   - a spec move the head can't make in its window at the real caps.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_spec_caps.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test (with the move count and the tightest margin) and ends with the totals;
-- it exits with an error when a test fails.
local Aim = require("../../client/Show/Aim")
local BeatMap = require("../../client/Show/BeatMap")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordOracle = require("./CoordOracle")
local CoordOracleRig = require("./CoordOracleRig")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseShowNames = require("../../client/EclipseShowNames")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local Motion = require("../../client/Show/Motion")
local PatternParts = require("../../client/Show/Coord/Patterns/PatternParts")
local TrackData = require("../../client/Show/TrackData")
local VenueHeadLimits = require("../../client/VenueHeadLimits")
local VenueLists = require("../../client/VenueLists")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type Vec3 = ShowTypes.Vec3

local HEADS = CoordNames.Layer.Heads
local PATTERN = CoordOracle.Pattern
local ECLIPSE: string = Kit.ShowVenues.eclipse.Id
local STADIUM: string = Kit.ShowVenues.hanmadang.Id
local SECONDS_PER_MINUTE = 60
-- a pose change under this is no move (float rounding in the aim, far under any visible turn)
local EPS = 1e-6
-- studs: a spec pool this near the point straight under its head is that point. The spec rig's head positions are the
-- survey export's, rounded to a hundredth of a stud, so a straight-down look (COLUMNS) lands a rounding off the real
-- head's foot, which would set its pan
local POOL_SLACK = 0.01
-- CAROUSEL's and KICK WAVE's variants (CoordOracle.state's modes; CAROUSEL each way round)
local VARIANTS: { [string]: { CoordOracle.Variant } } = {
	[PATTERN.Carousel] = {
		{ mode = 0, reverse = false },
		{ mode = 0, reverse = true },
		{ mode = 1, reverse = false },
		{ mode = 2, reverse = false },
		{ mode = 2, reverse = true },
	},
	[PATTERN.KickWave] = { { mode = 0, reverse = false }, { mode = 1, reverse = false }, { mode = 2, reverse = false } },
}
local PLAIN: { CoordOracle.Variant } = { { mode = 0, reverse = false } }
-- the user's re-timing of a spec move (brief 85 item 17, "Two-beat sweep"): at the stadium RINGS <-> SPIRAL (KICK WAVE's
-- and BURST's one-beat sweeps) starts earlier and lands on the same bar line, over the live patterns' stadium sweep
local RETIMED: { [string]: { [string]: number } } = {
	[STADIUM] = {
		[PATTERN.KickWave] = PatternParts.SweepBeats.Stadium,
		[PATTERN.Burst] = PatternParts.SweepBeats.Stadium,
	},
}

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local function ignore(_: string, _detail: string?) end

local function manifestOf(id: string, manifest: ShowTypes.Manifest): ShowTypes.Manifest
	return VenueHeadLimits.manifest(manifest, VenueHeadLimits.of(Kit.ShowVenues[id], ignore), ignore)
end

-- the fastest track a venue plays, in beats a minute
local function fastest(id: string): number
	local one = { [id] = Kit.ShowVenues[id] }
	local best = 0
	for _, key in VenueLists.keys(one, Kit.Sound.Playlists, Kit.Sound.Party, id) do
		local a = TrackData[key]
		local bpm = if a ~= nil then BeatMap.meanBpm(a) else nil
		if bpm ~= nil then
			best = math.max(best, bpm)
		end
	end
	assert(best > 0, "coord_spec_caps: no track tempo for " .. id)
	return best
end

-- a venue: its heads by spec id, the floor height its pools land on, and how a spec plan point maps to the world
type Venue = {
	id: string,
	rig: CoordOracle.VenueRig,
	heads: { [string]: Fixture },
	world: (x: number, y: number) -> Vec3,
	bpm: number,
}

-- ECLIPSE: the spec's H<n> is the built head HeadPrefix .. n; the pools land on the pit floor (plan y is -z)
local function eclipseVenue(): Venue
	local m = manifestOf(ECLIPSE, EclipseManifest.build(Plan, Kit))
	local floor: number? = nil
	for _, z in m.zones do
		if z.id == EclipseShowNames.Zone.Pit then
			floor = z.center.y
		end
	end
	assert(floor ~= nil, "coord_spec_caps: ECLIPSE's manifest has no pit")
	local byKey: { [string]: Fixture } = {}
	for _, f in m.fixtures do
		byKey[f.bindingKey] = f
	end
	local heads: { [string]: Fixture } = {}
	for _, s in CoordOracleRig[ECLIPSE].heads do
		local f = byKey[EclipseShowNames.HeadPrefix .. string.match(s.id, "%d+") :: string]
		assert(f ~= nil, "coord_spec_caps: no ECLIPSE head for " .. s.id)
		heads[s.id] = f
	end
	local y = floor :: number
	return {
		id = ECLIPSE,
		rig = CoordOracleRig[ECLIPSE],
		heads = heads,
		world = function(x: number, py: number): Vec3
			return { x = x, y = y, z = -py }
		end,
		bpm = fastest(ECLIPSE),
	}
end

-- the stadium: the spec's ids are SeoulShowPlan's; its plan is the plan's own (SeoulManifest's world: Z = -plan y),
-- the pools on the floor at Root.z
local function stadiumVenue(): Venue
	local m = manifestOf(STADIUM, SeoulManifest.build(SeoulShowPlan, Kit))
	local heads: { [string]: Fixture } = {}
	for _, f in m.fixtures do
		heads[f.id] = f
	end
	for _, s in CoordOracleRig[STADIUM].heads do
		assert(heads[s.id] ~= nil, "coord_spec_caps: no stadium head " .. s.id)
	end
	local floor = SeoulShowPlan.Root.z
	return {
		id = STADIUM,
		rig = CoordOracleRig[STADIUM],
		heads = heads,
		world = function(x: number, py: number): Vec3
			return { x = x, y = floor, z = -py }
		end,
		bpm = fastest(STADIUM),
	}
end

-- a move in progress: its held start (pose and pool) and its latest end
type Run = { a0: RestPose, p0: Vec3, k0: number, a1: RestPose, k1: number }
type Result = { moves: number, unreachable: number, late: number, margin: number, worst: string }

-- one case's head moves, as plots.py head_moves finds them: a run of ticks whose pose changes, closed by the first lit
-- tick that holds; timed from the last held pose to the run's end over the ticks between
local function moves(v: Venue, pattern: string, variant: CoordOracle.Variant, reduced: boolean): Result
	local ticks, loops = CoordOracle.cycle(pattern, v.rig)
	local n = if loops then 2 * ticks else ticks
	local tick = SECONDS_PER_MINUTE / v.bpm / CoordOracle.TICKS_PER_BEAT
	local retimed = (RETIMED[v.id] or {})[pattern]
	local states = {}
	for t = 0, n - 1 do
		states[t] = CoordOracle.state(v.rig, pattern, t % ticks, reduced, variant)[HEADS]
	end
	local out: Result = { moves = 0, unreachable = 0, late = 0, margin = math.huge, worst = "" }
	for _, site in v.rig.heads do
		local f = v.heads[site.id]
		local limits = f.limits :: Limits
		local last: RestPose? = nil
		local lastPoint: Vec3? = nil
		local lt = 0
		local run: Run? = nil
		local prev: RestPose = f.rest :: RestPose
		for k = 0, n do
			local light = if k < n then states[k][site.id] else nil
			local cur: RestPose? = nil
			local point: Vec3? = nil
			if light ~= nil and light.target ~= nil then
				local w = v.world(light.target.x, light.target.y)
				if math.sqrt((w.x - f.position.x) ^ 2 + (w.z - f.position.z) ^ 2) < POOL_SLACK then
					w = { x = f.position.x, y = w.y, z = f.position.z }
				end
				point = w
				local p = Aim.aimAtWorld(f, w, prev)
				if p.ok then
					cur = p.value
					prev = p.value
				else
					out.unreachable += 1
				end
			end
			local moving = cur ~= nil
				and last ~= nil
				and (math.abs(cur.pan - last.pan) > EPS or math.abs(cur.tilt - last.tilt) > EPS)
			if moving and cur ~= nil and last ~= nil and lastPoint ~= nil then
				local r: Run = if run ~= nil then run else { a0 = last, p0 = lastPoint, k0 = lt, a1 = cur, k1 = k }
				r.a1, r.k1 = cur, k
				run = r
			elseif run ~= nil and cur ~= nil then
				local span = run.k1 - run.k0
				if retimed ~= nil and span == CoordOracle.TICKS_PER_BEAT then
					span = retimed * CoordOracle.TICKS_PER_BEAT
				end
				local have = span * tick
				-- the start posed again near the end, as the planner's HeadLooks.ends does: a straight-down start takes
				-- the end's pan, so the pan is preset before the move rather than turned in it
				local again = Aim.aimAtWorld(f, run.p0, run.a1)
				local m = Motion.planMove(if again.ok then again.value else run.a0, run.a1, limits, have)
				local need = if m.ok then m.value.duration elseif m.required ~= nil then m.required else math.huge
				out.moves += 1
				if not m.ok then
					out.late += 1
				end
				if have - need < out.margin then
					out.margin = have - need
					out.worst = string.format(
						"%s ticks %d to %d: needs %.3f s, has %.3f s",
						site.id,
						run.k0,
						run.k1,
						need,
						have
					)
				end
				run = nil
			end
			if cur ~= nil then
				last, lastPoint, lt = cur, point, k
			end
		end
	end
	return out
end

local venues = { eclipseVenue(), stadiumVenue() }
for _, v in venues do
	local worst, worstId = 0, ""
	for _, s in v.rig.heads do
		local p, w = v.heads[s.id].position, v.world(s.x, s.y)
		local d = math.sqrt((p.x - w.x) ^ 2 + (p.z - w.z) ^ 2)
		if d > worst then
			worst, worstId = d, s.id
		end
	end
	check(
		worst < POOL_SLACK,
		string.format(
			"%s: every spec head sits on its real head in plan (furthest %s, %.4f studs)",
			v.id,
			worstId,
			worst
		)
	)
end
for _, v in venues do
	local l = v.heads[v.rig.heads[1].id].limits :: Limits
	print(
		string.format(
			"%s: fastest %.2f bpm; caps pan %.0f, tilt %.0f deg/s, accel %.0f deg/s^2; tilt %.1f to %.1f deg from level",
			v.id,
			v.bpm,
			math.deg(l.panVelocity),
			math.deg(l.tiltVelocity),
			math.deg(l.panAcceleration),
			math.deg(l.tiltMin),
			math.deg(l.tiltMax)
		)
	)
	for _, pattern in CoordOracle.PATTERNS do
		for _, variant in VARIANTS[pattern] or PLAIN do
			for _, reduced in { false, true } do
				local r = moves(v, pattern, variant, reduced)
				check(
					r.unreachable == 0 and r.late == 0,
					string.format(
						"%s at %s, mode %d%s, REDUCE MOTION %s: %d moves, %d late, %d poses out of reach%s",
						pattern,
						v.id,
						variant.mode,
						if variant.reverse then " reversed" else "",
						if reduced then "on" else "off",
						r.moves,
						r.late,
						r.unreachable,
						if r.moves > 0 then string.format("; tightest %s", r.worst) else ""
					)
				)
			end
		end
	end
end

print(string.format("coord_spec_caps: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("coord_spec_caps: %d failed", failed))
end
