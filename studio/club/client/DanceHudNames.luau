--!strict
-- The DANCE HUD's names (DanceHud and its DanceHud* modules): every string they use as a name, so no DanceHud module
-- writes one as a literal. The names other club files use too are ClubNames' (studio/club/client/ClubNames.luau) or,
-- for the club's rig, RaveRigNames', re-exported here under this table's field names; the rest are written here once. Pure Luau: no Roblox API, so the
-- offline test (studio/club/tests/dancehud.luau) reads it and checks Config, Display and Emotes against Kit.
--
--   DanceHudNames.Config.<n>  -- attributes of ReplicatedStorage.ClubLife: Kit.ClubLife.Client's keys (ClubLife
--                             -- publishes them), the house spacing system's sizes among them (Kit.displaySpacing)
--   DanceHudNames.Geometry.<n> -- attributes of ReplicatedStorage.ClubLife that ClubLife.server sets itself: the club box
--                             -- and the vestibule in world space
--   DanceHudNames.Display.<n> -- attributes of ReplicatedStorage.DalbitDisplay: Kit.Display's keys
--   DanceHudNames.Emotes.<n>  -- attributes of ReplicatedStorage.DalbitPlayer.Emotes: Kit.Emotes' keys (Emotes.server
--                             -- publishes them)
--   DanceHudNames.Attr.<n>    -- attributes other scripts own: ClubShakeScale (the local player's, ClubShake reads it),
--                             -- GlowMin (the ClubRig script's) and Swell (the Rig model's, ClubRig writes it); and
--                             -- the HUD's own VenueHere (the local player's: the show venue id they are in, unset
--                             -- outside; DanceHudVenue writes it)
--   DanceHudNames.Inst.<n>    -- instances found or made by name: the folders, the character's parts, the club's rig,
--                             -- the GUI
--   DanceHudNames.Class.<n>   -- class names the HUD makes text instances of or tells children apart by
--   DanceHudNames.Role, .Size -- HudText's words: Kit.Display's text roles and its text sizes
--   DanceHudNames.Word.<n>    -- the HUD's own words (HudText shows them in capitals)
--   DanceHudNames.AssetPrefix -- an uploaded animation's id prefix
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudNames. Mirror of studio/club/client/DanceHudNames.luau in the
-- project folder.
local ClubNames = require("./ClubNames")
local RaveRigNames = require("./RaveRigNames")

local DanceHudNames = {}

DanceHudNames.Geometry = table.freeze({
	ClubMin = ClubNames.Geometry.ClubMin,
	ClubMax = ClubNames.Geometry.ClubMax,
	VestibuleMin = ClubNames.Geometry.VestibuleMin,
	VestibuleMax = ClubNames.Geometry.VestibuleMax,
})

DanceHudNames.Config = table.freeze({
	PanelColor = "PanelColor",
	LedColor = "LedColor",
	AccentColor = "AccentColor",
	ScreenMargin = "ScreenMargin",
	ButtonSize = "ButtonSize",
	ButtonGap = "ButtonGap",
	PanelPadding = "PanelPadding",
	SectionGap = "SectionGap",
	RowGap = "RowGap",
	ChipHeight = "ChipHeight",
	ChipPaddingX = "ChipPaddingX",
	LabelHeight = "LabelHeight",
	InClubAttribute = "InClubAttribute",
	FadeTime = "FadeTime",
	DisplayOrder = "DisplayOrder",
	PanelTransparency = "PanelTransparency",
	MoveColumns = "MoveColumns",
	CornerRadius = "CornerRadius",
	EdgeName = "EdgeName",
	ReferenceHeight = "ReferenceHeight",
	MinScale = "MinScale",
	MaxScale = "MaxScale",
	ShakeSliderMin = "ShakeSliderMin",
	ShakeSliderMax = "ShakeSliderMax",
	ShakeSliderStep = "ShakeSliderStep",
	ShakeSliderDefault = ClubNames.Config.ShakeSliderDefault,
	SliderMin = "SliderMin",
	SliderMax = "SliderMax",
	SliderDefault = "SliderDefault",
	RandomMin = "RandomMin",
	RandomMax = "RandomMax",
	CheckInterval = "CheckInterval",
	PanelWidth = "PanelWidth",
	ScrollGutter = "ScrollGutter",
	BorderThickness = "BorderThickness",
	PanelEdgeTransparency = "PanelEdgeTransparency",
	ScrollBarWidth = "ScrollBarWidth",
	ScrollBarTransparency = "ScrollBarTransparency",
	ReadoutDecimals = "ReadoutDecimals",
	SpeedTickStep = "SpeedTickStep",
})

DanceHudNames.Display = table.freeze({
	EdgeButtons = "EdgeButtons",
	EdgePresence = "EdgePresence",
	EdgeOpenAttribute = "EdgeOpenAttribute",
	EdgeBoxAttribute = "EdgeBoxAttribute",
})

DanceHudNames.Emotes = table.freeze({
	List = "List",
	DanceTabs = "DanceTabs",
	SpeedAttribute = "SpeedAttribute",
	SticksAttribute = "SticksAttribute",
	SticksSettle = "SticksSettle",
	PairPromptName = "PairPromptName",
	RemotePlaying = "RemotePlaying",
	RemoteSticks = "RemoteSticks",
	RemoteStart = "RemoteStart",
	RemoteSolo = "RemoteSolo",
	RemoteStop = "RemoteStop",
	TempoPrefix = "TempoPrefix",
	CueMapPrefix = "CueMapPrefix",
	LoadWait = "LoadWait",
})

DanceHudNames.Attr = table.freeze({
	ClubShakeScale = ClubNames.Player.ClubShakeScale,
	GlowMin = RaveRigNames.RigAttr.GlowMin,
	Swell = ClubNames.Signal.Swell,
	VenueHere = "DanceVenueHere",
})

DanceHudNames.Inst = table.freeze({
	ClubLife = ClubNames.Inst.ClubLife,
	Dalbit = RaveRigNames.Place.Root,
	Building = RaveRigNames.Place.Building,
	DalbitDisplay = "DalbitDisplay",
	DalbitPlayer = "DalbitPlayer",
	Emotes = "Emotes",
	EmoteNames = "EmoteNames",
	PlayerGui = "PlayerGui",
	Humanoid = "Humanoid",
	Animator = "Animator",
	Animate = "Animate",
	HumanoidRootPart = "HumanoidRootPart",
	ClubRig = RaveRigNames.Rig.Script,
	Rig = RaveRigNames.Rig.Model,
	Gui = "DanceHud",
})

DanceHudNames.Class = table.freeze({
	TextLabel = "TextLabel",
	Animation = "Animation",
	ProximityPrompt = "ProximityPrompt",
	Model = "Model",
})

DanceHudNames.Role = table.freeze({
	Primary = "Primary",
	Disabled = "Disabled",
})

DanceHudNames.Size = table.freeze({
	Chip = "Chip",
	Label = "Label",
})

DanceHudNames.Word = table.freeze({
	Dance = "Dance",
	Random = "Random",
	Glowsticks = "Glowsticks",
	Speed = "Speed",
	Shake = "Shake",
	Throw = "Throw",
	Times = "X", -- after the speed slider's readout and its rail's labels: a plain capital X
	Percent = "%", -- after the shake slider's readout: its share of the tuned shake
})

DanceHudNames.AssetPrefix = "rbxassetid://"

return table.freeze(DanceHudNames)
