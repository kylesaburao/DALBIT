--!strict
-- The profile's areas (phase 6c1; docs/detail-notes/6c-design.md decision 18, VISIT): which of Kit.Profile.VisitAreas a
-- world point is in. Pure Luau on plain values, no Roblox API: `boxes` derives every area's box from the plans' values
-- (passed in), `areaOf` names the area of a point. Used by the profile server's area test (each player's root each
-- Kit.Profile.AreaTick) and the weather sounds' places (DalbitSound's WeatherSound and WeatherPlace), and driven by the
-- offline tests (studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau).
--
-- The areas, each a box, tried in this order so the first that holds the point names it (a point on a shared face
-- belongs to the earlier). A framed box (its frame set) holds its corners in that frame's plate terms (X plan x, Y plan
-- y, Z plan z) and is tested against the point taken into the frame (BuildingFrame.worldToPlate); a box with no frame
-- is a world box on the site:
--   Eclipse    Kit.clubPlate(): ECLIPSE with its vestibule (the building frame)
--   Umbra      Kit.umbraPlate(): UMBRA, its bookcase door from HWA and the partition's doorway from ECLIPSE included
--              (the building frame)
--   Terrace    the wind portal (plan x INT_X to PORTAL_X1, the whole plate north to south) on the main floor (the
--              building frame)
--   HwaMain    the rest of the main floor plate and its volume, from the main floor (Z_MAIN) to the deck top (the
--              building frame)
--   HwaLower   the rest of the lower floor, from the dance pit's floor (Z_LOWER - PIT_DEPTH) to the main floor (the
--              building frame)
--   SkyGarden  SKY GATE's park: the park page's BOX on its FRAME (SkyGateParkPlan, the park's own turned frame); no box
--              when the caller has no page
--   Stadium    the Seoul stadium's venue zone (SeoulShowPlan.Production.Spots.Zone, the box VenueAt reads: plan x = X,
--              plan y = -Z, plan z = Y - Root.z), tried before the street it stands on
--   Street     everything under Moonlight's deck (its bottom Z_DECK_BOT as a world height on the building frame) down to
--              the fall height (ContextPlan.FALL_Z): the ground district and SKY GATE's park's open air are the places
--              there a player can be (the lifts are teleport rides)
--
--   ProfileAreas.boxes(from: From) -> { Box }   from: frame (the building frame, Kit.Building), world (Kit.world),
--                                         club and umbra ({ min, max }: Kit.clubPlate() and Kit.umbraPlate()), Plan,
--                                         ContextPlan, SeoulShowPlan and park (the park page, or nil without one)
--   ProfileAreas.areaOf(p, boxes) -> string?  the area of world point p (X, Y, Z), or nil outside every box; p is
--                                         taken into each box's frame once per frame
-- Types: Point, Box, Park (the part of the park page read here), From.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileAreas. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau in the project folder.
local BuildingFrame = require("../DalbitShared/BuildingFrame")

local ProfileAreas = {}

type Frame = BuildingFrame.Frame
-- a box corner or a point: X, Y, Z (world terms, or the frame's plate terms for a framed box)
export type Point = { X: number, Y: number, Z: number }
export type Box = { area: string, frame: Frame?, min: Point, max: Point }
-- the park page's frame and visit box (SkyGateParkPlan's FRAME and BOX), in park-local studs
export type Park = {
	FRAME: Frame,
	BOX: { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number },
}
type Corner = { x: number, y: number, z: number }
-- the Seoul show plan's type, from its module beside this folder (a type only: nothing is required at run time)
type SeoulShowPlan = typeof(require("../DalbitShared/SeoulShowPlan"))
export type From = {
	frame: Frame,
	world: (x: number, y: number, z: number) -> Point,
	club: { min: Point, max: Point },
	umbra: { min: Point, max: Point },
	Plan: {
		INT_X: number,
		PORTAL_X1: number,
		PLATE: number,
		Z_MAIN: number,
		Z_DECK_TOP: number,
		Z_DECK_BOT: number,
		Z_LOWER: number,
		PIT_DEPTH: number,
	},
	ContextPlan: { FALL_Z: number },
	SeoulShowPlan: SeoulShowPlan,
	park: Park?,
}

local function box(area: string, frame: Frame?, a: Point, b: Point): Box
	return {
		area = area,
		frame = frame,
		min = { X = math.min(a.X, b.X), Y = math.min(a.Y, b.Y), Z = math.min(a.Z, b.Z) },
		max = { X = math.max(a.X, b.X), Y = math.max(a.Y, b.Y), Z = math.max(a.Z, b.Z) },
	}
end

-- a plate point (plan x, y, z) as a framed box's corner
local function plate(x: number, y: number, z: number): Point
	return { X = x, Y = y, Z = z }
end

function ProfileAreas.boxes(from: From): { Box }
	local world, P, CP = from.world, from.Plan, from.ContextPlan
	local f = from.frame
	local seoul = from.SeoulShowPlan
	local zone, ground = seoul.Production.Spots.Zone, seoul.Root.z
	local function seoulPoint(c: Corner): Point
		return { X = c.x, Y = ground + c.z, Z = -c.y }
	end
	local far = math.huge -- the ground district's box runs on without end across the plan: nothing else lies there
	local deckBottom = f.y0 + P.Z_DECK_BOT -- a world height on the building frame
	local list: { Box } = {
		box("Eclipse", f, from.club.min, from.club.max),
		box("Umbra", f, from.umbra.min, from.umbra.max),
		box("Terrace", f, plate(P.INT_X, 0, P.Z_MAIN), plate(P.PORTAL_X1, P.PLATE, P.Z_DECK_TOP)),
		box("HwaMain", f, plate(0, 0, P.Z_MAIN), plate(P.PLATE, P.PLATE, P.Z_DECK_TOP)),
		box("HwaLower", f, plate(0, 0, P.Z_LOWER - P.PIT_DEPTH), plate(P.PLATE, P.PLATE, P.Z_MAIN)),
	}
	local park = from.park
	if park ~= nil then
		local b = park.BOX
		table.insert(list, box("SkyGarden", park.FRAME, plate(b.x0, b.y0, b.z0), plate(b.x1, b.y1, b.z1)))
	end
	table.insert(list, box("Stadium", nil, seoulPoint(zone.Min), seoulPoint(zone.Max)))
	table.insert(list, box("Street", nil, world(-far, -far, CP.FALL_Z), { X = far, Y = deckBottom, Z = -far }))
	return list
end

local function inside(p: Point, lo: Point, hi: Point): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

function ProfileAreas.areaOf(p: Point, boxes: { Box }): string?
	-- p in each frame's plate terms, made at the first box on that frame
	local onFrame: { [Frame]: Point } = {}
	for _, b in boxes do
		local q = p
		local f = b.frame
		if f ~= nil then
			local known = onFrame[f]
			if known == nil then
				local x, y, z = BuildingFrame.worldToPlate(f, p.X, p.Y, p.Z)
				known = { X = x, Y = y, Z = z }
				onFrame[f] = known
			end
			q = known
		end
		if inside(q, b.min, b.max) then
			return b.area
		end
	end
	return nil
end

return ProfileAreas
