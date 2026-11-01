--!strict
-- The MENU panel's arithmetic (ReplicatedStorage.DalbitFood.MenuPanel; README section 15 "House UI kit"): pure Luau on
-- plain numbers, so the panel draws from it and the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/
-- menulayout.luau) measures it. Every size is in GUI units, px at Kit.Display.ReferenceHeight, which the panel's UIScale
-- turns into screen px. `V` is Kit.Food.Menu as published (its words, its sizes and the spacing system copied into it);
-- `measure(text, size)` is a text's width at the "Chip" or "Label" text size (HudText.width on the client).
-- Two parts:
--   the layout  MenuLayout.new: the boxes of the panel's sections and rows, each at a gap of the spacing system from its
--               neighbours (RowGap inside a section, SectionGap between sections, PanelPadding to the panel's edge);
--               MenuLayout.fit: the panel's height on a screen, its item list whole rows (RowHeight, RowGap) from one up
--               to ListRows, never a cut row, and the category chips in their grid, or in one row that scrolls across
--               on a screen where the grid would leave the list fewer than MinListRows (brief 22 item 39);
--   the words   MenuLayout.where: the title row's TABLE 12 | SEAT 3 (Kit.Food.Place's formats); MenuLayout.orderLine:
--               an open order's one row, its first item and +N MORE.
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuLayout.luau in the project folder.
local OrderBarRules = require("./OrderBarRules")

local MenuLayout = {}

export type Measure = (text: string, size: string) -> number

export type Layout = {
	innerW: number, -- the panel's width inside PanelPadding: every section's width
	rowW: number, -- a scrolling list's row: innerW less the RowGap margin its scroll bar stands in
	cellW: number, -- a category chip: ChipColumns of them a row, RowGap apart, across innerW
	stateW: number, -- the widest state or step word at an open order's right
	barH: number, -- the order bar (OrderBarRules.layout's height)
	ordersBoxH: number, -- YOUR ORDERS: its heading, RowGap, the window of OrdersHeight
	tagW: (text: string) -> number,
	head: (shown: number, scroll: boolean?) -> (number, number),
	chipsW: (shown: number) -> number,
	list: (rows: number) -> number,
	fixed: (headH: number) -> number,
}

-- `w` rounded up to whole Units
local function onGrid(w: number, unit: number): number
	return math.ceil(w / unit) * unit
end

function MenuLayout.new(V: any, measure: Measure): Layout
	local U, gap, chipH = V.Unit, V.RowGap, V.ChipHeight
	local L = {} :: Layout
	L.innerW = V.PanelWidth - 2 * V.PanelPadding
	L.rowW = L.innerW - gap
	L.cellW = (L.innerW - (V.ChipColumns - 1) * gap) / V.ChipColumns
	local stateW = 0
	for _, state in string.split(V.States, ",") do
		if state ~= V.StepState then
			stateW = math.max(stateW, measure(V["State" .. state], "Label"))
		end
	end
	for _, step in string.split(V.Steps, ",") do
		stateW = math.max(stateW, measure(V["Step" .. step], "Label"))
	end
	L.stateW = onGrid(stateW, U)
	L.barH = OrderBarRules.layout(V).height
	L.ordersBoxH = V.LabelHeight + gap + V.OrdersHeight
	-- an item's tag: a ringed wordmark, its text and RowGap either side
	function L.tagW(text: string): number
		return measure(text, "Label") + 2 * gap
	end
	-- The head (the title row, RowGap, the category chips) for `shown` chips, in their grid or (scroll) one row: the
	-- chips' rows and the head's height.
	function L.head(shown: number, scroll: boolean?): (number, number)
		local rows = if scroll then 1 else math.max(1, math.ceil(shown / V.ChipColumns))
		return rows, chipH + gap + rows * chipH + (rows - 1) * gap
	end
	-- `shown` chips in one row, RowGap apart: the scrolling row's width
	function L.chipsW(shown: number): number
		return shown * L.cellW + math.max(0, shown - 1) * gap
	end
	-- the item list `rows` whole rows tall
	function L.list(rows: number): number
		return rows * V.RowHeight + (rows - 1) * gap
	end
	-- the panel's height less its item list: PanelPadding over and under, the head, the bar and YOUR ORDERS, the four
	-- sections SectionGap apart
	function L.fixed(headH: number): number
		return 2 * V.PanelPadding + headH + L.barH + L.ordersBoxH + 3 * V.SectionGap
	end
	return L
end

-- The panel with `shown` category chips, at most `maxH` tall (the screen's height inside ScreenMargin, in GUI units):
-- the chips in their grid, unless the grid would leave the item list fewer than MinListRows whole rows where one row of
-- chips would not (then they stand in one row that scrolls across); the item list as many whole rows as fit, one at
-- least and ListRows at most. Returns the panel's height, the list's height and rows, whether the chips scroll, and the
-- head's height; the height passes maxH only when one row does not fit.
function MenuLayout.fit(L: Layout, V: any, shown: number, maxH: number): (number, number, number, boolean, number)
	local function at(scroll: boolean)
		local _, headH = L.head(shown, scroll)
		local fixed = L.fixed(headH)
		local rows = math.clamp(math.floor((maxH - fixed + V.RowGap) / (V.RowHeight + V.RowGap)), 1, V.ListRows)
		return fixed + L.list(rows), L.list(rows), rows, headH
	end
	local contentH, listH, rows, headH = at(false)
	if rows < V.MinListRows and L.head(shown) > 1 then
		local c, l, r, h = at(true)
		if r > rows then
			return c, l, r, true, h
		end
	end
	return contentH, listH, rows, false, headH
end

-- An open order's line: its first item (`lines`' first, { count, name } in the menu's order) in OrderLineFormat, then, when
-- it has more kinds, OrderLineSeparator and MoreFormat with their count; one row however long the order.
function MenuLayout.orderLine(V: any, lines: { { count: number, name: string } }): string
	local first = lines[1]
	if not first then
		return ""
	end
	local words = string.format(V.OrderLineFormat, first.count, first.name)
	if #lines > 1 then
		words ..= V.OrderLineSeparator .. string.format(V.MoreFormat, #lines - 1)
	end
	return words
end

-- The title row's words for where the player sits (Kit.Food.Place, `P`): a table's name and the seat's number
-- (LabelFormat), the seat alone at a table with no name (SeatOnlyFormat: its Table is ""), or a place's name with no seat;
-- nil with neither.
function MenuLayout.where(P: any, name: any, seat: any): string?
	local named = type(name) == "string" and name ~= ""
	if type(seat) == "number" then
		return if named then string.format(P.LabelFormat, name, seat) else string.format(P.SeatOnlyFormat, seat)
	end
	return if named then name else nil
end

return MenuLayout
