--!strict
-- The data model and path geometry of Architecture's plan (Build/Architecture, phase 5c3): the face and path types, the
-- helpers that cut, split and centre a path of wall segments (sizes from Kit.Detail), the piece types (a typed union
-- tagged by `kind`) and Spec, the list a section's builder appends pieces to. No Roblox API, so the offline
-- architecture test audits exactly what Architecture.plan describes.
--
-- Contract:
--   ArchitectureSpec.newSpec() -> Spec: an empty list; its methods run, box, cyl, tube and segBox append one piece
--   each to spec.list (the order they are called in).
--   ArchitectureSpec.onSeg(face, a, o) -> Point: the plan point at `a` along a face, o into the room off it.
--   ArchitectureSpec.subtract(a0, a1, cuts) -> {Span}: [a0, a1] less the cut ranges, sorted.
--   ArchitectureSpec.touching(seg, rect, reach) -> Span?: the along range a rect covers on a segment's face.
--   ArchitectureSpec.splitPath(path) -> {Path}: the path less each segment's cuts, as continuous paths.
--   ArchitectureSpec.centreLine(path, o) -> {Point}: the path's line o into the room, with its marks and corners.
--   Types: Point, Rect, Span, Face, Seg, Path, ServicePiece, Piece and Spec.
-- Mirror of studio/build/Build/ArchitectureSpec.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Facade = require(script.Parent.Facade)
local D = Kit.Detail

local ArchitectureSpec = {}

export type Point = Facade.Point
-- A plan rect {x0, y0, z0..}: {x0, y0, x1, y1} (a box's spec carries z0 and z1 in it too: {x0, y0, z0, x1, y1, z1}).
export type Rect = { number }
-- A range {from, to} along a face.
export type Span = { number }
-- A face a piece stands on: its axis, the fixed other coordinate c and the room side out.
export type Face = { axis: string, c: number, out: number }
-- A path's segment (see "A path is a list of segments" below).
export type Seg = {
	axis: string,
	c: number,
	out: number,
	a0: number,
	a1: number,
	h: number?,
	cuts: { Span }?,
	marks: { number }?,
}
export type Path = { Seg }

-- The plan point at `a` along segment s, o into the room off its face.
local function onSeg(s: Face, a: number, o: number): Point
	if s.axis == "x" then
		return { a, s.c + s.out * o }
	end
	return { s.c + s.out * o, a }
end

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
-- Piece specs: { kind = "run", chunk, name, points, section, opts, finish (a Kit.Finish key), lock },
-- { kind = "box", chunk, name, r = {x0, y0, z0, x1, y1, z1}, finish, lock },
-- { kind = "cyl", chunk, name, cx, cy, z0, z1, r, finish, lock } (upright),
-- { kind = "tube", chunk, name, a = {x, y, z}, b = {x, y, z}, r, finish, lock } and
-- { kind = "service", chunk, name, service (Fitout.ceilingService's kind), x, y, z, lock } (Fitout's own parts).
local Spec = {}
Spec.__index = Spec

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
export type ServicePiece = {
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
export type Spec = typeof(setmetatable({} :: { list: { Piece } }, Spec))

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

ArchitectureSpec.newSpec = newSpec
ArchitectureSpec.onSeg = onSeg
ArchitectureSpec.subtract = subtract
ArchitectureSpec.touching = touching
ArchitectureSpec.splitPath = splitPath
ArchitectureSpec.centreLine = centreLine

return ArchitectureSpec
