--!strict
-- Sprint's names (Sprint.server, Sprint.client): every string the two scripts use as a name, so neither writes one as
-- a literal. Pure Luau, no Roblox API. Its own names are the GUI's; the rest re-export PlayerNames' (the player
-- system's shared names), under the keys its readers use.
--   SprintNames.Config         -- Sprint.server's Configuration under ReplicatedStorage.DalbitPlayer (Kit.Player's
--                              -- values; the clients' settings and the Mixer read its children too):
--                              -- PlayerNames.Config.Player
--   SprintNames.Settings       -- its child Configuration (Kit.Settings.Client's values): PlayerNames.Config.Settings
--   SprintNames.Groups         -- Settings' child Configuration, the Mixer's groups by asset: PlayerNames.Config.Groups
--   SprintNames.AssetPrefix    -- a Groups attribute's name is AssetPrefix .. the asset's id: PlayerNames.AssetPrefix
--   SprintNames.Module.<m>     -- the player system's modules Sprint.client requires by name (PlayerNames.Module)
--   SprintNames.Character.<c>  -- the Roblox names Sprint.client finds (PlayerNames.Roblox): the Humanoid, the
--                              -- PlayerGui, the touch controls' TouchGui and JumpButton
--   SprintNames.Gui.<g>        -- the instances Sprint.client makes
--   SprintNames.Attr.<a>       -- the Config attributes Sprint.client reads (Kit.Player's keys, published by
--                              -- Sprint.server under their own names)
-- A script finds this module by its own name (and a server script the folder it is in), written once in that script.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SprintNames. Mirror of studio/player/client/SprintNames.luau in the
-- project folder.

local PlayerNames = require("./PlayerNames")
local MODULE, ROBLOX = PlayerNames.Module, PlayerNames.Roblox

local SprintNames = table.freeze({
	Config = PlayerNames.Config.Player,
	Settings = PlayerNames.Config.Settings,
	Groups = PlayerNames.Config.Groups,
	AssetPrefix = PlayerNames.AssetPrefix,
	Module = table.freeze({
		Tipsy = MODULE.Tipsy,
		Rules = MODULE.SprintRules,
		HudText = MODULE.HudText,
	}),
	Character = table.freeze({
		Humanoid = ROBLOX.Humanoid,
		PlayerGui = ROBLOX.PlayerGui,
		TouchGui = ROBLOX.TouchGui,
		JumpButton = ROBLOX.JumpButton,
	}),
	Gui = table.freeze({
		Screen = "SprintTouch",
		Disc = "Sprint",
	}),
	Attr = table.freeze({
		SprintScale = "SprintScale",
		SprintLabel = "SprintLabel",
		SprintDiscGap = "SprintDiscGap",
		SprintJumpSize = "SprintJumpSize",
		SprintJumpRight = "SprintJumpRight",
		SprintJumpBottom = "SprintJumpBottom",
	}),
})

return SprintNames
