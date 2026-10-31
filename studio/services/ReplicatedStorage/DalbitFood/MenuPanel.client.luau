-- The MENU panel (phase 6b1, decisions 3 and 38; README section 15 "House UI kit"): where a diner at a grill table picks
-- what to order, on each client, in the lift HUD's language.
-- It opens when the server sends OpenMenu with a table's key (the tablet's prompt at the table; ServerScriptService.
-- DalbitFood.Menu) and closes when the server sends it nil (the player stood up or walked away), when another edge
-- panel opens (it is one of the edge panels of which one is open at a time: EdgeSlot.panel, by Kit.Display.
-- EdgeOpenAttribute, under its own name, Kit.Food.Menu's EdgeSelf), and when the server sends the key it is open at
-- again (the prompt pressed twice: no edge panel has a close button). It has no disc: it stands centred on the right,
-- clear of the column of discs (SettingsRules.panel, as if a disc stood in the column's place) within the screen's
-- margins and the topbar's inset (IgnoreGuiInset false).
-- One glass plate in the Panel plate role (HudText.plate), PanelPadding inside, its sections SectionGap apart:
--   the title MENU and the category chips (GRILL, SETS, PLATES, DRINKS, DESSERTS, SIGNATURE: Kit.Food.Menu's
--   Categories, ChipColumns to a row, the chosen one lit);
--   a scrolling list of the chosen category's items for the table's place (MenuData.list): a row has the item's glyph (a
--   vector shape per category for now: rotated Frames with UICorner, never an icon), its name over its English line
--   in the Secondary text role, and a count between a - chip (while the count is above none) and a + chip;
--   the ORDER bar: ORDER with the basket's count (it sends the basket and empties it; Disabled while empty), REFILL
--   BANCHAN and CHECK (each lit for FlashSeconds after a press);
--   YOUR ORDERS: a line per open order the server has sent (Orders): its items, and its state SENT, COOKING or ON ITS WAY.
-- The basket is held to Kit.Food.Menu's limits here as it is on the server (MaxPerItem, MaxLines, MaxPerOrder); the server
-- checks again. Every text is made through HudText (LabelFont, capitals, a role and size); a chip's ring through
-- HudText.ring in the ring roles. Sizes are px at ReferenceHeight under a UIScale of the HUD scale.
-- Values: ReplicatedStorage.DalbitFood.Menu (Kit.Food.Menu, items as JSON); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.MenuPanel. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local folder = script.Parent
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local config = folder:WaitForChild("Menu")
local remotes = folder:WaitForChild("Remotes")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local MenuData = require(folder:WaitForChild("MenuData"))
local EdgeSlot = require(playerFolder:WaitForChild("EdgeSlot"))
local HudText = require(playerFolder:WaitForChild("HudText"))
local SettingsRules = require(playerFolder:WaitForChild("SettingsRules"))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- Kit.Food.Menu read by name: MenuData's vocabulary and the spacing EdgeSlot and SettingsRules read
local V = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

local items: { MenuData.Item } = HttpService:JSONDecode(cfg(cfg("ItemsAttribute")))
local categories = MenuData.categories(V)
local PLACE: string = cfg("DefaultPlace") -- the place the table's menu lists
local EDGE_OPEN: string, PRESENCE: string, SELF: string = look("EdgeOpenAttribute"), look("EdgePresence"), cfg("EdgeSelf")
local stateList = string.split(cfg("States"), ",")
local MAX_ITEM, MAX_LINES, MAX_ORDER = cfg("MaxPerItem"), cfg("MaxLines"), cfg("MaxPerOrder")

-- ---------------------------------------------------------------- the look (Kit.Display, Kit.Food.Menu)
local RING_WIDTH: number = look("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: chips
local unit: number = cfg("Unit")
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number, chipH: number, chipPadX: number = cfg("LabelHeight"), cfg("ChipHeight"), cfg("ChipPaddingX")
local rowH: number, nameH: number, glyphSize: number = cfg("RowHeight"), cfg("NameHeight"), cfg("GlyphSize")
local countW: number, ordersH: number = cfg("CountWidth"), cfg("OrdersHeight")
local panelW: number = cfg("PanelWidth")
local innerW = panelW - 2 * panelPad
local buttonColor, buttonAlpha = look("Button"), look("ButtonTransparency")
local glyphColor, glyphAlpha = look("Led"), look("LedDim") -- a glyph is drawn at rest, as a Secondary text
local glyphWeight: number = cfg("GlyphWeight")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end
local function padding(inst: Instance, left: number, right: number, top: number, bottom: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom =
		UDim.new(0, left), UDim.new(0, right), UDim.new(0, top), UDim.new(0, bottom)
	p.Parent = inst
end
local function vertical(parent: Instance, gap: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = parent
	return l
end
-- a frame with no face
local function frame(parent: Instance, size: UDim2, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Frame"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Parent = parent
	return f
end
-- a ScrollingFrame with no face, its scroll bar drawn only while the content overflows it
local function scroller(parent: Instance, name: string): (ScrollingFrame, UIListLayout)
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 0
	s.ScrollBarImageColor3 = look("RingRest")
	s.ScrollBarImageTransparency = look("RingRestTransparency")
	s.Parent = parent
	padding(s, 0, rowGap, 0, 0) -- the scroll bar stands in this margin, never over a chip
	local l = vertical(s, rowGap)
	local function updateBar()
		s.ScrollBarThickness = if l.AbsoluteContentSize.Y > s.AbsoluteSize.Y then RING_WIDTH else 0
	end
	l:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateBar)
	s:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateBar)
	return s, l
end
-- a text across `parent`, in a size and role, aligned to a side
local function label(parent: Instance, text: string, size: string, role: string, side: Enum.TextXAlignment?): TextLabel
	local t = HudText.new("TextLabel", parent, { text = text, size = size, role = role })
	t.Size = UDim2.fromScale(1, 1)
	t.TextXAlignment = side or Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	return t
end

-- A chip: a flush pill button with a thin ring (the settings panel's), in one of three states: "Rest" (Secondary text,
-- Rest ring), "Lit" (Primary, Lit ring: the chosen option) or "Disabled" (Disabled text and ring: nothing to do now).
export type Chip = { button: TextButton, ring: UIStroke, set: (state: string) -> () }
local function chip(parent: Instance, text: string, size: UDim2): Chip
	local button = HudText.new("TextButton", nil, { text = text }) :: TextButton
	button.Size = size
	button.BackgroundColor3 = buttonColor
	button.BackgroundTransparency = buttonAlpha
	button.BorderSizePixel = 0
	corner(button, ROUND)
	padding(button, chipPadX, chipPadX, 0, 0)
	local ring = HudText.ring(button, "Rest")
	button.Parent = parent
	local function set(state: string)
		HudText.ringRole(ring, state)
		HudText.role(button, if state == "Lit" then "Primary" elseif state == "Disabled" then "Disabled" else "Secondary")
	end
	set("Rest")
	return { button = button, ring = ring, set = set }
end
-- a chip's width for its longest text, whole Units
local function chipWidth(...: string): number
	local w = 0
	for _, text in { ... } do
		w = math.max(w, HudText.width(text, "Chip"))
	end
	return math.ceil((w + 2 * chipPadX) / unit) * unit
end

-- ---------------------------------------------------------------- the glyphs
-- A vector shape per category, drawn in a GlyphSize box from Frames. Each part is { x, y (its centre), w, h (its size),
-- both shares of the box }, rot (degrees), round (UICorner's share of its shorter side; 0.5 a pill or a circle) and ring
-- (an outline GlyphWeight wide instead of a solid). `bar` is GlyphWeight's share of the box. The per-item glyphs replace
-- these. The shapes are named by Kit.Food.Menu's category words; a category without one gets the plain square.
local bar = glyphWeight / glyphSize
local SQUARE = { { x = 0.5, y = 0.5, w = 0.6, h = 0.6, round = 0.2, ring = true } }
local GLYPHS: { [string]: { any } } = {
	GRILL = { -- a grate: three bars
		{ x = 0.5, y = 0.2, w = 1, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.5, w = 1, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.8, w = 1, h = bar, round = 0.5 },
	},
	SETS = { -- two squares, one over the other
		{ x = 0.38, y = 0.38, w = 0.6, h = 0.6, round = 0.2, ring = true },
		{ x = 0.62, y = 0.62, w = 0.6, h = 0.6, round = 0.2, ring = true },
	},
	PLATES = { -- a plate: a rim and a well
		{ x = 0.5, y = 0.5, w = 0.95, h = 0.95, round = 0.5, ring = true },
		{ x = 0.5, y = 0.5, w = 0.5, h = 0.5, round = 0.5, ring = true },
	},
	DRINKS = { -- a glass and its straw
		{ x = 0.4, y = 0.58, w = 0.5, h = 0.8, round = 0.2, ring = true },
		{ x = 0.72, y = 0.3, w = bar, h = 0.55, round = 0.5, rot = 25 },
	},
	DESSERTS = { -- a scoop: a diamond on a rest
		{ x = 0.5, y = 0.4, w = 0.55, h = 0.55, round = 0.15, rot = 45 },
		{ x = 0.5, y = 0.92, w = 0.5, h = bar, round = 0.5 },
	},
	SIGNATURE = { -- a star: two squares, one turned
		{ x = 0.5, y = 0.5, w = 0.6, h = 0.6, round = 0.15 },
		{ x = 0.5, y = 0.5, w = 0.6, h = 0.6, round = 0.15, rot = 45 },
	},
}
local function glyph(parent: Instance, category: string)
	local box = frame(parent, UDim2.fromOffset(glyphSize, glyphSize), "Glyph")
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.Position = UDim2.fromScale(0, 0.5)
	for _, part in GLYPHS[category] or SQUARE do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(part.x, part.y)
		f.Size = UDim2.fromScale(part.w, part.h)
		f.Rotation = part.rot or 0
		f.BorderSizePixel = 0
		if part.ring then
			f.BackgroundTransparency = 1
			local line = Instance.new("UIStroke")
			line.Thickness = glyphWeight
			line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			line.Color = glyphColor
			line.Transparency = glyphAlpha
			line.Parent = f
		else
			f.BackgroundColor3 = glyphColor
			f.BackgroundTransparency = glyphAlpha
		end
		corner(f, UDim.new(part.round, 0))
		f.Parent = box
	end
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitMenu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge panels' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(panelW, cfg("PanelHeight"))
panel.Visible = false
HudText.plate(panel, "Panel")
corner(panel, UDim.new(0, cfg("CornerRadius")))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local body = frame(panel, UDim2.fromScale(1, 1), "Body")
padding(body, panelPad, panelPad, panelPad, panelPad)
vertical(body, sectionGap)

-- the title and the category chips
local chipRows = math.ceil(#categories / cfg("ChipColumns"))
local gridH = chipRows * chipH + (chipRows - 1) * rowGap
local headH = labelH + rowGap + gridH
local head = frame(body, UDim2.new(1, 0, 0, headH), "Head")
head.LayoutOrder = 1
vertical(head, rowGap)
label(frame(head, UDim2.new(1, 0, 0, labelH), "Title"), cfg("Title"), "Label", "Primary").Parent.LayoutOrder = 1
local grid = frame(head, UDim2.new(1, 0, 0, gridH), "Categories")
grid.LayoutOrder = 2
do
	local cells = Instance.new("UIGridLayout")
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.FillDirectionMaxCells = cfg("ChipColumns")
	cells.CellPadding = UDim2.fromOffset(rowGap, rowGap)
	cells.CellSize = UDim2.fromOffset((innerW - (cfg("ChipColumns") - 1) * rowGap) / cfg("ChipColumns"), chipH)
	cells.Parent = grid
end

-- the item list
local list = scroller(body, "Items")
list.LayoutOrder = 2

-- the ORDER bar: ORDER takes the width REFILL BANCHAN and CHECK leave
local barFrame = frame(body, UDim2.new(1, 0, 0, chipH), "Bar")
barFrame.LayoutOrder = 3
do
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = barFrame
end
local refillW, checkW = chipWidth(cfg("RefillText")), chipWidth(cfg("CheckText"))
local orderW = innerW - refillW - checkW - 2 * rowGap
local orderChip = chip(barFrame, string.format(cfg("OrderFormat"), 0), UDim2.fromOffset(orderW, chipH))
local refillChip = chip(barFrame, cfg("RefillText"), UDim2.fromOffset(refillW, chipH))
local checkChip = chip(barFrame, cfg("CheckText"), UDim2.fromOffset(checkW, chipH))
orderChip.button.LayoutOrder, refillChip.button.LayoutOrder, checkChip.button.LayoutOrder = 1, 2, 3

-- YOUR ORDERS
local ordersBox = frame(body, UDim2.new(1, 0, 0, labelH + rowGap + ordersH), "Orders")
ordersBox.LayoutOrder = 4
vertical(ordersBox, rowGap)
label(frame(ordersBox, UDim2.new(1, 0, 0, labelH), "Heading"), cfg("OrdersHeading"), "Label", "Primary").Parent.LayoutOrder = 1
local orderList = scroller(ordersBox, "Open")
orderList.Size = UDim2.new(1, 0, 0, ordersH)
orderList.LayoutOrder = 2
-- the width of the widest state word, whole Units: the state stands at the right of an order's line
local stateW = 0
for _, state in stateList do
	stateW = math.max(stateW, HudText.width(cfg("State" .. state), "Label"))
end
stateW = math.ceil(stateW / unit) * unit

-- ---------------------------------------------------------------- the state
local tableKey: string? = nil -- the table the panel is open at
local category: string = categories[1] -- the chosen category
local basket: MenuData.Basket = {}
local ordersAt: { [string]: { any } } = {} -- table key -> its open orders as last sent

local rowViews: { [string]: { row: Frame, count: TextLabel, minus: Chip, plus: Chip } } = {}
local categoryChips: { [string]: Chip } = {}

-- Whether one more of the item `key` fits the basket's limits.
local function canAdd(key: string): boolean
	return (basket[key] or 0) < MAX_ITEM and MenuData.total(basket) < MAX_ORDER
		and (basket[key] ~= nil or MenuData.lines(basket) < MAX_LINES)
end

local function refreshRows()
	for key, view in rowViews do
		local n = basket[key] or 0
		HudText.text(view.count, tostring(n))
		HudText.role(view.count, if n > 0 then "Primary" else "Secondary")
		view.minus.button.Visible = n > 0
		view.minus.set("Rest")
		view.plus.set(if canAdd(key) then "Rest" else "Disabled")
	end
end

local function refreshBar()
	local n = MenuData.total(basket)
	HudText.text(orderChip.button, string.format(cfg("OrderFormat"), n))
	orderChip.set(if n > 0 then "Lit" else "Disabled")
end

local function change(key: string, by: number)
	if by > 0 and not canAdd(key) then
		return
	end
	local n = (basket[key] or 0) + by
	basket[key] = if n > 0 then n else nil
	refreshRows()
	refreshBar()
end

-- one item's row
local function row(item: MenuData.Item, order: number)
	local f = frame(list, UDim2.new(1, 0, 0, rowH), "Row")
	f.LayoutOrder = order
	glyph(f, item.category)
	-- the - and + chips and the count, at the right
	local groupW = 2 * chipH + countW + 2 * rowGap
	local group = frame(f, UDim2.fromOffset(groupW, chipH), "Count")
	group.AnchorPoint = Vector2.new(1, 0.5)
	group.Position = UDim2.fromScale(1, 0.5)
	local minus = chip(group, cfg("MinusText"), UDim2.fromOffset(chipH, chipH))
	local count = HudText.new("TextLabel", group, { text = "0", role = "Secondary" })
	count.Size = UDim2.fromOffset(countW, chipH)
	count.Position = UDim2.fromOffset(chipH + rowGap, 0)
	count.TextXAlignment = Enum.TextXAlignment.Center
	local plus = chip(group, cfg("PlusText"), UDim2.fromOffset(chipH, chipH))
	plus.button.AnchorPoint = Vector2.new(1, 0)
	plus.button.Position = UDim2.fromScale(1, 0)
	minus.button.Activated:Connect(function()
		change(item.key, -1)
	end)
	plus.button.Activated:Connect(function()
		change(item.key, 1)
	end)
	-- its name over its English line, between the glyph and the chips
	local taken = glyphSize + rowGap
	local text = frame(f, UDim2.new(1, -(taken + groupW + rowGap), 0, nameH + labelH), "Text")
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.new(0, taken, 0.5, 0)
	vertical(text, 0)
	label(frame(text, UDim2.new(1, 0, 0, nameH), "Name"), item.name, "Chip", "Primary").Parent.LayoutOrder = 1
	label(frame(text, UDim2.new(1, 0, 0, labelH), "English"), item.english, "Label", "Secondary").Parent.LayoutOrder = 2
	rowViews[item.key] = { row = f, count = count, minus = minus, plus = plus }
end

-- the chosen category's rows
local function showCategory(name: string)
	category = name
	for other, c in categoryChips do
		c.set(if other == name then "Lit" else "Rest")
	end
	for _, view in rowViews do
		view.row:Destroy()
	end
	table.clear(rowViews)
	for _, child in list:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local shown = MenuData.list(items, name, PLACE)
	for i, item in shown do
		row(item, i)
	end
	if #shown == 0 then
		local none = HudText.new("TextLabel", list, { text = cfg("NoItems"), size = "Label", role = "Secondary" })
		none.Size = UDim2.new(1, 0, 0, labelH)
		none.TextXAlignment = Enum.TextXAlignment.Left
	end
	list.CanvasPosition = Vector2.zero
	refreshRows()
end

for i, name in categories do
	local c = chip(grid, name, UDim2.new())
	c.button.LayoutOrder = i
	c.button.Activated:Connect(function()
		showCategory(name)
	end)
	categoryChips[name] = c
end

-- The open orders of the table the panel is open at: a line each, its items then its state.
local function showOrders()
	for _, child in orderList:GetChildren() do
		if child:IsA("Frame") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local open = if tableKey then ordersAt[tableKey] else nil
	if not open or #open == 0 then
		local none = HudText.new("TextLabel", orderList, { text = cfg("NoOrders"), size = "Label", role = "Secondary" })
		none.Size = UDim2.new(1, 0, 0, labelH)
		none.TextXAlignment = Enum.TextXAlignment.Left
		return
	end
	for i, entry in open do
		local line = frame(orderList, UDim2.new(1, 0, 0, labelH), "Order")
		line.LayoutOrder = i
		-- the items in the menu's order, "2 X NAME, 1 X NAME"
		local parts = {}
		for _, item in items do
			local n = entry.items[item.key]
			if n then
				table.insert(parts, string.format(cfg("OrderLineFormat"), n, item.name))
			end
		end
		local words = label(line, table.concat(parts, cfg("OrderLineSeparator")), "Label", "Secondary")
		words.Size = UDim2.new(1, -(stateW + rowGap), 1, 0)
		local state = label(line, cfg("State" .. entry.state) or "", "Label", "Primary", Enum.TextXAlignment.Right)
		state.Size = UDim2.new(0, stateW, 1, 0)
		state.AnchorPoint = Vector2.new(1, 0)
		state.Position = UDim2.fromScale(1, 0)
	end
end

gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- the layout
local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else cfg("ReferenceHeight"), V)
	-- SettingsRules.panel stands a panel ButtonGap left of a disc, centred on it within the screen's margins: here the
	-- disc is the column of edge discs (ScreenMargin in from the right, ButtonSize wide) at the screen's middle
	local right, top, h = SettingsRules.panel(screen.X - cfg("ScreenMargin") * s, screen.Y / 2, cfg("ButtonSize") * s,
		cfg("PanelHeight") * s, screen.Y, s, V)
	panel.Position = UDim2.fromOffset(right, top)
	panel.Size = UDim2.fromOffset(panelW, h / s)
	scale.Scale = s
	-- the list takes what the other sections leave
	local fixed = 2 * panelPad + headH + chipH + labelH + rowGap + ordersH + 3 * sectionGap
	list.Size = UDim2.new(1, 0, 0, math.max(rowH, h / s - fixed))
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- open and close
local function showPanel(on: boolean)
	panel.Visible = on
	if on then
		showCategory(category)
		refreshBar()
		showOrders()
	else
		tableKey = nil
		table.clear(basket)
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): another panel opening closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)

local function open(key: string)
	table.clear(basket)
	tableKey = key
	if edge.isOpen() then
		showCategory(category)
		refreshBar()
		showOrders()
	else
		edge.open()
	end
end

local OpenMenu = remotes:WaitForChild(cfg("RemoteOpen")) :: RemoteEvent
local Order = remotes:WaitForChild(cfg("RemoteOrder")) :: RemoteEvent
local Refill = remotes:WaitForChild(cfg("RemoteRefill")) :: RemoteEvent
local Check = remotes:WaitForChild(cfg("RemoteCheck")) :: RemoteEvent
local Orders = remotes:WaitForChild(cfg("RemoteOrders")) :: RemoteEvent

-- a key opens the panel at that table (the same key again closes it); nil or anything else closes it
OpenMenu.OnClientEvent:Connect(function(key: any)
	if type(key) ~= "string" or (edge.isOpen() and key == tableKey) then
		edge.close()
	else
		open(key)
	end
end)

Orders.OnClientEvent:Connect(function(key: any, list: any)
	if type(key) == "string" and type(list) == "table" then
		ordersAt[key] = list
		if key == tableKey then
			showOrders()
		end
	end
end)

-- ---------------------------------------------------------------- the bar
orderChip.button.Activated:Connect(function()
	if tableKey and next(basket) ~= nil then
		Order:FireServer(tableKey, table.clone(basket))
		table.clear(basket)
		refreshRows()
		refreshBar()
	end
end)

-- REFILL BANCHAN and CHECK: sent to the server, lit for FlashSeconds
local function request(c: Chip, remote: RemoteEvent)
	c.button.Activated:Connect(function()
		if not tableKey then
			return
		end
		remote:FireServer(tableKey)
		c.set("Lit")
		task.delay(cfg("FlashSeconds"), function()
			c.set("Rest")
		end)
	end)
end
request(refillChip, Refill)
request(checkChip, Check)
