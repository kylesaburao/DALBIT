--!strict
-- The MOON panel's names: every name the MOON and EVENTS scripts (ServerScriptService.DalbitPlayer.Moon and .Events,
-- ReplicatedStorage.DalbitPlayer.MoonHud) use to publish or find an instance, so none of them writes one as a literal.
-- A module is required by its own name written out (require(folder:WaitForChild("MoonRules"))), so the type checker
-- resolves it; this table holds no module names.
-- Pure Luau: no Roblox API, so the offline tests read it (studio/player/tests/moon.luau).
--   MoonNames.Config.<c>   -- the Configurations under ReplicatedStorage.DalbitPlayer the servers publish and MoonHud
--                          -- reads: Moon (Kit.MoonPanel), Events (Kit.Events)
--   MoonNames.Roblox.<n>   -- Roblox's own child names MoonHud waits for (the player's PlayerGui)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonNames. Mirror of studio/player/client/MoonNames.luau in the
-- project folder.
local MoonNames = {}

MoonNames.Config = table.freeze({
	Moon = "Moon",
	Events = "Events",
})

MoonNames.Roblox = table.freeze({
	PlayerGui = "PlayerGui",
})

return table.freeze(MoonNames)
