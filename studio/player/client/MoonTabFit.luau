--!strict
-- The content-sized MOON tabs' screen space (brief 61 items 176, 177, 185 and 189; the Tabs board's STATS and GOALS,
-- PhoneStats and PhoneGoals): where a tab's groups stand in the room the panel gives its body, and the content size the
-- panel takes from that, so the panel is sized from this model and never from measuring the drawn box. Pure Luau on
-- plain values, no Roblox API, so the offline test (studio/player/tests/moon_tab_fit.luau) drives it over the screen
-- matrix. Sizes are the panel's own px (reference px under UIScale p while wide, device px while compact).
-- One rule for every content tab: groups stand side by side, in order, while they fit across the room, and wrap to a
-- new line when they don't; a group wider than the room stands alone on its line, narrowed to the room (its flexible
-- column, GOALS' words or STATS' labels, gives way and its words end in an ellipsis). Lines stand `down` apart. Wide, each
-- group keeps its own width and the groups stand `across` apart, so the content is as wide as its widest line and the
-- panel shrinks to it; with `fill` (the Tabs board's STATS and GOALS) a wide line instead fills the room: its groups
-- `fill` apart with no divider, each its own width and an equal share of the line's spare width. Compact (the panel takes the whole width it is given, as the phone boards draw), a line shares
-- its spare width out into the gaps between its groups, each gap at most `most` (the groups keep their content's width;
-- spare width past that lies at the line's end), and a line of one group widens that group to the room. A divider stands centred in each gap between two groups of a line, as tall as it.
--   MoonTabFit.lines(widths, room, gap) -> { { number } }   the groups' indices by line
--   MoonTabFit.place(sizes, room, gaps) -> Placement   each group's box and each divider's box, and the content's size
--   MoonTabFit.key(placement) -> string   a placement's identity: its boxes to the px, so a tab knows when the
--       placement it drew is no longer the panel's
--   MoonTabFit.measure(D) -> (text, tier) -> px   a text's one-row width on a tier, as the tabs' models read it: its
--       capitals in HudFontMetrics' rows (the engine's own advances, read from TextService) at the tier's text size
--       (Kit.Display.Tier<Name>Size, a <Size>TextSize name)
--   MoonTabFit.roomTokens(V, D) -> RoomTokens   the sizes a room reads: Kit.MoonPanel's (V) chrome and floor and
--       Kit.Display's (D) BlockGap
--   MoonTabFit.lead(mode, T) -> px   the room above the first line, so the header and the content stand BlockGap apart
--       (the spacing ladder's gap between blocks; item 177.4): wide, BlockGap less the edge line's PaneGap above and
--       below it; compact, none (the phone boards' header sits RowGap over its content)
--   MoonTabFit.room(mode, width, height, T) -> Room   a body's room: its width and height and the mode's lead
--   MoonTabFit.unled(room) -> Room   the room with no lead, its content right under the edge line's PaneGap (the Tabs
--       board's GOALS: 12 px from the rule to its first title)
--   MoonTabFit.dataRoom(room, T) -> Room   a data tab's room (STATS, EVENTS: item 189.2): wide, no wider than the
--       panel's floor (HeaderMinWidth) inside PanelPadding, so the panel keeps that width and the tab row never moves;
--       compact, the room as it is
--   MoonTabFit.firstRoom(mode, panelW, bodyH, T) -> Room   the body's room before the panel has laid a tab out in this
--       mode: wide, the widest panel's (PanelWidthMax) inside PanelPadding by PanelHeightFull less PanelChrome; compact,
--       the panel's width (panelW) inside CompactPadding by its body (bodyH). The tab is drawn again once laid out
--   MoonTabFit.content(placement, room) -> Fit   the content size the panel takes: the placement's, never past the
--       room's height (the body scrolls the rest: `scrolls`)
-- Types: Room (the body's mode and room: width and height, px; the lead above the first line), Size, Box (x, y, width,
-- height from the content's top left), Gaps (across: between groups on a line, ContentGroupGap; most: the widest a
-- compact line's gap grows, ContentGroupGapMost; down: between lines, BlockGap; fill: a filled wide line's gap, BlockGap,
-- or nil for none), Placement (lines, boxes by group index, dividers, width, height), Fit (width, height, scrolls).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonTabFit. Mirror of studio/player/client/MoonTabFit.luau in the
-- project folder.
local HudFontMetrics = require("./HudFontMetrics")
local HudNames = require("./HudNames")
local MoonLayout = require("./MoonLayout")

export type Room = { mode: MoonLayout.Mode, width: number, height: number, lead: number }
export type Size = { width: number, height: number }
export type Box = { x: number, y: number, width: number, height: number }
export type Gaps = { across: number, most: number, down: number, fill: number? }
export type Placement = {
	lines: { { number } },
	boxes: { Box },
	dividers: { Box },
	width: number,
	height: number,
}
export type Fit = { width: number, height: number, scrolls: boolean }
-- Kit.MoonPanel's and Kit.Display's sizes a room reads (the panel's chrome and the ladder's BlockGap)
export type RoomTokens = {
	BlockGap: number,
	PaneGap: number,
	PanelWidthMax: number,
	PanelPadding: number,
	PanelHeightFull: number,
	PanelChrome: number,
	CompactPadding: number,
	HeaderMinWidth: number,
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

-- whether a line fills the room: wide, with a fill gap
local function fills(room: Room, gaps: Gaps): boolean
	return gaps.fill ~= nil and room.mode ~= COMPACT
end

-- one line's groups placed from x 0 at y: their widths, and the gap between them (wide: `across`, or filled `fill` with
-- the spare width shared out; compact: the line's spare width shared out up to `most`, a lone group widened to the room)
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
	local filled = fills(room, gaps)
	local gap = if filled then gaps.fill :: number else gaps.across
	if spread and #line > 1 then
		gap = math.clamp((room.width - natural) / (#line - 1), gaps.across, math.max(gaps.across, gaps.most))
	end
	local share = if filled then math.max(0, room.width - natural - (#line - 1) * gap) / #line else 0
	local x = 0
	for k, i in line do
		local w = math.min(sizes[i].width, room.width) + share
		if spread and #line == 1 then
			w = math.max(w, room.width)
		end
		if k > 1 and not filled then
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
		lines = MoonTabFit.lines(widths, room.width, if fills(room, gaps) then gaps.fill :: number else gaps.across),
		boxes = {},
		dividers = {},
		width = 0,
		height = 0,
	}
	local y = room.lead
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
		PaneGap: number,
		PanelWidthMax: number,
		PanelPadding: number,
		PanelHeightFull: number,
		PanelChrome: number,
		CompactPadding: number,
		HeaderMinWidth: number,
	},
	D: { BlockGap: number }
): RoomTokens
	return table.freeze({
		BlockGap = D.BlockGap,
		PaneGap = V.PaneGap,
		PanelWidthMax = V.PanelWidthMax,
		PanelPadding = V.PanelPadding,
		PanelHeightFull = V.PanelHeightFull,
		PanelChrome = V.PanelChrome,
		CompactPadding = V.CompactPadding,
		HeaderMinWidth = V.HeaderMinWidth,
	})
end

function MoonTabFit.lead(mode: MoonLayout.Mode, T: RoomTokens): number
	return if mode == COMPACT then 0 else math.max(0, T.BlockGap - 2 * T.PaneGap)
end

function MoonTabFit.room(mode: MoonLayout.Mode, width: number, height: number, T: RoomTokens): Room
	return { mode = mode, width = width, height = height, lead = MoonTabFit.lead(mode, T) }
end

function MoonTabFit.unled(room: Room): Room
	return { mode = room.mode, width = room.width, height = room.height, lead = 0 }
end

function MoonTabFit.dataRoom(room: Room, T: RoomTokens): Room
	if room.mode == COMPACT then
		return room
	end
	local floor = T.HeaderMinWidth - 2 * T.PanelPadding
	return { mode = room.mode, width = math.min(room.width, floor), height = room.height, lead = room.lead }
end

function MoonTabFit.firstRoom(mode: MoonLayout.Mode, panelW: number, bodyH: number, T: RoomTokens): Room
	if mode == COMPACT then
		return MoonTabFit.room(mode, panelW - 2 * T.CompactPadding, bodyH, T)
	end
	return MoonTabFit.room(mode, T.PanelWidthMax - 2 * T.PanelPadding, T.PanelHeightFull - T.PanelChrome, T)
end

function MoonTabFit.content(placement: Placement, room: Room): Fit
	return {
		width = placement.width,
		height = math.min(placement.height, room.height),
		scrolls = placement.height > room.height,
	}
end

return table.freeze(MoonTabFit)
