--!strict
-- Three of the skyline's towers in the Korean manner: Hanji Lantern (a chamfered square folding in at paper creases,
-- under a hanji lantern), Jade Pagoda (a podium and diminishing, turning tiers with eaves, under a brass finial) and
-- Ink Stone (a chamfered square with limestone piers like brush strokes, under an inkstone cap). Each recipe builds
-- one ContextPlan design into the tower's chunk models.
--
-- Contract:
--   ContextDesignsTradition.new(deps: Recipe.Deps) -> DesignsTradition
--   DesignsTradition.hanji_lantern, .jade_pagoda, .ink_stone   (k: TowerBuild, D: the design's values) -> ()
-- ModuleScript at ServerStorage.DalbitContext.ContextDesignsTradition. Mirror of
-- studio/context/ContextDesignsTradition.luau in the project folder.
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
type Finish = Types.Finish
type Crown = Types.Crown

export type DesignsTradition = {
	hanji_lantern: Recipe,
	jade_pagoda: Recipe,
	ink_stone: Recipe,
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
local line = Members.line
local beam = Members.beam
local span = Members.span
local louvres = Members.louvres
local ribs = Members.ribs
local chamfered = Members.chamfered
local bands = Members.bands

local ContextDesignsTradition = {}

function ContextDesignsTradition.new(deps: Deps): DesignsTradition
	local F = deps.F
	local stack = deps.stack

	-- A finish by name: a context finish, else a palette entry.
	local function fin(name: string): Finish
		return F[name] or P[name]
	end

	-- Hanji Lantern: a chamfered square whose faces step in at three paper-fold creases and lean
	-- between them; brass seams up each face's centre and chamfer and a brass band at each crease; on
	-- top a square hanji lantern: an open frame with a lattice, a translucent shell round a faint lit
	-- core, and a brass cap.
	local function hanji_lantern(k: TowerBuild, D: Design)
		local T, c, G = k.T, k.c, CP.GROUND_Z
		local s = math.min(k.hx, k.hy)
		local L = D.lantern
		local zl = k.t.top - L.h - L.cap
		-- the fold profile on the floor grid: {z, half side just below, just above}
		local prof, cuts = {}, {}
		for _, q in D.profile do
			local z = G + math.floor(q[1] * (zl - G) / FLOOR + 0.5) * FLOOR
			table.insert(prof, { z, s * q[2], s * q[3] })
			table.insert(cuts, z)
		end
		local function half(z: number, side: number): number
			for i = 1, #prof - 2 do
				local a, b = prof[i], prof[i + 1]
				if z < b[1] or (z == b[1] and side < 0) then
					return lerp(a[3], b[2], (z - a[1]) / (b[1] - a[1]))
				end
			end
			-- the last band takes every height the others pass over
			local a, b = prof[#prof - 1], prof[#prof]
			return lerp(a[3], b[2], (z - a[1]) / (b[1] - a[1]))
		end
		local glass = fin(D.glass)
		stack(k, {
			zs = bands(G, zl, 1, cuts),
			glass = glass,
			shape = function(z)
				local h = half(z, 1)
				return (chamfered(c, h, h * D.chamfer, T.glass_in))
			end,
		})
		stack(k, {
			zs = bands(G, zl, D.chamfer_floors, cuts),
			glass = glass,
			floor = false,
			shape = function(z)
				local h = half(z, 1)
				local _, prisms = chamfered(c, h, h * D.chamfer, T.glass_in)
				return prisms
			end,
		})
		ribs(k.m, "Seam", cuts, function(z, side)
			local h = half(z, side)
			local g = h - T.glass_in + D.seam / 2
			local q = h - T.glass_in - h * D.chamfer / 2 + D.seam / 2 / math.sqrt(2)
			return {
				{ c[1], c[2] + g },
				{ c[1], c[2] - g },
				{ c[1] + g, c[2] },
				{ c[1] - g, c[2] },
				{ c[1] + q, c[2] + q },
				{ c[1] - q, c[2] + q },
				{ c[1] + q, c[2] - q },
				{ c[1] - q, c[2] - q },
			}
		end, D.seam, P.Brass)
		for i = 2, #prof - 1 do
			local z, h = prof[i][1], prof[i][2]
			for _, r in (chamfered(c, h, h * D.chamfer, T.glass_in)) do
				slab(k.m, "Crease", r.c, r.hx + T.slab_out, r.hy + T.slab_out, z - D.crease, z, P.Brass)
			end
		end
		k.flush()
		k.open("Crown")
		local lh = half(zl, -1) * L.size
		local z0, z1 = zl, zl + L.h
		-- the frame stands on the base: a post at each corner (each face's at its end), rails between the
		-- posts (the lowest on the base), and the lattice from the lowest rail's top to the cap, a coplanar
		-- step inside the rails' outer faces as it passes them
		local zf = z0 + L.frame
		slab(k.m, "LanternBase", c, lh, lh, z0, zf, P.Brass)
		for _, f in faces(c, lh, lh) do
			onFace(k.m, "LanternPost", f, f.h - L.frame, f.h, -L.frame, 0, zf, z1, P.Fin)
			for _, zr in { zf + L.bar, (z0 + z1) / 2, z1 - L.frame } do
				onFace(k.m, "LanternRail", f, -f.h + L.frame, f.h - L.frame, -L.frame, 0, zr - L.bar, zr, P.Fin)
			end
			for j = 1, L.lattice do
				local a = -f.h + j * 2 * f.h / (L.lattice + 1)
				onFace(
					k.m,
					"LanternLattice",
					f,
					a - L.bar / 2,
					a + L.bar / 2,
					-L.bar - SET,
					-SET,
					zf + L.bar,
					z1,
					P.Fin
				)
			end
		end
		slab(k.m, "LanternShell", c, lh * L.core, lh * L.core, z0 + L.frame, z1, P.Glass)
		slab(k.m, "LanternCore", c, lh * L.core - L.frame, lh * L.core - L.frame, z0 + L.frame, z1 - L.frame, P.Glow)
		slab(k.m, "LanternCap", c, lh + L.eave, lh + L.eave, z1, z1 + L.cap / 2, P.Brass)
		slab(k.m, "LanternCap", c, lh * L.core, lh * L.core, z1 + L.cap / 2, z1 + L.cap, P.Brass)
	end

	-- Jade Pagoda: a podium, then tiers that diminish in height and width and turn 0 and 45 degrees in
	-- turn; each tier's floor plates flare toward its top, with flaring ribs, a bronze eave on
	-- brackets with a brass line and upturned corner wedges; a short stepped brass finial.
	local function jade_pagoda(k: TowerBuild, D: Design)
		local T, c, t, G = k.T, k.c, k.t, CP.GROUND_Z
		local s = math.min(k.hx, k.hy)
		local jade = fin(D.glass)
		local E = D.eave
		local base = { c = c, hx = k.hx * D.base, hy = k.hy * D.base }
		stack(k, {
			zs = { G, D.base_top },
			glass = jade,
			grid = D.mullion,
			skip = T.fin_step,
			shape = function()
				return { base }
			end,
		})
		for _, f in faces(c, base.hx, base.hy) do
			louvres(k.m, "Fin", f, G, D.base_top, T.fin_step, T.fin_w, -T.fin_d, 0, P.Fin)
			louvres(
				k.dm,
				"Mullion",
				f,
				G,
				D.base_top,
				D.mullion,
				T.fin2_w,
				-T.glass_in,
				-T.glass_in + T.fin2_d,
				P.Fin,
				nil,
				T.fin_step
			)
		end
		local zTop = t.top - D.finial.h
		local wsum = 0
		for i = 0, D.tiers - 1 do
			wsum += D.rise ^ i
		end
		local z0 = D.base_top
		local hl, yl = 0, 0
		for i = 0, D.tiers - 1 do
			local z1 = z0 + (zTop - D.base_top) * D.rise ^ i / wsum - E.h
			local h0 = s * D.tier * D.narrow ^ i
			local yaw = D.yaws[i % #D.yaws + 1]
			local ph = (z1 - z0) / D.plates
			local zs = {}
			for j = 0, D.plates do
				table.insert(zs, z0 + j * ph)
			end
			local zb = z0
			stack(k, {
				zs = zs,
				glass = jade,
				shape = function(z)
					local j = math.clamp(math.floor((z - zb) / ph), 0, D.plates - 1)
					local hj = h0 + j * D.flare
					return { { c = c, hx = hj, hy = hj, yaw = yaw } }
				end,
			})
			local ht = h0 + (D.plates - 1) * D.flare
			local fb, ft = faces(c, h0, h0, yaw), faces(c, ht, ht, yaw)
			for q, f in fb do
				for _, a in finPositions(f.h, D.rib) do
					local g = ft[q]
					local at = a * g.h / f.h
					line(
						k.m,
						"Rib",
						{ f.o[1] + f.u[1] * a + f.n[1] * D.rib_out, f.o[2] + f.u[2] * a + f.n[2] * D.rib_out, z0 },
						{ g.o[1] + g.u[1] * at + g.n[1] * D.rib_out, g.o[2] + g.u[2] * at + g.n[2] * D.rib_out, z1 },
						D.rib_w,
						P.Fin
					)
					onFace(
						k.m,
						"EaveBracket",
						g,
						at - E.bracket_w / 2,
						at + E.bracket_w / 2,
						0,
						E.out,
						z1 - E.bracket_h,
						z1,
						P.Fin
					)
				end
			end
			local he = ht + E.out
			slab(k.m, "Eave", c, he, he, z1, z1 + E.h, P.Fin, yaw)
			slab(
				k.m,
				"EaveBrass",
				c,
				he + DT.brass.proud,
				he + DT.brass.proud,
				z1 + E.h / 2 - DT.brass.half,
				z1 + E.h / 2 + DT.brass.half,
				P.Brass,
				yaw
			)
			for q = 0, 3 do
				local a = math.rad(yaw + 45 + 90 * q)
				local dx, dy = math.cos(a), math.sin(a)
				local r = he * math.sqrt(2) + E.tip - E.corner / 2
				local back = Vector3.new(dx, 0, -dy)
				partAt(
					k.m,
					"EaveCorner",
					CFrame.fromMatrix(
						Kit.world(c[1] + dx * r, c[2] + dy * r, z1 + E.h + E.rise / 2),
						Vector3.yAxis:Cross(back),
						Vector3.yAxis,
						back
					),
					Vector3.new(E.corner_w, E.rise, E.corner),
					P.Fin,
					"WedgePart"
				)
			end
			z0 = z1 + E.h
			hl, yl = h0, yaw
		end
		k.flush()
		k.open("Crown")
		local Fi = D.finial
		local z = z0
		for j, f in Fi.discs do
			local zh = Fi.h * Fi.disc_h
			Kit.cylinder(
				k.m,
				j == 1 and "FinialBase" or "FinialRing",
				c[1],
				c[2],
				z,
				z + zh,
				hl * f,
				j == 1 and P.Fin or P.Brass,
				OPT
			)
			z += zh
		end
		Kit.cylinder(k.m, "Finial", c[1], c[2], z, z0 + Fi.h, Fi.rod, P.Brass, OPT)
		Kit.boxAt(
			k.m,
			"FinialGlow",
			c[1],
			c[2],
			z0 + Fi.h + Fi.rod,
			2 * Fi.rod,
			2 * Fi.rod,
			2 * Fi.rod,
			yl,
			P.Glow,
			OPT
		)
	end

	-- Ink Stone: a chamfered square whose top part steps in; pale limestone piers like brush strokes,
	-- set off-centre and standing off the dark glass on bronze ties, each ending at its own height
	-- with its own end (a flick, a tapered stub or square), thinning upward and leaning in or out; an
	-- inkstone cap: a flat stone slab with a dark carved well and a slot through its rim.
	local function ink_stone(k: TowerBuild, D: Design)
		local T, c, t, G = k.T, k.c, k.t, CP.GROUND_Z
		local s = math.min(k.hx, k.hy)
		local H = s * D.side
		local Cp = D.cap
		local zcap = t.top - Cp.h
		local zt = math.floor(D.taper_from * t.top / FLOOR) * FLOOR
		local dz = (zcap - zt) / D.steps
		local function half(z: number)
			if z < zt then
				return H
			end
			return H * (1 - D.step_in * (math.min(D.steps - 1, math.floor((z - zt) / dz)) + 1))
		end
		local zs = { G, zt }
		for j = 1, D.steps do
			table.insert(zs, zt + j * dz)
		end
		stack(k, {
			zs = zs,
			glass = F.TowerGlass,
			grid = D.mullion,
			shape = function(z)
				local h = half(z)
				local rects, prisms = chamfered(c, h, h * D.chamfer, T.glass_in)
				for _, p in prisms do
					table.insert(rects, p)
				end
				return rects
			end,
		})
		local fs = faces(c, H, H)
		for _, f in fs do
			louvres(k.dm, "Mullion", f, G, zt, D.mullion, T.fin2_w, -T.glass_in, -T.glass_in + T.fin2_d, P.Fin)
		end
		local st = D.pier_stages
		for _, pr in D.piers do
			local f = fs[pr.face]
			local z0, z1 = G, math.floor(pr.top * t.top / FLOOR) * FLOOR
			local a = pr.at * f.h
			-- the pier's inner face: D.pier_gap off the glass at its foot, plus its lean
			local function inner(z: number): number
				return -T.glass_in + D.pier_gap + pr.lean * (z - z0) / (z1 - z0)
			end
			local function at(z: number)
				local o = inner(z) + D.pier_d / 2
				return { f.o[1] + f.u[1] * a + f.n[1] * o, f.o[2] + f.u[2] * a + f.n[2] * o, z }
			end
			local w
			for j = 0, st - 1 do
				w = 2 * s * pr.w * lerp(1, D.pier_thin, j / (st - 1))
				beam(k.m, "Pier", at(lerp(z0, z1, j / st)), at(lerp(z0, z1, (j + 1) / st)), w, D.pier_d, f.n, P.Stone)
			end
			for z = z0 + D.tie, z1 - D.tie / 2, D.tie do
				onFace(
					k.m,
					"PierTie",
					f,
					a - D.tie_w / 2,
					a + D.tie_w / 2,
					-T.glass_in,
					inner(z),
					z - D.tie_w / 2,
					z + D.tie_w / 2,
					P.Fin
				)
			end
			local top = at(z1)
			if pr.ending == "flick" then
				-- a brush lift: a wedge rising outward off the pier's top
				local back = Vector3.new(f.n[1], 0, -f.n[2])
				partAt(
					k.m,
					"PierEnd",
					CFrame.fromMatrix(
						Kit.world(top[1], top[2], z1 + D.end_h / 2),
						Vector3.yAxis:Cross(back),
						Vector3.yAxis,
						back
					),
					Vector3.new(w, D.end_h, D.pier_d),
					P.Stone,
					"WedgePart"
				)
			elseif pr.ending == "taper" then
				local tip = {
					top[1] + f.n[1] * pr.lean * D.end_h / (z1 - z0),
					top[2] + f.n[2] * pr.lean * D.end_h / (z1 - z0),
					z1 + D.end_h,
				}
				beam(k.m, "PierEnd", top, tip, w * D.pier_thin, D.pier_d * D.pier_thin, f.n, P.Stone)
			end
		end
		k.flush()
		k.open("Crown")
		local hc = half(zcap - 1) + Cp.over
		local zw = t.top - Cp.well
		slab(k.m, "Inkstone", c, hc, hc, zcap, zw, P.Stone)
		slab(k.m, "InkWell", c, hc - Cp.rim * hc, hc - Cp.rim * hc, zw, zw + Cp.ink, P.BlackStone)
		for q, f in faces(c, hc, hc) do
			local r = Cp.rim * hc
			local a0, a1 = span(f, r)
			if q == Cp.slot_face then
				onFace(k.m, "InkstoneRim", f, a0, -Cp.slot / 2, -r, 0, zw, t.top, P.Stone)
				onFace(k.m, "InkstoneRim", f, Cp.slot / 2, a1, -r, 0, zw, t.top, P.Stone)
			else
				onFace(k.m, "InkstoneRim", f, a0, a1, -r, 0, zw, t.top, P.Stone)
			end
		end
	end

	return {
		hanji_lantern = hanji_lantern,
		jade_pagoda = jade_pagoda,
		ink_stone = ink_stone,
	}
end

return ContextDesignsTradition
