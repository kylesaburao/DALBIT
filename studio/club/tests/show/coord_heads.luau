--!strict
-- Offline tests for brief 85's head looks and head moves (studio/club/client/Show/Coord/HeadLooks.luau and
-- MovePlan.luau) on the real heads: ECLIPSE's manifest (EclipseManifest on the real Plan and Kit) and the stadium's
-- (SeoulManifest on SeoulShowPlan), each under its venue's head limits (VenueHeadLimits), with Kit.ShowCoord.Heads.
-- What each test catches:
--   - a venue missing a named look, or showing the other venue's;
--   - a look's figure off its rule: ECLIPSE's Columns not straight down, Crown and Spread not Share in and out from
--     the floor centre, Meet not on the DJ anchor; the stadium's ring heads off their look's circle or turn, pylon
--     heads off their own circle or tier turn; any target off the floor;
--   - a head posed outside its limits (a look a head can't reach);
--   - bad input taken as a look (no heads, no venue values, a share out of range, a ring head without a ring, a ring
--     count that doesn't match);
--   - a lit sweep that doesn't end on its landing beat, a lit move made dark although every head fits, a move not made
--     dark when asked (unrelated looks), an Infeasible move squeezed instead of surfaced, and a Snap that travels;
--   - "lit exactly when Motion's need fits the window" broken on the real looks' changes, at the source caps and at
--     1.5 times them;
--   - each pattern README's head-move table not feasible lit at the raised caps, computed here as 1.5 times the source
--     values (the heads' velocity and acceleration caps read from the manifests), the caps the user set (item 10);
--   - ONE RING <-> TIGHT RING (one beat) and RINGS <-> SPIRAL (two beats, the user's brief 85 item 17) not lit at the
--     raised caps once the stadium's tilt passes straight down (the user's choice, brief 85 item 16): until the regen
--     lands that limit in SeoulShowPlan, the planner checks pose with HeadLooks.tiltPastDownNeeded's requirement, or
--     the source's limit when it already reaches further;
--   - output that differs between two runs.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_heads.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseShowNames = require("../../client/EclipseShowNames")
local HeadLooks = require("../../client/Show/Coord/HeadLooks")
local Motion = require("../../client/Show/Motion")
local MovePlan = require("../../client/Show/Coord/MovePlan")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local VenueHeadLimits = require("../../client/VenueHeadLimits")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type HeadLook = CoordTypes.HeadLook
type Looks = { [string]: HeadLook }

local LOOK = CoordNames.HeadLook
local MOVE = CoordNames.Move
local HEADS: HeadLooks.Values = Kit.ShowCoord.Heads
local ECLIPSE: string = Kit.ShowVenues.eclipse.Id
local STADIUM: string = Kit.ShowVenues.hanmadang.Id
local PYLON_GROUP = SeoulShowPlan.Production.Names.Group.Pylon
-- the user's raised head caps (brief 85 item 10): 1.5 times the source's velocity and acceleration caps
local RAISE = 1.5
-- the agreement of two computed floor points or angles: float rounding, far under anything a player sees
local EPS = 1e-6
-- a landing beat for the move tests (any beat: the plan only measures back from it)
local LAND_BEAT = 64
local SECONDS_PER_MINUTE = 60

-- each pattern README's head-move table (docs/detail-notes/85-coordinated-firing/*/README.md "Head moves", the accepted
-- spec): the largest angle of each move in degrees, the beats the pattern gives it and the venue's fastest tempo
type SpecRow = { venue: string, tilt: number, pan: number, beats: number, bpm: number, from: string }
local README_ROWS: { SpecRow } = {
	{ venue = ECLIPSE, tilt = 33, pan = 0, beats = 1, bpm = 151, from = "carousel, kickwave, burst" },
	{ venue = ECLIPSE, tilt = 68, pan = 0, beats = 2.5, bpm = 151, from = "burst" },
	{ venue = ECLIPSE, tilt = 68, pan = 0, beats = 12, bpm = 151, from = "riser" },
	{ venue = STADIUM, tilt = 9, pan = 25, beats = 1, bpm = 194, from = "carousel" },
	{ venue = STADIUM, tilt = 1, pan = 35, beats = 1, bpm = 194, from = "kickwave, burst" },
	{ venue = STADIUM, tilt = 47, pan = 0, beats = 2.5, bpm = 194, from = "burst" },
	{ venue = STADIUM, tilt = 47, pan = 0, beats = 12, bpm = 194, from = "riser" },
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

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= EPS
end

local function ignore(_: string, _detail: string?) end

-- a venue's heads under its own head limits
local function manifestOf(id: string, manifest: ShowTypes.Manifest): ShowTypes.Manifest
	local limits = VenueHeadLimits.of(Kit.ShowVenues[id], ignore)
	return VenueHeadLimits.manifest(manifest, limits, ignore)
end

local eclipse = manifestOf(ECLIPSE, EclipseManifest.build(Plan, Kit))
local stadium = manifestOf(STADIUM, SeoulManifest.build(SeoulShowPlan, Kit))

-- ECLIPSE's anchors: the floor centre is the pit floor's middle; the DJ anchor the pit floor's edge nearest the DJ
-- (the floor point in front of the DJ), on the centre line
local function eclipseAnchors(): CoordTypes.Anchors
	for _, z in eclipse.zones do
		if z.id == EclipseShowNames.Zone.Pit then
			local c = z.center
			local dj = { x = c.x + z.halfExtents.x, y = c.y, z = c.z }
			return { centre = c, dj = dj, mirrorNormal = { x = 0, y = 0, z = 1 } }
		end
	end
	error("coord_heads: ECLIPSE's manifest has no pit")
end

-- the stadium's anchors: the stage centre on the floor (SeoulShowPlan's Root, plan z 0)
local function stadiumAnchors(): CoordTypes.Anchors
	local root = SeoulShowPlan.Root
	local c = { x = root.x, y = root.z, z = -root.y }
	return { centre = c, dj = c, mirrorNormal = { x = 0, y = 0, z = 1 } }
end

local E_ANCHORS, S_ANCHORS = eclipseAnchors(), stadiumAnchors()

local function planRadius(p: Vec3, c: Vec3): number
	return math.sqrt((p.x - c.x) ^ 2 + (p.z - c.z) ^ 2)
end

-- plan bearing of p from c in degrees (plan y is -z)
local function bearing(p: Vec3, c: Vec3): number
	return math.deg(math.atan2(-(p.z - c.z), p.x - c.x))
end

-- the heads as HeadSites; a stadium ring head's ring is its whole-stud radius from the stage (the rows' head rings)
local function sites(m: ShowTypes.Manifest, isStadium: boolean): { CoordTypes.HeadSite }
	local out: { CoordTypes.HeadSite } = {}
	for _, f in m.fixtures do
		local pylon = isStadium and table.find(f.tags, PYLON_GROUP) ~= nil
		local ring = if isStadium and not pylon then math.round(planRadius(f.position, S_ANCHORS.centre)) else nil
		table.insert(out, { id = f.id, pivot = f.position, ring = ring, pylon = pylon })
	end
	return out
end

local E_SITES, S_SITES = sites(eclipse, false), sites(stadium, true)

local function looksOf(venue: string, s: { CoordTypes.HeadSite }, a: CoordTypes.Anchors): Looks
	local built = HeadLooks.build(venue, s, a, HEADS)
	if not built.ok then
		error("coord_heads: " .. venue .. "'s looks didn't build: " .. built.reason)
	end
	return built.value
end

local E_LOOKS, S_LOOKS = looksOf(ECLIPSE, E_SITES, E_ANCHORS), looksOf(STADIUM, S_SITES, S_ANCHORS)

local function hasExactly(looks: Looks, names: { string }): boolean
	local n = 0
	for name, look in looks do
		n += 1
		if table.find(names, name) == nil or look.name ~= name then
			return false
		end
	end
	return n == #names
end

local function onFloor(look: HeadLook, count: number, floorY: number): boolean
	if #look.targets ~= count then
		return false
	end
	for _, t in look.targets do
		if not near(t.y, floorY) then
			return false
		end
	end
	return true
end

-- every head reaches every target of the venue's looks, posed from straight down
local function reachable(m: ShowTypes.Manifest, looks: Looks): boolean
	for _, look in looks do
		for i, f in m.fixtures do
			if HeadLooks.pose(look, i, f) == nil then
				return false
			end
		end
	end
	return true
end

-- looks ---------------------------------------------------------------------------------------------------------------

do
	local names = { LOOK.Columns, LOOK.Crown, LOOK.Spread, LOOK.Meet }
	check(hasExactly(E_LOOKS, names), "ECLIPSE has Columns, Crown, Spread and Meet, and no stadium look")
	local all = true
	for _, look in E_LOOKS do
		all = all and onFloor(look, #E_SITES, E_ANCHORS.centre.y)
	end
	check(all, "ECLIPSE: one target per head in every look, each on the floor")
	local share = HEADS[ECLIPSE].Room
	assert(share ~= nil, "coord_heads: ECLIPSE has room values")
	local c = E_ANCHORS.centre
	local ok = true
	for i, s in E_SITES do
		local col, crown, spread =
			E_LOOKS[LOOK.Columns].targets[i], E_LOOKS[LOOK.Crown].targets[i], E_LOOKS[LOOK.Spread].targets[i]
		local r = planRadius(s.pivot, c)
		ok = ok
			and near(col.x, s.pivot.x)
			and near(col.z, s.pivot.z)
			and near(planRadius(crown, c), r * (1 - share.Share))
			and near(planRadius(spread, c), r * (1 + share.Share))
			and near(bearing(crown, c), bearing(s.pivot, c))
			and near(bearing(spread, c), bearing(s.pivot, c))
		local meet = E_LOOKS[LOOK.Meet].targets[i]
		ok = ok and near(meet.x, E_ANCHORS.dj.x) and near(meet.z, E_ANCHORS.dj.z)
	end
	check(
		ok,
		"ECLIPSE: Columns straight down, Crown and Spread Share in and out on each head's bearing, Meet on the DJ"
	)
	check(reachable(eclipse, E_LOOKS), "ECLIPSE: every head reaches every look inside its limits")
end

do
	local names = { LOOK.Rings, LOOK.Spiral, LOOK.OneRing, LOOK.TightRing, LOOK.Meet }
	check(hasExactly(S_LOOKS, names), "the stadium has Rings, Spiral, OneRing, TightRing and Meet, and no ECLIPSE look")
	local all = true
	for _, look in S_LOOKS do
		all = all and onFloor(look, #S_SITES, S_ANCHORS.centre.y)
	end
	check(all, "the stadium: one target per head in every look, each on the floor")
	local v = HEADS[STADIUM].Bowl
	assert(v ~= nil, "coord_heads: the stadium has bowl values")
	local c = S_ANCHORS.centre
	-- ring ranks and pylon tiers as the rows give them: rings by radius, tiers by height
	local rings, tiers = {}, {}
	for _, s in S_SITES do
		if s.pylon then
			if table.find(tiers, s.pivot.y) == nil then
				table.insert(tiers, s.pivot.y)
			end
		elseif table.find(rings, s.ring) == nil then
			table.insert(rings, s.ring)
		end
	end
	table.sort(rings)
	table.sort(tiers)
	local function turnDiff(a: number, b: number): number
		return math.abs((a - b + 180) % 360 - 180)
	end
	-- each look: a ring head's radius and turn by its ring, a pylon head's on its own circle and tier turn
	local figures: { [string]: { radius: (number) -> number, turn: (number) -> number } } = {
		[LOOK.Rings] = {
			radius = function(j)
				return v.Rings[j]
			end,
			turn = function()
				return 0
			end,
		},
		[LOOK.Spiral] = {
			radius = function(j)
				return v.Rings[j]
			end,
			turn = function(j)
				return v.SpiralTurns[j]
			end,
		},
		[LOOK.OneRing] = {
			radius = function()
				return v.One
			end,
			turn = function(j)
				return v.OneTurns[j]
			end,
		},
		[LOOK.TightRing] = {
			radius = function()
				return v.Tight
			end,
			turn = function(j)
				return v.OneTurns[j]
			end,
		},
		[LOOK.Meet] = {
			radius = function()
				return v.Meet
			end,
			turn = function()
				return 0
			end,
		},
	}
	local ok = true
	for name, fig in figures do
		for i, s in S_SITES do
			local t = S_LOOKS[name].targets[i]
			local own = bearing(s.pivot, c)
			if s.pylon then
				local tier = table.find(tiers, s.pivot.y) :: number
				local turn = v.PylonTurn * (tier - (#tiers + 1) / 2)
				ok = ok and near(planRadius(t, c), v.Pylon) and turnDiff(bearing(t, c), own + turn) <= EPS
			else
				local j = table.find(rings, s.ring) :: number
				ok = ok and near(planRadius(t, c), fig.radius(j)) and turnDiff(bearing(t, c), own + fig.turn(j)) <= EPS
			end
		end
	end
	check(#rings == #v.Rings and #tiers > 1, "the stadium: the rows give one ring rank per Kit ring and pylon tiers")
	check(ok, "the stadium: every look one figure round the stage, ring heads by ring, pylon heads on their own circle")
	check(reachable(stadium, S_LOOKS), "the stadium: every head reaches every look inside its limits")
end

do
	local bad = function(venue: string, s: { CoordTypes.HeadSite }, values: HeadLooks.Values): boolean
		local r = HeadLooks.build(venue, s, E_ANCHORS, values)
		return not r.ok and r.reason == ShowNames.Reason.InvalidInput
	end
	local wide: HeadLooks.Values = { [ECLIPSE] = { Room = { Share = 1 } } }
	local bowl = HEADS[STADIUM].Bowl :: HeadLooks.BowlValues
	local twoRings = table.clone(bowl)
	twoRings.Rings = { bowl.Rings[1], bowl.Rings[2] }
	local noRing = table.clone(S_SITES)
	noRing[#noRing] = table.clone(noRing[#noRing])
	noRing[#noRing].ring = nil
	noRing[#noRing].pylon = false
	check(
		bad(ECLIPSE, {}, HEADS)
			and bad("", E_SITES, HEADS)
			and bad(ECLIPSE, E_SITES, wide)
			and bad(STADIUM, S_SITES, { [STADIUM] = { Bowl = twoRings } })
			and bad(STADIUM, noRing, HEADS),
		"InvalidInput: no heads, no venue values, a share out of range, a ring count off Kit, a ring head with no ring"
	)
end

-- moves ---------------------------------------------------------------------------------------------------------------

-- limits raised: velocity and acceleration times RAISE (the user's 1.5 times), ranges kept
local function raised(l: Limits): Limits
	local out = table.clone(l)
	out.panVelocity *= RAISE
	out.tiltVelocity *= RAISE
	out.panAcceleration *= RAISE
	out.tiltAcceleration *= RAISE
	return out
end

-- a head's fixture with other limits
local function withLimits(f: Fixture, l: Limits): Fixture
	local out = table.clone(f)
	out.limits = l
	return out
end

-- every head's two ends of a change and limits; nil when a head can't reach an end
type Change = { from: { RestPose }, to: { RestPose }, limits: { Limits } }
local function change(m: ShowTypes.Manifest, looks: Looks, a: string, b: string, limitsOf: (Fixture) -> Limits): Change?
	local out: Change = { from = {}, to = {}, limits = {} }
	for i, f in m.fixtures do
		local l = limitsOf(f)
		local p0, p1 = HeadLooks.ends(looks[a], looks[b], i, withLimits(f, l))
		if p0 == nil or p1 == nil then
			return nil
		end
		out.from[i], out.to[i], out.limits[i] = p0, p1, l
	end
	return out
end

-- the slowest head's need for a change by Motion directly
local function slowest(ch: Change): number
	local worst = 0
	for i, a in ch.from do
		-- in no time: a move with travel is Infeasible and carries the duration it needs
		local m = Motion.planMove(a, ch.to[i], ch.limits[i], 0)
		local need = if m.ok then m.value.duration elseif m.required ~= nil then m.required else error(m.reason)
		worst = math.max(worst, need)
	end
	return worst
end

local function sourceLimits(f: Fixture): Limits
	return f.limits :: Limits
end

local function raisedLimits(f: Fixture): Limits
	return raised(f.limits :: Limits)
end

do
	-- a lit sweep lands on its beat, and starts at its window's start
	local period = SECONDS_PER_MINUTE / README_ROWS[1].bpm
	local ch = change(eclipse, E_LOOKS, LOOK.Columns, LOOK.Crown, raisedLimits) :: Change
	local window = 2 * slowest(ch) / period
	local d = MovePlan.decide(ch.from, ch.to, ch.limits, MOVE.Sweep, window, LAND_BEAT, period)
	check(
		d.kind == MOVE.Sweep and near(d.startBeat + window, LAND_BEAT) and near(d.seconds, slowest(ch)),
		"a lit sweep that fits keeps Sweep, starts at its window's start and lands on its beat"
	)
	local g = MovePlan.decide(ch.from, ch.to, ch.limits, MOVE.Glide, window, LAND_BEAT, period)
	check(g.kind == MOVE.Glide and near(g.startBeat + window, LAND_BEAT), "a lit glide that fits keeps Glide")
	-- dark only when asked (unrelated looks) or when it can't fit
	local dark = MovePlan.decide(ch.from, ch.to, ch.limits, MOVE.Dark, window, LAND_BEAT, period)
	check(
		dark.kind == MOVE.Dark
			and near(dark.seconds, slowest(ch))
			and near(dark.startBeat + dark.seconds / period, LAND_BEAT),
		"a Dark change (unrelated looks) is dark, in the time the slowest head needs, landing on its beat"
	)
	-- Infeasible surfaced: a window shorter than the need is never squeezed
	local short = slowest(ch) / 2 / period
	local s = MovePlan.decide(ch.from, ch.to, ch.limits, MOVE.Sweep, short, LAND_BEAT, period)
	check(
		s.kind == MOVE.Dark
			and near(s.seconds, slowest(ch))
			and s.seconds > short * period
			and s.startBeat < LAND_BEAT - short,
		"an Infeasible sweep surfaces as Dark with the time it needs, starting before its window: never squeezed"
	)
	local snap = MovePlan.decide(ch.from, ch.to, ch.limits, MOVE.Snap, window, LAND_BEAT, period)
	check(snap.kind == MOVE.Snap and snap.seconds == 0 and snap.startBeat == LAND_BEAT, "a Snap makes no travel")
	local again = MovePlan.decide(ch.from, ch.to, ch.limits, MOVE.Sweep, window, LAND_BEAT, period)
	check(
		again.kind == d.kind and again.seconds == d.seconds and again.startBeat == d.startBeat,
		"MovePlan is deterministic"
	)
end

-- the README row of venue with the fewest beats for a change between looks a and b
type Spec = { m: ShowTypes.Manifest, looks: Looks, a: string, b: string, beats: number, bpm: number }
local E_BPM, S_BPM = README_ROWS[1].bpm, README_ROWS[4].bpm
-- the real looks' lit changes in the patterns (patterns.py: the crown closing, the pools spreading, the rings
-- twisting, the ring drawing in, the glide to the DJ and the fly-out from it), each with the beats it is given
local CHANGES: { Spec } = {
	{ m = eclipse, looks = E_LOOKS, a = LOOK.Columns, b = LOOK.Crown, beats = 1, bpm = E_BPM },
	{ m = eclipse, looks = E_LOOKS, a = LOOK.Columns, b = LOOK.Spread, beats = 1, bpm = E_BPM },
	{ m = eclipse, looks = E_LOOKS, a = LOOK.Columns, b = LOOK.Meet, beats = 12, bpm = E_BPM },
	{ m = eclipse, looks = E_LOOKS, a = LOOK.Meet, b = LOOK.Columns, beats = 2.5, bpm = E_BPM },
	-- the stadium's rings twist over two beats (the user, brief 85 item 17)
	{ m = stadium, looks = S_LOOKS, a = LOOK.Rings, b = LOOK.Spiral, beats = 2, bpm = S_BPM },
	{ m = stadium, looks = S_LOOKS, a = LOOK.OneRing, b = LOOK.TightRing, beats = 1, bpm = S_BPM },
	{ m = stadium, looks = S_LOOKS, a = LOOK.Rings, b = LOOK.Meet, beats = 12, bpm = S_BPM },
	{ m = stadium, looks = S_LOOKS, a = LOOK.Meet, b = LOOK.Rings, beats = 2.5, bpm = S_BPM },
}

local function decideSpec(sp: Spec, limitsOf: (Fixture) -> Limits): (boolean, CoordTypes.MoveDecision?, number)
	local ch = change(sp.m, sp.looks, sp.a, sp.b, limitsOf)
	if ch == nil then
		return false, nil, 0
	end
	local period = SECONDS_PER_MINUTE / sp.bpm
	local d = MovePlan.decide(ch.from, ch.to, ch.limits, MOVE.Sweep, sp.beats, LAND_BEAT, period)
	return true, d, slowest(ch)
end

do
	-- lit exactly when Motion's need fits the window, at both caps, on every real change
	for _, caps in { { name = "source caps", of = sourceLimits }, { name = "1.5x caps", of = raisedLimits } } do
		local ok = true
		for _, sp in CHANGES do
			local reached, d, worst = decideSpec(sp, caps.of)
			local window = sp.beats * SECONDS_PER_MINUTE / sp.bpm
			local fits = worst <= window + Motion.FIT_SLACK
			ok = ok and reached and d ~= nil and ((d.kind == MOVE.Sweep) == fits) and near(d.seconds, worst)
		end
		check(ok, "every real look change is lit exactly when its slowest head fits the window, at " .. caps.name)
	end
end

do
	-- each README's head-move table, at the raised caps (1.5 times the venue's source caps)
	local ok = true
	for _, row in README_ROWS do
		local m = if row.venue == ECLIPSE then eclipse else stadium
		local l = raised(m.fixtures[1].limits :: Limits)
		local from = { pan = 0, tilt = 0 }
		local to = { pan = math.rad(row.pan), tilt = math.rad(row.tilt) }
		local period = SECONDS_PER_MINUTE / row.bpm
		local d = MovePlan.decide({ from }, { to }, { l }, MOVE.Sweep, row.beats, LAND_BEAT, period)
		if d.kind ~= MOVE.Sweep then
			ok = false
			print(
				string.format(
					"  %s %s: %g tilt %g pan in %g beats needs %.3f s",
					row.venue,
					row.from,
					row.tilt,
					row.pan,
					row.beats,
					d.seconds
				)
			)
		end
	end
	check(ok, "every README head-move table row is a lit sweep at 1.5 times the source caps")
end

do
	-- tilt through straight down (item 16): HeadLooks' either-branch requirement over the stadium's crossing moves
	-- (every change the patterns make). The planner checks below pose with it (or the source's limit where deeper)
	-- only to plan the through-nadir moves; the source limit's own check against the requirement is the regen's
	local depth = HeadLooks.tiltPastDownNeeded(S_LOOKS[LOOK.OneRing], S_LOOKS[LOOK.TightRing], S_SITES)
	local deepest = 0
	for _, sp in CHANGES do
		if sp.m == stadium then
			local need = HeadLooks.tiltPastDownNeeded(S_LOOKS[sp.a], S_LOOKS[sp.b], S_SITES)
			print(string.format("  %s <-> %s crosses straight down by %.2f degrees", sp.a, sp.b, math.deg(need)))
			deepest = math.max(deepest, need)
		end
	end
	check(
		depth > 0
			and HeadLooks.tiltPastDownNeeded(S_LOOKS[LOOK.Rings], S_LOOKS[LOOK.Rings], S_SITES) == 0
			and HeadLooks.tiltPastDownNeeded(E_LOOKS[LOOK.Columns], E_LOOKS[LOOK.Crown], E_SITES) == 0,
		"the tilt past straight down a move needs: positive where pools cross under their heads, 0 where none does"
	)
	local function through(f: Fixture): Limits
		local l = raised(f.limits :: Limits)
		l.tiltMin = math.min(l.tiltMin, -math.pi / 2 - deepest)
		return l
	end
	print(string.format("  the stadium's tilt passes straight down by %.2f degrees", math.deg(deepest)))
	for _, k in { 5, 6 } do
		local spec = CHANGES[k]
		local reached, d, worst = decideSpec(spec, through)
		print(string.format("  %s <-> %s in %g beats needs %.3f s", spec.a, spec.b, spec.beats, worst))
		check(
			reached and d ~= nil and d.kind == MOVE.Sweep,
			string.format(
				"the stadium's %s <-> %s in %g beats is a lit sweep at 1.5x caps, tilt through straight down",
				spec.a,
				spec.b,
				spec.beats
			)
		)
	end
end

do
	local a = HeadLooks.build(STADIUM, S_SITES, S_ANCHORS, HEADS)
	local b = HeadLooks.build(STADIUM, S_SITES, S_ANCHORS, HEADS)
	local same = a.ok and b.ok
	if a.ok and b.ok then
		for name, look in a.value do
			for i, t in look.targets do
				local u = b.value[name].targets[i]
				same = same and t.x == u.x and t.y == u.y and t.z == u.z
			end
		end
	end
	check(same, "HeadLooks is deterministic")
end

print(string.format("coord_heads: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("coord_heads: %d failed", failed))
end
