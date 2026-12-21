--!strict
-- The shared HUD components' look (docs/detail-notes/36/hud-components.md, "HudLook"): the one module that names the
-- Kit.Display attributes (ReplicatedStorage.DalbitDisplay) the components read, and the small draw helpers they share.
-- No literal fallback: a value Kit.Display lacks is an error naming it.
-- API:
--   HudLook.screen(compact)   immutable screen type, metrics, surfaces and motion in device px and seconds
--   HudLook.Name.<n>          every Kit.Display attribute name the components read
--   HudLook.number(name)      a number attribute (a px size at ReferenceHeight, a transparency or seconds)
--   HudLook.color(name)       a Color3 attribute
--   HudLook.text(name)        a string attribute
--   HudLook.textLook(role)    a text role's colour and transparency (Kit.Display's Text<Role> and
--                             Text<Role>Transparency; a HudText.Role name)
--   HudLook.corner(gui, radiusPx?) -> UICorner: radiusPx px corners, or fully round when nil
--   HudLook.stroke(gui, colour, transparency, width) -> UIStroke round gui's border (never round its text)
--   HudLook.role(role) -> ButtonRoles.Tokens: a button role's tokens (HudNames.ButtonRole; Kit.Display's
--                              Button<Role><Token>, named by ButtonRoles.attr)
--   HudLook.tier(tier) -> HudTypes.TierLook: a text tier's (HudNames.Tier) text size name and text role at full strength
--                              (Kit.Display's Tier<Name>Size and Tier<Name>Role)
--   HudLook.iconPx(size) -> px: an icon size (HudNames.IconSize: S IconSmall, M IconMedium, Default IconRegular,
--                              L IconLarge) or a px number as it is
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudLook. Mirror of studio/player/client/HudLook.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ButtonRoles = require("./ButtonRoles")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")
local PlayerNames = require("./PlayerNames")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local look = ReplicatedStorage:WaitForChild(P.Display) -- Kit.Display, the house UI kit

local HudLook = {}

HudLook.Name = table.freeze({
	ScreenReduceMotion = "ScreenReduceMotion",
	-- the faces
	HudFont = "HudFont",
	HudFontWeight = "HudFontWeight",
	LabelFont = "LabelFont",
	LabelFontWeight = "LabelFontWeight",
	-- colours
	Led = "Led",
	Glass = "Glass",
	Button = "Button",
	Ring = "Ring",
	InvertInk = "InvertInk",
	RingDisabled = "RingDisabled", -- an unavailable button's ring, whatever its role
	PlatePanel = "PlatePanel",
	PlateSolid = "PlateSolid",
	-- strengths (transparencies)
	GlassTransparency = "GlassTransparency",
	ButtonTransparency = "ButtonTransparency",
	RingLitTransparency = "RingLitTransparency",
	RingTransparency = "RingTransparency",
	RingDisabledTransparency = "RingDisabledTransparency",
	TextSecondaryTransparency = "TextSecondaryTransparency",
	TextDisabledTransparency = "TextDisabledTransparency",
	PlateSolidTransparency = "PlateSolidTransparency",
	RuleTransparency = "RuleTransparency",
	TrackFillTransparency = "TrackFillTransparency",
	TrackBorderTransparency = "TrackBorderTransparency",
	CancelFillTransparency = "CancelFillTransparency",
	HighlightTransparency = "HighlightTransparency",
	HoverRingTransparency = "HoverRingTransparency",
	KeyRingTransparency = "KeyRingTransparency",
	FieldRingTransparency = "FieldRingTransparency",
	RailFillTransparency = "RailFillTransparency",
	RailBorderTransparency = "RailBorderTransparency",
	-- an accent's fill inside a chip (HudChips.fill)
	AccentFillTransparency = "AccentFillTransparency",
	SelectedFillTransparency = "SelectedFillTransparency", -- a selected tab's or list option's Led tint
	PendingRingLowTransparency = "PendingRingLowTransparency", -- a pending outline's faint end (HudPulse)
	StripGlowTransparency = "StripGlowTransparency", -- the LED strip's faint glow line
	-- label insets
	TagPaddingX = "TagPaddingX",
	KeyPaddingX = "KeyPaddingX",
	PillLargePaddingX = "PillLargePaddingX",
	StripPaddingX = "StripPaddingX",
	-- line widths
	RingWidth = "RingWidth",
	Hairline = "Hairline",
	IconStroke = "IconStroke",
	-- spacing and sizes (px at ReferenceHeight)
	Unit = "Unit",
	ScreenMargin = "ScreenMargin",
	ReferenceHeight = "ReferenceHeight",
	MinScale = "MinScale",
	ButtonGap = "ButtonGap",
	MaxScale = "MaxScale",
	RowGap = "RowGap",
	TargetSpacing = "TargetSpacing",
	SectionGap = "SectionGap",
	PanelPadding = "PanelPadding",
	LabelHeight = "LabelHeight",
	ListLineHeight = "ListLineHeight",
	ValueRowHeight = "ValueRowHeight",
	CornerRadius = "CornerRadius",
	ButtonSize = "ButtonSize",
	KnobSize = "KnobSize",
	ChipHeight = "ChipHeight",
	ChipPaddingX = "ChipPaddingX",
	RowActionWidth = "RowActionWidth",
	PillSmallHeight = "PillSmallHeight",
	PillToastHeight = "PillToastHeight",
	KeyCapSize = "KeyCapSize",
	KeyCapRadius = "KeyCapRadius",
	ButtonFocusGap = "ButtonFocusGap", -- a gamepad focus ring's px outside its button
	TagHeight = "TagHeight",
	StripHeight = "StripHeight",
	TabHeight = "TabHeight",
	MainButtonHeight = "MainButtonHeight", -- a view's main action (Primary, SpendMain, RobuxMain)
	TargetHeight = "TargetHeight", -- every other target: a ring button, a tab, a track option
	TrackPadding = "TrackPadding",
	TrackRadius = "TrackRadius",
	ListRadius = "ListRadius",
	OptionHeight = "OptionHeight",
	OptionRows = "OptionRows",
	ScrollBarWidth = "ScrollBarWidth",
	ScrollThumbMin = "ScrollThumbMin", -- the list box's scrollbar thumb's least share of the bar (0..1)
	StepperButtonWidth = "StepperButtonWidth",
	SwitchWidth = "SwitchWidth",
	SwitchHeight = "SwitchHeight",
	SwitchThumb = "SwitchThumb",
	RailHeight = "RailHeight",
	SliderHitHeight = "SliderHitHeight", -- a slider's touch band; its rail sits across it
	IconSmall = "IconSmall",
	IconMedium = "IconMedium",
	IconRegular = "IconRegular",
	IconLarge = "IconLarge",
	TitleTextSize = "TitleTextSize",
	ChipTextSize = "ChipTextSize",
	-- measuring a text (HudText.width)
	MeasureTries = "MeasureTries",
	TextAdvanceEstimate = "TextAdvanceEstimate",
	-- the right-edge discs (EdgeSlot): their order, the ones that come and go, the open panel's attribute, the touch
	-- jump button's box they stand over, a panel covering them, the DJ panel's name
	EdgeButtons = "EdgeButtons",
	EdgePresence = "EdgePresence",
	EdgeOpenAttribute = "EdgeOpenAttribute",
	EdgeBoxAttribute = "EdgeBoxAttribute",
	EdgeJumpAttribute = "EdgeJumpAttribute",
	EdgeCoverAttribute = "EdgeCoverAttribute",
	EdgeDecks = "EdgeDecks", -- the hall DJ panel's name among the edge panels
	PhoneShortSide = "PhoneShortSide", -- a phone's short side, px (EdgeSlot.phone)
	-- timings (seconds)
	BreathePeriod = "BreathePeriod",
	PulsePeriod = "PulsePeriod",
	PendingPulsePeriod = "PendingPulsePeriod",
	-- the component hierarchy (brief 61 item 179; components.md sections 1 and 8): one Button height and its compact
	-- face, the stack and pane widths, the Bar's height, the spacing ladder's ends, the panel scale floor, the motion
	ButtonHeight = "ButtonHeight",
	ButtonCompactHeight = "ButtonCompactHeight",
	StackWidth = "StackWidth",
	PaneWidth = "PaneWidth",
	SlotBarHeight = "SlotBarHeight",
	TightGap = "TightGap",
	BlockGap = "BlockGap",
	PanelMinScale = "PanelMinScale",
	PendingDelay = "PendingDelay",
	ConfirmGuard = "ConfirmGuard",
	TextTiers = "TextTiers",
	TextLineHeight = "LineHeight", -- a text line's box over its size (a PriceBlock's lines sit on the grid by it)
	LabelTextSize = "LabelTextSize",
	MessageTextSize = "MessageTextSize",
	ControlTextSize = "ControlTextSize",
})

-- an attribute's value, or an error naming it when Kit.Display lacks it or holds another type
local function read(name: string, kind: string): any
	local value = look:GetAttribute(name)
	if typeof(value) ~= kind then
		error("HudLook: Kit.Display has no " .. kind .. " " .. name .. " (found " .. typeof(value) .. ")")
	end
	return value
end

function HudLook.number(name: string): number
	return read(name, "number")
end

function HudLook.color(name: string): Color3
	return read(name, "Color3")
end

function HudLook.text(name: string): string
	return read(name, "string")
end

-- Display publishes a flat set of attributes. Resolve the two immutable looks once at load.
local function screenLook(prefix: string)
	return table.freeze({
		Title = HudLook.number(prefix .. "Title"),
		Feature = HudLook.number(prefix .. "Feature"),
		Name = HudLook.number(prefix .. "Name"),
		Figure = HudLook.number(prefix .. "Figure"),
		Action = HudLook.number(prefix .. "Action"),
		Support = HudLook.number(prefix .. "Support"),
		Meta = HudLook.number(prefix .. "Meta"),
		Symbol = HudLook.number(prefix .. "Symbol"),
		Pad = HudLook.number(prefix .. "Pad"),
		Inner = HudLook.number(prefix .. "Inner"),
		Disc = HudLook.number(prefix .. "Disc"),
		SectionGap = HudLook.number(prefix .. "SectionGap"),
		Radius = HudLook.number(prefix .. "Radius"),
		Prompt = HudLook.number(prefix .. "Prompt"),
		PromptPad = HudLook.number(prefix .. "PromptPad"),
		PromptText = HudLook.number(prefix .. "PromptText"),
		Gap = HudLook.number("ScreenGap"),
		Target = HudLook.number("ScreenTarget"),
		ControlRadius = HudLook.number("ScreenControlRadius"),
		MeterLabel = HudLook.number("ScreenMeterLabel"),
		MeterValue = HudLook.number("ScreenMeterValue"),
		MeterThickness = HudLook.number("ScreenMeterThickness"),
		PromptGap = HudLook.number("ScreenPromptGap"),
		PromptKey = HudLook.number("ScreenPromptKey"),
		Glass = HudLook.color("ScreenGlass"),
		GlassTransparency = HudLook.number("ScreenGlassTransparency"),
		EdgeTransparency = HudLook.number("ScreenEdgeTransparency"),
		RingTransparency = HudLook.number("ScreenRingTransparency"),
		Cancel = HudLook.color("ScreenCancel"),
		FocusWidth = HudLook.number("ScreenFocusWidth"),
		TintSeconds = HudLook.number("ScreenTintSeconds"),
		EnterSeconds = HudLook.number("ScreenEnterSeconds"),
		ExitSeconds = HudLook.number("ScreenExitSeconds"),
		WaitSeconds = HudLook.number("ScreenWaitSeconds"),
		NoticeSeconds = HudLook.number("ScreenNoticeSeconds"),
		EndRest = HudLook.color("ScreenEndRest"),
		EndHover = HudLook.color("ScreenEndHover"),
		EndPress = HudLook.color("ScreenEndPress"),
		EndShift = HudLook.number("ScreenEndShift"),
		EndScale = HudLook.number("ScreenEndScale"),
		EndHoverSeconds = HudLook.number("ScreenEndHoverSeconds"),
		EndPressSeconds = HudLook.number("ScreenEndPressSeconds"),
		EndScaleSeconds = HudLook.number("ScreenEndScaleSeconds"),
		EndHoldSeconds = HudLook.number("ScreenEndHoldSeconds"),
		EndRingTransparency = HudLook.number("ScreenEndRingTransparency"),
		EndArcTransparency = HudLook.number("ScreenEndArcTransparency"),
	})
end

export type Screen = typeof(screenLook(""))
local REGULAR = screenLook("Screen")
local COMPACT = screenLook("ScreenCompact")

function HudLook.screen(compact: boolean): Screen
	return if compact then COMPACT else REGULAR
end

-- a text role's attributes: Text<Role> (the colour) and Text<Role>Transparency
local TEXT_ROLE = table.freeze({ Prefix = "Text", Transparency = "Transparency" })

function HudLook.textLook(role: string): (Color3, number)
	local name = TEXT_ROLE.Prefix .. role
	return HudLook.color(name), HudLook.number(name .. TEXT_ROLE.Transparency)
end

function HudLook.role(role: HudNames.ButtonRole): ButtonRoles.Tokens
	local T = ButtonRoles.Token
	local function at(token: string): string
		return ButtonRoles.attr(role, token)
	end
	return {
		fill = HudLook.color(at(T.Fill)),
		fillTransparency = HudLook.number(at(T.FillTransparency)),
		textRest = HudLook.text(at(T.TextRest)),
		textLit = HudLook.text(at(T.TextLit)),
		ring = HudLook.color(at(T.Ring)),
		ringTransparency = HudLook.number(at(T.RingTransparency)),
		ringLitTransparency = HudLook.number(at(T.RingLitTransparency)),
		focus = HudLook.color(at(T.Focus)),
		height = HudLook.number(at(T.Height)),
	}
end

-- a text tier's attributes: Tier<Name>Size (a text size name) and Tier<Name>Role (a text role)
local TIER = table.freeze({ Prefix = "Tier", Size = "Size", Role = "Role" })

-- each text size name and text role by its string, so a Kit.Display value is checked against HudNames
local SizeName, TextRole = HudNames.TextSizeName, HudNames.TextRole
local SIZE_LIST: { HudNames.TextSizeName } =
	{ SizeName.Chip, SizeName.Label, SizeName.Title, SizeName.Message, SizeName.Control }
local ROLE_LIST: { HudNames.TextRole } =
	{ TextRole.Primary, TextRole.Secondary, TextRole.Disabled, TextRole.Inverted, TextRole.Brass, TextRole.Robux }
local SIZE_NAMES: { [string]: HudNames.TextSizeName } = {}
for _, name: HudNames.TextSizeName in SIZE_LIST do
	SIZE_NAMES[name] = name
end
local TEXT_ROLES: { [string]: HudNames.TextRole } = {}
for _, name: HudNames.TextRole in ROLE_LIST do
	TEXT_ROLES[name] = name
end
table.freeze(SIZE_NAMES)
table.freeze(TEXT_ROLES)

function HudLook.tier(tier: HudNames.Tier): HudTypes.TierLook
	local name = TIER.Prefix .. tier
	local sizeValue, roleValue = HudLook.text(name .. TIER.Size), HudLook.text(name .. TIER.Role)
	local size: HudNames.TextSizeName?, role: HudNames.TextRole? = SIZE_NAMES[sizeValue], TEXT_ROLES[roleValue]
	if size ~= nil and role ~= nil then
		return { size = size, role = role }
	end
	error("HudLook: Kit.Display's tier " .. tier .. " has no text size " .. sizeValue .. " or role " .. roleValue)
end

-- a fully round corner: half the shorter side (UDim's scale is a share of it)
local ROUND = UDim.new(0.5, 0)

function HudLook.corner(gui: GuiObject, radiusPx: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = if radiusPx ~= nil then UDim.new(0, radiusPx) else ROUND
	c.Parent = gui
	return c
end

function HudLook.stroke(gui: GuiObject, colour: Color3, transparency: number, width: number): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = colour
	s.Transparency = transparency
	s.Thickness = width
	s.Parent = gui
	return s
end

-- each icon size's Kit.Display px
local ICON_PX: { [HudNames.IconSize]: string } = table.freeze({
	[HudNames.IconSize.S] = HudLook.Name.IconSmall,
	[HudNames.IconSize.M] = HudLook.Name.IconMedium,
	[HudNames.IconSize.Default] = HudLook.Name.IconRegular,
	[HudNames.IconSize.L] = HudLook.Name.IconLarge,
})

function HudLook.iconPx(size: HudNames.IconSize | number): number
	if type(size) == "number" then
		return size
	end
	local name = ICON_PX[size]
	if name == nil then
		error("HudLook: no icon size " .. tostring(size))
	end
	return HudLook.number(name)
end

return HudLook
