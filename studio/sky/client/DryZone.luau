--!strict
-- The Seoul stadium roof's dry zone for the rain at the street (brief 42 answer 129: "Dry under the roof: rain falls
-- only outside the mouths"). Pure Luau, no Roblox API: StreetRain passes the required plan and the camera's position,
-- and the offline tests (studio/sky/tests/dryzone.luau) drive it.
--   DryZone.Keys.Section, .Zone  -- the path to the zone in the clients' Seoul plan (ReplicatedStorage.DalbitShared's
--                                -- SeoulShowPlan): plan[Section][Zone], the roof's client data
--   DryZone.DentTolerance        -- the most a plan polygon's point may lie inside the polygon's convex hull, in studs,
--                                -- and still read as convex: what the plan's rounding can dent (see DENT_TOLERANCE)
--   DryZone.fromPlan(plan) -> (Zone?, string?)
--                                -- the plan's dry zone ready for cover: nil and no reason when the plan has none (no
--                                -- plan, no Roof, no DryZone: rain everywhere); nil and why when it is malformed (a
--                                -- polygon dented past DentTolerance, or winding round its hull other than once, among
--                                -- the rest)
--   DryZone.toPlan(ground, x, y, z) -> (px, py, pz)
--                                -- a world point in plan studs: plan x = X, plan y = -Z, plan z = Y - ground, where
--                                -- ground is the plan's Root.z (the street's world height); the inverse of the Seoul
--                                -- data's plan-to-world transform (SeoulManifest: X = x, Y = Root.z + z, Z = -y)
--   DryZone.cover(zone, x, y, z, fade) -> number
--                                -- the rain's share at world (x, y, z): 1 with no zone or outside its z range; inside
--                                -- the range 0 in (or on the edge of) any polygon, rising linearly to 1 over fade studs
--                                -- past the nearest polygon's edge (fade 0 is a hard edge), so polygons that share an
--                                -- edge stay dry along it
--   DryZone.dry(zone, x, y, z) -> boolean
--                                -- whether world (x, y, z) is dry: exactly where cover is 0 (never with no zone), without
--                                -- measuring any distance, for a caller that only asks yes or no
--   DryZone.inside(pts, x, y) -> boolean
--                                -- whether the plan point (x, y) is in (or on the edge of) the simple polygon pts, in
--                                -- either winding, with no check of pts, so it reads the plan's polygons as they are.
--                                -- Exact on a rounding dent, and of two polygons sharing an edge's two points any
--                                -- point of that edge reads inside
-- The data the roof emits at plan[Keys.Section][Keys.Zone] is DryZoneData: Polygons, a list of one or more convex
-- polygons, each three or more { x, y } points in plan studs (either winding, no repeated point), convex before the
-- generator rounded them, so dents up to DentTolerance are expected; ZMin and ZMax, plan studs above the street
-- (ZMin < ZMax), the height range the polygons cover.
-- ModuleScript at ReplicatedStorage.DalbitSky.DryZone. Mirror of studio/sky/client/DryZone.luau in the project folder.
local DryZone = {}

export type Point = { x: number, y: number }
export type DryZoneData = { Polygons: { { Point } }, ZMin: number, ZMax: number }
-- a validated zone: counter-clockwise polygons, convex within DentTolerance, the z range and the street's world height
export type Zone = { polygons: { { Point } }, zMin: number, zMax: number, ground: number }

DryZone.Keys = table.freeze({
	Section = "Roof",
	Zone = "DryZone",
})

local MIN_POINTS = 3 -- the fewest points a polygon has
local PLAN_DIGITS = 3 -- the decimal places the generator rounds the plan to (studio/context/seoul_plan_luau.py, DIGITS)
-- The worst dent that rounding makes in a convex polygon. Each coordinate moves up to half a step, so a point moves up
-- to sqrt(2) / 2 steps; a point and the hull edge beside it can move opposite ways, which is twice that.
local DENT_TOLERANCE = math.sqrt(2) * 10 ^ -PLAN_DIGITS
DryZone.DentTolerance = DENT_TOLERANCE
local WHERE = `{DryZone.Keys.Section}.{DryZone.Keys.Zone}`

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

-- twice the signed area of pts (positive counter-clockwise)
local function area2(pts: { Point }): number
	local n, sum = #pts, 0
	for i, a in pts do
		local b = pts[i % n + 1]
		sum += a.x * b.y - b.x * a.y
	end
	return sum
end

-- the distance from (px, py) to the segment a to b, whose ends differ
local function segmentDistance(a: Point, b: Point, px: number, py: number): number
	local ex, ey = b.x - a.x, b.y - a.y
	local t = math.clamp(((px - a.x) * ex + (py - a.y) * ey) / (ex * ex + ey * ey), 0, 1)
	local dx, dy = px - (a.x + t * ex), py - (a.y + t * ey)
	return math.sqrt(dx * dx + dy * dy)
end

-- the indices in pts of its convex hull's corners, counter-clockwise (Andrew's monotone chain)
local function hullOf(pts: { Point }): { number }
	local order: { number } = {}
	for i in pts do
		order[i] = i
	end
	table.sort(order, function(i: number, j: number): boolean
		local a, b = pts[i], pts[j]
		return if a.x ~= b.x then a.x < b.x else a.y < b.y
	end)
	local hull: { number } = {}
	local function push(i: number, floor: number)
		local p = pts[i]
		while #hull >= floor do
			local a, b = pts[hull[#hull - 1]], pts[hull[#hull]]
			if (b.x - a.x) * (p.y - b.y) - (b.y - a.y) * (p.x - b.x) > 0 then
				break
			end
			table.remove(hull)
		end
		table.insert(hull, i)
	end
	for k = 1, #order do
		push(order[k], 2)
	end
	local lowerEnd = #hull + 1
	for k = #order - 1, 1, -1 do
		push(order[k], lowerEnd)
	end
	table.remove(hull) -- the walk back ends on the first corner again
	return hull
end

-- whether the counter-clockwise pts walk round their hull once, each point within DENT_TOLERANCE of the hull edge it is
-- on. The hull, not each corner's neighbours, so a long shallow hollow of many small dents is still refused.
local function convexWithinRounding(pts: { Point }): boolean
	local n, hull = #pts, hullOf(pts)
	local m = #hull
	local start = hull[1]
	local edge = 1
	for step = 1, n do
		local i = (start - 1 + step) % n + 1
		local nextCorner = hull[edge % m + 1]
		if segmentDistance(pts[hull[edge]], pts[nextCorner], pts[i].x, pts[i].y) > DENT_TOLERANCE then
			return false
		end
		if i == nextCorner then
			edge += 1
		end
	end
	return edge == m + 1
end

-- the raw polygon's points, counter-clockwise; nil and why when it isn't a convex polygon of distinct points
local function polygon(raw: any, index: number): ({ Point }?, string?)
	if type(raw) ~= "table" or #raw < MIN_POINTS then
		return nil, `{WHERE} polygon {index} needs {MIN_POINTS} or more points`
	end
	local pts: { Point } = {}
	for i = 1, #raw do
		local p = raw[i]
		if type(p) ~= "table" or not finite(p.x) or not finite(p.y) then
			return nil, `{WHERE} polygon {index} point {i} isn't an x and y in numbers`
		end
		pts[i] = { x = p.x, y = p.y }
	end
	local n = #pts
	for i, a in pts do
		local b = pts[i % n + 1]
		if a.x == b.x and a.y == b.y then
			return nil, `{WHERE} polygon {index} repeats point {i}`
		end
	end
	local a2 = area2(pts)
	if a2 == 0 then
		return nil, `{WHERE} polygon {index} has no area`
	elseif a2 < 0 then
		local ccw: { Point } = {}
		for i = n, 1, -1 do
			table.insert(ccw, pts[i])
		end
		pts = ccw
	end
	if not convexWithinRounding(pts) then
		return nil, `{WHERE} polygon {index} isn't convex`
	end
	return table.freeze(pts)
end

function DryZone.fromPlan(plan: any): (Zone?, string?)
	if type(plan) ~= "table" then
		return nil, nil
	end
	local section = plan[DryZone.Keys.Section]
	if section == nil then
		return nil, nil
	elseif type(section) ~= "table" then
		return nil, `the plan's {DryZone.Keys.Section} isn't a table`
	end
	local raw = section[DryZone.Keys.Zone]
	if raw == nil then
		return nil, nil
	elseif type(raw) ~= "table" then
		return nil, `{WHERE} isn't a table`
	end
	local root = plan.Root
	local ground = if type(root) == "table" then root.z else nil
	if not finite(ground) then
		return nil, "the plan's Root has no z"
	end
	if not finite(raw.ZMin) or not finite(raw.ZMax) or raw.ZMin >= raw.ZMax then
		return nil, `{WHERE} needs numbers ZMin < ZMax`
	end
	local list = raw.Polygons
	if type(list) ~= "table" or #list == 0 then
		return nil, `{WHERE} has no Polygons`
	end
	local polygons: { { Point } } = {}
	for i = 1, #list do
		local pts, why = polygon(list[i], i)
		if pts == nil then
			return nil, why
		end
		polygons[i] = pts
	end
	return table.freeze({ polygons = table.freeze(polygons), zMin = raw.ZMin, zMax = raw.ZMax, ground = ground }), nil
end

function DryZone.toPlan(ground: number, x: number, y: number, z: number): (number, number, number)
	return x, -z, y - ground
end

-- By crossings of a ray towards +x rather than each edge's side: a rounding dent's short edge can point well off the
-- polygon's true edge, so its side misreads points far inside. Each edge is read from its lower end, so two polygons
-- sharing an edge compute the same number for it and no point of a seam falls between them.
function DryZone.inside(pts: { Point }, x: number, y: number): boolean
	local n = #pts
	local odd = false
	for i, a in pts do
		local b = pts[i % n + 1]
		local lo, hi = a, b
		if b.y < a.y then
			lo, hi = b, a
		end
		local side = (hi.x - lo.x) * (y - lo.y) - (hi.y - lo.y) * (x - lo.x)
		if side == 0 and y >= lo.y and y <= hi.y and x >= math.min(a.x, b.x) and x <= math.max(a.x, b.x) then
			return true
		end
		if side > 0 and y >= lo.y and y < hi.y then
			odd = not odd
		end
	end
	return odd
end

-- how far (px, py) lies outside the polygon pts: 0 inside or on its edge
local function outside(pts: { Point }, px: number, py: number): number
	if DryZone.inside(pts, px, py) then
		return 0
	end
	local n = #pts
	local best = math.huge
	for i, a in pts do
		best = math.min(best, segmentDistance(a, pts[i % n + 1], px, py))
	end
	return best
end

function DryZone.cover(zone: Zone?, x: number, y: number, z: number, fade: number): number
	if zone == nil then
		return 1
	end
	local px, py, pz = DryZone.toPlan(zone.ground, x, y, z)
	if pz < zone.zMin or pz > zone.zMax then
		return 1
	end
	local share = 1
	for _, pts in zone.polygons do
		local d = outside(pts, px, py)
		if d <= 0 then
			return 0
		elseif fade > 0 then
			share = math.min(share, d / fade)
		end
	end
	return share
end

function DryZone.dry(zone: Zone?, x: number, y: number, z: number): boolean
	if zone == nil then
		return false
	end
	local px, py, pz = DryZone.toPlan(zone.ground, x, y, z)
	if pz < zone.zMin or pz > zone.zMax then
		return false
	end
	for _, pts in zone.polygons do
		if DryZone.inside(pts, px, py) then
			return true
		end
	end
	return false
end

return table.freeze(DryZone)
