--!strict
-- A skyline or own-tower junction floor, the sky storey a tower repeats: decks with a recessed brass line, columns
-- with brass rings, a glass balustrade, an inner glass room with a lit ceiling, a dark core and tables, and with
-- `green` a lawn and trees with benches round the room. Built with Context.Finish, which Context hands in
-- (ContextJunction.new(F); a sibling can't require Context).
--
-- Contract:
--   ContextJunction.new(F: Finishes) -> Junction
--   Junction.junction(m, j)   a junction floor between z0 and z1 into m
--     j = {c, hx, hy, z0, z1, deck, out (deck overhang), cols = {{x, y, r}}, room_in, trees, green, rng}
--     (ContextTypes.JunctionSpec); the dancheong frame's twins and the own tower build it
-- ModuleScript at ServerStorage.DalbitContext.ContextJunction. Mirror of studio/context/ContextJunction.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Geom = require("./ContextGeom")
local Types = require("./ContextTypes")

type Finishes = Types.Finishes
type JunctionSpec = Types.JunctionSpec

export type Junction = { junction: (m: Instance, j: JunctionSpec) -> () }

local P = Kit.Palette
local OPT, SET, DT = Geom.OPT, Geom.SET, Geom.DT
local slab, faces, onFace = Geom.slab, Geom.faces, Geom.onFace

local ContextJunction = {}

function ContextJunction.new(F: Finishes): Junction
	-- Neighbouring trees' canopies may overlap at one height: the canopies of tree k on face i stand this many
	-- coplanar steps up, the faces two steps apart and the trees along a face alternating, so no two neighbours (along a
	-- face or across a corner) share a face.
	local function treeLift(i: number, k: number): number
		return SET * (2 * (i - 1) + k % 2)
	end

	-- A junction floor between z0 and z1: decks with a recessed brass line, columns with brass
	-- rings, a glass balustrade, an inner glass room with a lit ceiling, a dark core and tables,
	-- and with `green` a lawn and trees with benches round the room.
	-- j = {c, hx, hy, z0, z1, deck, out (deck overhang), cols = {{x, y, r}}, room_in, trees, green, rng}
	local function junction(m: Instance, j: JunctionSpec)
		local c, hx, hy, z0, z1, dk = j.c, j.hx, j.hy, j.z0, j.z1, j.deck
		local J, Br, Tr = DT.junction, DT.brass, DT.tree
		local ox, oy = hx + j.out, hy + j.out
		for _, zz in { { z0, z0 + dk }, { z1 - dk, z1 } } do
			slab(m, "Deck", c, ox, oy, zz[1], zz[2], P.Concrete)
			slab(
				m,
				"DeckBrass",
				c,
				ox + Br.proud,
				oy + Br.proud,
				(zz[1] + zz[2]) / 2 - Br.half,
				(zz[1] + zz[2]) / 2 + Br.half,
				P.Brass
			)
		end
		local f0, f1 = z0 + dk, z1 - dk
		for _, col in j.cols do
			Kit.cylinder(m, "Column", col[1], col[2], f0, f1, col[3], P.Concrete, OPT)
			Kit.cylinder(m, "ColumnRing", col[1], col[2], f0, f0 + J.ring_h, col[3] + J.ring_out, P.Brass, OPT)
			Kit.cylinder(m, "ColumnRing", col[1], col[2], f1 - J.ring_h, f1, col[3] + J.ring_out, P.Brass, OPT)
		end
		for _, f in faces(c, ox, oy) do
			onFace(
				m,
				"Balustrade",
				f,
				-f.h + J.glass_end,
				f.h - J.glass_end,
				-J.glass_d[2],
				-J.glass_d[1],
				f0,
				f0 + J.glass_h,
				P.Glass
			)
			-- the rails butt at the corners: those along the outline's x run to the others' outer faces, the
			-- others stop on their inner faces
			local e = f.ux and J.rail_d[1] or J.rail_d[2]
			onFace(
				m,
				"Rail",
				f,
				-f.h + e,
				f.h - e,
				-J.rail_d[2],
				-J.rail_d[1],
				f0 + J.glass_h,
				f0 + J.rail_top,
				P.Brass
			)
		end
		local rx, ry = hx - j.room_in, hy - j.room_in
		slab(m, "Room", c, rx, ry, f0, f1, P.Glass)
		slab(m, "RoomCeiling", c, rx - J.ceiling_in, ry - J.ceiling_in, f1 - J.ceiling_h, f1, P.Glow)
		slab(m, "RoomCore", c, rx * J.core, ry * J.core, f0, f1, F.TowerGlass)
		for _, f in faces(c, rx, ry) do
			for k = -1, 1 do
				onFace(
					m,
					"Table",
					f,
					k * f.h * J.table_at - J.table_half,
					k * f.h * J.table_at + J.table_half,
					-J.table_d[2],
					-J.table_d[1],
					f0,
					f0 + J.table_h,
					P.Hood
				)
			end
		end
		if j.green then
			slab(m, "Lawn", c, ox - DT.lawn.inset, oy - DT.lawn.inset, f0, f0 + DT.lawn.h, P.Lawn)
			for i, f in faces(c, (hx + rx) / 2, (hy + ry) / 2) do
				for k = 1, j.trees do
					local a = -f.h + (k - 0.5) * 2 * f.h / j.trees
					local x, y = f.o[1] + f.u[1] * a, f.o[2] + f.u[2] * a
					local sz = j.rng:NextNumber(J.tree[1], J.tree[2])
					local clear = true
					for _, col in j.cols do
						if math.max(math.abs(col[1] - x), math.abs(col[2] - y)) < sz / 2 + col[3] then
							clear = false
						end
					end
					if clear then
						Kit.boxAt(m, "Trunk", x, y, f0 + J.trunk_z, Tr.trunk, Tr.trunk, J.trunk_h, 0, P.Bark, OPT)
						local lift = treeLift(i, k)
						Kit.boxAt(
							m,
							"Canopy",
							x,
							y,
							f0 + J.canopy_z + lift,
							sz,
							sz,
							J.canopy_h,
							j.rng:NextNumber(0, Tr.yaw),
							P.Foliage,
							OPT
						)
						Kit.boxAt(
							m,
							"Canopy",
							x,
							y,
							f0 + J.top_z + lift,
							sz * Tr.top,
							sz * Tr.top,
							J.top_h,
							j.rng:NextNumber(0, Tr.yaw),
							P.Foliage,
							OPT
						)
					end
					if k < j.trees then
						local b = a + f.h / j.trees
						onFace(
							m,
							"Bench",
							f,
							b - J.bench_half,
							b + J.bench_half,
							-J.bench_d,
							J.bench_d,
							f0 + DT.lawn.h,
							f0 + J.bench_top,
							P.BlackStone
						)
					end
				end
			end
		end
	end

	return { junction = junction }
end

return ContextJunction
