--!strict
-- The show core's vector helpers (brief 41 item 4): the few Vec3 operations the aim, the mirror pairing and the
-- manifest check share, on ShowTypes.Vec3 records. unitXYZ returns scalars for runtime aim. Each vector result is a new record and never changes its inputs. unit
-- returns nil for a direction that is non-finite or shorter than UNIT_MINIMUM (the reference's geometry.unit, which
-- raises there), so a caller turns that into its own explicit failure. No Roblox API; requires only ShowTypes.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Vec. Mirror of studio/club/client/Show/Vec.luau.
local ShowTypes = require("./ShowTypes")

type Vec3 = ShowTypes.Vec3

local Vec = {}

-- the shortest vector unit normalizes (archive reference/psc/geometry.py, unit)
Vec.UNIT_MINIMUM = 1e-12

function Vec.new(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end

function Vec.add(a: Vec3, b: Vec3): Vec3
	return { x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }
end

function Vec.sub(a: Vec3, b: Vec3): Vec3
	return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }
end

function Vec.scale(a: Vec3, k: number): Vec3
	return { x = a.x * k, y = a.y * k, z = a.z * k }
end

function Vec.dot(a: Vec3, b: Vec3): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end

function Vec.norm(a: Vec3): number
	return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
end

-- whether x is a finite number (not NaN, not infinite); the core's one finiteness test
function Vec.finite(x: number): boolean
	return x == x and math.abs(x) ~= math.huge
end

-- whether every component is finite
function Vec.isFinite(a: Vec3): boolean
	return Vec.finite(a.x) and Vec.finite(a.y) and Vec.finite(a.z)
end

-- the unit vector along a, or nil when a is non-finite or shorter than UNIT_MINIMUM
function Vec.unitXYZ(x: number, y: number, z: number): (number?, number, number)
	local n = math.sqrt(x * x + y * y + z * z)
	if not Vec.finite(n) or n < Vec.UNIT_MINIMUM then
		return nil, 0, 0
	end
	local k = 1 / n
	return x * k, y * k, z * k
end

function Vec.unit(a: Vec3): Vec3?
	local x, y, z = Vec.unitXYZ(a.x, a.y, a.z)
	return if x ~= nil then Vec.new(x, y, z) else nil
end

return table.freeze(Vec)
