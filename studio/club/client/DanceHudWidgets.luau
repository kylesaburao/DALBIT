--!strict
-- The DANCE HUD's building blocks for its own sheet (DanceHud; the spec's ink panel,
-- docs/ui-spec/moonlight-hud/docs/panels/05-dance.md): matte black ink, a white LED edge line, every word through
-- HudText (studio/player/client/HudText.luau, which also sets the face). The panel's controls are the shared HUD
-- components (ReplicatedStorage.DalbitPlayer's HudChips, HudTracks, HudInputs, HudLines); these blocks build only the
-- sheet around them. Spacing is the house spacing system's (Kit.Display, in steps of Unit, as ReplicatedStorage.ClubLife
-- publishes it); layouts (UIListLayout, UIPadding) place everything. One Widgets per HUD holds the LayoutOrder counter
-- its sections share, so each next section lands after the last.
--
--   DanceHudWidgets.new(config) -> Widgets
--   w.nextOrder() -> number                 the next LayoutOrder
--   w.corner(inst, radius)                  a UICorner
--   w.hairline(inst, alpha) -> UIStroke     an LED line round inst, BorderThickness wide at transparency alpha
--   w.label(parent, text, size, role) -> TextLabel   a label at LabelTextSize in `role`, on one line at a fixed size, so
--                                           labels share a baseline and nothing wraps or shrinks
--   w.padding(inst, top, left, bottom, right?)   a UIPadding (right as left when not given)
--   w.stack(inst) -> UIListLayout           a list in LayoutOrder
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudWidgets. Mirror of studio/club/client/DanceHudWidgets.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)

local DanceHudWidgets = {}

export type Widgets = {
	nextOrder: () -> number,
	corner: (inst: GuiObject, radius: UDim) -> (),
	hairline: (inst: GuiObject, alpha: number) -> UIStroke,
	label: (parent: Instance, text: string, size: UDim2, role: string) -> TextLabel,
	padding: (inst: Instance, top: number, left: number, bottom: number, right: number?) -> (),
	stack: (inst: Instance) -> UIListLayout,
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

	function w.hairline(inst: GuiObject, alpha: number): UIStroke
		local s = Instance.new("UIStroke")
		s.Color = c.ledColor
		s.Thickness = c.border
		s.Transparency = alpha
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

	return w
end

return table.freeze(DanceHudWidgets)
