--!strict
-- How far a laser beam may run when its cast hit nothing (brief 46 item 6): where the roof or a tower isn't streamed in,
-- the plan stands in for them. Only for a cast with no hit: the roof's real underside is above the dry zone's ZMax (its
-- lowest underside) in places, so this must never cut a beam the world would have stopped later. Pure Luau, no Roblox
-- API: StadiumLaserStops passes the plan's values and BowlRoof's inside in, and the offline test drives it.
-- World terms are the Seoul data's: X = x, Y = input.ground + z, Z = -y (studio/sky/client/BowlRoof.luau).
--   BeamLimit.new(input) -> Limit
--     input.polygons, .zMax and .zTop are the plan's Roof.DryZone, .ground its Root.z, .inside BowlRoof.inside, .centreX,
--     .centreY and .floorZ the plan's Floor.Centre and Floor.Z, .rings the plan's Production.Rings. The footprint's radius is
--     precomputed: the largest distance from the centre to a polygon's vertex
--   BeamLimit.allowed(limit, ox, oy, oz, ex, ey, ez, drops?) -> number
--     drops (nil: none) how far each plan ring stands under its plan height now (RingRipple's), by input.rings' index. The studs of the world segment origin to end the beam may draw, the least of:
--       the segment's whole length;
--       a beam that starts at or below ZMax and rises past it, where it crosses ZMax over a polygon (over none it goes
--         out into the open, and rule three leaves it alone);
--       any other beam, where it leaves the footprint's radius from the centre (none for a beam never inside it), and
--         one that starts above ZMax and rises past ZTop, the roof's highest, where it crosses ZTop over a polygon;
--       a beam that starts above the floor and reaches it, at the floor;
--       where it first enters a ring's band (its annulus between ZMin and ZMax, lowered by its drop), but for a band it
--         starts inside.
--   BeamLimit.under(limit, ring, ox, oy, oz, yaw, pitch) -> number
--     the elevation (radians) at most pitch a beam from the world point on the plan yaw may take and stay under ring's band
--     (input.rings' index, at its plan height: pass the point at its built height) where it first passes beneath it: the
--     band's footprint the line starts in or first meets. A pitch that would reach the band's underside inside that span
--     comes down to the one that reaches the underside's height as far past the span's end as the point hangs under it,
--     so the beam passes under the band's inner edge with room for the built steel there (its collars, its chords hung
--     under the band and its straight pieces cutting inside the annulus): a lens hung under its ring never fires into it.
--     pitch as it is for a point at or above the underside, or a line that never passes under the band
--   BeamLimit.reach(limit) -> number
--     the longest line inside the limit's volume, from the floor to ZTop across the footprint's diameter: no beam from a
--     lens inside the bowl runs farther before its first hit (brief 51 item 79), so a beam needs no longer reach
-- Allocation: none. State: each Limit's own, read only; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.BeamLimit. Mirror of studio/club/client/BeamLimit.luau.
-- Test: studio/club/tests/show/beam_limit.luau.

export type Point = { x: number, y: number }
-- BowlRoof.inside: whether a plan point is in (or on the edge of) a simple polygon
export type Inside = (pts: { Point }, x: number, y: number) -> boolean
-- a plan's ring band
export type RingRow = {
	Id: string,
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

function BeamLimit.allowed(
	l: Limit,
	ox: number,
	oy: number,
	oz: number,
	ex: number,
	ey: number,
	ez: number,
	drops: { number }?
): number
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
	for i, band in l.bands do
		-- a band lowered by its drop is the beam raised by it
		local lift = if drops ~= nil then drops[i] else 0
		share = math.min(share, bandShare(band, ox, oy + lift, oz, dx, dy, dz))
	end
	return share * math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- the first span (along the line, from 0) of the plan yaw's line from the world point over the band's annulus, or nil
local function firstSpan(b: Band, ox: number, oz: number, ux: number, uz: number): (number?, number?)
	local rx, rz = ox - b.x, oz - b.z
	local half = rx * ux + rz * uz
	local q = rx * rx + rz * rz
	local outer = half * half - (q - b.outerSq)
	if outer <= 0 then
		return nil, nil
	end
	local root = math.sqrt(outer)
	local enter, leave = -half - root, -half + root
	local inner = half * half - (q - b.innerSq)
	if inner > 0 then
		-- the line crosses the hole: the span before it, else the one after
		local through = math.sqrt(inner)
		if -half - through > 0 then
			return math.max(0, enter), -half - through
		end
		enter = -half + through
	end
	if leave > 0 then
		return math.max(0, enter), leave
	end
	return nil, nil
end

function BeamLimit.under(l: Limit, ring: number, ox: number, oy: number, oz: number, yaw: number, pitch: number): number
	local b = l.bands[ring]
	local below = b.lowY - oy
	if below <= 0 then
		return pitch
	end
	local from, to = firstSpan(b, ox, oz, math.cos(yaw), -math.sin(yaw))
	if from == nil or to == nil then
		return pitch
	end
	-- the run past the span's end (as far as the point hangs) where the beam may first reach the underside's height; a beam
	-- over the band's top where the span starts is clear of it
	local clear = to + below
	local rise = math.tan(pitch)
	if rise * clear <= below or rise * from > b.highY - oy then
		return pitch
	end
	return math.atan(below / clear)
end

function BeamLimit.reach(l: Limit): number
	local across, up = 2 * l.radius, l.ceilY - l.floorY
	return math.sqrt(across * across + up * up)
end

return table.freeze(BeamLimit)
