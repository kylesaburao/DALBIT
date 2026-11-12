--!strict
-- Photo mode's names (README section 28; Kit.PhotoMode): every name PhotoMode.server and PhotoCamera find or make, so
-- neither writes one as a literal. They require their modules by path (require("./PhotoRules")), which keeps the
-- modules' types. Pure Luau: no Roblox API, so the offline tests read it too. Its own names are the camera's GUI and
-- render step; the rest re-export PlayerNames' (the player system's shared names), under the keys its readers use.
--   PhotoNames.Config        the Configuration PhotoMode.server publishes beside it (Kit.PhotoMode as attributes):
--                            PlayerNames.Config.PhotoMode
--   PhotoNames.Inst.<i>      what PhotoCamera makes: its ScreenGui, the overlay and its pieces (the top plate, its
--                            controls row and SPEED and FOV groups, the hint, the touch plates); the PHOTO disc is
--                            EdgeDisc's, named by its Kit.Display.EdgeButtons name (EdgeSelf)
--   PhotoNames.Look.<f>      the fields of a Filters entry (text, order, the effect's values) or a Frames entry
--   PhotoNames.Frame.<f>     the keys of Kit.PhotoMode.Frames
--   PhotoNames.Loading.<l>   the loading screen's wordmark lines (Kit.Loading's Korean and Latin), read for the stamp
--   PhotoNames.RenderStep    PhotoCamera's render step binding
--   PhotoNames.Attr.<a>      the Configuration's attributes PhotoCamera reads: Kit.PhotoMode's keys (with the spacing
--                            system Kit.displaySpacing copies in), each under its own name
--   PhotoNames.Prop.<p>      the Roblox properties PhotoCamera and PhotoHold follow (their changed signals)
--   PhotoNames.Held.<c>      the classes of PlayerGui's children photo mode holds off (PhotoHold): ScreenGui (the
--                            screen HUDs) and BillboardGui (the HUD's world markers: the party's YOUR TABLE, the seat
--                            labels); a SurfaceGui is a world display and stays
--   PhotoNames.Roblox.<r>    Roblox's own names PhotoCamera finds (PlayerNames.Roblox): PlayerGui (a player's child),
--                            Humanoid (a class)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoNames. Mirror of studio/player/client/PhotoNames.luau in the
-- project folder.

local PlayerNames = require("./PlayerNames")

local PhotoNames = {}

PhotoNames.Config = PlayerNames.Config.PhotoMode

PhotoNames.Inst = table.freeze({
	Gui = "PhotoMode",
	Overlay = "Overlay",
	Top = "Top",
	Plate = "Plate",
	Controls = "Controls",
	Speed = "Speed",
	Fov = "Fov",
	Hint = "Hint",
	Fly = "Fly",
	Keys = "Keys",
	TouchHint = "TouchHint",
	Filters = "Filters",
	Frames = "Frames",
	Shot = "Shot",
	Stamp = "Stamp",
	Effect = "PhotoFilter",
	Bloom = "PhotoFilterBloom",
})

PhotoNames.RenderStep = "PhotoCamera"

PhotoNames.Attr = table.freeze({
	Attribute = "Attribute",
	ButtonGap = "ButtonGap",
	ButtonSize = "ButtonSize",
	ButtonText = "ButtonText",
	ChipPaddingX = "ChipPaddingX",
	ControlRuleLength = "ControlRuleLength",
	CornerRadius = "CornerRadius",
	DisplayOrder = "DisplayOrder",
	Down = "Down",
	DownText = "DownText",
	EdgeSelf = "EdgeSelf",
	ExitText = "ExitText",
	Faster = "Faster",
	FlyKeyWidth = "FlyKeyWidth",
	FovMax = "FovMax",
	FovMin = "FovMin",
	FovStep = "FovStep",
	FovText = "FovText",
	FovValueWidth = "FovValueWidth",
	GroupPaddingX = "GroupPaddingX",
	HintLine = "HintLine",
	HintUnit = "HintUnit",
	Keep = "Keep",
	Key = "Key",
	KeyCapSize = "KeyCapSize",
	KeyClose = "KeyClose",
	KeyHeight = "KeyHeight",
	KeyOpen = "KeyOpen",
	KeysHint = "KeysHint",
	LabelHeight = "LabelHeight",
	LiftAttribute = "LiftAttribute",
	LookFov = "LookFov",
	MaxScale = "MaxScale",
	MinScale = "MinScale",
	MouseLook = "MouseLook",
	PadDeadzone = "PadDeadzone",
	PadDown = "PadDown",
	PadLook = "PadLook",
	PadUp = "PadUp",
	PitchMax = "PitchMax",
	Radius = "Radius",
	ReferenceHeight = "ReferenceHeight",
	RenderAfter = "RenderAfter",
	RowGap = "RowGap",
	ScreenMargin = "ScreenMargin",
	SectionGap = "SectionGap",
	Slower = "Slower",
	Speed = "Speed",
	SpeedMax = "SpeedMax",
	SpeedMin = "SpeedMin",
	SpeedStep = "SpeedStep",
	SpeedText = "SpeedText",
	SpeedValueWidth = "SpeedValueWidth",
	TapSlop = "TapSlop",
	TapTime = "TapTime",
	TargetSpacing = "TargetSpacing",
	TouchHint = "TouchHint",
	TouchLook = "TouchLook",
	Unit = "Unit",
	Up = "Up",
	UpText = "UpText",
	ValueFormat = "ValueFormat",
	PassAttribute = "PassAttribute",
	StaffAttribute = "StaffAttribute",
	PassRobuxName = "PassRobuxName",
	PassText = "PassText",
	PriceFormat = "PriceFormat",
	FilterText = "FilterText",
	FrameText = "FrameText",
	StampText = "StampText",
	LabelWidth = "LabelWidth",
	Filters = "Filters",
	Frames = "Frames",
	FrameInk = "FrameInk",
	FramePaper = "FramePaper",
	FrameCardInset = "FrameCardInset",
	FrameCardStroke = "FrameCardStroke",
	FrameCardRadius = "FrameCardRadius",
	FrameStrip = "FrameStrip",
	FrameHoles = "FrameHoles",
	FrameHoleHeight = "FrameHoleHeight",
	FrameHoleWidth = "FrameHoleWidth",
	FrameHoleRadius = "FrameHoleRadius",
	FrameInstantSide = "FrameInstantSide",
	FrameInstantBottom = "FrameInstantBottom",
	FrameBorder = "FrameBorder",
	StampMargin = "StampMargin",
	StampGap = "StampGap",
	StampKoreanSize = "StampKoreanSize",
	StampLatinSize = "StampLatinSize",
})

-- the fields of one entry of Kit.PhotoMode.Filters or Frames (a child Configuration's attributes)
PhotoNames.Look = table.freeze({
	Chip = "Chip",
	Order = "Order",
	Brightness = "Brightness",
	Contrast = "Contrast",
	Saturation = "Saturation",
	Tint = "Tint",
	BloomIntensity = "BloomIntensity",
	BloomSize = "BloomSize",
	BloomThreshold = "BloomThreshold",
})

-- the keys of Kit.PhotoMode.Frames
PhotoNames.Frame = table.freeze({
	Photocard = "Photocard",
	Filmstrip = "Filmstrip",
	Instant = "Instant",
	BlackBorder = "BlackBorder",
})

-- the loading screen's wordmark source: its attributes on Kit.Display's child Configuration (PlaceNames.DisplayLoading)
PhotoNames.Loading = table.freeze({
	Korean = "Korean",
	Latin = "Latin",
})

PhotoNames.Prop = table.freeze({
	Enabled = "Enabled",
	AbsoluteSize = "AbsoluteSize",
	ViewportSize = "ViewportSize",
	CameraType = "CameraType",
	CurrentCamera = "CurrentCamera",
})

-- the layer collectors in PlayerGui photo mode holds off: the screen HUDs and the HUD's world markers
PhotoNames.Held = table.freeze({
	ScreenGui = "ScreenGui",
	BillboardGui = "BillboardGui",
})

PhotoNames.Roblox = table.freeze({
	PlayerGui = PlayerNames.Roblox.PlayerGui,
	Humanoid = PlayerNames.Roblox.Humanoid,
})

return table.freeze(PhotoNames)
