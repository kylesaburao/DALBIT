--!strict
-- A venue's club geometry in world space (ClubLife, the club's crowd), derived from its plan as Build derives it, never
-- typed: ClubLifeGeo.new builds one read-only record per venue from the values passed in (ECLIPSE's: Plan, Kit, the
-- building frame's module and the NPC modules, ClubLifeVenues'). Owns no state and no instances; requires nothing that
-- needs the place, so the offline tests load it.
--
--   ClubLifeGeo.new(o) -> Geo     -- o: { Kit, Plan, BuildingFrame, ClubSpots, HouseRules, keys (the venue's Claims
--                                 -- keys, ClubLifeVenue.Keys) }
--   ClubLifeGeo.mappings(Kit, BuildingFrame, zL, zDj) -> (djSpot, worldDir, planOf, routeFeet)
--                                 -- a Geo's four plan-world mappings below, on the Building's frame (Kit.Building)
--                                 -- through BuildingFrame, zL the lower floor's height and zDj the plinth's
--   ClubLifeGeo.point(p) -> { x, z } -- p's floor point, for ClubLifeRules
--   ClubLifeGeo.flat(p) -> Vector3 -- p on the world's y = 0 plane
-- A Geo (its boxes and the pit's oval in the plate's terms, Plan's: a world point is taken into the plate through the
-- building frame, BuildingFrame.toPlate with Kit.Building, before it is tested against them):
--   clubMin, clubMax          -- the club box with its vestibule (Kit.clubPlate), pit floor to ceiling, as plate corners
--   vestMin, vestMax          -- the vestibule with its walls, as plate corners
--   pitPlate, pitRadii        -- the pit floor's centre as a plate point, and its plan x and y half-extents (its oval's
--                             -- semi-axes)
--   pitCenter                 -- the pit floor's centre in the world (BuildingFrame.toWorld): what dancers face and
--                             -- throw toward
--   zLower, zDj               -- the lower floor's height and the DJ plinth's
--   djFeet, boothFacing       -- the deck's centre (Hina's spot, Kit.ClubLife.B2B.Deck) and the way the booth faces
--                             -- (B2B.Facing, the crowd's, as a world direction)
--   pitArea, vipArea, loungeArea -- the dancing areas, each { spots, points, key, first, near }: spots (world points)
--       -- and points (their { x, z }, for ClubLifeRules.freeSpots), key (a spot's key in Claims: the venue's pit or
--       -- VIP key), first (the spot indices taken before the rest, or nil), near (the spots a clubber takes first, or
--       -- nil): the pit (ClubSpots.spots, near the ClubberBooth share nearest the booth), the VIP floor (the dance
--       -- inlay's tile centres, VipPreferred first) and the lounge (the VIP floor's spots, no preference); ClubSpots
--       -- places them through the building frame (BuildingFrame.toWorld)
--   liftDoor                  -- the lower service lift's door line as a plan rect { x0, y0, x1, y1 } (its width along
--                             -- the core's north face)
--   liftFront                 -- the B2B DJs' way in: the plan point in front of the lower service lift's door
--                             -- (HouseRules.post on liftDoor's north face, Kit.Npc.AisleGap out)
--   Route.Vestibule, .Front, .Handover -- route's points: the lounge is reached from the vestibule and left for the
--       -- DJ's front; the hand-over point (Kit.ClubLife.GuestSet.Front) is the route's last navmesh point
--   NorthSide, asideWalk      -- B.Wait's north side (by the laptop), and the seconds its step back to the back line
--                             -- takes at WalkSpeed
--   route(side) -> { Point }  -- the B2B route from liftFront to the waiting spot of side (B2B.route on the plan)
--   djSpot(p) -> Vector3      -- a plan point { x, y } on the plinth, in the world (BuildingFrame.toWorld)
--   worldDir(d) -> Vector3    -- a plan direction { dx, dy } as a world direction (BuildingFrame.toWorldVector)
--   planOf(v) -> (x, y)       -- a world point's plan x and y (BuildingFrame.worldToPlate): djSpot's inverse
--   routeFeet(p) -> Vector3   -- a route point's floor (B2B.Point) in the world: the plinth's for a scripted (booth)
--                             -- point and the lower floor's for a walked one
-- Mirror of studio/club/ClubLifeGeo.luau in the project folder.
local N = require("./ClubLifeNames")
local Rules = require("./ClubLifeRules")
local B2B = require("./B2B")
local Venue = require("./ClubLifeVenue")

-- the other folders' modules: each one's type from its fixed location (a type only, never run)
type Kit = typeof(require(game:GetService("ServerStorage").DalbitBuild.Kit))
type Plan = typeof(require(game:GetService("ServerStorage").DalbitBuild.Plan))
type BuildingFrame = typeof(require(game:GetService("ServerStorage").DalbitBuild.BuildingFrame))
type ClubSpots = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.ClubSpots))
type HouseRules = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.HouseRules))

export type Area = {
	spots: { Vector3 },
	points: { Rules.Point },
	key: (number) -> string,
	first: { number }?,
	near: { [number]: boolean }?,
}
export type Opts = {
	Kit: Kit,
	Plan: Plan,
	BuildingFrame: BuildingFrame,
	ClubSpots: ClubSpots,
	HouseRules: HouseRules,
	keys: Venue.Keys,
}
-- a plate box's corner or a plate point: plan x, y and z (Kit.clubPlate's)
export type Corner = { X: number, Y: number, Z: number }
export type Geo = {
	clubMin: Corner,
	clubMax: Corner,
	vestMin: Corner,
	vestMax: Corner,
	pitPlate: Corner,
	pitRadii: Vector2,
	pitCenter: Vector3,
	zLower: number,
	zDj: number,
	djFeet: Vector3,
	boothFacing: Vector3,
	pitArea: Area,
	vipArea: Area,
	loungeArea: Area,
	liftDoor: { number },
	liftFront: { number },
	Route: { Vestibule: number, Front: number, Handover: number },
	NorthSide: number,
	asideWalk: number,
	route: (side: number) -> { B2B.Point },
	djSpot: (p: { number }) -> Vector3,
	worldDir: (d: { number }) -> Vector3,
	planOf: (p: Vector3) -> (number, number),
	routeFeet: (p: B2B.Point) -> Vector3,
}

-- the mappings' shapes: a plan point or direction to the world, a world point to the plan, a route point's floor
type ToWorld = (p: { number }) -> Vector3
type ToPlan = (p: Vector3) -> (number, number)
type ToFeet = (p: B2B.Point) -> Vector3

local ClubLifeGeo = {}

local function point(p: Vector3): Rules.Point
	return { x = p.X, z = p.Z }
end
ClubLifeGeo.point = point

function ClubLifeGeo.flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

local function area(spots: { Vector3 }, key: (number) -> string, first: { number }?, near: { [number]: boolean }?): Area
	local points = {}
	for i, p in spots do
		points[i] = point(p)
	end
	return table.freeze({ spots = spots, points = points, key = key, first = first, near = near })
end

-- the plan-to-world mappings on the Building's frame, and the plinth's and floor's heights
function ClubLifeGeo.mappings(
	Kit: Kit,
	BuildingFrame: BuildingFrame,
	zL: number,
	zDj: number
): (ToWorld, ToWorld, ToPlan, ToFeet)
	local frame = Kit.Building
	local function djSpot(p: { number }): Vector3
		return BuildingFrame.toWorld(frame, p[1], p[2], zDj)
	end
	local function worldDir(d: { number }): Vector3
		return BuildingFrame.toWorldVector(frame, d[1], d[2], 0)
	end
	local function planOf(p: Vector3): (number, number)
		local x, y = BuildingFrame.worldToPlate(frame, p.X, p.Y, p.Z)
		return x, y
	end
	local function routeFeet(p: B2B.Point): Vector3
		return BuildingFrame.toWorld(frame, p.x, p.y, if p.walk then zL else zDj)
	end
	return djSpot, worldDir, planOf, routeFeet
end

-- the plate box between two plate points as its min and max corners
local function corners(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): (Corner, Corner)
	local lo = { X = math.min(x0, x1), Y = math.min(y0, y1), Z = math.min(z0, z1) }
	local hi = { X = math.max(x0, x1), Y = math.max(y0, y1), Z = math.max(z0, z1) }
	return table.freeze(lo), table.freeze(hi)
end

-- the B2B route's points: the lounge is reached from the vestibule (its third) and left for the DJ's front (its
-- fourth); the hand-over point is its last navmesh point
local function routePoints(route: (number) -> { B2B.Point }): { Vestibule: number, Front: number, Handover: number }
	local handover = 0
	for i, p in route(1) do
		handover = if p.walk then i else handover
	end
	return table.freeze({ Vestibule = 3, Front = 4, Handover = handover })
end

function ClubLifeGeo.new(o: Opts): Geo
	local Kit, Plan, ClubSpots = o.Kit, o.Plan, o.ClubSpots
	local C = Kit.ClubLife
	local B = C.B2B
	local zL = Plan.Z_LOWER
	local dn = Plan.DANCE
	local pit = ClubSpots.pit(Plan)
	local zDj = zL + Plan.DJ_PLINTH
	local clubMin, clubMax = Kit.clubPlate()
	local v, vw = Plan.VESTIBULE, Plan.VESTIBULE_WALL
	local vestMin, vestMax = corners(v[1], v[2] - vw, zL, v[3] + vw, v[4] + vw, Plan.Z_LOWER_CEIL)
	local djSpot, worldDir, planOf, routeFeet = ClubLifeGeo.mappings(Kit, o.BuildingFrame, zL, zDj)
	local frame, BuildingFrame = Kit.Building, o.BuildingFrame
	local function world(x: number, y: number, z: number): Vector3
		return BuildingFrame.toWorld(frame, x, y, z)
	end
	local liftDoor = { Plan.SVC_DOOR_LOWER[1], Plan.CORE[4], Plan.SVC_DOOR_LOWER[2], Plan.CORE[4] }
	local liftFront = o.HouseRules.post(liftDoor, N.Side.North, Kit.Npc.AisleGap).at
	local function route(side: number): { B2B.Point }
		return B2B.route(liftFront, side, Plan, B)
	end
	local pitArea = area(ClubSpots.spots(Plan, world, C), o.keys.pit, nil, ClubSpots.nearBooth(Plan, C, C.ClubberBooth))
	local vipArea = area(ClubSpots.vipSpots(Plan, world), o.keys.vip, C.VipPreferred, nil)
	local northSide = 2
	local geo: Geo = {
		clubMin = clubMin,
		clubMax = clubMax,
		vestMin = vestMin,
		vestMax = vestMax,
		pitPlate = table.freeze({ X = pit.x, Y = pit.y, Z = pit.z }),
		pitRadii = Vector2.new((dn[3] - dn[1]) / 2, (dn[4] - dn[2]) / 2),
		pitCenter = world(pit.x, pit.y, pit.z),
		zLower = zL,
		zDj = zDj,
		djFeet = djSpot(B.Deck),
		boothFacing = worldDir(B.Facing),
		pitArea = pitArea,
		vipArea = vipArea,
		loungeArea = area(vipArea.spots, vipArea.key, nil, nil),
		liftDoor = table.freeze(liftDoor),
		liftFront = liftFront,
		Route = routePoints(route),
		NorthSide = northSide,
		asideWalk = (B.Back - B.Wait[northSide][1]) / C.WalkSpeed,
		route = route,
		djSpot = djSpot,
		worldDir = worldDir,
		planOf = planOf,
		routeFeet = routeFeet,
	}
	return table.freeze(geo)
end

return table.freeze(ClubLifeGeo)
