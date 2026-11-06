--!strict
-- How far a laser beam may run when its cast hit nothing (brief 46 item 6): where the roof or a tower isn't streamed in,
-- the plan stands in for them. Only for a cast with no hit: the roof's real underside is above the dry zone's ZMax (its
-- lowest underside) in places, so this must never cut a beam the world would have stopped later. Pure Luau, no Roblox
-- API: StadiumLaserStops passes the plan's values and DryZone's inside in, and the offline test drives it.
-- World terms are the Seoul data's: X = x, Y = input.ground + z, Z = -y (studio/sky/client/DryZone.luau).
--   BeamLimit.new(input) -> Limit
--     input.polygons, .zMax and .zTop are the plan's Roof.DryZone, .ground its Root.z, .inside DryZone.inside, .centreX,
--     .centreY and .floorZ the plan's Floor.Centre and Floor.Z, .rings the plan's Production.Rings. The footprint's radius is
--     precomputed: the largest distance from the centre to a polygon's vertex
--   BeamLimit.allowed(limit, ox, oy, oz, ex, ey, ez) -> number
--     the studs of the world segment origin to end the beam may draw, the least of:
--       the segment's whole length;
--       a beam that starts at or below ZMax and rises past it, where it crosses ZMax over a polygon (over none it goes
--         out into the open, and rule three leaves it alone);
--       any other beam, where it leaves the footprint's radius from the centre (none for a beam never inside it), and
--         one that starts above ZMax and rises past ZTop, the roof's highest, where it crosses ZTop over a polygon;
--       a beam that starts above the floor and reaches it, at the floor;
--       where it first enters a ring's band (its annulus between ZMin and ZMax), but for a band it starts inside.
--   BeamLimit.aboveHeads(oy, dy, max, minY) -> number
--     the longest a beam from height oy, along a unit direction whose height part is dy, may be to stay at or over minY
--     (the plan's LaserMinZ as a world height), at most max. Not a stand-in: it holds with a hit too, so the caller casts
--     only this far. A beam that doesn't fall keeps max; a lens under minY has nothing to give and falls to 0
--   BeamLimit.landings(rows, ground) -> { Landing }
--     the plan's Production.Landings as the boxes clearOfLandings reads, each Limit as a world height
--   BeamLimit.clearOfLandings(landings, ox, oy, oz, dx, dy, dz, max) -> number
--     the longest a beam from the world point, along a unit direction, may be without entering a landing's head-height
--     volume (over its box, at or under its Limit), at most max: a person may stand on any landing, the beam's own
--     pylon's too. Like aboveHeads it holds with a hit, so the caller casts only this far
-- Allocation: none. State: each Limit's own, read only; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.BeamLimit. Mirror of studio/club/client/BeamLimit.luau.
-- Test: studio/club/tests/show/beam_limit.luau.

export type Point = { x: number, y: number }
-- DryZone.inside: whether a plan point is in (or on the edge of) a simple polygon
export type Inside = (pts: { Point }, x: number, y: number) -> boolean
-- a plan's ring band
export type RingRow = {
	Centre: Point,
	InnerR: number,
	OuterR: number,
	ZMin: number,
	ZMax: number,
}
export type Input = {
	rings: { RingRow },
	polygons: { { Point } },
	zMax: number,
	ground: number,
	inside: Inside,
	centreX: number,
	centreY: number,
	floorZ: number,
	zTop: number,
}
-- a plan's landing row: its box and the height a head on it needs
export type LandingRow = {
	C: { x: number, y: number, z: number },
	S: { x: number, y: number, z: number },
	Yaw: number,
	Limit: number,
}
-- a landing in plan terms: its centre, its axes' unit vector, half sizes along and across, and its Limit as a world height
export type Landing = { x: number, y: number, ux: number, uy: number, along: number, across: number, topY: number }
-- a ring's band in world terms: its centre, its radii squared and its heights
export type Band = { x: number, z: number, innerSq: number, outerSq: number, lowY: number, highY: number }
export type Limit = {
	bands: { Band },
	polygons: { { Point } },
	inside: Inside,
	-- the centre in world terms
	centreX: number,
	centreZ: number,
	radius: number,
	-- ZMax and the floor as world heights
	topY: number,
	floorY: number,
	-- ZTop as a world height
	ceilY: number,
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
	local bands: { Band } = table.create(#input.rings)
	for i, ring in input.rings do
		bands[i] = table.freeze({
			x = ring.Centre.x,
			z = -ring.Centre.y,
			innerSq = ring.InnerR * ring.InnerR,
			outerSq = ring.OuterR * ring.OuterR,
			lowY = input.ground + ring.ZMin,
			highY = input.ground + ring.ZMax,
		})
	end
	return table.freeze({
		bands = table.freeze(bands),
		polygons = input.polygons,
		inside = input.inside,
		centreX = input.centreX,
		centreZ = -input.centreY,
		radius = math.sqrt(far),
		topY = input.ground + input.zMax,
		floorY = input.ground + input.floorZ,
		ceilY = input.ground + input.zTop,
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

-- the share of the segment where it first enters the band, or 1: none, or it starts inside the band
local function bandShare(b: Band, ox: number, oy: number, oz: number, dx: number, dy: number, dz: number): number
	local lo, hi = 0, 1
	if dy == 0 then
		if oy < b.lowY or oy > b.highY then
			return 1
		end
	else
		local at, to = (b.lowY - oy) / dy, (b.highY - oy) / dy
		lo, hi = math.max(lo, math.min(at, to)), math.min(hi, math.max(at, to))
	end
	local rx, rz = ox - b.x, oz - b.z
	local a = dx * dx + dz * dz
	local q = rx * rx + rz * rz
	if a == 0 then
		-- straight up or down: its radius never changes
		return if lo > 0 and lo <= hi and q >= b.innerSq and q <= b.outerSq then lo else 1
	end
	local half = rx * dx + rz * dz
	local outer = half * half - a * (q - b.outerSq)
	if outer <= 0 then
		return 1
	end
	local root = math.sqrt(outer)
	lo, hi = math.max(lo, (-half - root) / a), math.min(hi, (-half + root) / a)
	local inner = half * half - a * (q - b.innerSq)
	if inner > 0 then
		-- inside the inner radius it's in the hole: on to where it leaves that
		local through = math.sqrt(inner)
		if lo > (-half - through) / a and lo < (-half + through) / a then
			lo = (-half + through) / a
		end
	end
	return if lo > 0 and lo <= hi then lo else 1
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
		if oy > l.topY and oy <= l.ceilY and ey > l.ceilY then
			local t = (l.ceilY - oy) / dy
			if overRoof(l, ox + dx * t, oz + dz * t) then
				share = math.min(share, t)
			end
		end
	end
	if oy > l.floorY and ey < l.floorY then
		share = math.min(share, (l.floorY - oy) / dy)
	end
	for _, band in l.bands do
		share = math.min(share, bandShare(band, ox, oy, oz, dx, dy, dz))
	end
	return share * math.sqrt(dx * dx + dy * dy + dz * dz)
end

function BeamLimit.aboveHeads(oy: number, dy: number, max: number, minY: number): number
	if dy >= 0 then
		return max
	end
	return math.clamp((minY - oy) / dy, 0, max)
end

function BeamLimit.landings(rows: { LandingRow }, ground: number): { Landing }
	local out: { Landing } = table.create(#rows)
	for i, row in rows do
		local yaw = math.rad(row.Yaw)
		out[i] = table.freeze({
			x = row.C.x,
			y = row.C.y,
			ux = math.cos(yaw),
			uy = math.sin(yaw),
			along = row.S.x / 2,
			across = row.S.y / 2,
			topY = ground + row.Limit,
		})
	end
	return table.freeze(out)
end

-- the stretch lo..hi of a line at p moving d per stud that stays within half of 0
local function slab(p: number, d: number, half: number, lo: number, hi: number): (number, number)
	if d == 0 then
		if math.abs(p) > half then
			return 1, 0
		end
		return lo, hi
	end
	local a, b = (-half - p) / d, (half - p) / d
	return math.max(lo, math.min(a, b)), math.min(hi, math.max(a, b))
end

function BeamLimit.clearOfLandings(
	landings: { Landing },
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	max: number
): number
	local out = max
	-- plan y is world -Z
	local px, py, vx, vy = ox, -oz, dx, -dz
	for _, b in landings do
		-- under its Limit at all before out?
		if oy <= b.topY or oy + dy * out <= b.topY then
			local rx, ry = px - b.x, py - b.y
			local lo, hi = slab(rx * b.ux + ry * b.uy, vx * b.ux + vy * b.uy, b.along, 0, out)
			lo, hi = slab(-rx * b.uy + ry * b.ux, -vx * b.uy + vy * b.ux, b.across, lo, hi)
			-- the height's one sided: at or under the Limit
			if dy > 0 then
				hi = math.min(hi, (b.topY - oy) / dy)
			elseif dy < 0 then
				lo = math.max(lo, (b.topY - oy) / dy)
			elseif oy > b.topY then
				hi = -1
			end
			if lo <= hi then
				out = lo
			end
		end
	end
	return out
end

return table.freeze(BeamLimit)
