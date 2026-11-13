--!strict
-- The player system's shared names: the one owner of every name more than one player feature uses, so no feature table
-- or script retypes one. Each feature's names table (EmoteNames, MoonNames, PhotoNames, SettingsNames, SprintNames,
-- UpdraftNames, SeatPoseNames) re-exports these under its own keys and keeps as its own only the names of its feature.
-- Pure Luau: no Roblox API, no requires, so the offline tests read it (studio/player/tests/player_names.luau).
--   PlayerNames.Folder          the player system's folder, one name in ServerScriptService and ReplicatedStorage
--   PlayerNames.Config.<c>      the Configurations the player's servers publish in ReplicatedStorage's Folder and the
--                               clients read: Player (Sprint.server, Kit.Player), its child Settings
--                               (Kit.Settings.Client) and Settings' child Groups (the Mixer's groups by asset);
--                               Emotes (Kit.Emotes), Moon (Kit.MoonPanel), Events (Kit.Events), PhotoMode
--                               (Kit.PhotoMode)
--   PlayerNames.AssetPrefix     a Groups attribute's name: AssetPrefix .. the asset's id
--   PlayerNames.Roblox.<r>      Roblox's own names the scripts find: a player's PlayerGui, a character's Humanoid,
--                               HumanoidRootPart, Animate and the Humanoid's Animator (Humanoid and PlayerGui are class
--                               names too), the touch controls' TouchGui and JumpButton, and their thumbstick's
--                               pieces (the dynamic thumbstick's resting ring ThumbstickStart, the classic one's frame
--                               ThumbstickFrame)
--   PlayerNames.Module.<m>      the player system's modules other scripts find by name (in either folder)
--   PlayerNames.Shared.<s>      the names a player script needs to reach PlaceNames (ReplicatedStorage.DalbitShared's
--                               PlaceNames), which owns every other Dalbit tree name: its folder (PlaceNames.Shared)
--                               and the module's own name. The offline test checks Folder against PlaceNames.Shared
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PlayerNames. Mirror of studio/player/client/PlayerNames.luau in the
-- project folder.

local PlayerNames = table.freeze({
	Folder = "DalbitPlayer",
	Config = table.freeze({
		Player = "Config",
		Settings = "Settings",
		Groups = "Groups",
		Emotes = "Emotes",
		Moon = "Moon",
		Events = "Events",
		PhotoMode = "PhotoMode",
	}),
	AssetPrefix = "Asset",
	Roblox = table.freeze({
		PlayerGui = "PlayerGui",
		Humanoid = "Humanoid",
		HumanoidRootPart = "HumanoidRootPart",
		Animator = "Animator",
		Animate = "Animate",
		TouchGui = "TouchGui",
		JumpButton = "JumpButton",
		ThumbstickStart = "ThumbstickStart",
		ThumbstickFrame = "ThumbstickFrame",
	}),
	Module = table.freeze({
		-- the names tables
		EmoteNames = "EmoteNames",
		MoonNames = "MoonNames",
		PhotoNames = "PhotoNames",
		SeatPoseNames = "SeatPoseNames",
		SettingsNames = "SettingsNames",
		SprintNames = "SprintNames",
		UpdraftNames = "UpdraftNames",
		-- the shared HUD helpers and the profile
		EdgeSlot = "EdgeSlot",
		HudText = "HudText",
		-- the shared HUD components (docs/detail-notes/36/hud-components.md)
		HudNames = "HudNames",
		HudLook = "HudLook",
		HudChips = "HudChips",
		HudLines = "HudLines",
		HudIcons = "HudIcons",
		HudIconShapes = "HudIconShapes",
		HudTracks = "HudTracks",
		HudInputs = "HudInputs",
		HudLayout = "HudLayout",
		EdgeDisc = "EdgeDisc",
		EdgeDiscRules = "EdgeDiscRules",
		ProfileState = "ProfileState",
		-- emotes and dances
		EmoteList = "EmoteList",
		DanceSession = "DanceSession",
		Wheel = "Wheel",
		EmotePages = "EmotePages",
		DancePlay = "DancePlay",
		DanceClient = "DanceClient",
		-- seated poses
		SeatPoses = "SeatPoses",
		SeatPoseRules = "SeatPoseRules",
		SeatPosePlayer = "SeatPosePlayer",
		-- sprint and settings
		Tipsy = "Tipsy",
		SprintRules = "SprintRules",
		SettingsRules = "SettingsRules",
		-- the updraft
		UpdraftRules = "UpdraftRules",
		-- the MOON panel
		EventsRules = "EventsRules",
		MoonRules = "MoonRules",
		MoonHudState = "MoonHudState",
		MoonLook = "MoonLook",
		MoonPanel = "MoonPanel",
		MoonShopTab = "MoonShopTab",
		MoonOwnedTab = "MoonOwnedTab",
		MoonTabs = "MoonTabs",
		MoonStoreRules = "MoonStoreRules",
		MoonStoreTab = "MoonStoreTab",
		MoonAlbumTab = "MoonAlbumTab",
		MoonAlbumFace = "MoonAlbumFace",
		MoonAlbumParts = "MoonAlbumParts",
		MoonStatsTab = "MoonStatsTab",
		MoonEventsTab = "MoonEventsTab",
		FlashNotice = "FlashNotice",
		FlashNoticeRules = "FlashNoticeRules",
		MoonToast = "MoonToast",
		MoonToastRules = "MoonToastRules",
		MoonRequests = "MoonRequests",
		MoonRing = "MoonRing",
		MoonVenueEvents = "MoonVenueEvents",
		MoonScroll = "MoonScroll",
		MoonLayout = "MoonLayout",
		MoonType = "MoonType",
		MoonParts = "MoonParts",
		MoonCard = "MoonCard",
		MoonScroller = "MoonScroller",
		GlassDaylight = "GlassDaylight",
		MoonGlass = "MoonGlass",
		MoonInput = "MoonInput",
		TopStackRules = "TopStackRules",
		TopStack = "TopStack",
		MoonPaneRules = "MoonPaneRules",
		MoonItemPaneView = "MoonItemPaneView",
		MoonItemPaneRules = "MoonItemPaneRules",
		MoonItemPane = "MoonItemPane",
		MoonPaneExtras = "MoonPaneExtras",
		MoonPaneCompact = "MoonPaneCompact",
		MoonPaneChrome = "MoonPaneChrome",
		MoonFade = "MoonFade",
		MoonPane = "MoonPane",
		MoonShopRules = "MoonShopRules",
		MoonContentRules = "MoonContentRules",
		MoonFactTab = "MoonFactTab",
		MoonAlbumPane = "MoonAlbumPane",
		MoonPreviewRules = "MoonPreviewRules",
		MoonPreview = "MoonPreview",
		MoonScrollRules = "MoonScrollRules",
		MoonHeadings = "MoonHeadings",
	}),
	Shared = table.freeze({
		Folder = "DalbitShared",
		PlaceNames = "PlaceNames",
	}),
})

export type PlayerNames = typeof(PlayerNames)

return PlayerNames
