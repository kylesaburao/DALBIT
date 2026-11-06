--!strict
-- Offline tests for a laser beam's streaming limit (studio/club/client/BeamLimit.luau) over the real DryZone: a rising
-- beam stops at ZMax over a polygon and not over none; a beam starting above ZMax gets no height cut; a beam stops where
-- it leaves the footprint's radius (the farthest polygon vertex from the centre, the centre off the origin), and one
-- outside it isn't cut; a beam stops at the floor; one inside every limit keeps its length; the world's Z is plan -y.
-- Run from the repo root:
--     luau studio/club/tests/show/beam_limit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan and its
-- numbers are the test's own (SeoulShowPlan's shape, not its values).
local BeamLimit = require("../../client/BeamLimit")
local DryZone = require("../../../sky/client/DryZone")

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

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= TOLERANCE
end

local GROUND, Z_MAX, FLOOR_Z = -500, 90, 10
local CX, CY = 100, -40
-- one square polygon in plan x/y, 60 either way of the centre
local HALF = 60
local limit = BeamLimit.new({
	polygons = {
		{
			{ x = CX - HALF, y = CY - HALF },
			{ x = CX + HALF, y = CY - HALF },
			{ x = CX + HALF, y = CY + HALF },
			{ x = CX - HALF, y = CY + HALF },
		},
	},
	zMax = Z_MAX,
	ground = GROUND,
	inside = DryZone.inside,
	centreX = CX,
	centreY = CY,
	floorZ = FLOOR_Z,
})
local RADIUS = HALF * math.sqrt(2)

-- the allowed length of a segment given in plan terms (x, y, z)
local function allowed(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): number
	return BeamLimit.allowed(limit, x0, GROUND + z0, -y0, x1, GROUND + z1, -y1)
end

check(near(limit.radius, RADIUS), "the footprint's radius is its farthest vertex from the centre")

-- a) rising through ZMax over a polygon: straight up from the centre, from 40 under ZMax
check(near(allowed(CX, CY, Z_MAX - 40, CX, CY, Z_MAX + 100), 40), "a rising beam stops at ZMax over a polygon")
-- from z 50 to z 130 over a run of 20 in plan y: it crosses ZMax at half way, the plan's +y, inside the polygon
local long = math.sqrt(20 ^ 2 + 80 ^ 2)
check(
	near(allowed(CX, CY, Z_MAX - 40, CX, CY + 20, Z_MAX + 40), long / 2),
	"a leaning beam stops at ZMax where it crosses it"
)
-- crossing ZMax outside the polygon: it goes on, over the radius too
local outsideX = CX + HALF + 10
local past = math.sqrt(200 ^ 2 + 80 ^ 2)
check(
	near(allowed(outsideX, CY, Z_MAX - 40, outsideX + 200, CY, Z_MAX + 40), past),
	"a beam crossing ZMax over no polygon isn't cut"
)
-- plan y is world -Z: a crossing outside only with the sign wrong (the polygon's centre is off the axis)
local signed = allowed(CX, CY + HALF - 1, Z_MAX - 1, CX, CY + HALF - 1, Z_MAX + 1)
check(near(signed, 1), "the crossing's plan y is the world's -Z")

-- b) and c) starting above ZMax: no height cut, the radius still holds
check(
	near(allowed(CX, CY, Z_MAX + 5, CX + 30, CY, Z_MAX + 20), math.sqrt(30 ^ 2 + 15 ^ 2)),
	"above ZMax: no height cut"
)
local level = allowed(CX, CY, Z_MAX + 5, CX + 500, CY, Z_MAX + 5)
check(near(level, RADIUS), "above ZMax a beam stops at the footprint's radius")

-- c) at or below ZMax
check(near(allowed(CX, CY, 50, CX + 500, CY, 50), RADIUS), "below ZMax a level beam stops at the footprint's radius")
check(near(allowed(CX, CY, 50, CX + 20, CY, 50), 20), "a beam inside every limit keeps its length")
local outer = CX + RADIUS + 10
check(near(allowed(outer, CY, 50, outer + 50, CY, 50), 50), "a beam starting outside the radius isn't cut by it")
local through = allowed(CX - RADIUS - 10, CY, 50, CX + RADIUS + 50, CY, 50)
check(near(through, 2 * RADIUS + 10), "a beam crossing the footprint stops where it leaves, not where it enters")

-- d) the floor
check(near(allowed(CX, CY, FLOOR_Z + 30, CX, CY, FLOOR_Z - 30), 30), "a falling beam stops at the floor")
local slope = math.sqrt(40 ^ 2 + 80 ^ 2)
check(near(allowed(CX, CY, FLOOR_Z + 40, CX + 40, CY, FLOOR_Z - 40), slope / 2), "a slanted beam stops at the floor")
check(near(allowed(CX, CY, FLOOR_Z - 5, CX, CY, FLOOR_Z - 20), 15), "a beam starting under the floor isn't cut by it")
check(near(allowed(CX, CY, FLOOR_Z + 5, CX, CY, FLOOR_Z + 1), 4), "a beam ending above the floor isn't cut by it")

-- e) the head clip: along a unit direction, whatever a hit would say
local aboveHeads = BeamLimit.aboveHeads
local HEAD_Y = 18
check(aboveHeads(66, 0.5, 500, HEAD_Y) == 500, "a rising beam keeps its length")
check(aboveHeads(66, 0, 500, HEAD_Y) == 500, "a level beam keeps its length")
check(near(aboveHeads(66, -0.5, 500, HEAD_Y), 96), "a falling beam ends at the height")
check(near(aboveHeads(66, -0.5, 50, HEAD_Y), 50), "a falling beam that ends above it keeps its length")
check(aboveHeads(HEAD_Y - 1, -0.5, 500, HEAD_Y) == 0, "a lens under the height draws nothing downward")
-- f) the rules at the scan's angles: rising and falling steeply from the lenses' heights, across the footprint
local function along(oz: number, degrees: number, run: number): number
	return allowed(CX, CY, oz, CX + run * math.cos(math.rad(degrees)), CY, oz + run * math.sin(math.rad(degrees)))
end
check(near(along(Z_MAX - 20, 40, 500), 20 / math.sin(math.rad(40))), "at 40 degrees up it stops at ZMax over the roof")
check(near(along(Z_MAX + 5, 30, 50), 50), "at 30 degrees up from above ZMax nothing cuts it inside the radius")
local steep = RADIUS / math.cos(math.rad(30))
check(near(along(Z_MAX + 5, 30, steep + 300), steep), "above ZMax it stops at the footprint's radius")
local toFloor = 30 / math.sin(math.rad(30))
check(toFloor < RADIUS and near(along(FLOOR_Z + 30, -30, 500), toFloor), "at 30 degrees down it stops at the floor")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
