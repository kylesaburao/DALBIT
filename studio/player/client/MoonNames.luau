--!strict
-- The MOON panel's names: every name the MOON and EVENTS scripts (ServerScriptService.DalbitPlayer.Moon and .Events,
-- ReplicatedStorage.DalbitPlayer.MoonHud and its modules) use to publish or find an instance, so none of them writes one
-- as a literal. A module is required by its own name written out (require("./MoonLook")), so
-- the type checker resolves it; MoonNames.Module lists the modules beside MoonHud only so it can wait for each before it
-- requires them.
-- Pure Luau: no Roblox API, so the offline tests read it (studio/player/tests/moon.luau).
--   MoonNames.Config.<c>   -- the Configurations under ReplicatedStorage.DalbitPlayer the servers publish and MoonHud
--                          -- reads: Moon (Kit.MoonPanel), Events (Kit.Events)
--   MoonNames.Roblox.<n>   -- Roblox's own child names MoonHud waits for (the player's PlayerGui)
--   MoonNames.Gui.<n>      -- the names the panel gives its own instances: the ScreenGui, the disc, the panel, its
--                          -- body and the toast
--   MoonNames.Tab.<t>      -- the panel's tabs (Kit.Profile.Client.Tabs, whose order Kit.MoonPanel.Tabs carries):
--                          -- MoonHud's renderer for each
--   MoonNames.Module.<m>   -- the modules beside MoonHud it requires (its own and the shared ones), each waited for
--                          -- before any is required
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

MoonNames.Gui = table.freeze({
	DalbitMoon = "DalbitMoon",
	Disc = "Disc",
	Panel = "Panel",
	Body = "Body",
	Toast = "Toast",
})

MoonNames.Tab = table.freeze({
	Shop = "Shop",
	Owned = "Owned",
	Album = "Album",
	Stats = "Stats",
	Events = "Events",
})

MoonNames.Module = table.freeze({
	EdgeSlot = "EdgeSlot",
	EventsRules = "EventsRules",
	HudText = "HudText",
	MoonRules = "MoonRules",
	ProfileState = "ProfileState",
	SettingsRules = "SettingsRules",
	MoonHudState = "MoonHudState",
	MoonLook = "MoonLook",
	MoonPanel = "MoonPanel",
	MoonShopTab = "MoonShopTab",
	MoonOwnedTab = "MoonOwnedTab",
	MoonAlbumTab = "MoonAlbumTab",
	MoonStatsTab = "MoonStatsTab",
	MoonEventsTab = "MoonEventsTab",
	MoonToast = "MoonToast",
	MoonRequests = "MoonRequests",
	MoonRing = "MoonRing",
	MoonScroll = "MoonScroll",
})

return table.freeze(MoonNames)
