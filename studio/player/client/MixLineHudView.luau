--!strict
-- MixLineHudView: the DJ line's rows on the screen, one ScreenGui in the player's PlayerGui
-- (docs/detail-notes/61/dj-workflow.md sections 1 and 2; the HallStrip and Moments boards; brief 61 item 149). One vertical
-- stack at the screen's left edge under the hall chat window, in TopStack's Dj slot (the Left column: TopStack sets its top
-- under the chat, LeftStackRules.x its left edge), holding the rows MixLineView.model gives, left-aligned. A row is a glass
-- plate (the HallStrip board, LeftStackRules.row): its parts in lines, each ChipHeight with RowGap between and a Unit above
-- and below them all, PanelPadding in on the left, a Unit after a last button (it nests in the round end) or PanelPadding
-- after last words, SectionGap between parts, fully round while it is one line and CornerRadius corners once it wraps (all
-- Kit.Display through HudLook). Its lines are wrapped once when it is built (LeftStackRules.wrap) from each part's widest
-- words (its reserve, else its words) estimated by HudLayout.estimateWidth at Kit.Display.TextAdvanceEstimate (a bound above
-- the face's advance), in the room LeftStackRules.room leaves short of the screen's centre column, so its words being
-- measured or changing within its reserve never wraps it again (item 154.3); a new room (the screen's size), or new words
-- wider than it was wrapped for, wraps it again. A text part is a
-- HudText label at ChipTextSize, Secondary when dim; a button is a HudChips chip ChipHeight tall in its role
-- (MixLineCardView.buttonRole: Primary, Danger or Secondary, whose tokens give its face, ring, words and focus ring) with its
-- words at LabelTextSize, Lit, or Unavailable when it sends nothing. The Set row is the turn-end card (MixLineCardView);
-- when one shows on the screen (not tucked away under the open DJ panel) with a gamepad in use, the gamepad's focus goes to
-- its REJOIN DJ LINE (MixLineView.takesFocus), once a card, and while it shows the gamepad's B closes it (the Metrics board:
-- "B closes it"; deps.close, the caller leaves it out from then on) and gives the focus back to the game; B is bound only
-- while a card shows, under the open panels' B, so it never backs out of anything else. Each row
-- keeps the tallest height it has drawn while the stack has stayed up (LeftStackRules.kept, by row id), its lines from its top, so a row's words never shorten a card and move the
-- cards under it. The vote card is the model's last card with buttons and the Notice row (a passing message) its last row,
-- so neither moves a card above it. A row is rebuilt only when its shape (its parts' kinds, verbs and roles, a card's lines
-- and action) changes; otherwise only the words change and its lines are laid again, so a clock ticking never replaces a
-- button under a press. The stack scales with the HUD (SettingsRules.scale) and hides while it has no rows; it
-- steps aside (hidden) while an open edge panel's published box (EdgeBox) overlaps it (LeftStackRules.yields), as the MOON
-- panel does over the left of the screen, and comes back when the panel closes or moves off it, except the call-up (the
-- Line row), which stays on top of the open panel for its call (brief 61 item 165.2): the GUI draws at deps.order
-- (Kit.DjLine.CardDisplayOrder, over the edge panels); while the hall DJ panel is
-- open TopStack hides it whatever the boxes (TopStackRules.hidden). Its
-- instances and connections are the scope's.
--
--   MixLineHudView.new(playerGui, deps, scope) -> View
--     deps.send(verb)    a button's MixNames.Verb was pressed
--     deps.close()       the gamepad's B closed the turn-end card on the screen
--     deps.player, deps.edgeOpen, deps.edgeBox   the local player and the attribute names (Kit.Display.EdgeOpenAttribute and
--                        EdgeBoxAttribute) of the open edge panel and its published box
--     deps.order         the GUI's DisplayOrder
--   View.render(model)   draw a MixLineView.Model; a second render replaces the first
-- Types: View, Deps.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixLineHudView. Mirror of studio/player/client/MixLineHudView.luau in the
-- project folder.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local MixLineView = require("../DalbitMix/MixLineView")
local Scope = require("../DalbitShared/Scope")
local EdgeBox = require("./EdgeBox")
local HudChips = require("./HudChips")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudViewport = require("./HudViewport")
local LeftStackRules = require("./LeftStackRules")
local MixLineCardView = require("./MixLineCardView")
local SettingsRules = require("./SettingsRules")
local TopStack = require("./TopStack")

export type Deps = {
	send: (verb: string) -> (),
	close: () -> (),
	player: Player,
	edgeOpen: string,
	edgeBox: string,
	order: number,
}
export type View = { render: (model: MixLineView.Model) -> () }

type Handle = { label: TextLabel?, chip: HudChips.Chip? }
-- a drawn row: its frame, its shape, a handle per part, the parts' instances in order, which are buttons, each part's
-- estimated widest width (reference px), the line each part stands on and the room it was wrapped in, its corner, the
-- connections that lay it out again when a part's size changes; or the turn-end card it is
type Built = {
	frame: Frame,
	shape: string,
	handles: { Handle },
	parts: { GuiObject },
	buttons: { boolean },
	widest: { number },
	lineOf: { number },
	room: number,
	corner: UICorner?,
	connections: { RBXScriptConnection },
	card: MixLineCardView.Built?,
}

local NAME = table.freeze({
	Gui = "MixLineHud",
	Yield = "Yield",
	Stack = "Stack",
	Row = "Row",
	Part = "Part",
	CloseAction = "MixLineCardClose", -- the ContextActionService action of the card's B
})
-- the card's close: the gamepad's B (B always backs out), at High: under the open panels' B (MoonInput's and
-- MixPanelInput's bind above High), so an open panel's B is never taken
local CLOSE_KEY = Enum.KeyCode.ButtonB
local CLOSE_PRIORITY = Enum.ContextActionPriority.High.Value
local SHAPE_SEPARATOR = ","
local SIZE_PROPERTY, POSITION_PROPERTY, SCALE_PROPERTY, VISIBLE_PROPERTY =
	"AbsoluteSize", "AbsolutePosition", "Scale", "Visible"
local N = HudLook.Name
local PartKind = MixLineView.PartKind
local LEFT, MIDDLE = 0, 0.5 -- a part's AnchorPoint: its left edge, its line's middle
local ROUND = UDim.new(0.5, 0) -- a one-line plate's corners: fully round
local GAMEPAD = Enum.UserInputType.Gamepad1.Name -- the last input's name starts with it while a gamepad is in use

local MixLineHudView = {}

local function shapeOf(row: MixLineView.Row): string
	local keys: { string } = { row.id }
	local card = row.card
	if card ~= nil then
		table.insert(keys, MixLineCardView.shape(card))
	end
	for _, part in row.parts do
		table.insert(
			keys,
			part.kind .. (if part.verb ~= nil then part.verb else "") .. (if part.role ~= nil then part.role else "")
		)
	end
	return table.concat(keys, SHAPE_SEPARATOR)
end

local function gamepadInUse(): boolean
	return string.find(UserInputService:GetLastInputType().Name, GAMEPAD, 1, true) == 1
end

local function leftSpacing(): LeftStackRules.Spacing
	return {
		ScreenMargin = HudLook.number(N.ScreenMargin),
		RowGap = HudLook.number(N.RowGap),
		ButtonSize = HudLook.number(N.ButtonSize),
		ButtonGap = HudLook.number(N.ButtonGap),
	}
end

local function rowSpacing(): LeftStackRules.RowSpacing
	return {
		PadLeft = HudLook.number(N.PanelPadding),
		PadRight = HudLook.number(N.Unit),
		PadEnd = HudLook.number(N.PanelPadding),
		PadY = HudLook.number(N.Unit),
		SectionGap = HudLook.number(N.SectionGap),
		RowGap = HudLook.number(N.RowGap),
		ChipHeight = HudLook.number(N.ChipHeight),
	}
end

-- a plate row; its size, its corners and its parts' places are LeftStackRules.row's (layOut)
local function newRow(stack: Frame, order: number): (Frame, UICorner)
	local frame = Instance.new("Frame")
	frame.Name = NAME.Row
	frame.Size = UDim2.fromOffset(0, 0)
	frame.LayoutOrder = order
	HudText.plate(frame, HudText.PlateRole.Panel)
	local corner = HudLook.corner(frame)
	frame.Parent = stack
	return frame, corner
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
	label.AnchorPoint = Vector2.new(LEFT, MIDDLE)
	label.LayoutOrder = order
	return label
end

local function newChip(frame: Frame, part: MixLineView.Part, order: number, deps: Deps): HudChips.Chip
	local verb = part.verb
	local chip = HudChips.chip(frame, {
		text = part.text,
		role = MixLineCardView.buttonRole(part),
		state = if verb ~= nil then HudNames.State.Lit else HudNames.State.Unavailable,
		size = HudText.Size.Label,
		height = HudLook.number(N.ChipHeight), -- a plate's line: a Primary's MainButtonHeight would overrun it
		onActivated = function()
			if verb ~= nil then
				deps.send(verb)
			end
		end,
	})
	chip.root.Name = NAME.Part
	chip.root.AnchorPoint = Vector2.new(LEFT, MIDDLE)
	chip.root.LayoutOrder = order
	return chip
end

-- the widest a part's words may be, reference px: its reserve (else its words) estimated at its label's text size, and a
-- button's ChipPaddingX each side
local function widestOf(part: MixLineView.Part, handle: Handle): number
	local words = if part.reserve ~= nil then part.reserve else part.text
	local advance = HudLook.number(N.TextAdvanceEstimate)
	if handle.chip ~= nil then
		local chip = handle.chip
		return HudLayout.estimateWidth(words, chip.label.TextSize, advance) + 2 * HudLook.number(N.ChipPaddingX)
	end
	local label = handle.label :: TextLabel
	return HudLayout.estimateWidth(words, label.TextSize, advance)
end

-- the row's parts laid on its lines in `room` reference px (LeftStackRules.row) at UIScale s: the lines wrapped again only
-- for a new room, the frame as wide as the parts need and as tall as LeftStackRules.kept of their height and `keptHeight`,
-- each part at its line's middle; returns that height
local function layOut(built: Built, room: number, s: number, keptHeight: number?): number
	local card = built.card
	if card ~= nil then
		return LeftStackRules.kept(card.frame.Size.Y.Offset, keptHeight)
	end
	local R = rowSpacing()
	if built.room ~= room then
		built.lineOf, built.room = LeftStackRules.wrap(built.widest, room, R), room
	end
	local widths: { number } = {}
	for _, part in built.parts do
		table.insert(widths, if s > 0 then part.AbsoluteSize.X / s else 0)
	end
	local box = LeftStackRules.row(widths, room, R, built.buttons, built.lineOf)
	for i, part in built.parts do
		local y = R.PadY + (box.line[i] - 1) * (R.ChipHeight + R.RowGap) + R.ChipHeight / 2
		part.Position = UDim2.fromOffset(box.xs[i], y)
	end
	local corner = built.corner
	if corner ~= nil then
		corner.CornerRadius = if box.round then ROUND else UDim.new(0, HudLook.number(N.CornerRadius))
	end
	local h = LeftStackRules.kept(box.h, keptHeight)
	built.frame.Size = UDim2.fromOffset(box.w, h)
	return h
end

local NO_ROOM = -1 -- a row's room before its first lay: never a real room, so the first lay wraps it

local function newBuilt(frame: Frame, row: MixLineView.Row, corner: UICorner?, card: MixLineCardView.Built?): Built
	return {
		frame = frame,
		shape = shapeOf(row),
		handles = {},
		parts = {},
		buttons = {},
		widest = {},
		lineOf = {},
		room = NO_ROOM,
		corner = corner,
		connections = {},
		card = card,
	}
end

local function build(stack: Frame, row: MixLineView.Row, order: number, deps: Deps, room: number): Built
	local card = row.card
	if card ~= nil then
		local drawn = MixLineCardView.new(stack, card, order, room, deps.send)
		return newBuilt(drawn.frame, row, nil, drawn)
	end
	local frame, corner = newRow(stack, order)
	local built = newBuilt(frame, row, corner, nil)
	for i, part in row.parts do
		local handle: Handle
		if part.kind == PartKind.Button then
			local chip = newChip(built.frame, part, i, deps)
			handle = { label = nil, chip = chip }
			table.insert(built.parts, chip.root)
		else
			local label = newLabel(built.frame, part, i)
			handle = { label = label, chip = nil }
			table.insert(built.parts, label)
		end
		table.insert(built.handles, handle)
		table.insert(built.buttons, part.kind == PartKind.Button)
		table.insert(built.widest, widestOf(part, handle))
	end
	return built
end

-- the row's new words; a part's words past the widest it was wrapped for (new words its reserve did not cover, a second
-- invite's longer name) wrap the row again at its next lay, so it never runs past its room
local function retext(built: Built, row: MixLineView.Row)
	local card, drawn = row.card, built.card
	if card ~= nil and drawn ~= nil then
		MixLineCardView.retext(drawn, card)
	end
	for i, part in row.parts do
		local handle = built.handles[i]
		if handle.chip ~= nil then
			HudChips.text(handle.chip, part.text)
		elseif handle.label ~= nil then
			HudText.text(handle.label, part.text)
			HudText.role(handle.label, textRole(part))
		end
		local widest = widestOf(part, handle)
		if widest > built.widest[i] then
			built.widest[i], built.room = widest, NO_ROOM
		end
	end
end

local function destroy(built: Built)
	for _, connection in built.connections do
		connection:Disconnect()
	end
	for _, handle in built.handles do
		if handle.chip ~= nil then
			HudChips.destroy(handle.chip)
		end
	end
	if built.card ~= nil then
		MixLineCardView.destroy(built.card)
	end
	built.frame:Destroy()
end

local function newStack(scope: Scope.Scope): (Frame, UIScale)
	local stack = Instance.new("Frame")
	stack.Name = NAME.Stack
	stack.BackgroundTransparency = 1
	stack.AutomaticSize = Enum.AutomaticSize.XY
	stack.Size = UDim2.fromOffset(0, 0)
	stack.AnchorPoint = Vector2.new(LEFT, 0)
	stack.Visible = false
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, HudLook.number(N.RowGap))
	list.Parent = stack
	local scale = Instance.new("UIScale")
	scale.Parent = stack
	local function rescale()
		local ref = HudLook.number(N.ReferenceHeight)
		scale.Scale = SettingsRules.scale(HudViewport.height(ref), {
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
	for _, c in HudViewport.watch(rescale) do
		scope:add(c)
	end
	return stack, scale
end

-- a full-screen clear frame the stack stands in, hidden while the stack steps aside for an open edge panel
local function newYield(gui: ScreenGui): Frame
	local holder = Instance.new("Frame")
	holder.Name = NAME.Yield
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui
	return holder
end

function MixLineHudView.new(playerGui: Instance, deps: Deps, scope: Scope.Scope): View
	local gui = Instance.new("ScreenGui")
	gui.Name = NAME.Gui
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = deps.order
	local holder = newYield(gui)
	local stack, scale = newStack(scope)
	stack.Parent = holder
	local L = leftSpacing()
	local built: { [string]: Built } = {}
	local heights: { [string]: number } = {} -- each row's kept height by row id while the stack is up, reference px

	-- the room a row has short of the centre column, reference px
	local function room(): number
		local s = scale.Scale
		return if s > 0 then LeftStackRules.room(HudViewport.area(gui).X, L, s) / s else 0
	end
	local function layRow(id: string, b: Built)
		heights[id] = layOut(b, room(), scale.Scale, heights[id])
	end
	local function layAll()
		for id, b in built do
			layRow(id, b)
		end
	end
	local function yieldCheck()
		local open = deps.player:GetAttribute(deps.edgeOpen)
		local panel: EdgeBox.Box? = nil
		if type(open) == "string" then
			panel = EdgeBox.read(deps.player, EdgeBox.name(deps.edgeBox, open), gui.AbsolutePosition)
		end
		local p, size = stack.AbsolutePosition - gui.AbsolutePosition, stack.AbsoluteSize
		local yielding = LeftStackRules.yields(panel, { x = p.X, y = p.Y, w = size.X, h = size.Y })
		-- the call-up stays on top of an open edge panel for its call (item 165.2); every other card steps aside
		local callUp = built[MixLineView.RowId.Line]
		holder.Visible = not yielding or callUp ~= nil
		for id, b in built do
			b.frame.Visible = not yielding or id == MixLineView.RowId.Line
		end
	end
	local function place()
		local x = LeftStackRules.x(L, scale.Scale)
		local p = stack.Position
		if p.X.Scale ~= 0 or p.X.Offset ~= x then
			stack.Position = UDim2.new(0, x, p.Y.Scale, p.Y.Offset)
		end
		layAll()
		yieldCheck()
	end
	scope:add(gui:GetPropertyChangedSignal(SIZE_PROPERTY):Connect(place))
	scope:add(scale:GetPropertyChangedSignal(SCALE_PROPERTY):Connect(place))
	scope:add(stack:GetPropertyChangedSignal(SIZE_PROPERTY):Connect(yieldCheck))
	scope:add(stack:GetPropertyChangedSignal(POSITION_PROPERTY):Connect(yieldCheck))
	scope:add(deps.player.AttributeChanged:Connect(function(attribute: string)
		if attribute == deps.edgeOpen or EdgeBox.isName(deps.edgeBox, attribute) then
			yieldCheck()
		end
	end))
	scope:add(TopStack.claim(TopStack.Slot.Dj, stack))

	-- the turn-end card whose action has not taken the gamepad's focus yet, until it does or the card goes
	local focusCard: { drawn: MixLineCardView.Built, card: MixLineView.Card }? = nil
	-- the stack is on the screen: no hidden frame over it (TopStack's holder under the open DJ panel, the yield)
	local function shown(): boolean
		local node: Instance? = stack
		while node ~= nil and node ~= gui do
			if node:IsA("GuiObject") and not node.Visible then
				return false
			end
			node = node.Parent
		end
		return node == gui and gui.Enabled
	end
	-- the drawn turn-end card, nil with none
	local function drawnCard(): MixLineCardView.Built?
		local b = built[MixLineView.RowId.Set]
		return if b ~= nil then b.card else nil
	end
	-- B on a shown card: the focus goes back to the game if it was on the card, and the caller closes it
	local function onClose(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		local card = drawnCard()
		if card == nil then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			local selected = GuiService.SelectedObject
			if selected ~= nil and selected:IsDescendantOf(card.frame) then
				GuiService.SelectedObject = nil
			end
			deps.close()
		end
		return Enum.ContextActionResult.Sink
	end
	local closeBound = false
	local function closeCheck()
		local want = drawnCard() ~= nil and shown()
		if want == closeBound then
			return
		end
		closeBound = want
		if want then
			ContextActionService:BindActionAtPriority(NAME.CloseAction, onClose, false, CLOSE_PRIORITY, CLOSE_KEY)
		else
			ContextActionService:UnbindAction(NAME.CloseAction)
		end
	end
	local function focusCheck()
		closeCheck()
		local pending = focusCard
		if pending == nil or not MixLineView.takesFocus(pending.card, shown(), gamepadInUse()) then
			return
		end
		focusCard = nil
		local target = MixLineCardView.focusTarget(pending.drawn)
		if target ~= nil then
			GuiService.SelectedObject = target
		end
	end
	scope:add(stack.AncestryChanged:Connect(focusCheck))
	scope:add(stack:GetPropertyChangedSignal(VISIBLE_PROPERTY):Connect(focusCheck))
	scope:add(holder:GetPropertyChangedSignal(VISIBLE_PROPERTY):Connect(focusCheck))
	scope:add(UserInputService.LastInputTypeChanged:Connect(focusCheck))
	scope:add(function()
		ContextActionService:UnbindAction(NAME.CloseAction)
		closeBound = false
		for _, b in built do
			destroy(b)
		end
		built = {}
	end)
	scope:add(gui)
	gui.Parent = playerGui
	HudViewport.confine(gui)

	-- a new row laid out now and again whenever one of its parts changes size (its words, a measured width)
	local function add(row: MixLineView.Row, order: number): Built
		local b = build(stack, row, order, deps, room())
		local card, drawn = row.card, b.card
		if card ~= nil and drawn ~= nil then
			focusCard = { drawn = drawn, card = card }
		end
		for _, part in b.parts do
			table.insert(
				b.connections,
				part:GetPropertyChangedSignal(SIZE_PROPERTY):Connect(function()
					layRow(row.id, b)
				end)
			)
		end
		layRow(row.id, b)
		return b
	end

	-- a row going takes its card's pending focus with it
	local function dropFocus(b: Built)
		local pending = focusCard
		if pending ~= nil and pending.drawn == b.card then
			focusCard = nil
		end
	end

	local view = {} :: View
	function view.render(model: MixLineView.Model)
		local wanted: { [string]: boolean } = {}
		for order, row in model.rows do
			wanted[row.id] = true
			local existing: Built? = built[row.id]
			if existing ~= nil and existing.shape ~= shapeOf(row) then
				dropFocus(existing)
				destroy(existing)
				existing = nil
			end
			if existing == nil then
				built[row.id] = add(row, order)
			else
				existing.frame.LayoutOrder = order
				retext(existing, row)
				layRow(row.id, existing)
			end
		end
		for id, b in built do
			if not wanted[id] then
				dropFocus(b)
				destroy(b)
				built[id] = nil
			end
		end
		stack.Visible = #model.rows > 0
		if not stack.Visible then
			heights = {}
		end
		place()
		focusCheck()
	end
	return view
end

return MixLineHudView
