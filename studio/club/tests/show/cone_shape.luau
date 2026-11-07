--!strict
-- Offline tests for a stadium head's drawn cone (studio/club/client/ConeShape.luau): the far radius from the lens
-- radius, angle and length; faceAxes for each face choice; the patch's stretch (1 for a beam straight on, 1 / cos of the
-- incidence when leaning, held to the max) and its lean across the surface; the level's transparency; the core's opacity
-- from a head's level (zero, up to rest, rest to peak, held over 1) and the glow's from it; a beam's fade along its length
-- to a clear far end; the width cap; a point's distance from a cone's axis, the close share and its steps; a surface
-- point's stop on a plane (no limit moving off it, never negative); the cone's stop on a plane (the least over a sampled
-- ring of radials, its far ring's lowest point on the plane); which faces a pool lands on.
-- Run from the repo root:
--     luau studio/club/tests/show/cone_shape.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The radii, angles,
-- ring sizes and lengths are the test's own values.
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
local R0, ANGLE, L = 0.2, 35, 120
local R1 = ConeShape.farRadius(R0, ANGLE, L)
check(near(R1, R0 + L * math.tan(math.rad(ANGLE / 2))), "the far radius opens at half the full angle")
check(near(ConeShape.farRadius(R0, ANGLE, 0), R0), "at length 0 the far radius is the lens radius")

-- ---------------------------------------------------------------- a flat beam's attachment axes
local NORMAL: Vec, ALONG: Vec = { x = 0, y = 1, z = 0 }, { x = 0.6, y = 0, z = 0.8 }
local faceOk = true
local FACES: { ConeShape.Axis } = { ConeShape.Axis.X, ConeShape.Axis.Y, ConeShape.Axis.Z }
for _, face in FACES do
	local x, y = ConeShape.faceAxes(face, NORMAL, ALONG)
	local z = cross(x, y)
	local normalOn = if face == ConeShape.Axis.X then x elseif face == ConeShape.Axis.Y then y else z
	faceOk = faceOk and vnear(normalOn, NORMAL) and near(dot(x, y), 0) and near(len(x), 1) and near(len(y), 1)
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

-- ---------------------------------------------------------------- where a cone stops on a plane
local TAN = ConeShape.tanHalf(ANGLE)
check(near(TAN, math.tan(math.rad(ANGLE / 2))), "tanHalf is the tangent of half the full angle")
check(ConeShape.planeLength(-60, 0.5, 0, R0, TAN) == math.huge, "a point moving off the plane has no limit")
check(ConeShape.planeLength(-60, 0, 0, R0, TAN) == math.huge, "a point running along the plane has no limit")
check(ConeShape.planeLength(60, -1, 0, R0, TAN) == 0, "a plane behind the lens stops the point at 0, never below")

local function unitOf(a: Vec): Vec
	local m = len(a)
	return { x = a.x / m, y = a.y / m, z = a.z / m }
end
local ZERO: Vec = { x = 0, y = 0, z = 0 }
-- radials sampled round the axis to compare the cone's stop against
local RING = 720
-- how far a ring this fine may land from the exact stop, studs
local RING_TOLERANCE = 0.01
-- how far a point at the exact stop may sit under the plane through rounding, studs
local PLANE_TOLERANCE = 1e-6
-- the unit radial k of RING round the unit axis d
local function radialOf(d: Vec, k: number): Vec
	local helper: Vec = if math.abs(d.x) < 0.9 then { x = 1, y = 0, z = 0 } else { x = 0, y = 1, z = 0 }
	local e1 = unitOf(cross(d, helper))
	local e2 = cross(d, e1)
	local a = 2 * math.pi * k / RING
	return add(add(ZERO, e1, math.cos(a)), e2, math.sin(a))
end
-- the cone's stop on the plane against the ring's: never over any radial's, and within the ring's error of the least; at
-- that length no sampled point of the far ring is under the plane
local function stopChecks(dir: Vec, point: Vec, normal: Vec, label: string)
	local d, m = unitOf(dir), unitOf(normal)
	local gap, along = dot(point, m), dot(d, m)
	local stop = ConeShape.planeStop(gap, along, R0, TAN)
	local least, lowest = math.huge, math.huge
	for k = 1, RING do
		local u = radialOf(d, k)
		least = math.min(least, ConeShape.planeLength(gap, along, dot(u, m), R0, TAN))
		local ring = add(add(ZERO, d, stop), u, R0 + stop * TAN)
		lowest = math.min(lowest, dot(add(ring, point, -1), m))
	end
	check(
		stop <= least and near(stop, least, RING_TOLERANCE),
		`{label}: the stop is the ring's least ({stop}, {least})`
	)
	check(
		near(lowest, 0, RING_TOLERANCE) and lowest >= -PLANE_TOLERANCE,
		`{label}: the far ring's lowest point is on the plane ({lowest})`
	)
end
local BELOW: Vec = { x = 0, y = -60, z = 0 }
local UP: Vec = { x = 0, y = 1, z = 0 }
stopChecks({ x = 0, y = -1, z = 0 }, BELOW, UP, "straight down")
stopChecks({ x = 1, y = -1, z = 0 }, BELOW, UP, "45 degrees down")
stopChecks({ x = 0.3, y = -2, z = 0.5 }, BELOW, UP, "a leaning axis")
stopChecks({ x = 1, y = -0.4, z = 0 }, BELOW, UP, "a low lean")
stopChecks({ x = 1, y = -1, z = 0 }, { x = 40, y = 0, z = 0 }, { x = -1, y = 0, z = 0 }, "onto a wall")
-- the axis moves off the plane, but the opening still brings the ring's lowest point down to it
stopChecks({ x = 1, y = 0.05, z = 0 }, BELOW, UP, "an axis a little above level")

check(near(ConeShape.planeStop(-60, -1, R0, TAN), 60), "straight down, the stop is the axis's own distance")
check(ConeShape.planeStop(-60, 1, R0, TAN) == math.huge, "straight off the plane, no limit")
local AWAY = math.sin(math.rad(ANGLE))
local awayOk = ConeShape.planeStop(-60, AWAY, R0, TAN) == math.huge
for k = 1, RING do
	local u = radialOf({ x = math.cos(math.rad(ANGLE)), y = AWAY, z = 0 }, k)
	awayOk = awayOk and ConeShape.planeLength(-60, AWAY, u.y, R0, TAN) == math.huge
end
check(awayOk, "aimed off the plane by more than the opening, no radial has a limit")
check(ConeShape.planeStop(60, -1, R0, TAN) == 0, "a plane behind the lens stops the cone at 0, never below")
check(ConeShape.planeStop(-60, -1.0000001, R0, TAN) >= 0, "an along just past 1 through rounding leaves a real radial")

-- ---------------------------------------------------------------- which faces a pool lands on
local LAND = ConeShape.LAND_MIN_NY
check(ConeShape.landsOn(1, LAND), "a level floor, stand tier or podium top takes a pool")
check(ConeShape.landsOn(math.cos(math.rad(20)), LAND), "a shallow slope takes a pool")
check(ConeShape.landsOn(LAND, LAND), "a slope at the threshold takes a pool")
check(not ConeShape.landsOn(math.cos(math.rad(31)), LAND), "a slope past the threshold doesn't")
check(not ConeShape.landsOn(0, LAND), "a truss's or the podium's vertical side doesn't")
check(not ConeShape.landsOn(-1, LAND), "an underside doesn't")

-- a special moment's pool scale
check(near(ConeShape.poolScale(100, 25, 1), 0.25), "a whole moment brings the long axis to the moment's width")
check(ConeShape.poolScale(100, 25, 0) == 1, "no moment: exactly the ordinary size")
check(near(ConeShape.poolScale(100, 25, 0.5), 0.625), "half a blend: half way")
check(ConeShape.poolScale(20, 25, 1) == 1, "a pool under the moment's width doesn't grow")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
