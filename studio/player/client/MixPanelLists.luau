--!strict
-- MixPanelLists: the contents of the DJ panel's two scrolling lists, the deck's LOAD list and the INVITE B2B guest picker, drawn
-- into the Overlay frames MixPanelLayout places (brief 61 items 93 and 133; the States board) on their Opaque plate. Roblox glue over
-- plain data: the rows are MixTrackList's or the guest names; a press goes to onPick(listName, rowId). A header row (title left on
-- the VALUE tier, then the note, then the round close X at the row's right end, MixListHeaderRules' boxes) sits over a ScrollingFrame of rows (title over detail), each at least MixConfig.Input.TouchTarget
-- tall; a list with no rows shows its empty words. A row is the house ListRow's pick row in paint (HudListRules.look): plain at
-- rest, the Led tint under the pointer and on a press, no ring (a ring means selected); its gamepad focus ring is drawn inside
-- its edge (HudChips.focus), and the scroll bar keeps its own width at the rows' right (VerticalScrollBarInset), so nothing of a
-- row is clipped by the list's edges or hidden under the bar. A row's title is cut to whole words to its row (HudTypeRules.cut,
-- widths HudFontMetrics' at the panel's scale). Rows are rebuilt only when what they say changes. Every connection and instance
-- is the scope's.
--   MixPanelLists.new(scope, onPick, onClose) -> Lists   onClose(): the X was pressed (the panel's one list close)
--     lists.render(name, frame, spec, scale)   draws spec in frame (the layout element `name`) at the panel's scale; frame nil: nothing
--     lists.firstRow(name) -> GuiObject?       the first row, for the gamepad's selection
-- Types: Item, Spec, Lists.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelLists. Mirror of studio/player/client/MixPanelLists.luau.
local ButtonRoles = require("./ButtonRoles")
local HudChips = require("./HudChips")
local HudFontMetrics = require("./HudFontMetrics")
local HudIcons = require("./HudIcons")
local HudListRules = require("./HudListRules")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudTypeRules = require("./HudTypeRules")
local MixConfig = require("../DalbitMix/MixConfig")
local MixListHeaderRules = require("./MixListHeaderRules")
local Scope = require("../DalbitShared/Scope")

local Name = HudLook.Name
local CLEAR = 1
local HEADER = "Header"
local NOTE = "Note"
local CLOSE = "Close"
local SCROLL = "Rows"
local EMPTY = "Empty"
local TITLE = "Title"
local DETAIL = "Detail"
local HALF = 0.5
local SIZE_SUFFIX = "TextSize" -- Kit.Display's <size>TextSize, the way HudText names a text size
local INTERACTION: { [Enum.GuiState]: ButtonRoles.Interaction } = table.freeze({
	[Enum.GuiState.Hover] = ButtonRoles.Interaction.Hover,
	[Enum.GuiState.Press] = ButtonRoles.Interaction.Press,
})

export type Item = { id: string, title: string, detail: string? }
export type Spec = { header: string, note: string, items: { Item }, empty: string? }
export type Lists = {
	render: (name: string, frame: GuiObject?, spec: Spec?, scale: number) -> (),
	firstRow: (name: string) -> GuiObject?,
}
type Widget = { frame: GuiObject, signature: string, rows: Scope.Scope }

local MixPanelLists = {}

local function signatureOf(spec: Spec, scale: number): string
	local parts = { spec.header, spec.note, tostring(scale), spec.empty or "" }
	for _, item in spec.items do
		table.insert(parts, `{item.id}|{item.title}|{item.detail or ""}`)
	end
	return table.concat(parts, "\n")
end

local function label(parent: Instance, name: string, role: string, align: Enum.TextXAlignment): TextLabel
	local text = HudText.new("TextLabel", parent, { size = HudText.Size.Label, role = role }) :: TextLabel
	text.Name = name
	text.TextXAlignment = align
	return text
end

local function ensureParts(frame: GuiObject, onClose: () -> ())
	if frame:FindFirstChild(SCROLL) ~= nil then
		return
	end
	local header =
		HudText.new("TextLabel", frame, { size = HudText.Size.Chip, role = HudText.Role.Primary }) :: TextLabel
	header.Name = HEADER
	header.TextXAlignment = Enum.TextXAlignment.Left
	label(frame, NOTE, HudText.Role.Secondary, Enum.TextXAlignment.Right)
	local close =
		HudChips.chip(frame, { kind = HudNames.ChipKind.Square, icon = HudIcons.Name.cross, onActivated = onClose })
	close.root.Name = CLOSE
	label(frame, EMPTY, HudText.Role.Secondary, Enum.TextXAlignment.Left)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = SCROLL
	scroll.BackgroundTransparency = CLEAR
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	scroll.ScrollBarImageColor3 = HudLook.color(Name.Led)
	scroll.ScrollBarImageTransparency = 0
	scroll.Parent = frame
	local inset = Instance.new("UIPadding") -- the rows' room from the scroll bar, set with the scale
	inset.Parent = scroll
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
end

local function placeParts(frame: GuiObject, scale: number, note: string)
	local pad = HudLook.number(Name.RowGap) * scale
	local rowH = MixConfig.Input.TouchTarget * scale
	local inner = frame.AbsoluteSize.X - 2 * pad
	-- the header row (MixListHeaderRules): the close X at the right end, the note's own-width box left of it, the title's in the rest
	local px = HudLook.number(HudText.Size.Label .. SIZE_SUFFIX)
	local noteW =
		math.min(inner, HudTypeRules.box(HudText.upper(note), px, HudTypeRules.atScale(HudFontMetrics.width, scale)))
	local boxes = MixListHeaderRules.header(inner, pad, rowH, noteW)
	local header = frame:FindFirstChild(HEADER) :: TextLabel
	header.Position = UDim2.fromOffset(pad + boxes.title.x, pad)
	header.Size = UDim2.fromOffset(boxes.title.w, rowH)
	HudText.scale(header, scale)
	local noteLabel = frame:FindFirstChild(NOTE) :: TextLabel
	noteLabel.Position = UDim2.fromOffset(pad + boxes.note.x, pad)
	noteLabel.Size = UDim2.fromOffset(boxes.note.w, rowH)
	local close = frame:FindFirstChild(CLOSE) :: TextButton
	close.Position = UDim2.fromOffset(pad + boxes.close.x, pad)
	close.Size = UDim2.fromOffset(boxes.close.w, rowH)
	HudText.scale(noteLabel, scale)
	local empty = frame:FindFirstChild(EMPTY) :: TextLabel
	empty.Position = UDim2.fromOffset(pad, pad + rowH)
	empty.Size = UDim2.fromOffset(inner, rowH)
	HudText.scale(empty, scale)
	local scroll = frame:FindFirstChild(SCROLL) :: ScrollingFrame
	scroll.Position = UDim2.fromOffset(pad, pad + rowH)
	scroll.Size = UDim2.fromOffset(inner, math.max(0, frame.AbsoluteSize.Y - 2 * pad - rowH))
	scroll.ScrollBarThickness = HudLook.number(Name.ScrollBarWidth) * scale
	local inset = scroll:FindFirstChildWhichIsA("UIPadding") :: UIPadding
	inset.PaddingRight = UDim.new(0, HudLook.number(Name.Unit) * scale)
	local layout = scroll:FindFirstChildWhichIsA("UIListLayout") :: UIListLayout
	layout.Padding = UDim.new(0, pad)
end

-- a row's title as shown in `width` screen px at the panel's scale: whole, or cut to whole words before the ellipsis
local function titleIn(title: string, width: number, scale: number): string
	local px = HudLook.number(HudText.Size.Label .. SIZE_SUFFIX)
	return HudTypeRules.cut(HudText.upper(title), width, HudTypeRules.atScale(HudFontMetrics.width, scale), px)
end

local function newRow(
	scroll: ScrollingFrame,
	item: Item,
	order: number,
	scale: number,
	rows: Scope.Scope,
	pick: () -> ()
)
	local button = HudText.new("TextButton", scroll, { size = HudText.Size.Label }) :: TextButton
	button.Name = item.id
	button.LayoutOrder = order
	button.Size = UDim2.new(1, 0, 0, MixConfig.Input.TouchTarget * scale)
	button.BackgroundColor3 = HudLook.color(Name.Led)
	button.BorderSizePixel = 0
	HudLook.corner(button)
	HudChips.focus(button, nil, true)
	local tints: HudListRules.Tints =
		{ hover = HudLook.number(Name.HighlightTransparency), press = HudLook.number(Name.SelectedFillTransparency) }
	local function paint(interaction: ButtonRoles.Interaction)
		button.BackgroundTransparency = HudListRules.look(HudNames.PickState.Rest, interaction, tints).tint
	end
	paint(ButtonRoles.Interaction.Idle)
	local pad = HudLook.number(Name.ChipPaddingX) * scale
	local half = MixConfig.Input.TouchTarget * scale * HALF
	-- the row's width: the scroll's window (its bar's width taken off) less the rows' inset from the bar
	local inner = scroll.AbsoluteWindowSize.X - HudLook.number(Name.Unit) * scale
	for index, part in { TITLE, DETAIL } do
		local text = label(
			button,
			part,
			if part == TITLE then HudText.Role.Primary else HudText.Role.Secondary,
			Enum.TextXAlignment.Left
		)
		text.Position = UDim2.fromOffset(pad, (index - 1) * half)
		text.Size = UDim2.new(1, -2 * pad, 0, half)
		HudText.scale(text, scale)
		HudText.text(text, if part == TITLE then titleIn(item.title, inner - 2 * pad, scale) else item.detail or "")
	end
	rows:add(button)
	rows:add(button.Activated:Connect(pick))
	rows:add(button:GetPropertyChangedSignal("GuiState"):Connect(function()
		local now: ButtonRoles.Interaction? = INTERACTION[button.GuiState]
		paint(if now ~= nil then now else ButtonRoles.Interaction.Idle)
	end))
end

function MixPanelLists.new(scope: Scope.Scope, onPick: (string, string) -> (), onClose: () -> ()): Lists
	local widgets: { [string]: Widget } = {}

	local function widgetFor(name: string, frame: GuiObject): Widget
		local widget = widgets[name]
		if widget == nil or widget.frame ~= frame then
			if widget ~= nil then
				widget.rows:clean()
			end
			local rows = Scope.new()
			scope:add(function()
				rows:clean()
			end)
			widget = { frame = frame, signature = "", rows = rows }
			widgets[name] = widget
		end
		return widget :: Widget
	end

	local function render(name: string, frame: GuiObject?, spec: Spec?, scale: number)
		if frame == nil or spec == nil then
			return
		end
		local widget = widgetFor(name, frame)
		local signature = signatureOf(spec, scale) .. tostring(frame.AbsoluteSize)
		if widget.signature == signature then
			return
		end
		widget.signature = signature
		widget.rows:clean()
		ensureParts(frame, onClose)
		placeParts(frame, scale, spec.note)
		HudText.text(frame:FindFirstChild(HEADER) :: TextLabel, spec.header)
		HudText.text(frame:FindFirstChild(NOTE) :: TextLabel, spec.note)
		local scroll = frame:FindFirstChild(SCROLL) :: ScrollingFrame
		local empty = frame:FindFirstChild(EMPTY) :: TextLabel
		HudText.text(empty, spec.empty or "")
		empty.Visible = #spec.items == 0
		scroll.Visible = #spec.items > 0
		for order, item in spec.items do
			newRow(scroll, item, order, scale, widget.rows, function()
				onPick(name, item.id)
			end)
		end
	end

	return {
		render = render,
		firstRow = function(name: string): GuiObject?
			local widget = widgets[name]
			if widget == nil then
				return nil
			end
			local scroll = widget.frame:FindFirstChild(SCROLL)
			if scroll == nil then
				return nil
			end
			for _, child in scroll:GetChildren() do
				if child:IsA("TextButton") then
					return child
				end
			end
			return nil
		end,
	}
end

return table.freeze(MixPanelLists)
