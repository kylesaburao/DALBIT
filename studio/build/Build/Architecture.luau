--!strict
-- Main-floor architecture detail (phase 5c3): wall panelling (I2), skirting and crowns (I3), door
-- hardware (I4), column cladding (I5), ceiling services (I6), thresholds (I9), mullion detail (I10),
-- and the entrance inlays and mat. Every size comes from Kit.Detail, every finish from Kit.Finish,
-- positions from Plan.
-- Architecture.plan() describes every piece as plain data (runs for Kit.run, boxes, cylinders), so the
-- offline test (studio/gates/tests/architecture_test.luau) audits exactly what Architecture.main builds.
-- Locks (the 5s rule): panelling, skirting, crown, casings, cladding, ceiling services, thresholds, inlays,
-- sills and shade pockets are fixed to a wall, floor, column or ceiling face: Kit.structural. The door
-- hardware on leaves, the rolled blinds and the mats stay editable. Every piece is decor (none collides, so
-- nothing here restricts players) but the ceiling services, which Fitout.ceilingService builds overhead.
-- Mirror of studio/build/Build/Architecture.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Facade = require(script.Parent.Facade)
local Fitout = require(script.Parent.Fitout)
local Furniture = require(script.Parent.Furniture)
local Plan, D, F = Kit.Plan, Kit.Detail, Kit.Finish

local Architecture = {}

type Point = Facade.Point
-- A plan rect {x0, y0, z0..}: {x0, y0, x1, y1} (a box's spec carries z0 and z1 in it too: {x0, y0, z0, x1, y1, z1}).
type Rect = { number }
-- A range {from, to} along a face.
type Span = { number }
-- A face a piece stands on: its axis, the fixed other coordinate c and the room side out.
type Face = { axis: string, c: number, out: number }
-- A path's segment (see "A path is a list of segments" below).
type Seg = {
	axis: string,
	c: number,
	out: number,
	a0: number,
	a1: number,
	h: number?,
	cuts: { Span }?,
	marks: { number }?,
}
type Path = { Seg }

-- Sizes derived from 5c2's block (PANELLING_D), which Kit runs after the 5c3 sections, so they are worked out here.
-- The panelling is PANELLING_D deep, as 5c2's: the backing in its back half, the slats in its front half.
local SLAT_D = D.PANELLING_D / 2 -- a slat's depth, and the backing's
local REVEAL_D = SLAT_D / 2 -- a gap's brass line off the backing: half a slat, so it reads in the shadow between them
-- Floor-flush pieces (inlays, mats): from the slab's top through the tiles to a step over them.
local Z_FLUSH0, Z_FLUSH1 = Plan.Z_MAIN - D.FINISH_T, Plan.Z_MAIN + D.INLAY_STEP

-- ---------------------------------------------------------------- geometry helpers

-- [a0, a1] minus the ranges in cuts (each {from, to}), as a sorted list of {from, to} (as Walls' local subtract).
local function subtract(a0: number, a1: number, cuts: { Span }): { Span }
	local out = { { a0, a1 } }
	for _, c in cuts do
		local rest: { Span } = {}
		for _, s in out do
			if c[2] <= s[1] or c[1] >= s[2] then
				table.insert(rest, s)
			else
				if c[1] > s[1] then
					table.insert(rest, { s[1], c[1] })
				end
				if c[2] < s[2] then
					table.insert(rest, { c[2], s[2] })
				end
			end
		end
		out = rest
	end
	table.sort(out, function(p, q)
		return p[1] < q[1]
	end)
	return out
end

-- A booth's footprint (render_plan.py's booth_bbox): its table's top along the axis (Furniture.tableGeometry), a
-- bench BANQUETTE_GAP off each long side, BANQUETTE_DEPTH deep.
local function boothRect(b: { number }): Rect
	local cx, cy = b[1], b[2]
	local g = Furniture.tableGeometry(cx, cy, Plan.Z_MAIN, { seats = b[3], rot = b[4] ~= 0 })
	local half = g.depth / 2 + Plan.BANQUETTE_GAP + Plan.BANQUETTE_DEPTH
	local hx, hy = g.length / 2, half
	if b[4] ~= 0 then
		hx, hy = half, g.length / 2
	end
	return { cx - hx, cy - hy, cx + hx, cy + hy }
end

-- The first four values of each entry (a plan rect; some lists carry a facing after it).
local function rects(list: { Rect }): { Rect }
	local out = {}
	for _, r in list do
		table.insert(out, { r[1], r[2], r[3], r[4] })
	end
	return out
end

local function inside(r: Rect, x: number, y: number, m: number): boolean
	return x > r[1] - m and x < r[3] + m and y > r[2] - m and y < r[4] + m
end

-- A path is a list of segments drawn on wall faces in order, each { axis = "x" | "y" (the face runs along it),
-- c (the face's fixed other coordinate), out (+1/-1: the room side across the face), a0, a1 (from, to along it),
-- h (optional: a panel's top over the floor), cuts (optional: {from, to} ranges to leave out), marks (optional:
-- along positions kept as points, a facade's mullions) }. Consecutive segments turn at right angles and meet at a
-- shared corner on the faces.

-- The along range rect r covers on segment s's face, when r reaches into the strip `reach` deep off the face on
-- the room side; nil when it doesn't.
local function touching(s: Seg, r: Rect, reach: number): Span?
	local lo, hi, a0, a1
	if s.axis == "x" then
		lo, hi, a0, a1 = r[2], r[4], r[1], r[3]
	else
		lo, hi, a0, a1 = r[1], r[3], r[2], r[4]
	end
	local s0, s1 = math.min(s.c, s.c + s.out * reach), math.max(s.c, s.c + s.out * reach)
	if hi < s0 or lo > s1 then
		return nil
	end
	return { a0, a1 }
end

-- The path less each segment's cuts: a list of paths, each continuous (a cut splits the path there).
local function splitPath(path: Path): { Path }
	local out: { Path } = {}
	local cur: Path? = nil
	local function close()
		if cur and #cur > 0 then
			table.insert(out, cur)
		end
		cur = nil
	end
	for _, s in path do
		local dir = s.a1 >= s.a0 and 1 or -1
		local cuts: { Span } = s.cuts or {}
		local spans = subtract(math.min(s.a0, s.a1), math.max(s.a0, s.a1), cuts)
		if dir < 0 then
			local rev = {}
			for i = #spans, 1, -1 do
				table.insert(rev, spans[i])
			end
			spans = rev
		end
		if #spans == 0 then
			close()
		end
		for k, sp in spans do
			local b0, b1 = sp[1], sp[2]
			if dir < 0 then
				b0, b1 = sp[2], sp[1]
			end
			if math.abs(b1 - b0) > D.JOINT_TOL then
				local kept: { number } = {}
				local piece: Seg = { axis = s.axis, c = s.c, out = s.out, a0 = b0, a1 = b1, h = s.h, marks = kept }
				local marks: { number } = s.marks or {}
				for _, m in marks do
					if (m - b0) * dir > D.JOINT_TOL and (b1 - m) * dir > D.JOINT_TOL then
						table.insert(kept, m)
					end
				end
				local into = cur
				if k == 1 and into and b0 == s.a0 then
					table.insert(into, piece)
				else
					close()
					cur = { piece }
				end
				if b1 ~= s.a1 then
					close()
				end
			end
		end
	end
	close()
	return out
end

-- The plan point at `a` along segment s, o into the room off its face.
local function onSeg(s: Face, a: number, o: number): Point
	if s.axis == "x" then
		return { a, s.c + s.out * o }
	end
	return { s.c + s.out * o, a }
end

-- The path's line o into the room off its faces: its points in order, with every mark and every corner.
local function centreLine(path: Path, o: number): { Point }
	local pts = { onSeg(path[1], path[1].a0, o) }
	for i, s in path do
		local marks: { number } = s.marks or {}
		for _, m in marks do
			table.insert(pts, onSeg(s, m, o))
		end
		local n = path[i + 1]
		if n then
			-- the corner: the x-running face fixes y, the y-running one fixes x, each offset o into the room
			local xs, ys = s.axis == "y" and s or n, s.axis == "x" and s or n
			table.insert(pts, { xs.c + xs.out * o, ys.c + ys.out * o })
		else
			table.insert(pts, onSeg(s, s.a1, o))
		end
	end
	return pts
end

-- ---------------------------------------------------------------- the plan as data

-- Piece specs: { kind = "run", chunk, name, points, section, opts, finish (a Kit.Finish key), lock },
-- { kind = "box", chunk, name, r = {x0, y0, z0, x1, y1, z1}, finish, lock },
-- { kind = "cyl", chunk, name, cx, cy, z0, z1, r, finish, lock } (upright),
-- { kind = "tube", chunk, name, a = {x, y, z}, b = {x, y, z}, r, finish, lock } and
-- { kind = "service", chunk, name, service (Fitout.ceilingService's kind), x, y, z, lock } (Fitout's own parts).
local Spec = {}
Spec.__index = Spec

-- Kit.run's options with decor (Architecture.main makes every piece decor).
type DecorOpts = Facade.RunOpts & { decor: boolean? }
type RunPiece = {
	kind: "run",
	chunk: string,
	name: string,
	lock: boolean,
	points: { Point },
	section: Facade.Section,
	opts: Facade.RunOpts,
	finish: string, -- a Kit.Finish key
}
type BoxPiece = { kind: "box", chunk: string, name: string, lock: boolean, r: Rect, finish: string }
type CylPiece = {
	kind: "cyl",
	chunk: string,
	name: string,
	lock: boolean,
	cx: number,
	cy: number,
	z0: number,
	z1: number,
	r: number,
	finish: string,
}
type TubePiece = {
	kind: "tube",
	chunk: string,
	name: string,
	lock: boolean,
	a: { number },
	b: { number },
	r: number,
	finish: string,
}
type ServicePiece = {
	kind: "service",
	chunk: string,
	name: string,
	lock: boolean,
	service: string,
	x: number,
	y: number,
	z: number,
}
export type Piece = RunPiece | BoxPiece | CylPiece | TubePiece | ServicePiece
type Spec = typeof(setmetatable({} :: { list: { Piece } }, Spec))

local function newSpec(): Spec
	return setmetatable({ list = {} }, Spec)
end
function Spec.run(
	self: Spec,
	chunk: string,
	name: string,
	points: { Point },
	section: Facade.Section,
	finish: string,
	lock: boolean,
	opts: Facade.RunOpts?
)
	local piece: RunPiece = {
		kind = "run",
		chunk = chunk,
		name = name,
		points = points,
		section = section,
		opts = opts or {},
		finish = finish,
		lock = lock,
	}
	table.insert(self.list, piece)
end
function Spec.box(
	self: Spec,
	chunk: string,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	finish: string,
	lock: boolean
)
	local piece: BoxPiece = {
		kind = "box",
		chunk = chunk,
		name = name,
		r = {
			math.min(x0, x1),
			math.min(y0, y1),
			math.min(z0, z1),
			math.max(x0, x1),
			math.max(y0, y1),
			math.max(z0, z1),
		},
		finish = finish,
		lock = lock,
	}
	table.insert(self.list, piece)
end
function Spec.cyl(
	self: Spec,
	chunk: string,
	name: string,
	cx: number,
	cy: number,
	z0: number,
	z1: number,
	r: number,
	finish: string,
	lock: boolean
)
	local piece: CylPiece = {
		kind = "cyl",
		chunk = chunk,
		name = name,
		cx = cx,
		cy = cy,
		z0 = z0,
		z1 = z1,
		r = r,
		finish = finish,
		lock = lock,
	}
	table.insert(self.list, piece)
end
function Spec.tube(
	self: Spec,
	chunk: string,
	name: string,
	a: { number },
	b: { number },
	r: number,
	finish: string,
	lock: boolean
)
	local piece: TubePiece =
		{ kind = "tube", chunk = chunk, name = name, a = a, b = b, r = r, finish = finish, lock = lock }
	table.insert(self.list, piece)
end
-- A box along segment s from along a0 to a1, o0..o1 into the room off its face, z0..z1.
function Spec.segBox(
	self: Spec,
	chunk: string,
	name: string,
	s: Face,
	a0: number,
	a1: number,
	o0: number,
	o1: number,
	z0: number,
	z1: number,
	finish: string,
	lock: boolean
)
	local p, q = onSeg(s, a0, o0), onSeg(s, a1, o1)
	self:box(chunk, name, p[1], p[2], z0, q[1], q[2], z1, finish, lock)
end

-- ---------------------------------------------------------------- I10 mullion detail

-- The facade's inner faces as two paths of segments on the mullions' inner faces: the interior's (South from the
-- portal glass, West, North back to it) and the wing's (WingSouth from the portal glass, East, WingNorth back),
-- each turning at the plate's corners. Each segment carries its mullion positions as marks; a free end stops half a
-- mullion depth short of the portal's glass line.
local function facadePaths(): { Path }
	local L: { [string]: Facade.BayLine } = {}
	for _, l in Facade.mainLines() do
		L[assert(l.name, "a main facade line is named")] = l
	end
	local h = D.MULLION_D / 2
	local function face(l: Facade.BayLine): number
		return l.c - l.outward * h
	end
	local chains = {
		{ { line = L.South, dir = -1 }, { line = L.West, dir = 1 }, { line = L.North, dir = 1 } },
		{ { line = L.WingSouth, dir = 1 }, { line = L.East, dir = 1 }, { line = L.WingNorth, dir = -1 } },
	}
	local out: { Path } = {}
	for _, chain in chains do
		local path: Path = {}
		for i, e in chain do
			local l, dir = e.line, e.dir
			local a0, a1 = l.a0, l.a1
			if dir < 0 then
				a0, a1 = a1, a0
			end
			-- a corner stops on the meeting line's inner face; a free end half a mullion short of the portal glass
			a0 = chain[i - 1] and face(chain[i - 1].line) or a0 + dir * h
			a1 = chain[i + 1] and face(chain[i + 1].line) or a1 - dir * h
			local marks: { number } = {}
			local lo, hi = math.min(a0, a1), math.max(a0, a1)
			local m = l.origin + math.ceil((lo - l.origin) / Plan.FIN_STEP) * Plan.FIN_STEP
			while m < hi do
				if m > lo then
					table.insert(marks, m)
				end
				m += Plan.FIN_STEP
			end
			if dir < 0 then
				local rev = {}
				for j = #marks, 1, -1 do
					table.insert(rev, marks[j])
				end
				marks = rev
			end
			table.insert(path, { axis = l.axis, c = face(l), out = -l.outward, a0 = a0, a1 = a1, marks = marks })
		end
		table.insert(out, path)
	end
	return out
end

-- Per bay a stone sill at the glass's foot, a shade pocket under the soffit and the blind rolled up under it, each a
-- run through the mullion points (one member a bay) turning at the plate's corners. The sill stops where a piece
-- stands against the glass: the window ledges, the banquette, the booths, the restroom block, the kitchen's upstand.
local function mullionDetail(S: Spec)
	local against = rects(Plan.DINING_LEDGES)
	for _, r in rects(Plan.DINING_BENCHES) do
		table.insert(against, r)
	end
	for _, b in Plan.DINING_BOOTHS do
		table.insert(against, boothRect(b))
	end
	table.insert(against, Plan.RR_BLOCK_MAIN)
	table.insert(against, Plan.KITCHEN_BACK)
	local zM, zS = Plan.Z_MAIN, Plan.Z_SOFFIT
	local zPocket = zS - D.POCKET_H
	for i, path in facadePaths() do
		local chunk = "MullionDetail_" .. i
		local sills: Path = {}
		for _, s in path do
			local cut = table.clone(s)
			local cuts: { Span } = {}
			cut.cuts = cuts
			for _, r in against do
				local span = touching(s, r, D.SILL_D)
				if span then
					table.insert(cuts, span)
				end
			end
			table.insert(sills, cut)
		end
		for _, p in splitPath(sills) do
			S:run(
				chunk,
				"Sill",
				centreLine(p, D.SILL_D / 2),
				{ across = D.SILL_D, z0 = zM, z1 = zM + D.SILL_H },
				"Sill",
				true
			)
		end
		S:run(
			chunk,
			"ShadePocket",
			centreLine(path, D.POCKET_D / 2),
			{ across = D.POCKET_D, z0 = zPocket, z1 = zS },
			"ShadePocket",
			true
		)
		S:run(
			chunk,
			"Blind",
			centreLine(path, D.POCKET_D / 2),
			{ across = D.BLIND_ROLL, z0 = zPocket - D.BLIND_ROLL, z1 = zPocket },
			"Blind",
			false
		)
	end
end

-- ---------------------------------------------------------------- I2, I3, casings

-- I2 and I3 on one panelled path: walnut slats on a dark backing between the skirting and a brass cap at the
-- segment's height h, a brass line in each gap, the skirting along the foot. Where the height steps at a corner,
-- the lower run's end reaches over the taller one's depth, closing the corner.
local function panelled(S: Spec, path: Path)
	local zM = Plan.Z_MAIN
	local zSkirt = zM + D.SKIRTING_H
	S:run(
		"Skirting",
		"Skirting",
		centreLine(path, D.SKIRTING_D / 2),
		{ across = D.SKIRTING_D, z0 = zM, z1 = zSkirt },
		"Skirting",
		true
	)
	local groups: { { h: number, segs: Path } } = {}
	local g: { h: number, segs: Path }? = nil
	for _, s in path do
		local h = assert(s.h, "a panelled segment has a height")
		local last = g
		if last and last.h == h then
			table.insert(last.segs, s)
		else
			local group = { h = h, segs = { s } }
			g = group
			table.insert(groups, group)
		end
	end
	for i, grp in groups do
		local prev, nxt = groups[i - 1], groups[i + 1]
		local function ends(depth: number): Facade.RunOpts
			return {
				start = prev and prev.h > grp.h and { extend = depth } or nil,
				finish = nxt and nxt.h > grp.h and { extend = depth } or nil,
			}
		end
		local zCap = zM + grp.h - D.PANELLING_CAP_H
		S:run(
			"Panelling",
			"Backing",
			centreLine(grp.segs, SLAT_D / 2),
			{ across = SLAT_D, z0 = zSkirt, z1 = zCap },
			"PanelBack",
			true,
			ends(SLAT_D)
		)
		S:run(
			"Panelling",
			"Cap",
			centreLine(grp.segs, D.PANELLING_D / 2),
			{ across = D.PANELLING_D, z0 = zCap, z1 = zM + grp.h },
			"ArchTrim",
			true,
			ends(D.PANELLING_D)
		)
		for _, s in grp.segs do
			local lo, hi = math.min(s.a0, s.a1), math.max(s.a0, s.a1)
			local n = math.max(1, math.floor((hi - lo) / D.PANELLING_PITCH + 0.5))
			local pitch = (hi - lo) / n
			for k = 1, n do
				local a = lo + (k - 0.5) * pitch
				S:segBox(
					"Panelling",
					"Slat",
					s,
					a - D.PANELLING_SLAT / 2,
					a + D.PANELLING_SLAT / 2,
					SLAT_D,
					D.PANELLING_D,
					zSkirt,
					zCap,
					"PanelSlat",
					true
				)
				if k < n then
					local r = a + pitch / 2
					S:segBox(
						"Panelling",
						"Reveal",
						s,
						r - D.PANELLING_REVEAL / 2,
						r + D.PANELLING_REVEAL / 2,
						SLAT_D,
						SLAT_D + REVEAL_D,
						zSkirt,
						zCap,
						"ArchTrim",
						true
					)
				end
			end
		end
	end
end

-- A door casing: jambs and head round the opening a0..a1 on segment s's face, CASING_W wide, from the floor to
-- over DOOR_H, standing depth off the face.
local function casing(S: Spec, name: string, s: Face, a0: number, a1: number, depth: number, finish: string)
	local zM = Plan.Z_MAIN
	local w = D.CASING_W
	local lo, hi = math.min(a0, a1) - w / 2, math.max(a0, a1) + w / 2
	local zHead = zM + Plan.DOOR_H + w / 2
	local function pt(a: number, z: number): Point
		local p = onSeg(s, a, depth / 2)
		return { p[1], p[2], z }
	end
	local normal = s.axis == "x" and { 0, s.out, 0 } or { s.out, 0, 0 }
	S:run(
		"Casings",
		name,
		{ pt(lo, zM), pt(lo, zHead), pt(hi, zHead), pt(hi, zM) },
		{ across = w, depth = depth, normal = normal },
		finish,
		true
	)
end

-- I2, I3 and the casings on the panelled faces: the core's (hall builds on its south face, its west face south of
-- the kitchen's line and the wine wall's span), the kitchen's counter walls facing the hall and its east wall on the
-- passage; and the crown round the core under the soffit.
local function walls(S: Spec)
	local C, K = Plan.CORE, Plan.KITCHEN
	local h = D.WALL_DATUM
	local cw = D.CASING_W
	local svc, kd = Plan.SVC_DOOR_MAIN, Plan.KITCHEN_DOOR
	local core: Path = {
		{ axis = "y", c = C[3], out = 1, a0 = C[2], a1 = C[4], h = h, cuts = {} },
		{ axis = "x", c = C[4], out = 1, a0 = C[3], a1 = C[1], h = h, cuts = {} },
		{ axis = "y", c = C[1], out = -1, a0 = C[4], a1 = K[2], h = h, cuts = { { svc[1] - cw, svc[2] + cw } } },
	}
	-- the pieces standing against the core: the wine wall (hall's), dining's stations
	local against = rects(Plan.STATIONS)
	table.insert(against, Plan.WINE_WALL)
	for _, s in core do
		local cuts: { Span } = s.cuts or {}
		s.cuts = cuts
		for _, r in against do
			local span = touching(s, r, D.SKIRTING_D)
			if span then
				table.insert(cuts, span)
			end
		end
	end
	-- the kitchen: the counter walls' face toward the hall (the butcher case between them), from the west sill's
	-- inner face round the corner onto the east wall's passage face, which the kitchen door's casing interrupts
	local x0 = Plan.GLASS_IN + D.MULLION_D / 2 + D.SILL_D
	local kitchen: Path = {
		{
			axis = "x",
			c = K[2],
			out = -1,
			a0 = x0,
			a1 = K[3],
			h = Plan.KITCHEN_COUNTER_H,
			cuts = { { Plan.BUTCHER[1], Plan.BUTCHER[3] } },
		},
		{
			axis = "y",
			c = K[3],
			out = 1,
			a0 = K[2],
			a1 = K[4],
			h = math.min(h, Plan.KITCHEN_WALL_H),
			cuts = { { kd[1] - cw, kd[2] + cw } },
		},
	}
	for _, set in { core, kitchen } do
		for _, p in splitPath(set) do
			panelled(S, p)
		end
	end
	-- the casings: the core door's on the bare south face; the kitchen door's on a panelled face, standing past the
	-- skirting (the service lift's door has Core's, on every floor it stops at)
	casing(
		S,
		"CoreDoorCasing",
		{ axis = "x", c = C[2], out = -1 },
		Plan.CORE_DOOR[1],
		Plan.CORE_DOOR[2],
		D.CASING_PROUD,
		"ArchTrim"
	)
	casing(S, "KitchenDoorCasing", kitchen[2], kd[1], kd[2], D.SKIRTING_D + D.CASING_PROUD, "ArchTrim")
	-- the crown: a closed ring round the core's outer faces under the soffit
	local o = D.CROWN_D / 2
	S:run("Crown", "Crown", {
		{ C[1] - o, C[2] - o },
		{ C[3] + o, C[2] - o },
		{ C[3] + o, C[4] + o },
		{ C[1] - o, C[4] + o },
	}, { across = D.CROWN_D, z0 = Plan.Z_SOFFIT - D.CROWN_H, z1 = Plan.Z_SOFFIT }, "Crown", true, { closed = true })
end

-- ---------------------------------------------------------------- I4, I9, inlays

-- I4 on the leaves. The core door's pocket leaves sit inside the wall: an edge pull on each jamb. The kitchen's
-- leaf stands parked open on its wall's kitchen face: a kick plate and a push plate. The fire door (lobby face): a
-- push bar on two brackets and a kick plate. Each parked panel of the two sliding openings: a pull bar on two
-- standoffs on each face, by its leading edge.
local function hardware(S: Spec)
	local zM = Plan.Z_MAIN
	local zc = zM + Plan.COUNTER_Z
	local t, hl = D.HARDWARE_T, D.DOOR_PULL_L / 2
	local C, cd = Plan.CORE, Plan.CORE_DOOR
	local mid = C[2] + Plan.CORE_WALL / 2
	S:box(
		"DoorHardware",
		"EdgePull",
		cd[1],
		mid - D.LEAF_T / 2,
		zc - hl,
		cd[1] + D.RECESS,
		mid + D.LEAF_T / 2,
		zc + hl,
		"ArchTrim",
		false
	)
	S:box(
		"DoorHardware",
		"EdgePull",
		cd[2] - D.RECESS,
		mid - D.LEAF_T / 2,
		zc - hl,
		cd[2],
		mid + D.LEAF_T / 2,
		zc + hl,
		"ArchTrim",
		false
	)
	-- the kitchen leaf: parked flat on the wall's kitchen face beyond its a1 jamb (Systems.Main)
	local kd = Plan.KITCHEN_DOOR
	local xFace = Plan.KITCHEN[3] - Plan.ROOM_WALL - D.LEAF_T
	local y0, y1 = kd[2], kd[2] + (kd[2] - kd[1])
	S:box(
		"DoorHardware",
		"KickPlate",
		xFace - t,
		y0 + D.SEAM_W,
		zM,
		xFace,
		y1 - D.SEAM_W,
		zM + D.KICK_PLATE_DOOR,
		"ArchTrim",
		false
	)
	local yp = y1 - D.DOOR_PULL_IN
	S:box(
		"DoorHardware",
		"PushPlate",
		xFace - t,
		yp - D.PUSH_PLATE_W / 2,
		zc - D.PUSH_PLATE_H / 2,
		xFace,
		yp + D.PUSH_PLATE_W / 2,
		zc + D.PUSH_PLATE_H / 2,
		"ArchTrim",
		false
	)
	-- the fire door: closed on the lobby back wall's centre line
	local fd = Plan.FIRE_DOOR_MAIN
	local yLeaf = Plan.LOBBY[4] + Plan.LOBBY_WALL / 2 - D.LEAF_T / 2
	S:box(
		"DoorHardware",
		"KickPlate",
		fd[1] + D.SEAM_W,
		yLeaf - t,
		zM,
		fd[2] - D.SEAM_W,
		yLeaf,
		zM + D.KICK_PLATE_DOOR,
		"ArchTrim",
		false
	)
	local b = D.PANIC_BRACKET
	local xa, xb = fd[1] + D.DOOR_PULL_IN, fd[2] - D.DOOR_PULL_IN
	local yBar = yLeaf - D.DOOR_PULL_SET
	for _, x in { xa, xb } do
		S:box(
			"DoorHardware",
			"PushBarBracket",
			x - b / 2,
			yBar - t,
			zc - b / 2,
			x + b / 2,
			yLeaf,
			zc + b / 2,
			"ArchTrim",
			false
		)
	end
	S:box("DoorHardware", "PushBar", xa + b / 2, yBar - t, zc - t, xb - b / 2, yBar + t, zc + t, "ArchTrim", false)
	-- the sliding openings' parked panels (Facade.parkedPanels on the portal's glass lines, as Systems.Portal builds
	-- them: panels on the lines' west side): a round pull bar on two standoffs up each face of the leading stile, as
	-- the glass bar's leaves below
	local h, set, pr = D.MULLION_D / 2, D.DOOR_PULL_SET, D.DOOR_PULL_R
	for _, o in { { Plan.INT_X, Plan.PORTAL_DOOR }, { Plan.PORTAL_X1, Plan.WING_DOOR } } do
		local line = { axis = "y", c = o[1], a0 = 0, a1 = Plan.PLATE, lo = "S", hi = "N" }
		for _, q in Facade.parkedPanels(line, o[2], { panelSide = -1 }) do
			local lead = q.p0 >= o[2][2] and q.p0 + D.MULLION / 2 or q.p1 - D.MULLION / 2
			for _, out in { -1, 1 } do
				local face = line.c + q.off + out * h
				S:tube(
					"DoorHardware",
					"PullBar",
					{ face + out * set, lead, zc - hl },
					{ face + out * set, lead, zc + hl },
					pr,
					"ArchTrim",
					false
				)
				for _, z in { zc - hl + pr, zc + hl - pr } do
					S:tube(
						"DoorHardware",
						"PullStandoff",
						{ face, lead, z },
						{ face + out * set, lead, z },
						pr / 2,
						"ArchTrim",
						false
					)
				end
			end
		end
	end
end

-- I9: a brass strip THRESHOLD_T on the tiles across each opening, as deep as what it passes through: the core
-- door's wall, the kitchen door's wall, the sliding openings' jambs (on their glass lines); and flush with the floor
-- from the wall's face to the leaf in the closed fire door, where the floor stops in the opening (the service lift's
-- door has Core's stainless sill through the wall instead).
local function thresholds(S: Spec)
	local C, zM = Plan.CORE, Plan.Z_MAIN
	local zOn, zIn = { zM, zM + D.THRESHOLD_T }, { zM - D.FINISH_T, zM }
	local function strip(name: string, axis: string, c0: number, c1: number, a0: number, a1: number, z: { number })
		local c = (c0 + c1) / 2
		local p0 = axis == "x" and { a0, c } or { c, a0 }
		local p1 = axis == "x" and { a1, c } or { c, a1 }
		S:run("Thresholds", name, { p0, p1 }, { across = math.abs(c1 - c0), z0 = z[1], z1 = z[2] }, "ArchTrim", true)
	end
	local cd, kd = Plan.CORE_DOOR, Plan.KITCHEN_DOOR
	strip("Threshold_CoreDoor", "x", C[2], C[2] + Plan.CORE_WALL, cd[1], cd[2], zOn)
	strip("Threshold_Kitchen", "y", Plan.KITCHEN[3] - Plan.ROOM_WALL, Plan.KITCHEN[3], kd[1], kd[2], zOn)
	local h = D.MULLION_D / 2
	strip("Threshold_Portal", "y", Plan.INT_X - h, Plan.INT_X + h, Plan.PORTAL_DOOR[1], Plan.PORTAL_DOOR[2], zOn)
	strip("Threshold_Wing", "y", Plan.PORTAL_X1 - h, Plan.PORTAL_X1 + h, Plan.WING_DOOR[1], Plan.WING_DOOR[2], zOn)
	local fire = Plan.LOBBY_WALL / 2 - D.LEAF_T / 2
	strip(
		"Threshold_FireDoor",
		"x",
		Plan.LOBBY[4],
		Plan.LOBBY[4] + fire,
		Plan.FIRE_DOOR_MAIN[1],
		Plan.FIRE_DOOR_MAIN[2],
		zIn
	)
end

-- A closed ring of line width w round the inside of plan rect r, its outer faces on r, from Z_FLUSH0 to z1.
local function ring(S: Spec, name: string, r: Rect, w: number, z1: number)
	local o = w / 2
	S:run(
		"Inlays",
		name,
		{ { r[1] + o, r[2] + o }, { r[3] - o, r[2] + o }, { r[3] - o, r[4] - o }, { r[1] + o, r[4] - o } },
		{ across = w, z0 = Z_FLUSH0, z1 = z1 },
		"ArchTrim",
		true,
		{ closed = true }
	)
end

-- Entrance inlays, flush with the floor, one across each sliding opening, INLAY_D deep either side of its threshold
-- and clear of the benches and stations there: an outer brass ring round the whole, a black-stone field each side of
-- the threshold, and on each side an inner ring one step higher round the centre, INLAY_BORDER in (the warm stone on
-- the portal side, a mat on the inner side, where people come in from the open air). The core door's mat in a brass
-- ring, in front of the door on the hall side.
local function inlays(S: Spec)
	local hw = D.MULLION_D / 2 -- the sliding openings' thresholds' half depth
	local pieces = rects(Plan.DINING_BENCHES)
	for _, r in rects(Plan.STATIONS) do
		table.insert(pieces, r)
	end
	local l, li, b, d = D.INLAY_LINE, D.INLAY_INNER, D.INLAY_BORDER, D.INLAY_D
	local z2 = Z_FLUSH1 + D.INLAY_STEP
	for _, o in { { Plan.INT_X, Plan.PORTAL_DOOR, -1 }, { Plan.PORTAL_X1, Plan.WING_DOOR, 1 } } do
		local x, door, indoor = o[1], o[2], o[3]
		local cuts: { Span } = {}
		for _, r in pieces do
			if r[1] < x + hw + d and r[3] > x - hw - d then
				table.insert(cuts, { r[2], r[4] })
			end
		end
		local best: Span? = nil
		for _, sp in subtract(door[1], door[2], cuts) do
			if not best or sp[2] - sp[1] > best[2] - best[1] then
				best = sp
			end
		end
		local y0, y1 = assert(best, "an inlay has a clear span")[1], best[2]
		ring(S, "InlayLine", { x - hw - d, y0, x + hw + d, y1 }, l, Z_FLUSH1)
		for _, side in { -1, 1 } do
			local function across(a0: number, a1: number): (number, number)
				local xa, xb = x + side * a0, x + side * a1
				return math.min(xa, xb), math.max(xa, xb)
			end
			local f0, f1 = across(hw, hw + d - l)
			S:box("Inlays", "InlayField", f0, y0 + l, Z_FLUSH0, f1, y1 - l, Z_FLUSH1, "InlayField", true)
			local i0, i1 = across(hw + b, hw + d - b)
			ring(S, "InlayInner", { i0, y0 + b, i1, y1 - b }, li, z2)
			local mat = side == indoor
			S:box(
				"Inlays",
				mat and "Mat" or "InlayCentre",
				i0 + li,
				y0 + b + li,
				Z_FLUSH0,
				i1 - li,
				y1 - b - li,
				z2,
				mat and "Mat" or "InlayCentre",
				not mat
			)
		end
	end
	local C, cd = Plan.CORE, Plan.CORE_DOOR
	local r = { cd[1], C[2] - D.ENTRANCE_MAT_D, cd[2], C[2] }
	ring(S, "MatLine", r, l, Z_FLUSH1)
	S:box("Inlays", "Mat", r[1] + l, r[2] + l, Z_FLUSH0, r[3] - l, r[4] - l, Z_FLUSH1, "Mat", false)
end

-- ---------------------------------------------------------------- I5 cladding

-- I5 on the nine main-floor columns, decor no further out than the columns' rings (COL_R + CLAD_PROUD, 5c2's R8): a
-- black-stone base with a brass band on it, and a brass band on the wall datum. The cruciform's bands are closed
-- runs round its outline; its base is three boxes (the north-south arm, then the east-west arm's two halves).
local function cladding(S: Spec)
	local zM = Plan.Z_MAIN
	local p = D.CLAD_PROUD
	local zBase = zM + D.CLAD_BASE_H
	local bands = {
		{ zBase, zBase + D.CLAD_BAND_H },
		{ zM + D.CLAD_BAND_UPPER - D.CLAD_BAND_H, zM + D.CLAD_BAND_UPPER },
	}
	for _, c in Plan.COLS do
		local r = Plan.COL_R + p
		S:cyl("ColumnCladding", "ColumnBase", c[1], c[2], zM, zBase, r, "ColumnBase", true)
		for _, band in bands do
			S:cyl("ColumnCladding", "ColumnBand", c[1], c[2], band[1], band[2], r, "ArchTrim", true)
		end
	end
	local cx, cy = Plan.CROSS[1], Plan.CROSS[2]
	local a, s = Plan.CROSS_ARM / 2 + p, Plan.CROSS_SPAN / 2 + p
	S:box("ColumnCladding", "CrossBase", cx - a, cy - s, zM, cx + a, cy + s, zBase, "ColumnBase", true)
	S:box("ColumnCladding", "CrossBase", cx - s, cy - a, zM, cx - a, cy + a, zBase, "ColumnBase", true)
	S:box("ColumnCladding", "CrossBase", cx + a, cy - a, zM, cx + s, cy + a, zBase, "ColumnBase", true)
	-- the bands' centre line, half their width off the cross's faces, round its twelve corners
	local ai, si = Plan.CROSS_ARM / 2 + p / 2, Plan.CROSS_SPAN / 2 + p / 2
	local outline = {
		{ cx + si, cy - ai },
		{ cx + si, cy + ai },
		{ cx + ai, cy + ai },
		{ cx + ai, cy + si },
		{ cx - ai, cy + si },
		{ cx - ai, cy + ai },
		{ cx - si, cy + ai },
		{ cx - si, cy - ai },
		{ cx - ai, cy - ai },
		{ cx - ai, cy - si },
		{ cx + ai, cy - si },
		{ cx + ai, cy - ai },
	}
	for _, band in bands do
		S:run(
			"ColumnCladding",
			"CrossBand",
			outline,
			{ across = p, z0 = band[1], z1 = band[2] },
			"ArchTrim",
			true,
			{ closed = true }
		)
	end
end

-- ---------------------------------------------------------------- I6 services

-- I6 points: the grid SERVICE_PITCH apart from SERVICE_ORIGIN over the indoor main floor (west of the portal, and
-- the wing). A point inside a raft hangs under it, moved along x onto the nearest slat, when it is clear of the
-- fascias and the cut-outs (else it is left out); any other point is on the soffit. Left out too: the core, the
-- restroom block, the light shaft, the kitchen's cooking line (its trough hood), the columns, and anything within
-- SERVICE_CLEAR of a hood's rod. Returns { x, y, z, i, j } with the grid indices.
function Architecture.servicePoints(): { { number } }
	local m = D.SERVICE_GRILLE / 2
	local skip: { Rect } = { Plan.CORE, Plan.RR_BLOCK_MAIN, Plan.SHAFT, Plan.KITCHEN_WEST }
	local cx, cy = Plan.CROSS[1], Plan.CROSS[2]
	local a, s = Plan.CROSS_ARM / 2, Plan.CROSS_SPAN / 2
	table.insert(skip, { cx - a, cy - s, cx + a, cy + s })
	table.insert(skip, { cx - s, cy - a, cx + s, cy + a })
	local rods: { Point } = {}
	for _, list in
		{
			Plan.DINING_SOUTH,
			Plan.DINING_NORTH,
			Plan.DINING_NORTH_BANQUETTE,
			Plan.DINING_WING,
			Plan.DINING_BOOTHS,
			Plan.DINING_SOBANS,
		}
	do
		for _, t in list do
			table.insert(rods, { t[1], t[2] })
		end
	end
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local regions = { { G, G, Plan.INT_X, w }, { Plan.PORTAL_X1, G, w, w } }
	local out: { { number } } = {}
	local n = math.floor((Plan.PLATE - D.SERVICE_ORIGIN) / D.SERVICE_PITCH)
	for j = 0, n do
		local y = D.SERVICE_ORIGIN + j * D.SERVICE_PITCH
		for i = 0, n do
			local x = D.SERVICE_ORIGIN + i * D.SERVICE_PITCH
			local ok = false
			for _, r in regions do
				ok = ok or inside(r, x, y, -m)
			end
			for _, r in skip do
				ok = ok and not inside(r, x, y, m)
			end
			for _, c in Plan.COLS do
				ok = ok and math.sqrt((x - c[1]) ^ 2 + (y - c[2]) ^ 2) > Plan.COL_R + m
			end
			local z, px = Plan.Z_SOFFIT, x
			if ok then
				for _, r in Plan.RAFTS do
					if inside(r, x, y, 0) then
						px = r[1] + Plan.SLAT_PITCH * math.floor((x - r[1]) / Plan.SLAT_PITCH + 0.5)
						local f = D.FASCIA_T
						ok = inside({ r[1] + f, r[2] + f, r[3] - f, r[4] - f }, px, y, -m)
						for _, h in Plan.RAFT_CUTOUTS do
							ok = ok and not inside(h, px, y, f + m)
						end
						z = Plan.Z_RAFT
					end
				end
			end
			if ok then
				for _, r in rods do
					ok = ok and math.sqrt((px - r[1]) ^ 2 + (y - r[2]) ^ 2) >= D.SERVICE_CLEAR
				end
			end
			if ok then
				table.insert(out, { px, y, z, i, j })
			end
		end
	end
	return out
end

-- I6 fixtures (Fitout.ceilingService, as HWA lower's): half the points a sprinkler, the rest in turn a supply
-- diffuser, a speaker and a smoke detector. A chunk per grid row.
local SERVICE_KINDS = { "diffuser", "speaker", "detector" }
local function services(S: Spec)
	for _, p in Architecture.servicePoints() do
		local i, j = p[4], p[5]
		local kind = (i + j) % 2 == 0 and "sprinkler" or SERVICE_KINDS[((i + j - 1) // 2) % #SERVICE_KINDS + 1]
		local piece: ServicePiece = {
			kind = "service",
			chunk = "Services_" .. j,
			name = "Service_" .. p[1] .. "_" .. p[2],
			service = kind,
			x = p[1],
			y = p[2],
			z = p[3],
			lock = true,
		}
		table.insert(S.list, piece)
	end
end

-- ---------------------------------------------------------------- build

-- Every piece of the main floor's architecture detail, as plain data (see Spec).
function Architecture.plan(): { Piece }
	local S = newSpec()
	walls(S)
	hardware(S)
	cladding(S)
	thresholds(S)
	inlays(S)
	mullionDetail(S)
	services(S)
	return S.list
end

-- The main floor's architecture detail into f: a chunk per kind (and per facade path and service row), every piece
-- decor, the structural ones locked as they are built.
function Architecture.main(f: Instance)
	local order: { string } = {}
	local chunks: { [string]: { Piece } } = {}
	for _, p in Architecture.plan() do
		if not chunks[p.chunk] then
			chunks[p.chunk] = {}
			table.insert(order, p.chunk)
		end
		table.insert(chunks[p.chunk], p)
	end
	local opts = { decor = true }
	local serviceFinish = { trim = F.ServiceTrim, body = F.ServiceBody, grille = F.ServiceGrille }
	for _, name in order do
		local m, flush = Kit.chunk(name)
		for _, p in chunks[name] do
			local finish = if p.kind == "service" then nil else F[p.finish]
			local parts
			if p.kind == "run" then
				local o = table.clone(p.opts) :: DecorOpts
				o.decor = true
				parts = Kit.run(m, p.name, p.points, p.section, finish, o)
			elseif p.kind == "box" then
				local r = p.r
				parts = { Kit.box(m, p.name, r[1], r[2], r[3], r[4], r[5], r[6], finish, opts) }
			elseif p.kind == "cyl" then
				parts = { Kit.cylinder(m, p.name, p.cx, p.cy, p.z0, p.z1, p.r, finish, opts) }
			elseif p.kind == "tube" then
				local a, b = p.a, p.b
				parts = { Kit.tube(m, p.name, a[1], a[2], a[3], b[1], b[2], b[3], p.r, finish, opts) }
			else
				-- Fitout.ceilingService builds and locks its own parts (fixed to the ceiling face), as HWA lower's
				local service = Instance.new("Model")
				service.Name = p.name
				Fitout.ceilingService(service, p.service, p.x, p.y, p.z, serviceFinish)
				service.Parent = m
				parts = {}
			end
			if p.lock then
				for _, part in parts do
					Kit.structural(part)
				end
			end
		end
		flush(f)
	end
end

return Architecture
