--!strict
-- The updraft's fall edge (README section 32): pure Luau on plain values, shared by UpdraftRules (the zones, the carry),
-- UpdraftRing (GUST's ring as edges), the scripts and the offline tests (studio/player/tests/updraft_ring.luau).
-- An edge is a straight run of a guard in its owner's plan terms: (x, y) a point on the guard's centre line, (ux, uy)
-- the unit direction along it and (nx, ny) the unit direction across it that leads outward. In an edge's own terms a
-- point is (a, o, h): a along from (x, y), o out past the centre line (negative inside), h up from the edge's floor.
-- Fields: name, owner (a Kit.Updraft owner key: the model whose presence makes it live), x, y, ux, uy, nx, ny, a0 and
-- a1 (the open span along it), floor (the plan z of the walking level inside it: a set-down's), guardTop (the plan z of
-- the guard's top: the carry clears it), ceil (the plan z the band reaches up to), outer (o of the guard's outer face),
-- inner (how far inside the line the guard stands), slab (o of the floor's outer edge: a rising body clears it),
-- spared (boxes in its owner's plan terms, { x0, y0, z0, x1, y1, z1 }, a root inside which is never caught) and within
-- (the guard's whole closed line in its owner's plan terms, { { x, y } }, a root inside which is never caught; nil:
-- none), and live (false while its owner isn't built).
--   UpdraftEdge.toLocal(e, x, y, z) -> a, o, h      -- a plan point in e's terms
--   UpdraftEdge.toPlan(e, a, o, h) -> x, y, z       -- and back
--   UpdraftEdge.vecLocal(e, dx, dy, dz) -> va, vo, vh -- a plan vector in e's terms (no offset)
--   UpdraftEdge.vecPlan(e, va, vo, vh) -> dx, dy, dz  -- and back
--   UpdraftEdge.inside(pts, x, y) -> boolean       -- whether plan (x, y) is in (or on) the simple polygon pts
--   UpdraftEdge.spares(e, x, y, z) -> boolean      -- whether e never catches a root at plan (x, y, z): inside its
--                                                  -- within, or inside one of its spared boxes
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftEdge. Mirror of studio/player/client/UpdraftEdge.luau in the
-- project folder.
local UpdraftEdge = {}

export type Point = { x: number, y: number }
export type Spared = { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }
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
	spared: { Spared },
	within: { Point }?,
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

-- By crossings of a ray towards +x, each edge read from its lower end, in either winding; a point on an edge is
-- inside. The crossing test of DryZone.inside (ReplicatedStorage.DalbitSky, the sky system's), which a pure module here
-- can't require: its offline path and its place path differ.
function UpdraftEdge.inside(pts: { Point }, x: number, y: number): boolean
	local n = #pts
	local odd = false
	for i, a in pts do
		local b = pts[i % n + 1]
		local lo, hi = a, b
		if b.y < a.y then
			lo, hi = b, a
		end
		local side = (hi.x - lo.x) * (y - lo.y) - (hi.y - lo.y) * (x - lo.x)
		if side == 0 and y >= lo.y and y <= hi.y and x >= math.min(a.x, b.x) and x <= math.max(a.x, b.x) then
			return true
		end
		if side > 0 and y >= lo.y and y < hi.y then
			odd = not odd
		end
	end
	return odd
end

function UpdraftEdge.spares(e: Edge, x: number, y: number, z: number): boolean
	local within = e.within
	if within ~= nil and UpdraftEdge.inside(within, x, y) then
		return true
	end
	for _, b in e.spared do
		if b.x0 <= x and x <= b.x1 and b.y0 <= y and y <= b.y1 and b.z0 <= z and z <= b.z1 then
			return true
		end
	end
	return false
end

return table.freeze(UpdraftEdge)
