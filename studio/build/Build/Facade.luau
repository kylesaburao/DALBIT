--!strict
-- Facade constructors: facade bays (glass, sill, head, mullions, kinetic fins), glass
-- lines with sliding openings and parked panels, and the portal's open ends (a balustrade, or with a gate the opening
-- onto gust-hall's bridge).
-- A line runs along plan axis "x" or "y" at the fixed other coordinate c. Positions on
-- it are "along" values; offsets across it are in the plan's positive direction of the
-- other axis.
-- Bays, glass lines (their parked panels included) and portal ends are structure, locked
-- (Kit.structural); a balustrade is locked with the chunk it is built into.
-- Mirror of studio/build/Build/Facade.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Facade = {}

-- A plan point {x, y}, or {x, y, z} on a run in any plane; a direction {x, y, z}.
export type Point = { number }
-- A palette entry {material, color, Transparency?, Reflectance?} (Kit.Palette).
export type Finish = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }
-- A run's section (Kit.Joint.plan): a plan run's across and z0..z1, or a run in any plane's across, depth and normal.
export type Section = { across: number, z0: number?, z1: number?, depth: number?, normal: Point? }
-- An open run's end (Kit.Joint.plan's start and finish).
export type RunEnd = { extend: number?, abut: number?, across: Point?, seat: number? }
-- A run's options (Kit.Joint.plan's and Kit.run's).
export type RunOpts = {
	closed: boolean?,
	start: RunEnd?,
	finish: RunEnd?,
	corner: (string | { [number]: string })?,
	through: (string | { [number]: string })?,
	cornerFinish: Finish?,
}
-- A run spec: Kit.run's arguments.
export type RunSpec = { name: string, points: { Point }, section: Section, finish: Finish, opts: RunOpts }
-- A line along plan axis "x" or "y" at the fixed other coordinate c.
export type Axis = { axis: string, c: number }
-- A glass tint {a0, a1, finish} over a facade line's span.
export type Tint = { number | Finish }
-- A facade line's options (Facade.bayRuns).
export type BayOpts = {
	noFins: boolean?,
	cornerA0: boolean?,
	cornerA1: boolean?,
	postA0: boolean?,
	postA1: boolean?,
	tints: { Tint }?,
}
-- A facade line {axis, c, outward, a0, a1, origin} (named, with its options, from Facade.mainLines).
export type BayLine = {
	name: string?,
	axis: string,
	c: number,
	outward: number,
	a0: number,
	a1: number,
	origin: number,
	opts: BayOpts?,
}
-- A mullion or corner post: its plan box {x0, y0, z0, x1, y1, z1}.
export type Post = { name: string, box: { number }, finish: Finish }
-- A facade line's bays (Facade.bayRuns): fins nil with noFins.
export type Bays = { runs: { RunSpec }, posts: { Post }, fins: { RunSpec }? }
-- A glass line {axis, c, a0, a1, lo, hi}.
export type GlassLine = { axis: string, c: number, a0: number, a1: number, lo: string, hi: string }
-- A glass line's parked-panel options (Facade.parkedPanels).
export type PanelOpts = { stackHi: boolean?, panelSide: number? }
-- A glass line's options (Facade.glassLine).
export type GlassOpts = {
	endA0: boolean?,
	endA1: boolean?,
	mullions: { origin: number, pitch: number },
	panelSide: number?,
	stackHi: boolean?,
	glass: Finish?,
}
-- A parked panel: its span p0..p1 along the line and its centre plane `off` across it.
export type Panel = { tag: string, p0: number, p1: number, off: number }

-- Box on a line: along a0..a1, across c+o0..c+o1, z0..z1.
local function onLine(
	m: Instance,
	line: Axis,
	name: string,
	a0: number,
	a1: number,
	o0: number,
	o1: number,
	z0: number,
	z1: number,
	finish: Finish
)
	if line.axis == "x" then
		return Kit.box(m, name, a0, line.c + o0, z0, a1, line.c + o1, z1, finish)
	end
	return Kit.box(m, name, line.c + o0, a0, z0, line.c + o1, a1, z1, finish)
end

-- Plan angle (degrees) of the line's outward normal (line.outward = +1/-1 across).
local function normalAngle(line: BayLine): number
	if line.axis == "x" then
		return if line.outward > 0 then 90 else -90
	end
	return if line.outward > 0 then 0 else 180
end

-- Plan point {x, y} on a line: along a, offset o across it.
local function linePoint(line: Axis, a: number, o: number): Point
	if line.axis == "x" then
		return { a, line.c + o }
	end
	return { line.c + o, a }
end

-- A run spec { name, points, section, finish, opts } (Kit.run's arguments) along a line from a0 to
-- a1, offset o across it.
local function lineRun(
	line: Axis,
	name: string,
	a0: number,
	a1: number,
	o: number,
	section: Section,
	finish: Finish,
	opts: RunOpts?
): RunSpec
	return {
		name = name,
		points = { linePoint(line, a0, o), linePoint(line, a1, o) },
		section = section,
		finish = finish,
		opts = if opts ~= nil then opts else {},
	}
end

-- Builds run specs (Kit.run's arguments: { name, points, section, finish, opts }) into parent.
function Facade.buildRuns(parent: Instance, runs: { RunSpec }): Instance
	for _, r in runs do
		Kit.run(parent, r.name, r.points, r.section, r.finish, r.opts)
	end
	return parent
end

-- The facade lines of the main floor, each {name, axis, c, outward, a0, a1, origin, opts} for
-- Facade.facadeBays (Systems.Envelope builds them; other zones read their bays from here). The west
-- and east lines own the corner posts; the lines meeting them leave their corner mullion out.
function Facade.mainLines(): { BayLine }
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local x0, x1 = Plan.INT_X, Plan.PORTAL_X1
	local function line(
		name: string,
		axis: string,
		c: number,
		outward: number,
		a0: number,
		a1: number,
		opts: BayOpts
	): BayLine
		return { name = name, axis = axis, c = c, outward = outward, a0 = a0, a1 = a1, origin = G, opts = opts }
	end
	return {
		line("South", "x", G, -1, G, x0, { cornerA0 = true }),
		line("North", "x", w, 1, G, x0, { cornerA0 = true }),
		line("West", "y", G, -1, G, w, { postA0 = true, postA1 = true }),
		line("WingSouth", "x", G, -1, x1, w, { cornerA1 = true }),
		line("WingNorth", "x", w, 1, x1, w, { cornerA1 = true }),
		line("East", "y", w, 1, G, w, { postA0 = true, postA1 = true }),
	}
end

-- The lower floor's facade lines, as Facade.mainLines (no fins: the main floor's fins run over both
-- floors, except under the open portal). Systems.Envelope adds each line's tints, and with Kit.Room.Built
-- noFins on every line.
function Facade.lowerLines(): { BayLine }
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local x0, x1 = Plan.INT_X, Plan.PORTAL_X1
	local function line(
		name: string,
		axis: string,
		c: number,
		outward: number,
		a0: number,
		a1: number,
		opts: BayOpts
	): BayLine
		return { name = name, axis = axis, c = c, outward = outward, a0 = a0, a1 = a1, origin = G, opts = opts }
	end
	return {
		line("LowerSouth", "x", G, -1, G, x0, { noFins = true, cornerA0 = true }),
		line("LowerSouthPortal", "x", G, -1, x0, x1, {}),
		line("LowerSouthWing", "x", G, -1, x1, w, { noFins = true, cornerA1 = true }),
		line("LowerNorth", "x", w, 1, G, x0, { noFins = true, cornerA0 = true }),
		line("LowerNorthPortal", "x", w, 1, x0, x1, {}),
		line("LowerNorthWing", "x", w, 1, x1, w, { noFins = true, cornerA1 = true }),
		line("LowerWest", "y", G, -1, G, w, { noFins = true, postA0 = true, postA1 = true }),
		line("LowerEast", "y", w, 1, G, w, { noFins = true, postA0 = true, postA1 = true }),
	}
end

-- The facade bays of line {axis, c, outward, a0, a1, origin} as plain specs (pure: Plan and Kit
-- only): full-height glass with sill, head and mullions from z0 to z1, and a kinetic fin outside
-- each mullion running finZ0..finZ1. Mullions and fins stand every FIN_STEP from line.origin.
-- Options:
--   noFins      glass and mullions only, no fins (with Kit.Room.Built MOONLIGHT's Building passes it on
--               every line; the vertical slice builds fins)
--   cornerA0/1  a0 / a1 is a corner whose post belongs to the meeting line: leave the mullion
--               out, stop the glass on the post's face and the sill and head on the meeting
--               line's (keep the fin, which lands on the post)
--   postA0/1    a0 / a1 is a corner whose post this line owns: a square post MULLION_D a side
--               centred on the corner point, the glass stopping on its face and the sill and head
--               running on to its outer face
--   tints       list of {a0, a1, finish}: the glass over each span in that finish; elsewhere Glass
-- Returns { runs = glass, sill and head (Kit.run specs), posts = mullions and corner posts
-- ({ name, box = {x0, y0, z0, x1, y1, z1}, finish }), fins = Kit.run specs (nil with noFins) }.
-- A fin is a plan run from the mullion's centre line out at FIN_ANGLE to the facade normal,
-- abutting the mullion (its root narrowed onto the mullion's or corner post's outer face, within its
-- width) and free FIN_DEPTH out.
function Facade.bayRuns(line: BayLine, z0: number, z1: number, finZ0: number, finZ1: number, bayOpts: BayOpts?): Bays
	local opts: BayOpts = if bayOpts ~= nil then bayOpts else {}
	local depth = D.MULLION_D
	local h = depth / 2
	local post0, post1 = opts.postA0 == true, opts.postA1 == true
	local corner0 = post0 or opts.cornerA0 == true
	local corner1 = post1 or opts.cornerA1 == true
	local fins: { RunSpec }? = if opts.noFins then nil else {}
	local out: Bays = { runs = {}, posts = {}, fins = fins }
	-- glass, stopping on any corner post's faces
	local g0 = line.a0 + (if corner0 then h else 0)
	local g1 = line.a1 - (if corner1 then h else 0)
	local glass: Section = { across = D.GLASS_T, z0 = z0, z1 = z1 }
	local spans: { { t0: number, t1: number, finish: Finish } } = {}
	if opts.tints ~= nil then
		for _, t in opts.tints do
			local t0, t1 = math.max(t[1] :: number, g0), math.min(t[2] :: number, g1)
			if t1 > t0 then
				table.insert(spans, { t0 = t0, t1 = t1, finish = t[3] :: Finish })
			end
		end
	end
	table.sort(spans, function(p, q)
		return p.t0 < q.t0
	end)
	local pos = g0
	for _, sp in spans do
		if sp.t0 > pos then
			table.insert(out.runs, lineRun(line, "Glass", pos, sp.t0, 0, glass, P.Glass))
		end
		table.insert(out.runs, lineRun(line, "Glass", sp.t0, sp.t1, 0, glass, sp.finish))
		pos = sp.t1
	end
	if pos < g1 then
		table.insert(out.runs, lineRun(line, "Glass", pos, g1, 0, glass, P.Glass))
	end
	-- sill and head: at a corner the post's owner runs on to the post's outer face and the meeting
	-- line stops on the owner's inner face (a flush butt)
	local meeting = if line.axis == "x" then { 0, 1, 0 } else { 1, 0, 0 }
	local function cornerEnd(post: boolean, corner: boolean): RunEnd?
		if post then
			return { extend = h }
		elseif corner then
			return { abut = depth, across = meeting }
		end
		return nil
	end
	local function ends(): RunOpts
		return { start = cornerEnd(post0, corner0), finish = cornerEnd(post1, corner1) }
	end
	table.insert(
		out.runs,
		lineRun(line, "Sill", line.a0, line.a1, 0, { across = depth, z0 = z0, z1 = z0 + D.MULLION }, P.Fin, ends())
	)
	table.insert(
		out.runs,
		lineRun(line, "Head", line.a0, line.a1, 0, { across = depth, z0 = z1 - D.MULLION, z1 = z1 }, P.Fin, ends())
	)
	-- posts and mullions; fins outside each mullion
	local function post(a: number, w: number)
		local p0, p1 = linePoint(line, a - w / 2, -h), linePoint(line, a + w / 2, h)
		table.insert(out.posts, {
			name = "Mullion_" .. a,
			box = {
				math.min(p0[1], p1[1]),
				math.min(p0[2], p1[2]),
				z0,
				math.max(p0[1], p1[1]),
				math.max(p0[2], p1[2]),
				z1,
			},
			finish = P.Fin,
		})
	end
	if post0 then
		post(line.a0, depth)
	end
	if post1 then
		post(line.a1, depth)
	end
	local nrm = linePoint({ axis = line.axis, c = 0 }, 0, line.outward)
	local th = math.rad(normalAngle(line) + Plan.FIN_ANGLE)
	local dir = { math.cos(th), math.sin(th) }
	local toFace = h / (dir[1] * nrm[1] + dir[2] * nrm[2]) -- along the fin, from the line's centre to the face
	local along = if line.axis == "x" then { 1, 0, 0 } else { 0, 1, 0 }
	local fin = { across = D.FIN_T, z0 = finZ0, z1 = finZ1 }
	local k = math.ceil((line.a0 - line.origin) / Plan.FIN_STEP)
	local a = line.origin + k * Plan.FIN_STEP
	while a <= line.a1 do
		local atCorner = (a == line.a0 and corner0) or (a == line.a1 and corner1)
		if not atCorner then
			post(a, D.MULLION)
		end
		if fins ~= nil then
			local face = linePoint(line, a, line.outward * h)
			-- the root seated within its mullion's or corner post's face
			local root: RunEnd = { abut = depth, across = along, seat = if atCorner then depth else D.MULLION }
			table.insert(fins, {
				name = "Fin_" .. a,
				points = {
					{ face[1] - dir[1] * toFace, face[2] - dir[2] * toFace },
					{ face[1] + dir[1] * Plan.FIN_DEPTH, face[2] + dir[2] * Plan.FIN_DEPTH },
				},
				section = fin,
				finish = P.Fin,
				opts = { start = root },
			})
		end
		a += Plan.FIN_STEP
	end
	return out
end

-- Facade bays on line {axis, c, outward, a0, a1, origin} (Facade.bayRuns, with its options):
-- glass, sill, head and posts in the glass model, the fins in their own. Returns the glass model
-- and the fins model (nil with noFins).
function Facade.facadeBays(
	folder: Instance,
	glassName: string,
	finsName: string?,
	line: BayLine,
	z0: number,
	z1: number,
	finZ0: number,
	finZ1: number,
	opts: BayOpts?
)
	local spec = Facade.bayRuns(line, z0, z1, finZ0, finZ1, opts)
	local glass, flushGlass = Kit.chunk(glassName)
	Facade.buildRuns(glass, spec.runs)
	for _, p in spec.posts do
		local b = p.box
		Kit.box(glass, p.name, b[1], b[2], b[3], b[4], b[5], b[6], p.finish)
	end
	local finRuns = spec.fins
	if finRuns == nil then
		return Kit.structural(flushGlass(folder)), nil
	end
	local fins, flushFins = Kit.chunk(if finsName ~= nil then finsName else "Fins")
	Facade.buildRuns(fins, finRuns)
	return Kit.structural(flushGlass(folder)), Kit.structural(flushFins(folder))
end

-- Glass line {axis, c, a0, a1, lo, hi} from z0 to z1 (glass, mullions, jambs) with
-- sliding openings {d0, d1} DOOR_H high from the floor zFloor. lo/hi name the line's
-- two ends (e.g. "S"/"N"). Options:
--   endA0/endA1 an end mullion at a0 / a1 (the line starts or ends at a plate edge or corner)
--   mullions    {origin, pitch}: mullions at origin + k * pitch, k >= 1, inside glass
--   panelSide   -1/+1: the side of the line the parked panels sit on, PANEL_OFFSET off it
--   stackHi     park both panels on the hi side, the second one MULLION_D further off the line
--   glass       the glass's finish (Palette Glass by default): the line's glass, its transoms and its panels
-- Everything stops at a1 (a cut edge of the build); a parked panel or jamb past a1 is
-- left out.
function Facade.glassLine(
	folder: Instance,
	name: string,
	line: GlassLine,
	z0: number,
	z1: number,
	zFloor: number,
	openings: { { number } },
	opts: GlassOpts
)
	local m, flush = Kit.chunk(name)
	local mw, depth = D.MULLION, D.MULLION_D
	local g, h = D.GLASS_T / 2, depth / 2
	local zDoor = zFloor + Plan.DOOR_H
	local glass: Finish = if opts.glass ~= nil then opts.glass else P.Glass
	-- glass segments between the jambs
	local segments: { { number } }, pos = {}, line.a0
	for _, o in openings do
		table.insert(segments, { pos, o[1] - mw })
		pos = o[2] + mw
	end
	table.insert(segments, { pos, line.a1 })
	for _, s in segments do
		if s[2] > s[1] then
			onLine(m, line, "Glass", s[1], s[2], -g, g, z0, z1, glass)
		end
	end
	if opts.endA0 then
		onLine(m, line, "MullionEnd", line.a0, line.a0 + mw, -h, h, z0, z1, P.Fin)
	end
	if opts.endA1 then
		onLine(m, line, "MullionEnd", line.a1 - mw, line.a1, -h, h, z0, z1, P.Fin)
	end
	local mu = opts.mullions
	local a = mu.origin + mu.pitch
	while a + mw / 2 <= line.a1 do
		for _, s in segments do
			if a - mw / 2 >= s[1] and a + mw / 2 <= s[2] then
				onLine(m, line, "Mullion", a - mw / 2, a + mw / 2, -h, h, z0, z1, P.Fin)
			end
		end
		a += mu.pitch
	end
	local function panel(q: Panel)
		local tag, p0, p1, side = q.tag, q.p0, q.p1, q.off
		local pre = "Panel" .. tag
		onLine(m, line, pre .. "Frame" .. line.lo, p0, p0 + mw, side - h, side + h, zFloor, zDoor, P.Fin)
		onLine(m, line, pre .. "Frame" .. line.hi, p1 - mw, p1, side - h, side + h, zFloor, zDoor, P.Fin)
		onLine(m, line, pre .. "FrameB", p0 + mw, p1 - mw, side - h, side + h, zFloor, zFloor + mw, P.Fin)
		onLine(m, line, pre .. "FrameT", p0 + mw, p1 - mw, side - h, side + h, zDoor - mw, zDoor, P.Fin)
		onLine(m, line, pre .. "Glass", p0 + mw, p1 - mw, side - g, side + g, zFloor + mw, zDoor - mw, glass)
	end
	for _, o in openings do
		local d0, d1 = o[1], math.min(o[2], line.a1)
		onLine(m, line, "Jamb" .. line.lo, o[1] - mw, o[1], -h, h, z0, z1, P.Fin)
		if o[2] + mw <= line.a1 then
			onLine(m, line, "Jamb" .. line.hi, o[2], o[2] + mw, -h, h, z0, z1, P.Fin)
		end
		onLine(m, line, "Head", d0, d1, -h, h, zDoor, zDoor + mw, P.Fin)
		onLine(m, line, "Transom", d0, d1, -g, g, zDoor + mw, z1, glass)
		for _, q in Facade.parkedPanels(line, o, opts) do
			panel(q)
		end
	end
	return Kit.structural(flush(folder))
end

-- The parked panels of opening o {d0, d1} on glass line `line` (Facade.glassLine's line and opts), in build order:
-- each {tag, p0, p1, off}, its span p0..p1 along the line (its frame's outer edges) and its centre plane `off` across
-- it; a panel past line.a1 is left out.
function Facade.parkedPanels(line: GlassLine, o: { number }, opts: PanelOpts): { Panel }
	local half = (o[2] - o[1]) / 2
	local side = opts.panelSide
	-- extra: the panel plane's offset beyond PANEL_OFFSET
	local list: { { tag: string, p0: number, p1: number, extra: number } }
	if opts.stackHi then
		list = {
			{ tag = line.hi .. "1", p0 = o[2], p1 = o[2] + half, extra = 0 },
			{ tag = line.hi .. "2", p0 = o[2], p1 = o[2] + half, extra = D.MULLION_D },
		}
	else
		list = {
			{ tag = line.lo, p0 = o[1] - half, p1 = o[1], extra = 0 },
			{ tag = line.hi, p0 = o[2], p1 = o[2] + half, extra = 0 },
		}
	end
	local out: { Panel } = {}
	for _, q in list do
		if q.p1 <= line.a1 then
			assert(side ~= nil, "Facade.parkedPanels: a panel inside the line needs opts.panelSide")
			table.insert(out, { tag = q.tag, p0 = q.p0, p1 = q.p1, off = side * (Plan.PANEL_OFFSET + q.extra) })
		end
	end
	return out
end

-- A gate end's near-view detail (design section 15), y(d) its plate y at depth d in from the plate edge: a titanium cap
-- on each gate post (postcap), titanium clamps each side of each guard's pane at its post (guardclamp) and a steel
-- threshold on the deck piece's boards along the plate edge (threshold), Kit.Room.Detail's sizes; only the caps cast a
-- shadow.
local function gateDetail(m: Instance, y: (number) -> number)
	local R = Kit.Room
	local F, N, post, guard, deck, DT = R.Finish, R.EndParts, R.Post, R.Guard, R.Deck, R.Detail
	local flat = { CastShadow = false }
	-- postcap: a titanium cap plate on each post, its own plan, PostCapH over its top
	local zp = post.Z[2]
	local function cap(x: { number }, d: { number })
		Kit.box(m, N.PostCap, x[1], y(d[1]), zp, x[2], y(d[2]), zp + DT.PostCapH, F.Fixing)
	end
	cap(post.West, post.WestIn)
	cap(post.East, post.EastIn)
	-- guardclamp: a plate each side of each guard's pane, from its post's face ClampL along the guard, at the pane's
	-- foot and under the rail, filling the rail's width beside the pane
	local pt, rw = guard.PaneT / 2, guard.RailW / 2
	local foot, head = guard.PaneZ[1], guard.RailZ[1]
	for i, from in { post.WestIn[1], post.EastIn[1] } do
		local c = guard.Lines[i]
		for _, x in { { c - rw, c - pt }, { c + pt, c + rw } } do
			for _, z in { { foot, foot + DT.ClampH }, { head - DT.ClampH, head } } do
				Kit.box(m, N.Clamp, x[1], y(from - DT.ClampL), z[1], x[2], y(from), z[2], F.Fixing, flat)
			end
		end
	end
	-- threshold: a steel strip on the boards at the plate edge, from the west pane's face to the east foot clamps' face
	local zb = deck.Boards[2]
	local x0, x1 = guard.Lines[1] + pt, guard.Lines[2] - rw
	Kit.box(m, N.Threshold, x0, y(-DT.ThresholdW), zb, x1, y(0), zb + R.Proud, F.Steel, flat)
end

-- The opening of a portal end at plate edge y = edgeY (inward as Facade.portalEnd), the interior glass line at x0 and
-- the floor zFloor, its pieces Kit.Room's corridor-end values (answer 21.19; design sections 13 and 14): the balustrade
-- from the interior glass line's face to the west gate post's (Kit.run, abutting both); the two gate posts
-- (Kit.Room.Post); from each post a guard on gust-hall's guard line (Kit.Room.Guard.Lines), a clear pane under a steel
-- rail, out to Kit.Room.Deck.Out beyond the plate edge; and across the opening and the posts the deck piece, steel frame
-- and oak boards (Kit.Room.Deck), out to the same line; then their near-view detail (gateDetail).
local function gateEnd(m: Instance, x0: number, edgeY: number, inward: number, zSlab: number, zFloor: number)
	local R = Kit.Room
	local F, N, post, guard, deck = R.Finish, R.EndParts, R.Post, R.Guard, R.Deck
	local function y(d: number): number
		return edgeY + inward * d
	end
	local yb = y(Plan.BALUSTRADE_INSET)
	local west = post.West
	local plan: RunOpts = {
		start = { abut = D.GLASS_T, across = { 0, 1, 0 } },
		finish = { abut = west[2] - west[1], across = { 0, 1, 0 } },
	}
	local points = { { x0, yb }, { (west[1] + west[2]) / 2, yb } }
	for _, r in Facade.balustradeRuns(points, zSlab, zFloor + Plan.BALUSTRADE_H, plan) do
		Kit.run(m, "Balustrade" .. r.name, r.points, r.section, r.finish, r.opts)
	end
	local zp = post.Z
	Kit.box(m, N.Post, post.West[1], y(post.WestIn[1]), zp[1], post.West[2], y(post.WestIn[2]), zp[2], F.Steel)
	Kit.box(m, N.Post, post.East[1], y(post.EastIn[1]), zp[1], post.East[2], y(post.EastIn[2]), zp[2], F.Steel)
	local out = y(-deck.Out)
	for i, from in { post.WestIn[1], post.EastIn[1] } do
		local c, pt, rw = guard.Lines[i], guard.PaneT / 2, guard.RailW / 2
		Kit.box(m, N.Pane, c - pt, y(from), guard.PaneZ[1], c + pt, out, guard.PaneZ[2], guard.Pane)
		Kit.box(m, N.Rail, c - rw, y(from), guard.RailZ[1], c + rw, out, guard.RailZ[2], F.Steel)
	end
	Kit.box(m, N.Frame, deck.X[1], edgeY, deck.Frame[1], deck.X[2], out, deck.Frame[2], F.Steel)
	Kit.box(m, N.Boards, deck.X[1], edgeY, deck.Boards[1], deck.X[2], out, deck.Boards[2], F.Oak)
	gateDetail(m, y)
end

-- Open end of the portal at plate edge y = edgeY, between the glass lines x0 and x1;
-- inward = +1 at the south end, -1 at the north end. A glass balustrade on a shoe
-- stands BALUSTRADE_INSET in from the edge, its glass up to BALUSTRADE_H over the floor
-- zFloor. Without a gate it runs from glass line to glass line and nothing stands over it: the updraft (Kit.Updraft,
-- README section 32) carries a player who jumps it back inside. With gate, the opening's span {x0, x1} (Kit.Room.Gate,
-- which Kit.Room's posts, guards and deck piece are derived on; Systems.Portal), the end opens onto gust-hall's bridge
-- (gateEnd).
function Facade.portalEnd(
	folder: Instance,
	name: string,
	x0: number,
	x1: number,
	edgeY: number,
	inward: number,
	zSlab: number,
	zFloor: number,
	gate: { number }?
)
	local m, flush = Kit.chunk(name)
	if gate ~= nil then
		gateEnd(m, x0, edgeY, inward, zSlab, zFloor)
		return Kit.structural(flush(folder))
	end
	local y = edgeY + inward * Plan.BALUSTRADE_INSET
	local g = D.GLASS_T / 2
	Kit.box(m, "BalustradeShoe", x0 + g, y - D.SHOE_D / 2, zSlab, x1 - g, y + D.SHOE_D / 2, zSlab + D.SHOE_H, P.Fin)
	Kit.box(m, "BalustradeGlass", x0 + g, y - g, zSlab, x1 - g, y + g, zFloor + Plan.BALUSTRADE_H, P.Glass)
	return Kit.structural(flush(folder))
end

-- Glass balustrade on a shoe along the straight run (x0, y0)-(x1, y1) (one coordinate
-- equal), standing on zBase with its glass up to zTop. The shoe and glass are centred on
-- the run.
function Facade.balustrade(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	zBase: number,
	zTop: number
): Model
	local m = Instance.new("Model")
	m.Name = name
	local g, sd = D.GLASS_T / 2, D.SHOE_D / 2
	if y0 == y1 then
		Kit.box(m, "Shoe", x0, y0 - sd, zBase, x1, y0 + sd, zBase + D.SHOE_H, P.Fin)
		Kit.box(m, "Glass", x0, y0 - g, zBase, x1, y0 + g, zTop, P.Glass)
	else
		Kit.box(m, "Shoe", x0 - sd, y0, zBase, x0 + sd, y1, zBase + D.SHOE_H, P.Fin)
		Kit.box(m, "Glass", x0 - g, y0, zBase, x0 + g, y1, zTop, P.Glass)
	end
	m.Parent = parent
	return m
end

-- A glass balustrade on a shoe through plan points {x, y} (Kit.run specs; pure): the shoe and the
-- glass share one centre line, so each meets once at every corner (Kit.Joint.plan's rule), standing
-- on zBase with the glass up to zTop. opts: Kit.Joint.plan's (closed, start, finish, corner,
-- through).
function Facade.balustradeRuns(points: { Point }, zBase: number, zTop: number, runOpts: RunOpts?): { RunSpec }
	local opts: RunOpts = if runOpts ~= nil then runOpts else {}
	return {
		{
			name = "Shoe",
			points = points,
			section = { across = D.SHOE_D, z0 = zBase, z1 = zBase + D.SHOE_H },
			finish = P.Fin,
			opts = opts,
		},
		{
			name = "Glass",
			points = points,
			section = { across = D.GLASS_T, z0 = zBase, z1 = zTop },
			finish = P.Glass,
			opts = opts,
		},
	}
end

-- Facade.balustradeRuns built as a model `name` in parent.
function Facade.balustradeRun(
	parent: Instance,
	name: string,
	points: { Point },
	zBase: number,
	zTop: number,
	opts: RunOpts?
): Model
	local m = Instance.new("Model")
	m.Name = name
	Facade.buildRuns(m, Facade.balustradeRuns(points, zBase, zTop, opts))
	m.Parent = parent
	return m
end

return Facade
