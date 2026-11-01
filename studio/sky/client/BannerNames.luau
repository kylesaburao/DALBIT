--!strict
-- The staff banner's own names (README section 15): the shared HUD module the Banner client finds by name in
-- ReplicatedStorage.DalbitPlayer that the sky's names table (SkyNames) doesn't hold. Pure Luau, no Roblox API; the
-- offline test is studio/sky/tests/bannernames.luau.
-- API:
--   BannerNames.Module.<m>   the shared HUD modules the banner requires: HudLines (the LED strip)
-- ModuleScript at ReplicatedStorage.DalbitSky.BannerNames. Mirror of studio/sky/client/BannerNames.luau in the
-- project folder.
local BannerNames = {}

BannerNames.Module = table.freeze({
	HudLines = "HudLines",
})

return table.freeze(BannerNames)
