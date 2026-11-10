--!strict
-- The laser shape tests' shared cases and measure (brief 51 slice 3): each venue's rig laid out for the shape fields,
-- with every emitter's aim span, and a sweep of frames over a shape's length, its beats, both turn speeds, both
-- energies and every meeting point. Not a suite: studio/club/tests/show/laser_fan_moves.luau, laser_group_shapes.luau
-- and laser_venue_shapes.luau require it.
-- The cases:
--   stadium today    -- the real SeoulShowPlan's laser rows (today's 72, Towers, the only live set), the fixture's anchors
--                    -- (the plan emits none yet), Kit's Rig; spans from today's scan (VenueBeams.laserScan)
--   stadium built    -- the same and the fixture's Centre and Edge rows, every set live (their rebuild), spans from
--                    -- Rig.Aims for the new sets
--   ECLIPSE today    -- the stacks (Plan.CLUB_LASERS), the only live set, and the fixture's anchors
--   ECLIPSE built    -- the stacks and the fixture's booth and wall sets, every set live
-- ECLIPSE's emitters are built here from the plan's tuples until RigRows has ECLIPSE's adapter (b1): a stack's lens at
-- Kit's Rig stacks set's Lens (where Build places it) facing the floor's centre; a partner the same set's emitter nearest the mirror image (Kit's Across rule); clusters the set, or a wall's
-- face.
local Fixture = require("./laserrig")
local LaserAimWorld = require("../../../client/Show/Laser/LaserAimWorld")
local LaserHeadroom = require("../../../client/Show/Laser/LaserHeadroom")
local LaserField = require("../../../client/Show/Laser/LaserField")
local LaserScan = require("../../../client/LaserScan")
local RigRows = require("../../../client/RigRows")
local RigTypes = require("../../../client/RigTypes")
local SeoulPlan = require("../../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local VenueBeams = require("../../../client/VenueBeams")

type Emitter = RigTypes.Emitter
type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Span = LaserAimWorld.Span

export type Case = {
	name: string,
	today: boolean,
	build: () -> Layout,
	spans: { Span? },
	openSpans: { Span? },
	warnings: { string },
}
export type Stats = {
	frames: number,
	lit: number,
	nonFinite: number,
	breaks: number,
	sampledBreaks: number,
	clamps: number,
	clampedIds: { [string]: boolean },
	classes: { [string]: { lit: number, clamps: number, open: number } },
	overFan: number,
	unthreaded: number,
	-- lit beams whose target is behind their laser (item 93: each laser draws the part of a shape it faces)
	behind: number,
}
export type Evaluate = (shape: string, layout: Layout, frame: Frame, members: { number }?) -> boolean

local TUPLE = RigTypes.TUPLE
-- the samples along a beam the independent clearance check takes, and its slack for rounding (studs)
local SAMPLES = 32
local SAMPLE_EPS = 1e-6
-- a mirror or meeting point's tolerance as a share of the venue's halo radius: floating-point rounding, far under a
-- beam's width
local MIRROR_SHARE = 1e-9
-- the sweep's last bar position before a shape's end (Shapes.frames)
local FRAME_END = 0.01
-- a name no level draws
local NOT_A_SHAPE = "not_a_shape"

local Shapes = {}

-- the spans with today's stadium classes' low opened to straight down: the reading in which a beam ends at its target
-- and LaserHeadroom alone keeps it off the crowd, so the scan's lowest (a beam running on to its first hit) no longer
-- binds. Today's classes are those whose span comes from the scan (no Rig.Aims window, or one without a Low); the new
-- sets' windows (Rig.Aims, with a Low) stand as they are
function Shapes.openLow(emitters: { Emitter }, spans: { Span? }, rig: RigTypes.KitRig): { Span? }
	local out: { Span? } = {}
	for i, e in emitters do
		local s = spans[i]
		local w = rig.Aims[e.aim]
		if s ~= nil and (w == nil or w.Low == nil) then
			out[i] = { centre = s.centre, pan = s.pan, low = -math.pi / 2, high = s.high }
		else
			out[i] = s
		end
	end
	return out
end

-- a rig whose every set is live: the new sets at their rebuild
local function allLive(rig: RigTypes.KitRig): RigTypes.KitRig
	local sets: { [string]: RigTypes.KitSet } = {}
	for name, set in rig.Sets do
		local copy = table.clone(set)
		copy.Live = true
		sets[name] = copy
	end
	local out = table.clone(rig)
	out.Sets = sets
	return out
end

local function stadiumCases(Kit: any, warn: (string, string?) -> ()): { Case }
	local names: RigTypes.KitNames = Kit.LaserRigNames
	local rig: RigTypes.KitRig = Kit.ShowVenues.hanmadang.Rig
	local P = SeoulPlan.Production
	local anchors = RigRows.stadiumAnchors(Fixture.Stadium.Anchors :: RigTypes.StadiumAnchors)
	local scan: LaserAimWorld.Scan = {
		classes = VenueBeams.laserScan(VenueBeams.of(Kit.ShowVenues.hanmadang, warn)) :: LaserScan.Classes,
		names = P.Names.LaserAim,
		centre = { x = P.Spots.Floor.Centre.x, y = P.Spots.Floor.Centre.y },
		wallR = P.LaserWall.R,
		wallZ = P.LaserWall.Z,
	}
	local today = RigRows.stadium(P, rig, names, warn)
	local production: RigTypes.StadiumProduction = { Names = Fixture.Stadium.Names, Fixtures = table.clone(P.Fixtures) }
	for _, row in Fixture.Stadium.Fixtures do
		table.insert(production.Fixtures, row :: RigTypes.PlanRow)
	end
	local built = RigRows.stadium(production, rig, names, warn)
	local builtRig = allLive(rig)
	local tuning = Kit.LaserEngine.Shapes
	local function case(name: string, isToday: boolean, emitters: { Emitter }, r: RigTypes.KitRig): Case
		local spans = LaserAimWorld.spans(emitters, r, scan, warn)
		local warnings: { string } = {}
		local function w(reason: string, detail: string?)
			table.insert(warnings, if detail ~= nil then reason .. " " .. detail else reason)
		end
		return {
			name = name,
			today = isToday,
			build = function(): Layout
				return LaserField.layout(emitters, anchors, r, names, tuning, w)
			end,
			spans = spans,
			openSpans = Shapes.openLow(emitters, spans, r),
			warnings = warnings,
		}
	end
	return { case("stadium today", true, today, rig), case("stadium built", false, built, builtRig) }
end

-- ECLIPSE's emitters from the plan's tuples (the header)
local function eclipseEmitters(Kit: any, Plan: any): { Emitter }
	local names: RigTypes.KitNames = Kit.LaserRigNames
	local rig: RigTypes.KitRig = Kit.ShowVenues.eclipse.Rig
	local plan = Fixture.Eclipse :: RigTypes.EclipsePlan
	local floor = plan.CLUB_LASER_FLOOR :: { number }
	local out: { Emitter } = {}
	local function add(set: string, cluster: string, k: number, x: number, y: number, z: number, yaw: number)
		local s = rig.Sets[set]
		table.insert(out, {
			id = `{set}{k}`,
			set = set,
			cluster = cluster,
			position = { x = x, y = y, z = z },
			yaw = yaw,
			tilt = 0,
			aim = s.Aim :: string,
			beams = s.Beams,
			partner = nil,
			stage = s.Stage,
		})
	end
	local lens = rig.Sets[names.Set.Stacks].Lens
	assert(lens ~= nil, "lasershapes: Kit's ECLIPSE Rig has no stacks Lens")
	for k, t in Plan.CLUB_LASERS do
		local x, y = t[TUPLE.X], t[TUPLE.Y]
		local yaw = math.atan2(floor[TUPLE.Y] - y, floor[TUPLE.X] - x)
		add(names.Set.Stacks, names.Set.Stacks, k, x, y, lens, yaw)
	end
	for k, t in plan.CLUB_LASERS_BOOTH :: { { number } } do
		add(names.Set.Booth, names.Set.Booth, k, t[TUPLE.X], t[TUPLE.Y], t[TUPLE.Z], math.rad(t[TUPLE.Yaw]))
	end
	for k, t in plan.CLUB_LASERS_WALL :: { { number } } do
		local cluster = `{names.Set.Walls}{t[TUPLE.Face]}`
		add(names.Set.Walls, cluster, k, t[TUPLE.X], t[TUPLE.Y], t[TUPLE.Z], math.rad(t[TUPLE.Yaw]))
	end
	return out
end

-- partners by Kit's Across rule: the same set's emitter nearest the mirror image across the stage's axis
local function pairAcross(emitters: { Emitter }, anchors: RigTypes.Anchors)
	local c, s = anchors.floorCentre, anchors.stage
	local ax, ay = s.x - c.x, s.y - c.y
	local len = math.sqrt(ax * ax + ay * ay)
	ax, ay = ax / len, ay / len
	for _, e in emitters do
		local dx, dy = e.position.x - c.x, e.position.y - c.y
		local along = dx * ax + dy * ay
		local mx, my = c.x + 2 * along * ax - dx, c.y + 2 * along * ay - dy
		local best, bestD = nil :: Emitter?, math.huge
		for _, f in emitters do
			if f ~= e and f.set == e.set then
				local d = (f.position.x - mx) ^ 2 + (f.position.y - my) ^ 2
				if d < bestD then
					best, bestD = f, d
				end
			end
		end
		e.partner = if best ~= nil then best.id else nil
	end
end

local function eclipseCases(Kit: any, Plan: any, warn: (string, string?) -> ()): { Case }
	local names: RigTypes.KitNames = Kit.LaserRigNames
	local rig: RigTypes.KitRig = Kit.ShowVenues.eclipse.Rig
	local anchors = RigRows.eclipseAnchors(Fixture.Eclipse :: RigTypes.EclipsePlan, warn) :: RigTypes.Anchors
	local all = eclipseEmitters(Kit, Plan)
	pairAcross(all, anchors)
	local builtRig = allLive(rig)
	local tuning = Kit.LaserEngine.Shapes
	local function case(name: string, isToday: boolean, r: RigTypes.KitRig): Case
		local spans = LaserAimWorld.spans(all, r, nil, warn)
		local warnings: { string } = {}
		local function w(reason: string, detail: string?)
			table.insert(warnings, if detail ~= nil then reason .. " " .. detail else reason)
		end
		return {
			name = name,
			today = isToday,
			build = function(): Layout
				return LaserField.layout(all, anchors, r, names, tuning, w)
			end,
			spans = spans,
			openSpans = spans,
			warnings = warnings,
		}
	end
	return { case("ECLIPSE today", true, rig), case("ECLIPSE built", false, builtRig) }
end

function Shapes.cases(Kit: any, Plan: any, warn: (string, string?) -> ()): { Case }
	local out = stadiumCases(Kit, warn)
	for _, c in eclipseCases(Kit, Plan, warn) do
		table.insert(out, c)
	end
	return out
end

-- the frames a shape is sampled at: through its length and its bars' beats, at both turn speeds and energies, and at
-- every meeting point (LaserField.meetPoint's hops)
function Shapes.frames(Kit: any, layout: Layout): { Frame }
	local tuning = Kit.LaserEngine.Shapes
	local score = Kit.LaserEngine.Score
	local barBeats = Kit.LaserEngine.Sections.BarBeats
	local length = score.ShapeBars.Default
	local out: { Frame } = {}
	for hop = 0, tuning.Meet.Spots + 1 do
		local x, y, z = LaserField.meetPoint(layout.anchors, tuning, hop)
		for _, bar in { 0, 0.37, 1.5, length - FRAME_END } do
			for _, beat in { 0, 0.1, 1.6, barBeats - 0.2 } do
				for _, turnBars in { tuning.TurnBars.Drop, tuning.TurnBars.Calm } do
					for _, energy in { 0, 1 } do
						table.insert(out, {
							bar = bar,
							length = length,
							beat = beat,
							barBeats = barBeats,
							turnBars = turnBars,
							chaseStep = score.ChaseStep.Fast,
							meet = { x = x, y = y, z = z },
							energy = energy,
						})
					end
				end
			end
		end
	end
	return out
end

local function finite(v: number): boolean
	return v == v and v ~= math.huge and v ~= -math.huge
end

-- an independent check of the clearance rule (LaserHeadroom's header), by sampling the beam rather than through its
-- closed form: over the crowd's floor at or over the plane (a stage lens once its beam has risen to it) and under Under,
-- a target in the stands OverFloor over the terrace, a beam that isn't a roof beam ending under the ring rig
local function sampledBreak(layout: Layout, e: Emitter, b: LaserField.Beam, roof: boolean): boolean
	local bd, p = layout.bounds, e.position
	local risen = not e.stage or p.z >= bd.low
	for s = 0, SAMPLES do
		local t = s / SAMPLES
		local x, y, z = p.x + t * (b.x - p.x), p.y + t * (b.y - p.y), p.z + t * (b.z - p.z)
		risen = risen or z >= bd.low
		if ((x - bd.cx) / bd.rx) ^ 2 + ((y - bd.cy) / bd.ry) ^ 2 <= 1 then
			local high = bd.high
			if (risen and z < bd.low - SAMPLE_EPS) or (high ~= nil and z > high + SAMPLE_EPS) then
				return true
			end
		end
	end
	local stands = bd.stands
	local r = math.sqrt((b.x - bd.cx) ^ 2 + (b.y - bd.cy) ^ 2)
	if stands ~= nil and r >= stands.innerR and r <= stands.outerR then
		local terrace = stands.zMin
			+ (r - stands.innerR) / (stands.outerR - stands.innerR) * (stands.zMax - stands.zMin)
		if b.z < terrace + bd.over - SAMPLE_EPS then
			return true
		end
	end
	local rigLow = bd.rigLow
	return not roof and rigLow ~= nil and b.z > rigLow + SAMPLE_EPS
end

local function tally(stats: Stats, class: string, clamped: boolean, open: boolean)
	local c = stats.classes[class]
	if c == nil then
		c = { lit = 0, clamps = 0, open = 0 }
		stats.classes[class] = c
	end
	c.lit += 1
	c.clamps += if clamped then 1 else 0
	c.open += if open then 1 else 0
end

-- whether a target is out of an emitter's span (no span: out)
local function clampedBy(span: Span?, p: RigTypes.Point, b: LaserField.Beam): boolean
	if span == nil then
		return true
	end
	local _, _, clamped = LaserAimWorld.solve(span, p, b.x, b.y, b.z)
	return clamped
end

-- one frame's beams into the stats
local function measure(stats: Stats, layout: Layout, case: Case, fanBeams: number, roof: boolean)
	for i, beams in layout.beams do
		local e = layout.emitters[i]
		local lit = 0
		for _, b in beams do
			if not (finite(b.x) and finite(b.y) and finite(b.z)) then
				stats.nonFinite += 1
			elseif b.lit then
				lit += 1
				local p = e.position
				local isRoof = roof and b.z > p.z and LaserHeadroom.threads(layout.bounds, p, b.x, b.y, b.z)
				if not LaserHeadroom.holds(layout.bounds, p, b.x, b.y, b.z, e.stage, isRoof) then
					stats.breaks += 1
				end
				if sampledBreak(layout, e, b, isRoof) then
					stats.sampledBreaks += 1
				end
				if roof and not isRoof then
					stats.unthreaded += 1
				end
				if not LaserField.ahead(layout, i, b.x, b.y) then
					stats.behind += 1
				end
				local clamped = clampedBy(case.spans[i], p, b)
				if clamped then
					stats.clamps += 1
					stats.clampedIds[e.id] = true
				end
				tally(stats, e.aim, clamped, clampedBy(case.openSpans[i], p, b))
			end
		end
		stats.lit += lit
		if lit > fanBeams then
			stats.overFan += 1
		end
	end
end

-- a shape over every frame of a case, from a fresh layout
function Shapes.run(Kit: any, evaluate: Evaluate, shape: string, case: Case, roof: boolean): Stats
	local layout = case.build()
	local stats: Stats = {
		frames = 0,
		lit = 0,
		nonFinite = 0,
		breaks = 0,
		sampledBreaks = 0,
		clamps = 0,
		clampedIds = {},
		classes = {},
		overFan = 0,
		unthreaded = 0,
		behind = 0,
	}
	for _, frame in Shapes.frames(Kit, layout) do
		LaserField.clear(layout)
		evaluate(shape, layout, frame, nil)
		stats.frames += 1
		measure(stats, layout, case, Kit.LaserEngine.Shapes.FanBeams, roof)
	end
	return stats
end

-- the aim classes with no clamp, sorted
function Shapes.clean(stats: Stats, open: boolean): { string }
	local out: { string } = {}
	for class, c in stats.classes do
		if (if open then c.open else c.clamps) == 0 then
			table.insert(out, class)
		end
	end
	table.sort(out)
	return out
end

-- one line of the clamp matrix: each aim class's share of lit beams clamped, under the class windows as they stand and
-- with today's classes' low opened
function Shapes.matrix(stats: Stats): string
	local parts: { string } = {}
	for class, c in stats.classes do
		table.insert(parts, string.format("%s %d%%/%d%%", class, 100 * c.clamps // c.lit, 100 * c.open // c.lit))
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

-- whether two layouts hold the same beams exactly
function Shapes.same(a: Layout, b: Layout): boolean
	for i, beams in a.beams do
		for k, x in beams do
			local y = b.beams[i][k]
			if x.x ~= y.x or x.y ~= y.y or x.z ~= y.z or x.lit ~= y.lit or x.hit ~= y.hit then
				return false
			end
		end
	end
	return true
end

-- the largest distance from a partner's beam to the mirror image of its primary's, over the lit pairs
function Shapes.mirrorError(layout: Layout): number
	local worst = 0
	for i, j in layout.partner do
		if layout.primary[i] and layout.member[i] and layout.member[j] then
			local n = #layout.beams[i]
			for k, b in layout.beams[i] do
				local o = layout.beams[j][LaserField.mirrorBeam(layout, k, n)]
				if b.lit or o.lit then
					local mx, my, mz = LaserField.mirrorPoint(layout, b.x, b.y, b.z)
					local d = math.sqrt((o.x - mx) ^ 2 + (o.y - my) ^ 2 + (o.z - mz) ^ 2)
					worst = math.max(worst, if b.lit == o.lit then d else math.huge)
				end
			end
		end
	end
	return worst
end

-- the sources' requires of a random source (KeyedRandom, math.random, Random): the laser path draws none (item 66)
function Shapes.randomRequires(src: string): { string }
	local found: { string } = {}
	for _, pattern in { "KeyedRandom", "math%.random", "Random%.new" } do
		if string.find(src, pattern) ~= nil then
			table.insert(found, pattern)
		end
	end
	return found
end

export type Check = (ok: boolean, what: string) -> ()
export type Level = {
	label: string,
	evaluate: Evaluate,
	shapes: { string },
	mirrored: { [string]: true },
	roof: { [string]: true },
	-- a convergence shape's meeting point in a layout at a frame, for the shapes that meet at one point
	meets: { [string]: (layout: Layout, frame: Frame) -> RigTypes.Point },
	-- the module's own source, for the random-source scan
	source: string,
}

-- the frames a determinism or mirror check takes: every fourth of the sweep
local function some(frames: { Frame }): { Frame }
	local out: { Frame } = {}
	for k = 1, #frames, 4 do
		table.insert(out, frames[k])
	end
	return out
end

-- every beam's clearance, finiteness and fan count, per case, failing shapes named; the reach matrix printed
local function safety(Kit: any, level: Level, cases: { Case }, check: Check): { [string]: { [string]: Stats } }
	local all: { [string]: { [string]: Stats } } = {}
	for _, case in cases do
		local bad: { [string]: { string } } = { finite = {}, closed = {}, sampled = {}, fan = {}, behind = {} }
		all[case.name] = {}
		for _, shape in level.shapes do
			local s = Shapes.run(Kit, level.evaluate, shape, case, level.roof[shape] == true)
			all[case.name][shape] = s
			local counts = {
				finite = s.nonFinite,
				closed = s.breaks,
				sampled = s.sampledBreaks,
				fan = s.overFan,
				behind = s.behind,
			}
			for key, n in counts do
				if n > 0 then
					table.insert(bad[key], shape)
				end
			end
			print(
				`INFO reach {case.name} {shape}: {Shapes.matrix(s)}`
					.. if s.unthreaded > 0 then ` (roof beams under the rig: {s.unthreaded} of {s.lit})` else ""
			)
		end
		local function named(list: { string }): string
			return if #list == 0 then "" else " (" .. table.concat(list, ", ") .. ")"
		end
		check(#bad.finite == 0, `{level.label}, {case.name}: every beam's target is finite{named(bad.finite)}`)
		check(
			#bad.closed == 0,
			`{level.label}, {case.name}: every lit beam keeps the clearance rule{named(bad.closed)}`
		)
		check(
			#bad.sampled == 0,
			`{level.label}, {case.name}: sampled along its length, every lit beam keeps the clearance{named(bad.sampled)}`
		)
		check(#bad.fan == 0, `{level.label}, {case.name}: no emitter lights more than a fan's beams{named(bad.fan)}`)
		check(
			#bad.behind == 0,
			`{level.label}, {case.name}: no lit beam's target is behind its laser (item 93){named(bad.behind)}`
		)
	end
	return all
end

-- same inputs, same beams; a mirrored shape's partners the mirror images of their primaries
local function symmetry(Kit: any, level: Level, cases: { Case }, check: Check)
	for _, case in cases do
		local a, b = case.build(), case.build()
		local frames = some(Shapes.frames(Kit, a))
		local same, mirrorBad = true, {}
		local tolerance = MIRROR_SHARE * math.max(a.anchors.halo.rx, a.anchors.halo.ry)
		for _, shape in level.shapes do
			local worst = 0
			for _, frame in frames do
				LaserField.clear(a)
				LaserField.clear(b)
				level.evaluate(shape, a, frame, nil)
				level.evaluate(shape, b, frame, nil)
				same = same and Shapes.same(a, b)
				if level.mirrored[shape] then
					worst = math.max(worst, Shapes.mirrorError(a))
				end
			end
			if worst > tolerance then
				table.insert(mirrorBad, shape)
			end
		end
		check(same, `{level.label}, {case.name}: the same frame on two layouts draws the same beams`)
		check(
			#mirrorBad == 0,
			`{level.label}, {case.name}: every mirrored shape's partner beams are the mirror images of their primaries'`
				.. if #mirrorBad > 0 then " (" .. table.concat(mirrorBad, ", ") .. ")" else ""
		)
	end
end

-- the convergence shapes meet at their point at the shape's end, every lit beam within the rounding of the venue's size
local function convergence(Kit: any, level: Level, cases: { Case }, check: Check)
	for shape, meet in level.meets do
		local worst, ok = 0, true
		for _, case in cases do
			local layout = case.build()
			local tolerance = MIRROR_SHARE * math.max(layout.anchors.halo.rx, layout.anchors.halo.ry)
			for _, frame in Shapes.frames(Kit, layout) do
				if frame.bar == frame.length - FRAME_END or frame.bar == 0 then
					local closed = table.clone(frame)
					closed.bar = closed.length
					LaserField.clear(layout)
					level.evaluate(shape, layout, closed, nil)
					local point = meet(layout, closed)
					for _, beams in layout.beams do
						for _, beam in beams do
							if beam.lit then
								local d =
									math.sqrt((beam.x - point.x) ^ 2 + (beam.y - point.y) ^ 2 + (beam.z - point.z) ^ 2)
								worst = math.max(worst, d)
								ok = ok and d <= tolerance
							end
						end
					end
				end
			end
		end
		check(ok, `{level.label}: {shape} meets at its point at the shape's end in every venue (worst {worst} studs)`)
	end
end

function Shapes.levelSuite(Kit: any, Plan: any, level: Level, check: Check): { [string]: { [string]: Stats } }
	local cases = Shapes.cases(Kit, Plan, function(reason: string, detail: string?)
		print(`INFO warned: {reason} {detail or ""}`)
	end)
	local stats = safety(Kit, level, cases, check)
	symmetry(Kit, level, cases, check)
	convergence(Kit, level, cases, check)
	local found = Shapes.randomRequires(level.source)
	check(#found == 0, `{level.label}: the module names no random source {table.concat(found, ", ")}`)
	local layout = cases[1].build()
	local frame = Shapes.frames(Kit, layout)[1]
	local before = layout.beams[1][1].x
	local drew = level.evaluate(NOT_A_SHAPE, layout, frame, nil)
	check(
		not drew and layout.beams[1][1].x == before,
		`{level.label}: a shape it doesn't draw returns false, untouched`
	)
	return stats
end

-- the shapes with an aim class clear of every clamp in a case, under the windows as they stand or with today's low open
function Shapes.throwable(stats: { [string]: Stats }, open: boolean): { string }
	local out: { string } = {}
	for shape, s in stats do
		if #Shapes.clean(s, open) > 0 then
			table.insert(out, shape)
		end
	end
	table.sort(out)
	return out
end

return Shapes
