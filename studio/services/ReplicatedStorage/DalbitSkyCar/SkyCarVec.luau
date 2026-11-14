--!strict
-- The sky car's vector helpers (brief 68; docs/detail-notes/68/runtime.md "The path"): the few operations on
-- SkyCarTypes.Vec records that the pure modules (path, pads, poses) and their tests share, so none writes its own. Each
-- returns a new record or a number and never changes its inputs. Pure Luau, no Roblox API.
--   SkyCarVec.UP                                     the world's up, (0, 1, 0), frozen
--   SkyCarVec.new(x, y, z)                           a record
--   SkyCarVec.add(a, b), .sub(a, b), .scale(a, k)   a + b, a - b, a * k
--   SkyCarVec.dot(a, b) -> number, .cross(a, b)       the dot and cross products (right-handed, as Roblox's)
--   SkyCarVec.len(a) -> number                       the length
--   SkyCarVec.unit(a) -> Vec?                        a scaled to length 1; nil when a is shorter than
--                                                    SkyCarVec.TINY or not finite (a zero vector, or the flat of a
--                                                    vertical one), so the caller handles that case itself
--   SkyCarVec.lerp(a, b, t)                          a + (b - a) * t
--   SkyCarVec.flat(a)                                a with y set to 0 (its horizontal part, not normalised: a
--                                                    vertical vector gives the zero vector)
--   SkyCarVec.rotate(a, u, angle)                    a turned about the unit axis u by angle radians, right-handed
--                                                    (as CFrame.fromAxisAngle; Rodrigues' formula)
-- Test: tests/skycar_vec.luau. The club's show core has its own (studio/club/client/Show/Vec.luau, club's file, with
-- no cross, lerp or flat). ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarVec. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVec.luau.
local SkyCarTypes = require("./SkyCarTypes")

type Vec = SkyCarTypes.Vec

local SkyCarVec = {}

-- the shortest length unit normalises: far below a stud's thousandth, so only a degenerate vector is refused
SkyCarVec.TINY = 1e-9
SkyCarVec.UP = table.freeze({ x = 0, y = 1, z = 0 }) :: Vec

function SkyCarVec.new(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end

function SkyCarVec.add(a: Vec, b: Vec): Vec
	return { x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }
end

function SkyCarVec.sub(a: Vec, b: Vec): Vec
	return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }
end

function SkyCarVec.scale(a: Vec, k: number): Vec
	return { x = a.x * k, y = a.y * k, z = a.z * k }
end

function SkyCarVec.dot(a: Vec, b: Vec): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end

function SkyCarVec.cross(a: Vec, b: Vec): Vec
	return { x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x }
end

function SkyCarVec.len(a: Vec): number
	return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
end

function SkyCarVec.unit(a: Vec): Vec?
	local n = SkyCarVec.len(a)
	-- n ~= n is NaN; math.huge is an infinite component
	if n ~= n or n == math.huge or n < SkyCarVec.TINY then
		return nil
	end
	return SkyCarVec.scale(a, 1 / n)
end

function SkyCarVec.lerp(a: Vec, b: Vec, t: number): Vec
	return { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t }
end

function SkyCarVec.flat(a: Vec): Vec
	return { x = a.x, y = 0, z = a.z }
end

function SkyCarVec.rotate(a: Vec, u: Vec, angle: number): Vec
	local c, s = math.cos(angle), math.sin(angle)
	local along = SkyCarVec.scale(u, SkyCarVec.dot(u, a) * (1 - c))
	return SkyCarVec.add(SkyCarVec.add(SkyCarVec.scale(a, c), SkyCarVec.scale(SkyCarVec.cross(u, a), s)), along)
end

return table.freeze(SkyCarVec)
