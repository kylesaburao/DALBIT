--!strict
-- The DANCE HUD's building blocks (DanceHud; ECLIPSE's own language, docs/detail-notes/6e-hud-design.md): near-black
-- glass, thin LED hairlines, every word through HudText (studio/player/client/HudText.luau). Spacing is the house
-- spacing system's (Kit.Display, in steps of Unit, as ReplicatedStorage.ClubLife publishes it): RowGap between chips and
-- rows, SectionGap between sections, layouts (UIListLayout, UIGridLayout, UIPadding) place everything. One Widgets per
-- HUD holds the LayoutOrder counter its sections share, so each next section lands after the last.
--
--   DanceHudWidgets.new(config, chipW) -> Widgets   chipW: a dance chip's width (DanceHudLayout.chipWidth)
--   w.nextOrder() -> number                 the next LayoutOrder
--   w.corner(inst, radius)                  a UICorner
--   w.hairline(inst) -> UIStroke            an LED hairline round inst, resting at HairlineTransparency
--   w.label(parent, text, size, role) -> TextLabel   a label at LabelTextSize in `role`, on one line at a fixed size, so
--                                           labels share a baseline and nothing wraps or shrinks
--   w.pill(parent, text, size) -> (TextButton, UIStroke)   clear glass with an LED hairline, its text at ChipTextSize (at
--                                           rest, Secondary until the look sets its state), ChipPaddingX clear of each end
--   w.padding(inst, top, side, bottom)      a UIPadding
--   w.stack(inst) -> UIListLayout           a list in LayoutOrder
--   w.section(parent) -> (Frame, UIListLayout)   its rows stacked RowGap apart (its list), its height following them
--   w.gapBetween(parent, ruled)             the SectionGap between two sections, an LED hairline across its middle when
--                                           ruled
--   w.grid(parent) -> Frame                 a grid of chips, MoveColumns of chipW, RowGap apart
--   w.row(parent, left, leftRole, right, rightRole) -> (Frame, TextLabel, TextLabel)   two labels at one size (so they
--                                           share a baseline), each in its role: a heading and, right-aligned, beside it
--   DanceHudWidgets.ROUND                   a full round: discs and pills, ECLIPSE's halo and corona forms
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudWidgets. Mirror of studio/club/client/DanceHudWidgets.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText) :: any

local DanceHudWidgets = {}

DanceHudWidgets.ROUND = UDim.new(0.5, 0)

export type Widgets = {
	nextOrder: () -> number,
	corner: (inst: GuiObject, radius: UDim) -> (),
	hairline: (inst: GuiObject) -> UIStroke,
	label: (parent: Instance, text: string, size: UDim2, role: string) -> TextLabel,
	pill: (parent: Instance, text: string, size: UDim2) -> (TextButton, UIStroke),
	padding: (inst: Instance, top: number, side: number, bottom: number) -> (),
	stack: (inst: Instance) -> UIListLayout,
	section: (parent: Instance) -> (Frame, UIListLayout),
	gapBetween: (parent: Instance, ruled: boolean) -> (),
	grid: (parent: Instance) -> Frame,
	row: (
		parent: Instance,
		left: string,
		leftRole: string,
		right: string,
		rightRole: string
	) -> (Frame, TextLabel, TextLabel),
}

function DanceHudWidgets.new(config: DanceHudConfig.Config, chipW: number): Widgets
	local c = config
	local w = {} :: Widgets
	local order = 0

	function w.nextOrder(): number
		order += 1
		return order
	end

	function w.corner(inst: GuiObject, radius: UDim)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = radius
		corner.Parent = inst
	end

	function w.hairline(inst: GuiObject): UIStroke
		local s = Instance.new("UIStroke")
		s.Color = c.ledColor
		s.Thickness = c.stroke
		s.Transparency = c.hairAlpha
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = inst
		return s
	end

	function w.label(parent: Instance, text: string, size: UDim2, role: string): TextLabel
		local l = HudText.new(N.Class.TextLabel, nil, { text = text, size = N.Size.Label, role = role })
		l.Size = size
		l.Parent = parent
		return l
	end

	function w.pill(parent: Instance, text: string, size: UDim2): (TextButton, UIStroke)
		local b = HudText.new(N.Class.TextButton, nil, { text = text, size = N.Size.Chip, role = N.Role.Secondary })
		b.Size = size
		b.BackgroundColor3 = c.accent
		b.BackgroundTransparency = 1
		b.BorderSizePixel = 0
		w.corner(b, DanceHudWidgets.ROUND)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, c.chipPadX), UDim.new(0, c.chipPadX)
		pad.Parent = b
		local ring = w.hairline(b)
		b.Parent = parent
		return b, ring
	end

	function w.padding(inst: Instance, top: number, side: number, bottom: number)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, top), UDim.new(0, bottom)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, side), UDim.new(0, side)
		pad.Parent = inst
	end

	function w.stack(inst: Instance): UIListLayout
		local list = Instance.new("UIListLayout")
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = inst
		return list
	end

	function w.section(parent: Instance): (Frame, UIListLayout)
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
		f.LayoutOrder = w.nextOrder()
		local list = w.stack(f)
		list.Padding = UDim.new(0, c.rowGap)
		f.Parent = parent
		return f, list
	end

	function w.gapBetween(parent: Instance, ruled: boolean)
		local g = Instance.new("Frame")
		g.BackgroundTransparency = 1
		g.Size = UDim2.new(1, 0, 0, c.sectionGap)
		g.LayoutOrder = w.nextOrder()
		if ruled then
			local r = Instance.new("Frame")
			r.AnchorPoint = Vector2.new(0, 0.5)
			r.Position = UDim2.fromScale(0, 0.5)
			r.Size = UDim2.new(1, 0, 0, c.stroke)
			r.BackgroundColor3 = c.ledColor
			r.BackgroundTransparency = c.hairAlpha
			r.BorderSizePixel = 0
			r.Parent = g
		end
		g.Parent = parent
	end

	function w.grid(parent: Instance): Frame
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
		f.LayoutOrder = w.nextOrder()
		local gridLayout = Instance.new("UIGridLayout")
		gridLayout.CellPadding = UDim2.fromOffset(c.rowGap, c.rowGap)
		gridLayout.CellSize = UDim2.fromOffset(chipW, c.chipH)
		gridLayout.FillDirectionMaxCells = c.columns
		gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
		gridLayout.Parent = f
		f.Parent = parent
		return f
	end

	function w.row(
		parent: Instance,
		left: string,
		leftRole: string,
		right: string,
		rightRole: string
	): (Frame, TextLabel, TextLabel)
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, 0, 0, c.labelH)
		f.LayoutOrder = w.nextOrder()
		local l = w.label(f, left, UDim2.fromScale(0.5, 1), leftRole)
		l.TextXAlignment = Enum.TextXAlignment.Left
		local r = w.label(f, right, UDim2.fromScale(0.5, 1), rightRole)
		r.Position = UDim2.fromScale(0.5, 0)
		r.TextXAlignment = Enum.TextXAlignment.Right
		f.Parent = parent
		return f, l, r
	end

	return w
end

return table.freeze(DanceHudWidgets)
