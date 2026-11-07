--!strict
-- Offline tests for a stadium head's drawn cone (studio/club/client/ConeShape.luau): the far radius from the lens
-- radius, angle and length; the chord widths that make neighbouring ribbons meet edge to edge (each ribbon's edges on
-- the cone's circle at both ends, its neighbour's edge the same point); each ribbon's radial, slant and face normal
-- (unit, the normal outward and at right angles to the slant and the width, the slant on the cone's surface between
-- the two rings) and its attachment axes for each face choice; the patch's stretch (1 for a beam straight on, 1 / cos
-- of the incidence when leaning, held to the max) and its lean across the surface; the level's transparency; the core's
-- opacity from a head's level (zero, up to rest, rest to peak, held over 1) and the glow's from it; a beam's fade along its
-- length to a clear far end; the width cap; a point's distance from a cone's axis, the close share and its steps; each
-- ribbon's corner radials against its edges, its stop on a plane (no point of its far edge below the plane, one corner on
-- it, no limit moving off it, never negative); the cone's one length, its smallest corner's; which faces a pool lands on.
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
		local normalOn = if face == ConeShape.Axis.X then r.axis elseif face == ConeShape.Axis.Y then r.secondary else z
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

-- ---------------------------------------------------------------- a beam's opacity from the level
local REST_LEVEL, REST_T, PEAK_T = 0.2, 0.8, 0.4
local function coreAt(level: number): number
	return ConeShape.coreOpacity(level, REST_LEVEL, REST_T, PEAK_T)
end
check(coreAt(0) == 0, "level 0 gives no opacity")
check(near(coreAt(REST_LEVEL / 2), (1 - REST_T) / 2), "under the rest level the opacity climbs linearly from 0")
check(near(coreAt(REST_LEVEL), 1 - REST_T), "the rest level gives the rest opacity")
check(
	near(coreAt((REST_LEVEL + 1) / 2), ((1 - REST_T) + (1 - PEAK_T)) / 2),
	"between the rest level and 1 the opacity climbs linearly to the peak"
)
check(near(coreAt(1), 1 - PEAK_T), "a full level gives the peak opacity")
check(near(coreAt(1.8), 1 - PEAK_T), "a boosted level over 1 stays at the peak")
check(
	near(ConeShape.coreOpacity(0.5, 1, REST_T, PEAK_T), (1 - REST_T) / 2)
		and near(ConeShape.coreOpacity(1, 1, REST_T, PEAK_T), 1 - PEAK_T),
	"a rest level of 1 has no second slope to divide by"
)
check(near(ConeShape.glowOpacity(0.5, 0.6, 0.9), 0.5 * 0.1 / 0.4), "the glow keeps the two transparencies' ratio")
check(ConeShape.glowOpacity(0.9, 0.9, 0) == 1, "the glow's opacity is held to 1")
check(ConeShape.glowOpacity(0.5, 1, 0.9) == 0, "a core transparency of 1 leaves the glow nothing to scale")

-- ---------------------------------------------------------------- a beam's fade along its length
local FADE_POWER = 2
local points = ConeShape.FADE_POINTS
check(points[1] == 0 and points[#points] == 1, "the fade's points run from the lens to the far end")
local rising = true
for k = 2, #points do
	rising = rising and points[k] > points[k - 1]
end
check(rising, "the fade's points rise along the length")
check(near(ConeShape.fadeTransparency(0.6, 0, FADE_POWER), 0.4), "at the lens the fade shows the whole opacity")
check(near(ConeShape.fadeTransparency(0.6, 0.5, FADE_POWER), 1 - 0.6 * 0.25), "halfway, a power of 2 leaves a quarter")
check(ConeShape.fadeTransparency(0.6, 1, FADE_POWER) == ConeShape.SHAFT_END_T, "the far end is fully clear")
check(ConeShape.SHAFT_END_T == 1, "fully clear is Roblox's top")
check(
	ConeShape.fadeTransparency(0.6, 0.5, FADE_POWER) > ConeShape.fadeTransparency(0.6, 0.5, 1),
	"a power of 2 falls faster than linear"
)

-- ---------------------------------------------------------------- the width cap
local CAP = 60
check(
	near(ConeShape.farWidth(R0, ANGLE, CAP / 2, CAP), 2 * ConeShape.farRadius(R0, ANGLE, CAP / 2)),
	"under the cap the width is the cone's own diameter"
)
check(near(ConeShape.farWidth(R0, ANGLE, CAP, CAP), 2 * ConeShape.farRadius(R0, ANGLE, CAP)), "at the cap likewise")
check(
	near(ConeShape.farWidth(R0, ANGLE, 3 * CAP, CAP), 2 * ConeShape.farRadius(R0, ANGLE, CAP)),
	"past the cap the width stops growing"
)

-- ---------------------------------------------------------------- how close the viewer is
local function axisGap(x: number, y: number, z: number): number
	return ConeShape.axisDistance(x, y, z, 1, 2, 3, 0, -1, 0, 10)
end
check(near(axisGap(4, -3, 3), 3), "beside the segment the distance is square to the axis")
check(near(axisGap(1, -3, 3), 0), "on the segment the distance is 0")
check(near(axisGap(1, 6, 3), 4), "behind the lens the distance is to the lens")
check(near(axisGap(1, -11, 3), 3), "past the far end the distance is to the far end")
check(near(axisGap(4, 6, 3), 5), "off the end and off the axis the distance is to the end")
local NEAR, FAR, MIN, STEPS = 20, 60, 0.2, 8
local function shareAt(distance: number): number
	return ConeShape.closeShare(distance, NEAR, FAR, MIN)
end
check(shareAt(FAR) == 1 and shareAt(FAR + 1) == 1, "at or over the far distance a beam keeps its whole opacity")
check(shareAt(NEAR) == MIN and shareAt(0) == MIN, "at or under the near distance a beam is at the least share")
check(near(shareAt((NEAR + FAR) / 2), (MIN + 1) / 2), "between them the share climbs linearly")
check(
	ConeShape.closeShare(30, 30, 30, MIN) == 1 and ConeShape.closeShare(29, 30, 30, MIN) == MIN,
	"near and far equal has no slope to divide by"
)
check(ConeShape.closeStep(MIN, MIN, STEPS) == 0, "the least share is step 0")
check(ConeShape.closeStep(1, MIN, STEPS) == STEPS, "the whole share is the top step")
check(ConeShape.closeStep(1, 1, STEPS) == STEPS, "a least share of 1 has only the top step")
check(ConeShape.stepShare(0, MIN, STEPS) == MIN and ConeShape.stepShare(STEPS, MIN, STEPS) == 1, "the steps' ends")
local nearestStep = true
for step = 0, STEPS do
	nearestStep = nearestStep and ConeShape.closeStep(ConeShape.stepShare(step, MIN, STEPS), MIN, STEPS) == step
end
check(nearestStep, "each step's share comes back to its own step")

-- ---------------------------------------------------------------- where a ribbon stops on a plane
local TAN = ConeShape.tanHalf(ANGLE)
check(near(TAN, math.tan(math.rad(ANGLE / 2))), "tanHalf is the tangent of half the full angle")

local function unitOf(a: Vec): Vec
	local m = len(a)
	return { x = a.x / m, y = a.y / m, z = a.z / m }
end
local ZERO: Vec = { x = 0, y = 0, z = 0 }
-- a corner's offset from the lens at length L
local function cornerAt(d: Vec, u: Vec, length: number): Vec
	return add(add(ZERO, d, length), u, R0 + length * TAN)
end

-- the ribbon's far corners as ribbons' geometry places them: the centre line at the apothem, half a chord across
local function cornerChecks(dir: Vec, label: string)
	local d = unitOf(dir)
	local ribbons = ConeShape.ribbons(dir, ANGLE, N, ConeShape.Axis.Y)
	local onEdges, units = true, true
	for k, r in ribbons do
		local nextCorner = ribbons[k % N + 1].corner
		units = units and near(len(r.corner), 1) and near(dot(r.corner, d), 0)
		local centre = add(add(ZERO, d, L), r.radial, ConeShape.apothem(R1, N))
		local width = cross(d, r.radial)
		local before = add(centre, width, -ConeShape.chord(R1, N) / 2)
		local after = add(centre, width, ConeShape.chord(R1, N) / 2)
		local tol = 1e-6
		onEdges = onEdges
			and len(add(before, cornerAt(d, r.corner, L), -1)) <= tol
			and len(add(after, cornerAt(d, nextCorner, L), -1)) <= tol
	end
	check(units, `{label}: the corner radials are unit and across the axis`)
	check(onEdges, `{label}: the corner formula lands on each ribbon's far edge's two ends`)
end
cornerChecks({ x = 1, y = 0, z = 0 }, "along +X")
cornerChecks({ x = 0.3, y = -2, z = 0.5 }, "a leaning axis")

-- how far a computed corner may sit off its plane through rounding, studs
local PLANE_TOLERANCE = 1e-6
-- points checked along a far edge between its corners
local EDGE_SAMPLES = 8
-- each ribbon stopped on the plane: above it along its whole far edge, its lower corner on it
local function planeChecks(dir: Vec, point: Vec, normal: Vec, label: string)
	local d, m = unitOf(dir), unitOf(normal)
	local gap, along = dot(point, m), dot(d, m)
	local ribbons = ConeShape.ribbons(dir, ANGLE, N, ConeShape.Axis.Y)
	local above, onIt = true, true
	for k, r in ribbons do
		local nextCorner = ribbons[k % N + 1].corner
		local a = ConeShape.planeLength(gap, along, dot(r.corner, m), R0, TAN)
		local b = ConeShape.planeLength(gap, along, dot(nextCorner, m), R0, TAN)
		local length = ConeShape.ribbonLength(a, b)
		if length < math.huge then
			local p, q = cornerAt(d, r.corner, length), cornerAt(d, nextCorner, length)
			local lowest = math.huge
			for i = 0, EDGE_SAMPLES do
				local x = add(p, add(q, p, -1), i / EDGE_SAMPLES)
				lowest = math.min(lowest, dot(add(x, point, -1), m))
			end
			above = above and lowest >= -PLANE_TOLERANCE
			onIt = onIt and near(lowest, 0, PLANE_TOLERANCE)
		end
	end
	check(above, `{label}: no point of a ribbon's far edge is below the plane`)
	check(onIt, `{label}: each stopped ribbon's lower corner is on the plane`)
end
local BELOW: Vec = { x = 0, y = -60, z = 0 }
local UP: Vec = { x = 0, y = 1, z = 0 }
planeChecks({ x = 0, y = -1, z = 0 }, BELOW, UP, "straight down")
planeChecks({ x = 1, y = -1, z = 0 }, BELOW, UP, "45 degrees down")
planeChecks({ x = 0.3, y = -2, z = 0.5 }, BELOW, UP, "a leaning axis")
planeChecks({ x = 1, y = -0.1, z = 0 }, BELOW, UP, "nearly level")
planeChecks({ x = 1, y = -1, z = 0 }, { x = 40, y = 0, z = 0 }, { x = -1, y = 0, z = 0 }, "onto a wall")

local straight = ConeShape.ribbons({ x = 0, y = -1, z = 0 }, ANGLE, N, ConeShape.Axis.Y)
local even = true
for _, r in straight do
	even = even and near(ConeShape.planeLength(-60, -1, dot(r.corner, UP), R0, TAN), 60)
end
check(even, "straight down, every corner stops at the axis's own distance")
check(ConeShape.planeLength(-60, 0.5, 0, R0, TAN) == math.huge, "a corner moving off the plane has no limit")
check(ConeShape.planeLength(-60, 0, 0, R0, TAN) == math.huge, "a corner running along the plane has no limit")
check(ConeShape.planeLength(60, -1, 0, R0, TAN) == 0, "a plane behind the lens stops the corner at 0, never below")
check(ConeShape.ribbonLength(3, 7) == 3 and ConeShape.ribbonLength(7, 3) == 3, "a ribbon takes its smaller corner")
check(ConeShape.coneLength({ 7, 3, 5 }) == 3, "a cone takes its smallest corner")
check(ConeShape.coneLength({ 4 }) == 4, "one corner is the cone's length")
check(ConeShape.coneLength({ math.huge, 9 }) == 9, "a corner with no limit doesn't set the length")
check(ConeShape.coneLength({}) == math.huge, "no corners, no limit")

-- ---------------------------------------------------------------- which faces a pool lands on
local LAND = ConeShape.LAND_MIN_NY
check(ConeShape.landsOn(1, LAND), "a level floor, stand tier or podium top takes a pool")
check(ConeShape.landsOn(math.cos(math.rad(20)), LAND), "a shallow slope takes a pool")
check(ConeShape.landsOn(LAND, LAND), "a slope at the threshold takes a pool")
check(not ConeShape.landsOn(math.cos(math.rad(31)), LAND), "a slope past the threshold doesn't")
check(not ConeShape.landsOn(0, LAND), "a truss's or the podium's vertical side doesn't")
check(not ConeShape.landsOn(-1, LAND), "an underside doesn't")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
