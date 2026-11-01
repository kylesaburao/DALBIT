--!strict
-- The glowstick throw's server values (Emotes.server's Sticks remote, the Throw verb; ThrowRules decides with them):
--   ThrowConfig.Gap      -- seconds a player's throws are apart at least (the per-player limiter's window)
--   ThrowConfig.MinAim   -- the shortest aim vector the server takes as a direction (shorter is no aim)
-- Pure Luau, no Roblox API. ModuleScript at ServerScriptService.DalbitPlayer.ThrowConfig. Mirror of
-- studio/player/ThrowConfig.luau in the project folder.

export type Config = {
	Gap: number,
	MinAim: number,
}

local ThrowConfig: Config = table.freeze({
	Gap = 0.5,
	MinAim = 0.5,
})

return ThrowConfig
