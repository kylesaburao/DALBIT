--!strict
-- MixLeaveConfirmView: draws the hall DJ panel's LEAVE DECKS confirm (MixLeaveConfirm's model; the States board; brief 61
-- items 157 BC-DJ-2 and 177.3) over the open panel, from the house components: a card PaneWidth wide on the Opaque plate
-- (HudText.plate: nothing of the panel under it shows through), PanelPadding inside, the question on the TITLE tier
-- (HudType.Label, fitted to StackWidth), SectionGap, then one HudActionStack Pair: LEAVE (Danger) and STAY (Primary, the
-- one filled) as two equal halves filling the stack. The card is centred on the panel at the panel's scale. Roblox glue;
-- the words, roles, the first focus and B's button are MixLeaveConfirm's, every look value Kit.Display's (HudLook).
--   MixLeaveConfirmView.new(parent, scope, onChoice) -> ConfirmView   onChoice(button) runs for the button pressed (its verb
--       is the caller's to send); the confirm closes first
--   view.open(panel, scale, gamepad)   shows it centred on panel (a rect in parent's px) at scale; with a gamepad in use the
--       selection goes to the model's focus button (STAY)
--   view.close(), view.isOpen() -> boolean, view.back()   back: the model's back button (B on a pad: STAY)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixLeaveConfirmView. Mirror of studio/player/client/MixLeaveConfirmView.luau.
local GuiService = game:GetService("GuiService")

local Fusion = require("../Packages/Fusion")
local HudActionStack = require("./HudActionStack")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local MixLeaveConfirm = require("../DalbitMix/MixLeaveConfirm")
local Scope = require("../DalbitShared/Scope")

local Children = Fusion.Children
local Name = HudLook.Name
local HALF = 0.5
local CLEAR = 1
local NAME = "MixLeaveConfirm"
local ORDER = table.freeze({ Question = 1, Stack = 2 })
local STACK_SLOTS = 1 -- the one Pair row

export type ConfirmView = {
	open: (panel: { x: number, y: number, w: number, h: number }, scale: number, gamepad: boolean) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	back: () -> (),
}

local MixLeaveConfirmView = {}

-- the confirm's buttons in reading order (LEAVE then STAY, the model's order): the stack's GuiButtons left to right
local function buttonsOf(root: Instance): { GuiButton }
	local out: { GuiButton } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") then
			table.insert(out, d)
		end
	end
	table.sort(out, function(a: GuiButton, b: GuiButton): boolean
		return a.AbsolutePosition.X < b.AbsolutePosition.X
	end)
	return out
end

function MixLeaveConfirmView.new(
	parent: Instance,
	scope: Scope.Scope,
	onChoice: (MixLeaveConfirm.Button) -> ()
): ConfirmView
	local m = MixLeaveConfirm.model()
	local fscope: HudProps.Scope = Fusion.scoped(Fusion)
	scope:add(function()
		Fusion.doCleanup(fscope)
	end)
	local shown = false
	local view = {} :: ConfirmView

	local function spec(button: MixLeaveConfirm.Button): HudTypes.ButtonSpec
		return {
			role = button.role :: HudNames.Role,
			text = button.word,
			onActivated = function()
				view.close()
				onChoice(button)
			end,
		}
	end
	local leave, stay = m.buttons[1], m.buttons[2]
	local question = HudType.Label(fscope, {
		spec = { tier = HudNames.Tier.Title, text = m.question },
		fit = { width = HudLook.number(Name.StackWidth) },
	})
	fscope:Hydrate(question)({ LayoutOrder = ORDER.Question })
	local stack = HudActionStack.ActionStack(fscope, {
		slots = STACK_SLOTS,
		rows = { { kind = HudNames.StackRowKind.Pair, keep = spec(leave), commit = spec(stay) } :: HudTypes.StackRow },
	})
	fscope:Hydrate(stack)({ LayoutOrder = ORDER.Stack })
	local pad = UDim.new(0, HudLook.number(Name.PanelPadding))
	local uiScale = fscope:New("UIScale")({}) :: UIScale
	local plate = fscope:New("Frame")({
		Name = NAME,
		AnchorPoint = Vector2.new(HALF, HALF),
		Size = UDim2.fromOffset(HudLook.number(Name.PaneWidth), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 2, -- over the panel's root frame, its sibling in the GUI at the default ZIndex 1
		[Children] = {
			fscope:New("UICorner")({ CornerRadius = UDim.new(0, HudLook.number(Name.CornerRadius)) }),
			fscope:New("UIPadding")({ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad }),
			fscope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, HudLook.number(Name.SectionGap)),
			}),
			uiScale,
			question,
			stack,
		},
	}) :: Frame
	HudText.plate(plate, HudText.PlateRole.Opaque)
	question.BackgroundTransparency = CLEAR
	plate.Parent = parent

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
	function view.open(panel, scale: number, gamepad: boolean)
		shown = true
		uiScale.Scale = scale
		plate.Position = UDim2.fromOffset(panel.x + panel.w / 2, panel.y + panel.h / 2)
		plate.Visible = true
		if gamepad then
			local buttons = buttonsOf(stack)
			if m.focus <= #buttons then
				GuiService.SelectedObject = buttons[m.focus]
			else
				warn("MixLeaveConfirmView: no button " .. m.focus .. " to focus in the confirm's stack")
			end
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
