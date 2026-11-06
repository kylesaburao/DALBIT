--!strict
-- Offline tests for the one laser firing step (studio/club/client/BeamCast.luau): a ray's length at its hit, at its max
-- and at a shorter limit with no hit, the ray it casts and its params, the ray running for max whatever the limit; the end placed in the lens's space; and
-- fire from a turned lens (the ray in the world, the end in the lens's space). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/beam_cast.luau studio/club/client/BeamCast.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The vectors and
-- lengths are the test's own, on its own small stand-ins for Vector3, CFrame and workspace.
local beamCastSrc: string = ...
assert(beamCastSrc ~= nil, "pass the source the header lists")

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local V: any = {}
local function vec(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__index = function(v: any, k: string): any
	return if k == "Magnitude" then math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) else nil
end
V.__add = function(a: any, b: any): any
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__sub = function(a: any, b: any): any
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__mul = function(a: any, s: number): any
	return vec(a.X * s, a.Y * s, a.Z * s)
end
V.__eq = function(a: any, b: any): boolean
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end

-- a frame at p turned a quarter about Y when turned: x, y, z in its space is z, y, -x in the world
local function frame(p: any, turned: boolean): any
	local function rotate(v: any): any
		return if turned then vec(v.Z, v.Y, -v.X) else v
	end
	return setmetatable({
		VectorToWorldSpace = function(_, v: any): any
			return rotate(v)
		end,
	}, {
		__mul = function(_, v: any): any
			return p + rotate(v)
		end,
	})
end

-- the rays cast and the hit point the stand-in answers with
local rays: { any } = {}
local hitAt: any = nil
local workspaceStub = {
	Raycast = function(_, from: any, ray: any, params: any): any
		table.insert(rays, { from = from, ray = ray, params = params })
		return if hitAt ~= nil then { Position = hitAt } else nil
	end,
}
local chunk: any = assert(loadstring(beamCastSrc, "BeamCast"))
local fenv: any = setfenv
fenv(chunk, setmetatable({ workspace = workspaceStub }, { __index = getfenv() }))
local BeamCast: any = chunk()

local PARAMS = {}
local FROM, DIR = vec(0, 10, 0), vec(1, 0, 0)

-- ---------------------------------------------------------------- length
hitAt = vec(30, 10, 0)
check(BeamCast.length(FROM, DIR, 100, PARAMS) == 30, "a hit: the distance from the origin to the hit")
check(rays[1].from == FROM and rays[1].ray == vec(100, 0, 0) and rays[1].params == PARAMS, "the ray: dir * max, params")
hitAt = nil
check(BeamCast.length(FROM, DIR, 100, PARAMS) == 100, "no hit: the max")

local function limitTo(n: number)
	return function(from: any, dir: any, max: number): number
		assert(from == FROM and dir == DIR and max == 100, "the limit reads the ray's values")
		return n
	end
end
table.clear(rays)
check(BeamCast.length(FROM, DIR, 100, PARAMS, limitTo(40)) == 40, "a shorter limit, no hit: the limit")
check(rays[1].ray == vec(100, 0, 0), "a limit doesn't shorten the ray")
hitAt = vec(25, 10, 0)
check(BeamCast.length(FROM, DIR, 100, PARAMS, limitTo(40)) == 25, "a hit before the limit: the hit")
hitAt = vec(70, 10, 0)
check(BeamCast.length(FROM, DIR, 100, PARAMS, limitTo(40)) == 70, "a hit past the limit: the hit")
hitAt = nil
check(BeamCast.length(FROM, DIR, 100, PARAMS, limitTo(500)) == 100, "a longer limit: the max")
check(BeamCast.length(FROM, DIR, 100, PARAMS, limitTo(0)) == 0, "a limit of 0: 0")
check(BeamCast.length(FROM, DIR, 100, PARAMS, limitTo(-5)) == 0, "a limit under 0: 0")

-- ---------------------------------------------------------------- place
local target: any = {}
BeamCast.place(target, vec(1, 2, 3), vec(0, 1, 0), 10)
check(target.Position == vec(1, 12, 3), "place: origin + dir * length")

-- ---------------------------------------------------------------- fire
table.clear(rays)
hitAt = vec(100, 2, -20)
local got = BeamCast.fire(target, frame(vec(100, 0, 0), true), vec(0, 2, 0), vec(1, 0, 0), 50, PARAMS)
check(rays[1].from == vec(100, 2, 0) and rays[1].ray == vec(0, 0, -50), "fire: the ray in the world, the lens turned")
check(got == 20, "fire returns the hit's length")
check(target.Position == vec(20, 2, 0), "fire: the end in the lens's space")

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("beam_cast: " .. failed .. " failed")
end
print("DONE ALL PASS")
