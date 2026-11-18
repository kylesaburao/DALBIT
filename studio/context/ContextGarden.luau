--!strict
-- The Sky Garden's pieces in the context kit: the house's Korean maple, and an open garden floor on a tower's shaft.
-- The garden is built with Context.Finish, which Context hands in (ContextGarden.new(F); a sibling can't require
-- Context); the maple takes its finishes as arguments.
--
-- Contract:
--   ContextGarden.maple(m, t, Z, sink, f) -> m   the maple (maple_plan.py's record t, read from a plan's export): its
--     trunk from the base to the fork and on, half as thick, to the top, its limbs and twigs, and its leaf plates.
--     f = { bark, red, green }, t.red picking the leaf. The Sky Garden's maples, the district's accents and the G
--     hall's lounge pair.
--   ContextGarden.new(F: Finishes) -> Garden
--   Garden.garden(m, g)   an open garden floor between g.z0 and g.z1 on the outline g.p: a deck with a brass line, a
--     lawn, optionally a glass core, columns along the sides, trees half way between the core and the edge, and with
--     `roof` a ring beam on top. g = ContextTypes.GardenSpec
-- ModuleScript at ServerStorage.DalbitContext.ContextGarden. Mirror of studio/context/ContextGarden.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Geom = require("./ContextGeom")
local Members = require("./ContextMembers")
local Types = require("./ContextTypes")

type Finish = Types.Finish
type Finishes = Types.Finishes
type Opts = Types.Opts
type Pt = Types.Pt
type GardenSpec = Types.GardenSpec

-- a maple's record: heights are levels above the plan height Z; branches are { from, to, radius } and leaves
-- { x, y, z, side, thickness, turn x, turn y, turn z } (the turn CFrame.Angles takes, in degrees)
export type Maple = {
	x: number,
	y: number,
	base: number,
	r: number,
	fork: { number },
	top: { number },
	branches: { { any } },
	leaves: { { number } },
	red: boolean?,
}
export type MapleFinishes = { bark: Finish, red: Finish, green: Finish }
export type Garden = { garden: (m: Instance, g: GardenSpec) -> () }

local P = Kit.Palette
local OPT, DT = Geom.OPT, Geom.DT
local slab, faces = Geom.slab, Geom.faces
local ring = Members.ring

local ContextGarden = {}

-- The house's Korean maple (maple_plan.py's record t, read from a plan's export): its trunk from the base to the
-- fork and on, half as thick, to the top, its limbs and twigs (t.branches: from, to, radius), and its leaf plates
-- (t.leaves: centre, side, thickness and the turn CFrame.Angles takes, in degrees), layered in pads through the
-- crown. t's heights are levels above the plan height Z; the trunk starts `sink` under its base (into the floor
-- finish or the soil). f: { bark, red, green }, t.red picking the leaf. Out of reach above the fork, the limbs and
-- the leaves don't collide. The Sky Garden's maples, the district's accents and the G hall's lounge pair.
local LEAF: Opts = { decor = true } -- a maple's crown: no collision, its shade cast
function ContextGarden.maple(m: Instance, t: Maple, Z: number, sink: number, f: MapleFinishes): Instance
	local fk, tp = t.fork, t.top
	Kit.tube(m, "MapleTrunk", t.x, t.y, Z + t.base - sink, fk[1], fk[2], Z + fk[3], t.r, f.bark)
	Kit.tube(m, "MapleTrunk", fk[1], fk[2], Z + fk[3], tp[1], tp[2], Z + tp[3], t.r / 2, f.bark, LEAF)
	for _, br in t.branches do
		Kit.tube(
			m,
			"MapleBranch",
			br[1][1],
			br[1][2],
			Z + br[1][3],
			br[2][1],
			br[2][2],
			Z + br[2][3],
			br[3],
			f.bark,
			LEAF
		)
	end
	local leaf = t.red and f.red or f.green
	for _, l in t.leaves do
		local p = Kit.boxAt(m, "MapleLeaves", l[1], l[2], Z + l[3], l[4], l[4], l[5], 0, leaf, LEAF)
		p.CFrame = CFrame.new(Kit.world(l[1], l[2], Z + l[3]))
			* CFrame.Angles(math.rad(l[6]), math.rad(l[7]), math.rad(l[8]))
	end
	return m
end

function ContextGarden.new(F: Finishes): Garden
	-- Open garden floor between z0 and z1 on the outline p ({c, hx, hy, yaw}): a deck with a brass
	-- line, a lawn, optionally a glass core (`core`, a share of the outline), columns along the sides
	-- (`cols` per side, corners included), trees half way between the core and the edge (`trees` per
	-- side, canopy sizes `tree` = {min, max}), and with `roof` a ring beam on top (without it the
	-- shaft above closes the garden). `sides` (a set of face indices) limits columns and trees.
	-- g = {p, z0, z1, deck, core, cols, col_r, trees, tree, sides, roof, rng}
	local function garden(m: Instance, g: GardenSpec)
		local p = g.p
		local Ga, Br, Tr = DT.garden, DT.brass, DT.tree
		local f0 = g.z0 + g.deck
		local mid = (g.z0 + f0) / 2
		slab(m, "Deck", p.c, p.hx, p.hy, g.z0, f0, P.Concrete, p.yaw)
		slab(m, "DeckBrass", p.c, p.hx + Br.proud, p.hy + Br.proud, mid - Br.half, mid + Br.half, P.Brass, p.yaw)
		slab(m, "Lawn", p.c, p.hx - DT.lawn.inset, p.hy - DT.lawn.inset, f0, f0 + DT.lawn.h, P.Lawn, p.yaw)
		local core = g.core or 0
		if core > 0 then
			slab(m, "Core", p.c, p.hx * core, p.hy * core, f0, g.z1, F.TowerGlass, p.yaw)
		end
		local seen: { [string]: boolean }, trunks: { Pt } = {}, {}
		local r = g.col_r
		for i, f in faces(p.c, p.hx, p.hy, p.yaw) do
			if not g.sides or g.sides[i] then
				for j = 0, g.cols - 1 do
					local a = -f.h + r + Ga.col_gap + j * (2 * f.h - 2 * r - 2 * Ga.col_gap) / (g.cols - 1)
					local x = f.o[1] + f.u[1] * a - f.n[1] * (r + Ga.col_gap)
					local y = f.o[2] + f.u[2] * a - f.n[2] * (r + Ga.col_gap)
					local key = string.format("%.2f,%.2f", x, y)
					if not seen[key] then
						seen[key] = true
						Kit.cylinder(m, "Column", x, y, f0, g.z1, r, P.Concrete, OPT)
					end
				end
				local depth = (f.ux and p.hy or p.hx) * (1 - core) / 2
				for j = 1, g.trees do
					local a = -f.h + (j - 0.5) * 2 * f.h / g.trees
					local x = f.o[1] + f.u[1] * a - f.n[1] * depth
					local y = f.o[2] + f.u[2] * a - f.n[2] * depth
					local sz = g.rng:NextNumber(g.tree[1], g.tree[2])
					local trunk = sz * Ga.trunk
					-- two faces' corner trees whose trunks would touch (a core near a third of the plate puts them
					-- on one spot) are one tree, built once
					local same = false
					for _, q in trunks do
						if math.max(math.abs(q[1] - x), math.abs(q[2] - y)) < Tr.trunk then
							same = true
						end
					end
					if not same then
						table.insert(trunks, { x, y })
						Kit.boxAt(m, "Trunk", x, y, f0 + trunk / 2, Tr.trunk, Tr.trunk, trunk, 0, P.Bark, OPT)
						Kit.boxAt(
							m,
							"Canopy",
							x,
							y,
							f0 + trunk,
							sz,
							sz,
							sz * Ga.canopy_h,
							g.rng:NextNumber(0, Tr.yaw),
							P.Foliage,
							OPT
						)
						Kit.boxAt(
							m,
							"Canopy",
							x,
							y,
							f0 + trunk + sz * Ga.top_rise,
							sz * Tr.top,
							sz * Tr.top,
							sz * Ga.top_h,
							g.rng:NextNumber(0, Tr.yaw),
							P.Foliage,
							OPT
						)
					end
				end
			end
		end
		if g.roof then
			ring(m, "Pergola", p, 0, g.roof, g.z1 - g.roof, g.z1, P.Fin)
		end
	end

	return { garden = garden }
end

return ContextGarden
