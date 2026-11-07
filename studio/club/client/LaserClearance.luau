--!strict
-- The laser clearance check (brief 51 items 46, 63 and 69): every beam, from its emitter to its intended end, clear of
-- the venue's built obstacles, over the crowd at the venue's clearance, and (ECLIPSE) out of the overhead rig's band.
-- Pure Luau, no Roblox API, no Kit and no plan: a venue's obstacles, crowd zones and band come in as shapes
-- (the offline StadiumClearance and EclipseClearance in studio/club/tests/show build them from the plan data, and the
-- runtime LaserHeadroom tests a ray's first hit against the client plan's Anchors.Stands). It syncs to
-- ReplicatedStorage with the club's client modules, so client code may require it; it needs only RigTypes. Exact
-- primitives, no raycasts:
--   - a slab: the prism between z0 and z1 over the region between two concentric axis-aligned ellipses (an annulus
--     where each ellipse is a circle, a solid elliptic cylinder where the inner semi-axes are 0);
--   - a box: an oriented box, its centre, three unit axes and the half extents along them;
--   - a room: an axis-aligned box whose inside is clear, so a beam is stopped where it leaves it (walls, floor and
--     ceiling);
--   - a zone under a clearance (under, slabUnder): an axis-aligned box or a slab whose top face is open, so a point at
--     exactly its top is outside it: a beam level at the top, or one only touching it, is clear, and one any amount
--     below it is not. Every other face is closed, as in the other primitives.
-- Frames: every point is in the venue's plan frame, studs, z up (RigTypes' frames).
--
-- API:
--   LaserClearance.slab(cx, cy, inX, inY, outX, outY, z0, z1) -> Shape
--   LaserClearance.box(centre, u, v, w, half) -> Shape       -- u, v, w unit and square to each other; half a Point of
--                                                            -- the half extents along u, v and w
--   LaserClearance.aabb(lo, hi) -> Shape                     -- an axis-aligned box from its least to greatest corner
--   LaserClearance.under(lo, hi) -> Shape                    -- aabb with its top face (z = hi.z) open
--   LaserClearance.slabUnder(cx, cy, inX, inY, outX, outY, z0, z1) -> Shape -- slab with its top face (z = z1) open
--   LaserClearance.member(a, b, width, height) -> Shape      -- a straight member from a to b, width across it level
--                                                            -- and height across it upright (a vertical member's
--                                                            -- width runs along x)
--   LaserClearance.post(x, y, r, z0, z1) -> Shape            -- an upright cylinder of radius r about (x, y)
--   LaserClearance.room(lo, hi) -> Shape
--   LaserClearance.check(venue, segments) -> { Finding }     -- the one entry the engine's suite calls per track, with
--                                                            -- every beam of every shape
--   Shape.hit(a, b) -> number?                               -- the first t in 0..1 where a + t (b - a) is inside the
--                                                            -- shape (for a room: outside it; for an open top face,
--                                                            -- where the beam crosses down through it); nil, never
-- A Venue is { groups, crowd, band? }:
--   groups    -- { Group }: each { bounds?, obstacles }, its obstacles skipped for a beam that misses bounds (a shape
--             -- round all of them, their lowest included; nil: always checked). An Obstacle is id (its plan id), kind
--             -- (a Kind), shape at its built place, and lowest (the space it sweeps through as it moves, the stadium
--             -- ring rig over its ripple; nil for what stays still)
--   crowd     -- { Zone }: the volumes over the crowd's floor below the clearance (Rig.Clearance.OverFloor), each
--             -- built with under or slabUnder, so a beam at exactly the clearance is clear ("at or above" it)
--   band      -- Zone?: the overhead rig's band, above Rig.Clearance.Under (ECLIPSE's; nil in the stadium)
-- A Segment is { emitter (its Emitter id), from, to (its intended end), ends (an End) }.
-- check reports, in the segments' order and along each beam from its emitter, one Finding per obstacle or zone met:
--   Rule.Blocked       -- an obstacle at its built place stops the beam before its intended end
--   Rule.BlockedLowest -- only the space the obstacle sweeps through (the ring rig at the ripple's lowest) stops it
--   Rule.Crowd         -- the beam passes over the crowd's floor below the clearance
--   Rule.RigBand       -- the beam rises into the overhead rig's band, and its end isn't End.Rig
--   Rule.Short         -- the beam is no longer than MOUNT_SLACK and END_SLACK together, so nothing of it is checked
-- Each Finding is { emitter, segment (its index in segments), rule, id (the obstacle's or zone's), kind (a Kind),
-- t (0..1 along the beam), at (the point) }.
-- End: Open (the beam ends in the air or on a surface: nothing may stop it before, and it stays out of the band) and
-- Rig (it ends on the overhead rig: the band rule doesn't apply).
-- Allocation: check builds its findings, and per segment its trimmed ends and a list it sorts; a shape's hit allocates
-- nothing. State: none. Test:
-- studio/club/tests/show/laser_clearance.luau.
local RigTypes = require("./RigTypes")

type Point = RigTypes.Point
export type Hit = (a: Point, b: Point) -> number?
export type Shape = { hit: Hit }
export type Obstacle = { id: string, kind: string, shape: Shape, lowest: Shape? }
export type Zone = { id: string, kind: string, shape: Shape }
export type Group = { bounds: Shape?, obstacles: { Obstacle } }
export type Venue = { groups: { Group }, crowd: { Zone }, band: Zone? }
export type Segment = { emitter: string, from: Point, to: Point, ends: string }
export type Finding = {
	emitter: string,
	segment: number,
	rule: string,
	id: string,
	kind: string,
	t: number,
	at: Point,
}

local LaserClearance = {}

LaserClearance.Kind = table.freeze({
	Ring = "Ring",
	Member = "Member",
	Pylon = "Pylon",
	Portal = "Portal",
	Stage = "Stage",
	Stands = "Stands",
	FloorBox = "FloorBox",
	Halo = "Halo",
	Corona = "Corona",
	Fixture = "Fixture",
	Cable = "Cable",
	Array = "Array",
	Column = "Column",
	Room = "Room",
	Crowd = "Crowd",
	RigBand = "RigBand",
	Beam = "Beam",
})
LaserClearance.Rule = table.freeze({
	Blocked = "Blocked",
	BlockedLowest = "BlockedLowest",
	Crowd = "Crowd",
	RigBand = "RigBand",
	Short = "Short",
})
LaserClearance.End = table.freeze({ Open = "Open", Rig = "Rig" })

local KIND, RULE, END = LaserClearance.Kind, LaserClearance.Rule, LaserClearance.End

-- studs from its emitter a beam is checked from: a lens sits in its own housing and on its mount, which the plan's
-- obstacles hold (a tower laser on its pylon's column, a ring laser on its ring), so the beam's first half stud is its
-- fixture's own
LaserClearance.MOUNT_SLACK = 0.5
-- studs short of its end a beam is checked to: an end on a surface (a wall, a halo band, the stands) touches it, and
-- the plan's positions are rounded to thousandths of a stud
LaserClearance.END_SLACK = 0.01
-- below this a direction's component is taken as none: a beam's level run, an upright member (studs, and studs per
-- unit t; the plan's values are rounded to thousandths)
local FLAT = 1e-9

local function sub(a: Point, b: Point): Point
	return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }
end

local function dot(a: Point, b: Point): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end

local function along(a: Point, d: Point, t: number): Point
	return { x = a.x + d.x * t, y = a.y + d.y * t, z = a.z + d.z * t }
end

-- the interval of t in lo..hi where p + t d lies in [s0, s1] (one axis's slab test); nil when empty. With isOpenTop
-- the face s1 is open: a level run at s1 is outside, and onlyTop rejects an interval that is the face's point alone
local function slabInterval(
	p: number,
	d: number,
	s0: number,
	s1: number,
	lo: number,
	hi: number,
	isOpenTop: boolean?
): (number?, number?)
	if math.abs(d) < FLAT then
		if p < s0 or p > s1 or (isOpenTop == true and p == s1) then
			return nil, nil
		end
		return lo, hi
	end
	local t0, t1 = (s0 - p) / d, (s1 - p) / d
	if t0 > t1 then
		t0, t1 = t1, t0
	end
	local a, b = math.max(lo, t0), math.min(hi, t1)
	if a > b then
		return nil, nil
	end
	return a, b
end

-- the t where a beam meets an open top face s1 (the same expression slabInterval bounds it with, so the two compare
-- exactly); nil when the face is closed or the run level (slabInterval holds that case)
local function topFace(p: number, d: number, s1: number, isOpenTop: boolean): number?
	if not isOpenTop or math.abs(d) < FLAT then
		return nil
	end
	return (s1 - p) / d
end

-- whether t0..t1 is only the open top face's point, which is outside the shape
local function onlyTop(t0: number, t1: number, top: number?): boolean
	return top ~= nil and t0 == t1 and t0 == top
end

-- the closed interval of t where (x + t dx, y + t dy) lies inside the ellipse of semi-axes rx, ry about the origin;
-- nil when it never does
local function ellipseInterval(x: number, y: number, dx: number, dy: number, rx: number, ry: number): (number?, number?)
	local px, py, qx, qy = x / rx, y / ry, dx / rx, dy / ry
	local qa, qb, qc = qx * qx + qy * qy, 2 * (px * qx + py * qy), px * px + py * py - 1
	if qa < FLAT then
		if qc > 0 then
			return nil, nil
		end
		return -math.huge, math.huge
	end
	local disc = qb * qb - 4 * qa * qc
	if disc < 0 then
		return nil, nil
	end
	local root = math.sqrt(disc)
	return (-qb - root) / (2 * qa), (-qb + root) / (2 * qa)
end

-- a slab, its top face open where isOpenTop
local function makeSlab(
	cx: number,
	cy: number,
	inX: number,
	inY: number,
	outX: number,
	outY: number,
	z0: number,
	z1: number,
	isOpenTop: boolean
): Shape
	local function hit(a: Point, b: Point): number?
		local dz = b.z - a.z
		local lo, hi = slabInterval(a.z, dz, z0, z1, 0, 1, isOpenTop)
		if lo == nil or hi == nil then
			return nil
		end
		local top = topFace(a.z, dz, z1, isOpenTop)
		local x, y, dx, dy = a.x - cx, a.y - cy, b.x - a.x, b.y - a.y
		local o0, o1 = ellipseInterval(x, y, dx, dy, outX, outY)
		if o0 == nil or o1 == nil then
			return nil
		end
		local p0, p1 = math.max(lo, o0), math.min(hi, o1)
		if p0 > p1 or onlyTop(p0, p1, top) then
			return nil
		end
		if inX <= 0 or inY <= 0 then
			return p0
		end
		-- inside the inner ellipse is open: the first t of p0..p1 outside it
		local i0, i1 = ellipseInterval(x, y, dx, dy, inX, inY)
		if i0 == nil or i1 == nil or p0 <= i0 or p0 >= i1 then
			return p0
		end
		if i1 <= p1 and not onlyTop(i1, p1, top) then
			return i1
		end
		return nil
	end
	return { hit = hit }
end

function LaserClearance.slab(
	cx: number,
	cy: number,
	inX: number,
	inY: number,
	outX: number,
	outY: number,
	z0: number,
	z1: number
): Shape
	return makeSlab(cx, cy, inX, inY, outX, outY, z0, z1, false)
end

function LaserClearance.slabUnder(
	cx: number,
	cy: number,
	inX: number,
	inY: number,
	outX: number,
	outY: number,
	z0: number,
	z1: number
): Shape
	return makeSlab(cx, cy, inX, inY, outX, outY, z0, z1, true)
end

function LaserClearance.box(centre: Point, u: Point, v: Point, w: Point, half: Point): Shape
	local function hit(a: Point, b: Point): number?
		-- scalar, so a check over thousands of boxes allocates nothing
		local px, py, pz = a.x - centre.x, a.y - centre.y, a.z - centre.z
		local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
		local lo, hi =
			slabInterval(px * u.x + py * u.y + pz * u.z, dx * u.x + dy * u.y + dz * u.z, -half.x, half.x, 0, 1)
		if lo == nil or hi == nil then
			return nil
		end
		lo, hi = slabInterval(px * v.x + py * v.y + pz * v.z, dx * v.x + dy * v.y + dz * v.z, -half.y, half.y, lo, hi)
		if lo == nil or hi == nil then
			return nil
		end
		lo, hi = slabInterval(px * w.x + py * w.y + pz * w.z, dx * w.x + dy * w.y + dz * w.z, -half.z, half.z, lo, hi)
		return lo
	end
	return { hit = hit }
end

local X_AXIS: Point = table.freeze({ x = 1, y = 0, z = 0 })
local Y_AXIS: Point = table.freeze({ x = 0, y = 1, z = 0 })
local Z_AXIS: Point = table.freeze({ x = 0, y = 0, z = 1 })

function LaserClearance.aabb(lo: Point, hi: Point): Shape
	local centre = { x = (lo.x + hi.x) / 2, y = (lo.y + hi.y) / 2, z = (lo.z + hi.z) / 2 }
	local half = { x = (hi.x - lo.x) / 2, y = (hi.y - lo.y) / 2, z = (hi.z - lo.z) / 2 }
	return LaserClearance.box(centre, X_AXIS, Y_AXIS, Z_AXIS, half)
end

function LaserClearance.under(lo: Point, hi: Point): Shape
	local function hit(a: Point, b: Point): number?
		local dz = b.z - a.z
		local t0, t1 = slabInterval(a.x, b.x - a.x, lo.x, hi.x, 0, 1)
		if t0 ~= nil and t1 ~= nil then
			t0, t1 = slabInterval(a.y, b.y - a.y, lo.y, hi.y, t0, t1)
		end
		if t0 ~= nil and t1 ~= nil then
			t0, t1 = slabInterval(a.z, dz, lo.z, hi.z, t0, t1, true)
		end
		if t0 == nil or t1 == nil or onlyTop(t0, t1, topFace(a.z, dz, hi.z, true)) then
			return nil
		end
		return t0
	end
	return { hit = hit }
end

function LaserClearance.member(a: Point, b: Point, width: number, height: number): Shape
	local d = sub(b, a)
	local len = math.sqrt(dot(d, d))
	local u = { x = d.x / len, y = d.y / len, z = d.z / len }
	local level = math.sqrt(u.x * u.x + u.y * u.y)
	local v: Point, w: Point
	if level < FLAT then
		-- upright: its width along x, its height along y
		v, w = X_AXIS, Y_AXIS
	else
		-- level across it, then square to both (upward)
		v = { x = -u.y / level, y = u.x / level, z = 0 }
		w = { x = u.y * v.z - u.z * v.y, y = u.z * v.x - u.x * v.z, z = u.x * v.y - u.y * v.x }
	end
	local centre = along(a, d, 0.5)
	return LaserClearance.box(centre, u, v, w, { x = len / 2, y = width / 2, z = height / 2 })
end

function LaserClearance.post(x: number, y: number, r: number, z0: number, z1: number): Shape
	return LaserClearance.slab(x, y, 0, 0, r, r, z0, z1)
end

function LaserClearance.room(lo: Point, hi: Point): Shape
	local function hit(a: Point, b: Point): number?
		local t0, t1 = slabInterval(a.x, b.x - a.x, lo.x, hi.x, 0, 1)
		if t0 ~= nil and t1 ~= nil then
			t0, t1 = slabInterval(a.y, b.y - a.y, lo.y, hi.y, t0, t1)
		end
		if t0 ~= nil and t1 ~= nil then
			t0, t1 = slabInterval(a.z, b.z - a.z, lo.z, hi.z, t0, t1)
		end
		if t0 == nil or t1 == nil or t0 > 0 then
			return 0 -- the beam starts outside the room
		end
		if t1 < 1 then
			return t1
		end
		return nil
	end
	return { hit = hit }
end

local function finding(seg: Segment, index: number, rule: string, id: string, kind: string, t: number): Finding
	return {
		emitter = seg.emitter,
		segment = index,
		rule = rule,
		id = id,
		kind = kind,
		t = t,
		at = along(seg.from, sub(seg.to, seg.from), t),
	}
end

-- one segment's findings, appended to out: its checked stretch is a..b, from t s along it, scale its length in t
local function checkOne(venue: Venue, seg: Segment, index: number, out: { Finding })
	local d = sub(seg.to, seg.from)
	local len = math.sqrt(dot(d, d))
	if len <= LaserClearance.MOUNT_SLACK + LaserClearance.END_SLACK then
		table.insert(out, finding(seg, index, RULE.Short, seg.emitter, KIND.Beam, 0))
		return
	end
	local s, e = LaserClearance.MOUNT_SLACK / len, LaserClearance.END_SLACK / len
	local a, b, scale = along(seg.from, d, s), along(seg.from, d, 1 - e), 1 - s - e
	local found: { Finding } = {}
	local function meet(rule: string, id: string, kind: string, shape: Shape): boolean
		local t = shape.hit(a, b)
		if t == nil then
			return false
		end
		table.insert(found, finding(seg, index, rule, id, kind, s + t * scale))
		return true
	end
	for _, group in venue.groups do
		local bounds = group.bounds
		if bounds == nil or bounds.hit(a, b) ~= nil then
			for _, ob in group.obstacles do
				if not meet(RULE.Blocked, ob.id, ob.kind, ob.shape) and ob.lowest ~= nil then
					meet(RULE.BlockedLowest, ob.id, ob.kind, ob.lowest)
				end
			end
		end
	end
	for _, zone in venue.crowd do
		meet(RULE.Crowd, zone.id, zone.kind, zone.shape)
	end
	local band = venue.band
	if band ~= nil and seg.ends ~= END.Rig then
		meet(RULE.RigBand, band.id, band.kind, band.shape)
	end
	table.sort(found, function(p: Finding, q: Finding): boolean
		return p.t < q.t
	end)
	table.move(found, 1, #found, #out + 1, out)
end

function LaserClearance.check(venue: Venue, segments: { Segment }): { Finding }
	local out: { Finding } = {}
	for i, seg in segments do
		checkOne(venue, seg, i, out)
	end
	return out
end

return table.freeze(LaserClearance)
