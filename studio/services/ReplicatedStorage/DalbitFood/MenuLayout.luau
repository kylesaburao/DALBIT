--!strict
-- The MENU panel's arithmetic (ReplicatedStorage.DalbitFood.MenuPanel; README section 15 "House UI kit"): pure Luau on
-- plain numbers, so the panel draws from it and the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/
-- menulayout.luau) measures it. Every size is in GUI units, px at Kit.Display.ReferenceHeight, which the panel's UIScale
-- turns into screen px. `V` is Kit.Food.Menu as published (its words, its sizes and the spacing system copied into it);
-- `measure(text, size)` is a text's width at the "Chip" or "Label" text size (HudText.width on the client);
-- `trackH(rows)` the category tab track's height at `rows` rows (MenuParts.tabsHeight: HudLayout.tabsHeight on the
-- client); `cardH` a MENU card's height (one card row of the item list).
-- Two parts:
--   the layout  MenuLayout.new: the boxes of the panel's sections and rows, each at a gap of the spacing system from its
--               neighbours (RowGap inside a section, SectionGap between sections, PanelPadding to the panel's edge);
--               MenuLayout.fit: the panel on a screen (brief 22 item 39, brief 36 answer 22): the item list as many
--               whole rows (RowHeight, RowGap) as fit, one to ListRows, never a cut row. It aims for a list that holds
--               one whole card row, else MinListRows rows; to reach it, YOUR ORDERS' window shrinks first, a line at a
--               time from OrdersLines down to one scrolling line, then the order bar's rails fold into the counters'
--               words, and last YOUR ORDERS folds down to its heading (answer 24: a tap on the heading opens it, and an
--               open YOUR ORDERS never folds: fit's ordersOpen); the tabs stand in their grid, and in one row that
--               scrolls across only when no step reaches the aim with the grid;
--               YOUR ORDERS' scroller reaches ChipPaddingX past the panel's text column each side (orderRow), so an
--               open order's highlighted row (its -ChipPaddingX margins, the spec's) stays inside it and its words
--               and state stay on the panel's text edge;
--   the words   MenuLayout.where: the title row's TABLE 12 | SEAT 3 (Kit.Food.Place's formats); MenuLayout.orderLine:
--               an open order's one row, its first item and +N MORE.
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuLayout.luau in the project folder.
local OrderBarRules = require("./OrderBarRules")

local MenuLayout = {}

export type Measure = (text: string, size: string) -> number

-- YOUR ORDERS' scroller and an open order's row, px from the panel's text edge (the orders box's left): the scroller
-- `inset` (ChipPaddingX) past the box each side (scrollX, scrollW), padded `inset` at its left and `inset` plus the
-- RowGap scroll-bar lane at its right (padLeft, padRight), so its content is rowW wide from the text edge; the row
-- (HudLines.highlight's, ChipPaddingX margins and padding) centred on that content from rowX, rowW wide; its words at
-- wordsX, wordsW wide, and the state word (Layout's stateW wide) at stateX, RowGap after the words, ending at the
-- content's right edge
export type OrderRow = {
	inset: number,
	scrollX: number,
	scrollW: number,
	padLeft: number,
	padRight: number,
	rowX: number,
	rowW: number,
	wordsX: number,
	wordsW: number,
	stateX: number,
}

export type Layout = {
	innerW: number, -- the panel's width inside PanelPadding: every section's width
	rowW: number, -- a scrolling list's row: innerW less the RowGap margin its scroll bar stands in
	cellW: number, -- a category chip: ChipColumns of them a row, RowGap apart, across innerW
	stateW: number, -- the widest state or step word at an open order's right
	orderRow: OrderRow, -- an open order's row
	cardH: number, -- a MENU card's height: one card row of the item list
	tagW: (text: string) -> number,
	head: (shown: number, scroll: boolean?) -> (number, number),
	chipsW: (shown: number) -> number,
	list: (rows: number) -> number,
	bar: (folded: boolean, grill: boolean?) -> number,
	window: (lines: number) -> number,
	orders: (lines: number) -> number,
	fixed: (headH: number, lines: number, folded: boolean, grill: boolean?) -> number,
}

-- the panel on a screen (MenuLayout.fit): its height, its list's height and rows, whether the tabs scroll, the head's
-- height, YOUR ORDERS' lines (0: folded down to its heading) and whether the bar's rails are folded
export type Fit = {
	contentH: number,
	listH: number,
	rows: number,
	scroll: boolean,
	headH: number,
	lines: number,
	folded: boolean,
}

-- `w` rounded up to whole Units
local function onGrid(w: number, unit: number): number
	return math.ceil(w / unit) * unit
end

function MenuLayout.new(V: any, measure: Measure, trackH: (rows: number) -> number, cardH: number): Layout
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
	local inset = V.ChipPaddingX
	L.orderRow = table.freeze({
		inset = inset,
		scrollX = -inset,
		scrollW = L.innerW + 2 * inset,
		padLeft = inset,
		padRight = inset + gap,
		rowX = -inset,
		rowW = L.rowW + 2 * inset,
		wordsX = 0,
		wordsW = L.rowW - L.stateW - gap,
		stateX = L.rowW - L.stateW,
	})
	L.cardH = cardH
	-- an item's tag (HudChips.tag): a ringed wordmark, its text and TagPaddingX either side
	function L.tagW(text: string): number
		return measure(text, "Label") + 2 * V.TagPaddingX
	end
	-- The head (the title row, RowGap, the tab track) for `shown` tabs, in their grid or (scroll) one row: the track's
	-- rows and the head's height.
	function L.head(shown: number, scroll: boolean?): (number, number)
		local rows = if scroll then 1 else math.max(1, math.ceil(shown / V.ChipColumns))
		return rows, chipH + gap + trackH(rows)
	end
	-- `shown` chips in one row, RowGap apart: the scrolling row's width
	function L.chipsW(shown: number): number
		return shown * L.cellW + math.max(0, shown - 1) * gap
	end
	-- the item list `rows` whole rows tall
	function L.list(rows: number): number
		return rows * V.RowHeight + (rows - 1) * gap
	end
	-- the order bar, its rails shown or folded (OrderBarRules.layout)
	function L.bar(folded: boolean, grill: boolean?): number
		return OrderBarRules.layout(V, folded, grill).height
	end
	-- YOUR ORDERS' window `lines` order rows tall, and the section: its heading, RowGap, the window (0 lines: folded
	-- down to its heading)
	function L.window(lines: number): number
		return if lines > 0 then lines * V.OrderRowHeight + (lines - 1) * gap else 0
	end
	function L.orders(lines: number): number
		return if lines > 0 then V.LabelHeight + gap + L.window(lines) else V.LabelHeight
	end
	-- the panel's height less its item list: PanelPadding over and under, the head, the bar and YOUR ORDERS, the four
	-- sections SectionGap apart
	function L.fixed(headH: number, lines: number, folded: boolean, grill: boolean?): number
		return 2 * V.PanelPadding + headH + L.bar(folded, grill) + L.orders(lines) + 3 * V.SectionGap
	end
	return L
end

-- The panel with `shown` tabs, at most `maxH` tall (the screen's height inside ScreenMargin, in GUI units), as the
-- header says: the first step (YOUR ORDERS at OrdersLines, then a line fewer at a time, then the rails folded, then
-- YOUR ORDERS folded to its heading unless `ordersOpen`) whose list
-- reaches one card row, with the tabs in their grid, else in one scrolling row; failing that, the first that reaches
-- MinListRows rows the same way; failing that, the last step's. The height passes maxH only when one row does not fit.
function MenuLayout.fit(L: Layout, V: any, shown: number, maxH: number, ordersOpen: boolean?, grill: boolean?): Fit
	local canScroll = L.head(shown) > 1
	local function at(lines: number, folded: boolean, scroll: boolean): Fit
		local _, headH = L.head(shown, scroll)
		local fixed = L.fixed(headH, lines, folded, grill)
		local rows = math.clamp(math.floor((maxH - fixed + V.RowGap) / (V.RowHeight + V.RowGap)), 1, V.ListRows)
		local listH = L.list(rows)
		return {
			contentH = fixed + listH,
			listH = listH,
			rows = rows,
			scroll = scroll,
			headH = headH,
			lines = lines,
			folded = folded,
		}
	end
	local steps: { { lines: number, folded: boolean } } = {}
	for lines = V.OrdersLines, 1, -1 do
		table.insert(steps, { lines = lines, folded = false })
	end
	table.insert(steps, { lines = 1, folded = true })
	if ordersOpen ~= true then
		table.insert(steps, { lines = 0, folded = true })
	end
	local function first(reaches: (f: Fit) -> boolean): Fit?
		for _, scroll in { false, true } do
			if scroll and not canScroll then
				break
			end
			for _, step in steps do
				local f = at(step.lines, step.folded, scroll)
				if reaches(f) then
					return f
				end
			end
		end
		return nil
	end
	local card = first(function(f: Fit): boolean
		return f.listH >= L.cardH
	end)
	if card ~= nil then
		return card
	end
	local rows = first(function(f: Fit): boolean
		return f.rows >= V.MinListRows
	end)
	if rows ~= nil then
		return rows
	end
	local last = steps[#steps]
	local grid = at(last.lines, last.folded, false)
	local row = if canScroll then at(last.lines, last.folded, true) else grid
	return if row.rows > grid.rows then row else grid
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
