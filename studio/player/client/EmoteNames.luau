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
--                                 LoadWait; and the wheel's look and play values). DanceClient reads them by these names
--   EmoteNames.Module.<m>      -- the player system's modules they require by name (PlayerNames.Module)
--   EmoteNames.Character.<c>   -- a character's parts they find (Roblox's names; Humanoid is its class name too;
--                                 PlayerNames.Roblox)
--   EmoteNames.Gui.<g>         -- the instances EmoteWheel makes
--   EmoteNames.Sticks.<v>      -- the Sticks remote's verbs besides the boolean toggle: Throw (then the aim, a Vector3)
--   EmoteNames.Club.<c>        -- the other systems' names DancePlay reads for the ECLIPSE set's music and the event's
--                                 state (they move with DancePlay.musicOf and eventOf to the club's ClubMusic):
--                                 ReplicatedStorage.SkySync, ClubLife's attributes EventAttribute and LockTick
--                                 (Kit.ClubLife.Client), the ClubRig script in the Model Rig and its Music value, and a
--                                 playlist player's Track and TrackStart (DalbitSound's SoundNames.Attr)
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
		-- the emote wheel's look and play values (EmoteWheel)
		Key = "Key",
		ButtonLabel = "ButtonLabel",
		EdgeSelf = "EdgeSelf",
		DisplayOrder = "DisplayOrder",
		WheelHeight = "WheelHeight",
		HubShare = "HubShare",
		RingShare = "RingShare",
		ChipShare = "ChipShare",
		MaxSlices = "MaxSlices",
		LabelShare = "LabelShare",
		LabelPad = "LabelPad",
		HubPageGap = "HubPageGap",
		HubPageShare = "HubPageShare",
		HubPagePad = "HubPagePad",
		ScreenMargin = "ScreenMargin",
		ButtonSize = "ButtonSize",
		ButtonGap = "ButtonGap",
		RowGap = "RowGap",
		Unit = "Unit",
		LabelHeight = "LabelHeight",
		ReferenceHeight = "ReferenceHeight",
		MinScale = "MinScale",
		MaxScale = "MaxScale",
		Priority = "Priority",
		FadeTime = "FadeTime",
		StopSpeed = "StopSpeed",
		StopStates = "StopStates",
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
		Button = "Button",
	}),
	Sticks = table.freeze({
		Throw = "Throw",
	}),
	Club = table.freeze({
		SkySync = "SkySync",
		EventAttribute = "EventAttribute",
		LockTick = "LockTick",
		ClubRig = "ClubRig",
		Rig = "Rig",
		Music = "Music",
		Track = "Track",
		TrackStart = "TrackStart",
	}),
})

return EmoteNames
