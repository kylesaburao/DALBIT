--!strict
-- MixLeaveConfirmView: draws the hall DJ panel's LEAVE DECKS confirm (MixLeaveConfirm's model; the States board; brief 61 item
-- 157 BC-DJ-2) over the open panel: a glass plate centred on the panel with the question, the line under it and the buttons
-- (LEAVE in the Danger role, STAY the Primary), HudChips' chips in their roles, at the panel's scale. Roblox glue; the words,
-- roles, the first focus and B's button are MixLeaveConfirm's, every look value Kit.Display's (HudLook, HudText, HudChips).
--   MixLeaveConfirmView.new(parent, scope, onChoice) -> ConfirmView   onChoice(button) runs for the button pressed (its verb
--       is the caller's to send); the confirm closes first
--   view.open(panel, scale, gamepad)   shows it centred on panel (a rect in parent's px) at scale; with a gamepad in use the
--       selection goes to the model's focus button (STAY)
--   view.close(), view.isOpen() -> boolean, view.back()   back: the model's back button (B on a pad: STAY)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixLeaveConfirmView. Mirror of studio/player/client/MixLeaveConfirmView.luau.
local GuiService = game:GetService("GuiService")

local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MixLeaveConfirm = require("../DalbitMix/MixLeaveConfirm")
local Scope = require("../DalbitShared/Scope")

local Name = HudLook.Name
local HALF = 0.5
local CLEAR = 1
local NAME = "MixLeaveConfirm"

export type ConfirmView = {
	open: (panel: { x: number, y: number, w: number, h: number }, scale: number, gamepad: boolean) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	back: () -> (),
}

local MixLeaveConfirmView = {}

local function list(parent: Instance, gap: number, across: boolean)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = if across then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
end

function MixLeaveConfirmView.new(
	parent: Instance,
	scope: Scope.Scope,
	onChoice: (MixLeaveConfirm.Button) -> ()
): ConfirmView
	local m = MixLeaveConfirm.model()
	local plate = Instance.new("Frame")
	plate.Name = NAME
	plate.AnchorPoint = Vector2.new(HALF, HALF)
	plate.AutomaticSize = Enum.AutomaticSize.XY
	plate.Visible = false
	plate.ZIndex = 2 -- over the panel's root frame, its sibling in the GUI at the default ZIndex 1
	HudText.plate(plate, HudText.PlateRole.Panel)
	HudLook.corner(plate, HudLook.number(Name.CornerRadius))
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, HudLook.number(Name.PanelPadding))
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = p, p, p, p
	pad.Parent = plate
	list(plate, HudLook.number(Name.RowGap), false)
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = plate
	local question = HudText.new("TextLabel", plate, { text = m.question, size = HudText.Size.Title })
	question.AutomaticSize = Enum.AutomaticSize.XY
	question.BackgroundTransparency = CLEAR
	question.LayoutOrder = 1
	local line = HudText.new("TextLabel", plate, { text = m.line, role = HudText.Role.Secondary })
	line.AutomaticSize = Enum.AutomaticSize.XY
	line.BackgroundTransparency = CLEAR
	line.LayoutOrder = 2
	local row = Instance.new("Frame")
	row.BackgroundTransparency = CLEAR
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.LayoutOrder = 3
	list(row, HudLook.number(Name.ButtonGap), true)
	row.Parent = plate
	plate.Parent = parent
	scope:add(plate)

	local shown = false
	local chips: { HudChips.Chip } = {}
	local view = {} :: ConfirmView
	function view.close()
		if shown then
			shown = false
			plate.Visible = false
			local picked = GuiService.SelectedObject
			if picked ~= nil and picked:IsDescendantOf(plate) then
				GuiService.SelectedObject = nil
			end
		end
	end
	for index, button in m.buttons do
		local chip = HudChips.chip(row, {
			text = button.word,
			role = button.role :: HudNames.ButtonRole,
			onActivated = function()
				view.close()
				onChoice(button)
			end,
		})
		chip.root.LayoutOrder = index
		table.insert(chips, chip)
	end
	function view.open(panel, scale: number, gamepad: boolean)
		shown = true
		uiScale.Scale = scale
		plate.Position = UDim2.fromOffset(panel.x + panel.w / 2, panel.y + panel.h / 2)
		plate.Visible = true
		if gamepad then
			GuiService.SelectedObject = chips[m.focus].root
		end
	end
	function view.isOpen(): boolean
		return shown
	end
	function view.back()
		view.close()
		onChoice(m.buttons[m.back])
	end
	return view
end

return MixLeaveConfirmView
