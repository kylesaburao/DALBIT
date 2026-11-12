--!strict
-- MixLineHudView: the DJ line's rows on the screen, one ScreenGui in the player's PlayerGui
-- (docs/detail-notes/61/dj-workflow.md sections 1 and 2; the HallStrip and Moments boards; brief 61 item 149). One vertical
-- stack at the screen's left edge under the hall chat window, in TopStack's Dj slot (the Left column: TopStack sets its top
-- under the chat, LeftStackRules.x its left edge), holding the rows MixLineView.model gives, left-aligned, each drawn as
-- MixLineView.rowLook says: a row with words a glass plate with its parts laid in lines by LeftStackRules.row (one line
-- while they fit the room LeftStackRules.room leaves short of the screen's centre column, else as many as they need, each
-- ChipHeight with RowGap between and around them), StripPaddingX in from the plate's ends and SectionGap between parts (all
-- Kit.Display through HudLook). A text part is a HudText label, Secondary when dim; a button is a HudChips chip in the Lit
-- ring (the LED), a PRIMARY one also filled, a DANGER one in the danger ring with its words still Led. A row of Spacer parts
-- (the strip's kept place) is a clear frame with nothing drawn (no fill, stroke or words). Each row keeps the tallest height it
-- has drawn while the stack has stayed up (LeftStackRules.kept, by row id; the strip's kept place takes the strip's), its
-- lines from its top, so a skip, the decks emptying or a clock's digits never shorten a card and move the cards under it. The Notice row (a
-- passing message) is the model's last, so it never moves a card with buttons. A row is rebuilt only when its shape (its
-- parts' kinds and verbs) changes; otherwise only the words change and its lines are laid again, so a clock ticking never
-- replaces a button under a press. The stack scales with the HUD (SettingsRules.scale) and hides while it has no rows; it
-- steps aside (hidden) while an open edge panel's published box (EdgeBox) overlaps it (LeftStackRules.yields), as the MOON
-- panel and the hall DJ panel do over the left of the screen, and comes back when the panel closes or moves off it. Its
-- instances and connections are the scope's.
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
local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudViewport = require("./HudViewport")
local LeftStackRules = require("./LeftStackRules")
local SettingsRules = require("./SettingsRules")
local TopStack = require("./TopStack")

export type Deps = { send: (verb: string) -> (), danger: Color3?, player: Player, edgeOpen: string, edgeBox: string }
export type View = { render: (model: MixLineView.Model) -> () }

type Handle = { label: TextLabel?, chip: HudChips.Chip? }
-- a drawn row: its frame, its shape, a handle per part, the parts' instances in order and the connections that lay it out
-- again when a part's size changes (none for a spacer)
type Built = {
	frame: Frame,
	shape: string,
	handles: { Handle },
	parts: { GuiObject },
	connections: { RBXScriptConnection },
}

local NAME = table.freeze({ Gui = "MixLineHud", Yield = "Yield", Stack = "Stack", Row = "Row", Part = "Part" })
local SHAPE_SEPARATOR = ","
local SIZE_PROPERTY, POSITION_PROPERTY, SCALE_PROPERTY = "AbsoluteSize", "AbsolutePosition", "Scale"
local N = HudLook.Name
local PartKind, PartRole = MixLineView.PartKind, MixLineView.PartRole
local LEFT, MIDDLE = 0, 0.5 -- a part's AnchorPoint: its left edge, its line's middle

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
		StripPaddingX = HudLook.number(N.StripPaddingX),
		SectionGap = HudLook.number(N.SectionGap),
		RowGap = HudLook.number(N.RowGap),
		ChipHeight = HudLook.number(N.ChipHeight),
	}
end

-- a row that only keeps its height: a clear frame, no plate, stroke or parts
local function newSpacer(stack: Frame, order: number, look: MixLineView.RowLook, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = NAME.Row
	local clear = look.transparency
	assert(clear ~= nil, "MixLineHudView: a spacer row's look names its transparency")
	frame.BackgroundTransparency = clear
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromOffset(0, height)
	frame.LayoutOrder = order
	frame.Parent = stack
	return frame
end

-- a plate row; its size and its parts' places are LeftStackRules.row's (layOut)
local function newRow(stack: Frame, order: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = NAME.Row
	frame.Size = UDim2.fromOffset(0, 0)
	frame.LayoutOrder = order
	HudText.plate(frame, HudText.PlateRole.Panel)
	HudLook.corner(frame)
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
	label.AnchorPoint = Vector2.new(LEFT, MIDDLE)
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
	chip.root.AnchorPoint = Vector2.new(LEFT, MIDDLE)
	chip.root.LayoutOrder = order
	return chip
end

-- the row's parts laid in lines in `room` reference px (LeftStackRules.row) at UIScale s: the frame as wide as they need and
-- as tall as LeftStackRules.kept of their height and `keptHeight`, each part at its line's middle; returns that height
local function layOut(built: Built, room: number, s: number, keptHeight: number?): number
	local R = rowSpacing()
	local widths: { number } = {}
	for _, part in built.parts do
		table.insert(widths, if s > 0 then part.AbsoluteSize.X / s else 0)
	end
	local box = LeftStackRules.row(widths, room, R)
	for i, part in built.parts do
		local y = R.RowGap + (box.line[i] - 1) * (R.ChipHeight + R.RowGap) + R.ChipHeight / 2
		part.Position = UDim2.fromOffset(box.xs[i], y)
	end
	local h = LeftStackRules.kept(box.h, keptHeight)
	built.frame.Size = UDim2.fromOffset(box.w, h)
	return h
end

local function build(stack: Frame, row: MixLineView.Row, order: number, deps: Deps, keptHeight: number?): Built
	local look = MixLineView.rowLook(row, sizes())
	local handles: { Handle } = {}
	if not look.plate then
		for _ in row.parts do
			table.insert(handles, { label = nil, chip = nil })
		end
		local frame = newSpacer(stack, order, look, LeftStackRules.kept(look.height, keptHeight))
		return { frame = frame, shape = shapeOf(row), handles = handles, parts = {}, connections = {} }
	end
	local frame = newRow(stack, order)
	local parts: { GuiObject } = {}
	for i, part in row.parts do
		if part.kind == PartKind.Button then
			local chip = newChip(frame, part, i, deps)
			table.insert(handles, { label = nil, chip = chip })
			table.insert(parts, chip.root)
		else
			local label = newLabel(frame, part, i)
			table.insert(handles, { label = label, chip = nil })
			table.insert(parts, label)
		end
	end
	return { frame = frame, shape = shapeOf(row), handles = handles, parts = parts, connections = {} }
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
	for _, connection in built.connections do
		connection:Disconnect()
	end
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
		if #b.parts > 0 then
			heights[id] = layOut(b, room(), scale.Scale, heights[id])
		end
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
		holder.Visible = not LeftStackRules.yields(panel, { x = p.X, y = p.Y, w = size.X, h = size.Y })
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
	scope:add(function()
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
		local b = build(stack, row, order, deps, heights[row.id])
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
				built[row.id] = add(row, order)
			else
				existing.frame.LayoutOrder = order
				retext(existing, row)
				layRow(row.id, existing)
			end
		end
		for id, b in built do
			if not wanted[id] then
				destroy(b)
				built[id] = nil
			end
		end
		stack.Visible = #model.rows > 0
		if not stack.Visible then
			heights = {}
		end
		place()
	end
	return view
end

return MixLineHudView
