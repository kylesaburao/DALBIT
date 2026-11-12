--!strict
-- The shared HUD components' look (docs/detail-notes/36/hud-components.md, "HudLook"): the one module that names the
-- Kit.Display attributes (ReplicatedStorage.DalbitDisplay) the components read, and the small draw helpers they share.
-- No literal fallback: a value Kit.Display lacks is an error naming it.
-- API:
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
--   HudLook.iconPx(size) -> px: an icon size (HudNames.IconSize: S IconSmall, M IconMedium, Default IconRegular,
--                              L IconLarge) or a px number as it is
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudLook. Mirror of studio/player/client/HudLook.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ButtonRoles = require("./ButtonRoles")
local HudNames = require("./HudNames")
local PlayerNames = require("./PlayerNames")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local look = ReplicatedStorage:WaitForChild(P.Display) -- Kit.Display, the house UI kit

local HudLook = {}

HudLook.Name = table.freeze({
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
	EdgeJumpAttribute = "EdgeJumpAttribute",
	EdgeCoverAttribute = "EdgeCoverAttribute",
	EdgeDecks = "EdgeDecks", -- the hall DJ panel's name among the edge panels
	-- timings (seconds)
	BreathePeriod = "BreathePeriod",
	PulsePeriod = "PulsePeriod",
	PendingPulsePeriod = "PendingPulsePeriod",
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
