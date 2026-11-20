--!strict
-- Four of the skyline's towers drawn from living things and their gardens: Dragon Garden (twisting plates round a
-- sky-garden knot), Lotus Star (an octagram plan opening to a sixteen-pointed one), Bamboo Prism (four triangular
-- culms with node rings) and Garden Breaks (louvred shaft opening into sky forests). Each recipe builds one
-- ContextPlan design into the tower's chunk models.
--
-- Contract:
--   ContextDesignsNature.new(deps: Recipe.Deps) -> DesignsNature
--   DesignsNature.dragon_garden, .lotus_star, .bamboo_prism, .garden_breaks
--     (k: TowerBuild, D: the design's values) -> ()
-- ModuleScript at ServerStorage.DalbitContext.ContextDesignsNature. Mirror of studio/context/ContextDesignsNature.luau
-- in the project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local Geom = require("./ContextGeom")
local Members = require("./ContextMembers")
local Recipes = require("./ContextRecipe")
local Types = require("./ContextTypes")

type Deps = Recipes.Deps
type Recipe = Recipes.Recipe
type Design = Types.Design
type TowerBuild = Types.TowerBuild
type Piece = Types.Piece
type Pt = Types.Pt
type Face = Types.Face
type Finish = Types.Finish
type Crown = Types.Crown

export type DesignsNature = {
	dragon_garden: Recipe,
	lotus_star: Recipe,
	bamboo_prism: Recipe,
	garden_breaks: Recipe,
}

local P = Kit.Palette
local OPT = Geom.OPT
local SET = Geom.SET
local FLOOR = Geom.FLOOR
local slab = Geom.slab
local faces = Geom.faces
local partAt = Geom.partAt
local lerp = Geom.lerp
local turn = Geom.turn
local plate = Members.plate
local prism = Members.prism
local line = Members.line
local ring = Members.ring
local louvres = Members.louvres
local bands = Members.bands

local ContextDesignsNature = {}

function ContextDesignsNature.new(deps: Deps): DesignsNature
	local F = deps.F
	local stack = deps.stack
	local garden = deps.garden

	-- A finish by name: a context finish, else a palette entry.
	local function fin(name: string): Finish
		return F[name] or P[name]
	end

	-- Dragon Garden: square plates that twist one way from the base up to a mid-height sky-garden
	-- knot, then back the other way above it; open garden breaks along the shaft; corner spines
	-- tracing the twist; an open crown frame of ring beams and posts that keeps turning.
	local function dragon_garden(k: TowerBuild, D: Design)
		local T, c, t, G = k.T, k.c, k.t, CP.GROUND_Z
		local s = math.min(k.hx, k.hy)
		local C = D.crown
		local zc = t.top - C.h
		local z0 = D.twist_from
		local zk = z0 + math.floor((zc - z0) * D.knot / FLOOR) * FLOOR
		local zk1 = zk + D.knot_h
		local function yaw(z: number): number
			if z <= z0 then
				return 0
			elseif z <= zk then
				return D.twist * (z - z0) / (zk - z0)
			elseif z <= zk1 then
				return D.twist
			end
			return D.twist * (1 - (z - zk1) / (zc - zk1))
		end
		local function plateAt(z: number): Piece
			local h = s * lerp(D.side, D.side_top, (z - G) / (zc - G))
			return { c = c, hx = h, hy = h, yaw = yaw(z) }
		end
		local breaks = {}
		for _, g in D.gardens do
			table.insert(breaks, { g, g + D.garden_h, false })
		end
		table.insert(breaks, { zk, zk1, true })
		table.sort(breaks, function(a, b)
			return a[1] < b[1]
		end)
		local z = G
		local function shaft(z1: number)
			stack(k, {
				zs = bands(z, z1, 1),
				glass = F.TowerGlass,
				shape = function(zz: number): { Piece }
					return { plateAt(zz) }
				end,
			})
		end
		for _, b in breaks do
			shaft(b[1])
			local knot = b[3]
			garden(k.m, {
				p = plateAt(b[1]),
				z0 = b[1],
				z1 = b[2],
				deck = D.deck,
				core = knot and D.knot_core or D.core,
				cols = D.cols,
				col_r = D.col_r,
				trees = knot and D.knot_trees or D.trees,
				tree = D.tree,
				rng = k.rng,
			})
			z = b[2]
		end
		shaft(zc)
		local hz = {}
		for zz = z0, zc - 1, D.helix * FLOOR do
			table.insert(hz, zz)
		end
		table.insert(hz, zc)
		local function cornersAt(p: Piece, grow: number): { Pt }
			local out: { Pt } = {}
			for _, q in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
				local x, y = turn(q[1] * (p.hx + grow), q[2] * (p.hy + grow), p.yaw or 0)
				table.insert(out, { c[1] + x, c[2] + y })
			end
			return out
		end
		-- straight runs between the nodes; at each node between two runs a collar twice the spine's
		-- section, turned with the plate, takes the turn, and each run ends half way into it
		for j = 1, #hz - 1 do
			local a, b = cornersAt(plateAt(hz[j]), T.slab_out), cornersAt(plateAt(hz[j + 1]), T.slab_out)
			local dz = hz[j + 1] - hz[j]
			local t0 = j > 1 and D.spine / 2 / dz or 0
			local t1 = j + 1 < #hz and 1 - D.spine / 2 / dz or 1
			for i, p in a do
				local q = b[i]
				line(
					k.m,
					"Spine",
					{ lerp(p[1], q[1], t0), lerp(p[2], q[2], t0), lerp(hz[j], hz[j + 1], t0) },
					{ lerp(p[1], q[1], t1), lerp(p[2], q[2], t1), lerp(hz[j], hz[j + 1], t1) },
					D.spine,
					P.Fin
				)
			end
			if j > 1 then
				local pieceYaw = plateAt(hz[j]).yaw
				for _, p in a do
					Kit.boxAt(
						k.m,
						"SpineNode",
						p[1],
						p[2],
						hz[j],
						2 * D.spine,
						2 * D.spine,
						2 * D.spine,
						pieceYaw,
						P.Fin,
						OPT
					)
				end
			end
		end
		k.flush()
		k.open("Crown")
		local base = plateAt(zc)
		local baseYaw = base.yaw or 0
		slab(k.m, "Roof", c, base.hx + T.slab_out, base.hy + T.slab_out, zc, zc + C.beam, F.SlabEdge, baseYaw)
		local levels: { [number]: Piece }, lz: { number } = {}, {}
		for l = 0, C.levels do
			local zl = zc + l * C.h / C.levels
			local f = l / C.levels
			local p: Piece = {
				c = c,
				hx = base.hx * lerp(1, C.narrow, f),
				hy = base.hy * lerp(1, C.narrow, f),
				yaw = baseYaw + C.twist * f,
			}
			levels[zl] = p
			table.insert(lz, zl)
			if l > 0 then
				ring(k.m, "CrownRing", p, 0, C.beam, zl - C.beam, zl, P.Fin)
			end
		end
		-- a post between two levels runs from the roof's top (C.beam thick) or the lower ring's top (its
		-- level) to the upper ring's underside, on the line between the levels' corners
		for l = 1, #lz - 1 do
			local za, zb = lz[l], lz[l + 1]
			local a, b = cornersAt(levels[za], -C.post / 2), cornersAt(levels[zb], -C.post / 2)
			local t0, t1 = l == 1 and C.beam / (zb - za) or 0, 1 - C.beam / (zb - za)
			for i, p in a do
				local q = b[i]
				line(
					k.m,
					"CrownPost",
					{ lerp(p[1], q[1], t0), lerp(p[2], q[2], t0), lerp(za, zb, t0) },
					{ lerp(p[1], q[1], t1), lerp(p[2], q[2], t1), lerp(za, zb, t1) },
					C.post,
					P.Fin
				)
			end
		end
	end

	-- Lotus Star: an octagram plan (two squares, 0 and 45 degrees) in setback tiers that becomes a
	-- sixteen-pointed plan (four squares) in its upper part; stainless fins at every star point and
	-- stainless mullions on the exposed faces; a low stepped cap ringed by lotus petals opening out.
	local function lotus_star(k: TowerBuild, D: Design)
		local T, c, t, G = k.T, k.c, k.t, CP.GROUND_Z
		local s = math.min(k.hx, k.hy) * D.side
		local Cp = D.cap
		local zc = t.top - Cp.h
		local zm = math.floor(D.morph * t.top / FLOOR) * FLOOR
		local tops = {}
		for _, f in D.setbacks do
			table.insert(tops, math.floor(f * t.top / FLOOR) * FLOOR)
		end
		table.insert(tops, zc)
		local function scale(z: number): number
			for i, zt in tops do
				if z < zt then
					return D.scales[i]
				end
			end
			return D.scales[#D.scales]
		end
		local function yaws(z: number): { number }
			return z < zm and D.yaws8 or D.yaws16
		end
		local function shape(z: number): { Piece }
			local h = s * scale(z)
			local out: { Piece } = {}
			local ys = yaws(z)
			-- the squares ys[2] apart: a face shows from its corner in to where the next square's face
			-- crosses it, tan(45 - ys[2] / 2) of the half side from its centre
			local clear = math.tan(math.rad(45 - ys[2] / 2))
			for _, y in ys do
				table.insert(out, { c = c, hx = h, hy = h, yaw = y, clear = clear })
			end
			return out
		end
		local cuts = table.clone(tops)
		table.insert(cuts, zm)
		table.sort(cuts)
		stack(k, { zs = bands(G, zc, 1, cuts), glass = F.TowerGlass, shape = shape, grid = D.mullion })
		local stainless = P.Stainless
		local zs = { G }
		for _, cz in cuts do
			table.insert(zs, cz)
		end
		for j = 1, #zs - 1 do
			local za, zb = zs[j], zs[j + 1]
			local h = s * scale(za)
			local ys = yaws(za)
			local clear = math.tan(math.rad(45 - ys[2] / 2))
			for _, y in ys do
				for q = 0, 3 do
					local a = math.rad(y + 45 + 90 * q)
					local r = h * math.sqrt(2) + D.fin.d / 2 - D.fin.w
					plate(k.m, "StarFin", {
						c = { c[1] + math.cos(a) * r, c[2] + math.sin(a) * r },
						hx = D.fin.d / 2,
						hy = D.fin.w / 2,
						yaw = y + 45 + 90 * q,
					}, za, zb, stainless)
				end
				for _, f in faces(c, h, h, y) do
					louvres(
						k.dm,
						"Mullion",
						f,
						za,
						zb,
						D.mullion,
						T.fin2_w,
						-T.glass_in,
						-T.glass_in + T.fin2_d,
						stainless,
						clear
					)
				end
			end
		end
		k.flush()
		k.open("Crown")
		local ht = s * scale(zc - 1)
		local z = zc
		for _, f in Cp.discs do
			Kit.cylinder(k.m, "Cap", c[1], c[2], z, z + Cp.h * Cp.disc_h, ht * f, stainless, OPT)
			z += Cp.h * Cp.disc_h
		end
		local Pe = D.petal
		for ringI, tilt in Pe.tilt do
			for q = 0, Pe.n - 1 do
				local th = math.rad((q + (ringI - 1) / 2) * 360 / Pe.n)
				local out = Vector3.new(math.cos(th), 0, -math.sin(th))
				local axis = Vector3.yAxis * math.cos(math.rad(tilt)) + out * math.sin(math.rad(tilt))
				local r0 = ht * Pe.r
				local diag = Pe.size * math.sqrt(2)
				local foot = Kit.world(c[1] + math.cos(th) * r0, c[2] + math.sin(th) * r0, zc + Pe.z[ringI])
				partAt(
					k.m,
					"Petal",
					CFrame.fromMatrix(foot + axis * diag / 2, axis:Cross(out).Unit, axis)
						* CFrame.Angles(0, 0, math.rad(45)),
					Vector3.new(Pe.size, Pe.size, Pe.t),
					stainless
				)
			end
		end
	end

	-- Bamboo Prism: four triangular culms (WedgePart prisms, one per face) ending at stepped heights,
	-- each top cut at its own angle (smaller triangles stepping toward one of its corners); proud
	-- bamboo node rings every few floors round each culm's face and along the diagonals a taller
	-- culm shows above its neighbour, and fine vertical grooves.
	local function bamboo_prism(k: TowerBuild, D: Design)
		local T, c, t, G = k.T, k.c, k.t, CP.GROUND_Z
		local H = math.min(k.hx, k.hy) * D.side
		local g = H - T.glass_in
		local culms = {}
		local zs, zmin = { G }, math.huge
		for q, f in faces(c, H, H) do
			local A = { c[1], c[2] }
			local B = { c[1] + (f.n[1] - f.u[1]) * g, c[2] + (f.n[2] - f.u[2]) * g }
			local Cc = { c[1] + (f.n[1] + f.u[1]) * g, c[2] + (f.n[2] + f.u[2]) * g }
			-- the full culm stops where its cut begins, the cut's height below the culm's top
			local zq = math.floor(D.culms[q] * t.top / FLOOR) * FLOOR - D.cuts[q].h
			table.insert(culms, { tri = { A, B, Cc }, z = zq, cut = D.cuts[q], f = f })
			table.insert(zs, zq)
			zmin = math.min(zmin, zq)
		end
		table.sort(zs)
		local square: { Piece } = { { c = c, hx = H, hy = H } }
		local nodeFinish = fin(D.node_finish)
		stack(k, {
			zs = zs,
			glass = F.TowerGlass,
			grid = D.groove,
			shape = function(z: number): { Piece }
				local out: { Piece } = {}
				for _, cu in culms do
					if z < cu.z then
						table.insert(out, { c = c, hx = 0, hy = 0, prism = cu.tri })
					end
				end
				return out
			end,
			floor = function(z: number): { Piece }
				return z < zmin and square or {}
			end,
		})
		for _, cu in culms do
			local a = cu.tri[cu.cut.anchor]
			local dh = cu.cut.h / cu.cut.steps
			for j = 1, cu.cut.steps do
				local f = 1 - j / (cu.cut.steps + 1)
				local tri = {}
				for i, p in cu.tri do
					tri[i] = { a[1] + (p[1] - a[1]) * f, a[2] + (p[2] - a[2]) * f }
				end
				prism(k.m, "Cut", tri, cu.z + (j - 1) * dh, cu.z + j * dh, F.TowerGlass)
			end
			louvres(k.dm, "Groove", cu.f, G, cu.z, D.groove, T.fin2_w, -T.glass_in, -T.glass_in + T.fin2_d, P.Fin)
		end
		-- node rings at the multiples of D.node above the ground: at each height one closed run (Kit.run,
		-- butt and mitred corners) round each group of neighbouring culms standing there, through the
		-- outline's corners on the face lines and, where a neighbour has ended, down the bared diagonal
		-- through the centre; D.node_lip either side of that line (on the faces it reaches the glass, which
		-- stands glass_in inside the line)
		-- the culms in turn round the centre (faces E, N, W, S, counter-clockwise), and the outline corner
		-- each one starts at (the one before ends there)
		local order = { 3, 1, 4, 2 }
		local function corner(i: number): Pt
			local f = culms[order[(i - 1) % #order + 1]].f
			return { c[1] + (f.n[1] + f.u[1]) * H, c[2] + (f.n[2] + f.u[2]) * H }
		end
		local function node(pts: { Pt }, z: number)
			Kit.run(
				k.m,
				"Node",
				pts,
				{ across = 2 * D.node_lip, z0 = z, z1 = z + D.node_h },
				nodeFinish,
				{ closed = true, decor = true, CastShadow = false }
			)
		end
		local zmax = -math.huge
		for _, cu in culms do
			zmax = math.max(zmax, cu.z)
		end
		local zn = (math.floor(G / D.node) + 1) * D.node
		while zn + D.node_h <= zmax do
			local here, all = {}, true
			for i, q in order do
				here[i] = zn + D.node_h <= culms[q].z
				all = all and here[i]
			end
			if all then
				node({ corner(1), corner(2), corner(3), corner(4) }, zn)
			else
				-- each run of neighbours, from the first after a gap: the centre, the corners it spans, back
				-- down the bared diagonal (two culms: the two diagonals run straight through the centre)
				for i = 1, #order do
					if here[i] and not here[(i - 2) % #order + 1] then
						local pts, n = { c }, 0
						while here[(i + n - 1) % #order + 1] do
							table.insert(pts, corner(i + n))
							n += 1
						end
						table.insert(pts, corner(i + n))
						if n == 2 then
							table.remove(pts, 1)
						end
						node(pts, zn)
					end
				end
			end
			zn += D.node
		end
	end

	-- Garden Breaks: a square shaft of bronze louvres that opens three times, each break a sky forest
	-- cut into a different face (a stair of gardens round the tower); a crown forest of columns, trees
	-- and a pergola ring.
	local function garden_breaks(k: TowerBuild, D: Design)
		local T, c, t, G = k.T, k.c, k.t, CP.GROUND_Z
		local H = math.min(k.hx, k.hy) * D.side
		local full = { c = c, hx = H, hy = H }
		local zc = t.top - D.crown.h
		local fs = faces(c, H, H)
		local dep = 2 * H * D.notch
		local cuts = {}
		for _, b in D.breaks do
			table.insert(cuts, b.z)
			table.insert(cuts, b.z + D.break_h)
		end
		-- beside the open face f: the rest of the shaft, and the garden in the notch
		local function notch(f: Face): (Piece, Piece)
			local ux = f.ux
			return {
				c = { c[1] - f.n[1] * dep / 2, c[2] - f.n[2] * dep / 2 },
				hx = ux and H or H - dep / 2,
				hy = ux and H - dep / 2 or H,
			}, {
				c = { c[1] + f.n[1] * (H - dep / 2), c[2] + f.n[2] * (H - dep / 2) },
				hx = ux and H or dep / 2,
				hy = ux and dep / 2 or H,
			}
		end
		stack(k, {
			zs = bands(G, zc, 1, cuts),
			glass = F.TowerGlass,
			grid = D.louvre.step,
			shape = function(z: number): { Piece }
				for _, b in D.breaks do
					if z >= b.z and z < b.z + D.break_h then
						return { (notch(fs[b.face])) }
					end
				end
				return { full }
			end,
		})
		for _, b in D.breaks do
			local _, gardenPiece = notch(fs[b.face])
			garden(k.m, {
				p = gardenPiece,
				z0 = b.z,
				z1 = b.z + D.break_h,
				deck = D.deck,
				cols = D.cols,
				col_r = D.col_r,
				trees = D.trees,
				tree = D.tree,
				sides = { [b.face] = true },
				rng = k.rng,
			})
		end
		-- the louvres' outer faces stand a coplanar step inside the slab edges' line (which Lv.d reaches)
		local Lv = D.louvre
		local d1 = Lv.d - T.glass_in - SET
		for i, f in fs do
			local z = G
			for _, b in D.breaks do
				if b.face == i then
					louvres(k.m, "Louvre", f, z, b.z, Lv.step, Lv.w, -T.glass_in, d1, P.Fin)
					z = b.z + D.break_h
				end
			end
			louvres(k.m, "Louvre", f, z, zc, Lv.step, Lv.w, -T.glass_in, d1, P.Fin)
		end
		k.flush()
		k.open("Crown")
		local Cr = D.crown
		garden(k.m, {
			p = full,
			z0 = zc,
			z1 = t.top,
			deck = D.deck,
			core = Cr.core,
			cols = Cr.cols,
			col_r = D.col_r,
			trees = Cr.trees,
			tree = Cr.tree,
			roof = Cr.roof,
			rng = k.rng,
		})
	end

	return {
		dragon_garden = dragon_garden,
		lotus_star = lotus_star,
		bamboo_prism = bamboo_prism,
		garden_breaks = garden_breaks,
	}
end

return ContextDesignsNature
