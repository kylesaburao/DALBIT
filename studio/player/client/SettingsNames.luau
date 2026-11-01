--!strict
-- The player settings' names (README section 29; Kit.Settings): every name the settings scripts (the server's
-- Settings, the panel, the Mixer) find, make or require, so none of them writes one as a literal. Pure Luau: no Roblox
-- API, so the offline tests read it too.
--   SettingsNames.Module.<m>    the modules beside it the settings scripts require: Rules (SettingsRules), Graph
--                               (MixerGraph), HudText, EdgeSlot
--   SettingsNames.Config.<c>    the Configurations Sprint.server publishes beside it: Player (Config, Kit.Player),
--                               Settings (its child, Kit.Settings.Client), Groups (Settings' child, the Mixer's groups
--                               by asset)
--   SettingsNames.Inst.<i>      what the settings scripts make: the panel's ScreenGui and its Gear, Panel and List
--   SettingsNames.FaderPrefix   a Mixer fader's and SoundGroup's name: FaderPrefix .. its group
--   SettingsNames.Roblox.<r>    Roblox's own names the scripts find: PlayerGui (a player's child), Humanoid (a class)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SettingsNames. Mirror of studio/player/client/SettingsNames.luau in
-- the project folder.

local SettingsNames = {}

SettingsNames.Module = table.freeze({
	Rules = "SettingsRules",
	Graph = "MixerGraph",
	HudText = "HudText",
	EdgeSlot = "EdgeSlot",
})

SettingsNames.Config = table.freeze({
	Player = "Config",
	Settings = "Settings",
	Groups = "Groups",
})

SettingsNames.Inst = table.freeze({
	Gui = "DalbitSettings",
	Gear = "Gear",
	Panel = "Panel",
	List = "List",
})

SettingsNames.FaderPrefix = "Mixer"

SettingsNames.Roblox = table.freeze({
	PlayerGui = "PlayerGui",
	Humanoid = "Humanoid",
})

return table.freeze(SettingsNames)
