--!strict
-- HeadLooks: the named head looks (brief 85 item 5), a floor target per head for each look, built once per venue from
-- the heads' own data (CoordTypes.HeadSite: ECLIPSE's manifest, the stadium's SeoulManifest), the venue's anchors and
-- Kit.ShowCoord.Heads' values for that venue. Which looks a venue has follows from which of its values are present:
--   Room (ECLIPSE): Columns (each pool straight under its head), Crown (each pool Share of the way in toward the floor
--        centre), Spread (Share further out), Meet (every pool on anchors.dj, the floor point in front of the DJ);
--   Bowl (the stadium, every look one figure centred on anchors.centre, each head on its own bearing from the centre):
--        Rings (ring heads on the circles Rings, inner ring first; pylon heads on the circle Pylon), Spiral (Rings with
--        each ring turned SpiralTurns degrees), OneRing (ring heads on the circle One, each ring turned OneTurns
--        degrees), TightRing (the same on the circle Tight), Meet (ring heads drawn in to the circle Meet, pylon heads
--        holding Rings). Pylon heads keep their own circle in every look, each turned PylonTurn degrees a tier from the
--        middle tier (tiers by pivot height among the pylon heads, lowest first).
-- Figures are worked in plan (x, -z of the manifest frame) and every target is a floor point in the manifest frame
-- (ShowTypes.Vec3, Fixture.position's), at anchors.centre's height; a target is final (no head footprint applies).
-- A ring head's ring is its rank among the distinct HeadSite.ring values of the ring heads (any numbers ordering the
-- rings from the stage out, such as the Rings order's rank); a Bowl venue's ring count must match its Rings,
-- OneTurns and SpiralTurns.
-- API:
--   HeadLooks.build(venue, heads, anchors, values) -> Outcome<{ [HeadLookName]: HeadLook }>
--     every look the venue has, each with one target per head in heads' order; InvalidInput for no heads, a venue with
--     no values, a value out of range, a ring head without a ring or a ring count that doesn't match
--   HeadLooks.pose(look, i, fixture, previous?) -> RestPose?
--     head i's pan and tilt aimed at its target in look (Aim.aimAtWorld under the fixture's limits, so a head stays
--     inside its tilt range), the branch and 2 pi wrap nearest previous (the fixture's rest, else straight down, when
--     nil); a target straight under the head keeps previous' pan. Pass the pose the head moves from, so a move turns
--     the short way and a straight-down end makes no pan. nil when the target is out of the head's reach
--   HeadLooks.ends(from, to, i, fixture, previous?) -> (RestPose?, RestPose?)
--     head i's two ends of a move between looks: from posed near previous, to near that, then from again near to, so
--     the pan turns the short way and a straight-down end takes the other end's pan; nil for an end out of reach
--   HeadLooks.tiltPastDownNeeded(from, to, heads) -> number
--     radians past straight down the heads' tilt must reach for a move between looks from and to with no pan flip:
--     over the heads whose two pools lie either side of straight down (plan offsets from the pivot pointing apart),
--     the larger of each head's two pools' angles from straight down, so either pan branch fits (HeadLooks.ends takes
--     the shortest travel, which may hold either pool past down); 0 when no pool crosses. A venue's tilt limit is at
--     least this deep, over every crossing move its patterns make, for each to stay a short tilt
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_heads.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.HeadLooks. Mirror of studio/club/client/Show/Coord/HeadLooks.luau.
local Aim = require("../Aim")
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type HeadLook = CoordTypes.HeadLook
type HeadSite = CoordTypes.HeadSite
type Vec3 = ShowTypes.Vec3
type LookName = CoordNames.HeadLookName
type Looks = { [LookName]: HeadLook }

-- Kit.ShowCoord.Heads[venue id]: a room's looks
export type RoomValues = { Share: number }
-- a bowl's looks: radii in studs, turns in degrees (plan, counter-clockwise), lists by ring from the stage out
export type BowlValues = {
	Rings: { number },
	Pylon: number,
	PylonTurn: number,
	One: number,
	OneTurns: { number },
	Tight: number,
	SpiralTurns: { number },
	Meet: number,
}
export type VenueValues = { Room: RoomValues?, Bowl: BowlValues? }
-- Kit.ShowCoord.Heads: by venue id (a Kit.ShowVenues entry's Id)
export type Values = { [string]: VenueValues }

local LOOK = CoordNames.HeadLook
local REASON = ShowNames.Reason
local DOWN: ShowTypes.RestPose = table.freeze({ pan = 0, tilt = -math.pi / 2 })

local HeadLooks = {}

local function finite(x: number): boolean
	return x == x and math.abs(x) < math.huge
end

local function positive(x: number): boolean
	return finite(x) and x > 0
end

local function allPass(list: { number }, test: (number) -> boolean): boolean
	for _, x in list do
		if not test(x) then
			return false
		end
	end
	return true
end

local function invalid(): Outcome<Looks>
	return { ok = false, reason = REASON.InvalidInput }
end

-- a floor point at the centre's height from plan coordinates (px, py): manifest x = px, z = -py
local function floorAt(anchors: CoordTypes.Anchors, px: number, py: number): Vec3
	return { x = px, y = anchors.centre.y, z = -py }
end

-- the room: each pool at the centre plus scale times the head's plan offset from it
local function roomLook(name: LookName, heads: { HeadSite }, anchors: CoordTypes.Anchors, scale: number): HeadLook
	local c = anchors.centre
	local targets: { Vec3 } = {}
	for i, h in heads do
		targets[i] = { x = c.x + scale * (h.pivot.x - c.x), y = c.y, z = c.z + scale * (h.pivot.z - c.z) }
	end
	return { name = name, targets = targets }
end

local function roomLooks(heads: { HeadSite }, anchors: CoordTypes.Anchors, v: RoomValues): Outcome<Looks>
	if not (positive(v.Share) and v.Share < 1) then
		return invalid()
	end
	local meet: { Vec3 } = {}
	for i in heads do
		meet[i] = floorAt(anchors, anchors.dj.x, -anchors.dj.z)
	end
	local looks: Looks = {
		[LOOK.Columns] = roomLook(LOOK.Columns, heads, anchors, 1),
		[LOOK.Crown] = roomLook(LOOK.Crown, heads, anchors, 1 - v.Share),
		[LOOK.Spread] = roomLook(LOOK.Spread, heads, anchors, 1 + v.Share),
		[LOOK.Meet] = { name = LOOK.Meet, targets = meet },
	}
	return { ok = true, value = looks }
end

-- the sorted distinct values of list
local function distinct(list: { number }): { number }
	local seen: { [number]: boolean } = {}
	local out: { number } = {}
	for _, x in list do
		if not seen[x] then
			seen[x] = true
			table.insert(out, x)
		end
	end
	table.sort(out)
	return out
end

-- one head's place in the bowl: its plan bearing from the centre (degrees), and its ring (1-based) or pylon turn
type Place = { bearing: number, ring: number?, turn: number }

-- every head's place; nil when a ring head has no ring or the ring count doesn't match the values
local function places(heads: { HeadSite }, anchors: CoordTypes.Anchors, v: BowlValues): { Place }?
	local rings, heights = {}, {}
	for _, h in heads do
		if h.pylon == true then
			table.insert(heights, h.pivot.y)
		elseif h.ring == nil then
			return nil
		else
			table.insert(rings, h.ring)
		end
	end
	local ringRank, tiers = distinct(rings), distinct(heights)
	local n = #v.Rings
	if #ringRank ~= n or #v.OneTurns ~= n or #v.SpiralTurns ~= n then
		return nil
	end
	local middle = (#tiers + 1) / 2
	local c = anchors.centre
	local out: { Place } = {}
	for i, h in heads do
		local bearing = math.deg(math.atan2(-(h.pivot.z - c.z), h.pivot.x - c.x))
		local ring = h.ring
		if h.pylon == true then
			local tier = table.find(tiers, h.pivot.y) :: number
			out[i] = { bearing = bearing, turn = v.PylonTurn * (tier - middle) }
		elseif ring ~= nil then
			out[i] = { bearing = bearing, ring = table.find(ringRank, ring), turn = 0 }
		end
	end
	return out
end

-- a bowl look: each ring head on radius(ring) turned turn(ring) degrees; each pylon head on its own circle
local function bowlLook(
	name: LookName,
	at: { Place },
	anchors: CoordTypes.Anchors,
	v: BowlValues,
	radius: (number) -> number,
	turn: (number) -> number
): HeadLook
	local c = anchors.centre
	local cx, cy = c.x, -c.z
	local targets: { Vec3 } = {}
	for i, p in at do
		local ring = p.ring
		local r = if ring ~= nil then radius(ring) else v.Pylon
		local b = math.rad(p.bearing + (if ring ~= nil then turn(ring) else p.turn))
		targets[i] = floorAt(anchors, cx + r * math.cos(b), cy + r * math.sin(b))
	end
	return { name = name, targets = targets }
end

local function bowlValid(v: BowlValues): boolean
	return allPass(v.Rings, positive)
		and positive(v.Pylon)
		and positive(v.One)
		and positive(v.Tight)
		and positive(v.Meet)
		and finite(v.PylonTurn)
		and allPass(v.OneTurns, finite)
		and allPass(v.SpiralTurns, finite)
end

local function bowlLooks(heads: { HeadSite }, anchors: CoordTypes.Anchors, v: BowlValues): Outcome<Looks>
	local at = if bowlValid(v) then places(heads, anchors, v) else nil
	if at == nil then
		return invalid()
	end
	local function none(_: number): number
		return 0
	end
	local function rings(j: number): number
		return v.Rings[j]
	end
	local function spiral(j: number): number
		return v.SpiralTurns[j]
	end
	local function oneTurn(j: number): number
		return v.OneTurns[j]
	end
	local function one(_: number): number
		return v.One
	end
	local function tight(_: number): number
		return v.Tight
	end
	local function meet(_: number): number
		return v.Meet
	end
	local looks: Looks = {
		[LOOK.Rings] = bowlLook(LOOK.Rings, at, anchors, v, rings, none),
		[LOOK.Spiral] = bowlLook(LOOK.Spiral, at, anchors, v, rings, spiral),
		[LOOK.OneRing] = bowlLook(LOOK.OneRing, at, anchors, v, one, oneTurn),
		[LOOK.TightRing] = bowlLook(LOOK.TightRing, at, anchors, v, tight, oneTurn),
		[LOOK.Meet] = bowlLook(LOOK.Meet, at, anchors, v, meet, none),
	}
	return { ok = true, value = looks }
end

function HeadLooks.build(
	venue: string,
	heads: { HeadSite },
	anchors: CoordTypes.Anchors,
	values: Values
): Outcome<{ [CoordNames.HeadLookName]: HeadLook }>
	local v = values[venue]
	if #heads == 0 or v == nil then
		return invalid()
	end
	if v.Room ~= nil then
		return roomLooks(heads, anchors, v.Room)
	end
	if v.Bowl ~= nil then
		return bowlLooks(heads, anchors, v.Bowl)
	end
	return invalid()
end

function HeadLooks.pose(
	look: HeadLook,
	i: number,
	fixture: ShowTypes.Fixture,
	previous: ShowTypes.RestPose?
): ShowTypes.RestPose?
	local target = look.targets[i]
	if target == nil then
		return nil
	end
	local from = if previous ~= nil then previous elseif fixture.rest ~= nil then fixture.rest else DOWN
	local aimed = Aim.aimAtWorld(fixture, target, from)
	return if aimed.ok then aimed.value else nil
end

function HeadLooks.ends(
	from: HeadLook,
	to: HeadLook,
	i: number,
	fixture: ShowTypes.Fixture,
	previous: ShowTypes.RestPose?
): (ShowTypes.RestPose?, ShowTypes.RestPose?)
	local start = HeadLooks.pose(from, i, fixture, previous)
	local finish = HeadLooks.pose(to, i, fixture, start)
	if start == nil or finish == nil then
		return start, finish
	end
	return HeadLooks.pose(from, i, fixture, finish), finish
end

function HeadLooks.tiltPastDownNeeded(from: HeadLook, to: HeadLook, heads: { HeadSite }): number
	local deepest = 0
	for i, h in heads do
		local a, b = from.targets[i], to.targets[i]
		local p = h.pivot
		local ax, az, bx, bz = a.x - p.x, a.z - p.z, b.x - p.x, b.z - p.z
		if ax * bx + az * bz < 0 then
			local angleA = math.atan2(math.sqrt(ax * ax + az * az), p.y - a.y)
			local angleB = math.atan2(math.sqrt(bx * bx + bz * bz), p.y - b.y)
			deepest = math.max(deepest, angleA, angleB)
		end
	end
	return deepest
end

return table.freeze(HeadLooks)
