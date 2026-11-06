--!strict
-- How far a laser beam may run when its cast hit nothing (brief 46 item 6): where the roof or a tower isn't streamed in,
-- the plan stands in for them. Only for a cast with no hit: the roof's real underside is above the dry zone's ZMax (its
-- lowest underside) in places, so this must never cut a beam the world would have stopped later. Pure Luau, no Roblox
-- API: StadiumLaserStops passes the plan's values and DryZone's inside in, and the offline test drives it.
-- World terms are the Seoul data's: X = x, Y = input.ground + z, Z = -y (studio/sky/client/DryZone.luau).
--   BeamLimit.new(input) -> Limit
--     input.polygons and .zMax are the plan's Roof.DryZone, .ground its Root.z, .inside DryZone.inside, .centreX,
--     .centreY and .floorZ the plan's Floor.Centre and Floor.Z. The footprint's radius is precomputed: the largest distance from the
--     centre to a polygon's vertex
--   BeamLimit.allowed(limit, ox, oy, oz, ex, ey, ez) -> number
--     the studs of the world segment origin to end the beam may draw, the least of:
--       the segment's whole length;
--       a beam that starts at or below ZMax and rises past it, where it crosses ZMax over a polygon (over none it goes
--         out into the open, and rule three leaves it alone);
--       any other beam, where it leaves the footprint's radius from the centre (none for a beam never inside it);
--       a beam that starts above the floor and reaches it, at the floor.
--   BeamLimit.aboveHeads(oy, dy, max, minY) -> number
--     the longest a beam from height oy, along a unit direction whose height part is dy, may be to stay at or over minY
--     (the plan's LaserMinZ as a world height), at most max. Not a stand-in: it holds with a hit too, so the caller casts
--     only this far. A beam that doesn't fall keeps max; a lens under minY has nothing to give and falls to 0
-- Allocation: none. State: each Limit's own, read only; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.BeamLimit. Mirror of studio/club/client/BeamLimit.luau.
-- Test: studio/club/tests/show/beam_limit.luau.

export type Point = { x: number, y: number }
-- DryZone.inside: whether a plan point is in (or on the edge of) a simple polygon
export type Inside = (pts: { Point }, x: number, y: number) -> boolean
export type Input = {
	polygons: { { Point } },
	zMax: number,
	ground: number,
	inside: Inside,
	centreX: number,
	centreY: number,
	floorZ: number,
}
export type Limit = {
	polygons: { { Point } },
	inside: Inside,
	-- the centre in world terms
	centreX: number,
	centreZ: number,
	radius: number,
	-- ZMax and the floor as world heights
	topY: number,
	floorY: number,
}

local BeamLimit = {}

function BeamLimit.new(input: Input): Limit
	local far = 0
	for _, pts in input.polygons do
		for _, p in pts do
			local dx, dy = p.x - input.centreX, p.y - input.centreY
			far = math.max(far, dx * dx + dy * dy)
		end
	end
	return table.freeze({
		polygons = input.polygons,
		inside = input.inside,
		centreX = input.centreX,
		centreZ = -input.centreY,
		radius = math.sqrt(far),
		topY = input.ground + input.zMax,
		floorY = input.ground + input.floorZ,
	})
end

-- whether the world point's x and z lie over a polygon
local function overRoof(l: Limit, x: number, z: number): boolean
	for _, pts in l.polygons do
		if l.inside(pts, x, -z) then
			return true
		end
	end
	return false
end

-- the share of the segment where it leaves the radius from the centre, or 1: none when it never goes inside it
local function radiusShare(l: Limit, ox: number, oz: number, dx: number, dz: number): number
	local rx, rz = ox - l.centreX, oz - l.centreZ
	local a = dx * dx + dz * dz
	local c = rx * rx + rz * rz - l.radius * l.radius
	local b = rx * dx + rz * dz
	local disc = b * b - a * c
	if a == 0 or disc < 0 or (c >= 0 and b >= 0) then
		return 1
	end
	return math.min(1, (-b + math.sqrt(disc)) / a)
end

function BeamLimit.allowed(l: Limit, ox: number, oy: number, oz: number, ex: number, ey: number, ez: number): number
	local dx, dy, dz = ex - ox, ey - oy, ez - oz
	local share = 1
	if oy <= l.topY and ey > l.topY then
		local t = (l.topY - oy) / dy
		if overRoof(l, ox + dx * t, oz + dz * t) then
			share = t
		end
	else
		share = radiusShare(l, ox, oz, dx, dz)
	end
	if oy > l.floorY and ey < l.floorY then
		share = math.min(share, (l.floorY - oy) / dy)
	end
	return share * math.sqrt(dx * dx + dy * dy + dz * dz)
end

function BeamLimit.aboveHeads(oy: number, dy: number, max: number, minY: number): number
	if dy >= 0 then
		return max
	end
	return math.clamp((minY - oy) / dy, 0, max)
end

return table.freeze(BeamLimit)
