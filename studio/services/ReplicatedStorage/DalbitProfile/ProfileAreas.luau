--!strict
-- The profile's areas (phase 6c1; docs/detail-notes/6c-design.md decision 18, VISIT): which of Kit.Profile.VisitAreas a
-- world point is in. Pure Luau on plain values, no Roblox API: `boxes` derives every area's box from the plans' values
-- (passed in), `areaOf` names the area of a point. Used by the profile server's area test (each player's root each
-- Kit.Profile.AreaTick) and the weather sounds' places (DalbitSound's WeatherSound and WeatherPlace), and driven by the
-- offline tests (studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau).
--
-- The areas, each a box, tried in this order so the first that holds the point names it (a point on a shared face
-- belongs to the earlier). The Building's five are plate boxes (building true: corners in the plate's own terms, X plan
-- x, Y plan y, Z plan z), tested against the point taken into the plate through the building frame; the other three
-- are world boxes on the site:
--   Eclipse    Kit.clubPlate(): ECLIPSE with its vestibule
--   Umbra      Kit.umbraPlate(): UMBRA, its bookcase door from HWA and the partition's doorway from ECLIPSE included
--   Terrace    the wind portal (plan x INT_X to PORTAL_X1, the whole plate north to south) on the main floor
--   HwaMain    the rest of the main floor plate and its volume, from the main floor (Z_MAIN) to the deck top
--   HwaLower   the rest of the lower floor, from the dance pit's floor (Z_LOWER - PIT_DEPTH) to the main floor
--   SkyGarden  the garden at 181 inside its guard line (SkyGardenPlan.GUARD), from its slab to its ceiling (Kit.world)
--   Stadium    the Seoul stadium's venue zone (SeoulShowPlan.Production.Spots.Zone, the box VenueAt reads: plan x = X,
--              plan y = -Z, plan z = Y - Root.z), tried before the street it stands on
--   Street     everything under Moonlight's deck (its bottom Z_DECK_BOT as a world height on the building frame) down to
--              the fall height (ContextPlan.FALL_Z): the ground district is the only place there a player can be (the
--              lifts are teleport rides)
--
--   ProfileAreas.boxes(from) -> { Box }   from: frame (the building frame, Kit.Building), world (Kit.world), club and
--                                         umbra ({ min, max }: Kit.clubPlate() and Kit.umbraPlate()), Plan, ContextPlan,
--                                         SkyGardenPlan and SeoulShowPlan
--   ProfileAreas.areaOf(p, boxes, frame) -> string?  the area of world point p (X, Y, Z), or nil outside every box; p
--                                         is taken into the plate once (BuildingFrame.worldToPlate with frame, the
--                                         building frame the boxes were made on) for the plate boxes
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileAreas. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau in the project folder.
local BuildingFrame = require("../DalbitShared/BuildingFrame")

local ProfileAreas = {}

-- a box corner or a point: X, Y, Z (world terms, or the plate's for a building box)
export type Point = { X: number, Y: number, Z: number }
export type Box = { area: string, building: boolean, min: Point, max: Point }

local function box(area: string, building: boolean, a: Point, b: Point): Box
	return {
		area = area,
		building = building,
		min = { X = math.min(a.X, b.X), Y = math.min(a.Y, b.Y), Z = math.min(a.Z, b.Z) },
		max = { X = math.max(a.X, b.X), Y = math.max(a.Y, b.Y), Z = math.max(a.Z, b.Z) },
	}
end

-- a plate point (plan x, y, z) as a building box's corner
local function plate(x: number, y: number, z: number): Point
	return { X = x, Y = y, Z = z }
end

function ProfileAreas.boxes(from: any): { Box }
	local world, P, CP, SG = from.world, from.Plan, from.ContextPlan, from.SkyGardenPlan
	local g = SG.GUARD.rect
	local seoul = from.SeoulShowPlan
	local zone, ground = seoul.Production.Spots.Zone, seoul.Root.z
	local function seoulPoint(c: { x: number, y: number, z: number }): Point
		return { X = c.x, Y = ground + c.z, Z = -c.y }
	end
	local far = math.huge -- the ground district's box runs on without end across the plan: nothing else lies there
	local deckBottom = from.frame.y0 + P.Z_DECK_BOT -- a world height on the building frame
	return {
		box("Eclipse", true, from.club.min, from.club.max),
		box("Umbra", true, from.umbra.min, from.umbra.max),
		box("Terrace", true, plate(P.INT_X, 0, P.Z_MAIN), plate(P.PORTAL_X1, P.PLATE, P.Z_DECK_TOP)),
		box("HwaMain", true, plate(0, 0, P.Z_MAIN), plate(P.PLATE, P.PLATE, P.Z_DECK_TOP)),
		box("HwaLower", true, plate(0, 0, P.Z_LOWER - P.PIT_DEPTH), plate(P.PLATE, P.PLATE, P.Z_MAIN)),
		box("SkyGarden", false, world(g[1], g[2], SG.SLAB), world(g[3], g[4], SG.CEIL)),
		box("Stadium", false, seoulPoint(zone.Min), seoulPoint(zone.Max)),
		box("Street", false, world(-far, -far, CP.FALL_Z), { X = far, Y = deckBottom, Z = -far }),
	}
end

local function inside(p: Point, lo: Point, hi: Point): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

function ProfileAreas.areaOf(p: Point, boxes: { Box }, frame: BuildingFrame.Frame): string?
	-- p in the plate's terms, made at the first building box
	local onPlate: Point? = nil
	local function plateOf(): Point
		local known = onPlate
		if known ~= nil then
			return known
		end
		local x, y, z = BuildingFrame.worldToPlate(frame, p.X, p.Y, p.Z)
		local made = { X = x, Y = y, Z = z }
		onPlate = made
		return made
	end
	for _, b in boxes do
		local q = if b.building then plateOf() else p
		if inside(q, b.min, b.max) then
			return b.area
		end
	end
	return nil
end

return ProfileAreas
