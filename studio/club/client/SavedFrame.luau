--!strict
-- A venue's saved show data on its live frame (brief 66 answer 8, the user: "Keep it in the building's frame"). The
-- show core reads its manifest and published numerics in construction terms, Kit.world's (x, y0 + z, -y) with y0 the
-- construction datum (Kit.Y0), and works in them throughout: positions, mount yaws, zones, ring ovals and every scene
-- numeric. The one place its output meets the live rig is the heads' aim point (RaveShow's deps.point), so the venue's
-- place (VenueFrame, its frame the one its rig stands on) carries that point into the world here, and no saved number
-- changes when the frame moves. Distances, heights above a floor and angles between beams are the same in both, so the
-- core's reach and floor maths need no carrying. Pure Luau, no Roblox API.
--   SavedFrame.pointOf(place, y0, identity, make) -> (x, y, z) -> V
--       a saved point's live world point, built by make (Vector3.new at run time): the plate point (x, -z, y - y0)
--       through VenueFrame.toWorld. identity: whether the place's frame is the identity (BuildingFrame.isIdentity),
--       where the Build leaves the Building in construction space (OnFrame.set returns at once); it then gives make
--       itself, so every point is today's bit for bit
--   SavedFrame.Place                                    VenueFrame.Place, for callers that hold one
-- Allocation: one closure per pointOf; per point, make's result alone. State: none. Test:
-- studio/club/tests/savedframe.luau. ModuleScript at ReplicatedStorage.DalbitClub.SavedFrame. Mirror of
-- studio/club/client/SavedFrame.luau.
local VenueFrame = require("./VenueFrame")

export type Place = VenueFrame.Place

local SavedFrame = {}

function SavedFrame.pointOf<V>(
	place: Place,
	y0: number,
	identity: boolean,
	make: (x: number, y: number, z: number) -> V
): (x: number, y: number, z: number) -> V
	if identity then
		return make
	end
	return function(x: number, y: number, z: number): V
		return make(VenueFrame.toWorld(place, x, -z, y - y0))
	end
end

return table.freeze(SavedFrame)
