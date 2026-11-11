--!strict
-- The MENU panel's ORDER bar (brief 36 panel 10; ReplicatedStorage.DalbitFood.MenuShell makes it, MenuPanel fills it):
-- the boxes of OrderBarRules.layout, drawn through OrderBarDraw:
--   the counters: YOU in the left column and TABLE in the right, SectionGap apart, each its words over its progress
--     rail, RowGap apart; a counter at its cap is lit (the Primary role), else at rest (Secondary);
--   ORDER across the bar (its row fills, so ORDER is always the bar's width), RowGap, then CHECK and JOIN in equal halves
--     RowGap apart (their row fills, so CHECK takes the row while JOIN is hidden). JOIN starts hidden. Under them, at the grill
--     tables, REQUEST GRILL across the bar in a row of its own (hidden elsewhere: bar.fold's grill).
--
--   OrderBar.new(deps) -> Bar        deps: chrome (MenuChrome), HudText, V (Kit.Food.Menu), draw (OrderBarDraw.bar's),
--                                    parent (the panel's body) and order (the bar's LayoutOrder there)
--   bar.refresh(open, n, held)       the counters, their rails and ORDER's words for the server's open items
--                                    (MenuData.Open; nil before it sent them: no words, empty rails), the basket's `n`
--                                    items and why the caps hold the order (MenuData.held's reason, or nil)
--   bar.fold(on, grill)              the rails folded into the counters' words (OrderBarRules.layout's folded) or shown, and
--                                    REQUEST GRILL's row shown or not (OrderBarRules.layout's grill)
--   bar's fields                     the bar's frame, the counters' words and the three buttons (Bar's type)
-- ModuleScript at ReplicatedStorage.DalbitFood.OrderBar. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/OrderBar.luau in the project folder.
local MenuChrome = require("./MenuChrome")
local MenuData = require("./MenuData")
local OrderBarDraw = require("./OrderBarDraw")
local OrderBarRules = require("./OrderBarRules")

local OrderBar = {}

local Role, Size = MenuChrome.Role, MenuChrome.Size
-- the bar's instance names
local NAMES = table.freeze({
	Bar = "Bar",
	Counters = "Counters",
	You = "You",
	Table = "Table",
	Buttons = "Buttons",
	Order = "Order",
	Halves = "Halves",
	Grill = "Grill",
})

export type Deps = {
	chrome: MenuChrome.Chrome,
	HudText: MenuChrome.HudText,
	V: any,
	draw: OrderBarDraw.Bar,
	parent: Instance,
	order: number,
}

export type Bar = {
	frame: Frame,
	youText: TextLabel,
	tableText: TextLabel,
	orderChip: OrderBarDraw.Footer,
	checkChip: OrderBarDraw.Footer,
	joinChip: OrderBarDraw.Footer,
	grillChip: OrderBarDraw.Footer,
	refresh: (open: MenuData.Open?, n: number, held: string?) -> (),
	fold: (on: boolean, grill: boolean) -> (),
}

-- a row whose children fill its width, `gap` apart, at LayoutOrder `order` in `parent`
local function fillRow(chrome: MenuChrome.Chrome, parent: Instance, h: number, name: string, order: number, gap: number)
	local row = chrome.frame(parent, UDim2.new(1, 0, 0, h), name)
	row.LayoutOrder = order
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalFlex = Enum.UIFlexAlignment.Fill
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = row
	return row
end

-- a counter's column: its words over its rail
local function column(
	deps: Deps,
	parent: Instance,
	name: string,
	order: number,
	w: number
): (TextLabel, OrderBarDraw.Rail)
	local chrome, V = deps.chrome, deps.V
	local col = chrome.frame(parent, UDim2.new(0, w, 1, 0), name)
	col.LayoutOrder = order
	chrome.vertical(col, V.RowGap)
	local line = chrome.frame(col, UDim2.new(1, 0, 0, V.LabelHeight))
	line.LayoutOrder = 1
	local words = chrome.label(line, "", Size.Label, Role.Secondary)
	local rail = deps.draw.rail(col)
	rail.root.LayoutOrder = 2
	return words, rail
end

function OrderBar.new(deps: Deps): Bar
	local chrome, HudText, V, draw = deps.chrome, deps.HudText, deps.V, deps.draw
	local box = OrderBarRules.layout(V)
	local chipH, rowGap = V.ChipHeight, V.RowGap

	local frame = chrome.frame(deps.parent, UDim2.new(1, 0, 0, box.height), NAMES.Bar)
	frame.LayoutOrder = deps.order
	chrome.vertical(frame, V.SectionGap)
	local counters = fillRow(chrome, frame, box.counterH, NAMES.Counters, 1, V.SectionGap)
	local youText, youRail = column(deps, counters, NAMES.You, 1, box.columnW)
	local tableText, tableRail = column(deps, counters, NAMES.Table, 2, box.columnW)

	local buttons = chrome.frame(frame, UDim2.new(1, 0, 0, box.buttonsH), NAMES.Buttons)
	buttons.LayoutOrder = 2
	chrome.vertical(buttons, rowGap)
	local orderRow = fillRow(chrome, buttons, chipH, NAMES.Order, 1, 0)
	local halves = fillRow(chrome, buttons, chipH, NAMES.Halves, 2, rowGap)
	local orderChip = draw.footer(orderRow, OrderBarRules.orderWord(V, 0, nil))
	local checkChip = draw.footer(halves, V.CheckText)
	local joinChip = draw.footer(halves, V.JoinText)
	local grillRow = fillRow(chrome, buttons, chipH, NAMES.Grill, 3, 0)
	local grillChip = draw.footer(grillRow, V.GrillText)
	grillRow.Visible = false
	checkChip.button.Size = UDim2.fromOffset(box.halfW, chipH)
	joinChip.button.Size = UDim2.fromOffset(box.halfW, chipH)
	checkChip.button.LayoutOrder, joinChip.button.LayoutOrder = 1, 2
	joinChip.button.Visible = false

	local function fold(on: boolean, grill: boolean)
		local b = OrderBarRules.layout(V, on, grill)
		grillRow.Visible = grill
		buttons.Size = UDim2.new(1, 0, 0, b.buttonsH)
		youRail.root.Visible, tableRail.root.Visible = not on, not on
		counters.Size = UDim2.new(1, 0, 0, b.counterH)
		frame.Size = UDim2.new(1, 0, 0, b.height)
	end

	local function refresh(open: MenuData.Open?, n: number, held: string?)
		local view = OrderBarRules.counters(V, open, n)
		HudText.text(youText, if view ~= nil then view.you.text else "")
		HudText.text(tableText, if view ~= nil then view.table.text else "")
		HudText.role(youText, if view ~= nil and view.you.lit then Role.Primary else Role.Secondary)
		HudText.role(tableText, if view ~= nil and view.table.lit then Role.Primary else Role.Secondary)
		youRail.set(if view ~= nil then view.you.fill else 0)
		tableRail.set(if view ~= nil then view.table.fill else 0)
		orderChip.text(OrderBarRules.orderWord(V, n, held))
	end

	return {
		frame = frame,
		youText = youText,
		tableText = tableText,
		orderChip = orderChip,
		checkChip = checkChip,
		joinChip = joinChip,
		grillChip = grillChip,
		refresh = refresh,
		fold = fold,
	}
end

return table.freeze(OrderBar)
