--!strict
-- The Seoul stadium roof's dry zone for the rain at the street (brief 42 answer 129: "Dry under the roof: rain falls
-- only outside the mouths"). Pure Luau, no Roblox API: StreetRain passes the required plan and the camera's position,
-- and the offline tests (studio/sky/tests/dryzone.luau) drive it.
--   DryZone.Keys.Section, .Zone  -- the path to the zone in the clients' Seoul plan (ReplicatedStorage.DalbitShared's
--                                -- SeoulShowPlan): plan[Section][Zone], the roof's client data
--   DryZone.fromPlan(plan) -> (Zone?, string?)
--                                -- the plan's dry zone ready for cover: nil and no reason when the plan has none (no
--                                -- plan, no Roof, no DryZone: rain everywhere); nil and why when it is malformed
--   DryZone.toPlan(ground, x, y, z) -> (px, py, pz)
--                                -- a world point in plan studs: plan x = X, plan y = -Z, plan z = Y - ground, where
--                                -- ground is the plan's Root.z (the street's world height); the inverse of the Seoul
--                                -- data's plan-to-world transform (SeoulManifest: X = x, Y = Root.z + z, Z = -y)
--   DryZone.cover(zone, x, y, z, fade) -> number
--                                -- the rain's share at world (x, y, z): 1 with no zone or outside its z range; inside
--                                -- the range 0 in (or on the edge of) any polygon, rising linearly to 1 over fade studs
--                                -- past the nearest polygon's edge (fade 0 is a hard edge), so polygons that share an
--                                -- edge stay dry along it
--   DryZone.inside(pts, x, y) -> boolean
--                                -- whether the plan point (x, y) is in (or on the edge of) the convex polygon pts, in
--                                -- either winding, with no check of pts; so it reads the plan's polygons as they are
-- The data the roof emits at plan[Keys.Section][Keys.Zone] is DryZoneData: Polygons, a list of one or more convex
-- polygons, each three or more { x, y } points in plan studs (either winding, no repeated point); ZMin and ZMax, plan
-- studs above the street (ZMin < ZMax), the height range the polygons cover.
-- ModuleScript at ReplicatedStorage.DalbitSky.DryZone. Mirror of studio/sky/client/DryZone.luau in the project folder.
local DryZone = {}

export type Point = { x: number, y: number }
export type DryZoneData = { Polygons: { { Point } }, ZMin: number, ZMax: number }
-- a validated zone: counter-clockwise convex polygons, the z range and the street's world height
export type Zone = { polygons: { { Point } }, zMin: number, zMax: number, ground: number }

DryZone.Keys = table.freeze({
	Section = "Roof",
	Zone = "DryZone",
})

local MIN_POINTS = 3 -- the fewest points a polygon has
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
	for i, a in pts do
		local b, c = pts[i % n + 1], pts[(i + 1) % n + 1]
		if (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x) < 0 then
			return nil, `{WHERE} polygon {index} isn't convex`
		end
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

-- how far (px, py) lies outside the counter-clockwise convex polygon pts: 0 inside or on its edge
local function outside(pts: { Point }, px: number, py: number): number
	local n = #pts
	local inside = true
	for i, a in pts do
		local b = pts[i % n + 1]
		if (b.x - a.x) * (py - a.y) - (b.y - a.y) * (px - a.x) < 0 then
			inside = false
			break
		end
	end
	if inside then
		return 0
	end
	local best = math.huge
	for i, a in pts do
		local b = pts[i % n + 1]
		local ex, ey = b.x - a.x, b.y - a.y
		local t = math.clamp(((px - a.x) * ex + (py - a.y) * ey) / (ex * ex + ey * ey), 0, 1)
		local dx, dy = px - (a.x + t * ex), py - (a.y + t * ey)
		best = math.min(best, math.sqrt(dx * dx + dy * dy))
	end
	return best
end

function DryZone.inside(pts: { Point }, x: number, y: number): boolean
	local n = #pts
	local left, right = false, false
	for i, a in pts do
		local b = pts[i % n + 1]
		local side = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)
		left = left or side > 0
		right = right or side < 0
		if left and right then
			return false
		end
	end
	return true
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

return table.freeze(DryZone)
