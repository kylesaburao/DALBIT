--!strict
-- The DANCE HUD's names (DanceHud and its DanceHud* modules): every string they use as a name, written here once, so
-- no DanceHud module writes one as a literal. Pure Luau: no Roblox API, so the offline test
-- (studio/club/tests/dancehud.luau) reads it and checks Config, Display and Emotes against Kit.
--
--   DanceHudNames.Config.<n>  -- attributes of ReplicatedStorage.ClubLife: Kit.ClubLife.Client's keys (ClubLife
--                             -- publishes them)
--   DanceHudNames.Geometry.<n> -- attributes of ReplicatedStorage.ClubLife that ClubLife.server sets itself: the club box
--                             -- and the vestibule in world space
--   DanceHudNames.Display.<n> -- attributes of ReplicatedStorage.DalbitDisplay: Kit.Display's keys
--   DanceHudNames.Emotes.<n>  -- attributes of ReplicatedStorage.DalbitPlayer.Emotes: Kit.Emotes' keys (Emotes.server
--                             -- publishes them)
--   DanceHudNames.Attr.<n>    -- attributes other scripts own: ClubShakeScale (the local player's, ClubShake reads it),
--                             -- GlowMin (the ClubRig script's) and Swell (the Rig model's, ClubRig writes it)
--   DanceHudNames.Inst.<n>    -- instances found or made by name: the folders, the character's parts, the club's rig,
--                             -- the GUI
--   DanceHudNames.Class.<n>   -- class names the HUD makes text instances of or tells children apart by
--   DanceHudNames.Role, .Ring, .Size -- HudText's words: Kit.Display's text roles, its ring roles and its text sizes
--   DanceHudNames.Word.<n>    -- the HUD's own words (HudText shows them in capitals)
--   DanceHudNames.AssetPrefix -- an uploaded animation's id prefix
--   DanceHudNames.Pending.<n> -- PENDING names another system owns that are not on this branch yet: ThrowVerb, the
--                             -- sticks remote's throw verb, is b3's EmoteNames.Sticks.Throw
--                             -- (ReplicatedStorage.DalbitPlayer.EmoteNames, b3-34-throw); once that lands it is read
--                             -- from EmoteNames (a typed require) and this entry goes
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudNames. Mirror of studio/club/client/DanceHudNames.luau in the
-- project folder.
local DanceHudNames = {}

DanceHudNames.Geometry = table.freeze({
	ClubMin = "ClubMin",
	ClubMax = "ClubMax",
	VestibuleMin = "VestibuleMin",
	VestibuleMax = "VestibuleMax",
})

DanceHudNames.Config = table.freeze({
	PanelColor = "PanelColor",
	LedColor = "LedColor",
	AccentColor = "AccentColor",
	StrokeThickness = "StrokeThickness",
	ScreenMargin = "ScreenMargin",
	ButtonSize = "ButtonSize",
	ButtonGap = "ButtonGap",
	PanelPadding = "PanelPadding",
	SectionGap = "SectionGap",
	RowGap = "RowGap",
	ChipHeight = "ChipHeight",
	ChipPaddingX = "ChipPaddingX",
	LabelHeight = "LabelHeight",
	KnobSize = "KnobSize",
	SliderHitHeight = "SliderHitHeight",
	InClubAttribute = "InClubAttribute",
	DisabledTransparency = "DisabledTransparency",
	HairlineTransparency = "HairlineTransparency",
	ActiveFillTransparency = "ActiveFillTransparency",
	FadeTime = "FadeTime",
	DisplayOrder = "DisplayOrder",
	PanelTransparency = "PanelTransparency",
	MoveColumns = "MoveColumns",
	Unit = "Unit",
	CornerRadius = "CornerRadius",
	EdgeName = "EdgeName",
	ReferenceHeight = "ReferenceHeight",
	MinScale = "MinScale",
	MaxScale = "MaxScale",
	ShakeSliderMin = "ShakeSliderMin",
	ShakeSliderMax = "ShakeSliderMax",
	ShakeSliderStep = "ShakeSliderStep",
	ShakeSliderDefault = "ShakeSliderDefault",
	SliderMin = "SliderMin",
	SliderMax = "SliderMax",
	SliderDefault = "SliderDefault",
	RandomMin = "RandomMin",
	RandomMax = "RandomMax",
	CheckInterval = "CheckInterval",
})

DanceHudNames.Display = table.freeze({
	EdgeButtons = "EdgeButtons",
	EdgePresence = "EdgePresence",
	EdgeOpenAttribute = "EdgeOpenAttribute",
})

DanceHudNames.Emotes = table.freeze({
	List = "List",
	DanceTabs = "DanceTabs",
	SpeedAttribute = "SpeedAttribute",
	SticksAttribute = "SticksAttribute",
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
	ClubShakeScale = "ClubShakeScale",
	GlowMin = "GlowMin",
	Swell = "Swell",
})

DanceHudNames.Inst = table.freeze({
	ClubLife = "ClubLife",
	Dalbit = "Dalbit",
	Building = "Building",
	DalbitDisplay = "DalbitDisplay",
	DalbitPlayer = "DalbitPlayer",
	Emotes = "Emotes",
	PlayerGui = "PlayerGui",
	Humanoid = "Humanoid",
	Animator = "Animator",
	Animate = "Animate",
	HumanoidRootPart = "HumanoidRootPart",
	ClubRig = "ClubRig",
	Rig = "Rig",
	Gui = "DanceHud",
})

DanceHudNames.Class = table.freeze({
	TextLabel = "TextLabel",
	TextButton = "TextButton",
	Animation = "Animation",
	ProximityPrompt = "ProximityPrompt",
	Model = "Model",
})

DanceHudNames.Role = table.freeze({
	Primary = "Primary",
	Secondary = "Secondary",
	Disabled = "Disabled",
})

DanceHudNames.Ring = table.freeze({
	Rest = "Rest",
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
})

DanceHudNames.AssetPrefix = "rbxassetid://"

-- PENDING: b3's EmoteNames.Sticks.Throw, retyped here until it lands on this branch (see the header)
DanceHudNames.Pending = table.freeze({
	ThrowVerb = "Throw",
})

return table.freeze(DanceHudNames)
