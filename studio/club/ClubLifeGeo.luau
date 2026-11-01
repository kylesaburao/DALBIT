--!strict
-- The club's geometry in world space (ClubLife, the club's crowd), derived from Plan as Build derives it, never typed:
-- computed once when first required, then read-only. Owns no state and no instances.
--
--   ClubLifeGeo.clubMin, .clubMax          -- the club box with its vestibule (Kit.clubBox), pit floor to ceiling
--   ClubLifeGeo.vestMin, .vestMax          -- the vestibule with its walls
--   ClubLifeGeo.pitCenter, .pitRadii       -- the pit floor's centre, and its x and z half-extents (its oval's semi-axes)
--   ClubLifeGeo.zLower, .zDj               -- the lower floor's height and the DJ plinth's
--   ClubLifeGeo.djFeet, .boothFacing       -- the deck's centre (Hina's spot, Kit.ClubLife.B2B.Deck) and the way the
--                                          -- booth faces (B2B.Facing, the crowd's, as a world direction)
--   ClubLifeGeo.pitArea, .vipArea, .loungeArea -- the dancing areas, each { spots, points, key, first, near }: spots
--       -- (world points) and points (their { x, z }, for ClubLifeRules.freeSpots), key (a spot's key in Claims),
--       -- first (the spot indices taken before the rest, or nil), near (the spots a clubber takes first, or nil): the
--       -- pit (ClubSpots.spots, near the ClubberBooth share nearest the booth), the VIP floor (the dance inlay's tile
--       -- centres, VipPreferred first) and the lounge (the VIP floor's spots, no preference)
--   ClubLifeGeo.liftFront                  -- the B2B DJs' way in: the plan point in front of the lower service lift's
--                                          -- door (HouseRules.post on its north face, Kit.Npc.AisleGap out)
--   ClubLifeGeo.Route.Vestibule, .Front, .Handover -- B2B.route's points: the lounge is reached from the vestibule and
--       -- left for the DJ's front; the hand-over point (Kit.ClubLife.GuestSet.Front) is the route's last navmesh point
--   ClubLifeGeo.NorthSide, .asideWalk      -- B.Wait's north side (by the laptop), and the seconds its step back to
--                                          -- the back line takes at WalkSpeed
--   ClubLifeGeo.djSpot(p) -> Vector3       -- a plan point { x, y } on the plinth
--   ClubLifeGeo.worldDir(d) -> Vector3     -- a plan direction { dx, dy } as a world direction
--   ClubLifeGeo.planOf(v) -> (x, y)        -- a world point's plan x and y (Kit.world's axes)
--   ClubLifeGeo.flat(p) -> Vector3         -- p on the world's y = 0 plane
--   ClubLifeGeo.point(p) -> { x, z }       -- p's floor point, for ClubLifeRules
--   ClubLifeGeo.routeFeet(p) -> Vector3    -- a route point's floor: its own feet when given (a lounge spot), else the
--                                          -- plinth's for a scripted (booth) point and the lower floor's for a walked one
-- Mirror of studio/club/ClubLifeGeo.luau in the project folder.
local DalbitClub = script.Parent
local D = require(DalbitClub.ClubLifeDeps)
local N = require(DalbitClub.ClubLifeNames)
local Rules = require(DalbitClub.ClubLifeRules)

local Kit, Plan, ClubSpots, HouseRules, B2B = D.Kit, D.Plan, D.ClubSpots, D.HouseRules, D.B2B
local C = Kit.ClubLife
local B = C.B2B

export type Area = {
	spots: { Vector3 },
	points: { Rules.Point },
	key: (number) -> any,
	first: { number }?,
	near: { [number]: boolean }?,
}

local ClubLifeGeo = {}

local function point(p: Vector3): Rules.Point
	return { x = p.X, z = p.Z }
end
ClubLifeGeo.point = point

local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): (Vector3, Vector3)
	local a: Vector3, b: Vector3 = Kit.world(x0, y0, z0), Kit.world(x1, y1, z1)
	return a:Min(b), a:Max(b)
end

local function area(spots: { Vector3 }, key: (number) -> any, first: { number }?, near: { [number]: boolean }?): Area
	local points = {}
	for i, p in spots do
		points[i] = point(p)
	end
	return table.freeze({ spots = spots, points = points, key = key, first = first, near = near })
end

local zL = Plan.Z_LOWER
local dn = Plan.DANCE
local pit = ClubSpots.pit(Plan)
local zDj = zL + Plan.DJ_PLINTH
ClubLifeGeo.zLower, ClubLifeGeo.zDj = zL, zDj

ClubLifeGeo.clubMin, ClubLifeGeo.clubMax = Kit.clubBox()
local v, vw = Plan.VESTIBULE, Plan.VESTIBULE_WALL
ClubLifeGeo.vestMin, ClubLifeGeo.vestMax = box(v[1], v[2] - vw, zL, v[3] + vw, v[4] + vw, Plan.Z_LOWER_CEIL)
ClubLifeGeo.pitCenter = Kit.world(pit.x, pit.y, pit.z) :: Vector3
ClubLifeGeo.pitRadii = Vector2.new((dn[3] - dn[1]) / 2, (dn[4] - dn[2]) / 2)

local ORIGIN: Vector3 = Kit.world(0, 0, 0)
local EAST: Vector3, NORTH: Vector3 = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN

function ClubLifeGeo.djSpot(p: { number }): Vector3
	return Kit.world(p[1], p[2], zDj)
end

function ClubLifeGeo.worldDir(d: { number }): Vector3
	return Kit.world(d[1], d[2], 0) - ORIGIN
end

function ClubLifeGeo.planOf(p: Vector3): (number, number)
	local d = p - ORIGIN
	return d:Dot(EAST), d:Dot(NORTH)
end

function ClubLifeGeo.flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

function ClubLifeGeo.routeFeet(p: any): Vector3
	if p.feet ~= nil then
		return p.feet
	end
	return Kit.world(p.x, p.y, if p.walk then zL else zDj)
end

ClubLifeGeo.boothFacing = ClubLifeGeo.worldDir(B.Facing)
ClubLifeGeo.djFeet = ClubLifeGeo.djSpot(B.Deck)

ClubLifeGeo.pitArea =
	area(ClubSpots.spots(Plan, Kit.world, C), ClubSpots.key, nil, ClubSpots.nearBooth(Plan, C, C.ClubberBooth))
ClubLifeGeo.vipArea = area(ClubSpots.vipSpots(Plan, Kit.world), ClubSpots.vipKey, C.VipPreferred, nil)
ClubLifeGeo.loungeArea = area(ClubLifeGeo.vipArea.spots, ClubLifeGeo.vipArea.key, nil, nil)

local liftDoor = { Plan.SVC_DOOR_LOWER[1], Plan.CORE[4], Plan.SVC_DOOR_LOWER[2], Plan.CORE[4] }
ClubLifeGeo.liftFront = HouseRules.post(liftDoor, N.Side.North, Kit.Npc.AisleGap).at

-- B2B.route's points: the lounge is reached from the vestibule (its third) and left for the DJ's front (its fourth);
-- the hand-over point is its last navmesh point
local handover = 0
for i, p in B2B.route(ClubLifeGeo.liftFront, 1, Plan, B) do
	handover = if p.walk then i else handover
end
ClubLifeGeo.Route = table.freeze({ Vestibule = 3, Front = 4, Handover = handover })

ClubLifeGeo.NorthSide = 2
ClubLifeGeo.asideWalk = (B.Back - B.Wait[ClubLifeGeo.NorthSide][1]) / C.WalkSpeed

return table.freeze(ClubLifeGeo)
