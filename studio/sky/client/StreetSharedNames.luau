--!strict
-- The street system's names that clients read (studio/streets, b5's): the names DalbitStreets sets on the world that a
-- client finds them by. Pure Luau, no Roblox API. The street has no ReplicatedStorage folder of its own, so its client
-- names live here in ReplicatedStorage.DalbitSky, which b5 also owns; ServerScriptService.DalbitStreets.StreetNames
-- re-exports them, and a client reads them from this module.
--   StreetSharedNames.Tag.Busker    -- the CollectionService tag on the busker's root part
--   StreetSharedNames.Attr.Playing  -- the boolean attribute on the busker's root part, true while it strums
-- ModuleScript at ReplicatedStorage.DalbitSky.StreetSharedNames. Mirror of studio/sky/client/StreetSharedNames.luau
-- in the project folder. Offline test: studio/sky/tests/streetsharednames.luau.
local StreetSharedNames = {}

StreetSharedNames.Tag = table.freeze({
	Busker = "DalbitBusker",
})

StreetSharedNames.Attr = table.freeze({
	Playing = "Playing",
})

return table.freeze(StreetSharedNames)
