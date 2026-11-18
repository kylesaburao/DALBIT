--!strict
-- A shaft segment of a context tower and the floor line it and the stack are built from: a floor line at z round
-- outline pieces (a slab edge per piece, spandrels, lit window panels with people) and a segment between two heights
-- (glass mass, fins, corner piers and a slab edge per floor). Built with Context.Finish, which Context hands in
-- (ContextShaft.new(F); a sibling can't require Context).
--
-- Contract:
--   ContextShaft.new(F: Finishes) -> Shaft
--   Shaft.floorLine(m, dm, pieces, z, T, rng, canLight, below?, grid?, skip?)
--     one floor line at z: a slab edge per piece into m; into dm a spandrel per piece of the floor below (`below`,
--     default pieces) and, when `canLight` and the floor draws lit, lit window panels with people on the exterior
--     faces. A lit panel's ends lie on the face's member grid (`grid` and `skip`, as finPositions spaces them;
--     default T.fin_step) halved down to about the lit pitch, so each person stands inside one bay of that grid.
--   Shaft.segment(m, s)
--     a shaft between s.z0 and s.z1: glass mass, fins, corner piers and a slab edge per floor into m; the
--     fine-detail families (mullions, spandrels, lit panels, people) into s.dm, a separate "_Detail" model a client
--     LOD switch can hide. s = ContextTypes.SegmentSpec
-- ModuleScript at ServerStorage.DalbitContext.ContextShaft. Mirror of studio/context/ContextShaft.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Geom = require("./ContextGeom")
local Types = require("./ContextTypes")

type Finishes = Types.Finishes
type Piece = Types.Piece
type ShaftTier = Types.ShaftTier
type SegmentSpec = Types.SegmentSpec

export type Shaft = {
	floorLine: (
		m: Instance,
		dm: Instance,
		pieces: { Piece },
		z: number,
		T: ShaftTier,
		rng: Random,
		canLight: boolean,
		below: { Piece }?,
		grid: number?,
		skip: number?
	) -> (),
	segment: (m: Instance, s: SegmentSpec) -> (),
}

local P = Kit.Palette
local SET, FLOOR, DT = Geom.SET, Geom.FLOOR, Geom.DT
local tall, slab, faces, onFace, finPositions = Geom.tall, Geom.slab, Geom.faces, Geom.onFace, Geom.finPositions

local ContextShaft = {}

function ContextShaft.new(F: Finishes): Shaft
	-- One floor line at z round the outline pieces ({c, hx, hy, yaw, faces, clear}; faces, when
	-- given, marks the exterior faces by index, the rest lie inside the mass; clear, when given,
	-- keeps lit panels beyond clear * the half face from its centre, where other pieces cover it):
	-- a slab edge per piece into m; into dm a spandrel per piece of the floor below (`below`, where
	-- the outline changes at the line; default pieces) and, when `canLight` and the floor draws lit,
	-- lit window panels with people on the exterior faces. A lit panel's ends lie on the face's member
	-- grid (`grid`, the step of the finest members on it, and `skip`, another family's step they split,
	-- spaced as finPositions spaces them; default T.fin_step) halved down to about L.lit_pitch, so an end falls on a member's centre line or clear of
	-- it, never level with its side; each person stands inside one bay of that grid.
	local function floorLine(
		m: Instance,
		dm: Instance,
		pieces: { Piece },
		z: number,
		T: ShaftTier,
		rng: Random,
		canLight: boolean,
		below: { Piece }?,
		grid: number?,
		skip: number?
	)
		local gi = T.glass_in
		local L = DT.floor
		local gridStep: number = grid or T.fin_step
		for _, p in pieces do
			slab(m, "SlabEdge", p.c, p.hx + T.slab_out, p.hy + T.slab_out, z - L.edge, z + L.edge, F.SlabEdge, p.yaw)
		end
		if T.spandrel > 0 then
			for _, p in below or pieces do
				slab(
					dm,
					"Spandrel",
					p.c,
					p.hx - gi + L.spandrel_out,
					p.hy - gi + L.spandrel_out,
					z - L.edge - T.spandrel,
					z - L.edge,
					P.Fin,
					p.yaw
				)
			end
		end
		if canLight and rng:NextNumber() < T.lit then
			local lz0, lz1 = z + L.edge, z + FLOOR - L.edge - T.spandrel
			for _, p in pieces do
				for i, f in faces(p.c, p.hx, p.hy, p.yaw) do
					if not p.faces or p.faces[i] then
						local a, b
						if p.clear then
							a = rng:NextNumber(p.clear * f.h + L.lit_gap, f.h - gi * 2 - L.lit_min)
							b = math.min(f.h - gi * 2, a + rng:NextNumber(f.h * L.lit_len[1], f.h * L.lit_len[2]))
							if rng:NextNumber() < 0.5 then
								a, b = -b, -a
							end
						else
							a = rng:NextNumber(-f.h + gi * 2, f.h * L.lit_start)
							b = math.min(f.h - gi * 2, a + rng:NextNumber(f.h * L.lit_len[1], f.h * L.lit_len[2]))
						end
						-- both ends move inward to the grid, counted from the face's end as finPositions counts; a
						-- panel shorter than a step is left out
						local n = math.max(1, math.floor(2 * f.h / gridStep + 0.5))
						if skip then
							local bays = math.max(1, math.floor(2 * f.h / skip + 0.5))
							n = bays * math.max(1, math.floor(n / bays + 0.5))
						end
						local step = 2 * f.h / n
						-- halved while the halves stay at least lit_pitch
						while step / 2 >= L.lit_pitch do
							step /= 2
						end
						a = -f.h + math.ceil((a + f.h) / step) * step
						b = -f.h + math.floor((b + f.h) / step) * step
						if b > a then
							onFace(dm, "Lit", f, a, b, -gi, -gi + L.lit_t, lz0, lz1, P.Glow)
							-- each person stands in one bay of the grid, centred, no wider than the bay less a
							-- member's half width and a coplanar step at each side, so no fin, mullion, groove or
							-- louvre (on the grid, none wider than T's fins or mullions) passes through a figure
							local bays = math.floor((b - a) / step + 0.5)
							local room = step - 2 * (math.max(T.fin_w, T.fin2_w) / 2 + SET)
							for _ = 1, T.people do
								local q = a + (rng:NextInteger(1, bays) - 1 / 2) * step
								local w = math.min(rng:NextNumber(L.person_w[1], L.person_w[2]), room)
								local ph = rng:NextNumber(L.person_h[1], L.person_h[2])
								onFace(
									dm,
									"Person",
									f,
									q - w / 2,
									q + w / 2,
									-gi + L.lit_t,
									-gi + L.person_d,
									lz0,
									lz0 + ph,
									P.Hood
								)
							end
						end
					end
				end
			end
		end
	end

	-- A shaft segment between z0 and z1: glass mass, fins, corner piers and a slab edge per floor
	-- into m; the fine-detail families (mullions, spandrels, lit panels, people) into s.dm, a
	-- separate "_Detail" model a client LOD switch can hide. The glass runs the full height; the piers
	-- stop a coplanar step short of both ends and the fins two, and the fins stand a step inside the
	-- piers' outer faces, so no two of them share an end or a face where they overlap.
	-- s = {c, hx, hy, z0, z1, T (detail values, as CP.TIER), rng, dm}
	local function segment(m: Instance, s: SegmentSpec)
		local c, hx, hy, z0, z1, T = s.c, s.hx, s.hy, s.z0, s.z1, s.T
		local gi = T.glass_in
		tall(m, "Glass", c[1] - hx + gi, c[2] - hy + gi, z0, c[1] + hx - gi, c[2] + hy - gi, z1, F.TowerGlass)
		for _, f in faces(c, hx, hy) do
			for _, a in finPositions(f.h, T.fin_step) do
				onFace(m, "Fin", f, a - T.fin_w / 2, a + T.fin_w / 2, -T.fin_d, -SET, z0 + 2 * SET, z1 - 2 * SET, P.Fin)
			end
			if T.fin2_step > 0 then
				for _, a in finPositions(f.h, T.fin2_step, T.fin_step) do
					onFace(s.dm, "Mullion", f, a - T.fin2_w / 2, a + T.fin2_w / 2, -gi, -gi + T.fin2_d, z0, z1, P.Fin)
				end
			end
		end
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				tall(
					m,
					"Pier",
					c[1] + sx * hx - (sx > 0 and gi * 2 or 0),
					c[2] + sy * hy - (sy > 0 and gi * 2 or 0),
					z0 + SET,
					c[1] + sx * hx + (sx < 0 and gi * 2 or 0),
					c[2] + sy * hy + (sy < 0 and gi * 2 or 0),
					z1 - SET,
					P.Concrete
				)
			end
		end
		local z = z0 + FLOOR
		local piece = { { c = c, hx = hx, hy = hy } }
		while z < z1 do
			floorLine(m, s.dm, piece, z, T, s.rng, z + FLOOR < z1)
			z += FLOOR
		end
	end

	return { floorLine = floorLine, segment = segment }
end

return ContextShaft
