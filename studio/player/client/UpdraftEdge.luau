--!strict
-- The updraft's fall edge (README section 32): pure Luau on plain values, shared by UpdraftRules (the edges, the zones,
-- the carry), UpdraftRing (GUST's ring as edges), the scripts and the offline tests (studio/player/tests/updraft.luau,
-- updraft_ring.luau).
-- An edge is a straight run of a guard in its owner's plan terms: (x, y) a point on the guard's centre line, (ux, uy)
-- the unit direction along it and (nx, ny) the unit direction across it that leads outward. In an edge's own terms a
-- point is (a, o, h): a along from (x, y), o out past the centre line (negative inside), h up from the edge's floor.
-- Fields: name, owner (an UpdraftRules.Owner key: the model whose presence makes it live), x, y, ux, uy, nx, ny, a0
-- and a1 (the open span along it), floor (the plan z of its walking level inside), guardTop (the plan z of the guard's
-- top: the carry clears it), ceil (the plan z the band reaches up to), outer (o of the guard's outer face), inner (how
-- far inside the line the guard stands), slab (o of the floor's outer edge: a rising body clears it), slope (the
-- floor's rise per stud along it from (x, y), between a0 and a1: the ring's eave; 0 where level), stepA0, stepA1 and
-- stepRise (a raised floor along it from stepA0 to stepA1, stepRise over floor: the park's deck; 0 where none),
-- cx and cy (its hub, or nil: a guard that closes round a hub, each of its runs seen whole from it, catches a root
-- only in its own sector, between the rays from the hub through its two ends, so nothing inside the closed guard is
-- caught however a run's line goes on past its ends), spared (boxes in its owner's plan terms, { x0, y0, z0, x1, y1,
-- z1 }, a root inside which is never caught: x and y along plan x and y, or, where the box has ux and uy, along that
-- unit direction and the one a quarter turn counter-clockwise from it, measured from the plan's origin), stand (true
-- for a stand box's face, UpdraftStand; nil otherwise) and live (false while its owner isn't built).
--   UpdraftEdge.toLocal(e, x, y, z) -> a, o, h      -- a plan point in e's terms
--   UpdraftEdge.toPlan(e, a, o, h) -> x, y, z       -- and back
--   UpdraftEdge.vecLocal(e, dx, dy, dz) -> va, vo, vh -- a plan vector in e's terms (no offset)
--   UpdraftEdge.vecPlan(e, va, vo, vh) -> dx, dy, dz  -- and back
--   UpdraftEdge.inSector(e, x, y) -> boolean       -- whether plan (x, y) is in e's sector (always, with no hub)
--   UpdraftEdge.catches(e, x, y, z) -> boolean     -- whether e may catch a root at plan (x, y, z): in its sector and
--                                                  -- inside none of its spared boxes
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftEdge. Mirror of studio/player/client/UpdraftEdge.luau in the
-- project folder.
local UpdraftEdge = {}

export type Spared = {
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	ux: number?,
	uy: number?,
}
export type Edge = {
	name: string,
	owner: string,
	x: number,
	y: number,
	ux: number,
	uy: number,
	nx: number,
	ny: number,
	a0: number,
	a1: number,
	floor: number,
	guardTop: number,
	ceil: number,
	outer: number,
	inner: number,
	slab: number,
	slope: number,
	stepA0: number,
	stepA1: number,
	stepRise: number,
	cx: number?,
	cy: number?,
	spared: { Spared },
	stand: boolean?,
	live: boolean?,
}

function UpdraftEdge.toLocal(e: Edge, x: number, y: number, z: number): (number, number, number)
	local dx, dy = x - e.x, y - e.y
	return dx * e.ux + dy * e.uy, dx * e.nx + dy * e.ny, z - e.floor
end

function UpdraftEdge.toPlan(e: Edge, a: number, o: number, h: number): (number, number, number)
	return e.x + a * e.ux + o * e.nx, e.y + a * e.uy + o * e.ny, e.floor + h
end

function UpdraftEdge.vecLocal(e: Edge, dx: number, dy: number, dz: number): (number, number, number)
	return dx * e.ux + dy * e.uy, dx * e.nx + dy * e.ny, dz
end

function UpdraftEdge.vecPlan(e: Edge, va: number, vo: number, vh: number): (number, number, number)
	return va * e.ux + vo * e.nx, va * e.uy + vo * e.ny, vh
end

-- the cross product of (ax, ay) and (bx, by)
local function cross(ax: number, ay: number, bx: number, by: number): number
	return ax * by - ay * bx
end

function UpdraftEdge.inSector(e: Edge, x: number, y: number): boolean
	local cx, cy = e.cx, e.cy
	if cx == nil or cy == nil then
		return true
	end
	-- the run's ends from the hub, and the point; the run's turn round the hub sets which side is in
	local ax, ay = e.x + e.a0 * e.ux - cx, e.y + e.a0 * e.uy - cy
	local bx, by = e.x + e.a1 * e.ux - cx, e.y + e.a1 * e.uy - cy
	local px, py = x - cx, y - cy
	local turn = if cross(ax, ay, bx, by) >= 0 then 1 else -1
	return turn * cross(ax, ay, px, py) >= 0 and turn * cross(px, py, bx, by) >= 0
end

function UpdraftEdge.catches(e: Edge, x: number, y: number, z: number): boolean
	if not UpdraftEdge.inSector(e, x, y) then
		return false
	end
	for _, b in e.spared do
		local ux, uy = b.ux, b.uy
		local bx, by = x, y
		if ux ~= nil and uy ~= nil then
			bx, by = x * ux + y * uy, y * ux - x * uy
		end
		if b.x0 <= bx and bx <= b.x1 and b.y0 <= by and by <= b.y1 and b.z0 <= z and z <= b.z1 then
			return false
		end
	end
	return true
end

return table.freeze(UpdraftEdge)
