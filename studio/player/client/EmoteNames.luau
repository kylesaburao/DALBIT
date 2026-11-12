--!strict
-- The emotes' names (Kit.Emotes; Emotes.server, EmoteWheel): every string the emote and dance scripts use as a name,
-- so none writes one as a literal. Pure Luau, no Roblox API.
-- Its own names are the emotes' (the Configuration's attributes, the wheel's GUI, the Sticks verbs); the rest re-export
-- PlayerNames' (the player system's shared names), under the keys its readers use.
--   EmoteNames.Config          -- Emotes.server's Configuration under ReplicatedStorage.DalbitPlayer
--                                 (PlayerNames.Config.Emotes)
--   EmoteNames.Attr.<a>        -- its attributes the clients read: the JSON ones (List, Groups, DanceTabs), which
--                                 Emotes.server builds, and the Kit.Emotes keys it publishes under their own names (the
--                                 protocol's: the remotes' names, the Player attributes' names, the tempo prefixes and
--                                 LoadWait; and the wheel's button and play values). DanceClient reads them by these names
--   EmoteNames.State.<s>       -- the character attributes Emotes.server sets: DancingAttribute, a boolean, true while a
--                                 dance (not an emote) plays and false otherwise (the server's DanceSession knows)
--   EmoteNames.Module.<m>      -- the player system's modules they require by name (PlayerNames.Module)
--   EmoteNames.Character.<c>   -- a character's parts they find (Roblox's names; Humanoid is its class name too;
--                                 PlayerNames.Roblox)
--   EmoteNames.Gui.<g>         -- the instances EmoteWheel makes: its two ScreenGuis (Screen, the EMOTE disc's;
--                                 SheetScreen, the open wheel's and its sheet's) and their pieces (its EMOTE disc is
--                                 EdgeDisc's, named by its Kit.Display.EdgeButtons name, Attr.EdgeSelf)
--   EmoteNames.Action.<a>      -- the ContextActionService actions EmoteWheel binds: Page (the page keys, while open)
--   EmoteNames.Sticks.<v>      -- the Sticks remote's verbs besides the boolean toggle: Throw (then the aim, a Vector3)
--   EmoteNames.Cheers.<v>      -- the Cheers remote's replies (CHEERS TO ALL, Kit.Emotes.RemoteCheers): Glass (the real
--                                 glass is raised through the food's toast, so the client plays nothing) or Empty (the
--                                 client plays the emote as it is, the empty-hand version)
-- Other systems' names (the club's, the sky's, the sound's, the build's) are their owners'; DancePlay reads them there.
-- A script finds this module by its own name (and a server script the folder it is in), written once in that script.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EmoteNames. Mirror of studio/player/client/EmoteNames.luau in the
-- project folder.

local PlayerNames = require("./PlayerNames")
local MODULE, ROBLOX = PlayerNames.Module, PlayerNames.Roblox

local EmoteNames = table.freeze({
	Config = PlayerNames.Config.Emotes,
	Attr = table.freeze({
		List = "List",
		Groups = "Groups",
		DanceTabs = "DanceTabs",
		-- the dance protocol (DanceClient.Protocol)
		SpeedAttribute = "SpeedAttribute",
		SticksAttribute = "SticksAttribute",
		PairPromptName = "PairPromptName",
		TempoPrefix = "TempoPrefix",
		CueMapPrefix = "CueMapPrefix",
		LoadWait = "LoadWait",
		RemotePlaying = "RemotePlaying",
		RemoteStart = "RemoteStart",
		RemoteSolo = "RemoteSolo",
		RemoteStop = "RemoteStop",
		RemoteSticks = "RemoteSticks",
		RemoteEmote = "RemoteEmote",
		RemoteCheers = "RemoteCheers",
		CheersEmote = "CheersEmote",
		-- the emote wheel's button and play values (EmoteWheel; its drawing values are the client Kit's Kit.Emotes)
		Key = "Key",
		ButtonLabel = "ButtonLabel",
		EdgeSelf = "EdgeSelf",
		DisplayOrder = "DisplayOrder",
		MaxSlices = "MaxSlices",
		-- not a published value (Kit.Emotes has none of this name): studio/player/tests/dance_client.luau reads it as an
		-- absent value's name
		WheelHeight = "WheelHeight",
		ScreenMargin = "ScreenMargin",
		ButtonSize = "ButtonSize",
		ButtonGap = "ButtonGap",
		RowGap = "RowGap",
		TargetSpacing = "TargetSpacing",
		ReferenceHeight = "ReferenceHeight",
		MinScale = "MinScale",
		MaxScale = "MaxScale",
		Priority = "Priority",
		FadeTime = "FadeTime",
		StopSpeed = "StopSpeed",
		StopStates = "StopStates",
	}),
	State = table.freeze({
		DancingAttribute = "Dancing",
	}),
	Module = table.freeze({
		EmoteList = MODULE.EmoteList,
		DanceSession = MODULE.DanceSession,
		Wheel = MODULE.Wheel,
		EmotePages = MODULE.EmotePages,
		DancePlay = MODULE.DancePlay,
		DanceClient = MODULE.DanceClient,
		EdgeSlot = MODULE.EdgeSlot,
		HudText = MODULE.HudText,
		ProfileState = MODULE.ProfileState,
	}),
	Character = table.freeze({
		Humanoid = ROBLOX.Humanoid,
		RootPart = ROBLOX.HumanoidRootPart,
		Animator = ROBLOX.Animator,
		Animate = ROBLOX.Animate,
		PlayerGui = ROBLOX.PlayerGui,
	}),
	Gui = table.freeze({
		Screen = "EmoteWheel",
		Sheet = "Sheet",
		Wheel = "Wheel",
		Hub = "Hub",
		SheetScreen = "EmoteSheet",
		PageHint = "PageHint",
	}),
	Action = table.freeze({
		Page = "EmoteWheelPage",
	}),
	Sticks = table.freeze({
		Throw = "Throw",
	}),
	Cheers = table.freeze({
		Glass = "Glass",
		Empty = "Empty",
	}),
})

return EmoteNames
