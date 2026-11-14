--!strict
-- Offline tests for the sky car's vector helpers (ReplicatedStorage.DalbitSkyCar.SkyCarVec). They catch a wrong sign
-- or axis in an operation, a rotation the wrong way round its axis, an input changed in place, an UP that can change,
-- and a degenerate direction that unit would turn into NaN instead of nil. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_vec.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarVec = require("../SkyCarVec")
local SkyCarTypes = require("../SkyCarTypes")

type Vec = SkyCarTypes.Vec

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
-- the tests' own tolerance for a float's last bits
local EPS = 1e-12
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %.17g, got %.17g", what, expected, actual), 2)
	end
end
local function same(a: Vec, b: Vec, what: string)
	near(a.x, b.x, what .. ".x")
	near(a.y, b.y, what .. ".y")
	near(a.z, b.z, what .. ".z")
end
local v = SkyCarVec.new

local A, B = v(1, 2, 3), v(-4, 5, 0.5)

test("add, sub and scale work per component", function()
	same(SkyCarVec.add(A, B), v(-3, 7, 3.5), "add")
	same(SkyCarVec.sub(A, B), v(5, -3, 2.5), "sub")
	same(SkyCarVec.scale(A, -2), v(-2, -4, -6), "scale")
end)

test("dot and len", function()
	near(SkyCarVec.dot(A, B), -4 + 10 + 1.5, "dot")
	near(SkyCarVec.len(v(3, 4, 12)), 13, "len")
end)

test("cross is right-handed: x cross y is z", function()
	same(SkyCarVec.cross(v(1, 0, 0), v(0, 1, 0)), v(0, 0, 1), "x cross y")
	near(SkyCarVec.dot(SkyCarVec.cross(A, B), A), 0, "the cross is square to a")
end)

test("unit has length 1 along its input, and nil for a degenerate one", function()
	local u = SkyCarVec.unit(v(0, 0, -5))
	assert(u ~= nil, "unit of a real direction is nil")
	same(u, v(0, 0, -1), "unit")
	assert(SkyCarVec.unit(v(0, 0, 0)) == nil, "unit of zero is not nil")
	assert(SkyCarVec.unit(SkyCarVec.flat(v(0, 7, 0))) == nil, "unit of a vertical vector's flat is not nil")
	assert(SkyCarVec.unit(v(0 / 0, 0, 1)) == nil, "unit of a NaN is not nil")
	assert(SkyCarVec.unit(v(math.huge, 0, 0)) == nil, "unit of an infinite vector is not nil")
end)

test("lerp meets its ends and its middle", function()
	same(SkyCarVec.lerp(A, B, 0), A, "t 0")
	same(SkyCarVec.lerp(A, B, 1), B, "t 1")
	same(SkyCarVec.lerp(A, B, 0.5), v(-1.5, 3.5, 1.75), "t 0.5")
end)

test("flat drops y only", function()
	same(SkyCarVec.flat(A), v(1, 0, 3), "flat")
end)

test("new builds a record; UP is up and frozen", function()
	local n = v(1, 2, 3)
	assert(n.x == 1 and n.y == 2 and n.z == 3, "new's fields")
	same(SkyCarVec.UP, v(0, 1, 0), "UP")
	assert(table.isfrozen(SkyCarVec.UP), "UP can change")
end)

test("rotate turns right-handed about its axis and keeps the length", function()
	-- a quarter turn about up takes -z (a nose) to -x (its left), as CFrame.fromAxisAngle does
	same(SkyCarVec.rotate(v(0, 0, -1), SkyCarVec.UP, math.pi / 2), v(-1, 0, 0), "a quarter turn about up")
	same(SkyCarVec.rotate(v(0, 1, 0), v(1, 0, 0), math.pi / 2), v(0, 0, 1), "a quarter turn about x")
	same(SkyCarVec.rotate(A, SkyCarVec.UP, 0), A, "no turn")
	near(SkyCarVec.len(SkyCarVec.rotate(A, v(0, 0, 1), 1.3)), SkyCarVec.len(A), "the length")
	same(SkyCarVec.rotate(v(0, 0, 3), v(0, 0, 1), 2), v(0, 0, 3), "along the axis")
end)

test("no operation changes its inputs", function()
	SkyCarVec.add(A, B)
	SkyCarVec.scale(A, 3)
	SkyCarVec.flat(A)
	SkyCarVec.unit(A)
	SkyCarVec.rotate(A, SkyCarVec.UP, 1)
	same(A, v(1, 2, 3), "a")
	same(B, v(-4, 5, 0.5), "b")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_vec: " .. table.concat(failed, ", "))
end
