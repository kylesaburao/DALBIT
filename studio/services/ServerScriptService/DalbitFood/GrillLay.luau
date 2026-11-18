--!strict
-- Where a grill piece with no point of its own lies (brief 73): a free place on the cooking area at the piece's own
-- footprint, clear of every piece already there. Pure Luau on plane coordinates (studs, the plane's X along the strips),
-- so the offline tests drive it. Every piece lies along the plane's X: a strip or a bite is its cut's L times its share of
-- the strip's length (Grill's `len`) long and the cut's W wide, a whole piece (a side) its cut's L by W.
--
--   GrillLay.rectOf(pos, len, cut) -> Rect                 the footprint of a piece centred at pos
--   GrillLay.overlap(a, b, gap) -> boolean                  the footprints are closer than gap (or cross)
--   GrillLay.free(shape, len, cut, taken, gap, cell) -> Pos?   the free centre for a piece of that share of the cut's
--                                                           length, or nil when the grate has none
-- A Shape is the cooking area (the pan's circle of radius r, or the rectangle of half extents hx, hz). The grate is cut
-- into cells of `cell` (the largest cut's footprint) plus gap (FoodRules.grillSpots). A cell holds one strip or side, or
-- the bites that fit along it, and a bite goes to a cell that already has pieces before an empty one, so a full grill's
-- slots (a strip Strip.Pieces, a side its class's Slots, a bite 1) never need more cells than the grate has. Where no cell
-- has room (pieces a hand laid off the cells, or bites taken from many cells), a free place touching a neighbour or the
-- rim; nil only when the grate has none.
local FoodRules = require("./FoodRules")

export type Pos = { x: number, z: number }
export type Rect = { x: number, z: number, w: number, d: number }
export type Shape = { round: boolean, r: number, hx: number, hz: number }
export type Cut = { L: number, W: number }

local GrillLay = {}

function GrillLay.rectOf(pos: Pos, len: number, cut: Cut): Rect
	return { x = pos.x, z = pos.z, w = cut.L * len, d = cut.W }
end

function GrillLay.overlap(a: Rect, b: Rect, gap: number): boolean
	return math.abs(a.x - b.x) < (a.w + b.w) / 2 + gap - 1e-9 and math.abs(a.z - b.z) < (a.d + b.d) / 2 + gap - 1e-9
end

local function clearAt(taken: { Rect }, at: Pos, w: number, d: number, gap: number): boolean
	local candidate: Rect = { x = at.x, z = at.z, w = w, d = d }
	for _, other in taken do
		if GrillLay.overlap(candidate, other, gap) then
			return false
		end
	end
	return true
end

-- how far from the middle along one axis a piece may sit, with its centre at `acrossAt` on the other axis, and still lie
-- on the grate (acrossHalf and alongHalf its half extents; limitAcross and limitAlong the rectangle's half extents); nil
-- when it fits at no place there
local function rim(
	shape: Shape,
	acrossAt: number,
	acrossHalf: number,
	alongHalf: number,
	limitAcross: number,
	limitAlong: number
): number?
	local far
	if shape.round then
		local rest = shape.r * shape.r - (math.abs(acrossAt) + acrossHalf) ^ 2
		if rest < 0 then
			return nil
		end
		far = math.sqrt(rest)
	else
		if math.abs(acrossAt) + acrossHalf > limitAcross then
			return nil
		end
		far = limitAlong
	end
	return if far >= alongHalf then far - alongHalf else nil
end

-- the gaps no lattice of this piece's size lines up with: the best of the places touching what is there or the rim
local function gapAt(shape: Shape, w: number, d: number, taken: { Rect }, gap: number): Pos?
	-- the offsets worth trying along each axis: the middle, and for each piece already there the places touching it (its
	-- gap off) or lined up with one of its edges, and the places touching the grate's rim at those offsets
	local xs, zs = { 0 }, { 0 }
	for _, o in taken do
		for _, sign in { -1, 1 } do
			table.insert(xs, o.x + sign * ((w + o.w) / 2 + gap))
			table.insert(xs, o.x + sign * (o.w - w) / 2)
			table.insert(zs, o.z + sign * ((d + o.d) / 2 + gap))
			table.insert(zs, o.z + sign * (o.d - d) / 2)
		end
		table.insert(xs, o.x)
		table.insert(zs, o.z)
	end
	local rims: { Pos } = {}
	for _, z in zs do
		local x = rim(shape, z, d / 2, w / 2, shape.hz, shape.hx)
		if x ~= nil then
			table.insert(rims, { x = x, z = z })
			table.insert(rims, { x = -x, z = z })
		end
	end
	for _, x in xs do
		local z = rim(shape, x, w / 2, d / 2, shape.hx, shape.hz)
		if z ~= nil then
			table.insert(rims, { x = x, z = z })
			table.insert(rims, { x = x, z = -z })
		end
	end
	local candidates: { Pos } = {}
	for _, x in xs do
		for _, z in zs do
			table.insert(candidates, { x = x, z = z })
		end
	end
	table.move(rims, 1, #rims, #candidates + 1, candidates)
	local best: Pos? = nil
	local bestD = math.huge
	for _, at in candidates do
		local dist = at.x * at.x + at.z * at.z
		local better = dist < bestD - 1e-9
			or (dist < bestD + 1e-9 and best ~= nil and (at.x < best.x or (at.x == best.x and at.z < best.z)))
		if
			better
			and FoodRules.grillFits(shape.round, shape.r, shape.hx, shape.hz, at, w, d)
			and clearAt(taken, at, w, d, gap)
		then
			best, bestD = at, dist
		end
	end
	return best
end

-- the cells of the grate: the lattice of the largest footprint (a strip) plus gap, the densest of FoodRules.grillLattices
local function cellsOf(shape: Shape, cell: Cut, gap: number): { Pos }
	return FoodRules.grillSpots(shape.round, shape.r, shape.hx, shape.hz, cell.L + gap, cell.W + gap)
end

-- whether a piece's centre lies in the cell centred at `at`
local function inCell(o: Rect, at: Pos, cell: Cut, gap: number): boolean
	return math.abs(o.x - at.x) <= (cell.L + gap) / 2 and math.abs(o.z - at.z) <= (cell.W + gap) / 2
end

function GrillLay.free(shape: Shape, len: number, cut: Cut, taken: { Rect }, gap: number, cell: Cut): Pos?
	local w, d = cut.L * len, cut.W
	-- a cell holds one whole strip or side, or the bites that fit along it side by side: a bite goes into a cell that
	-- already has pieces before an empty one, so what each slot needs is at most what the cells give
	local nx = math.max(1, math.floor((cell.L + gap) / (w + gap)))
	local nz = math.max(1, math.floor((cell.W + gap) / (d + gap)))
	local cells = cellsOf(shape, cell, gap)
	for _, wantUsed in { true, false } do
		for _, c in cells do
			local used = false
			for _, o in taken do
				if inCell(o, c, cell, gap) then
					used = true
					break
				end
			end
			if used == wantUsed then
				for iz = 1, nz do
					for ix = 1, nx do
						local at =
							{ x = c.x + (ix - (nx + 1) / 2) * (w + gap), z = c.z + (iz - (nz + 1) / 2) * (d + gap) }
						if clearAt(taken, at, w, d, gap) then
							return at
						end
					end
				end
			end
		end
	end
	return gapAt(shape, w, d, taken, gap)
end

return table.freeze(GrillLay)
