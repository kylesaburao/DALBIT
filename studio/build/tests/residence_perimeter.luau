--!strict
-- luau studio/build/tests/residence_perimeter.luau
-- Measure the installed frontage and floor footprint in upper GUST metres.
local Plan = require("../Build/ResidencePerimeterPlan")
local Rooms = require("../Build/ResidenceRooms")
local Art = require("../Build/ResidenceGalleryPlan")
local openings = require("../Build/ResidenceDoorsPlan").make()
local R = Rooms.byId
local GLASS = Rooms.innerGlass
local W = Rooms.wall
local walk = Rooms.doorMin
local area, frontage, seats, narrowest = 0, 0, 0, math.huge
local seen: { [string]: boolean } = {}
local ends: { [number]: number } = {}

local function approaches(run: Plan.Run)
	local angle = math.rad(run.yaw)
	local a, b = math.abs(math.sin(angle)), math.abs(math.cos(angle))
	local x, y = (run.width * b + run.depth * a) / 2, (run.depth * b + run.width * a) / 2
	-- Bound each approach by its full clear width on both sides, even
	-- for the diagonal openings serving the corner bedroom.
	for _, opening in openings do
		local du, dv = math.abs(opening.du), math.abs(opening.dv)
		local along, across = opening.width / 2, opening.width + W / 2
		local halfU, halfV = along * du + across * dv, along * dv + across * du
		assert(
			math.abs(opening.u - run.u) >= halfU + x or math.abs(opening.v - run.v) >= halfV + y,
			run.name .. " approach"
		)
	end
end

-- Where rooms end before the facade, preserve the continuous aisle
-- opposite the fittings. Reserve another wall thickness for framed art.
local function passing(run: Plan.Run): number
	local x = run.width / 2
	if run.face == 1 or run.face == 5 then
		assert(math.abs(run.u) - x >= R.P14.u0 and run.u + x < R.P05.u0 - W, run.name .. " main axis or east room")
		assert(run.face ~= 5 or math.abs(run.u) - x >= R.P14.u1 + W, run.name .. " north studio")
		return math.abs(run.v) - run.depth / 2 - R.Q02.v1 - W / 2 - W
	elseif run.face == 7 then
		local lo, hi = run.v - x, run.v + x
		assert((lo >= R.Q05.v0 and hi <= R.Q01.v0 - W) or hi < R.W02.v0 - W, run.name .. " west return")
		return R.Q05.u0 - W / 2 - W - run.u - run.depth / 2
	end
	local corner = if run.face == 6 then R.Q04.poly[3] else R.W01.poly[1]
	local perpendicular = (math.abs(run.v) - run.u - math.abs(corner[2]) + corner[1]) / math.sqrt(2)
	return perpendicular - run.depth / 2 - W / 2
end

for _, run in Plan.runs do
	assert(not seen[run.name], run.name .. " duplicated")
	seen[run.name] = true
	local a, b = GLASS[run.face], GLASS[run.face % #GLASS + 1]
	local half = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 2
	local lo, hi = run.station - run.width / 2, run.station + run.width / 2
	-- Reserve each tangent's own depth at a turn for the next return.
	assert(math.max(-lo, hi) + run.depth + W < half, run.name .. " mitre")
	assert(lo > (ends[run.face] or -half), run.name .. " neighbouring case")
	ends[run.face] = hi
	Art.checkView(run.face, lo, hi)
	approaches(run)
	local gap = passing(run)
	assert(gap >= walk, run.name .. " gallery aisle")
	narrowest = math.min(narrowest, gap)
	area += run.width * run.depth
	frontage += run.width
	seats += run.places
end
assert(#Plan.runs == 36 and seats == 32, "perimeter furniture schedule")
print(
	string.format(
		"PASS residence_perimeter %d fitted runs, %d seats, %.2f m frontage, %.2f m2 occupied, %.2f m clear",
		#Plan.runs,
		seats,
		frontage,
		area,
		narrowest
	)
)
