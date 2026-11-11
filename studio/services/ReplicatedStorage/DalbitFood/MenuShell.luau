--!strict
-- The MENU panel's frame (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel fills and wires it):
-- the ScreenGui and the one glass plate in the Panel plate role (HudText.plate; Kit.Food.Menu's CornerRadius),
-- PanelPadding inside, its four sections SectionGap apart, every box from MenuLayout's arithmetic:
--   the head: the title row (the check glyph at its left, hidden until a gift is sent; the title; the title's row action
--     at its right, SEND or the grey CANCEL, one shown at a time (MenuSend.title); where the player sits right-aligned,
--     left of it; MenuParts draws the actions and the glyph), RowGap, then the category tab track's box (the panel
--     draws the track in chipScroll: ChipColumns a row, or on a short screen one row that scrolls across,
--     MenuLayout.fit), its scroller reaching RingWidth past the box all round, padded by as much, so it never clips the
--     tabs' rings;
--   the item list (a MenuChrome scroller; MenuRows fills it);
--   the ORDER bar (OrderBar, drawn through OrderBarDraw): the counters with their rails, then ORDER across the bar and
--     CHECK and JOIN in equal halves under it (JOIN hidden until the panel shows it);
--   YOUR ORDERS: its heading, RowGap, a window of OrdersLines order rows, fewer on a short screen (MenuLayout.fit; a
--     MenuChrome scroller reaching ChipPaddingX past the box each side, MenuLayout's orderRow; MenuOrders fills it).
-- The GUI is made unparented and hidden; the panel parents it. It stands centred on the right, clear of the column of
-- edge discs (SettingsRules.panel, as if a disc stood in the column's place), within the screen's margins and the
-- topbar's inset (IgnoreGuiInset false), under a UIScale of the HUD scale (SettingsRules.scale).
--
--   MenuShell.new(deps) -> Shell     deps: chrome (MenuChrome), parts (MenuParts), HudText, V (Kit.Food.Menu), L
--                                    (MenuLayout's boxes), look (Kit.Display by name), SettingsRules
--                                    (ReplicatedStorage.DalbitPlayer.SettingsRules), checkW (the check glyph's size)
--   shell.place(shown, ordersOpen, grill) -> boolean   the panel's size and place on the screen now, with `shown` tabs and
--                                    YOUR ORDERS opened by a tap or not (MenuLayout.fit: the list's rows, YOUR ORDERS'
--                                    lines or folded to its heading, the bar's rails folded or not, REQUEST GRILL's row there or not: `grill`); whether the tabs
--                                    stand in one scrolling row
--   shell.ordersTap                  the clear button over YOUR ORDERS' heading (the panel opens a folded one on a tap)
--   shell.showTabs(track, onChosen)  the tab track (MenuParts' tabs) for MenuTabs.track's `track`, ChipColumns a row or
--                                    one scrolling row as place left it; drawn again only when its tabs or columns
--                                    change; a tap on a selectable tab calls onChosen(category)
--   shell's fields                   the boxes, texts and chips the panel fills (Shell's type); shell.bar the ORDER bar
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuShell. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuShell.luau in the project folder.
local MenuChrome = require("./MenuChrome")
local MenuLayout = require("./MenuLayout")
local MenuParts = require("./MenuParts")
local MenuTabs = require("./MenuTabs")
local OrderBar = require("./OrderBar")
local OrderBarDraw = require("./OrderBarDraw")

local MenuShell = {}

local Role, Size = MenuChrome.Role, MenuChrome.Size
local PANEL_PLATE = "Panel" -- Kit.Display's plate role
local BUTTON = "TextButton" -- HudText's class
local KEY_SEPARATOR = "," -- between the parts of the drawn track's key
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
	Orders = "Orders",
	Heading = "Heading",
	Open = "Open",
	Window = "Window",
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
	parts: MenuParts.Parts,
	checkW: number,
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
	sendAction: MenuParts.Chip,
	cancelAction: MenuParts.Chip,
	check: Frame,
	chipScroll: ScrollingFrame,
	list: ScrollingFrame,
	youText: TextLabel,
	tableText: TextLabel,
	orderChip: OrderBarDraw.Footer,
	checkChip: OrderBarDraw.Footer,
	joinChip: OrderBarDraw.Footer,
	grillChip: OrderBarDraw.Footer,
	bar: OrderBar.Bar,
	orderList: ScrollingFrame,
	place: (shown: number, ordersOpen: boolean, grill: boolean) -> boolean,
	ordersTap: TextButton,
	showTabs: (track: MenuTabs.Track, onChosen: (category: string) -> ()) -> (),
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
	panel.Size = UDim2.fromOffset(V.PanelWidth, MenuLayout.fit(L, V, V.ChipColumns, math.huge).contentH)
	panel.Visible = false
	panel.Active = true -- the plate sinks input: a press or hover on it never reaches the hand or a tool behind it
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

-- the tab track's box under the title row, and its scroller (the panel draws the track in it)
local function categories(deps: Deps, head: Frame, ringWidth: number): (Frame, ScrollingFrame)
	local chrome, V = deps.chrome, deps.V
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
	return grid, chipScroll
end

-- the ORDER bar (OrderBar), third of the body's sections
local function bar(deps: Deps, body: Frame): OrderBar.Bar
	local draw = OrderBarDraw.bar({ chrome = deps.chrome, V = deps.V, look = deps.look })
	return OrderBar.new({
		chrome = deps.chrome,
		HudText = deps.HudText,
		V = deps.V,
		draw = draw,
		parent = body,
		order = 3,
	})
end

-- YOUR ORDERS: its heading and the window of open orders
local function orders(deps: Deps, body: Frame): (Frame, Frame, ScrollingFrame, TextButton)
	local chrome, V, L = deps.chrome, deps.V, deps.L
	local ordersBox = chrome.frame(body, UDim2.new(1, 0, 0, L.orders(V.OrdersLines)), NAMES.Orders)
	ordersBox.LayoutOrder = 4
	chrome.vertical(ordersBox, V.RowGap)
	local heading = chrome.frame(ordersBox, UDim2.new(1, 0, 0, V.LabelHeight), NAMES.Heading)
	heading.LayoutOrder = 1
	chrome.label(heading, V.OrdersHeading, Size.Label, Role.Primary)
	-- a clear button over the heading: a tap opens YOUR ORDERS while the fit has folded it (answer 24)
	local tap = deps.HudText.new(BUTTON, nil, { text = "" }) :: TextButton
	tap.Name = NAMES.Open
	tap.BackgroundTransparency = 1
	tap.Size = UDim2.fromScale(1, 1)
	tap.Parent = heading
	-- the window (in the box's list), and in it the scroller ChipPaddingX past it each side (MenuLayout's orderRow), so a
	-- lit row's margins stay inside it
	local window = chrome.frame(ordersBox, UDim2.new(1, 0, 0, V.OrdersHeight), NAMES.Window)
	window.LayoutOrder = 2
	local R = L.orderRow
	local orderList = chrome.scroller(window, NAMES.Open, R.inset)
	orderList.Size = UDim2.new(1, R.scrollW - L.innerW, 1, 0)
	return ordersBox, window, orderList, tap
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
	local check = deps.parts.icon(titleRow, MenuParts.Icon.check, deps.checkW)
	check.AnchorPoint, check.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	check.Visible = false
	-- the title's row action: SEND (a row action) or CANCEL (the cancel style), one shown at a time
	local sendAction = deps.parts.chip(titleRow, { text = V.SendText, kind = MenuParts.Kind.RowAction })
	local cancelAction = deps.parts.chip(titleRow, { text = V.CancelText, kind = MenuParts.Kind.Cancel })
	for _, action in { sendAction, cancelAction } do
		action.root.AnchorPoint, action.root.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
		action.root.Visible = false
	end
	-- where the player sits (brief 22 item 28, brief 23 answer 11), right-aligned
	local dineText = chrome.label(titleRow, "", Size.Label, Role.Secondary, Enum.TextXAlignment.Right)
	dineText.AnchorPoint = Vector2.new(1, 0)
	local grid, chipScroll = categories(deps, head, ringWidth)

	local list = chrome.scroller(body, NAMES.Items)
	list.LayoutOrder = 2
	local orderBar = bar(deps, body)
	local ordersBox, ordersWindow, orderList, ordersTap = orders(deps, body)
	local tabs: MenuParts.Tabs? = nil -- the tab track as drawn
	local drawnTabs = "" -- its labels and columns as drawn: a change draws it again (showTabs)
	local columnsNow, shownNow, scrollNow = chipCols, chipCols, false -- the track's columns, tabs and scroll (place)

	-- the track across the head's box, or one scrolling row of whole cells
	local function sizeTabs()
		if tabs ~= nil then
			local x = if scrollNow then UDim.new(0, L.chipsW(shownNow)) else UDim.new(1, 0)
			tabs.root.Size = UDim2.new(x, tabs.root.Size.Y)
		end
	end

	local referenceH: number, screenMargin: number = V.ReferenceHeight, V.ScreenMargin
	local function place(shown: number, ordersOpen: boolean, grill: boolean): boolean
		local camera = workspace.CurrentCamera
		local screen = gui.AbsoluteSize
		local s = deps.SettingsRules.scale(if camera ~= nil then camera.ViewportSize.Y else referenceH, V)
		-- the panel's height: the list as many whole rows as fit inside the screen's margins, the chips in their grid or
		-- one scrolling row (MenuLayout.fit)
		local fit = MenuLayout.fit(L, V, shown, screen.Y / s - 2 * screenMargin, ordersOpen, grill)
		local contentH, listH, scroll, headH = fit.contentH, fit.listH, fit.scroll, fit.headH
		columnsNow, shownNow, scrollNow = if scroll then math.max(1, shown) else chipCols, shown, scroll
		sizeTabs()
		-- YOUR ORDERS' window and the bar's rails as the fit has them
		ordersBox.Size = UDim2.new(1, 0, 0, L.orders(fit.lines))
		ordersWindow.Size = UDim2.new(1, 0, 0, L.window(fit.lines))
		ordersWindow.Visible = fit.lines > 0
		orderBar.fold(fit.folded, grill)
		grid.Size = UDim2.new(1, 0, 0, headH - chipH - rowGap) -- under the title row and a RowGap
		chipScroll.CanvasSize = if scroll
			then UDim2.fromOffset(L.chipsW(shown) + 2 * ringWidth, headH - chipH - rowGap + 2 * ringWidth)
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
		return scroll
	end

	-- the track for `track` (MenuTabs.track): drawn again when its tabs or columns changed, else its chosen tab selected
	local function showTabs(track: MenuTabs.Track, onChosen: (category: string) -> ())
		local key = table.concat(track.labels, KEY_SEPARATOR) .. KEY_SEPARATOR .. columnsNow
		local current = tabs
		if current ~= nil and key == drawnTabs then
			if track.selected ~= nil then
				deps.parts.select(current, track.selected)
			end
			return
		end
		if current ~= nil then
			current.root:Destroy()
		end
		drawnTabs = key
		tabs = deps.parts.tabs(chipScroll, {
			labels = track.labels,
			selected = track.selected,
			columns = columnsNow,
			onSelect = function(index: number)
				local chosen = MenuTabs.choose(track, index)
				if chosen ~= nil then
					onChosen(chosen)
				end
			end,
		})
		sizeTabs()
	end

	return {
		gui = gui,
		panel = panel,
		titleText = titleText,
		dineText = dineText,
		sendAction = sendAction,
		cancelAction = cancelAction,
		check = check,
		chipScroll = chipScroll,
		list = list,
		youText = orderBar.youText,
		tableText = orderBar.tableText,
		orderChip = orderBar.orderChip,
		checkChip = orderBar.checkChip,
		joinChip = orderBar.joinChip,
		grillChip = orderBar.grillChip,
		bar = orderBar,
		orderList = orderList,
		place = place,
		ordersTap = ordersTap,
		showTabs = showTabs,
	}
end

return table.freeze(MenuShell)
