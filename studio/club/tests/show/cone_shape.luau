--!strict
-- Offline tests for a stadium head's drawn cone (studio/club/client/ConeShape.luau): the far radius from the lens
-- radius, angle and length; the chord widths that make neighbouring ribbons meet edge to edge (each ribbon's edges on
-- the cone's circle at both ends, its neighbour's edge the same point); each ribbon's radial, slant and face normal
-- (unit, the normal outward and at right angles to the slant and the width, the slant on the cone's surface between
-- the two rings) and its attachment axes for each face choice; the patch's stretch (1 for a beam straight on, 1 / cos
-- of the incidence when leaning, held to the max) and its lean across the surface; and the level's transparency.
-- Run from the repo root:
--     luau studio/club/tests/show/cone_shape.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The radii, angles,
-- counts and lengths are the test's own values.
local ConeShape = require("../../client/ConeShape")

type Vec = ConeShape.Vec

local TOLERANCE = 1e-9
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

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (if eps ~= nil then eps else TOLERANCE)
end
local function dot(a: Vec, b: Vec): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end
local function cross(a: Vec, b: Vec): Vec
	return { x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x }
end
local function add(a: Vec, b: Vec, s: number): Vec
	return { x = a.x + b.x * s, y = a.y + b.y * s, z = a.z + b.z * s }
end
local function len(a: Vec): number
	return math.sqrt(dot(a, a))
end
local function vnear(a: Vec, b: Vec): boolean
	return near(a.x, b.x) and near(a.y, b.y) and near(a.z, b.z)
end

-- ---------------------------------------------------------------- radii and widths
local R0, ANGLE, L, N = 0.2, 35, 120, 6
local R1 = ConeShape.farRadius(R0, ANGLE, L)
check(near(R1, R0 + L * math.tan(math.rad(ANGLE / 2))), "the far radius opens at half the full angle")
check(near(ConeShape.farRadius(R0, ANGLE, 0), R0), "at length 0 the far radius is the lens radius")
check(near(ConeShape.chord(1, 6), 1), "six ribbons on a unit ring are each a unit wide (a hexagon's side)")
check(near(ConeShape.apothem(1, 6), math.cos(math.pi / 6)), "a ribbon's centre sits at the polygon's apothem")

-- ---------------------------------------------------------------- the ribbons
local function ribbonChecks(dir: Vec, label: string)
	local ribbons = ConeShape.ribbons(dir, ANGLE, N, ConeShape.Axis.Y)
	local d = { x = dir.x / len(dir), y = dir.y / len(dir), z = dir.z / len(dir) }
	check(#ribbons == N, `{label}: one ribbon per count`)
	local units, perpendicular, outward, onSurface, edges, spaced = true, true, true, true, true, true
	for k, r in ribbons do
		units = units and near(len(r.radial), 1) and near(len(r.slant), 1) and near(len(r.normal), 1)
		perpendicular = perpendicular
			and near(dot(r.radial, d), 0)
			and near(dot(r.normal, r.slant), 0)
			and near(dot(r.normal, cross(d, r.radial)), 0)
		outward = outward and dot(r.normal, r.radial) > 0
		spaced = spaced and near(r.angle, 2 * math.pi * (k - 1) / N)
		-- the centre line runs from the near ring's apothem to the far ring's, along the slant
		local a = add({ x = 0, y = 0, z = 0 }, r.radial, ConeShape.apothem(R0, N))
		local b = add(add({ x = 0, y = 0, z = 0 }, d, L), r.radial, ConeShape.apothem(R1, N))
		local run = add(b, a, -1)
		onSurface = onSurface and near(dot(run, r.slant), len(run), 1e-6)
		-- the ribbon's edge at each end: its centre plus half the chord across; on the circle, and its neighbour's
		local width = cross(d, r.radial)
		local nextR = ribbons[k % N + 1]
		local edgeNear = add(a, width, ConeShape.chord(R0, N) / 2)
		local nextNear = add(
			add({ x = 0, y = 0, z = 0 }, nextR.radial, ConeShape.apothem(R0, N)),
			cross(d, nextR.radial),
			-ConeShape.chord(R0, N) / 2
		)
		local edgeFar = add(b, width, ConeShape.chord(R1, N) / 2)
		local offAxis = add(edgeFar, d, -L)
		edges = edges and near(len(edgeNear), R0) and vnear(edgeNear, nextNear) and near(len(offAxis), R1, 1e-6)
	end
	check(units, `{label}: radials, slants and normals are unit`)
	check(perpendicular, `{label}: radial across the axis, normal across the slant and the width`)
	check(outward, `{label}: every face normal points outward`)
	check(spaced, `{label}: the ribbons are spaced evenly round the axis`)
	check(onSurface, `{label}: each slant runs from the near ring to the far ring`)
	check(edges, `{label}: the ribbons' edges lie on the cone's circles and neighbours meet`)
end
ribbonChecks({ x = 1, y = 0, z = 0 }, "along +X")
ribbonChecks({ x = 0.3, y = -2, z = 0.5 }, "a leaning axis")

local faceOk = true
for _, face in { ConeShape.Axis.X, ConeShape.Axis.Y, ConeShape.Axis.Z } do
	for _, r in ConeShape.ribbons({ x = 0, y = -1, z = 0 }, ANGLE, N, face) do
		local z = cross(r.axis, r.secondary)
		local normalOn = if face == ConeShape.Axis.X
			then r.axis
			elseif face == ConeShape.Axis.Y then r.secondary
			else z
		faceOk = faceOk
			and vnear(normalOn, r.normal)
			and near(dot(r.axis, r.secondary), 0)
			and near(len(r.axis), 1)
			and near(len(r.secondary), 1)
	end
end
check(faceOk, "each face choice puts the normal on that attachment axis in a right-handed unit frame")

-- ---------------------------------------------------------------- the patch
local MAX = 3
check(near(ConeShape.stretch(0, -1, 0, 0, 1, 0, MAX), 1), "a beam straight down on the floor isn't stretched")
local tilt = math.rad(50)
check(
	near(ConeShape.stretch(math.sin(tilt), -math.cos(tilt), 0, 0, 1, 0, MAX), 1 / math.cos(tilt)),
	"a leaning beam stretches by 1 / cos of its incidence"
)
check(near(ConeShape.stretch(1, -0.01, 0, 0, 1, 0, MAX), MAX), "a grazing beam is held to the max")
check(near(ConeShape.stretch(1, 0, 0, 0, 1, 0, MAX), MAX), "a beam along the surface is the max")
local lx, ly, lz = ConeShape.lean(math.sin(tilt), -math.cos(tilt), 0, 0, 1, 0)
check(near(lx, 1) and near(ly, 0) and near(lz, 0), "the lean is the axis across the surface")
local sx, sy, sz = ConeShape.lean(0, -1, 0, 0, 1, 0)
check(near(sx * sx + sy * sy + sz * sz, 1) and near(sy, 0), "straight on, the lean is some unit direction across it")

-- ---------------------------------------------------------------- transparency
check(near(ConeShape.transparency(0.4, 1), 0.4), "a full level shows the full transparency")
check(near(ConeShape.transparency(0.4, 0), 1), "level 0 is invisible")
check(near(ConeShape.transparency(0.4, 0.5), 0.7), "half a level is halfway to invisible")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
