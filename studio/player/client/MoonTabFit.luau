--!strict
-- The content-sized MOON tabs' screen space (brief 61 items 176, 177, 185, 189 and 191.6; the accepted Tabs board's
-- STATS, GOALS and EVENTS, PhoneStats, PhoneEvents and PhoneGoals): where a tab's groups stand in the room the panel
-- gives its body, and the content size the panel takes from that, so the panel is sized from this model and never from
-- measuring the drawn box. Pure Luau on plain values, no Roblox API, so the offline test
-- (studio/player/tests/moon_tab_fit.luau) drives it over the screen matrix. Sizes are the panel's own px (reference px
-- under UIScale p while wide, device px while compact). The content starts at the body's top (the edge line's PaneGap
-- above it, the boards' 12 px) and groups never carry a divider.
-- Wide: groups stand side by side, in order, while they fit across the room, and wrap to a new line when they don't;
-- lines stand `gap` apart. A line fills its room: its groups `gap` apart, each the line's equal share (the boards'
-- flex: 1 columns); where a group's content is wider than that share, each group is its content's width and an equal
-- share of the line's spare width instead, so no group is ever narrower than its content. A group wider than the room
-- stands alone on its line, narrowed to the room (its flexible column gives way).
-- Compact with declared columns (the phone boards' own: MoonContentRules.Compact's, which a data tab passes only on a
-- phone room, Room.phone, the house phone rule EdgeSlot.phone; and MoonGoalsGrid.Compact's): the columns stand `gap` apart, each the room's equal share, its groups stacked down it
-- `gap` apart at the column's width. Where a column's widest group is wider than the share, every group stands in one
-- column instead, in the table's order, each the room's width. Compact without declared columns (a desktop or tablet
-- compact panel's data tab): the wide arrangement, the Tabs board's content-wide columns side by side where they fit,
-- wrapping in order.
--   MoonTabFit.lines(widths, room, gap) -> { { number } }   the groups' indices by wide line
--   MoonTabFit.columnsOf(ids, declared) -> { { number } }   a declared column table (columns of group ids) as columns of
--       the groups' indices (`ids`, by group index): an id the table doesn't name joins the last column, in order; a
--       named id with no group is passed over, and an emptied column dropped
--   MoonTabFit.place(sizes, room, gap, columns?) -> Placement   each group's box and the content's size; `columns`
--       (compact only; none: the wide lines)
--   MoonTabFit.key(placement) -> string   a placement's identity: its boxes to the px, so a tab knows when the
--       placement it drew is no longer the panel's
--   MoonTabFit.measure(D) -> (text, tier) -> px   a text's one-row width on a tier, as the tabs' models read it: its
--       capitals in HudFontMetrics' rows (the engine's own advances, read from TextService) at the tier's text size
--       (Kit.Display.Tier<Name>Size, a <Size>TextSize name)
--   MoonTabFit.roomTokens(V, D) -> RoomTokens   the sizes a room reads: Kit.MoonPanel's (V) chrome and floor, and
--       Kit.Display's (D) RingWidth (the compact panel's ring, inside its content inset: MoonLayout.inset)
--   MoonTabFit.room(mode, width, height, floor?, phone?) -> Room   a body's room: its width and height, (wide) `floor`,
--       the panel's floor width inside its padding (the wider of HeaderMinWidth and the header, MoonPanel's), and
--       `phone`, whether the screen is a phone (EdgeSlot.phone at Kit.Display.PhoneShortSide)
--   MoonTabFit.dataRoom(room, T) -> Room   a data tab's room (STATS, EVENTS: item 189.2): wide, no wider than the
--       room's floor (with none yet, HeaderMinWidth inside PanelPadding), so the panel keeps the header's width and the
--       tab row never moves; compact, the room as it is
--   MoonTabFit.clearRoom(room, clear) -> Room   the room a scrolling tab's content stands in (STATS, EVENTS, GOALS):
--       compact, the room less `clear` at its right (the phone boards' clear between the content and the scroll bar or
--       panel edge, Kit.Display.SectionGap), so the content ends that far in from the body's right; wide, the room as
--       it is
--   MoonTabFit.firstRoom(mode, panelW, bodyH, T, phone?) -> Room   the body's room before the panel has laid a tab out in this
--       mode: wide, the widest panel's (PanelWidthMax) inside PanelPadding by PanelHeightFull less PanelChrome; compact,
--       the panel's width (panelW) inside its content inset (MoonLayout.inset) by its body (bodyH). The tab is drawn
--       again once laid out
--   MoonTabFit.content(placement, room) -> Fit   the content size the panel takes: the placement's, never past the
--       room's height (the body scrolls the rest: `scrolls`)
-- Types: Room (the body's mode and room: width and height, px; its floor), Size, Box (x, y, width, height from the
-- content's top left), Placement (wide lines, compact columns, boxes by group index, width, height), Fit (width,
-- height, scrolls).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonTabFit. Mirror of studio/player/client/MoonTabFit.luau in the
-- project folder.
local HudFontMetrics = require("./HudFontMetrics")
local HudNames = require("./HudNames")
local MoonLayout = require("./MoonLayout")

export type Room = { mode: MoonLayout.Mode, width: number, height: number, floor: number?, phone: boolean? }
export type Size = { width: number, height: number }
export type Box = { x: number, y: number, width: number, height: number }
export type Placement = {
	lines: { { number } },
	columns: { { number } },
	boxes: { Box },
	width: number,
	height: number,
}
export type Fit = { width: number, height: number, scrolls: boolean }
-- Kit.MoonPanel's sizes a room reads (the panel's chrome and floor)
export type RoomTokens = {
	PanelWidthMax: number,
	PanelPadding: number,
	PanelHeightFull: number,
	PanelChrome: number,
	CompactPadding: number,
	HeaderMinWidth: number,
	RingWidth: number,
}

local COMPACT = MoonLayout.Mode.Compact

local MoonTabFit = {}

function MoonTabFit.lines(widths: { number }, room: number, gap: number): { { number } }
	local out: { { number } } = {}
	local line: { number } = {}
	local used = 0
	for i, w in widths do
		local need = if #line == 0 then w else used + gap + w
		if #line > 0 and need > room then
			table.insert(out, line)
			line, need = {}, w
		end
		table.insert(line, i)
		used = need
	end
	if #line > 0 then
		table.insert(out, line)
	end
	return out
end

function MoonTabFit.columnsOf(ids: { string }, declared: { { string } }): { { number } }
	local placed: { [string]: boolean } = {}
	local out: { { number } } = {}
	for _, column in declared do
		local indices: { number } = {}
		for _, id in column do
			local i = table.find(ids, id)
			if i ~= nil then
				table.insert(indices, i)
				placed[id] = true
			end
		end
		if #indices > 0 then
			table.insert(out, indices)
		end
	end
	for i, id in ids do
		if placed[id] == nil then
			if #out == 0 then
				table.insert(out, {})
			end
			table.insert(out[#out], i)
		end
	end
	return out
end

-- one wide line's groups placed from x 0 at y, `gap` apart, filling the room: each the equal share, or (a group wider
-- than its share) its own width and an equal share of the spare width
local function placeLine(line: { number }, sizes: { Size }, room: Room, gap: number, y: number, p: Placement): number
	local natural, widest, tall = 0, 0, 0
	for _, i in line do
		local w = math.min(sizes[i].width, room.width)
		natural += w
		widest = math.max(widest, w)
		tall = math.max(tall, sizes[i].height)
	end
	local free = room.width - (#line - 1) * gap
	local share = free / #line
	local equal = widest <= share
	local spare = math.max(0, free - natural) / #line
	local x = 0
	for _, i in line do
		local w = if equal then share else math.min(sizes[i].width, room.width) + spare
		p.boxes[i] = { x = x, y = y, width = w, height = sizes[i].height }
		x += w + gap
	end
	p.width = math.max(p.width, x - gap)
	return tall
end

-- the compact columns placed: each the room's equal share, its groups stacked `gap` apart; one column of every group in
-- the table's order where a column's widest group is wider than the share
local function holds(columns: { { number } }, sizes: { Size }, share: number): boolean
	for _, column in columns do
		for _, i in column do
			if sizes[i].width > share then
				return false
			end
		end
	end
	return true
end

local function placeColumns(declared: { { number } }, sizes: { Size }, room: Room, gap: number, p: Placement)
	local columns = declared
	local share = (room.width - (#columns - 1) * gap) / #columns
	if not holds(columns, sizes, share) then
		local one: { number } = {}
		for _, c in declared do
			table.move(c, 1, #c, #one + 1, one)
		end
		columns, share = { one }, room.width
	end
	p.columns = columns
	for k, column in columns do
		local x, y = (k - 1) * (share + gap), 0
		for n, i in column do
			if n > 1 then
				y += gap
			end
			p.boxes[i] = { x = x, y = y, width = share, height = sizes[i].height }
			y += sizes[i].height
		end
		p.height = math.max(p.height, y)
	end
	p.width = room.width
end

function MoonTabFit.place(sizes: { Size }, room: Room, gap: number, columns: { { number } }?): Placement
	local p: Placement = { lines = {}, columns = {}, boxes = {}, width = 0, height = 0 }
	if room.mode == COMPACT and columns ~= nil and #columns > 0 then
		placeColumns(columns, sizes, room, gap, p)
		return p
	end
	local widths: { number } = {}
	for i, s in sizes do
		widths[i] = s.width
	end
	p.lines = MoonTabFit.lines(widths, room.width, gap)
	local y = 0
	for k, line in p.lines do
		if k > 1 then
			y += gap
		end
		y += placeLine(line, sizes, room, gap, y, p)
	end
	p.height = y
	return p
end

-- a box's identity, to the px
local BOX_KEY = "%.0f,%.0f,%.0f,%.0f"
local BOX_JOIN = ";"

function MoonTabFit.key(placement: Placement): string
	local parts: { string } = {}
	for _, b in placement.boxes do
		table.insert(parts, string.format(BOX_KEY, b.x, b.y, b.width, b.height))
	end
	return table.concat(parts, BOX_JOIN)
end

-- a tier's text size, by name: Kit.Display.Tier<Name>Size, then <Size>TextSize
local TIER_SIZE, TEXT_SIZE = "Tier%sSize", "%sTextSize"

function MoonTabFit.measure(D: { [string]: any }): (text: string, tier: HudNames.Tier) -> number
	return function(text: string, tier: HudNames.Tier): number
		local px: number = D[string.format(TEXT_SIZE, D[string.format(TIER_SIZE, tier)])]
		return HudFontMetrics.width(string.upper(text), px)
	end
end

function MoonTabFit.roomTokens(
	V: {
		PanelWidthMax: number,
		PanelPadding: number,
		PanelHeightFull: number,
		PanelChrome: number,
		CompactPadding: number,
		HeaderMinWidth: number,
	},
	D: { RingWidth: number }
): RoomTokens
	return table.freeze({
		PanelWidthMax = V.PanelWidthMax,
		PanelPadding = V.PanelPadding,
		PanelHeightFull = V.PanelHeightFull,
		PanelChrome = V.PanelChrome,
		CompactPadding = V.CompactPadding,
		HeaderMinWidth = V.HeaderMinWidth,
		RingWidth = D.RingWidth,
	})
end

function MoonTabFit.room(mode: MoonLayout.Mode, width: number, height: number, floor: number?, phone: boolean?): Room
	return { mode = mode, width = width, height = height, floor = floor, phone = phone }
end

function MoonTabFit.dataRoom(room: Room, T: RoomTokens): Room
	if room.mode == COMPACT then
		return room
	end
	local floor = room.floor
	local w = if floor ~= nil then floor else T.HeaderMinWidth - 2 * T.PanelPadding
	return MoonTabFit.room(room.mode, math.min(room.width, w), room.height, floor, room.phone)
end

function MoonTabFit.clearRoom(room: Room, clear: number): Room
	if room.mode ~= COMPACT then
		return room
	end
	return MoonTabFit.room(room.mode, room.width - clear, room.height, room.floor, room.phone)
end

function MoonTabFit.firstRoom(
	mode: MoonLayout.Mode,
	panelW: number,
	bodyH: number,
	T: RoomTokens,
	phone: boolean?
): Room
	if mode == COMPACT then
		return MoonTabFit.room(mode, panelW - 2 * MoonLayout.inset(mode, T, T), bodyH, nil, phone)
	end
	return MoonTabFit.room(mode, T.PanelWidthMax - 2 * T.PanelPadding, T.PanelHeightFull - T.PanelChrome)
end

function MoonTabFit.content(placement: Placement, room: Room): Fit
	return {
		width = placement.width,
		height = math.min(placement.height, room.height),
		scrolls = placement.height > room.height,
	}
end

return table.freeze(MoonTabFit)
