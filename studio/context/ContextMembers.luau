--!strict
-- The context kit's structural members (the tower recipes build with them): a floor plate as a vertical box, a
-- vertical triangular prism, square-section bars from point to point, a ring beam round an outline, vertical fins on
-- a face, bars through points at each height, a chamfered square's outline and prisms, the breakpoints on the floor
-- grid, and whether two outlines are the same. Each splits its parts at ContextGeom.MAX_PART.
--
-- Contract:
--   ContextMembers.plate(m, name, p, z0, z1, finish, grow?, mass?)       a floor plate p = {c, hx, hy, yaw} as a box,
--                                                                          grown by `grow`; with `mass` also no taller
--                                                                          than JOINT_ASPECT times its larger side
--   ContextMembers.prism(m, name, tri, z0, z1, finish)                   a vertical prism on the plan right triangle
--   ContextMembers.line(m, name, a, b, w, finish)                        a square-section bar from plan point a to b
--   ContextMembers.beam(m, name, a, b, w, d, nrm, finish)                a bar with a w x d section, d along nrm
--   ContextMembers.span(f, depth) -> (a0, a1)                            the extent along face f of one ring side
--   ContextMembers.ring(m, name, p, grow, depth, z0, z1, finish)         a ring beam round the outline p
--   ContextMembers.louvres(m, name, f, z0, z1, step, w, d0, d1, finish, clear?, skip?)   vertical fins on face f
--   ContextMembers.ribs(m, name, zs, pts, w, finish)                     bars through pts(z, side) at each height
--   ContextMembers.chamfered(c, h, ch, gi) -> (rects, prisms)            a chamfered square's slab-edge outline and
--                                                                          its chamfer prisms
--   ContextMembers.bands(z0, z1, floors, cuts?) -> { number }            breakpoints on the floor grid
--   ContextMembers.samePieces(a, b) -> boolean                           whether two outlines' pieces are equal
-- ModuleScript at ServerStorage.DalbitContext.ContextMembers. Mirror of studio/context/ContextMembers.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Geom = require("./ContextGeom")
local Types = require("./ContextTypes")

type Finish = Types.Finish
type Pt = Types.Pt
type Piece = Types.Piece
type Face = Types.Face

local KD = Kit.Detail
local OPT, MAX_PART, FLOOR = Geom.OPT, Geom.MAX_PART, Geom.FLOOR
local faces, onFace, finPositions, partAt, lerp = Geom.faces, Geom.onFace, Geom.finPositions, Geom.partAt, Geom.lerp

local ContextMembers = {}

-- A floor plate p = {c, hx, hy, yaw} as a vertical box from z0 to z1, grown by `grow` on every
-- side, split into parts no taller than MAX_PART; with `mass`, also each shorter than
-- Kit.Detail.JOINT_ASPECT times its larger side, so a glass mass never reads as a linear member (a
-- bar) and two crossed masses (a star's squares) are not a lapped joint.
function ContextMembers.plate(
	m: Instance,
	name: string,
	p: Piece,
	z0: number,
	z1: number,
	finish: Finish,
	grow: number?,
	mass: boolean?
)
	local g = grow or 0
	local n = math.ceil((z1 - z0) / MAX_PART)
	if mass then
		n = math.max(n, math.floor((z1 - z0) / (KD.JOINT_ASPECT * 2 * (math.max(p.hx, p.hy) + g))) + 1)
	end
	local h = (z1 - z0) / n
	for i = 0, n - 1 do
		Kit.boxAt(
			m,
			name,
			p.c[1],
			p.c[2],
			z0 + (i + 0.5) * h,
			2 * (p.hx + g),
			2 * (p.hy + g),
			h,
			p.yaw or 0,
			finish,
			OPT
		)
	end
end

-- Vertical triangular prism on the plan right triangle {A, B, C} (right angle at A) from z0 to z1,
-- as WedgeParts no taller than MAX_PART. A WedgePart fills the half of its box under the face from
-- its front-bottom edge (-Z, -Y) to its back-top edge (+Z, +Y), so its right-angle edge is the
-- back-bottom one: here local X runs vertical, +Y from A toward C and -Z from A toward B.
function ContextMembers.prism(m: Instance, name: string, tri: { Pt }, z0: number, z1: number, finish: Finish)
	local A, B, C = tri[1], tri[2], tri[3]
	local ly = Vector3.new(C[1] - A[1], 0, A[2] - C[2])
	local lz = Vector3.new(A[1] - B[1], 0, B[2] - A[2])
	local n = math.ceil((z1 - z0) / MAX_PART)
	local h = (z1 - z0) / n
	for i = 0, n - 1 do
		local pos = Kit.world((B[1] + C[1]) / 2, (B[2] + C[2]) / 2, z0 + (i + 0.5) * h)
		partAt(
			m,
			name,
			CFrame.fromMatrix(pos, ly.Unit:Cross(lz.Unit), ly.Unit, lz.Unit),
			Vector3.new(h, ly.Magnitude, lz.Magnitude),
			finish,
			"WedgePart"
		)
	end
end

-- Square-section bar `w` thick from plan point a to b ({x, y, z}), split into parts no longer
-- than MAX_PART.
function ContextMembers.line(m: Instance, name: string, a: { number }, b: { number }, w: number, finish: Finish)
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	local n = math.ceil(len / MAX_PART)
	for i = 0, n - 1 do
		local t0, t1 = i / n, (i + 1) / n
		Kit.segment(
			m,
			name,
			lerp(a[1], b[1], t0),
			lerp(a[2], b[2], t0),
			lerp(a[3], b[3], t0),
			lerp(a[1], b[1], t1),
			lerp(a[2], b[2], t1),
			lerp(a[3], b[3], t1),
			w,
			finish,
			OPT
		)
	end
end

-- Bar from plan point a to b ({x, y, z}) with a w x d section, its d side along the plan unit
-- direction nrm; split like line.
function ContextMembers.beam(
	m: Instance,
	name: string,
	a: { number },
	b: { number },
	w: number,
	d: number,
	nrm: Pt,
	finish: Finish
)
	local up = Vector3.new(nrm[1], 0, -nrm[2])
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	local n = math.ceil(len / MAX_PART)
	for i = 0, n - 1 do
		local t0, t1 = i / n, (i + 1) / n
		local pa = Kit.world(lerp(a[1], b[1], t0), lerp(a[2], b[2], t0), lerp(a[3], b[3], t0))
		local pb = Kit.world(lerp(a[1], b[1], t1), lerp(a[2], b[2], t1), lerp(a[3], b[3], t1))
		partAt(m, name, CFrame.lookAt((pa + pb) / 2, pb, up), Vector3.new(w, d, (pb - pa).Magnitude), finish)
	end
end

-- The extent along face f (a0, a1) of one side of a ring of members `depth` deep inside the outline:
-- the sides along the outline's x run corner to corner, the others stop on their inner faces, so the
-- corners butt flush with no overlap.
function ContextMembers.span(f: Face, depth: number): (number, number)
	local e = f.ux and 0 or depth
	return -f.h + e, f.h - e
end

-- Ring beam round the outline p ({c, hx, hy, yaw}) grown by `grow`: four boxes `depth` deep inside
-- that line, from z0 to z1, butting at the corners (span).
function ContextMembers.ring(
	m: Instance,
	name: string,
	p: Piece,
	grow: number,
	depth: number,
	z0: number,
	z1: number,
	finish: Finish
)
	for _, f in faces(p.c, p.hx + grow, p.hy + grow, p.yaw) do
		local a0, a1 = ContextMembers.span(f, depth)
		onFace(m, name, f, a0, a1, -depth, 0, z0, z1, finish)
	end
end

-- Vertical fins on face f every `step` (corners excluded; with `clear`, none within clear * f.h of
-- the face centre, where another piece of the outline covers it; with `skip`, another family's
-- fin step on the face, none on its fins: finPositions), `w` wide, d0..d1 out from the face, from
-- z0 to z1, split like plate.
function ContextMembers.louvres(
	m: Instance,
	name: string,
	f: Face,
	z0: number,
	z1: number,
	step: number,
	w: number,
	d0: number,
	d1: number,
	finish: Finish,
	clear: number?,
	skip: number?
)
	if z1 <= z0 then
		return
	end
	local n = math.ceil((z1 - z0) / MAX_PART)
	local h = (z1 - z0) / n
	for _, a in finPositions(f.h, step, skip) do
		if clear == nil or math.abs(a) >= clear * f.h then
			for i = 0, n - 1 do
				onFace(m, name, f, a - w / 2, a + w / 2, d0, d1, z0 + i * h, z0 + (i + 1) * h, finish)
			end
		end
	end
end

-- Bars through the points pts(z, side) (a list of plan points; side 1 just above z, -1 just below,
-- for outlines that step at z) at each height in zs: bar i runs from pts(zs[j])[i] to
-- pts(zs[j + 1])[i]. Bars follow tapers, folds and twists.
function ContextMembers.ribs(
	m: Instance,
	name: string,
	zs: { number },
	pts: (number, number) -> { Pt },
	w: number,
	finish: Finish
)
	for j = 1, #zs - 1 do
		local a, b = pts(zs[j], 1), pts(zs[j + 1], -1)
		for i, p in a do
			ContextMembers.line(m, name, { p[1], p[2], zs[j] }, { b[i][1], b[i][2], zs[j + 1] }, w, finish)
		end
	end
end

-- Chamfered square of half side h and chamfer leg ch round c: the slab-edge outline as two crossed
-- rects (their exterior faces marked), and the four chamfer prisms on the glass line gi inside it.
function ContextMembers.chamfered(c: Pt, h: number, ch: number, gi: number): ({ Piece }, { Piece })
	local rects: { Piece } = {
		{ c = c, hx = h, hy = h - ch, faces = { false, false, true, true } },
		{ c = c, hx = h - ch, hy = h, faces = { true, true, false, false } },
	}
	local prisms: { Piece } = {}
	local k = h - ch - gi
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			table.insert(prisms, {
				c = c,
				hx = 0,
				hy = 0,
				prism = {
					{ c[1] + sx * k, c[2] + sy * k },
					{ c[1] + sx * (h - gi), c[2] + sy * k },
					{ c[1] + sx * k, c[2] + sy * (h - gi) },
				},
			})
		end
	end
	return rects, prisms
end

-- Breakpoints from z0 to z1 on the floor grid: `floors` floors per band, and every height in
-- `cuts` (where an outline changes).
function ContextMembers.bands(z0: number, z1: number, floors: number, cuts: { number }?): { number }
	local out, z = { z0 }, z0
	local cutList: { number } = cuts or {}
	while z < z1 do
		local nz = z + FLOOR * floors
		for _, cz in cutList do
			if cz > z and cz < nz then
				nz = cz
			end
		end
		z = math.min(nz, z1)
		table.insert(out, z)
	end
	return out
end

function ContextMembers.samePieces(a: { Piece }, b: { Piece }): boolean
	if #a ~= #b then
		return false
	end
	for i, p in a do
		local q = b[i]
		local pp, qp = p.prism, q.prism
		if pp ~= nil or qp ~= nil then
			if pp == nil or qp == nil then
				return false
			end
			for v = 1, 3 do
				if pp[v][1] ~= qp[v][1] or pp[v][2] ~= qp[v][2] then
					return false
				end
			end
		elseif p.c[1] ~= q.c[1] or p.c[2] ~= q.c[2] or p.hx ~= q.hx or p.hy ~= q.hy or p.yaw ~= q.yaw then
			return false
		end
	end
	return true
end

return ContextMembers
