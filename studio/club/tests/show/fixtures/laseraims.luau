--!strict
-- The laser aim windows, derived (brief 51 items 69, 79, 83, 89, 93 and 94): the stadium's classes, and ECLIPSE's
-- Booth, Sheet and Stack classes (brief 55 items 5 and 12). Not a suite: studio/club/tests/show/laser_aim_windows.luau
-- calls it and asserts Kit's windows equal what it returns. Its root finding and plan geometry are
-- studio/club/tests/show/fixtures/laseraimgeom.luau's.
--
-- The layout is the venue's whole live rig, as the runtime lays it out (LaserPlan.rig: one layout of every live set),
-- so the group order, the neighbour pairs, the cage's sides, the mirror pairs and the core are the runtime's. A stage
-- set's lenses (Emitter.stage: the stadium's deck) draw every shape with the rest but get no window here: their Low and
-- High are their set's own rule (laser_aim_windows prints them pending).
--
-- Pan: LaserField.ahead admits a target when it is not behind the line through the lens square to its facing, the front
-- half (item 93), so every class pans a quarter turn either side of its facing (LaserField.facingOf).
--
-- Low (item 69's clearance, brief 55 item 25): a beam may end on the wall face (the stands band's inner radius) at or
-- over the clearance plane, so the steepest dip a lens may take is the one that meets the plane at the nearest wall-face
-- point inside its front half: a ray's run from a lens inside the face is least along its outward radial and grows as
-- it turns from it, so the nearest point lies along the front half's edge nearest that radial (square to the radial,
-- sqrt(innerR^2 - r^2), for a lens facing the centre), or on the radial itself when it lies in the front half. Each
-- lens keeps its own (Kit's LowRule Clearance, worked out at span build time by LaserAimWorld.clearanceLow); the
-- class's most restrictive is reported.
-- A venue without stands (ECLIPSE) has the crowd's floor as the halo's ellipse (LaserHeadroom's rule) and no wall face
-- past it: the run is to the ellipse's farthest point inside the lens's front half (a stationary point of the squared
-- distance round the ellipse, or where the ellipse crosses the front half's edge), the stationary points the roots of a
-- trigonometric polynomial (below).
--
-- High: the exact maximum, over every ready shape on the menu (LaserNames.LevelOf less the shapes LaserDraw.isReady
-- refuses, and the venue sweep: every live laser is a member of every shape, LaserPlan), every meeting point
-- (LaserField.meetPoint's hops at the layout's meetZ) and every moment of a shape, of the elevation from a lens to a
-- lit beam's target as the engine writes it (LaserDraw.draw: the facing rule, LaserHeadroom's fit, mirrored pairs; a
-- pair is always drawn together, as LaserPlan's units keep it). For
-- each shape the moments where the elevation can peak are worked out from its field, then the engine draws exactly those
-- moments and the lit beams are measured; no moment is sampled. The fit moves only a target's height, and on today's rig
-- the one bound it applies to a lens under the ring rig is the cap at the rig's underside (rigLow): every windowed
-- lens stands over the plane (asserted), and a target the terraces lift has the lower elevation the terrace guard below
-- bounds. In a venue with Clearance.Under (ECLIPSE: no ring rig) every lens stands at or over the plane (asserted), so
-- the fit's lift to the plane leaves a beam at most level (the level guard below), and its cap at Under, which hangs on where the beam's
-- stretch over the floor ends, is checked instead of solved: the same moments are drawn on the venue with no Under
-- (input.uncapped), where nothing lowers a beam, and every shape's maximum there must stand at or under the class's
-- measured maximum. Then nothing the cap lowers can pass it, and the class's maximum is exact; a class where some shape's
-- uncapped maximum passes it isn't, and is returned with that shape (Window.inexact), not as a window to assert. So:
--   fan moves       -- a fan beam's target sits at its own pitch at the meeting point's distance: its elevation is that
--                   -- pitch, or capped, atan2(rigLow - lens, distance * cos(pitch)); both rise with the pitch. The peaks
--                   -- are the moves' highest pitch offsets (energy 1, the cone open, each beam's sine at its top) and,
--                   -- for the chase moves, each chase step
--   affine shapes   -- converge (open: the meeting disc's nearest and farthest points are on its rim), sheet, cage and
--                   -- tunnel: each beam's target runs T0 + T1 cos(turn) + T2 sin(turn), read off the engine at four
--                   -- turns on a layout with no fit bounds and checked at a fifth. The peaks are the roots of the
--                   -- elevation's derivative (a trigonometric polynomial of degree 3 under the cap, degree 2 over it,
--                   -- each turned into a polynomial in tan(turn / 2) and solved by isolating its real roots), the
--                   -- turns where the target meets the cap or the line square to the laser's facing, and the half turn
--   arc shapes      -- joined fan, X and the venue sweep: each beam's target runs round a circle in plan at one height,
--                   -- its angle the centre's plus the swing times sin(turn) (energy 1: the widest swing). The peaks are
--                   -- the arc's ends, the circle's nearest and farthest points to the lens and the facing line's
--                   -- crossings. The venue sweep on an oval halo (ECLIPSE's) runs round the halo's ellipse instead: the
--                   -- same, read in plan with y scaled by the halo's rx / ry, where the ellipse is a circle, and its
--                   -- nearest and farthest points to the lens the ellipse's stationary points
--   fixed shapes    -- crossfire, the star, the ceiling and grid ceiling at the top of their bob, the halo at every
--                   -- place of its wave, the columns at every count of their turns, the group chase at every step
--   step shapes     -- the chase shapes (LaserChaseShapes): each lit beam's target is its laser's own, fixed at a
--                   -- meeting point, and the shape only picks which lasers and beams light step by step; every beam
--                   -- it ever lights is lit at the middle of one step of its cycle (LaserChaseShapes.cycle), so those
--                   -- steps are drawn
--   room shapes     -- beat snaps: every beat of two rounds of its poses (each pose a still, the star's drawers by
--                   -- round); the pinwheel: every beat of its Steps (the wheel still between beats); the strobe lattice:
--                   -- the grid ceiling's bob at its foot and top, in a flash. Shockwave and wipe are line shapes: each
--                   -- beam's plan target runs a straight line at the clearance plane over the motion (the shockwave's
--                   -- OpenBeats, the wipe's bar), so with the lens over the plane its elevation peaks at the line's
--                   -- ends or where the line crosses square to the laser's facing (where it stops being lit)
--   bounded shapes  -- the light walls and the roof shapes (sunburst, vortex): an upper bound from the highest their
--                   -- targets can stand (rigLow, else Under) and the nearest they can stand in plan; derive fails if a
--                   -- bound reaches the class's maximum, so a bounded shape never binds. The light walls' targets stand
--                   -- on the wall face (the stands band's inner circle, else the halo's ellipse) on the lens's own arc,
--                   -- half a turn round from it and drifting Fan.Drift either way, or on its partner's arc mirrored:
--                   -- the nearest is an arc's end or a stationary point on it. The roof shapes' stand on a gap window's
--                   -- middle circle, else the halo's ellipse or its mirror image
-- Further upper bounds, each asserted under its class's maximum: a lens over rigLow (today's ring lenses) has every
-- non-roof target under it; the terrace guard (a target the stands band lifts stands OverFloor over the terrace, which
-- rises evenly across the band, and lights only in front of its lens: the exact highest elevation over that slope in
-- front of the lens, LaserAimGeom.slopeMax); the level guard (with Under: a beam the fit lifts to the plane is at most
-- level).
--
-- API:
--   LaserAims.derive(input) -> { [string]: Window }   each class's window, by aim class, for every class among the
--                                                     input's live emitters but a stage set's
-- Window: pan, high (degrees), lenses (each live lens's Low by its id, degrees), and for the report low and lowId (the
-- class's most restrictive lens's Low and the lens), highShape, highId and highHop (what binds High: the shape's key
-- (LaserDraw.key), the lens and the meeting point's hop), shapes (each shape's maximum by its key, and whether it is the
-- engine's measure or a bound), and inexact (nil for an exact High; else the shape whose uncapped maximum passes it, and
-- that maximum: the High lies between high and that value).
-- Pure: no Roblox API; Kit's values come in through the layouts. Allocation: derive builds its records.
local LaserAimGeom = require("./laseraimgeom")
local LaserChaseShapes = require("../../../client/Show/Laser/LaserChaseShapes")
local LaserDraw = require("../../../client/Show/Laser/LaserDraw")
local LaserField = require("../../../client/Show/Laser/LaserField")
local LaserNames = require("../../../client/Show/Laser/LaserNames")
local LaserSnapShapes = require("../../../client/Show/Laser/LaserSnapShapes")
local RigTypes = require("../../../client/RigTypes")

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Point = RigTypes.Point

export type Input = {
	-- the venue's layout as the engine builds it (LaserField.layout)
	layout: Layout,
	-- the same emitters on the same anchors without the stands and the ring rig, and with the plane at minus infinity:
	-- LaserHeadroom's fit moves nothing, so each target is the field's own
	raw: Layout,
	-- the beats in a bar (Kit.LaserEngine.Sections.BarBeats)
	barBeats: number,
	-- the same emitters on the same anchors with no Clearance.Under: required where the layout's clearance has an Under
	uncapped: Layout?,
}
export type ShapeMax = { value: number, id: string, hop: number, bound: boolean }
export type Inexact = { shape: string, value: number }
export type Window = {
	pan: number,
	low: number,
	high: number,
	lowId: string,
	lenses: { [string]: number },
	highShape: string,
	highId: string,
	highHop: number,
	shapes: { [string]: ShapeMax },
	inexact: Inexact?,
}

local SHAPE = LaserNames.Shape
local LEVEL = LaserNames.Level
local TURN = 2 * math.pi
-- studs: a probed target off the trajectory its shape's field gives by more than float rounding
local TRAJ_EPS = 1e-6
-- degrees: an uncapped maximum over the measured one by no more than float rounding is the same beam
local ANGLE_EPS = 1e-9
-- a turn chosen off the special angles, where the probes' check reads a trajectory
local CHECK_TURN = 1

local LaserAims = {}

-- how a shape's peaks are found (the header)
local METHOD = table.freeze({
	Fan = "fan",
	Affine = "affine",
	Arc = "arc",
	Fixed = "fixed",
	Bob = "bob",
	Wave = "wave",
	Turns = "turns",
	Chase = "chase",
	Walls = "walls",
	Roof = "roof",
	Steps = "steps",
	Poses = "poses",
	Lattice = "lattice",
	Wheel = "wheel",
	Line = "line",
})
-- each group and venue shape's method; every fan move is METHOD.Fan
local GROUP_METHOD: { [string]: string } = {
	[SHAPE.Converge] = METHOD.Affine,
	[SHAPE.Sheet] = METHOD.Affine,
	[SHAPE.Cage] = METHOD.Affine,
	[SHAPE.Tunnel] = METHOD.Affine,
	[SHAPE.JoinedFan] = METHOD.Arc,
	[SHAPE.CrossX] = METHOD.Arc,
	[SHAPE.Crossfire] = METHOD.Fixed,
	[SHAPE.GroupChase] = METHOD.Chase,
}
local VENUE_METHOD: { [string]: string } = {
	[SHAPE.Star] = METHOD.Fixed,
	[SHAPE.Ceiling] = METHOD.Bob,
	[SHAPE.GridCeiling] = METHOD.Bob,
	[SHAPE.Halo] = METHOD.Wave,
	[SHAPE.Columns] = METHOD.Turns,
	[SHAPE.Sweep] = METHOD.Arc,
	[SHAPE.LightWalls] = METHOD.Walls,
	[SHAPE.Sunburst] = METHOD.Roof,
	[SHAPE.Vortex] = METHOD.Roof,
}
-- each room shape's method
local ROOM_METHOD: { [string]: string } = {
	[SHAPE.RoomChase] = METHOD.Steps,
	[SHAPE.CallResponse] = METHOD.Steps,
	[SHAPE.StackUp] = METHOD.Steps,
	[SHAPE.Zigzag] = METHOD.Steps,
	[SHAPE.Waterfall] = METHOD.Steps,
	[SHAPE.Starfield] = METHOD.Steps,
	[SHAPE.BeatSnaps] = METHOD.Poses,
	[SHAPE.StrobeLattice] = METHOD.Lattice,
	[SHAPE.Pinwheel] = METHOD.Wheel,
	[SHAPE.Shockwave] = METHOD.Line,
	[SHAPE.Wipe] = METHOD.Line,
}

type Trig = LaserAimGeom.Trig
type Ellipse = LaserAimGeom.Ellipse
local DEG = LaserAimGeom.DEG
local wrap = LaserAimGeom.wrap
local trigMul, trigAdd, trigDerivative = LaserAimGeom.trigMul, LaserAimGeom.trigAdd, LaserAimGeom.trigDerivative
local trigRoots, linearTurns = LaserAimGeom.trigRoots, LaserAimGeom.linearTurns
local ellipseStationary = LaserAimGeom.ellipseStationary

type Vec = { x: number, y: number, z: number }

-- the peaks of the elevation from lens to T0 + T1 c + T2 s, capped at height cap, inside the half-plane ahead along
-- (fx, fy) (the header's affine shapes)
local function affineTurns(lens: Point, fx: number, fy: number, t0: Vec, t1: Vec, t2: Vec, cap: number): { number }
	local ax, ay, az = t0.x - lens.x, t0.y - lens.y, t0.z - lens.z
	local rise: Trig = { [0] = az, [DEG] = t1.z, [1] = t2.z }
	local plan: Trig = {
		[0] = ax * ax + ay * ay,
		[DEG] = 2 * (ax * t1.x + ay * t1.y),
		[1] = 2 * (ax * t2.x + ay * t2.y),
		[2 * DEG] = t1.x * t1.x + t1.y * t1.y,
		[2] = t2.x * t2.x + t2.y * t2.y,
		[DEG + 1] = 2 * (t1.x * t2.x + t1.y * t2.y),
	}
	local planD = trigDerivative(plan)
	-- d/dturn of rise / sqrt(plan) is zero where 2 rise' plan - rise plan' is
	local peak = trigAdd(trigMul(trigDerivative(rise), plan), trigMul(rise, planD), -1 / 2)
	local out = trigRoots(peak, 3)
	for _, turn in trigRoots(planD, 2) do
		table.insert(out, turn)
	end
	linearTurns(t1.z, t2.z, cap - t0.z, out)
	linearTurns(t1.x * fx + t1.y * fy, t2.x * fx + t2.y * fy, -(ax * fx + ay * fy), out)
	for _, turn in { 0, math.pi / 2, math.pi, -math.pi / 2 } do
		table.insert(out, turn)
	end
	return out
end

-- the circle through three plan points: centre and radius; nil when they are one point or on a line
local function circleOf(p: Vec, q: Vec, r: Vec): (number?, number?, number?)
	local bx, by, cx, cy = q.x - p.x, q.y - p.y, r.x - p.x, r.y - p.y
	local d = 2 * (bx * cy - by * cx)
	if d == 0 then
		return nil, nil, nil
	end
	local b2, c2 = bx * bx + by * by, cx * cx + cy * cy
	local ux, uy = (cy * b2 - by * c2) / d, (bx * c2 - cx * b2) / d
	return p.x + ux, p.y + uy, math.sqrt(ux * ux + uy * uy)
end

local function same(a: Vec, b: Vec): boolean
	return math.abs(a.x - b.x) <= TRAJ_EPS and math.abs(a.y - b.y) <= TRAJ_EPS and math.abs(a.z - b.z) <= TRAJ_EPS
end

-- an arc's probes read with plan y scaled by ky about cy (1: as they stand), so an ellipse of that aspect reads as a
-- circle
local function scaled(v: Vec, ky: number, cy: number): Vec
	return { x = v.x, y = cy + (v.y - cy) * ky, z = v.z }
end

-- an arc's circle in a frame scaled by ky about cy: its centre, radius, middle angle and swing; nil when the probes
-- aren't on one circle at one height with the angle linear in sin(turn) there
type Arc = { ox: number, oy: number, rho: number, a0: number, swing: number }
local function arcOf(probe: { Vec }, check: Vec, ky: number, cy: number): Arc?
	local lo, mid, hi = scaled(probe[1], ky, cy), scaled(probe[2], ky, cy), scaled(probe[3], ky, cy)
	local at4 = scaled(check, ky, cy)
	local ox, oy, rho = circleOf(lo, mid, hi)
	if
		ox == nil
		or oy == nil
		or rho == nil
		or math.abs(lo.z - mid.z) > TRAJ_EPS
		or math.abs(hi.z - mid.z) > TRAJ_EPS
	then
		return nil
	end
	local a0 = math.atan2(mid.y - oy, mid.x - ox)
	local swing = wrap(math.atan2(hi.y - oy, hi.x - ox) - a0)
	local back = wrap(a0 - math.atan2(lo.y - oy, lo.x - ox))
	local at = a0 + swing * math.sin(CHECK_TURN)
	local onArc = math.abs(back - swing) <= TRAJ_EPS
		and math.abs(ox + rho * math.cos(at) - at4.x) <= TRAJ_EPS
		and math.abs(oy + rho * math.sin(at) - at4.y) <= TRAJ_EPS
	if not onArc or swing == 0 then
		return nil
	end
	return { ox = ox, oy = oy, rho = rho, a0 = a0, swing = swing }
end

-- the peaks of an arc shape's beam (the header): probes at sin(turn) -1, 0, 1 and a check at CHECK_TURN, read as a
-- circle in plan, else (ky the halo's ry / rx, about its centre's cy) as the halo's ellipse; errors when neither holds
local function arcTurns(
	lens: Point,
	fx: number,
	fy: number,
	probe: { Vec },
	check: Vec,
	halo: { ky: number, cy: number },
	what: string
): { number }
	local out: { number } = { 0, math.pi / 2, -math.pi / 2 }
	if same(probe[1], probe[2]) and same(probe[2], probe[3]) then
		return out
	end
	local angles: { number } = {}
	local circle = arcOf(probe, check, 1, 0)
	local arc = if circle ~= nil then circle elseif halo.ky ~= 1 then arcOf(probe, check, 1 / halo.ky, halo.cy) else nil
	if arc == nil then
		error(
			`laseraims: {what}'s targets don't run round one circle or the halo's ellipse at one height, `
				.. "linear in sin(turn); no exact peak"
		)
	end
	if circle ~= nil then
		local dx, dy = lens.x - arc.ox, lens.y - arc.oy
		table.insert(angles, math.atan2(dy, dx))
		table.insert(angles, math.atan2(dy, dx) + math.pi)
		-- the facing line through the lens: (centre + rho u - lens) . f = 0
		linearTurns(arc.rho * fx, arc.rho * fy, dx * fx + dy * fy, angles)
	else
		local e: Ellipse =
			{ cx = arc.ox, cy = halo.cy + (arc.oy - halo.cy) * halo.ky, rx = arc.rho, ry = arc.rho * halo.ky }
		angles = ellipseStationary(e, lens.x, lens.y)
		linearTurns(e.rx * fx, e.ry * fy, (lens.x - e.cx) * fx + (lens.y - e.cy) * fy, angles)
	end
	for _, a in angles do
		local share = wrap(a - arc.a0) / arc.swing
		if math.abs(share) <= 1 then
			table.insert(out, math.asin(share))
		end
	end
	return out
end

-- a frame of the layout's meeting point at bar (bars per turn 1, so the turn is bar's fraction of a turn; the cone and
-- converge open; energy 1; a chase step a bar)
local function frameAt(meet: Point, bar: number, barBeats: number): Frame
	return {
		bar = bar,
		length = math.huge,
		beat = 0,
		barBeats = barBeats,
		turnBars = 1,
		chaseStep = 1,
		meet = meet,
		energy = 1,
		hold = 0,
		holdBeats = math.huge, -- no hold step: the shape alone
		shift = 0,
	}
end

local function barOf(turn: number): number
	return (turn % TURN) / TURN
end

-- frameAt beats into a shape: its whole bars and the beat in its bar
local function beatFrame(meet: Point, beats: number, barBeats: number): Frame
	local frame = frameAt(meet, beats // barBeats, barBeats)
	frame.beat = beats % barBeats
	return frame
end

type State = {
	input: Input,
	best: { [string]: { [string]: ShapeMax } },
	-- the same on the uncapped layout
	uncapped: { [string]: { [string]: ShapeMax } },
}

-- draws a shape at a frame on a layout and keeps each class's highest lit beam per shape in best
local function drawInto(
	layout: Layout,
	best: { [string]: { [string]: ShapeMax } },
	level: string,
	shape: string,
	frame: Frame,
	members: { number }?,
	hop: number
)
	local key = LaserDraw.key(level, shape)
	LaserField.clear(layout)
	LaserDraw.draw(level, shape, layout, frame, members)
	local list: { number } = if members ~= nil then members else layout.order
	for _, i in list do
		local e = layout.emitters[i]
		local p = e.position
		for _, b in layout.beams[i] do
			if b.lit then
				local v = math.deg(math.atan2(b.z - p.z, math.sqrt((b.x - p.x) ^ 2 + (b.y - p.y) ^ 2)))
				local byShape = best[e.aim]
				local cur = byShape[key]
				if cur == nil or v > cur.value then
					byShape[key] = { value = v, id = e.id, hop = hop, bound = false }
				end
			end
		end
	end
end

-- draws a shape at a frame and measures its members' lit beams, and on the uncapped layout where there is one
local function measure(st: State, level: string, shape: string, frame: Frame, members: { number }?, hop: number)
	drawInto(st.input.layout, st.best, level, shape, frame, members, hop)
	local uncapped = st.input.uncapped
	if uncapped ~= nil then
		drawInto(uncapped, st.uncapped, level, shape, frame, members, hop)
	end
end

-- a beam's targets on the raw layout at each turn
local function probe(st: State, level: string, shape: string, meet: Point, turns: { number }): { { { Vec } } }
	local raw = st.input.raw
	local out: { { { Vec } } } = {}
	for n, turn in turns do
		LaserField.clear(raw)
		LaserDraw.draw(level, shape, raw, frameAt(meet, barOf(turn), st.input.barBeats), nil)
		for i, beams in raw.beams do
			out[i] = out[i] or {}
			for k, b in beams do
				out[i][k] = out[i][k] or {}
				out[i][k][n] = { x = b.x, y = b.y, z = b.z }
			end
		end
	end
	return out
end

-- emitter i's unit: itself and its live partner (LaserPlan keeps a pair together)
local function unitOf(layout: Layout, i: number): { number }
	local j = layout.partner[i]
	return if j ~= nil then { i, j } else { i }
end

-- whether derive gives emitter i a window: every live lens but a stage set's (the header)
local function windowed(layout: Layout, i: number): boolean
	return not layout.emitters[i].stage
end

-- the affine shapes: each beam's trajectory, then its peaks drawn
local function affine(st: State, level: string, shape: string, meet: Point, hop: number)
	local layout = st.input.layout
	local turns = { 0, math.pi / 2, math.pi, -math.pi / 2, CHECK_TURN }
	local probes = probe(st, level, shape, meet, turns)
	local cap = layout.bounds.rigLow or math.huge
	for _, i in layout.order do
		if not windowed(layout, i) then
			continue
		end
		local wanted: { number } = {}
		for k, at in probes[i] do
			local a, b, c, d, check = at[1], at[2], at[3], at[4], at[5]
			local t0 = { x = (a.x + c.x) / 2, y = (a.y + c.y) / 2, z = (a.z + c.z) / 2 }
			local t1 = { x = (a.x - c.x) / 2, y = (a.y - c.y) / 2, z = (a.z - c.z) / 2 }
			local t2 = { x = (b.x - d.x) / 2, y = (b.y - d.y) / 2, z = (b.z - d.z) / 2 }
			local cs, sn = math.cos(CHECK_TURN), math.sin(CHECK_TURN)
			local want =
				{ x = t0.x + t1.x * cs + t2.x * sn, y = t0.y + t1.y * cs + t2.y * sn, z = t0.z + t1.z * cs + t2.z * sn }
			if
				not same(want, check) or not same(t0, { x = (b.x + d.x) / 2, y = (b.y + d.y) / 2, z = (b.z + d.z) / 2 })
			then
				error(
					`laseraims: {shape}'s beam {k} of {layout.emitters[i].id} isn't T0 + T1 cos + T2 sin; no exact peak`
				)
			end
			local p = layout.emitters[i].position
			for _, turn in affineTurns(p, layout.facingX[i], layout.facingY[i], t0, t1, t2, cap) do
				table.insert(wanted, turn)
			end
		end
		local unit = unitOf(layout, i)
		for _, turn in wanted do
			measure(st, level, shape, frameAt(meet, barOf(turn), st.input.barBeats), unit, hop)
		end
	end
end

-- the arc shapes: each beam's circle, then its peaks drawn
local function arc(st: State, level: string, shape: string, meet: Point, hop: number)
	local layout = st.input.layout
	local probes = probe(st, level, shape, meet, { -math.pi / 2, 0, math.pi / 2, CHECK_TURN })
	local h = layout.anchors.halo
	local halo = { ky = h.ry / h.rx, cy = h.centre.y }
	for _, i in layout.order do
		if not windowed(layout, i) then
			continue
		end
		local wanted: { number } = {}
		for k, at in probes[i] do
			local what = `{shape}'s beam {k} of {layout.emitters[i].id}`
			local p = layout.emitters[i].position
			local fx, fy = layout.facingX[i], layout.facingY[i]
			for _, turn in arcTurns(p, fx, fy, { at[1], at[2], at[3] }, at[4], halo, what) do
				table.insert(wanted, turn)
			end
		end
		local unit = unitOf(layout, i)
		for _, turn in wanted do
			measure(st, level, shape, frameAt(meet, barOf(turn), st.input.barBeats), unit, hop)
		end
	end
end

-- the line shapes (the header's room shapes): each beam's plan target runs a straight line at one height as its time t
-- runs 0 to 1 over the shape's motion (lineSpan's beats), read off the raw layout at both ends; its peaks are the ends
-- and the crossing of the line square to the laser's facing
local function lineSpan(st: State, shape: string): number
	local snap: LaserSnapShapes.Tuning = st.input.layout.tuning.Room.Snap
	return if shape == SHAPE.Shockwave then snap.Shockwave.OpenBeats else st.input.barBeats
end

local function line(st: State, level: string, shape: string, meet: Point, hop: number)
	local layout, bb = st.input.layout, st.input.barBeats
	local span = lineSpan(st, shape)
	local raw = st.input.raw
	local ends: { { Vec } } = {}
	for n, beats in { 0, span } do
		LaserField.clear(raw)
		LaserDraw.draw(level, shape, raw, beatFrame(meet, beats, bb), nil)
		for i, beams in raw.beams do
			for k, b in beams do
				local key = (i - 1) * #beams + k
				ends[key] = ends[key] or {}
				ends[key][n] = { x = b.x, y = b.y, z = b.z }
			end
		end
	end
	for _, i in layout.order do
		if not windowed(layout, i) then
			continue
		end
		local wanted: { number } = { 0, span }
		local p = layout.emitters[i].position
		local fx, fy = layout.facingX[i], layout.facingY[i]
		local beams = #raw.beams[i]
		for k = 1, beams do
			local at = ends[(i - 1) * beams + k]
			local a, b = at[1], at[2]
			local slope = (b.x - a.x) * fx + (b.y - a.y) * fy
			if slope ~= 0 then
				local t = -((a.x - p.x) * fx + (a.y - p.y) * fy) / slope
				if t > 0 and t < 1 then
					table.insert(wanted, t * span)
				end
			end
		end
		local unit = unitOf(layout, i)
		for _, beats in wanted do
			measure(st, level, shape, beatFrame(meet, beats, bb), unit, hop)
		end
	end
end

-- the frames a fan move or a fixed, bob, wave, turns or chase shape peaks at (the header), every member drawn
local function framesOf(st: State, method: string, meet: Point): { Frame }
	local layout, bb = st.input.layout, st.input.barBeats
	local tuning = layout.tuning
	local bars: { number } = {}
	if method == METHOD.Fan then
		for m = 0, tuning.FanBeams - 1 do
			table.insert(bars, barOf(math.pi / 2 + TURN * m / tuning.FanBeams))
			table.insert(bars, barOf(-math.pi / 2 + TURN * m / tuning.FanBeams))
		end
	end
	if method == METHOD.Fan or method == METHOD.Chase then
		local count = tuning.FanBeams
		for _, g in layout.groups do
			count = math.max(count, #g)
		end
		-- a chase there and back runs 2 (count - 1) steps; each step a bar, at its middle
		for step = 0, 2 * count do
			table.insert(bars, step + 1 / 2)
		end
	elseif method == METHOD.Fixed then
		table.insert(bars, 0)
	elseif method == METHOD.Bob then
		table.insert(bars, 0)
		table.insert(bars, 1 / 2)
	elseif method == METHOD.Wave then
		-- steps of half the wave's width: every beam's place falls inside the wave at one of them
		local step = tuning.Venue.HaloWave / 2
		for k = 1, math.ceil(1 / step) + 1 do
			table.insert(bars, (k - 1) * step)
		end
	elseif method == METHOD.Turns then
		for turns = 1, #layout.groupOrder + 1 do
			table.insert(bars, turns - 1)
		end
	elseif method == METHOD.Lattice then
		-- the grid ceiling's bob at its foot and its top, in a flash
		table.insert(bars, 0)
		table.insert(bars, 1 / 2)
	end
	local out: { Frame } = {}
	for _, bar in bars do
		table.insert(out, frameAt(meet, bar, bb))
	end
	-- the beat-stepped room shapes: every beat of their cycle
	local snap: LaserSnapShapes.Tuning = tuning.Room.Snap
	local beats = if method == METHOD.Poses
		then 2 * #LaserSnapShapes.Poses
		elseif method == METHOD.Wheel then snap.Pinwheel.Steps
		else 0
	for beat = 0, beats - 1 do
		table.insert(out, beatFrame(meet, beat, bb))
	end
	return out
end

-- the frames a step shape lights every beam it ever lights at (the header): the middle of each step of its cycle
local function stepFrames(st: State, shape: string, meet: Point): { Frame }
	local layout, bb = st.input.layout, st.input.barBeats
	local stepBars, steps = LaserChaseShapes.cycle(shape :: LaserNames.Shape, layout, frameAt(meet, 0, bb), nil)
	local out: { Frame } = {}
	for s = 0, steps - 1 do
		table.insert(out, frameAt(meet, (s + 1 / 2) * stepBars, bb))
	end
	return out
end

-- a lens's plan distance to the nearest point of a circle about c of radius r
local function nearCircle(p: Point, cx: number, cy: number, r: number): number
	return math.abs(r - math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2))
end

-- the halo's ellipse in plan
local function haloEllipse(layout: Layout): Ellipse
	local h = layout.anchors.halo
	return { cx = h.centre.x, cy = h.centre.y, rx = h.rx, ry = h.ry }
end

-- the wall face in plan, parametrised as LaserVenueShapes' face places a sheet's target: the stands band's inner circle
-- about the halo's centre, else the halo's ellipse
local function faceEllipse(layout: Layout): Ellipse
	local stands = layout.anchors.stands
	if stands == nil then
		return haloEllipse(layout)
	end
	local c = layout.anchors.halo.centre
	return { cx = c.x, cy = c.y, rx = stands.innerR, ry = stands.innerR }
end

-- the nearest a target on the halo's ellipse, or its mirror image, stands to lens p in plan: the ellipse's mirror
-- image's nearest point is the mirrored lens's
local function nearHalo(layout: Layout, p: Point): number
	local e = haloEllipse(layout)
	local mx, my = LaserField.mirrorPoint(layout, p.x, p.y, 0)
	return math.min(LaserAimGeom.ellipseNear(e, p.x, p.y), LaserAimGeom.ellipseNear(e, mx, my))
end

-- the highest a bounded target stands: the ring rig's underside, else the clearance's Under
local function topOf(layout: Layout): number
	local b = layout.bounds
	return if b.rigLow ~= nil then b.rigLow elseif b.high ~= nil then b.high else math.huge
end

local function rise(top: number, lens: number, run: number): number
	return math.deg(math.atan2(top - lens, run))
end

-- the light walls' bound (LaserVenueShapes' light_walls): a lens's targets stand on the wall face at the parameters
-- half a turn round from its azimuth, drifting at most Fan.Drift either way (the frame's swing at most 1); its
-- partner's are that arc's mirror image about its own azimuth, which stand from lens p as far as the partner's own arc
-- stands from p's mirror image. Each is fitted at or under rigLow, else Under (a target on the halo's ellipse ends its
-- beam's stretch over the floor, where the fit holds it under Under)
local function wallsBound(layout: Layout, i: number): number
	local p = layout.emitters[i].position
	local face = faceEllipse(layout)
	local half = math.rad(layout.tuning.Fan.Drift)
	local run = LaserAimGeom.arcNear(face, p.x, p.y, layout.azimuth[i] + math.pi, half)
	local j = layout.partner[i]
	if j ~= nil then
		local mx, my = LaserField.mirrorPoint(layout, p.x, p.y, 0)
		run = math.min(run, LaserAimGeom.arcNear(face, mx, my, layout.azimuth[j] + math.pi, half))
	end
	return rise(topOf(layout), p.z, run)
end

-- the roof shapes' bound for a core lens (LaserHeadroom.roofTarget): a threaded target on the line from the lens through
-- a gap window's middle circle at the rig's middle height (or at the top over a lens at or over it), an unthreaded one at
-- that circle at rigLow
local function roofBound(layout: Layout, i: number): number
	local b = layout.bounds
	local p = layout.emitters[i].position
	local gaps, rigLow, rigHigh = b.gaps, b.rigLow, b.rigHigh
	if gaps == nil or rigLow == nil or rigHigh == nil then
		return rise(if b.high ~= nil then b.high else b.low, p.z, nearHalo(layout, p))
	end
	local mid = (rigLow + rigHigh) / 2
	local aim = if p.z < mid then mid else rigHigh + layout.tuning.Venue.RoofLift
	local worst = -math.huge
	for _, g in gaps do
		local run = nearCircle(p, b.cx, b.cy, (g.innerR + g.outerR) / 2)
		worst = math.max(worst, rise(aim, p.z, run), rise(rigLow, p.z, run))
	end
	return worst
end

local function bounded(st: State, method: string, key: string)
	local layout = st.input.layout
	local inCore: { [number]: boolean } = {}
	for _, i in layout.core do
		inCore[i] = true
	end
	for _, i in layout.order do
		local v: number? = nil
		if windowed(layout, i) and method == METHOD.Walls then
			v = wallsBound(layout, i)
		elseif windowed(layout, i) and inCore[i] then
			v = roofBound(layout, i)
		end
		local e = layout.emitters[i]
		local cur = st.best[e.aim][key]
		if v ~= nil and (cur == nil or v > cur.value) then
			st.best[e.aim][key] = { value = v, id = e.id, hop = -1, bound = true }
		end
	end
end

-- every ready shape on the menu at its level (LaserDraw.isReady: a shape a venue's record holds) and the venue sweep
type Entry = { level: string, shape: string }
local function menuEntry(level: string, shape: string): Entry
	return { level = level, shape = shape }
end
local function menu(): { Entry }
	local out: { Entry } = {}
	for shape, level in LaserNames.LevelOf do
		if LaserDraw.isReady(shape) then
			table.insert(out, menuEntry(level, shape))
		end
	end
	table.insert(out, menuEntry(LEVEL.Venue, SHAPE.Sweep))
	table.sort(out, function(a: Entry, b: Entry): boolean
		return LaserDraw.key(a.level, a.shape) < LaserDraw.key(b.level, b.shape)
	end)
	return out
end

local function methodOf(level: string, shape: string): string
	local m = if level == LEVEL.Fan
		then METHOD.Fan
		elseif level == LEVEL.Group then GROUP_METHOD[shape]
		elseif level == LEVEL.Room then ROOM_METHOD[shape]
		else VENUE_METHOD[shape]
	if m == nil then
		error(`laseraims: no derivation for {level} {shape}; add its peaks here`)
	end
	return m
end

-- lens i's run to where its lowest tilt meets the clearance plane (the header's Low): with stands the nearest wall-face
-- point inside its front half, without them the halo ellipse's farthest point inside it
local function runOf(layout: Layout, i: number): number
	local stands = layout.anchors.stands
	local c = layout.anchors.halo.centre
	local p = layout.emitters[i].position
	local fx, fy = layout.facingX[i], layout.facingY[i]
	if stands == nil then
		return LaserAimGeom.ellipseFarAhead(haloEllipse(layout), p.x, p.y, fx, fy)
	end
	local r = stands.innerR
	local ox, oy = p.x - c.x, p.y - c.y
	-- the front half's direction nearest the outward radial: the radial itself when it is in front, else the front
	-- half's edge on its side
	local ux, uy = ox, oy
	if ox * fx + oy * fy < 0 then
		local side = if ox * -fy + oy * fx >= 0 then 1 else -1
		ux, uy = -fy * side, fx * side
	end
	local len = math.sqrt(ux * ux + uy * uy)
	ux, uy = ux / len, uy / len
	local along = ox * ux + oy * uy
	return -along + math.sqrt(r * r - (ox * ox + oy * oy) + along * along)
end

-- each lens's lowest tilt (the header's Low) and the class's most restrictive
local function lows(layout: Layout): ({ [string]: { low: number, id: string } }, { [string]: number })
	local out: { [string]: { low: number, id: string } } = {}
	local lenses: { [string]: number } = {}
	for _, i in layout.order do
		if not windowed(layout, i) then
			continue
		end
		local e = layout.emitters[i]
		local p = e.position
		local low = -math.deg(math.atan2(p.z - layout.bounds.low, runOf(layout, i)))
		lenses[e.id] = low
		local cur = out[e.aim]
		if cur == nil or low > cur.low then
			out[e.aim] = { low = low, id = e.id }
		end
	end
	return out, lenses
end

-- the terrace guard for lens i (the header): a target the stands band lifts stands OverFloor over the terrace, which
-- rises evenly from the band's inner radius to its outer (LaserHeadroom), and lights only in front of its lens (item
-- 93); the exact highest elevation over that slope (LaserAimGeom.slopeMax)
local function terraceGuard(layout: Layout, i: number, stands: RigTypes.Stands): number
	local c, over = layout.anchors.halo.centre, layout.bounds.over
	local slope: LaserAimGeom.Slope = {
		cx = c.x,
		cy = c.y,
		rIn = stands.innerR,
		rOut = stands.outerR,
		zIn = stands.zMin + over,
		zOut = stands.zMax + over,
	}
	return LaserAimGeom.slopeMax(slope, layout.emitters[i].position, layout.facingX[i], layout.facingY[i])
end

-- the upper bounds every class's maximum must stand over (the header), as (value, what)
local function guards(layout: Layout, class: string): { { value: number, what: string } }
	local out: { { value: number, what: string } } = {}
	local stands, rigLow = layout.anchors.stands, layout.bounds.rigLow
	for _, i in layout.order do
		local e = layout.emitters[i]
		if e.aim == class and windowed(layout, i) then
			local p = e.position
			local under = layout.bounds.high ~= nil
			if p.z < layout.bounds.low or (p.z == layout.bounds.low and not under) then
				error(
					`laseraims: {e.id} stands under the clearance plane, or at it under a ring rig; the fan and `
						.. "affine peaks don't hold"
				)
			end
			if under then
				table.insert(out, { value = 0, what = `level {e.id}` })
			end
			if stands ~= nil then
				table.insert(out, { value = terraceGuard(layout, i, stands), what = `terrace {e.id}` })
			end
			if rigLow ~= nil and p.z >= rigLow then
				table.insert(out, { value = 0, what = `over the rig {e.id}` })
			end
		end
	end
	return out
end

function LaserAims.derive(input: Input): { [string]: Window }
	local layout = input.layout
	if layout.bounds.high ~= nil and input.uncapped == nil then
		error("laseraims: a venue with Clearance.Under needs the uncapped layout (Input.uncapped)")
	end
	local st: State = { input = input, best = {}, uncapped = {} }
	for _, i in layout.order do
		local aim = layout.emitters[i].aim
		st.best[aim] = st.best[aim] or {}
		st.uncapped[aim] = st.uncapped[aim] or {}
	end
	local tuning = layout.tuning
	for _, entry in menu() do
		local level, shape = entry.level, entry.shape
		local method = methodOf(level, shape)
		if method == METHOD.Walls or method == METHOD.Roof then
			bounded(st, method, LaserDraw.key(level, shape))
		else
			for hop = 0, tuning.Meet.Spots + 1 do
				local x, y, z = LaserField.meetPoint(layout.anchors, tuning, hop, layout.meetZ)
				local meet = { x = x, y = y, z = z }
				if method == METHOD.Affine then
					affine(st, level, shape, meet, hop)
				elseif method == METHOD.Arc then
					arc(st, level, shape, meet, hop)
				elseif method == METHOD.Steps then
					for _, frame in stepFrames(st, shape, meet) do
						measure(st, level, shape, frame, nil, hop)
					end
				elseif method == METHOD.Line then
					line(st, level, shape, meet, hop)
				else
					for _, frame in framesOf(st, method, meet) do
						measure(st, level, shape, frame, nil, hop)
					end
				end
			end
		end
	end
	local out: { [string]: Window } = {}
	local classLows, lensLows = lows(layout)
	for class, low in classLows do
		local lenses: { [string]: number } = {}
		for _, i in layout.order do
			local e = layout.emitters[i]
			if e.aim == class and windowed(layout, i) then
				lenses[e.id] = lensLows[e.id]
			end
		end
		local top: ShapeMax? = nil
		local topShape = ""
		for shape, m in st.best[class] do
			if not m.bound and (top == nil or m.value > top.value) then
				top, topShape = m, shape
			end
		end
		if top == nil then
			error(`laseraims: no lit beam of {class} on any shape`)
		end
		for shape, m in st.best[class] do
			if m.bound and m.value >= top.value then
				error(`laseraims: {class} {shape}'s bound {m.value} reaches the measured maximum {top.value}`)
			end
		end
		for _, g in guards(layout, class) do
			if g.value >= top.value then
				error(`laseraims: {class}'s guard ({g.what}) {g.value} reaches the measured maximum {top.value}`)
			end
		end
		local inexact: Inexact? = nil
		for shape, m in st.uncapped[class] do
			if m.value > top.value + ANGLE_EPS and (inexact == nil or m.value > inexact.value) then
				inexact = { shape = shape, value = m.value }
			end
		end
		out[class] = {
			inexact = inexact,
			pan = math.deg(math.acos(0)),
			low = low.low,
			high = top.value,
			lowId = low.id,
			lenses = lenses,
			highShape = topShape,
			highId = top.id,
			highHop = top.hop,
			shapes = st.best[class],
		}
	end
	return out
end

return table.freeze(LaserAims)
