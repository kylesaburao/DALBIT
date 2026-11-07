--!strict
-- A stadium head's drawn light cone (brief 44 answers 2 to 5, brief 46 item 66), the pure half of StadiumCones: the
-- cone's far radius, the corners round its far ring, where they stop on a plane, its one length, its floor pool (which
-- surfaces it lands on, its stretch and lean), a level's transparency, the beams' opacity at the lens, their fade along
-- the length and their dimming near the viewer. Pure Luau, no Roblox API: the lens radius, the angle, the counts and the
-- vectors are passed in as plain numbers.
-- The cone runs from the lens (radius r0, the built core beam's half Width0) along its axis for a length L, opening at
-- its full angle. N corners sampled round its surface each stop on a plane; the cone's one length is the smallest, so no
-- corner of its far ring is below the plane. The corners come from the N ribbons, the faces of the N-sided prism-like
-- cone inscribed in it: ribbon k's centre line sits at the polygon's apothem off the axis, its edges at the cone's radius.
-- StadiumCones reads only a ribbon's corner: nothing in the game draws the faces, or reads chord, apothem or ribbonLength.
--   ConeShape.Axis            the attachment axes a ribbon's face normal may lie along (X, Y or Z)
--   ConeShape.farRadius(r0, angle, length) -> number
--     the cone's radius at length: r0 + length * tan(angle / 2), angle the full opening in degrees
--   ConeShape.farWidth(r0, angle, length, cap) -> number
--     a beam's drawn width at its far end: 2 * farRadius(r0, angle, min(length, cap)), so the width stops growing past
--     cap; a length past it runs on at that width. The stops on a plane use the true radius, this one's upper bound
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
--   ConeShape.coneLength(limits) -> number
--     the cone's one length from its corners' lengths: the smallest, so no corner is below a plane (math.huge for none)
--   ConeShape.LAND_MIN_NY     the least hit normal's Y a pool lands on: cos 30 degrees, so floors, stand tiers, the podium's
--     top and shallow slopes count and a truss's or the podium's side doesn't
--   ConeShape.landsOn(ny, min) -> boolean
--     whether a hit whose unit normal's Y is ny takes a pool: ny >= min
--   ConeShape.faceAxes(face, normal, along) -> (x, y)
--     the attachment X and Y that put the unit normal on the attachment axis face, along the unit direction along
--   ConeShape.stretch(dx, dy, dz, nx, ny, nz, max) -> number
--     the pool's stretch along the beam's lean: 1 / |cos(incidence)| held to 1..max, the incidence the angle between
--     the unit axis d and the hit surface's unit normal n (max for an axis along the surface)
--   ConeShape.lean(dx, dy, dz, nx, ny, nz) -> (x, y, z)
--     the unit direction across the surface along which the beam leans: d less its part along n; for an axis straight
--     on to the surface (no lean) any unit direction across it
--   ConeShape.transparency(t, level) -> number
--     a part's or a beam's Transparency at a level (0..1) for its transparency t at a full level: 1 - (1 - t) * level
--   ConeShape.coreOpacity(level, restLevel, restT, peakT) -> number
--     the core beam's opacity at the lens at a head's level, the level's range pressed so rests read and peaks keep their
--     colour: 0 at level 0, linear up to 1 - restT at restLevel, linear up to 1 - peakT at level 1, and held there over 1
--   ConeShape.glowOpacity(core, coreT, glowT) -> number
--     the glow beam's opacity at the lens with the core at opacity core: core * (1 - glowT) / (1 - coreT), held to 1, and
--     0 for a coreT of 1, which has no opacity to scale
--   ConeShape.FADE_POINTS     the places along a beam, 0 at the lens and 1 at the far end, where its fade is sampled
--   ConeShape.fadeTransparency(opacity, t, power) -> number
--     a beam's Transparency at t along its length (0..1) for its opacity at the lens: SHAFT_END_T - opacity * (1 - t) ^ power
--   ConeShape.SHAFT_END_T     a cone beam's Transparency at its far end, Roblox's top, so no far edge shows
--   ConeShape.axisDistance(px, py, pz, ox, oy, oz, dx, dy, dz, length) -> number
--     a point's distance from the segment that runs from (ox, oy, oz) along the unit axis (dx, dy, dz) for length
--   ConeShape.closeShare(distance, near, far, min) -> number
--     what's left of a beam's opacity for a viewer at distance from it: 1 at or over far, falling linearly to min at or
--     under near
--   ConeShape.closeStep(share, min, steps) -> number
--     a share (min..1) as a whole step: 0 at min, steps at 1
--   ConeShape.stepShare(step, min, steps) -> number
--     the share at a closeStep's step
-- Allocation: ribbons and faceAxes allocate their records; every other function takes and returns plain numbers.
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

local TURN = 2 * math.pi -- a full turn round the axis, radians
-- a lean or a helper shorter than this is taken as none (a unit vector's part, so a pure number with no unit)
local TINY = 1e-9
-- enough samples for a smooth falloff along a beam's few segments; a NumberSequence must start at 0 and end at 1
local FADE_POINTS: { number } = table.freeze({ 0, 0.25, 0.5, 0.75, 1 })

local ConeShape = {}

ConeShape.Axis = table.freeze({ X = "X" :: Axis, Y = "Y" :: Axis, Z = "Z" :: Axis })
ConeShape.LAND_MIN_NY = math.cos(math.rad(30))
ConeShape.SHAFT_END_T = 1
ConeShape.FADE_POINTS = FADE_POINTS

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

function ConeShape.farWidth(r0: number, angle: number, length: number, cap: number): number
	return 2 * ConeShape.farRadius(r0, angle, math.min(length, cap))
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

function ConeShape.coneLength(limits: { number }): number
	local smallest = math.huge
	for _, limit in limits do
		smallest = math.min(smallest, limit)
	end
	return smallest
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

function ConeShape.coreOpacity(level: number, restLevel: number, restT: number, peakT: number): number
	if level <= 0 then
		return 0
	end
	if level >= 1 then
		return 1 - peakT
	end
	if level <= restLevel then
		return (1 - restT) * level / restLevel
	end
	return (1 - restT) + (restT - peakT) * (level - restLevel) / (1 - restLevel)
end

function ConeShape.glowOpacity(core: number, coreT: number, glowT: number): number
	if coreT >= 1 then
		return 0
	end
	return math.min(1, core * (1 - glowT) / (1 - coreT))
end

function ConeShape.fadeTransparency(opacity: number, t: number, power: number): number
	return ConeShape.SHAFT_END_T - opacity * (1 - t) ^ power
end

function ConeShape.axisDistance(
	px: number,
	py: number,
	pz: number,
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	length: number
): number
	local wx, wy, wz = px - ox, py - oy, pz - oz
	local along = math.clamp(wx * dx + wy * dy + wz * dz, 0, length)
	local ex, ey, ez = wx - dx * along, wy - dy * along, wz - dz * along
	return math.sqrt(ex * ex + ey * ey + ez * ez)
end

function ConeShape.closeShare(distance: number, near: number, far: number, min: number): number
	if distance >= far then
		return 1
	end
	if distance <= near then
		return min
	end
	return min + (1 - min) * (distance - near) / (far - near)
end

function ConeShape.closeStep(share: number, min: number, steps: number): number
	if min >= 1 then
		return steps
	end
	return math.round((share - min) / (1 - min) * steps)
end

function ConeShape.stepShare(step: number, min: number, steps: number): number
	return min + (1 - min) * step / steps
end

function ConeShape.landsOn(ny: number, min: number): boolean
	return ny >= min
end

return table.freeze(ConeShape)
