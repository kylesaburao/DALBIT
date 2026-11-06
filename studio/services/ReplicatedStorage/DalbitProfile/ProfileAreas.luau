-- The profile's areas (phase 6c1; docs/detail-notes/6c-design.md decision 18, VISIT): which of Kit.Profile.VisitAreas a
-- world point is in. Pure Luau on plain values, no Roblox API: `boxes` derives every area's world box from the plans'
-- values (passed in), `areaOf` names the area of a point. Used by the profile server's area test (each player's root
-- each Kit.Profile.AreaTick) and driven by the offline tests
-- (studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau).
--
-- The areas, each a box, tried in this order so the first that holds the point names it (a point on a shared face
-- belongs to the earlier):
--   Eclipse    Kit.clubBox(): ECLIPSE with its vestibule
--   Umbra      Kit.umbraBox(): UMBRA, its bookcase door from HWA and the partition's doorway from ECLIPSE included
--   Terrace    the wind portal (plan x INT_X to PORTAL_X1, the whole plate north to south) on the main floor
--   HwaMain    the rest of the main floor plate and its volume, from the main floor (Z_MAIN) to the deck top
--   HwaLower   the rest of the lower floor, from the dance pit's floor (Z_LOWER - PIT_DEPTH) to the main floor
--   SkyGarden  the garden at 181 inside its guard line (SkyGardenPlan.GUARD), from its slab to its ceiling
--   Stadium    the Seoul stadium's venue zone (SeoulShowPlan.Production.Spots.Zone, the box VenueAt reads: plan x = X,
--              plan y = -Z, plan z = Y - Root.z), tried before the street it stands on
--   Street     everything under Moonlight's deck (Z_DECK_BOT) down to the fall height (ContextPlan.FALL_Z): the ground
--              district is the only place there a player can be (the lifts are teleport rides)
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileAreas. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau in the project folder.
local ProfileAreas = {}

local function box(area: string, a, b)
	return {
		area = area,
		min = { X = math.min(a.X, b.X), Y = math.min(a.Y, b.Y), Z = math.min(a.Z, b.Z) },
		max = { X = math.max(a.X, b.X), Y = math.max(a.Y, b.Y), Z = math.max(a.Z, b.Z) },
	}
end

-- The areas' boxes in their order. `from`: world (Kit.world: plan x, y, z -> a point with X, Y, Z), club and umbra
-- ({ min, max }: Kit.clubBox() and Kit.umbraBox()), Plan, ContextPlan, SkyGardenPlan and SeoulShowPlan.
function ProfileAreas.boxes(from)
	local world, P, CP, SG = from.world, from.Plan, from.ContextPlan, from.SkyGardenPlan
	local g = SG.GUARD.rect
	local seoul = from.SeoulShowPlan
	local zone, ground = seoul.Production.Spots.Zone, seoul.Root.z
	local function seoulPoint(c)
		return { X = c.x, Y = ground + c.z, Z = -c.y }
	end
	local far = math.huge -- the ground district's box runs on without end across the plan: nothing else lies there
	return {
		box("Eclipse", from.club.min, from.club.max),
		box("Umbra", from.umbra.min, from.umbra.max),
		box("Terrace", world(P.INT_X, 0, P.Z_MAIN), world(P.PORTAL_X1, P.PLATE, P.Z_DECK_TOP)),
		box("HwaMain", world(0, 0, P.Z_MAIN), world(P.PLATE, P.PLATE, P.Z_DECK_TOP)),
		box("HwaLower", world(0, 0, P.Z_LOWER - P.PIT_DEPTH), world(P.PLATE, P.PLATE, P.Z_MAIN)),
		box("SkyGarden", world(g[1], g[2], SG.SLAB), world(g[3], g[4], SG.CEIL)),
		box("Stadium", seoulPoint(zone.Min), seoulPoint(zone.Max)),
		box("Street", world(-far, -far, CP.FALL_Z), world(far, far, P.Z_DECK_BOT)),
	}
end

-- the area a world point (X, Y, Z) is in, or nil outside every box
function ProfileAreas.areaOf(p, boxes): string?
	for _, b in boxes do
		local lo, hi = b.min, b.max
		if p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z then
			return b.area
		end
	end
	return nil
end

return ProfileAreas
