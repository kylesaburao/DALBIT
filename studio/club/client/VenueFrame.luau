--!strict
-- A show venue's frame, as the venue hands it to its generic parts (the laser engine's pass, LaserFan): one rule for
-- every venue, its plan terms carried into the world by its own frame (a BuildingFrame.Frame). ECLIPSE hands in the
-- building frame (Kit.Building, RigClub); the stadium the site's (Kit.Site) at its plan's datum, SeoulShowPlan.Root.z
-- (RigStadium). Pure Luau, no Roblox API: the conversions are BuildingFrame's (studio/build/BuildingFrame.luau, whose
-- header is their contract), passed in, so the offline tests load this with no place.
--   VenueFrame.place(conversions, frame) -> Place
--       -- the venue's place: its frame and the conversions (BuildingFrame, or any table with its three number forms)
--   VenueFrame.raised(frame, y0) -> Frame
--       -- a copy of frame (frozen) standing at the world height y0 for its plan z = 0: the stadium's site frame at
--       -- its plan's Root.z
--   VenueFrame.toWorld(place, x, y, z) -> (x, y, z)          -- a plan point's world point (plateToWorld)
--   VenueFrame.toPlan(place, x, y, z) -> (x, y, z)           -- a world point's plan point (worldToPlate)
--   VenueFrame.toWorldVector(place, x, y, z) -> (x, y, z)    -- a plan direction's world direction (plateVectorToWorld)
-- Allocation: place and raised make one table each; the conversions none. State: none. Test:
-- studio/club/tests/venueframe.luau. ModuleScript at ReplicatedStorage.DalbitClub.VenueFrame. Mirror of
-- studio/club/client/VenueFrame.luau.

-- BuildingFrame.Frame's fields (a type only: this module can't require DalbitShared offline)
export type Frame = {
	plateX: number,
	plateY: number,
	siteX: number,
	siteY: number,
	yaw: number,
	y0: number,
}
export type Convert = (f: Frame, x: number, y: number, z: number) -> (number, number, number)
-- BuildingFrame's number forms the venues' parts read
export type Conversions = {
	plateToWorld: Convert,
	worldToPlate: Convert,
	plateVectorToWorld: Convert,
}
export type Place = { frame: Frame, conversions: Conversions }

local VenueFrame = {}

function VenueFrame.place(conversions: Conversions, frame: Frame): Place
	return table.freeze({ frame = frame, conversions = conversions })
end

function VenueFrame.raised(frame: Frame, y0: number): Frame
	return table.freeze({
		plateX = frame.plateX,
		plateY = frame.plateY,
		siteX = frame.siteX,
		siteY = frame.siteY,
		yaw = frame.yaw,
		y0 = y0,
	})
end

function VenueFrame.toWorld(place: Place, x: number, y: number, z: number): (number, number, number)
	return place.conversions.plateToWorld(place.frame, x, y, z)
end

function VenueFrame.toPlan(place: Place, x: number, y: number, z: number): (number, number, number)
	return place.conversions.worldToPlate(place.frame, x, y, z)
end

function VenueFrame.toWorldVector(place: Place, x: number, y: number, z: number): (number, number, number)
	return place.conversions.plateVectorToWorld(place.frame, x, y, z)
end

return table.freeze(VenueFrame)
