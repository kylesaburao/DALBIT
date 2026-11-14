--!strict
-- Offline tests for the sky car rigs' point maths (ReplicatedStorage.DalbitSkyCar.SkyCarRig). They catch a turn that is
-- left-handed or about the wrong point (so a door the build signs by SkyCarNames' rule would open the wrong way), a
-- turn that disagrees with SkyCarVec.rotate, a slide that ignores its axis's length, and a strut whose centre,
-- direction or length does not span its two ends. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_rig.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarRig = require("../SkyCarRig")
local SkyCarTypes = require("../SkyCarTypes")
local SkyCarVec = require("../SkyCarVec")

-- the tests' own tolerance for a float's last bits
local EPS = 1e-9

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

local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) < EPS, what .. ": " .. a .. " is not " .. b)
end

test("a turn is right-handed, about its point", function()
	-- +x turned a quarter about +z is +y (as CFrame.fromAxisAngle), about the point (1, 1, 0)
	local x, y, z = SkyCarRig.turn(1, 1, 0, 0, 0, 2, 90, 2, 1, 0)
	near(x, 1, "x")
	near(y, 2, "y")
	near(z, 0, "z")
	-- a degenerate axis leaves the point
	x, y, z = SkyCarRig.turn(0, 0, 0, 0, 0, 0, 90, 3, 4, 5)
	assert(x == 3 and y == 4 and z == 5, "a degenerate axis moved the point")
end)

test("a turn agrees with SkyCarVec.rotate", function()
	local u = SkyCarVec.unit(SkyCarVec.new(1, 2, -3)) :: SkyCarTypes.Vec
	local p = SkyCarVec.new(0.4, -1.2, 2.5)
	for _, deg in { -72, -30, 0, 30, 72 } do
		local r = SkyCarVec.rotate(p, u, math.rad(deg))
		local x, y, z = SkyCarRig.turn(0, 0, 0, u.x * 3, u.y * 3, u.z * 3, deg, p.x, p.y, p.z)
		near(x, r.x, deg .. " x")
		near(y, r.y, deg .. " y")
		near(z, r.z, deg .. " z")
	end
end)

test("a slide moves its studs along the axis, whatever the axis's length", function()
	local x, y, z = SkyCarRig.slide(0, 5, 0, 1.5, 1, 2, 3)
	near(x, 1, "x")
	near(y, 3.5, "y")
	near(z, 3, "z")
end)

test("a strut spans its two ends", function()
	local fx, fy, fz, tx, ty, tz = 1, 2, 3, -2, 6, 3
	local cx, cy, cz, ux, uy, uz, length = SkyCarRig.span(fx, fy, fz, tx, ty, tz)
	near(length, 5, "length")
	near(ux * ux + uy * uy + uz * uz, 1, "unit")
	-- its ends are the centre less and plus half its length along its direction
	near(cx - ux * length / 2, fx, "from x")
	near(cy - uy * length / 2, fy, "from y")
	near(cz - uz * length / 2, fz, "from z")
	near(cx + ux * length / 2, tx, "to x")
	near(cy + uy * length / 2, ty, "to y")
	near(cz + uz * length / 2, tz, "to z")
	local _, _, _, dx, dy, dz, none = SkyCarRig.span(1, 1, 1, 1, 1, 1)
	assert(none == 0 and dx == 1 and dy == 0 and dz == 0, "two ends at one point")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_rig: " .. table.concat(failed, ", "))
end
