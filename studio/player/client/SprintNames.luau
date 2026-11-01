--!strict
-- Sprint's names (Sprint.server, Sprint.client): every string the two scripts use as a name, so neither writes one as
-- a literal. Pure Luau, no Roblox API.
--   SprintNames.Config         -- Sprint.server's Configuration under ReplicatedStorage.DalbitPlayer (Kit.Player's
--                              -- values; the clients' settings and the Mixer read its children too)
--   SprintNames.Settings       -- its child Configuration (Kit.Settings.Client's values)
--   SprintNames.Groups         -- Settings' child Configuration, the Mixer's groups by asset
--   SprintNames.AssetPrefix    -- a Groups attribute's name is AssetPrefix .. the asset's id
--   SprintNames.Module.<m>     -- the player system's modules Sprint.client requires by name
--   SprintNames.Character.<c>  -- the Roblox names Sprint.client finds: the Humanoid, the PlayerGui, the touch
--                              -- controls' TouchGui and JumpButton
--   SprintNames.Gui.<g>        -- the instances Sprint.client makes
-- A script finds this module by its own name (and a server script the folder it is in), written once in that script.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SprintNames. Mirror of studio/player/client/SprintNames.luau in the
-- project folder.

local SprintNames = table.freeze({
	Config = "Config",
	Settings = "Settings",
	Groups = "Groups",
	AssetPrefix = "Asset",
	Module = table.freeze({
		Tipsy = "Tipsy",
		Rules = "SprintRules",
		HudText = "HudText",
	}),
	Character = table.freeze({
		Humanoid = "Humanoid",
		PlayerGui = "PlayerGui",
		TouchGui = "TouchGui",
		JumpButton = "JumpButton",
	}),
	Gui = table.freeze({
		Screen = "SprintTouch",
		Disc = "Sprint",
	}),
})

return SprintNames
