--!strict
-- The DANCE HUD's building blocks (DanceHud; the spec's ink panel, docs/ui-spec/moonlight-hud/docs/panels/05-dance.md):
-- matte black ink, white LED rings and hairlines, every word through HudText (studio/player/client/HudText.luau, which
-- also sets the face: the HUD's one place to switch it). Spacing is the house spacing system's (Kit.Display, in steps
-- of Unit, as ReplicatedStorage.ClubLife publishes it); layouts (UIListLayout, UIPadding) place everything. A ring is a
-- UIStroke drawn outward from its frame's border, so a ringed control sits in a holder of its full size with its frame
-- inset by the ring (w.ringed). One Widgets per HUD holds the LayoutOrder counter its sections share, so each next
-- section lands after the last.
--
--   DanceHudWidgets.new(config) -> Widgets
--   w.nextOrder() -> number                 the next LayoutOrder
--   w.corner(inst, radius)                  a UICorner
--   w.hairline(inst) -> UIStroke            a resting LED ring round inst (BorderThickness at HairlineTransparency)
--   w.label(parent, text, size, role) -> TextLabel   a label at LabelTextSize in `role`, on one line at a fixed size, so
--                                           labels share a baseline and nothing wraps or shrinks
--   w.pill(parent, text, size) -> (TextButton, UIStroke)   a chip on the ink with a resting ring, its text at
--                                           ChipTextSize (Secondary until the look sets its state), ChipPaddingX clear
--                                           of each end
--   w.padding(inst, top, left, bottom, right?)   a UIPadding (right as left when not given)
--   w.stack(inst) -> UIListLayout           a list in LayoutOrder
--   w.section(parent) -> (Frame, UIListLayout)   its rows stacked RowGap apart (its list), its height following them
--   w.ringed(parent, size) -> (Frame, Frame)   a clear holder of `size` (its LayoutOrder the next) and in it a frame
--                                           inset by BorderThickness each side, for a ring drawn outward
--   w.row(parent, left, leftRole, right, rightRole) -> (Frame, TextLabel, TextLabel)   two labels at one size (so they
--                                           share a baseline), each in its role: a heading and, right-aligned, beside it
--   DanceHudWidgets.ROUND                   a full round: discs, chips, tracks and switches
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudWidgets. Mirror of studio/club/client/DanceHudWidgets.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)

local DanceHudWidgets = {}

DanceHudWidgets.ROUND = UDim.new(0.5, 0)

export type Widgets = {
	nextOrder: () -> number,
	corner: (inst: GuiObject, radius: UDim) -> (),
	hairline: (inst: GuiObject) -> UIStroke,
	label: (parent: Instance, text: string, size: UDim2, role: string) -> TextLabel,
	pill: (parent: Instance, text: string, size: UDim2) -> (TextButton, UIStroke),
	padding: (inst: Instance, top: number, left: number, bottom: number, right: number?) -> (),
	stack: (inst: Instance) -> UIListLayout,
	section: (parent: Instance) -> (Frame, UIListLayout),
	ringed: (parent: Instance, size: UDim2) -> (Frame, Frame),
	row: (
		parent: Instance,
		left: string,
		leftRole: string,
		right: string,
		rightRole: string
	) -> (Frame, TextLabel, TextLabel),
}

function DanceHudWidgets.new(config: DanceHudConfig.Config): Widgets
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
		s.Thickness = c.border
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

	function w.padding(inst: Instance, top: number, left: number, bottom: number, right: number?)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, top), UDim.new(0, bottom)
		pad.PaddingLeft = UDim.new(0, left)
		pad.PaddingRight = UDim.new(0, if right ~= nil then right else left)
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

	function w.ringed(parent: Instance, size: UDim2): (Frame, Frame)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = size
		holder.LayoutOrder = w.nextOrder()
		local inner = Instance.new("Frame")
		inner.Position = UDim2.fromOffset(c.border, c.border)
		inner.Size = UDim2.new(1, -2 * c.border, 1, -2 * c.border)
		inner.BackgroundTransparency = 1
		inner.BorderSizePixel = 0
		inner.Parent = holder
		holder.Parent = parent
		return holder, inner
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
