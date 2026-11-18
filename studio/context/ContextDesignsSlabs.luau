--!strict
-- The skyline's slab and frame towers: Dancheong Frame twins (a glass box inside oxide-red columns, with junction
-- floors and sky bridges), Sky Park and Horizon Conservatory (slabs stepping in to their own crowns, joined by a
-- terraced garden bridge or a ring of glass halls). slabTower, the far-ring slab tower they share, is this module's.
-- Each recipe builds one ContextPlan design into the tower's chunk models.
--
-- Contract:
--   ContextDesignsSlabs.new(deps: Recipe.Deps) -> DesignsSlabs
--   DesignsSlabs.dancheong_frame, .sky_park, .conservatory_ring   (k: TowerBuild, D: the design's values) -> ()
-- ModuleScript at ServerStorage.DalbitContext.ContextDesignsSlabs. Mirror of studio/context/ContextDesignsSlabs.luau
-- in the project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local Geom = require("./ContextGeom")
local Members = require("./ContextMembers")
local Bridge = require("./ContextBridge")
local Recipes = require("./ContextRecipe")
local Types = require("./ContextTypes")

type Deps = Recipes.Deps
type Recipe = Recipes.Recipe
type Design = Types.Design
type TowerBuild = Types.TowerBuild
type TowerPlan = Types.TowerPlan
type Pt = Types.Pt
type Finish = Types.Finish
type Piece = Types.Piece
type Crown = Types.Crown

export type DesignsSlabs = {
	dancheong_frame: Recipe,
	sky_park: Recipe,
	conservatory_ring: Recipe,
}

local P = Kit.Palette
local OPT = Geom.OPT
local SET = Geom.SET
local FLOOR = Geom.FLOOR
local DT = Geom.DT
local slab = Geom.slab
local faces = Geom.faces
local onFace = Geom.onFace
local finPositions = Geom.finPositions
local partAt = Geom.partAt
local lerp = Geom.lerp
local sideColumns = Geom.sideColumns
local plate = Members.plate
local line = Members.line
local ring = Members.ring
local louvres = Members.louvres

local ContextDesignsSlabs = {}

function ContextDesignsSlabs.new(deps: Deps): DesignsSlabs
	local F = deps.F
	local towers = deps.towers
	local stack = deps.stack
	local junction = deps.junction
	local floorLine = deps.floorLine

	-- A finish by name: a context finish, else a palette entry.
	local function fin(name: string): Finish
		return F[name] or P[name]
	end

	-- A far-ring slab tower on the outline p ({c, hx, hy}) from the ground to `top`: it steps in at
	-- each setback ({share of top, size share}), with CP.TIER's fins, mullions every D.mullion, a
	-- floor line every floor and a cap at each step, under a crown by kind: "frame" (corner
	-- posts and ring beams round a set-in glass core), "slope" (a WedgePart roof rising toward plan
	-- direction `rise`) or "stepped" (stacked caps, each a share of the one below). Returns the
	-- outline at the top.
	local function slabTower(
		k: TowerBuild,
		D: Design,
		p: Piece,
		top: number,
		setbacks: { { number } },
		crown: Crown
	): Piece
		local T, G = k.T, CP.GROUND_Z
		local steps: { { number } } = { { G, 1 } }
		for _, sb in setbacks do
			table.insert(steps, { math.floor(sb[1] * top / FLOOR) * FLOOR, sb[2] })
		end
		local function at(i: number): Piece
			return { c = p.c, hx = p.hx * steps[i][2], hy = p.hy * steps[i][2] }
		end
		for i = 1, #steps do
			local q = at(i)
			local z0, z1 = steps[i][1], steps[i + 1] and steps[i + 1][1] or top
			plate(k.m, "Glass", q, z0, z1, F.TowerGlass, -T.glass_in)
			-- the fins and mullions stop at the cap's underside
			for _, f in faces(q.c, q.hx, q.hy) do
				louvres(k.m, "Fin", f, z0, z1 - D.cap, T.fin_step, T.fin_w, -T.fin_d, 0, P.Fin)
				louvres(
					k.dm,
					"Mullion",
					f,
					z0,
					z1 - D.cap,
					D.mullion,
					T.fin2_w,
					-T.glass_in,
					-T.glass_in + T.fin2_d,
					P.Fin,
					nil,
					T.fin_step
				)
			end
			local z = z0 + FLOOR
			while z < z1 do
				floorLine(k.m, k.dm, { q }, z, T, k.rng, z + FLOOR < z1, nil, D.mullion, T.fin_step)
				z += FLOOR
			end
			slab(k.m, "Cap", q.c, q.hx + T.slab_out, q.hy + T.slab_out, z1 - D.cap, z1, P.Concrete)
		end
		local q = at(#steps)
		local h = crown.h
		if crown.kind == "frame" then
			slab(k.m, "CrownCore", q.c, q.hx * crown.core, q.hy * crown.core, top, top + h * crown.core, F.TowerGlass)
			-- a post at each corner (each face's at its end) and the ring beams between the posts
			for _, f in faces(q.c, q.hx, q.hy) do
				onFace(k.m, "CrownPost", f, f.h - crown.post, f.h, -crown.post, 0, top, top + h, P.Concrete)
				for _, zr in { top + h / 2, top + h } do
					onFace(
						k.m,
						"CrownRing",
						f,
						-f.h + crown.post,
						f.h - crown.post,
						-crown.post,
						0,
						zr - crown.post,
						zr,
						P.Concrete
					)
				end
			end
		elseif crown.kind == "slope" then
			local back = Vector3.new(crown.rise[1], 0, -crown.rise[2])
			local along = math.abs(crown.rise[1]) > 0 and q.hx or q.hy
			local across = math.abs(crown.rise[1]) > 0 and q.hy or q.hx
			partAt(
				k.m,
				"CrownSlope",
				CFrame.fromMatrix(
					Kit.world(q.c[1], q.c[2], top + h / 2),
					Vector3.yAxis:Cross(back),
					Vector3.yAxis,
					back
				),
				Vector3.new(2 * across, h, 2 * along),
				F.TowerGlass,
				"WedgePart"
			)
		else
			local z, s = top, 1
			for _, f in crown.steps do
				s *= f
				slab(k.m, "CrownStep", q.c, q.hx * s, q.hy * s, z, z + h / #crown.steps, P.Concrete)
				z += h / #crown.steps
			end
		end
		return q
	end

	-- Dancheong Frame twins: a set-back glass box inside four oxide-red corner columns that step in
	-- and narrow at every belt; at each belt V-braced trusses span the faces and gongpo bracket
	-- clusters (stacked blocks, each wider than the one below) sit on the columns; the column tops
	-- carry a shallow ring beam with an eave lip. Junction floors as the approved kit, and sky bridges
	-- to the partner tower with the frame's red truss.
	local function dancheong_frame(k: TowerBuild, D: Design)
		local T, c, t, G = k.T, k.c, k.t, CP.GROUND_Z
		local hs = k.hx
		local h = hs * D.box
		local box: { Piece } = { { c = c, hx = h, hy = h } }
		local roof = t.top - D.frame_top * 2 * hs
		local red = fin(D.frame)
		local jh = CP.JUNCTION_H
		local greens: { [number]: boolean } = {}
		local greenFloors: { number } = t.greens or {}
		for _, g in greenFloors do
			greens[g] = true
		end
		local junctionFloors: { number } = t.junctions or {}
		local cuts = table.clone(junctionFloors)
		table.sort(cuts)
		local z = G
		local function shaft(z1: number)
			stack(k, {
				zs = { z, z1 },
				glass = F.TowerGlass,
				shape = function(): { Piece }
					return box
				end,
			})
		end
		for _, jz in cuts do
			shaft(jz)
			k.flush()
			k.open("Junction")
			junction(k.m, {
				c = c,
				hx = h,
				hy = h,
				z0 = jz,
				z1 = jz + jh,
				deck = CP.JUNCTION_DECK,
				out = D.junction.out,
				cols = sideColumns(c, h, h, T.cols, D.junction.col_in, D.junction.col_r),
				room_in = D.junction.room_in,
				trees = T.trees,
				green = greens[jz] and T.trees > 0,
				rng = k.rng,
			})
			k.flush()
			k.open("Shaft")
			z = jz + jh
		end
		shaft(roof)
		slab(k.m, "Roof", c, h + T.slab_out, h + T.slab_out, roof, roof + D.roof, F.SlabEdge)
		k.flush()
		k.open("Frame")
		local belts = {}
		local zb = math.ceil(G / D.belt) * D.belt
		while zb + D.belt_h <= roof do
			local clear = true
			for _, jz in cuts do
				if zb < jz + jh and zb + D.belt_h > jz then
					clear = false
				end
			end
			if clear then
				table.insert(belts, zb)
			end
			zb += D.belt
		end
		-- column stages: ground to the first belt, belt to belt, the last belt to the ring beam
		local zr = t.top - D.ring.h
		local stops = { G }
		for _, b in belts do
			table.insert(stops, b)
		end
		table.insert(stops, zr)
		local n = #stops - 1
		-- stage i's outer face and side: the side narrows from col to col_top and every stage keeps the
		-- ground stage's centre line, so the stages meet end to end in line
		local function column(i: number): (number, number)
			local w = 2 * hs * lerp(D.col, D.col_top, i / math.max(1, n - 1))
			return hs * (1 - D.col) + w / 2, w
		end
		local function corners(o: number, w: number): { Pt }
			local out: { Pt } = {}
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					table.insert(out, { c[1] + sx * (o - w / 2), c[2] + sy * (o - w / 2) })
				end
			end
			return out
		end
		local function gongpo(o: number, w: number, z0: number)
			local GP = D.gongpo
			for _, p in corners(o, w) do
				for j = 1, GP.n do
					local sz = w + 2 * GP.step * j
					Kit.boxAt(k.m, "Gongpo", p[1], p[2], z0 + (j - 0.5) * GP.h, sz, sz, GP.h, 0, red, OPT)
				end
			end
		end
		for i = 0, n - 1 do
			local o, w = column(i)
			-- the ground stage sinks a coplanar step into the ground, off the glass box's foot
			local zs = i == 0 and stops[1] - SET or stops[i + 1]
			for _, p in corners(o, w) do
				plate(k.m, "Column", { c = p, hx = w / 2, hy = w / 2 }, zs, stops[i + 2], red)
			end
		end
		local d0 = T.slab_out
		for i, b in belts do
			local zt = b + D.belt_h
			for _, f in faces(c, h, h) do
				onFace(k.m, "BeltChord", f, -f.h, f.h, d0, d0 + D.chord, b, b + D.chord, red)
				onFace(k.m, "BeltChord", f, -f.h, f.h, d0, d0 + D.chord, zt - D.chord, zt, red)
				local d = d0 + D.chord / 2
				local bottom = { f.o[1] + f.n[1] * d, f.o[2] + f.n[2] * d, b + D.chord }
				for _, e in { -1, 1 } do
					local a = e * f.h
					line(
						k.m,
						"BeltBrace",
						{ f.o[1] + f.u[1] * a + f.n[1] * d, f.o[2] + f.u[2] * a + f.n[2] * d, zt - D.chord },
						bottom,
						D.brace,
						red
					)
				end
			end
			local o, w = column(i)
			gongpo(o, w, zt)
		end
		local o, w = column(n - 1)
		gongpo(o, w, zr - D.gongpo.n * D.gongpo.h)
		local top: Piece = { c = c, hx = o, hy = o }
		ring(k.m, "RingBeam", top, 0, w, zr, t.top, red)
		ring(k.m, "EaveLip", top, D.ring.lip, D.ring.lip, t.top - D.ring.lip_h, t.top, red)
		if t.bridge then
			k.flush()
			k.open("Bridges")
			local other: TowerPlan? = nil
			for _, u in towers do
				if u.name == t.bridge.to then
					other = u
				end
			end
			if other == nil then
				error("ContextDesignsSlabs: " .. t.name .. " bridges to " .. t.bridge.to .. ", which is not a tower")
			end
			-- a bridge at a junction floor reaches the junction decks' edges, else the facades
			local function edge(u: TowerPlan, half: number, zAt: number): number
				local floors: { number } = u.junctions or {}
				for _, jz in floors do
					if jz == zAt then
						return half + D.junction.out
					end
				end
				return half
			end
			for _, bz in t.bridge.z do
				Bridge.bridge(k.m, t, other, bz, edge(t, h, bz), edge(other, other.s[1] / 2 * D.box, bz), red)
			end
		end
	end

	-- Sky Park: two slabs of different heights, each stepping in to its own crown, joined by a
	-- terraced garden bridge that steps down from the taller to the shorter like rice paddies: wide,
	-- shallow, level terraces on a solid stepped soffit, each with a low retaining edge, a water
	-- channel along it, a planting strip with a hedge, and trees on some.
	local function sky_park(k: TowerBuild, D: Design)
		local c, t = k.c, k.t
		local sl = {}
		for i, q in D.slabs do
			if i > 1 then
				k.flush()
				k.open("Shaft")
			end
			local p = { c = { c[1] + q.x * k.hx, c[2] + q.y * k.hy }, hx = q.w * k.hx, hy = q.d * k.hy }
			slabTower(k, D, p, math.floor(q.top * t.top / FLOOR) * FLOOR, q.setbacks, q.crown)
			table.insert(sl, p)
		end
		local Tr = D.terraces
		local a, b = sl[1], sl[2]
		local dir = b.c[1] > a.c[1] and 1 or -1
		local x0, x1 = a.c[1] + dir * a.hx, b.c[1] - dir * b.hx
		local y, wy = (a.c[2] + b.c[2]) / 2, Tr.w * k.hy
		for i = 0, Tr.n - 1 do
			local xa, xb = lerp(x0, x1, i / Tr.n), lerp(x0, x1, (i + 1) / Tr.n)
			local lo, hi = math.min(xa, xb), math.max(xa, xb)
			local zt = Tr.z - i * Tr.drop
			Kit.box(k.m, "Terrace", lo, y - wy, zt - Tr.depth, hi, y + wy, zt, P.Concrete, OPT)
			-- the retaining edge on the downhill side and along both sides, the water channel inside it
			local e0, e1 = dir > 0 and hi - Tr.edge or lo, dir > 0 and hi or lo + Tr.edge
			Kit.box(k.m, "TerraceEdge", e0, y - wy, zt, e1, y + wy, zt + Tr.edge_h, F.SlabEdge, OPT)
			-- the side edges stop on the downhill edge's inner face
			local s0, s1 = dir > 0 and lo or e1, dir > 0 and e0 or hi
			for _, sy in { -1, 1 } do
				Kit.box(
					k.m,
					"TerraceEdge",
					s0,
					y + sy * wy - (sy > 0 and Tr.edge or 0),
					zt,
					s1,
					y + sy * wy + (sy < 0 and Tr.edge or 0),
					zt + Tr.edge_h,
					F.SlabEdge,
					OPT
				)
			end
			local w0, w1 = dir > 0 and e0 - Tr.water or e1, dir > 0 and e0 or e1 + Tr.water
			Kit.box(k.m, "Paddy", w0, y - wy + Tr.edge, zt, w1, y + wy - Tr.edge, zt + Tr.edge_h / 2, P.Water, OPT)
			local p0, p1 = dir > 0 and lo or w1, dir > 0 and w0 or hi
			Kit.box(k.m, "Planting", p0, y - wy + Tr.edge, zt, p1, y + wy - Tr.edge, zt + Tr.edge_h / 2, P.Lawn, OPT)
			local h0, h1 = dir > 0 and lo or hi - Tr.hedge, dir > 0 and lo + Tr.hedge or hi
			Kit.box(k.m, "Hedge", h0, y - wy + Tr.edge, zt, h1, y + wy - Tr.edge, zt + Tr.hedge, P.Foliage, OPT)
			for j = 1, Tr.trees[i + 1] do
				local sz = k.rng:NextNumber(Tr.tree[1], Tr.tree[2])
				local ty = lerp(y - wy, y + wy, j / (Tr.trees[i + 1] + 1))
				Kit.boxAt(
					k.m,
					"Canopy",
					(p0 + p1) / 2,
					ty,
					zt + sz * Tr.canopy_z,
					sz,
					sz,
					sz * Tr.canopy_h,
					k.rng:NextNumber(0, DT.tree.yaw),
					P.Foliage,
					OPT
				)
			end
		end
	end

	-- Horizon Conservatory: three towers of different heights, each stepping in to its own crown,
	-- joined part way up by a square ring of glass halls (a closed loop): ribbed glass, a lit ceiling
	-- inside, planting along the floor, and a roof garden.
	local function conservatory_ring(k: TowerBuild, D: Design)
		local c, t = k.c, k.t
		for i, q in D.towers do
			if i > 1 then
				k.flush()
				k.open("Shaft")
			end
			local p = { c = { c[1] + q.x * k.hx, c[2] + q.y * k.hy }, hx = q.s * k.hx, hy = q.s * k.hx }
			slabTower(k, D, p, math.floor(q.top * t.top / FLOOR) * FLOOR, q.setbacks, q.crown)
		end
		local R = D.ring
		local z0 = R.z
		local half = R.half * k.hx
		local zr = z0 + R.deck + R.h
		for _, f in faces(c, half, half) do
			-- the halls along plan x run the full loop; the others fit between them
			local e = f.ux and R.w / 2 or -R.w / 2
			local a0, a1 = -f.h - e, f.h + e
			onFace(k.m, "HallFloor", f, a0, a1, -R.w / 2, R.w / 2, z0, z0 + R.deck, P.Concrete)
			onFace(k.m, "HallGlass", f, a0, a1, -R.w / 2, R.w / 2, z0 + R.deck, zr, P.Glass)
			-- the lit ceiling and the planting inside the glass stop a coplanar step short of the hall's ends
			onFace(
				k.m,
				"HallCeiling",
				f,
				a0 + SET,
				a1 - SET,
				-R.w / 2 + R.rib_w,
				R.w / 2 - R.rib_w,
				zr - R.glow,
				zr,
				P.Glow
			)
			onFace(k.m, "HallRoof", f, a0, a1, -R.w / 2 - R.eave, R.w / 2 + R.eave, zr, zr + R.roof, P.Concrete)
			onFace(
				k.m,
				"HallPlanting",
				f,
				a0 + SET,
				a1 - SET,
				-R.w * R.plant_w / 2,
				R.w * R.plant_w / 2,
				z0 + R.deck,
				z0 + R.deck + R.plant,
				P.Foliage
			)
			onFace(
				k.m,
				"RoofLawn",
				f,
				a0,
				a1,
				-R.w / 2 + R.eave,
				R.w / 2 - R.eave,
				zr + R.roof,
				zr + R.roof + R.lawn,
				P.Lawn
			)
			for _, a in finPositions(f.h + e, R.shrub) do
				onFace(
					k.m,
					"RoofShrub",
					f,
					a - R.shrub_w / 2,
					a + R.shrub_w / 2,
					-R.shrub_w / 2,
					R.shrub_w / 2,
					zr + R.roof,
					zr + R.roof + R.shrub_w * R.shrub_h,
					P.Foliage
				)
			end
			for _, a in finPositions(f.h + e, R.rib) do
				for _, side in { -1, 1 } do
					local d = side * R.w / 2
					onFace(
						k.m,
						"HallRib",
						f,
						a - R.rib_w / 2,
						a + R.rib_w / 2,
						math.min(d, d + side * R.rib_w),
						math.max(d, d + side * R.rib_w),
						z0 + R.deck,
						zr,
						P.Fin
					)
				end
			end
		end
	end

	return {
		dancheong_frame = dancheong_frame,
		sky_park = sky_park,
		conservatory_ring = conservatory_ring,
	}
end

return ContextDesignsSlabs
