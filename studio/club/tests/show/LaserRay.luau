--!strict
-- LaserRay: where a laser ray ends and whether it may end there (brief 51 item 79, "first hit, like real lasers"). A
-- shape's target is a waypoint: the beam carries on through it to the first surface it meets. A ray passes when:
--   - it meets a surface within the venue (no beam ends in mid-air), and that surface is an intended end: a ring's
--     underside, the stands or concourse band (Anchors.Stands), the bowl's first inner wall at or above the clearance
--     plane (item 83: "a wall"), the roof, ECLIPSE's room, halo bands, corona or columns. A ray whose first hit is that
--     wall under the plane, a tower, a floor box or the floor is refused;
--   - from its lens to that hit it never enters the crowd zone, from the crowd's floor up to the clearance plane
--     (Clearance.OverFloor over the floor), its top face open so a ray at exactly the plane is clear: in the stadium the
--     halo's ellipse in plan (the floor's rim; Anchors.ceiling the plane), in ECLIPSE the room's whole footprint. A
--     stage lens (Kit's named exception) is held only once its ray has risen to the plane;
--   - where the venue sets Clearance.Under (ECLIPSE), it stays out of the band from Under over the floor to the room's
--     ceiling, but for a ray that ends on the overhead rig (a halo band or the corona) from below.
-- The floor's boxes are tried only for a ray that comes down to their top before its first hit among the rest.
-- Obstacles a lens starts inside are its own mount (a tower's truss, a ring it hangs on) and are skipped, as are the
-- first LaserClearance.MOUNT_SLACK studs and the last LaserClearance.END_SLACK of every ray, so the check agrees with
-- the offline LaserClearance.check that the engine's suite runs on every lit ray.
--
-- The obstacle sets, built once per venue from client plan data with LaserClearance's shapes:
--   LaserRay.stadium(plan, anchors, clearance, travel) -> Set
--     plan is SeoulShowPlan's Production fields and Roof (StadiumPlan): the ring rig's bands (Rings), each swept down
--     its ripple's travel (Kit.ShowVenues.hanmadang.Ripple.Travel); each truss tower (Pylons) as one upright cylinder
--     round its columns; the floor's boxes (Spots.Floor.Exclusions); the first inner wall (LaserWall) from the floor
--     to the plane (refused) and from the plane (anchors.ceiling) to the stands band (an end); the stands band
--     (anchors.stands); the bowl's enclosure over the band (from its outer radius and top to the roof's top: an end);
--     the roof (Roof.DryZone's footprint, from its lowest underside outside the ring rig and from its top over all)
--   LaserRay.eclipse(plan, detail, clearance) -> Set
--     plan is Plan and detail Kit.Detail (ClubPlan, ClubDetail): the club's room (its walls less the glass mullions'
--     half depth, the pit's floor to the ceiling), the halo's two bands, the corona and the columns inside the room
-- The test:
--   LaserRay.cast(set, from, dx, dy, dz) -> (distance?, Obstacle?)   the first hit along the unit direction from the
--                                                                    lens, skipping the lens's own mount; nil when none
--   LaserRay.passes(set, from, dx, dy, dz, stage) -> (ok, distance)  the rule above; distance the first hit's (0 when none)
-- Test-only (item 87: no ray is traced in game): the laser engine's suite proves with it that every lit beam of every
-- track's frames meets the rule, and nothing the engine requires reaches it. Not a suite: laser_engine.luau requires it.
-- Pure: no Roblox API, no Kit, no random source. Allocation: stadium and eclipse build their sets; cast and passes none
-- (each set holds two scratch points). State: the scratch points, rewritten on every call.
local LaserClearance = require("../../client/LaserClearance")
local RigTypes = require("../../client/RigTypes")

type Point = RigTypes.Point
type Point2 = RigTypes.Point2
type Shape = LaserClearance.Shape

export type Obstacle = { id: string, kind: string, shape: Shape, ends: boolean }
export type Set = {
	obstacles: { Obstacle },
	-- obstacles low on the floor (its boxes), tried only for a ray that comes down to lowTop before its first hit
	low: { Obstacle },
	lowTop: number,
	crowd: Shape,
	crowdTop: number,
	band: Shape?,
	-- studs: longer than any ray inside the venue (its bounds' diagonal)
	reach: number,
	a: Point,
	b: Point,
}
export type Ring = { Id: string, Centre: Point2, InnerR: number, OuterR: number, ZMin: number, ZMax: number }
export type Box = { Id: string, C: Point, S: Point, Yaw: number }
export type StadiumPlan = {
	Production: {
		Rings: { Ring },
		Pylons: { { Index: number, Columns: { Point } } },
		Spots: { Floor: { Centre: Point, Z: number, Exclusions: { Box } } },
		LaserWall: { R: number, Z: number },
	},
	Roof: { DryZone: { Polygons: { { Point2 } }, ZMax: number, ZTop: number } },
}
export type ClubPlan = {
	INT_X: number,
	INT_WALL: number,
	PARTITION_Y: number,
	PARTITION_T: number,
	PLATE: number,
	GLASS_IN: number,
	Z_LOWER: number,
	PIT_DEPTH: number,
	Z_LOWER_CEIL: number,
	HALO_OUTER: { number },
	HALO_INNER: { number },
	CORONA: { number },
	COLS: { { number } },
	COL_R: number,
}
export type ClubDetail = {
	MULLION_D: number,
	HALO_W: number,
	HALO_Z: number,
	HALO_TOP: number,
	GLOW_W: number,
	DIFFUSER_T: number,
}
export type Clearance = { OverFloor: number, Under: number? }

local LaserRay = {}

LaserRay.Kind = table.freeze({
	Ring = "Ring",
	Pylon = "Pylon",
	FloorBox = "FloorBox",
	Wall = "Wall",
	WallFace = "WallFace",
	Glazing = "Glazing",
	Stands = "Stands",
	Roof = "Roof",
	Room = "Room",
	Halo = "Halo",
	Corona = "Corona",
	Column = "Column",
})
local KIND = LaserRay.Kind
-- the overhead rig's surfaces: a ray ending on one from below may touch the band (ECLIPSE)
local RIG_KINDS: { [string]: boolean } = table.freeze({ [KIND.Halo] = true, [KIND.Corona] = true })
local HALO = RigTypes.HALO
local TUPLE = RigTypes.TUPLE
-- below this a ray's rise is taken as none (studs per stud of length)
local FLAT = 1e-9

local function crowdZone(anchors: RigTypes.Anchors, clearance: Clearance): (Shape, number)
	local h = anchors.halo
	local top = anchors.ceiling
	local floor = top - clearance.OverFloor
	return LaserClearance.slabUnder(h.centre.x, h.centre.y, 0, 0, h.rx, h.ry, floor, top), top
end

local function newSet(
	obstacles: { Obstacle },
	low: { Obstacle },
	lowTop: number,
	crowd: Shape,
	top: number,
	band: Shape?,
	reach: number
): Set
	return {
		obstacles = obstacles,
		low = low,
		lowTop = lowTop,
		crowd = crowd,
		crowdTop = top,
		band = band,
		reach = reach,
		a = { x = 0, y = 0, z = 0 },
		b = { x = 0, y = 0, z = 0 },
	}
end

local function yawBox(box: Box): Shape
	local c, s = math.cos(math.rad(box.Yaw)), math.sin(math.rad(box.Yaw))
	return LaserClearance.box(
		box.C,
		{ x = c, y = s, z = 0 },
		{ x = -s, y = c, z = 0 },
		{ x = 0, y = 0, z = 1 },
		{ x = box.S.x / 2, y = box.S.y / 2, z = box.S.z / 2 }
	)
end

-- a truss tower as one upright cylinder round its columns' tops, from the floor up
local function pylonShape(columns: { Point }, floorZ: number): Shape
	local x, y, top = 0, 0, floorZ
	for _, p in columns do
		x, y, top = x + p.x / #columns, y + p.y / #columns, math.max(top, p.z)
	end
	local r = 0
	for _, p in columns do
		r = math.max(r, math.sqrt((p.x - x) ^ 2 + (p.y - y) ^ 2))
	end
	return LaserClearance.post(x, y, r, floorZ, top)
end

-- the roof's footprint radius about the floor's centre: its farthest polygon vertex
local function roofRadius(polygons: { { Point2 } }, cx: number, cy: number): number
	local r = 0
	for _, polygon in polygons do
		for _, p in polygon do
			r = math.max(r, math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2))
		end
	end
	return r
end

function LaserRay.stadium(plan: StadiumPlan, anchors: RigTypes.Anchors, clearance: Clearance, travel: number): Set
	local P = plan.Production
	local floor = P.Spots.Floor
	local cx, cy, fz = floor.Centre.x, floor.Centre.y, floor.Z
	local out: { Obstacle } = {}
	local ringOut = 0
	for _, ring in P.Rings do
		local ri, ro = ring.InnerR, ring.OuterR
		local shape = LaserClearance.slab(ring.Centre.x, ring.Centre.y, ri, ri, ro, ro, ring.ZMin - travel, ring.ZMax)
		table.insert(out, { id = ring.Id, kind = KIND.Ring, shape = shape, ends = true })
		ringOut = math.max(ringOut, ro)
	end
	for _, pylon in P.Pylons do
		local id = `{KIND.Pylon}{pylon.Index}`
		table.insert(out, { id = id, kind = KIND.Pylon, shape = pylonShape(pylon.Columns, fz), ends = false })
	end
	local low: { Obstacle }, lowTop = {}, fz
	for _, box in floor.Exclusions do
		table.insert(low, { id = box.Id, kind = KIND.FloorBox, shape = yawBox(box), ends = false })
		-- a yawed box's highest point: its centre's height and its half height
		lowTop = math.max(lowTop, box.C.z + box.S.z / 2)
	end
	local stands = anchors.stands
	assert(stands ~= nil, "LaserRay: the stadium's anchors carry no Stands band")
	local wall, si, so = P.LaserWall, stands.innerR, stands.outerR
	-- the wall's face under the clearance plane is refused, at or above it an intended end (item 83)
	local plane = math.min(anchors.ceiling, stands.zMin)
	local under = LaserClearance.slab(cx, cy, wall.R, wall.R, so, so, fz, plane)
	table.insert(out, { id = KIND.Wall, kind = KIND.Wall, shape = under, ends = false })
	local face = LaserClearance.slab(cx, cy, wall.R, wall.R, so, so, plane, stands.zMin)
	table.insert(out, { id = KIND.WallFace, kind = KIND.WallFace, shape = face, ends = true })
	local standsShape = LaserClearance.slab(cx, cy, si, si, so, so, stands.zMin, stands.zMax)
	table.insert(out, { id = KIND.Stands, kind = KIND.Stands, shape = standsShape, ends = true })
	local roof = plan.Roof.DryZone
	local r = roofRadius(roof.Polygons, cx, cy)
	-- the bowl's enclosure over the stands band, from its outer face up to the roof's top (the glazing and the roof's
	-- edge): a ray over the drum's top ends there
	local glazing = LaserClearance.slab(cx, cy, so, so, r, r, stands.zMax, roof.ZTop)
	table.insert(out, { id = KIND.Glazing, kind = KIND.Glazing, shape = glazing, ends = true })
	local outer = LaserClearance.slab(cx, cy, ringOut, ringOut, r, r, roof.ZMax, math.huge)
	table.insert(out, { id = KIND.Roof, kind = KIND.Roof, shape = outer, ends = true })
	local top = LaserClearance.slab(cx, cy, 0, 0, r, r, roof.ZTop, math.huge)
	table.insert(out, { id = KIND.Roof, kind = KIND.Roof, shape = top, ends = true })
	local crowd, crowdTop = crowdZone(anchors, clearance)
	local reach = math.sqrt((2 * r) ^ 2 + (roof.ZTop - fz) ^ 2)
	return newSet(out, low, lowTop, crowd, crowdTop, nil, reach)
end

-- a band of width w about the oval tuple o (RigTypes.HALO's places), z0 to z1
local function ovalBand(o: { number }, w: number, z0: number, z1: number): Shape
	local rx, ry = o[HALO.RX], o[HALO.RY]
	return LaserClearance.slab(o[HALO.X], o[HALO.Y], rx - w / 2, ry - w / 2, rx + w / 2, ry + w / 2, z0, z1)
end

function LaserRay.eclipse(plan: ClubPlan, detail: ClubDetail, clearance: Clearance): Set
	local p, d = plan, detail
	local glass = p.PLATE - (p.GLASS_IN + d.MULLION_D / 2)
	local x0, y0, x1, y1 = p.INT_X + p.INT_WALL, p.PARTITION_Y + p.PARTITION_T, glass, glass
	local pit, ceil = p.Z_LOWER - p.PIT_DEPTH, p.Z_LOWER_CEIL
	local room = LaserClearance.room({ x = x0, y = y0, z = pit }, { x = x1, y = y1, z = ceil })
	local out: { Obstacle } = {
		{ id = KIND.Room, kind = KIND.Room, shape = room, ends = true },
		{
			id = KIND.Halo,
			kind = KIND.Halo,
			shape = ovalBand(p.HALO_OUTER, d.HALO_W, d.HALO_Z, d.HALO_TOP),
			ends = true,
		},
		{
			id = KIND.Halo,
			kind = KIND.Halo,
			shape = ovalBand(p.HALO_INNER, d.HALO_W, d.HALO_Z, d.HALO_TOP),
			ends = true,
		},
		{
			id = KIND.Corona,
			kind = KIND.Corona,
			shape = ovalBand(p.CORONA, d.GLOW_W, ceil - d.DIFFUSER_T, ceil),
			ends = true,
		},
	}
	for i, q in p.COLS do
		local x, y = q[TUPLE.X], q[TUPLE.Y]
		if x > x0 and x < x1 and y > y0 and y < y1 then
			local shape = LaserClearance.post(x, y, p.COL_R, pit, ceil)
			table.insert(out, { id = `{KIND.Column}{i}`, kind = KIND.Column, shape = shape, ends = true })
		end
	end
	-- the crowd stands anywhere in the room: its whole footprint, from the pit's floor to the plane
	local crowdTop = p.Z_LOWER + clearance.OverFloor
	local crowd = LaserClearance.under({ x = x0, y = y0, z = pit }, { x = x1, y = y1, z = crowdTop })
	local under = clearance.Under
	local band: Shape? = nil
	if under ~= nil then
		band = LaserClearance.aabb({ x = x0, y = y0, z = p.Z_LOWER + under }, { x = x1, y = y1, z = ceil })
	end
	local reach = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2 + (ceil - pit) ^ 2)
	return newSet(out, {}, -math.huge, crowd, crowdTop, band, reach)
end

local function place(q: Point, from: Point, dx: number, dy: number, dz: number, t: number)
	q.x, q.y, q.z = from.x + dx * t, from.y + dy * t, from.z + dz * t
end

function LaserRay.cast(set: Set, from: Point, dx: number, dy: number, dz: number): (number?, Obstacle?)
	local a, b = set.a, set.b
	local slack = LaserClearance.MOUNT_SLACK
	place(a, from, dx, dy, dz, slack)
	place(b, from, dx, dy, dz, set.reach)
	local span = set.reach - slack
	local best: number?, hit: Obstacle? = nil, nil
	for _, ob in set.obstacles do
		local t = ob.shape.hit(a, b)
		-- an obstacle the ray starts inside is its own mount
		if t ~= nil and t > 0 and (best == nil or t < best) then
			best, hit = t, ob
		end
	end
	local lowest = math.min(from.z, from.z + dz * (slack + (if best ~= nil then best else 1) * span))
	if lowest <= set.lowTop then
		for _, ob in set.low do
			local t = ob.shape.hit(a, b)
			if t ~= nil and t > 0 and (best == nil or t < best) then
				best, hit = t, ob
			end
		end
	end
	if best == nil then
		return nil, nil
	end
	return slack + best * span, hit
end

-- whether the stretch from slack to the hit's end slack enters a zone
local function enters(set: Set, zone: Shape, from: Point, dx: number, dy: number, dz: number, t0: number, t1: number)
	if t1 <= t0 then
		return false
	end
	place(set.a, from, dx, dy, dz, t0)
	place(set.b, from, dx, dy, dz, t1)
	return zone.hit(set.a, set.b) ~= nil
end

function LaserRay.passes(set: Set, from: Point, dx: number, dy: number, dz: number, stage: boolean): (boolean, number)
	local distance, hit = LaserRay.cast(set, from, dx, dy, dz)
	if distance == nil or hit == nil or not hit.ends then
		return false, if distance ~= nil then distance else 0
	end
	local t0, t1 = LaserClearance.MOUNT_SLACK, distance - LaserClearance.END_SLACK
	if stage and from.z < set.crowdTop then
		-- a stage lens is held once its ray has risen to the plane; one that never rises is refused
		if dz <= FLAT then
			return false, distance
		end
		t0 = math.max(t0, (set.crowdTop - from.z) / dz)
	end
	if enters(set, set.crowd, from, dx, dy, dz, t0, t1) then
		return false, distance
	end
	local band = set.band
	if band ~= nil and not RIG_KINDS[hit.kind] and enters(set, band, from, dx, dy, dz, t0, t1) then
		return false, distance
	end
	return true, distance
end

return table.freeze(LaserRay)
