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
--                                      Message, Sub, Figure, Rows (a summary page's rows, one box rowsH tall, as wide
--                                      as the block)
--   TabletLayout.need(S, widest) -> (w, h)   the design size the fullest screens need: across, the edge on both sides,
--                                      the glyph and a gap, and `widest` (the widest fixed text of every screen); down,
--                                      the edge on both ends, the header, a gap and the tallest stack
--   TabletLayout.pixelsPerStud(sx, sy, S, widest) -> number   the screen's design px per stud, for a lit face `sx` by
--                                      `sy` studs: wide and tall enough for need, so every tablet's text is one size
--   TabletLayout.place(content, w, h, S) -> Placed   on a screen `w` by `h` design px: the frame's box, each shown
--                                      part's box ({ part, x, y, w, h }, top left), and fits (false when the stack is
--                                      taller than the body, which TabletDraw warns about)
--   TabletLayout.sizes(T, D, glyph?, pageRows?) -> Sizes   the layout's sizes from Kit.Food.Tablet (T) and Kit.Display (D): the
--                                      frame FrameInset in, the content its RingWidth and FramePadding further in, the
--                                      rows LabelHeight, ChipHeight, MessageHeight and FigureHeight, the button
--                                      RowActionWidth wide, the glyph `glyph` px (nil: no glyph drawn), a summary page
--                                      of `pageRows` rows (Kit.Food.Eat.Summary.PageRows: LabelHeight each, RowGap
--                                      apart; Kit holds that it is no taller than the figure's row, so the summary
--                                      page fits where THANK YOU's figure stands and `need` does not grow)
--   TabletLayout.TOP_FACE              a Top-face SurfaceGui's canvas on its part (the engine's mapping, which Build's
--                                      and District's inlays also turn by): its width runs along the part's local Z and
--                                      its height along local X; across it (right) is local -Z, down it local +X
--   TabletLayout.topFace(w, h) -> Face  the landscape layout `w` by `h` px (w along the screen part's local X, its long
--                                      side; h along local Z) on the Top face's canvas: the canvas (h by w px), and the
--                                      root's centre, size and Rotation (a quarter turn clockwise), so the layout's
--                                      right runs along local +X and its top toward local -Z (up the slab)
--   TabletLayout.toFace(face, x, y) -> (lx, lz)   a layout point (px, from the root's top left) on the face, in px
--                                      from the face's centre along the part's local X and Z
-- S (Sizes): frameInset (the brass frame's box in from the screen's edge), edge (the content's inset from the screen's
-- edge: the frame's inset, its ring and its padding), headerH (the header row), gap (between the body's parts and under
-- the header), glyph (the glyph's side, or nil while no glyph is drawn: its column is left out), buttonW and buttonH
-- (the lit button), hintH, messageH, subH, figureH (each text row's height).
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletLayout.luau in the project folder.
local TabletLayout = {}

export type Part = "Wordmark" | "TableName" | "Glyph" | "Button" | "Hint" | "Message" | "Sub" | "Figure" | "Rows"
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
	rowsH: number,
}
export type Rect = { x: number, y: number, w: number, h: number }
export type Box = { part: Part, x: number, y: number, w: number, h: number }
export type Placed = { frame: Rect, boxes: { Box }, fits: boolean }
-- the root's centre (cx, cy) on the canvas (canvasW by canvasH px), its size (w by h px) and its Rotation, degrees
export type Face = { canvasW: number, canvasH: number, cx: number, cy: number, w: number, h: number, rotation: number }
-- the Kit.Food.Tablet and Kit.Display values sizes reads
export type TabletKit = {
	FrameInset: number,
	FramePadding: number,
	Gap: number,
	MessageHeight: number,
	FigureHeight: number,
}
export type DisplayKit = {
	RingWidth: number,
	LabelHeight: number,
	RowActionWidth: number,
	ChipHeight: number,
	RowGap: number,
}
-- the fields of TabletScreen.Content that place reads
export type Content = {
	tableName: string?,
	glyph: string?,
	button: string?,
	hint: string?,
	message: string?,
	sub: string?,
	figure: string?,
	rows: { { label: string, value: string } }?,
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
	Rows = "Rows" :: Part,
})
local PART = TabletLayout.PART
local HALF = 0.5
-- a part-local direction on the face: its X and Z components
type Axis = { x: number, z: number }
TabletLayout.TOP_FACE = table.freeze({
	right = table.freeze({ x = 0, z = -1 }) :: Axis,
	down = table.freeze({ x = 1, z = 0 }) :: Axis,
})
local TOP_FACE = TabletLayout.TOP_FACE
-- a GuiObject's Rotation (degrees, clockwise on its canvas) that lays the landscape layout along the face's long side
local QUARTER_TURN = 90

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
	if c.rows ~= nil then
		table.insert(rows, { part = PART.Rows, h = S.rowsH })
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
-- its line, the thank-you with its figure, and with a summary page
local FULLEST: { Content } = {
	{ glyph = PART.Glyph, button = PART.Button, hint = PART.Hint },
	{ glyph = PART.Glyph, message = PART.Message, sub = PART.Sub },
	{ message = PART.Message, figure = PART.Figure },
	{ message = PART.Message, rows = { { label = "", value = "" } } },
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

function TabletLayout.sizes(T: TabletKit, D: DisplayKit, glyph: number?, pageRows: number?): Sizes
	local count = if pageRows ~= nil then pageRows else 0
	return {
		frameInset = T.FrameInset,
		edge = T.FrameInset + D.RingWidth + T.FramePadding,
		headerH = D.LabelHeight,
		gap = T.Gap,
		glyph = glyph,
		buttonW = D.RowActionWidth,
		buttonH = D.ChipHeight,
		hintH = D.LabelHeight,
		messageH = T.MessageHeight,
		subH = D.LabelHeight,
		figureH = T.FigureHeight,
		rowsH = count * D.LabelHeight + math.max(0, count - 1) * D.RowGap,
	}
end

function TabletLayout.topFace(w: number, h: number): Face
	-- the canvas is the face: as wide as the part's Z (h px of the layout) and as tall as its X (w px)
	local canvasW, canvasH = h, w
	return {
		canvasW = canvasW,
		canvasH = canvasH,
		cx = canvasW * HALF,
		cy = canvasH * HALF,
		w = w,
		h = h,
		rotation = QUARTER_TURN,
	}
end

function TabletLayout.toFace(face: Face, x: number, y: number): (number, number)
	-- from the root's centre, turned by its Rotation (clockwise on the canvas, whose y runs down)
	local dx, dy = x - face.w * HALF, y - face.h * HALF
	local a = math.rad(face.rotation)
	local c, s = math.cos(a), math.sin(a)
	local across, down = dx * c - dy * s, dx * s + dy * c
	-- the canvas's right and down on the part
	return across * TOP_FACE.right.x + down * TOP_FACE.down.x, across * TOP_FACE.right.z + down * TOP_FACE.down.z
end

return TabletLayout
