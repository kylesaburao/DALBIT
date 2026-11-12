--!strict
-- The content-sized MOON tabs' screen space (brief 61 items 176, 177 and 185; the Tabs board's STATS and GOALS,
-- PhoneStats and PhoneGoals): where a tab's groups stand in the room the panel gives its body, and the content size the
-- panel takes from that, so the panel is sized from this model and never from measuring the drawn box. Pure Luau on
-- plain values, no Roblox API, so the offline test (studio/player/tests/moon_tab_fit.luau) drives it over the screen
-- matrix. Sizes are the panel's own px (reference px under UIScale p while wide, device px while compact).
-- One rule for every content tab: groups stand side by side, in order, while they fit across the room, and wrap to a
-- new line when they don't; a group wider than the room stands alone on its line, narrowed to the room (its flexible
-- column, GOALS' words or STATS' labels, gives way and its words end in an ellipsis). Lines stand `down` apart. Wide, each
-- group keeps its own width and the groups stand `across` apart, so the content is as wide as its widest line and the
-- panel shrinks to it. Compact (the panel takes the whole width it is given, as the phone boards draw), a line fills
-- the room: its spare width goes into the gaps between its groups, and a line of one group widens that group to the
-- room, so no column stands empty. A divider stands centred in each gap between two groups of a line, as tall as it.
--   MoonTabFit.lines(widths, room, gap) -> { { number } }   the groups' indices by line
--   MoonTabFit.place(sizes, room, gaps) -> Placement   each group's box and each divider's box, and the content's size
--   MoonTabFit.key(placement) -> string   a placement's identity: its boxes to the px, so a tab knows when the
--       placement it drew is no longer the panel's
--   MoonTabFit.firstRoom(mode, panelW, bodyH, T) -> Room   the body's room before the panel has laid a tab out in this
--       mode: wide, the widest panel's (PanelWidthMax) inside PanelPadding by PanelHeightFull less PanelChrome; compact,
--       the panel's width (panelW) inside CompactPadding by its body (bodyH). The tab is drawn again once laid out
--   MoonTabFit.content(placement, room) -> Fit   the content size the panel takes: the placement's, never past the
--       room's height (the body scrolls the rest: `scrolls`)
-- Types: Room (the body's mode and room: width and height, px), Size, Box (x, y, width,
-- height from the content's top left), Gaps (across: between groups on a line, ContentGroupGap; down: between lines,
-- BlockGap), Placement (lines, boxes by group index, dividers, width, height), Fit (width, height, scrolls).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonTabFit. Mirror of studio/player/client/MoonTabFit.luau in the
-- project folder.
local MoonLayout = require("./MoonLayout")

export type Room = { mode: MoonLayout.Mode, width: number, height: number }
export type Size = { width: number, height: number }
export type Box = { x: number, y: number, width: number, height: number }
export type Gaps = { across: number, down: number }
export type Placement = {
	lines: { { number } },
	boxes: { Box },
	dividers: { Box },
	width: number,
	height: number,
}
export type Fit = { width: number, height: number, scrolls: boolean }
-- Kit.MoonPanel's and Kit.Display's sizes firstRoom reads
export type RoomTokens = {
	PanelWidthMax: number,
	PanelPadding: number,
	PanelHeightFull: number,
	PanelChrome: number,
	CompactPadding: number,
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

-- one line's groups placed from x 0 at y: their widths, and the gap between them (wide: `across`; compact: the line's
-- spare width shared out, a lone group widened to the room)
local function placeLine(
	line: { number },
	sizes: { Size },
	room: Room,
	gaps: Gaps,
	y: number,
	placement: Placement
): number
	local natural, tall = 0, 0
	for _, i in line do
		natural += math.min(sizes[i].width, room.width)
		tall = math.max(tall, sizes[i].height)
	end
	local spread = room.mode == COMPACT
	local gap = gaps.across
	if spread and #line > 1 then
		gap = math.max(gaps.across, (room.width - natural) / (#line - 1))
	end
	local x = 0
	for k, i in line do
		local w = math.min(sizes[i].width, room.width)
		if spread and #line == 1 then
			w = math.max(w, room.width)
		end
		if k > 1 then
			table.insert(placement.dividers, { x = x - gap / 2, y = y, width = 0, height = tall })
		end
		placement.boxes[i] = { x = x, y = y, width = w, height = sizes[i].height }
		x += w + gap
	end
	placement.width = math.max(placement.width, x - gap)
	return tall
end

function MoonTabFit.place(sizes: { Size }, room: Room, gaps: Gaps): Placement
	local widths: { number } = {}
	for i, s in sizes do
		widths[i] = s.width
	end
	local placement: Placement = {
		lines = MoonTabFit.lines(widths, room.width, gaps.across),
		boxes = {},
		dividers = {},
		width = 0,
		height = 0,
	}
	local y = 0
	for k, line in placement.lines do
		if k > 1 then
			y += gaps.down
		end
		y += placeLine(line, sizes, room, gaps, y, placement)
	end
	placement.height = y
	return placement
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

function MoonTabFit.firstRoom(mode: MoonLayout.Mode, panelW: number, bodyH: number, T: RoomTokens): Room
	if mode == COMPACT then
		return { mode = mode, width = panelW - 2 * T.CompactPadding, height = bodyH }
	end
	return { mode = mode, width = T.PanelWidthMax - 2 * T.PanelPadding, height = T.PanelHeightFull - T.PanelChrome }
end

function MoonTabFit.content(placement: Placement, room: Room): Fit
	return {
		width = placement.width,
		height = math.min(placement.height, room.height),
		scrolls = placement.height > room.height,
	}
end

return table.freeze(MoonTabFit)
