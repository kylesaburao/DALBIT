--!strict
-- Where the table tablet's screen parts stand (brief 36 panel 12; the spec's docs/panels/12-tablet-and-place.md): the
-- header row along the screen's top, and the screen's stacked parts (TabletScreen.content: glyph, button, hint,
-- message, sub-line, figure) centred on the screen, Gap apart, never closer to the header than Gap and never past the
-- bottom inset. Pure Luau with no Roblox API and no requires: sizes are design px passed in (TabletDraw reads them from
-- Kit.Food.Tablet and Kit.Display), so the offline test (tests/tabletlayout.luau) drives it.
--
--   TabletLayout.PART                  the parts by name: Wordmark, TableName (the header row), Glyph, Button, Hint,
--                                      Message, Sub, Figure
--   TabletLayout.need(S) -> number     the design height the tallest screen needs: the header row, a Gap, the tallest
--                                      stack and the bottom inset
--   TabletLayout.pixelsPerStud(sx, sy, S) -> number   the screen's design px per stud, for a lit face `sx` by `sy`
--                                      studs: at least S.width px across, and tall enough for need(S), so every screen
--                                      of every tablet shares one text size
--   TabletLayout.place(content, w, h, S) -> Placed   the boxes on a screen `w` by `h` design px: each shown part's
--                                      box ({ part, x, y, w, h }, top left), and fits (false when the stack runs past
--                                      the bottom inset, which TabletDraw warns about)
-- S (Sizes): width (the least design width across the screen), inset (the header row's inset from the screen's sides
-- and top, and the bottom inset), headerH (the header row), gap (between the stacked parts and under the header),
-- glyph (the glyph's side, or nil while no glyph is drawn: its row is left out), buttonW and buttonH (the lit button),
-- hintH, messageH, subH, figureH (each text row's height).
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletLayout.luau in the project folder.
local TabletLayout = {}

export type Part = "Wordmark" | "TableName" | "Glyph" | "Button" | "Hint" | "Message" | "Sub" | "Figure"
export type Sizes = {
	width: number,
	inset: number,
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
export type Box = { part: Part, x: number, y: number, w: number, h: number }
export type Placed = { boxes: { Box }, fits: boolean }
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

-- the stack's rows in order, each with its height and width (nil: the screen's width inside the insets)
type Row = { part: Part, h: number, w: number? }
local function stack(c: Content, S: Sizes): { Row }
	local rows: { Row } = {}
	if c.glyph ~= nil and S.glyph ~= nil then
		table.insert(rows, { part = PART.Glyph, h = S.glyph, w = S.glyph })
	end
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

-- the screens' fullest contents, for need: the menu prompt, an order on its way with its line, the thank-you
local FULLEST: { Content } = {
	{ glyph = PART.Glyph, button = PART.Button, hint = PART.Hint },
	{ glyph = PART.Glyph, message = PART.Message, sub = PART.Sub },
	{ message = PART.Message, figure = PART.Figure },
}

function TabletLayout.need(S: Sizes): number
	local tallest = 0
	for _, c in FULLEST do
		tallest = math.max(tallest, height(stack(c, S), S.gap))
	end
	return S.inset + S.headerH + S.gap + tallest + S.inset
end

function TabletLayout.pixelsPerStud(sx: number, sy: number, S: Sizes): number
	return math.max(S.width / sx, TabletLayout.need(S) / sy)
end

function TabletLayout.place(c: Content, w: number, h: number, S: Sizes): Placed
	local inner = w - 2 * S.inset
	local boxes: { Box } = {
		{ part = PART.Wordmark, x = S.inset, y = S.inset, w = inner, h = S.headerH },
	}
	if c.tableName ~= nil then
		table.insert(boxes, { part = PART.TableName, x = S.inset, y = S.inset, w = inner, h = S.headerH })
	end
	local rows = stack(c, S)
	local total = height(rows, S.gap)
	local top = math.max((h - total) * HALF, S.inset + S.headerH + S.gap)
	local y = top
	for _, row in rows do
		local rw = if row.w ~= nil then row.w else inner
		table.insert(boxes, { part = row.part, x = (w - rw) * HALF, y = y, w = rw, h = row.h })
		y += row.h + S.gap
	end
	return { boxes = boxes, fits = top + total <= h - S.inset }
end

return TabletLayout
