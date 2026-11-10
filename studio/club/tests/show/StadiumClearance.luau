--!strict
-- The stadium's clearance obstacles (brief 51 items 46, 63 and 69) as LaserClearance's Venue, in SeoulShowPlan's frame,
-- read from the plan modules: no position is copied here. No Roblox API; offline only, beside the tests, since it reads
-- the server-only SeoulPlan.Production and SeoulPlan.Stadium.
--   StadiumClearance.venue(rig, travel) -> Venue
--     rig is Kit.ShowVenues.hanmadang.Rig (its Clearance.OverFloor), travel its Ripple.Travel (studs a ring falls from
--     its built height at the ripple's trough). The venue holds:
--     - the ring rig's five bands (SeoulShowPlan.Production.Rings), each at its built height and, as lowest, through
--       its ripple's travel;
--     - the rig's hangers and cross members (SeoulPlan.Production.Rig), each a member. An end that sits in a ring's
--       band rides that ring (as StadiumRings moves it), so the member's lowest reaches the travel lower: an upright
--       member's foot, or a level member's whole length;
--     - the portal frame (Rig.Columns and Rig.Beams) and each truss tower (Compounds' Pylon Columns and Horizontals);
--     - the floor's boxes (Spots.Floor.Exclusions: the compound plinths and the monitor masts);
--     - the stands: from the first inner wall (SeoulPlan.Stadium.interfaces.washR) to the glazing (glazingR), from the
--       floor to the drum's top (drumTop), one envelope of the wall, the concourse and the terraces;
--     - the DJ platform, its own group: the part rows of every model in SeoulPlan.Stadium.StageRecord (the stage with
--       its deck and parapet, the DJ counters, the reveals), a wedge, cylinder or ball as its bounding box;
--     - crowd: the floor's annulus (Spots.Floor InnerR..OuterR about its Centre), from its Z to Clearance.OverFloor
--       over it, its top open (LaserClearance.slabUnder: a beam at exactly the clearance is clear). No band: the ring
--       rig bounds what rises.
--     Not included: the roof's underside (Roof.DryZone gives its footprint and its lowest and highest heights, not its
--     surface: a beam meant to end on the roof ends there), the portal's footings (under the floor), the compounds'
--     cabinets, fences, pads and risers (on the floor, outside the crowd's annulus), the PA (the plan's Rig.Pa lists
--     are empty) and the towers outside the drum (behind the stands).
-- Allocation: each call builds the venue. State: none. Test: studio/club/tests/show/laser_clearance.luau.
local LaserClearance = require("../../client/LaserClearance")
local RigTypes = require("../../client/RigTypes")
local SeoulNames = require("../../../context/SeoulNames")
local SeoulPlanProduction = require("../../../context/SeoulPlanProduction")
local SeoulPlanStadium = require("../../../context/SeoulPlanStadium")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")

type Point = RigTypes.Point
type Shape = LaserClearance.Shape
type Obstacle = LaserClearance.Obstacle
type Group = LaserClearance.Group
type Tuple = { number }
type Ring = { Centre: RigTypes.Point2, InnerR: number, OuterR: number, ZMin: number, ZMax: number }

local KIND = LaserClearance.Kind
local TUPLE = RigTypes.TUPLE
local COL, SHAPE = SeoulNames.Rows.Columns.Parts, SeoulNames.Rows.Shape
local slab, member = LaserClearance.slab, LaserClearance.member

local StadiumClearance = {}

-- the ids of what has no plan id of its own: the stands' envelope, a stage part by its row, and the crowd's zone
StadiumClearance.Id = table.freeze({ Stands = "Stadium.interfaces", Part = "Stadium.Parts", Crowd = "Crowd" })
local ID = StadiumClearance.Id

local function vec(t: Tuple): Point
	return { x = t[TUPLE.X], y = t[TUPLE.Y], z = t[TUPLE.Z] }
end

local function lowered(p: Point, by: number): Point
	return { x = p.x, y = p.y, z = p.z - by }
end

-- a box about centre, its size along its own x and y (level, turned yaw degrees counter-clockwise) and z (up)
local function yawBox(centre: Point, size: Point, yaw: number): Shape
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return LaserClearance.box(
		centre,
		{ x = c, y = s, z = 0 },
		{ x = -s, y = c, z = 0 },
		{ x = 0, y = 0, z = 1 },
		{ x = size.x / 2, y = size.y / 2, z = size.z / 2 }
	)
end

-- true when p sits in one of the rings' bands, so it rides that ring
local function ridesRing(rings: { Ring }, p: Point): boolean
	for _, ring in rings do
		local r = math.sqrt((p.x - ring.Centre.x) ^ 2 + (p.y - ring.Centre.y) ^ 2)
		if r >= ring.InnerR and r <= ring.OuterR and p.z >= ring.ZMin and p.z <= ring.ZMax then
			return true
		end
	end
	return false
end

-- a member from a to b, width w and height h, as an obstacle; with rings, its lowest as its riding ends fall travel
local function memberObstacle(
	id: string,
	ta: Tuple,
	tb: Tuple,
	w: number,
	h: number,
	kind: string,
	rings: { Ring }?,
	travel: number
): Obstacle
	local a, b = vec(ta), vec(tb)
	local lowest: Shape? = nil
	if rings ~= nil and (ridesRing(rings, a) or ridesRing(rings, b)) then
		if a.x == b.x and a.y == b.y then
			local top, foot = if a.z > b.z then a else b, if a.z > b.z then b else a
			lowest = member(top, lowered(foot, travel), w, h)
		else
			lowest = member(lowered(a, travel / 2), lowered(b, travel / 2), w, h + travel)
		end
	end
	return { id = id, kind = kind, shape = member(a, b, w, h), lowest = lowest }
end

-- a plan part row's oriented box in the plan frame, and its half diagonal (the farthest it reaches from its centre).
-- The row's frame is Roblox's CFrame of its centre turned by yaw about up, then pitch about its own z, then roll about
-- its own x (SeoulRows' transform); its size (sx, sz, sy) along its own x, y and z, a cylinder's (sx, d, d) with d the
-- less of sy and sz, a ball's sx each way. World (X, Y, Z) is plan (X, -Z, Y).
local function partBox(row: Tuple): (Shape, number)
	local shape = SeoulPlanStadium.Strings[row[COL.shape]]
	local sx, sy, sz = row[COL.sx], row[COL.sy], row[COL.sz]
	local half = { x = sx / 2, y = sz / 2, z = sy / 2 }
	if shape == SHAPE.Cyl then
		half.y, half.z = math.min(sy, sz) / 2, math.min(sy, sz) / 2
	elseif shape == SHAPE.Ball then
		half.y, half.z = sx / 2, sx / 2
	end
	local cy, syaw = math.cos(math.rad(row[COL.yaw])), math.sin(math.rad(row[COL.yaw]))
	local cp, sp = math.cos(math.rad(row[COL.pitch])), math.sin(math.rad(row[COL.pitch]))
	local cr, sr = math.cos(math.rad(row[COL.roll])), math.sin(math.rad(row[COL.roll]))
	-- a local axis (x, y, z) through roll, pitch and yaw, returned in the plan frame
	local function axis(x: number, y: number, z: number): Point
		y, z = y * cr - z * sr, y * sr + z * cr
		x, y = x * cp - y * sp, x * sp + y * cp
		x, z = x * cy + z * syaw, -x * syaw + z * cy
		return { x = x, y = -z, z = y }
	end
	local centre = { x = row[COL.cx], y = row[COL.cy], z = row[COL.cz] }
	local box = LaserClearance.box(centre, axis(1, 0, 0), axis(0, 1, 0), axis(0, 0, 1), half)
	return box, math.sqrt(half.x ^ 2 + half.y ^ 2 + half.z ^ 2)
end

local function ringObstacles(travel: number, out: { Obstacle })
	for _, ring in SeoulShowPlan.Production.Rings do
		local cx, cy, ri, ro = ring.Centre.x, ring.Centre.y, ring.InnerR, ring.OuterR
		table.insert(out, {
			id = ring.Id,
			kind = KIND.Ring,
			shape = slab(cx, cy, ri, ri, ro, ro, ring.ZMin, ring.ZMax),
			lowest = slab(cx, cy, ri, ri, ro, ro, ring.ZMin - travel, ring.ZMax),
		})
	end
end

local function rigObstacles(travel: number, out: { Obstacle })
	local rings: { Ring } = {}
	for _, ring in SeoulShowPlan.Production.Rings do
		table.insert(rings, ring)
	end
	local rig = SeoulPlanProduction.Rig
	for _, m in rig.Hangers do
		table.insert(out, memberObstacle(m.Id, m.A, m.B, m.W, m.H, KIND.Member, rings, travel))
	end
	for _, m in rig.CrossMembers do
		table.insert(out, memberObstacle(m.Id, m.A, m.B, m.W, m.H, KIND.Member, rings, travel))
	end
	for _, m in rig.Beams do
		table.insert(out, memberObstacle(m.Id, m.A, m.B, m.W, m.H, KIND.Portal, nil, travel))
	end
	for _, c in rig.Columns do
		table.insert(out, { id = c.Id, kind = KIND.Portal, shape = yawBox(vec(c.C), vec(c.S), c.Yaw) })
	end
	for _, compound in SeoulPlanProduction.Compounds do
		for _, m in compound.Pylon.Columns do
			table.insert(out, memberObstacle(m.Id, m.A, m.B, m.W, m.H, KIND.Pylon, nil, travel))
		end
		for _, m in compound.Pylon.Horizontals do
			table.insert(out, memberObstacle(m.Id, m.A, m.B, m.W, m.H, KIND.Pylon, nil, travel))
		end
	end
end

-- the DJ platform's parts, bounded by an upright cylinder about the floor's centre (cx, cy) round every part's reach
local function stageGroup(cx: number, cy: number): Group
	local stage: { [number]: boolean } = {}
	for _, model in SeoulPlanStadium.StageRecord.models :: { [string]: number } do
		stage[model] = true
	end
	local out: { Obstacle } = {}
	local rMax, zLo, zHi = 0, math.huge, -math.huge
	for i, row in SeoulPlanStadium.Parts do
		if stage[row[COL.model]] == true then
			local shape, reach = partBox(row)
			table.insert(out, { id = string.format("%s[%d]", ID.Part, i), kind = KIND.Stage, shape = shape })
			local r = math.sqrt((row[COL.cx] - cx) ^ 2 + (row[COL.cy] - cy) ^ 2)
			rMax = math.max(rMax, r + reach)
			zLo, zHi = math.min(zLo, row[COL.cz] - reach), math.max(zHi, row[COL.cz] + reach)
		end
	end
	return { bounds = LaserClearance.post(cx, cy, rMax, zLo, zHi), obstacles = out }
end

function StadiumClearance.venue(rig: RigTypes.KitRig, travel: number): LaserClearance.Venue
	local obstacles: { Obstacle } = {}
	local floor = SeoulShowPlan.Production.Spots.Floor
	local cx, cy, face = floor.Centre.x, floor.Centre.y, SeoulPlanStadium.interfaces
	ringObstacles(travel, obstacles)
	rigObstacles(travel, obstacles)
	for _, row in floor.Exclusions do
		table.insert(obstacles, { id = row.Id, kind = KIND.FloorBox, shape = yawBox(row.C, row.S, row.Yaw) })
	end
	table.insert(obstacles, {
		id = ID.Stands,
		kind = KIND.Stands,
		shape = slab(cx, cy, face.washR, face.washR, face.glazingR, face.glazingR, floor.Z, face.drumTop),
	})
	local over = floor.Z + rig.Clearance.OverFloor
	local crowd =
		LaserClearance.slabUnder(cx, cy, floor.InnerR, floor.InnerR, floor.OuterR, floor.OuterR, floor.Z, over)
	return {
		groups = { { obstacles = obstacles }, stageGroup(cx, cy) },
		crowd = { { id = ID.Crowd, kind = KIND.Crowd, shape = crowd } },
	}
end

return table.freeze(StadiumClearance)
