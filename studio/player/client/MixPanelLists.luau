--!strict
-- MixPanelLists: the contents of the DJ panel's two scrolling lists, the deck's LOAD list and the INVITE B2B guest picker, drawn
-- into the Overlay frames MixPanelLayout places (brief 61 items 93 and 133; the States board). Roblox glue over plain data: the rows
-- are MixTrackList's or the guest names; a press goes to onPick(listName, rowId). A header row (title left, note right) sits over a
-- ScrollingFrame of rows (title over detail), each at least MixConfig.Input.TouchTarget tall; a list with no rows shows its empty
-- words. Rows are rebuilt only when what they say changes. Every connection and instance is the scope's.
--   MixPanelLists.new(scope, onPick) -> Lists
--     lists.render(name, frame, spec, scale)   draws spec in frame (the layout element `name`) at the panel's scale; frame nil: nothing
--     lists.forget(name)                       drops a list's rows (its frame stays the layout's)
--     lists.firstRow(name) -> GuiObject?       the first row, for the gamepad's selection
-- Types: Item, Spec, Lists.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelLists. Mirror of studio/player/client/MixPanelLists.luau.
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixConfig = require("../DalbitMix/MixConfig")
local Scope = require("../DalbitShared/Scope")

local Name = HudLook.Name
local CLEAR = 1
local HEADER = "Header"
local NOTE = "Note"
local SCROLL = "Rows"
local EMPTY = "Empty"
local TITLE = "Title"
local DETAIL = "Detail"
local SCROLLBAR_UNITS = 1 -- the scroll bar's width, in Kit.Display units
local HALF = 0.5

export type Item = { id: string, title: string, detail: string? }
export type Spec = { header: string, note: string, items: { Item }, empty: string? }
export type Lists = {
	render: (name: string, frame: GuiObject?, spec: Spec?, scale: number) -> (),
	forget: (name: string) -> (),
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

local function ensureParts(frame: GuiObject)
	if frame:FindFirstChild(SCROLL) ~= nil then
		return
	end
	label(frame, HEADER, HudText.Role.Primary, Enum.TextXAlignment.Left)
	label(frame, NOTE, HudText.Role.Secondary, Enum.TextXAlignment.Right)
	label(frame, EMPTY, HudText.Role.Secondary, Enum.TextXAlignment.Left)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = SCROLL
	scroll.BackgroundTransparency = CLEAR
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
end

local function placeParts(frame: GuiObject, scale: number)
	local pad = HudLook.number(Name.RowGap) * scale
	local rowH = MixConfig.Input.TouchTarget * scale
	local inner = frame.AbsoluteSize.X - 2 * pad
	for _, name in { HEADER, NOTE } do
		local text = frame:FindFirstChild(name) :: TextLabel
		text.Position = UDim2.fromOffset(pad, pad)
		text.Size = UDim2.fromOffset(inner, rowH)
		HudText.scale(text, scale)
	end
	local empty = frame:FindFirstChild(EMPTY) :: TextLabel
	empty.Position = UDim2.fromOffset(pad, pad + rowH)
	empty.Size = UDim2.fromOffset(inner, rowH)
	HudText.scale(empty, scale)
	local scroll = frame:FindFirstChild(SCROLL) :: ScrollingFrame
	scroll.Position = UDim2.fromOffset(pad, pad + rowH)
	scroll.Size = UDim2.fromOffset(inner, math.max(0, frame.AbsoluteSize.Y - 2 * pad - rowH))
	scroll.ScrollBarThickness = HudLook.number(Name.Unit) * SCROLLBAR_UNITS * scale
	local layout = scroll:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	layout.Padding = UDim.new(0, pad)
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
	button.BackgroundColor3 = HudLook.color(Name.Button)
	button.BackgroundTransparency = HudLook.number(Name.ButtonTransparency)
	button.BorderSizePixel = 0
	HudLook.corner(button)
	HudText.ring(button, HudText.RingRole.Rest)
	local pad = HudLook.number(Name.ChipPaddingX) * scale
	local half = MixConfig.Input.TouchTarget * scale * HALF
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
		HudText.text(text, if part == TITLE then item.title else item.detail or "")
	end
	rows:add(button)
	rows:add(button.Activated:Connect(pick))
end

function MixPanelLists.new(scope: Scope.Scope, onPick: (string, string) -> ()): Lists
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
		ensureParts(frame)
		placeParts(frame, scale)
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
		forget = function(name: string)
			local widget = widgets[name]
			if widget ~= nil then
				widget.rows:clean()
				widget.signature = ""
			end
		end,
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
