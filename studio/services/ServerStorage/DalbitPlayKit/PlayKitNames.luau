--!strict
-- The PlayKit's names (brief 70 item 2): every instance, attribute and kind name the kit's modules use, so none
-- writes one as a literal. Pure Luau, no Roblox API; one of the modules stageClient copies to the client (PlayKit's
-- header).
--   PlayKitNames.RunFolder         the run's Folder under ServerStorage (PlayKitRun): its attributes hold the run's state
--   PlayKitNames.UndoFolder        the Folder in the run folder holding the undo records (PlayKitUndo)
--   PlayKitNames.ClientFolder      the Folder stageClient makes in the player's PlayerGui, holding the client modules
--   PlayKitNames.ClientModules     the modules stageClient copies into it, in a list (each one's requires are among them)
--   PlayKitNames.Attr.<a>          OpenedAt (on the run folder and the client folder: the run's mark, epoch seconds,
--                                  LogService's clock), and on an undo record: Seq (its order), Kind (an UndoKind),
--                                  Field (the attribute or property name), HadOld (whether there was an old value), Old
--                                  (the old value when it fits an attribute)
--   PlayKitNames.Ref.<r>           an undo record's ObjectValue children: Target (the instance it acts on), OldRef (the old
--                                  value when it is an Instance)
--   PlayKitNames.UndoKind.<k>      Attribute (restore an attribute), Property (restore a property), Destroy (destroy an
--                                  instance)
--   PlayKitNames.LogKind.<k>       a log entry's kind (PlayKitNoise): Error, Warning, Info
--   PlayKitNames.Part.<p>          the character's root part name (HumanoidRootPart)
--   PlayKitNames.Class.<c>         the classes the kit finds by class: PlayerGui
--   PlayKitNames.CueApplyWaitS     seconds PlayKitSky.sky waits for the sky's server to stamp CueAt before it replies
-- Test: none of its own (constants; the tests in tests/ read it). ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitNames. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitNames.luau.

export type UndoKind = "Attribute" | "Property" | "Destroy"
export type LogKind = "Error" | "Warning" | "Info"

return table.freeze({
	RunFolder = "DalbitPlayKitRun",
	UndoFolder = "Undo",
	ClientFolder = "DalbitPlayKitClient",
	ClientModules = table.freeze({
		"PlayKitClient",
		"PlayKitGuard",
		"PlayKitHud",
		"PlayKitHudRules",
		"PlayKitJson",
		"PlayKitLog",
		"PlayKitNames",
		"PlayKitNoise",
		"PlayKitProbeClient",
		"PlayKitProbeNames",
		"PlayKitProbeRead",
		"PlayKitProbeRules",
		"PlayKitStaged",
		"PlayKitAudio",
		"PlayKitAudioRules",
		"PlayKitStream",
		"PlayKitStreamRules",
		"PlayKitRecipeClient",
		"PlayKitRecipeCoordClient",
		"PlayKitRecipeCoordLanding",
		"PlayKitRecipeCoordLimits",
		"PlayKitRecipeCoordRules",
		"PlayKitRecipeMixerClient",
		"PlayKitRecipeNames",
		"PlayKitRecipeRules",
		"PlayKitRecipeSnap",
	}),
	Attr = table.freeze({
		OpenedAt = "OpenedAt",
		Seq = "Seq",
		Kind = "Kind",
		Field = "Field",
		HadOld = "HadOld",
		Old = "Old",
	}),
	Ref = table.freeze({
		Target = "Target",
		OldRef = "OldRef",
	}),
	UndoKind = table.freeze({
		Attribute = "Attribute" :: UndoKind,
		Property = "Property" :: UndoKind,
		Destroy = "Destroy" :: UndoKind,
	}),
	LogKind = table.freeze({
		Error = "Error" :: LogKind,
		Warning = "Warning" :: LogKind,
		Info = "Info" :: LogKind,
	}),
	CueApplyWaitS = 5, -- the same bound as PlayKitGo's StreamWaitS: the server applies a cue within a few frames
	Part = table.freeze({
		Root = "HumanoidRootPart",
	}),
	Class = table.freeze({
		PlayerGui = "PlayerGui",
	}),
})
