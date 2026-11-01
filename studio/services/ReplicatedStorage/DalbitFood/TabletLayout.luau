--!strict
-- Where the table tablet's screen parts stand (brief 36 panel 12 and answer 18: the tablet stays landscape, so the
-- spec's content is laid out across the screen, not in the spec's portrait stack). Inside the brass frame (frameInset
-- in from the screen's edge) and its padding: the header row along the top (the wordmark at its left, TABLE n at its
-- right in the same box), then the body under it, a gap down: the glyph at its left, centred on the body's height, and
-- beside it, a gap across, the text block (TabletScreen.content's button, hint, message, sub-line, figure) stacked a
-- gap apart and centred on the body's height, each row as wide as the block (the button its own width, centred). With
-- no glyph the block takes the body's whole width. Pure Luau with no Roblox API and no requires: sizes and text widths
-- are design px passed in (TabletDraw reads them from Kit and measures the words), so the offline test
-- (tests/tabletlayout.luau) drives it.
--
--   TabletLayout.PART                  the parts by name: Wordmark, TableName (the header row), Glyph, Button, Hint,
--                                      Message, Sub, Figure
--   TabletLayout.need(S, widest) -> (w, h)   the design size the fullest screens need: across, the edge on both sides,
--                                      the glyph and a gap, and `widest` (the widest fixed text of every screen); down,
--                                      the edge on both ends, the header, a gap and the tallest stack
--   TabletLayout.pixelsPerStud(sx, sy, S, widest) -> number   the screen's design px per stud, for a lit face `sx` by
--                                      `sy` studs: wide and tall enough for need, so every tablet's text is one size
--   TabletLayout.place(content, w, h, S) -> Placed   on a screen `w` by `h` design px: the frame's box, each shown
--                                      part's box ({ part, x, y, w, h }, top left), and fits (false when the stack is
--                                      taller than the body, which TabletDraw warns about)
-- S (Sizes): frameInset (the brass frame's box in from the screen's edge), edge (the content's inset from the screen's
-- edge: the frame's inset, its ring and its padding), headerH (the header row), gap (between the body's parts and under
-- the header), glyph (the glyph's side, or nil while no glyph is drawn: its column is left out), buttonW and buttonH
-- (the lit button), hintH, messageH, subH, figureH (each text row's height).
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletLayout.luau in the project folder.
local TabletLayout = {}

export type Part = "Wordmark" | "TableName" | "Glyph" | "Button" | "Hint" | "Message" | "Sub" | "Figure"
export type Sizes = {
	frameInset: number,
	edge: number,
	headerH: number,
	gap: number,
	glyph: number?,
	buttonW: number,
	buttonH: number,
	hintH: number,
	messageH: number,
	subH: number,
	figureH: number,
}
export type Rect = { x: number, y: number, w: number, h: number }
export type Box = { part: Part, x: number, y: number, w: number, h: number }
export type Placed = { frame: Rect, boxes: { Box }, fits: boolean }
-- the fields of TabletScreen.Content that place reads
export type Content = {
	tableName: string?,
	glyph: string?,
	button: string?,
	hint: string?,
	message: string?,
	sub: string?,
	figure: string?,
}

TabletLayout.PART = table.freeze({
	Wordmark = "Wordmark" :: Part,
	TableName = "TableName" :: Part,
	Glyph = "Glyph" :: Part,
	Button = "Button" :: Part,
	Hint = "Hint" :: Part,
	Message = "Message" :: Part,
	Sub = "Sub" :: Part,
	Figure = "Figure" :: Part,
})
local PART = TabletLayout.PART
local HALF = 0.5

-- the text block's rows in order, each with its height and its own width (nil: the block's width)
type Row = { part: Part, h: number, w: number? }
local function stack(c: Content, S: Sizes): { Row }
	local rows: { Row } = {}
	if c.button ~= nil then
		table.insert(rows, { part = PART.Button, h = S.buttonH, w = S.buttonW })
	end
	if c.hint ~= nil then
		table.insert(rows, { part = PART.Hint, h = S.hintH })
	end
	if c.message ~= nil then
		table.insert(rows, { part = PART.Message, h = S.messageH })
	end
	if c.sub ~= nil then
		table.insert(rows, { part = PART.Sub, h = S.subH })
	end
	if c.figure ~= nil then
		table.insert(rows, { part = PART.Figure, h = S.figureH })
	end
	return rows
end

local function height(rows: { Row }, gap: number): number
	local total = 0
	for i, row in rows do
		total += row.h + (if i > 1 then gap else 0)
	end
	return total
end

-- the glyph's column across, with its gap: none without a glyph to draw
local function glyphColumn(c: Content, S: Sizes): number
	local side = S.glyph
	return if c.glyph ~= nil and side ~= nil then side + S.gap else 0
end

-- the screens' fullest contents, for need (any text marks a part as shown): the menu prompt, an order on its way with
-- its line, the thank-you
local FULLEST: { Content } = {
	{ glyph = PART.Glyph, button = PART.Button, hint = PART.Hint },
	{ glyph = PART.Glyph, message = PART.Message, sub = PART.Sub },
	{ message = PART.Message, figure = PART.Figure },
}

function TabletLayout.need(S: Sizes, widest: number): (number, number)
	local tallest, column = 0, 0
	for _, c in FULLEST do
		tallest = math.max(tallest, height(stack(c, S), S.gap))
		column = math.max(column, glyphColumn(c, S))
	end
	return 2 * S.edge + column + widest, 2 * S.edge + S.headerH + S.gap + tallest
end

function TabletLayout.pixelsPerStud(sx: number, sy: number, S: Sizes, widest: number): number
	local w, h = TabletLayout.need(S, widest)
	return math.max(w / sx, h / sy)
end

function TabletLayout.place(c: Content, w: number, h: number, S: Sizes): Placed
	local inner = w - 2 * S.edge
	local boxes: { Box } = {
		{ part = PART.Wordmark, x = S.edge, y = S.edge, w = inner, h = S.headerH },
	}
	if c.tableName ~= nil then
		table.insert(boxes, { part = PART.TableName, x = S.edge, y = S.edge, w = inner, h = S.headerH })
	end
	local top = S.edge + S.headerH + S.gap
	local bodyH = h - S.edge - top
	local column = glyphColumn(c, S)
	local side = S.glyph
	if column > 0 and side ~= nil then
		table.insert(boxes, { part = PART.Glyph, x = S.edge, y = top + (bodyH - side) * HALF, w = side, h = side })
	end
	local blockX, blockW = S.edge + column, inner - column
	local rows = stack(c, S)
	local total = height(rows, S.gap)
	local y = top + math.max(0, (bodyH - total) * HALF)
	for _, row in rows do
		local rw = if row.w ~= nil then row.w else blockW
		table.insert(boxes, { part = row.part, x = blockX + (blockW - rw) * HALF, y = y, w = rw, h = row.h })
		y += row.h + S.gap
	end
	local frame = { x = S.frameInset, y = S.frameInset, w = w - 2 * S.frameInset, h = h - 2 * S.frameInset }
	return { frame = frame, boxes = boxes, fits = total <= bodyH }
end

return TabletLayout
