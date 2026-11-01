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
local MenuLayout = {}

export type Measure = (text: string, size: string) -> number

export type Layout = {
	innerW: number, -- the panel's width inside PanelPadding: every section's width
	rowW: number, -- a scrolling list's row: innerW less the RowGap margin its scroll bar stands in
	cellW: number, -- a category chip: ChipColumns of them a row, RowGap apart, across innerW
	sendW: number, -- the SEND chip at the title row's right
	buttonW: number, -- CHECK and JOIN in the order bar, one size: the wider word's chip
	countW: number, -- an item row's count between its - and + chips: as wide as MaxPerItem of MaxPerItem
	groupW: number, -- the - chip, the count and the + chip, RowGap apart (and the PICK chip in their place)
	textX: number, -- an item row's name and English line: after the glyph and a RowGap
	textW: number, -- their width: to a RowGap short of the count's group
	toW: number, -- a gift table row's SEND chip
	targetW: number, -- a gift table row's name and seated count: to a RowGap short of its chip
	counterW: number, -- each half of the counters' line (YOU at the left, TABLE at the right), RowGap apart
	stateW: number, -- the widest state or step word at an open order's right
	barH: number, -- the order bar: the counters' line, RowGap, the buttons
	ordersBoxH: number, -- YOUR ORDERS: its heading, RowGap, the window of OrdersHeight
	chipWidth: (...string) -> number,
	orderW: (join: boolean) -> number,
	tagW: (text: string) -> number,
	name: (name: string, tag: string?) -> (number, number),
	title: (giftsOn: boolean, where: string?) -> (number, number, number),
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
	-- a chip's width for its longest text: the text and ChipPaddingX either side, whole Units
	function L.chipWidth(...: string): number
		local w = 0
		for _, text in { ... } do
			w = math.max(w, measure(text, "Chip"))
		end
		return onGrid(w + 2 * V.ChipPaddingX, U)
	end
	L.sendW = L.chipWidth(V.SendText)
	L.buttonW = L.chipWidth(V.CheckText, V.JoinText)
	L.countW = onGrid(measure(string.format(V.CountFormat, V.MaxPerItem, V.MaxPerItem), "Chip"), U)
	L.groupW = 2 * chipH + L.countW + 2 * gap
	L.textX = V.GlyphSize + gap
	L.textW = L.rowW - L.textX - L.groupW - gap
	L.toW = L.chipWidth(V.GiftToText)
	L.targetW = L.rowW - L.toW - gap
	L.counterW = (L.innerW - gap) / 2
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
	L.barH = V.LabelHeight + gap + chipH
	L.ordersBoxH = V.LabelHeight + gap + V.OrdersHeight
	-- ORDER: what CHECK (and JOIN while it shows) leave of the bar, each RowGap apart
	function L.orderW(join: boolean): number
		return L.innerW - L.buttonW - gap - (if join then L.buttonW + gap else 0)
	end
	-- an item's tag: a ringed wordmark, its text and RowGap either side
	function L.tagW(text: string): number
		return measure(text, "Label") + 2 * gap
	end
	-- an item's name's width (its text's, cut to what its tag leaves of textW) and its tag's x, RowGap after the name
	function L.name(name: string, tag: string?): (number, number)
		local tagRoom = if tag then L.tagW(tag) + gap else 0
		local w = math.min(measure(name, "Chip"), L.textW - tagRoom)
		return w, w + gap
	end
	-- The title row: the title's width, the TABLE | SEAT label's width (whole Units; 0 without one) and its right edge's
	-- inset from the row's right. SEND stands at the right while gift orders are on; the label RowGap left of it; the
	-- title takes the rest, a RowGap short of the label.
	function L.title(giftsOn: boolean, where: string?): (number, number, number)
		local right = if giftsOn then L.sendW + gap else 0
		local whereW = if where then onGrid(measure(where, "Label"), U) else 0
		return L.innerW - right - (if where then whereW + gap else 0), whereW, right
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
