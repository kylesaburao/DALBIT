--!strict
-- The DANCE HUD's names (DanceHud and its DanceHud* modules): every string they use as a name, so no DanceHud module
-- writes one as a literal. The names other club files use too are ClubNames' (studio/club/client/ClubNames.luau),
-- re-exported here under this table's field names; the rest are written here once. Pure Luau: no Roblox API, so the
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
--                             -- GlowMin (the ClubRig script's), Swell (the Rig model's, ClubRig writes it) and
--                             -- PromptOff (the house prompt look's, set on the player's own pair prompt)
--   DanceHudNames.Inst.<n>    -- instances found or made by name: the folders, the character's parts, the club's rig,
--                             -- the GUI
--   DanceHudNames.Class.<n>   -- class names the HUD makes text instances of or tells children apart by
--   DanceHudNames.Role, .Ring, .Size -- HudText's words: Kit.Display's text roles, its ring roles and its text sizes
--   DanceHudNames.Word.<n>    -- the HUD's own words (HudText shows them in capitals)
--   DanceHudNames.AssetPrefix -- an uploaded animation's id prefix
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudNames. Mirror of studio/club/client/DanceHudNames.luau in the
-- project folder.
local ClubNames = require("./ClubNames")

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
	NotchHeight = "NotchHeight",
	NotchTransparency = "NotchTransparency",
	ThumbRestTransparency = "ThumbRestTransparency",
	ReadoutDecimals = "ReadoutDecimals",
	SpeedTickStep = "SpeedTickStep",
	ShakeTickStep = "ShakeTickStep",
	TabHeight = "TabHeight",
	TrackPadding = "TrackPadding",
	TrackRadius = "TrackRadius",
	RowActionWidth = "RowActionWidth",
	SwitchWidth = "SwitchWidth",
	SwitchHeight = "SwitchHeight",
	SwitchThumb = "SwitchThumb",
	RailHeight = "RailHeight",
	IconSmall = "IconSmall",
	IconStroke = "IconStroke",
})

DanceHudNames.Display = table.freeze({
	EdgeButtons = "EdgeButtons",
	EdgePresence = "EdgePresence",
	EdgeOpenAttribute = "EdgeOpenAttribute",
	Hairline = "Hairline",
	RuleTransparency = "RuleTransparency",
	TrackFillTransparency = "TrackFillTransparency",
	TrackBorderTransparency = "TrackBorderTransparency",
	RailFillTransparency = "RailFillTransparency",
	RailBorderTransparency = "RailBorderTransparency",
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
	ClubShakeScale = ClubNames.Player.ClubShakeScale,
	GlowMin = "GlowMin",
	Swell = ClubNames.Signal.Swell,
	-- a ProximityPrompt's: true leaves it to its maker, not the house prompt look (b3's HudNames.Attr.PromptOff; read
	-- it from HudNames when that lands)
	PromptOff = "PromptOff",
})

DanceHudNames.Inst = table.freeze({
	ClubLife = ClubNames.Inst.ClubLife,
	Dalbit = "Dalbit",
	Building = "Building",
	DalbitDisplay = "DalbitDisplay",
	DalbitPlayer = "DalbitPlayer",
	Emotes = "Emotes",
	EmoteNames = "EmoteNames",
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
	Times = "X", -- after a slider's readout and its rail's labels: a plain capital X
})

DanceHudNames.AssetPrefix = "rbxassetid://"

return table.freeze(DanceHudNames)
