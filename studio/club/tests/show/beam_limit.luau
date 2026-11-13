--!strict
-- Offline tests for a laser beam's streaming limit (studio/club/client/BeamLimit.luau) over the real BowlRoof: a rising
-- beam stops at ZMax over a polygon and not over none; a beam starting above ZMax gets no height cut; a beam stops where
-- it leaves the footprint's radius (the farthest polygon vertex from the centre, the centre off the origin), and one
-- outside it isn't cut; a beam stops at the floor; one inside every limit keeps its length; a beam stops where it first
-- enters a ring's band, from outside, under or the hole, but not over or under one, or for a band it starts in; the
-- world's Z is plan -y. BeamLimit.under: a steep beam from a lens hung under its band comes down to pass under it, with
-- the lens's hang to spare past the band's inner edge, and on into the hole; a low beam, one aimed away, one from a lens
-- at the underside's height and a line that never passes under the band keep their pitch.
-- Run from the repo root:
--     luau studio/club/tests/show/beam_limit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan and its
-- numbers are the test's own (SeoulShowPlan's shape, not its values).
local BeamLimit = require("../../client/BeamLimit")
local BowlRoof = require("../../../sky/client/BowlRoof")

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

local GROUND, Z_MAX, FLOOR_Z, Z_TOP = -500, 90, 10, 160
local CX, CY = 100, -40
-- one square polygon in plan x/y, 60 either way of the centre
local HALF = 60
local limit = BeamLimit.new({
	rings = {},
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
	inside = BowlRoof.inside,
	centreX = CX,
	centreY = CY,
	floorZ = FLOOR_Z,
	zTop = Z_TOP,
})
local RADIUS = HALF * math.sqrt(2)

-- the allowed length of a segment given in plan terms (x, y, z)
local function allowed(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): number
	return BeamLimit.allowed(limit, x0, GROUND + z0, -y0, x1, GROUND + z1, -y1)
end

check(near(limit.radius, RADIUS), "the footprint's radius is its farthest vertex from the centre")
check(
	near(BeamLimit.reach(limit), math.sqrt((2 * RADIUS) ^ 2 + (Z_TOP - FLOOR_Z) ^ 2)),
	"the reach is the longest line from the floor to ZTop across the footprint"
)

-- a ring's band stops a beam where it first enters it: an annulus 20 to 30 from the centre, Z 50 to 60
local WIDE = 1000
local ROOFLESS = { { { x = CX - WIDE, y = CY }, { x = CX + WIDE, y = CY }, { x = CX, y = CY + WIDE } } }
local ringed = BeamLimit.new({
	rings = { { Id = "band", Centre = { x = CX, y = CY }, InnerR = 20, OuterR = 30, ZMin = 50, ZMax = 60 } },
	polygons = ROOFLESS,
	zMax = 1000,
	ground = GROUND,
	inside = BowlRoof.inside,
	centreX = CX,
	centreY = CY,
	floorZ = FLOOR_Z,
	zTop = 2000,
})
local function ringAllowed(x0: number, z0: number, x1: number, z1: number): number
	return BeamLimit.allowed(ringed, CX + x0, GROUND + z0, -CY, CX + x1, GROUND + z1, -CY)
end
check(near(ringAllowed(-50, 55, 50, 55), 20), "level at the band's height, from outside: at its outer face")
check(near(ringAllowed(25, 40, 25, 80), 10), "rising under it: at its underside")
check(near(ringAllowed(25, 90, 25, 70), 20), "a beam that ends over it keeps its length")
check(near(ringAllowed(-50, 70, 50, 70), 100), "a beam over it isn't cut")
check(near(ringAllowed(-50, 40, 50, 40), 100), "a beam under it isn't cut")
check(near(ringAllowed(0, 55, 50, 55), 20), "from the hole: at its inner face")
check(near(ringAllowed(25, 55, 50, 55), 25), "a beam that starts inside a band isn't stopped by it")
check(
	near(ringAllowed(-35, 40, 35, 40 + 70), math.sqrt(2) * 10),
	"a sloped beam: where it reaches the band's height over it"
)
-- BeamLimit.under: a lens hung 2 under the band at radius 31 (1 past its outer face), its plan yaw 0 (world +X) inward
-- from the -X side. The span over the annulus from it is 1 to 11; the cap reaches the underside 2 past its end
local function under(x0: number, z0: number, yaw: number, degrees: number): number
	return BeamLimit.under(ringed, 1, CX + x0, GROUND + z0, -CY, yaw, math.rad(degrees))
end
local CAP = math.atan(2 / (11 + 2))
check(near(under(-31, 48, 0, 60), CAP), "a steep beam from a lens under its band comes down under it")
check(near(under(-31, 48, 0, math.deg(CAP)), CAP), "the cap itself stands")
check(near(under(-31, 48, 0, 5), math.rad(5)), "a low beam that passes under the band keeps its pitch")
check(near(under(-31, 48, math.pi, 60), math.rad(60)), "a beam aimed away from the band keeps its pitch")
check(near(under(-31, 50, 0, 60), math.rad(60)), "a lens at the band's underside height isn't held")
check(near(under(-31, 48, math.pi / 2, 60), math.rad(60)), "a line that never passes under the band keeps its pitch")
check(
	near(
		BeamLimit.allowed(
			ringed,
			CX - 31,
			GROUND + 48,
			-CY,
			CX - 31 + 40 * math.cos(CAP),
			GROUND + 48 + 40 * math.sin(CAP),
			-CY
		),
		40
	),
	"at the cap the beam passes under its band into the hole"
)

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

-- the roof's top from a lens above ZMax: over a polygon it stops there, over none the radius holds, under it nothing
check(
	near(allowed(CX, CY, Z_MAX + 10, CX, CY, Z_TOP + 100), Z_TOP - Z_MAX - 10),
	"above ZMax a beam stops at ZTop over the roof"
)
local rising = math.sqrt(10 ^ 2 + (Z_TOP - 5 - Z_MAX - 5) ^ 2)
check(
	near(allowed(CX, CY, Z_MAX + 5, CX + 10, CY, Z_TOP - 5), rising),
	"above ZMax a beam ending under ZTop keeps its length"
)
check(near(allowed(CX, CY, Z_TOP + 5, CX, CY, Z_TOP + 50), 45), "a lens above ZTop isn't cut by it")
local farX = CX + HALF + 5
check(
	near(allowed(farX, CY, Z_MAX + 5, farX, CY, Z_TOP + 50), Z_TOP + 45 - Z_MAX),
	"above ZMax rising past ZTop over no polygon isn't cut by it"
)
-- e) the rules at the scan's angles: rising and falling steeply from the lenses' heights, across the footprint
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
