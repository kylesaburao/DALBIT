--!strict
-- The Probe tool's names (brief 70 item 2, tool 2): every instance, class and default value PlayKitProbe,
-- PlayKitProbeClient and PlayKitProbeRead use, so none writes one as a literal. Pure Luau, no Roblox API; one of the
-- modules stageClient copies to the client (PlayKitNames.ClientModules).
--   PlayKitProbeNames.Source.<s>   where each owning names module is found in ReplicatedStorage, a { folder, module }
--                                  path: the Kit and BuildNames (DalbitShared), SoundNames, LiftNames and ClubNames.
--                                  These locate the names modules themselves, so they can't be read from them
--   PlayKitProbeNames.Class.<c>    the classes the tool tests with IsA or finds by class
--   PlayKitProbeNames.Service.<s>  the services' names (a path's first segment can name one)
--   PlayKitProbeNames.Default.<d>  PAGE_LIMIT (rows per page), MUSIC_GAP (seconds between the two music samples), and
--                                  GAME_ROOT (a path's optional first segment naming the data model, dropped)
-- Test: none of its own (constants; tests/playkit_probe_rules.luau reads it). ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitProbeNames. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeNames.luau.

export type Source = { folder: string, module: string }

return table.freeze({
	Source = table.freeze({
		Kit = table.freeze({ folder = "DalbitShared", module = "Kit" }),
		BuildNames = table.freeze({ folder = "DalbitShared", module = "BuildNames" }),
		Sound = table.freeze({ folder = "DalbitSound", module = "SoundNames" }),
		Lifts = table.freeze({ folder = "DalbitLifts", module = "LiftNames" }),
		Club = table.freeze({ folder = "DalbitClub", module = "ClubNames" }),
	}),
	Class = table.freeze({
		Sound = "Sound",
		AudioPlayer = "AudioPlayer",
		ProximityPrompt = "ProximityPrompt",
		Attachment = "Attachment",
		BasePart = "BasePart",
		Model = "Model",
		ScreenGui = "ScreenGui",
		GuiObject = "GuiObject",
		GuiButton = "GuiButton",
		TextLabel = "TextLabel",
		TextButton = "TextButton",
	}),
	Service = table.freeze({
		ReplicatedStorage = "ReplicatedStorage",
		Workspace = "Workspace",
	}),
	Default = table.freeze({
		PAGE_LIMIT = 20,
		MUSIC_GAP = 0.5,
		GAME_ROOT = "game",
	}),
})
