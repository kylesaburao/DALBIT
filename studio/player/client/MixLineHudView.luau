--!strict
-- MixLineHudView: the DJ line's rows on the screen, one ScreenGui in the player's PlayerGui
-- (docs/detail-notes/61/dj-workflow.md sections 1 and 2; the HallStrip and Moments boards). One vertical stack, centred at the
-- top in TopStack's Dj slot, holding the rows MixLineView.model gives, each drawn as MixLineView.rowLook says: a row with words
-- a glass plate with its parts in one line, RowGap apart, StripPaddingX in from the plate's ends and SectionGap between parts
-- (all Kit.Display through HudLook). A text part is a HudText label, Secondary when dim; a button is a HudChips chip in the Lit
-- ring (the LED), a PRIMARY one also filled, a DANGER one in the danger ring with its words still Led. A row of Spacer parts
-- (the strip's kept place) is a clear frame of the same height with nothing drawn: no fill, no stroke, no words. A row is
-- rebuilt only when its shape (its parts' kinds and verbs) changes; otherwise only the words change, so a clock ticking never
-- replaces a button under a press. The stack scales with the HUD (SettingsRules.scale) and hides while it has no rows. It
-- stands centred, or in the strip left of an open edge panel (GoalsPillRules.centreX, as the FIRST NIGHT pill does), moved
-- again when the panel's box, the stack or the screen changes; the hall DJ panel (Kit.Display.EdgeDecks), with a layout of its
-- own, leaves it centred. Its instances and connections are the scope's.
--
--   MixLineHudView.new(playerGui, deps, scope) -> View
--     deps.send(verb)    a button's MixNames.Verb was pressed
--     deps.danger        the DANGER ring's colour, nil when Kit.Display has none (the ring then stays the LED's)
--     deps.player, deps.edgeOpen, deps.edgeBox   the local player and the attribute names (Kit.Display.EdgeOpenAttribute and
--                        EdgeBoxAttribute) of the open edge panel and its published box
--   View.render(model)   draw a MixLineView.Model; a second render replaces the first
-- Types: View, Deps.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixLineHudView. Mirror of studio/player/client/MixLineHudView.luau in the
-- project folder.
local MixLineView = require("../DalbitMix/MixLineView")
local Scope = require("../DalbitShared/Scope")
local EdgeBox = require("./EdgeBox")
local Kit = require("../DalbitShared/Kit")
local GoalsPillRules = require("./GoalsPillRules")
local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local SettingsRules = require("./SettingsRules")
local TopStack = require("./TopStack")

export type Deps = { send: (verb: string) -> (), danger: Color3?, player: Player, edgeOpen: string, edgeBox: string }
export type View = { render: (model: MixLineView.Model) -> () }

type Handle = { label: TextLabel?, chip: HudChips.Chip? }
type Built = { frame: Frame, shape: string, handles: { Handle } }

local NAME = table.freeze({ Gui = "MixLineHud", Stack = "Stack", Row = "Row", Part = "Part" })
local SHAPE_SEPARATOR = ","
local SIZE_PROPERTY, SCALE_PROPERTY = "AbsoluteSize", "Scale"
local N = HudLook.Name
local PartKind, PartRole = MixLineView.PartKind, MixLineView.PartRole

local MixLineHudView = {}

local function shapeOf(row: MixLineView.Row): string
	local keys: { string } = { row.id }
	for _, part in row.parts do
		table.insert(keys, part.kind .. (if part.verb ~= nil then part.verb else ""))
	end
	return table.concat(keys, SHAPE_SEPARATOR)
end

-- a row Kit.Display's sizes stand for in MixLineView.rowLook
local function sizes(): MixLineView.Sizes
	return { ChipHeight = HudLook.number(N.ChipHeight), RowGap = HudLook.number(N.RowGap) }
end

-- a row that only keeps its height: a clear frame, no plate, stroke or parts
local function newSpacer(stack: Frame, order: number, look: MixLineView.RowLook): Frame
	local frame = Instance.new("Frame")
	frame.Name = NAME.Row
	local clear = look.transparency
	assert(clear ~= nil, "MixLineHudView: a spacer row's look names its transparency")
	frame.BackgroundTransparency = clear
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromOffset(0, look.height)
	frame.LayoutOrder = order
	frame.Parent = stack
	return frame
end

local function newRow(stack: Frame, order: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = NAME.Row
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.Size = UDim2.fromOffset(0, 0)
	frame.LayoutOrder = order
	HudText.plate(frame, HudText.PlateRole.Panel)
	HudLook.corner(frame)
	local pad = Instance.new("UIPadding")
	local side, vertical = UDim.new(0, HudLook.number(N.StripPaddingX)), UDim.new(0, HudLook.number(N.RowGap))
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = side, side, vertical, vertical
	pad.Parent = frame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, HudLook.number(N.SectionGap))
	list.Parent = frame
	frame.Parent = stack
	return frame
end

local function textRole(part: MixLineView.Part): string
	return if part.dim then HudText.Role.Secondary else HudText.Role.Primary
end

local function newLabel(frame: Frame, part: MixLineView.Part, order: number): TextLabel
	local label = HudText.new("TextLabel", frame, {
		text = part.text,
		size = HudText.Size.Chip,
		role = textRole(part),
	}) :: TextLabel
	label.Name = NAME.Part
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, HudLook.number(N.ChipHeight))
	label.LayoutOrder = order
	return label
end

local function newChip(frame: Frame, part: MixLineView.Part, order: number, deps: Deps): HudChips.Chip
	local verb = part.verb
	local primary = part.role == PartRole.Primary
	local accent: Color3? = nil
	if part.role == PartRole.Danger then
		accent = deps.danger
	elseif primary then
		accent = HudLook.color(N.Led)
	end
	local chip = HudChips.chip(frame, {
		text = part.text,
		state = HudNames.State.Lit,
		accent = accent,
		fill = primary,
		onActivated = function()
			if verb ~= nil then
				deps.send(verb)
			end
		end,
	})
	chip.root.Name = NAME.Part
	chip.root.LayoutOrder = order
	return chip
end

local function build(stack: Frame, row: MixLineView.Row, order: number, deps: Deps): Built
	local look = MixLineView.rowLook(row, sizes())
	local handles: { Handle } = {}
	if not look.plate then
		for _ in row.parts do
			table.insert(handles, { label = nil, chip = nil })
		end
		return { frame = newSpacer(stack, order, look), shape = shapeOf(row), handles = handles }
	end
	local frame = newRow(stack, order)
	for i, part in row.parts do
		if part.kind == PartKind.Button then
			table.insert(handles, { label = nil, chip = newChip(frame, part, i, deps) })
		else
			table.insert(handles, { label = newLabel(frame, part, i), chip = nil })
		end
	end
	return { frame = frame, shape = shapeOf(row), handles = handles }
end

local function retext(built: Built, row: MixLineView.Row)
	for i, part in row.parts do
		local handle = built.handles[i]
		if handle.chip ~= nil then
			HudChips.text(handle.chip, part.text)
		elseif handle.label ~= nil then
			HudText.text(handle.label, part.text)
			HudText.role(handle.label, textRole(part))
		end
	end
end

local function destroy(built: Built)
	for _, handle in built.handles do
		if handle.chip ~= nil then
			HudChips.destroy(handle.chip)
		end
	end
	built.frame:Destroy()
end

local function newStack(scope: Scope.Scope): (Frame, UIScale)
	local stack = Instance.new("Frame")
	stack.Name = NAME.Stack
	stack.BackgroundTransparency = 1
	stack.AutomaticSize = Enum.AutomaticSize.XY
	stack.Size = UDim2.fromOffset(0, 0)
	stack.AnchorPoint = Vector2.new(0.5, 0)
	stack.Position = UDim2.fromScale(0.5, 0)
	stack.Visible = false
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, HudLook.number(N.RowGap))
	list.Parent = stack
	local scale = Instance.new("UIScale")
	scale.Parent = stack
	local function rescale()
		local camera = workspace.CurrentCamera
		local ref = HudLook.number(N.ReferenceHeight)
		scale.Scale = SettingsRules.scale(if camera ~= nil then camera.ViewportSize.Y else ref, {
			ReferenceHeight = ref,
			MinScale = HudLook.number(N.MinScale),
			MaxScale = HudLook.number(N.MaxScale),
			ScreenMargin = HudLook.number(N.ScreenMargin),
			ButtonGap = HudLook.number(N.ButtonGap),
		})
	end
	rescale()
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		scope:add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
	end
	return stack, scale
end

function MixLineHudView.new(playerGui: Instance, deps: Deps, scope: Scope.Scope): View
	local gui = Instance.new("ScreenGui")
	gui.Name = NAME.Gui
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local stack, scale = newStack(scope)
	stack.Parent = gui
	local function panelLeft(): number?
		local open = deps.player:GetAttribute(deps.edgeOpen)
		if type(open) ~= "string" or open == Kit.Display.EdgeDecks then
			return nil
		end
		local box = EdgeBox.read(deps.player, EdgeBox.name(deps.edgeBox, open), gui.AbsolutePosition)
		return if box ~= nil then box.x else nil
	end
	local place: GoalsPillRules.Place = {
		ScreenMargin = HudLook.number(N.ScreenMargin),
		ButtonGap = HudLook.number(N.ButtonGap),
	}
	local function centre()
		local x = GoalsPillRules.centreX(gui.AbsoluteSize.X, stack.AbsoluteSize.X, panelLeft(), scale.Scale, place)
		local p = stack.Position
		if p.X.Scale ~= 0 or p.X.Offset ~= x then
			stack.Position = UDim2.new(0, x, p.Y.Scale, p.Y.Offset)
		end
	end
	scope:add(stack:GetPropertyChangedSignal(SIZE_PROPERTY):Connect(centre))
	scope:add(gui:GetPropertyChangedSignal(SIZE_PROPERTY):Connect(centre))
	scope:add(scale:GetPropertyChangedSignal(SCALE_PROPERTY):Connect(centre))
	scope:add(deps.player.AttributeChanged:Connect(function(attribute: string)
		if attribute == deps.edgeOpen or EdgeBox.isName(deps.edgeBox, attribute) then
			centre()
		end
	end))
	local built: { [string]: Built } = {}
	scope:add(TopStack.claim(TopStack.Slot.Dj, stack))
	scope:add(function()
		for _, b in built do
			destroy(b)
		end
		built = {}
	end)
	scope:add(gui)
	gui.Parent = playerGui

	local view = {} :: View
	function view.render(model: MixLineView.Model)
		local wanted: { [string]: boolean } = {}
		for order, row in model.rows do
			wanted[row.id] = true
			local existing: Built? = built[row.id]
			if existing ~= nil and existing.shape ~= shapeOf(row) then
				destroy(existing)
				existing = nil
			end
			if existing == nil then
				built[row.id] = build(stack, row, order, deps)
			else
				existing.frame.LayoutOrder = order
				retext(existing, row)
			end
		end
		for id, b in built do
			if not wanted[id] then
				destroy(b)
				built[id] = nil
			end
		end
		stack.Visible = #model.rows > 0
		centre()
	end
	return view
end

return MixLineHudView
