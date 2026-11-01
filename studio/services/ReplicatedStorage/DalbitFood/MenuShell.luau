--!strict
-- The MENU panel's frame (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel fills and wires it):
-- the ScreenGui and the one glass plate in the Panel plate role (HudText.plate; Kit.Food.Menu's CornerRadius),
-- PanelPadding inside, its four sections SectionGap apart, every box from MenuLayout's arithmetic:
--   the head: the title row (the title at its left; the SEND chip at its right, hidden until gift orders are on; where
--     the player sits right-aligned, left of SEND), RowGap, then the category chips' box: a grid of ChipColumns, or on a
--     short screen one row that scrolls across (MenuLayout.fit), its scroller reaching RingWidth past the box all round,
--     padded by as much, so it never clips the chips' rings;
--   the item list (a MenuChrome scroller; MenuRows fills it);
--   the ORDER bar: the counters' line (YOU at its left, TABLE at its right), RowGap, then ORDER, CHECK and JOIN in a row
--     (JOIN hidden until the panel shows it);
--   YOUR ORDERS: its heading, RowGap, a window OrdersHeight tall (a MenuChrome scroller; MenuOrders fills it).
-- The GUI is made unparented and hidden; the panel parents it. It stands centred on the right, clear of the column of
-- edge discs (SettingsRules.panel, as if a disc stood in the column's place), within the screen's margins and the
-- topbar's inset (IgnoreGuiInset false), under a UIScale of the HUD scale (SettingsRules.scale).
--
--   MenuShell.new(deps) -> Shell     deps: chrome (MenuChrome), HudText, V (Kit.Food.Menu), L (MenuLayout's boxes), look
--                                    (Kit.Display by name), SettingsRules (ReplicatedStorage.DalbitPlayer.SettingsRules)
--   shell.place(shown)               the panel's size and place on the screen now, with `shown` category chips: the
--                                    list as many whole rows as fit inside the screen's margins (MenuLayout.fit)
--   shell's fields                   the boxes, texts and chips the panel fills (Shell's type)
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuShell. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuShell.luau in the project folder.
local MenuChrome = require("./MenuChrome")
local MenuLayout = require("./MenuLayout")

local MenuShell = {}

local Role, Size = MenuChrome.Role, MenuChrome.Size
local PANEL_PLATE = "Panel" -- Kit.Display's plate role
-- the shell's instance names
local NAMES = table.freeze({
	Gui = "DalbitMenu",
	Panel = "Panel",
	Body = "Body",
	Head = "Head",
	Title = "Title",
	Categories = "Categories",
	Scroll = "Scroll",
	Items = "Items",
	Bar = "Bar",
	Counters = "Counters",
	Buttons = "Buttons",
	Orders = "Orders",
	Heading = "Heading",
	Open = "Open",
})

-- what SettingsRules gives the panel (ReplicatedStorage.DalbitPlayer.SettingsRules)
export type SettingsRules = {
	scale: (viewportY: number, V: any) -> number,
	panel: (
		discRight: number,
		discY: number,
		discSize: number,
		contentH: number,
		screenH: number,
		s: number,
		V: any
	) -> (number, number, number),
}

export type Deps = {
	chrome: MenuChrome.Chrome,
	HudText: MenuChrome.HudText,
	V: any,
	L: MenuLayout.Layout,
	look: (name: string) -> any,
	SettingsRules: SettingsRules,
}

export type Shell = {
	gui: ScreenGui,
	panel: Frame,
	titleText: TextLabel,
	dineText: TextLabel,
	sendChip: MenuChrome.Chip,
	chipScroll: ScrollingFrame,
	list: ScrollingFrame,
	youText: TextLabel,
	tableText: TextLabel,
	orderChip: MenuChrome.Chip,
	checkChip: MenuChrome.Chip,
	joinChip: MenuChrome.Chip,
	orderList: ScrollingFrame,
	place: (shown: number) -> (),
}

-- the ScreenGui and its plate, with its UIScale and its padded body
local function plate(deps: Deps): (ScreenGui, Frame, UIScale, Frame)
	local chrome, V, L = deps.chrome, deps.V, deps.L
	local gui = Instance.new("ScreenGui")
	gui.Name = NAMES.Gui
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge panels' GUIs
	gui.DisplayOrder = V.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local panel = Instance.new("Frame")
	panel.Name = NAMES.Panel
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Size = UDim2.fromOffset(V.PanelWidth, (MenuLayout.fit(L, V, V.ChipColumns, math.huge)))
	panel.Visible = false
	deps.HudText.plate(panel, PANEL_PLATE)
	chrome.corner(panel, UDim.new(0, V.CornerRadius))
	panel.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local body = chrome.frame(panel, UDim2.fromScale(1, 1), NAMES.Body)
	local pad = V.PanelPadding
	chrome.padding(body, pad, pad, pad, pad)
	chrome.vertical(body, V.SectionGap)
	return gui, panel, scale, body
end

-- the category chips' box under the title row, its scroller and its grid
local function categories(deps: Deps, head: Frame, ringWidth: number): (Frame, ScrollingFrame, UIGridLayout)
	local chrome, V, L = deps.chrome, deps.V, deps.L
	local grid = chrome.frame(head, UDim2.new(1, 0, 0, V.ChipHeight), NAMES.Categories)
	grid.LayoutOrder = 2
	local chipScroll = Instance.new("ScrollingFrame")
	chipScroll.Name = NAMES.Scroll
	chipScroll.BackgroundTransparency = 1
	chipScroll.BorderSizePixel = 0
	chipScroll.Position = UDim2.fromOffset(-ringWidth, -ringWidth)
	chipScroll.Size = UDim2.new(1, 2 * ringWidth, 1, 2 * ringWidth)
	chipScroll.CanvasSize = UDim2.new()
	chipScroll.ScrollingDirection = Enum.ScrollingDirection.X
	chipScroll.ScrollBarThickness = 0
	chipScroll.Parent = grid
	chrome.padding(chipScroll, ringWidth, ringWidth, ringWidth, ringWidth)
	local cells = Instance.new("UIGridLayout")
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.FillDirectionMaxCells = V.ChipColumns
	cells.CellPadding = UDim2.fromOffset(V.RowGap, V.RowGap)
	cells.CellSize = UDim2.fromOffset(L.cellW, V.ChipHeight)
	cells.Parent = chipScroll
	return grid, chipScroll, cells
end

-- the ORDER bar: the counters' line, then ORDER, CHECK and JOIN in a row
local function bar(deps: Deps, body: Frame): (TextLabel, TextLabel, MenuChrome.Chip, MenuChrome.Chip, MenuChrome.Chip)
	local chrome, V, L = deps.chrome, deps.V, deps.L
	local chipH, rowGap = V.ChipHeight, V.RowGap
	local barBox = chrome.frame(body, UDim2.new(1, 0, 0, L.barH), NAMES.Bar)
	barBox.LayoutOrder = 3
	chrome.vertical(barBox, rowGap)
	local countersLine = chrome.frame(barBox, UDim2.new(1, 0, 0, V.LabelHeight), NAMES.Counters)
	countersLine.LayoutOrder = 1
	local youText = chrome.label(countersLine, "", Size.Label, Role.Secondary)
	local tableText = chrome.label(countersLine, "", Size.Label, Role.Secondary, Enum.TextXAlignment.Right)
	youText.Size, tableText.Size = UDim2.new(0, L.counterW, 1, 0), UDim2.new(0, L.counterW, 1, 0)
	tableText.AnchorPoint, tableText.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	local barFrame = chrome.frame(barBox, UDim2.new(1, 0, 0, chipH), NAMES.Buttons)
	barFrame.LayoutOrder = 2
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = barFrame
	local orderChip = chrome.chip(barFrame, string.format(V.OrderFormat, 0), UDim2.fromOffset(L.orderW(false), chipH))
	local checkChip = chrome.chip(barFrame, V.CheckText, UDim2.fromOffset(L.buttonW, chipH))
	local joinChip = chrome.chip(barFrame, V.JoinText, UDim2.fromOffset(L.buttonW, chipH))
	orderChip.button.LayoutOrder, checkChip.button.LayoutOrder, joinChip.button.LayoutOrder = 1, 2, 3
	joinChip.button.Visible = false
	return youText, tableText, orderChip, checkChip, joinChip
end

-- YOUR ORDERS: its heading and the window of open orders
local function orders(deps: Deps, body: Frame): ScrollingFrame
	local chrome, V, L = deps.chrome, deps.V, deps.L
	local ordersBox = chrome.frame(body, UDim2.new(1, 0, 0, L.ordersBoxH), NAMES.Orders)
	ordersBox.LayoutOrder = 4
	chrome.vertical(ordersBox, V.RowGap)
	local heading = chrome.frame(ordersBox, UDim2.new(1, 0, 0, V.LabelHeight), NAMES.Heading)
	heading.LayoutOrder = 1
	chrome.label(heading, V.OrdersHeading, Size.Label, Role.Primary)
	local orderList = chrome.scroller(ordersBox, NAMES.Open)
	orderList.Size = UDim2.new(1, 0, 0, V.OrdersHeight)
	orderList.LayoutOrder = 2
	return orderList
end

function MenuShell.new(deps: Deps): Shell
	local chrome, V, L = deps.chrome, deps.V, deps.L
	local ringWidth: number = deps.look("RingWidth")
	local chipH: number, rowGap: number, chipCols: number = V.ChipHeight, V.RowGap, V.ChipColumns
	local gui, panel, scale, body = plate(deps)

	-- the title row and the category chips: the chips' rows follow how many are shown (place)
	local head = chrome.frame(body, UDim2.new(1, 0, 0, select(2, L.head(chipCols))), NAMES.Head)
	head.LayoutOrder = 1
	chrome.vertical(head, rowGap)
	local titleRow = chrome.frame(head, UDim2.new(1, 0, 0, chipH), NAMES.Title)
	titleRow.LayoutOrder = 1
	local titleText = chrome.label(titleRow, V.Title, Size.Label, Role.Primary)
	local sendChip = chrome.chip(titleRow, V.SendText, UDim2.fromOffset(L.sendW, chipH))
	sendChip.button.AnchorPoint = Vector2.new(1, 0)
	sendChip.button.Position = UDim2.fromScale(1, 0)
	sendChip.button.Visible = false
	-- where the player sits (brief 22 item 28, brief 23 answer 11), right-aligned
	local dineText = chrome.label(titleRow, "", Size.Label, Role.Secondary, Enum.TextXAlignment.Right)
	dineText.AnchorPoint = Vector2.new(1, 0)
	local grid, chipScroll, cells = categories(deps, head, ringWidth)

	local list = chrome.scroller(body, NAMES.Items)
	list.LayoutOrder = 2
	local youText, tableText, orderChip, checkChip, joinChip = bar(deps, body)
	local orderList = orders(deps, body)

	local referenceH: number, screenMargin: number = V.ReferenceHeight, V.ScreenMargin
	local function place(shown: number)
		local camera = workspace.CurrentCamera
		local screen = gui.AbsoluteSize
		local s = deps.SettingsRules.scale(if camera ~= nil then camera.ViewportSize.Y else referenceH, V)
		-- the panel's height: the list as many whole rows as fit inside the screen's margins, the chips in their grid or
		-- one scrolling row (MenuLayout.fit)
		local contentH, listH, _, scroll, headH = MenuLayout.fit(L, V, shown, screen.Y / s - 2 * screenMargin)
		cells.FillDirectionMaxCells = if scroll then math.max(1, shown) else chipCols
		grid.Size = UDim2.new(1, 0, 0, headH - chipH - rowGap) -- under the title row and a RowGap
		chipScroll.CanvasSize = if scroll
			then UDim2.fromOffset(L.chipsW(shown) + 2 * ringWidth, chipH + 2 * ringWidth)
			else UDim2.new()
		head.Size = UDim2.new(1, 0, 0, headH)
		-- SettingsRules.panel stands a panel ButtonGap left of a disc, centred on it within the screen's margins: here the
		-- disc is the column of edge discs (ScreenMargin in from the right, ButtonSize wide) at the screen's middle
		local right, top, h = deps.SettingsRules.panel(
			screen.X - screenMargin * s,
			screen.Y / 2,
			V.ButtonSize * s,
			contentH * s,
			screen.Y,
			s,
			V
		)
		panel.Position = UDim2.fromOffset(right, top)
		panel.Size = UDim2.fromOffset(V.PanelWidth, h / s)
		scale.Scale = s
		list.Size = UDim2.new(1, 0, 0, listH)
	end

	return {
		gui = gui,
		panel = panel,
		titleText = titleText,
		dineText = dineText,
		sendChip = sendChip,
		chipScroll = chipScroll,
		list = list,
		youText = youText,
		tableText = tableText,
		orderChip = orderChip,
		checkChip = checkChip,
		joinChip = joinChip,
		orderList = orderList,
		place = place,
	}
end

return table.freeze(MenuShell)
