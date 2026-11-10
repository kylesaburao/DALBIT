--!strict
-- The STAFF panel's geometry as a control dashboard (brief 54 items 6 to 9), its pure half: the chips' and pills' flow
-- in a column, the category rail's rows, and where the rail and the detail pane stand beside the edge discs, closed,
-- open and on a phone. Pure Luau on plain values (measured label widths and the Panel's values passed in), no Roblox
-- API, so the panel's runtime draws from it and the offline test (studio/sky/tests/stafflayout.luau) drives it. Every
-- length is in the GUI's own units (screen px over the HUD scale, as PanelFrame and EdgeSlot place in).
--   StaffLayout.flow(widths, contentW, gap, padX, height) -> Flow
--     controls (chips, pills) sized from their measured label widths (`widths`, rounded up to whole px) plus padX each
--     side, `height` tall, gap apart in a row and between rows, wrapping to a new row rather than squeezing, in a
--     column contentW wide. A control wider than contentW stands alone on its row, capped at contentW and marked
--     clipped, so its caller ellipsizes the label; no other label ever passes its control's edge.
--   StaffLayout.rail(groups, rowH, headH, groupHeadH, gap) -> RailBands
--     the category rail's rows top to bottom: the header (the STAFF title and the close button, headH tall), then each
--     group's heading (groupHeadH) and its category rows (rowH), gap between every two; y from the column's content
--     top. Data in (each group's row count), bands out; the names are the caller's.
--   StaffLayout.frame(screen, disc, values, open, phone, contentH) -> Frame
--     the panel beside the STAFF disc: `disc` its place (EdgeSlot.Slot's inset, rise and size, plus which edge it
--     stands on), the panel's near edge ButtonGap past it and centred on it as far as ScreenMargin allows. On a
--     desktop the rail alone while closed; open, the rail beside the disc and the pane beyond it, on the side away
--     from the disc, so the panel grows outward. On a phone one column at a time: the rail while closed, the pane
--     (with its back chip) while open, each at most the screen's room beside the disc. The height is the content's:
--     contentH (the tallest shown column's content, inside its ColumnPadding) and that padding, never past
--     ScreenMargin from the screen's top or bottom; a taller column scrolls inside it.
--   StaffLayout.footprint(disc, values, ringWidth) -> number
--     the width the panel takes open side by side, as frame lays it out: from the disc's screen edge its inset, the
--     disc, ButtonGap, the rail, the pane, the panel's edge line beyond the far column (ringWidth, Kit.Display's RingWidth; HudText.plate's
--     UIStroke draws outside the frame, and its near side lies inside ButtonGap) and ScreenMargin at the far edge. The
--     divider between the columns stands inside the panel and adds nothing.
--   StaffLayout.isPhone(viewport, disc, values, ringWidth) -> boolean
--     whether a viewport shows one column at a time, by its width alone: its raw screen pixels (scale 1) are fewer than
--     the footprint with `disc` the STAFF disc's slot. A short screen keeps both columns, and a column taller than the
--     panel scrolls.
--   StaffLayout.phone(touchFirst, viewport, disc, values, ringWidth) -> boolean
--     phone mode: true on a touch-first device (touchFirst, the caller's reading of its input) or when isPhone says
--     the footprint doesn't fit.
--   StaffLayout.inset(rect, pad) -> Rect   rect less pad on every side (never below zero)
--   StaffLayout.scroll(columnH, contentH, pad, fadeH) -> Scroll
--     a column's scrolling view: while its content and pad over and under it fit columnH, the view is the whole column
--     and nothing scrolls. A taller content scrolls: the view stops pad above the column's foot (its bottom inset, as
--     on every other side), the fade (fadeH tall) stands at the view's foot, and the canvas holds pad over the content
--     and fadeH under it, so the last line scrolls clear of the fade.
--   StaffLayout.reveal(view, scrollY, band, pad, ring) -> number
--     the scroll that shows a row (band, from the content's top, with its ring `ring` outside it) whole: from scrollY,
--     the least move that brings it, ring included, under the view's top and above the fade's top (view.fadeH over the
--     view's foot while the column scrolls; the view's foot otherwise), its top kept when it can't fit; within the
--     canvas.
-- Types: Rect, Chip, Flow, Band, RailGroup, RailGroupBands, RailBands, Screen, Disc, Values, Column, Frame, Scroll.
-- ModuleScript at ReplicatedStorage.DalbitSky.StaffLayout. Mirror of studio/sky/client/StaffLayout.luau in the project
-- folder.
local StaffLayout = {}

-- a box: x and y its top left, from its parent's top left
export type Rect = { x: number, y: number, w: number, h: number }
-- a control in a flow: its box, and whether its label is wider than the column (the caller ellipsizes it)
export type Chip = { x: number, y: number, w: number, h: number, clipped: boolean }
-- a flow's controls in order and its height (0 when empty)
export type Flow = { rects: { Chip }, height: number }
-- a row's vertical span in its column: y from the column's content top
export type Band = { y: number, h: number }
-- a rail group: the count of its category rows
export type RailGroup = { rows: number }
export type RailGroupBands = { head: Band, rows: { Band } }
export type RailBands = { head: Band, groups: { RailGroupBands }, height: number }
-- the screen's size in the GUI's own units
export type Screen = { w: number, h: number }
-- the STAFF disc's place (EdgeSlot.Slot's fields): inset from the screen edge it stands on to its outer edge, rise from
-- the screen's middle up to its centre, size its diameter; right true for the right edge
export type Disc = { inset: number, rise: number, size: number, right: boolean }
-- the Panel's values the frame reads (Kit.Atmosphere.Panel, published on SkySync's Panel)
export type Values = {
	RailWidth: number,
	PaneWidth: number,
	ColumnPadding: number,
	ScreenMargin: number,
	ButtonSize: number,
	ButtonGap: number,
}
-- a column: its box in the panel and its content box (ColumnPadding inside on every side)
export type Column = { rect: Rect, content: Rect }
-- the panel's box on the screen, its columns in the panel (nil when not shown), whether the pane stands left of the
-- rail (desktop open) and whether the pane shows its back chip (phone open)
export type Frame = { panel: Rect, rail: Column?, pane: Column?, paneLeft: boolean, back: boolean }
-- a column's scrolling view: the view's height from the column's top, the canvas's height, the canvas's padding under
-- the content, whether it scrolls (its fade shown) and the fade's height
export type Scroll = { viewH: number, canvasH: number, padBottom: number, scrolls: boolean, fadeH: number }

function StaffLayout.flow(widths: { number }, contentW: number, gap: number, padX: number, height: number): Flow
	local rects: { Chip } = {}
	local x, y = 0, 0
	for _, labelW in widths do
		local full = math.ceil(labelW) + padX * 2
		local w = math.min(full, contentW)
		if x > 0 and x + w > contentW then
			x, y = 0, y + height + gap
		end
		table.insert(rects, { x = x, y = y, w = w, h = height, clipped = full > contentW })
		x += w + gap
	end
	return { rects = rects, height = if #rects > 0 then y + height else 0 }
end

function StaffLayout.rail(
	groups: { RailGroup },
	rowH: number,
	headH: number,
	groupHeadH: number,
	gap: number
): RailBands
	local head: Band = { y = 0, h = headH }
	local y = headH
	local out: { RailGroupBands } = {}
	for _, group in groups do
		y += gap
		local groupHead: Band = { y = y, h = groupHeadH }
		y += groupHeadH
		local rows: { Band } = {}
		for _ = 1, group.rows do
			y += gap
			table.insert(rows, { y = y, h = rowH })
			y += rowH
		end
		table.insert(out, { head = groupHead, rows = rows })
	end
	return { head = head, groups = out, height = y }
end

function StaffLayout.inset(rect: Rect, pad: number): Rect
	return {
		x = rect.x + pad,
		y = rect.y + pad,
		w = math.max(0, rect.w - pad * 2),
		h = math.max(0, rect.h - pad * 2),
	}
end

function StaffLayout.scroll(columnH: number, contentH: number, pad: number, fadeH: number): Scroll
	if contentH + 2 * pad <= columnH then
		return { viewH = columnH, canvasH = contentH + 2 * pad, padBottom = pad, scrolls = false, fadeH = fadeH }
	end
	return {
		viewH = math.max(0, columnH - pad),
		canvasH = pad + contentH + fadeH,
		padBottom = fadeH,
		scrolls = true,
		fadeH = fadeH,
	}
end

function StaffLayout.reveal(view: Scroll, scrollY: number, band: Band, pad: number, ring: number): number
	local top = pad + band.y - ring
	local bottom = pad + band.y + band.h + ring
	local clearH = if view.scrolls then view.viewH - view.fadeH else view.viewH
	local y = scrollY
	if bottom > y + clearH then
		y = bottom - clearH
	end
	if top < y then
		y = top
	end
	return math.clamp(y, 0, math.max(0, view.canvasH - view.viewH))
end

-- from the disc's screen edge to the panel's near edge
local function nearEdge(disc: Disc, v: Values): number
	return disc.inset + disc.size + v.ButtonGap
end

function StaffLayout.footprint(disc: Disc, values: Values, ringWidth: number): number
	local v = values
	return nearEdge(disc, v) + v.RailWidth + v.PaneWidth + ringWidth + v.ScreenMargin
end

function StaffLayout.isPhone(viewport: Screen, disc: Disc, values: Values, ringWidth: number): boolean
	return viewport.w < StaffLayout.footprint(disc, values, ringWidth)
end

function StaffLayout.phone(
	touchFirst: boolean,
	viewport: Screen,
	disc: Disc,
	values: Values,
	ringWidth: number
): boolean
	return touchFirst or StaffLayout.isPhone(viewport, disc, values, ringWidth)
end

local function column(x: number, w: number, h: number, pad: number): Column
	local rect: Rect = { x = x, y = 0, w = w, h = h }
	return { rect = rect, content = StaffLayout.inset(rect, pad) }
end

-- the panel's height and its top: its content's, at most the screen less ScreenMargin over and under it, centred on
-- the disc as far as ScreenMargin allows (PanelFrame's rule)
local function vertical(screen: Screen, disc: Disc, v: Values, contentH: number): (number, number)
	local want = contentH + 2 * v.ColumnPadding
	local h = math.max(0, math.min(want, screen.h - 2 * v.ScreenMargin))
	local room = math.max(0, screen.h / 2 - v.ScreenMargin - h / 2)
	local centre = screen.h / 2 - math.clamp(disc.rise, -room, room)
	return h, centre - h / 2
end

function StaffLayout.frame(
	screen: Screen,
	disc: Disc,
	values: Values,
	open: boolean,
	phone: boolean,
	contentH: number
): Frame
	local v = values
	local h, top = vertical(screen, disc, v, contentH)
	local near = nearEdge(disc, v)
	local pad = v.ColumnPadding
	local rail: Column?, pane: Column?
	local w: number
	if phone then
		local room = math.max(0, screen.w - near - v.ScreenMargin)
		w = math.min(if open then v.PaneWidth else v.RailWidth, room)
		if open then
			pane = column(0, w, h, pad)
		else
			rail = column(0, w, h, pad)
		end
	elseif open then
		w = v.RailWidth + v.PaneWidth
		-- the rail beside the disc, the pane beyond it
		local railX = if disc.right then v.PaneWidth else 0
		local paneX = if disc.right then 0 else v.RailWidth
		rail = column(railX, v.RailWidth, h, pad)
		pane = column(paneX, v.PaneWidth, h, pad)
	else
		w = v.RailWidth
		rail = column(0, w, h, pad)
	end
	local x = if disc.right then screen.w - near - w else near
	return {
		panel = { x = x, y = top, w = w, h = h },
		rail = rail,
		pane = pane,
		paneLeft = not phone and open and disc.right,
		back = phone and open,
	}
end

return table.freeze(StaffLayout)
