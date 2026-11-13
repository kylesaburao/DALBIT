--!strict
-- The Seoul stadium roof's polygons under the name the club's beam limit reads (ReplicatedStorage.DalbitClub's
-- RigStadiumSetup finds this module by SkyNames.Module.DryZone and passes its inside to StadiumLaserStops): every field
-- is BowlRoof's own (studio/sky/client/BowlRoof.luau, whose header is the contract), so the two never differ. Pure
-- Luau, no Roblox API; the offline test studio/sky/tests/dryzone.luau checks the fields are BowlRoof's.
--   DryZone.Keys, DryZone.DentTolerance, DryZone.fromPlan, DryZone.toPlan, DryZone.inside  -- BowlRoof's
-- ModuleScript at ReplicatedStorage.DalbitSky.DryZone. Mirror of studio/sky/client/DryZone.luau in the project folder.
local BowlRoof = require("./BowlRoof")

export type Point = BowlRoof.Point
export type RoofData = BowlRoof.RoofData
export type Zone = BowlRoof.Zone

return table.freeze({
	Keys = BowlRoof.Keys,
	DentTolerance = BowlRoof.DentTolerance,
	fromPlan = BowlRoof.fromPlan,
	toPlan = BowlRoof.toPlan,
	inside = BowlRoof.inside,
})
