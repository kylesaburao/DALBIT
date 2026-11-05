--!strict
-- A stadium head's drawn light cone (brief 44 answers 2 to 5), the pure half of StadiumCones: the cone's far radius,
-- the ring of ribbons round its surface, its floor patch and a level's transparency. Pure Luau, no Roblox API: the
-- lens radius, the angle, the counts and the vectors are passed in as plain numbers.
-- The cone runs from the lens (radius r0, the built core beam's half Width0) along its axis for a length L, opening at
-- its full angle. Its N ribbons are the faces of the N-sided prism-like cone inscribed in it: ribbon k's centre line
-- sits at the polygon's apothem off the axis, its edges at the cone's radius, so neighbouring ribbons meet edge to edge.
--   ConeShape.Axis            the attachment axes a ribbon's face normal may lie along (X, Y or Z)
--   ConeShape.farRadius(r0, angle, length) -> number
--     the cone's radius at length: r0 + length * tan(angle / 2), angle the full opening in degrees
--   ConeShape.chord(r, n) -> number
--     a ribbon's width at a ring of radius r with n ribbons: 2 r sin(pi / n)
--   ConeShape.apothem(r, n) -> number
--     a ribbon's centre line's distance from the axis at a ring of radius r: r cos(pi / n)
--   ConeShape.ribbons(dir, angle, n, face) -> { Ribbon }
--     each ribbon k (1..n) round the unit axis dir: its angle round the axis (2 pi (k - 1) / n), its radial (the unit
--     vector from the axis to its centre line), its slant (its centre line's unit direction from the lens outward), its
--     normal (its face's outward normal, at right angles to the slant and to the ribbon's width) and the attachment
--     axes that put that normal on face: axis (an attachment's X) and secondary (its Y). The slant and normal don't
--     depend on r0 or the length, so they are made once
--   ConeShape.stretch(dx, dy, dz, nx, ny, nz, max) -> number
--     the patch's stretch along the beam's lean: 1 / |cos(incidence)| held to 1..max, the incidence the angle between
--     the unit axis d and the hit surface's unit normal n (max for an axis along the surface)
--   ConeShape.lean(dx, dy, dz, nx, ny, nz) -> (x, y, z)
--     the unit direction across the surface along which the beam leans: d less its part along n; for an axis straight
--     on to the surface (no lean) any unit direction across it
--   ConeShape.transparency(t, level) -> number
--     a part's or a beam's Transparency at a level (0..1) for its transparency t at a full level: 1 - (1 - t) * level
-- Allocation: farRadius, chord, apothem, stretch, lean and transparency allocate nothing; ribbons makes its records.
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
}

local TURN = 2 * math.pi -- a full turn round the axis, radians
-- a lean or a helper shorter than this is taken as none (a unit vector's part, so a pure number with no unit)
local TINY = 1e-9

local ConeShape = {}

ConeShape.Axis = table.freeze({ X = "X" :: Axis, Y = "Y" :: Axis, Z = "Z" :: Axis })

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

function ConeShape.farRadius(r0: number, angle: number, length: number): number
	return r0 + length * math.tan(math.rad(angle) / 2)
end

function ConeShape.chord(r: number, n: number): number
	return 2 * r * math.sin(math.pi / n)
end

function ConeShape.apothem(r: number, n: number): number
	return r * math.cos(math.pi / n)
end

-- the attachment's X and Y that put normal on face (a right-handed frame: Z = X cross Y)
local function axes(face: Axis, normal: Vec, slant: Vec): (Vec, Vec)
	if face == ConeShape.Axis.X then
		return normal, slant
	elseif face == ConeShape.Axis.Y then
		return slant, normal
	end
	return slant, cross(normal, slant)
end

function ConeShape.ribbons(dir: Vec, angle: number, n: number, face: Axis): { Ribbon }
	local d = unit(dir)
	local u = across(d)
	local v = cross(d, u)
	-- a centre line's outward run per stud along the axis
	local spread = math.tan(math.rad(angle) / 2) * math.cos(math.pi / n)
	local out: { Ribbon } = table.create(n)
	for k = 1, n do
		local a = TURN * (k - 1) / n
		local c, s = math.cos(a), math.sin(a)
		local radial = vec(c * u.x + s * v.x, c * u.y + s * v.y, c * u.z + s * v.z)
		local slant = unit(vec(d.x + spread * radial.x, d.y + spread * radial.y, d.z + spread * radial.z))
		local along = dot(radial, slant)
		local normal = unit(vec(radial.x - along * slant.x, radial.y - along * slant.y, radial.z - along * slant.z))
		local x, y = axes(face, normal, slant)
		out[k] = { angle = a, radial = radial, slant = slant, normal = normal, axis = x, secondary = y }
	end
	return out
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

return table.freeze(ConeShape)
