--!strict
-- GUST's ring as the updraft's fall edges (brief 66 21.37, the user: "Keep it so a player cannot jump off gust tower";
-- README section 32): pure Luau on Kit.Updraft.Ring, for UpdraftRules.edges and the offline tests
-- (studio/player/tests/updraft_ring.luau).
-- Kit.Updraft.Ring holds the rail on block 2's band round the ring outside J, one entry per face and chamfer of block
-- 2's outline: its Name, its Spared boxes and its Rail rows { x, y, top, floor } in turn round the ring (the rail's
-- centre line in plate x and y, its top and the eave's top at its inner foot, plan z), a corner's row shared by two
-- entries; and the ring's Hub (GUST's axis, { x, y }). Between two rows the rail runs straight, so each pair of rows is
-- one edge (UpdraftEdge.Edge):
--   along the centre line from the first row to the second (a0 0, a1 its length), outward away from the hub; floor
--   the first row's floor, rising along it to the second's (slope; the eave's top rises outward, so a set-down inside
--   the rail never stands in it), guardTop the higher of their tops, ceil Ring.Ceil (J's roof), outer and inner half
--   the rail's thickness (Ring.RailT), slab the eave's outer edge (Ring.Slab), no step; its hub the ring's, so it
--   catches only in its own sector and nothing inside the rail (the ring, J, the court, the building) is caught
--   however a near-corner run's line goes on past its ends; spared its entry's boxes.
--   UpdraftRing.edges(ring, owner) -> { Edge }    -- one per straight run, in turn, each named its entry's Name and its
--                                                 -- run's number along it (East1, East2, ...)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftRing. Mirror of studio/player/client/UpdraftRing.luau in the
-- project folder.
local UpdraftEdge = require("./UpdraftEdge")

local UpdraftRing = {}

type Edge = UpdraftEdge.Edge
-- Kit.Updraft.Ring's shape (Kit's own doc)
export type Entry = { Name: string, Spared: { { number } }, Rail: { { number } } }
export type Ring = { RailT: number, Slab: number, Ceil: number, Hub: { number }, Edges: { Entry } }

-- a Rail row's fields by index, and the Hub's
local X, Y, TOP, FLOOR = 1, 2, 3, 4
-- a Spared box's fields by index (Kit.Room.KeepOut's order)
local X0, Y0, Z0, X1, Y1, Z1 = 1, 2, 3, 4, 5, 6

function UpdraftRing.edges(ring: Ring, owner: string): { Edge }
	local cx, cy = ring.Hub[X], ring.Hub[Y]
	local half = ring.RailT / 2
	local list: { Edge } = {}
	for _, entry in ring.Edges do
		local spared: { UpdraftEdge.Spared } = {}
		for _, b in entry.Spared do
			table.insert(spared, { x0 = b[X0], y0 = b[Y0], z0 = b[Z0], x1 = b[X1], y1 = b[Y1], z1 = b[Z1] })
		end
		for i = 1, #entry.Rail - 1 do
			local p, q = entry.Rail[i], entry.Rail[i + 1]
			local dx, dy = q[X] - p[X], q[Y] - p[Y]
			local len = math.sqrt(dx * dx + dy * dy)
			local ux, uy = dx / len, dy / len
			-- outward: the side of the run away from the hub
			local nx, ny = uy, -ux
			if (p[X] - cx) * nx + (p[Y] - cy) * ny < 0 then
				nx, ny = -nx, -ny
			end
			table.insert(list, {
				name = entry.Name .. i,
				owner = owner,
				x = p[X],
				y = p[Y],
				ux = ux,
				uy = uy,
				nx = nx,
				ny = ny,
				a0 = 0,
				a1 = len,
				floor = p[FLOOR],
				guardTop = math.max(p[TOP], q[TOP]),
				ceil = ring.Ceil,
				outer = half,
				inner = half,
				slab = ring.Slab,
				slope = (q[FLOOR] - p[FLOOR]) / len,
				stepA0 = 0,
				stepA1 = 0,
				stepRise = 0,
				cx = cx,
				cy = cy,
				spared = spared,
			})
		end
	end
	return list
end

return table.freeze(UpdraftRing)
