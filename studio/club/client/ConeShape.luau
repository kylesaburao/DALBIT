--!strict
-- A stadium head's drawn light cone (brief 44 answers 2 to 5), the pure half of StadiumCones: the cone's far radius,
-- the ring of ribbons round its surface, where they stop on a plane, its floor pool (which surfaces it lands on, its fan
-- of wedges and their gradient) and a level's transparency. Pure Luau, no Roblox API: the lens radius, the angle, the
-- counts and the vectors are passed in as plain numbers.
-- The cone runs from the lens (radius r0, the built core beam's half Width0) along its axis for a length L, opening at
-- its full angle. Its N ribbons are the faces of the N-sided prism-like cone inscribed in it: ribbon k's centre line
-- sits at the polygon's apothem off the axis, its edges at the cone's radius, so neighbouring ribbons meet edge to edge.
-- A ribbon's far edge runs between two corners on the cone's surface; each ribbon has its own length, set by the corner
-- that meets a plane first, so no point of that edge is below the plane.
--   ConeShape.Axis            the attachment axes a ribbon's face normal may lie along (X, Y or Z)
--   ConeShape.farRadius(r0, angle, length) -> number
--     the cone's radius at length: r0 + length * tan(angle / 2), angle the full opening in degrees
--   ConeShape.tanHalf(angle) -> number
--     the cone's radius gained per stud along its axis: tan(angle / 2), angle the full opening in degrees
--   ConeShape.chord(r, n) -> number
--     a ribbon's width at a ring of radius r with n ribbons: 2 r sin(pi / n)
--   ConeShape.apothem(r, n) -> number
--     a ribbon's centre line's distance from the axis at a ring of radius r: r cos(pi / n)
--   ConeShape.ribbons(dir, angle, n, face) -> { Ribbon }
--     each ribbon k (1..n) round the unit axis dir: its angle round the axis (2 pi (k - 1) / n), its radial (the unit
--     vector from the axis to its centre line), its slant (its centre line's unit direction from the lens outward), its
--     normal (its face's outward normal, at right angles to the slant and to the ribbon's width) and the attachment
--     axes that put that normal on face: axis (an attachment's X) and secondary (its Y). The slant and normal don't
--     depend on r0 or the length, so they are made once. Its corner is the unit radial at angle - pi / n, where its
--     edge meets the previous ribbon's; its other edge is the next ribbon's corner
--   ConeShape.planeLength(gap, along, radial, r0, tanHalf) -> number
--     the axial length L at which a corner O + d L + u (r0 + L tanHalf) meets a plane through P with normal m, for
--     gap = (P - O).m, along = d.m and radial = u.m: (gap - r0 radial) / (along + tanHalf radial), never below 0, and
--     math.huge
--     (no limit) when the corner moves off the plane (that denominator >= 0)
--   ConeShape.ribbonLength(a, b) -> number
--     a ribbon's length from its two corners' lengths: the smaller, so neither end of its far edge is below the plane
--   ConeShape.LAND_MIN_NY     the least hit normal's Y a pool lands on: cos 30 degrees, so floors, stand tiers, the podium's
--     top and shallow slopes count and a truss's or the podium's side doesn't
--   ConeShape.POOL_WEDGES     the wedges in a pool's fan: enough that its rim reads round
--   ConeShape.POOL_SEGMENTS   each wedge's Beam.Segments: enough to resolve poolKeys' keys, so its gradient reads smooth
--   ConeShape.landsOn(ny, min) -> boolean
--     whether a hit whose unit normal's Y is ny takes a pool: ny >= min
--   ConeShape.faceAxes(face, normal, along) -> (x, y)
--     the attachment X and Y that put the unit normal on the attachment axis face, along the unit direction along
--   ConeShape.wedge(a, b, k, n) -> (dx, dz, length, width)
--     wedge k (1..n) of a fan filling the ellipse of semi-axes a (on x) and b (on z), its corners on the ellipse at even
--     parameter 2 pi (k - 1) / n and 2 pi k / n: its unit centre line (dx, dz), the bisector of the two corners' rays, its
--     length along that line (the corners' mean radius times the cosine of the half angle) and its far width, which puts
--     both its edges on the corners' rays, so neighbours meet edge to edge at any stretch. On a circle of radius r the
--     length is apothem(r, n) and the width chord(r, n). All zero for a corner at the centre
--   ConeShape.poolKeys(coreT, ringT, ratio, level) -> { PoolKey }
--     a wedge's gradient along its length at a level: transparency coreT at the centre (time 0), ringT at time ratio (the
--     cone's own radius over the rim's) and exactly 1 at the rim (time 1), eased between with POOL_EASE_KEYS more keys
--     per stretch so no ring or rim shows (flat at both ends, one slope through ratio). Each value goes through
--     transparency at the level. A ratio not inside 0..1 has no ring key
--   ConeShape.stretch(dx, dy, dz, nx, ny, nz, max) -> number
--     the pool's stretch along the beam's lean: 1 / |cos(incidence)| held to 1..max, the incidence the angle between
--     the unit axis d and the hit surface's unit normal n (max for an axis along the surface)
--   ConeShape.lean(dx, dy, dz, nx, ny, nz) -> (x, y, z)
--     the unit direction across the surface along which the beam leans: d less its part along n; for an axis straight
--     on to the surface (no lean) any unit direction across it
--   ConeShape.transparency(t, level) -> number
--     a part's or a beam's Transparency at a level (0..1) for its transparency t at a full level: 1 - (1 - t) * level
-- Allocation: ribbons, faceAxes and poolKeys allocate their records; every other function takes and returns plain numbers.
-- Test: studio/club/tests/show/cone_shape.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.ConeShape. Mirror of studio/club/client/ConeShape.luau.

export type Vec = { x: number, y: number, z: number }
export type Axis = "X" | "Y" | "Z"
export type Ribbon = {
	angle: number,
	radial: Vec,
	slant: Vec,
	normal: Vec,
	axis: Vec,
	secondary: Vec,
	corner: Vec,
}
export type PoolKey = { time: number, value: number }

local TURN = 2 * math.pi -- a full turn round the axis, radians
-- a lean or a helper shorter than this is taken as none (a unit vector's part, so a pure number with no unit)
local TINY = 1e-9
-- the eased keys between a gradient's fixed ones, per stretch: with POOL_SEGMENTS they keep poolKeys under the 20
-- keypoints a NumberSequence holds
local POOL_EASE_KEYS = 3
-- a monotone cubic's slope at a key stays within this many times each neighbouring stretch's mean slope (Fritsch and
-- Carlson's bound), so the gradient never bumps
local MONOTONE_SLOPE = 3

local ConeShape = {}

ConeShape.Axis = table.freeze({ X = "X" :: Axis, Y = "Y" :: Axis, Z = "Z" :: Axis })
ConeShape.LAND_MIN_NY = math.cos(math.rad(30))
ConeShape.POOL_WEDGES = 12
ConeShape.POOL_SEGMENTS = 16

local function vec(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end

local function dot(a: Vec, b: Vec): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end

local function cross(a: Vec, b: Vec): Vec
	return vec(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

local function unit(a: Vec): Vec
	local m = math.sqrt(dot(a, a))
	return vec(a.x / m, a.y / m, a.z / m)
end

-- a unit vector at right angles to the unit vector (x, y, z): it crossed with the world axis least along it
local function acrossXYZ(x: number, y: number, z: number): (number, number, number)
	local ax, ay, az = math.abs(x), math.abs(y), math.abs(z)
	local cx, cy, cz
	if ax <= ay and ax <= az then
		cx, cy, cz = 0, z, -y -- (x, y, z) cross +X
	elseif ay <= az then
		cx, cy, cz = -z, 0, x -- cross +Y
	else
		cx, cy, cz = y, -x, 0 -- cross +Z
	end
	local m = math.sqrt(cx * cx + cy * cy + cz * cz)
	return cx / m, cy / m, cz / m
end

local function across(d: Vec): Vec
	return vec(acrossXYZ(d.x, d.y, d.z))
end

function ConeShape.tanHalf(angle: number): number
	return math.tan(math.rad(angle) / 2)
end

function ConeShape.farRadius(r0: number, angle: number, length: number): number
	return r0 + length * ConeShape.tanHalf(angle)
end

function ConeShape.chord(r: number, n: number): number
	return 2 * r * math.sin(math.pi / n)
end

function ConeShape.apothem(r: number, n: number): number
	return r * math.cos(math.pi / n)
end

-- the attachment's X and Y that put normal on face (a right-handed frame: Z = X cross Y)
function ConeShape.faceAxes(face: Axis, normal: Vec, along: Vec): (Vec, Vec)
	if face == ConeShape.Axis.X then
		return normal, along
	elseif face == ConeShape.Axis.Y then
		return along, normal
	end
	return along, cross(normal, along)
end

-- the unit radial at angle a round the axis whose unit helpers are u and v
local function round(u: Vec, v: Vec, a: number): Vec
	local c, s = math.cos(a), math.sin(a)
	return vec(c * u.x + s * v.x, c * u.y + s * v.y, c * u.z + s * v.z)
end

function ConeShape.ribbons(dir: Vec, angle: number, n: number, face: Axis): { Ribbon }
	local d = unit(dir)
	local u = across(d)
	local v = cross(d, u)
	-- a centre line's outward run per stud along the axis
	local spread = ConeShape.tanHalf(angle) * math.cos(math.pi / n)
	local out: { Ribbon } = table.create(n)
	for k = 1, n do
		local a = TURN * (k - 1) / n
		local radial = round(u, v, a)
		local slant = unit(vec(d.x + spread * radial.x, d.y + spread * radial.y, d.z + spread * radial.z))
		local along = dot(radial, slant)
		local normal = unit(vec(radial.x - along * slant.x, radial.y - along * slant.y, radial.z - along * slant.z))
		local x, y = ConeShape.faceAxes(face, normal, slant)
		out[k] = {
			angle = a,
			radial = radial,
			slant = slant,
			normal = normal,
			axis = x,
			secondary = y,
			corner = round(u, v, a - math.pi / n),
		}
	end
	return out
end

function ConeShape.planeLength(gap: number, along: number, radial: number, r0: number, tanHalf: number): number
	local rate = along + tanHalf * radial
	if rate >= 0 then
		return math.huge
	end
	return math.max(0, (gap - r0 * radial) / rate)
end

function ConeShape.ribbonLength(a: number, b: number): number
	return math.min(a, b)
end

function ConeShape.stretch(dx: number, dy: number, dz: number, nx: number, ny: number, nz: number, max: number): number
	local c = math.abs(dx * nx + dy * ny + dz * nz)
	if c * max <= 1 then
		return max
	end
	return math.clamp(1 / c, 1, max)
end

function ConeShape.lean(
	dx: number,
	dy: number,
	dz: number,
	nx: number,
	ny: number,
	nz: number
): (number, number, number)
	local along = dx * nx + dy * ny + dz * nz
	local lx, ly, lz = dx - along * nx, dy - along * ny, dz - along * nz
	local m = math.sqrt(lx * lx + ly * ly + lz * lz)
	if m > TINY then
		return lx / m, ly / m, lz / m
	end
	return acrossXYZ(nx, ny, nz)
end

function ConeShape.transparency(t: number, level: number): number
	return 1 - (1 - t) * level
end

function ConeShape.landsOn(ny: number, min: number): boolean
	return ny >= min
end

function ConeShape.wedge(a: number, b: number, k: number, n: number): (number, number, number, number)
	local t0, t1 = TURN * (k - 1) / n, TURN * k / n
	local x0, z0, x1, z1 = a * math.cos(t0), b * math.sin(t0), a * math.cos(t1), b * math.sin(t1)
	local r0, r1 = math.sqrt(x0 * x0 + z0 * z0), math.sqrt(x1 * x1 + z1 * z1)
	if r0 <= TINY or r1 <= TINY then
		return 0, 0, 0, 0
	end
	local ux, uz = x0 / r0, z0 / r0
	local sx, sz = ux + x1 / r1, uz + z1 / r1
	local m = math.sqrt(sx * sx + sz * sz)
	local dx, dz = sx / m, sz / m
	local cosHalf = ux * dx + uz * dz
	local sinHalf = math.abs(ux * dz - uz * dx)
	local length = (r0 + r1) / 2 * cosHalf
	return dx, dz, length, 2 * length * sinHalf / cosHalf
end

-- the cubic's value at u (0..1) across a stretch from v0 to v1 of width w, with slopes m0 and m1 at its ends
local function hermite(v0: number, v1: number, m0: number, m1: number, w: number, u: number): number
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * v0 + (u3 - 2 * u2 + u) * w * m0 + (3 * u2 - 2 * u3) * v1 + (u3 - u2) * w * m1
end

-- a stretch's eased keys and its end key, from (t0, a0) with slope m0 to (t1, a1) with slope m1, in opacity at a full level
local function eased(
	out: { PoolKey },
	t0: number,
	a0: number,
	m0: number,
	t1: number,
	a1: number,
	m1: number,
	level: number
)
	local w = t1 - t0
	for j = 1, POOL_EASE_KEYS do
		local u = j / (POOL_EASE_KEYS + 1)
		local a = math.clamp(hermite(a0, a1, m0, m1, w, u), 0, 1)
		table.insert(out, { time = t0 + w * u, value = ConeShape.transparency(1 - a, level) })
	end
	table.insert(out, { time = t1, value = ConeShape.transparency(1 - a1, level) })
end

function ConeShape.poolKeys(coreT: number, ringT: number, ratio: number, level: number): { PoolKey }
	local a0, a1 = 1 - coreT, 1 - ringT
	local out: { PoolKey } = { { time = 0, value = ConeShape.transparency(coreT, level) } }
	if ratio <= 0 or ratio >= 1 then
		eased(out, 0, a0, 0, 1, 0, 0, level)
		return out
	end
	local s0, s1 = (a1 - a0) / ratio, -a1 / (1 - ratio)
	local slope = 0
	if s0 < 0 and s1 < 0 then
		slope = -math.min(-(s0 + s1) / 2, -MONOTONE_SLOPE * s0, -MONOTONE_SLOPE * s1)
	end
	eased(out, 0, a0, 0, ratio, a1, slope, level)
	eased(out, ratio, a1, slope, 1, 0, 0, level)
	return out
end

return table.freeze(ConeShape)
