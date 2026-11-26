--!strict
-- The player settings' names (README section 29; Kit.Settings): every name the settings scripts (the server's
-- Settings, the panel, the Mixer) find or make, so none of them writes one as a literal. They require their modules by
-- path (require("./SettingsRules")), which keeps the modules' types. Pure Luau: no Roblox API, so the offline tests
-- read it too. Its own names are the panel's and the Mixer's; the rest re-export PlayerNames' (the player system's
-- shared names), under the keys its readers use.
--   SettingsNames.Config.<c>    the Configurations Sprint.server publishes beside it (PlayerNames.Config): Player
--                               (Config, Kit.Player), Settings (its child, Kit.Settings.Client), Groups (Settings'
--                               child, the Mixer's groups by asset)
--   SettingsNames.AssetPrefix   a Groups attribute's name: AssetPrefix .. the asset's id (PlayerNames.AssetPrefix)
--   SettingsNames.LabelPrefix   a setting's own label in Kit.Settings.Client: LabelPrefix .. its name (LEFT-HANDED),
--                               read by SettingsRules.fromConfig
--   SettingsNames.DefaultPrefix a setting's default in Kit.Settings.Client: DefaultPrefix .. its name, read by
--                               SettingsRules.fromConfig
--   SettingsNames.Attr.<a>      the Settings Configuration's attributes the panel reads by name: Kit.Settings.Client's
--                               keys (with the spacing system Kit.displaySpacing copies in), each under its own name
--   SettingsNames.Inst.<i>      what the settings scripts make: the panel's ScreenGui and its Panel and List (the
--                               disc is EdgeDisc's, named by its Kit.Display.EdgeButtons name, EdgeSelf), and Hook,
--                               the panel's test entry under its ScreenGui (a BindableFunction: the play recipes change a
--                               setting through it as the panel's own control does)
--   SettingsNames.FaderPrefix   a Mixer fader's and SoundGroup's name: FaderPrefix .. its group
--   SettingsNames.Muffle.<m>    what the tipsy muffle (TipsyMuffle, wired by the Mixer) makes: each output's chain
--                               (its Filter, Echo and their Wires) and the legacy group's Equalizer and LegacyEcho
--   SettingsNames.Roblox.<r>    Roblox's own names the scripts find (PlayerNames.Roblox): PlayerGui (a player's
--                               child), Humanoid (a class)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SettingsNames. Mirror of studio/player/client/SettingsNames.luau in
-- the project folder.

local PlayerNames = require("./PlayerNames")

local SettingsNames = {}

SettingsNames.Config = table.freeze({
	Player = PlayerNames.Config.Player,
	Settings = PlayerNames.Config.Settings,
	Groups = PlayerNames.Config.Groups,
})

SettingsNames.Attr = table.freeze({
	ButtonGap = "ButtonGap",
	ButtonSize = "ButtonSize",
	ChangeGap = "ChangeGap",
	CornerRadius = "CornerRadius",
	DisplayOrder = "DisplayOrder",
	EdgeSelf = "EdgeSelf",
	Flags = "Flags",
	LabelHeight = "LabelHeight",
	MaxScale = "MaxScale",
	MinScale = "MinScale",
	PanelPadding = "PanelPadding",
	PanelWidth = "PanelWidth",
	Prefix = "Prefix",
	ReadoutFormat = "ReadoutFormat",
	ReferenceHeight = "ReferenceHeight",
	Remote = "Remote",
	RowGap = "RowGap",
	ScreenMargin = "ScreenMargin",
	SectionGap = "SectionGap",
	TargetSpacing = "TargetSpacing",
	Title = "Title",
})

SettingsNames.Inst = table.freeze({
	Gui = "DalbitSettings",
	Panel = "Panel",
	List = "List",
	Hook = "SettingsHook",
})

SettingsNames.AssetPrefix = PlayerNames.AssetPrefix

SettingsNames.LabelPrefix = "Label_"

SettingsNames.DefaultPrefix = "Default_"

SettingsNames.FaderPrefix = "Mixer"

SettingsNames.Muffle = table.freeze({
	Filter = "MuffleFilter",
	Echo = "MuffleEcho",
	Wire = "MuffleWire",
	Equalizer = "MuffleEqualizer",
	LegacyEcho = "MuffleLegacyEcho",
})

SettingsNames.Roblox = table.freeze({
	PlayerGui = PlayerNames.Roblox.PlayerGui,
	Humanoid = PlayerNames.Roblox.Humanoid,
})

return table.freeze(SettingsNames)
