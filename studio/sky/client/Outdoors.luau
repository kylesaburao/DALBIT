--!strict
-- Where the weather shows by the camera's height (brief 34; docs/detail-notes/b5-features-design.md items 11 and 13):
-- the main floor and outside above the junction (SkyCycle's floor weight), and the street below the cloud deck. Pure
-- Luau, no Roblox API: SkyCycle and StreetRain pass the heights, and the offline tests (studio/sky/tests/storm.luau)
-- drive it.
--   Outdoors.street(y, streetTop, band)            -- 0 at or above streetTop (the deck's base, a world height) to 1
--                                                  -- at band studs below it and lower: the street's share
--   Outdoors.weight(floorW, y, streetTop, band)    -- the rain's and the storm's weight: the larger of the floor's
--                                                  -- weight and the street's share
-- ModuleScript at ReplicatedStorage.DalbitSky.Outdoors. Mirror of studio/sky/client/Outdoors.luau in the project folder.
local Outdoors = {}

function Outdoors.street(y: number, streetTop: number, band: number): number
	return math.clamp((streetTop - y) / band, 0, 1)
end

function Outdoors.weight(floorW: number, y: number, streetTop: number, band: number): number
	return math.max(floorW, Outdoors.street(y, streetTop, band))
end

return table.freeze(Outdoors)
