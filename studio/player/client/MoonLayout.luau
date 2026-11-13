--!strict
-- The wide MOON panel's scales, breakpoint and lanes (brief 61 items 107 to 113; docs/detail-notes/61/moon-ui, note n1
-- "Breakpoints"): pure Luau on plain values, no Roblox API, so the offline tests drive it
-- (studio/player/tests/moon_layout.luau). `D` is Kit.Display's spacing system (or any block that copies it, as
-- Kit.MoonPanel does); `V` is Kit.MoonPanel's geometry. Sizes are px at ReferenceHeight ("reference px") unless named
-- device px; W and h are the viewport's device px.
--   MoonLayout.Mode.<m>                       Wide, Compact
--   MoonLayout.hudScale(h, D) -> s            the HUD scale every edge disc and HUD uses: h / ReferenceHeight within
--                                             MinScale..MaxScale (SettingsRules.scale)
--   MoonLayout.besideDisc(W, s, V) -> a       device px left beside the disc column: W - DiscColumn x s
--   MoonLayout.panelScale(W, h, D, V) -> (p, s)   the panel's own scale p = min(s, a / PanelWidthMin), and s
--   MoonLayout.mode(W, h, D, V, override?) -> Mode   Wide while p is 1 or more, else Compact; `override` (a Studio
--                                             fixture's forced mode) wins when given
--   MoonLayout.panelWidth(W, h, D, V) -> ref px   min(PanelWidthMax, a / p): the wide panel's width under UIScale p,
--                                             never wider than the room beside the disc column
--   MoonLayout.fullHeight(h, topInset, p, D, V) -> ref px   a full-height tab's panel height: PanelHeightFull, cut
--                                             only where the screen under the top inset (GuiService.TopbarInset's
--                                             height, device px) is shorter, ScreenMargin kept above and below
--   MoonLayout.columns(panelW, V) -> Columns  SHOP's lanes at that panel width: the index and pane fixed, the grid
--                                             flexing GridMin..GridMax
--   MoonLayout.compact(h, insets, disc, D) -> Rect   the compact panel under UIScale 1, in the viewport's device px
--                                             (the phone and Tablet boards): flush to each safe inset, or ScreenMargin
--                                             in where the inset is smaller (EdgeSlot.margin, the rail's own rule), on
--                                             its left, top and bottom; its right edge the disc column's gap short of
--                                             the column's left edge (`disc`: EdgeSlot's placed discs, read at run time)
--   MoonLayout.discColumn(screenW, screenH, s, count, E, jumpTop?, safeRight?, phone?) -> DiscColumn   where EdgeSlot
--                                             stands `count` present discs on a ScreenGui screenW x screenH (device px)
--                                             at HUD scale s (on touch over the jump button's top, jumpTop; the device's
--                                             safe inset at the GUI's right, safeRight: EdgeSlot.extent): the innermost
--                                             column's left edge and the gap the panel keeps from it (E:
--                                             EdgeSlot.Spacing): the column's gap between discs, on a phone
--                                             (EdgeSlot.phone) TargetSpacing, the phone boards' gap to the panel
--   MoonLayout.wideOrigin(insets, s, D) -> (x, y)   the wide panel's top-left in the viewport's device px: ScreenMargin
--                                             x s in from the left (or flush to a wider safe inset, EdgeSlot.margin),
--                                             ScreenMargin x s under the top inset
--   MoonLayout.Sizing.<z>                     Full, Pane, Content: how a tab sizes the panel (MoonTabs.register)
--   MoonLayout.compactHeight(sizing, contentH, roomH, chrome) -> device px   the compact panel's height: a Content
--                                             tab's content and chrome (PhoneStats, PhoneEvents), never past roomH;
--                                             Full and Pane the room
--   MoonLayout.sizingNow(sizing, now?) -> Sizing   a tab's sizing at this moment: now()'s when it gives one (OWNED
--                                             with nothing yet sizes to its content), else the registered `sizing`
--   MoonLayout.tabSize(sizing, content, headerW, room, V) -> (w, h)   the wide panel's size in reference px for a tab
--                                             of that sizing: Full the room's width and height; Pane the room's width
--                                             and the content's height; Content MoonContentRules.panelWidth's (the
--                                             widest of HeaderMinWidth, the header's own width (headerW: the
--                                             balance and the tab track) and the content's), by the content's height;
--                                             never past the room (`room`: the panel's width and full height;
--                                             `content`: the tab's measured size). A content tab's columns are
--                                             MoonContentRules'
--   MoonLayout.trackSpacing(mode, V, D) -> TrackSpacing   the tab track's spacing for the mode: compact (the phone and
--                                             Tablet boards, BC-MOON-22) CompactTrackPadding inside its line and
--                                             between its tabs, a CompactTrackLine line and CompactTabPaddingX inside
--                                             each tab; wide the house's (TrackPadding, RingWidth) and TabPaddingX
--   MoonLayout.trackWidth(texts, height, spacing, padX) -> px   the tab track's natural width: each tab its words
--                                             (`texts`, px) and padX each side, never narrower than `height`, the gap
--                                             between tabs and the padding and line inside its ends
--   MoonLayout.Saving.<s>                     Words: how SAVING OFF shows in the header (the boards' Tag: its warn
--                                             icon and its words, PhoneStats and PhoneGoals)
--   MoonLayout.headerFit(parts) -> HeaderFit  the compact header's regions across `room` (the panel's width inside its
--                                             padding): the balance (`words`) first, SAVING OFF (while `saving` is
--                                             given) in its own slot at the right end with its words, and the tab
--                                             track's region all that is left, `gap` apart (item 188.1: the track
--                                             never reaches SAVING OFF's slot). The tabs keep spacing.padX however
--                                             narrow the room (the boards' spacing at 667 x 375, PhoneStats' and
--                                             PhoneGoals' worst cases); a track wider than its region scrolls inside it
--                                             (MoonLayout.scrollTrack). HeaderFit: track (the region's width, px: the
--                                             room left), scrolls (the track is wider than its region), saving (nil:
--                                             not shown)
--   MoonLayout.scrollTrack(spacing, region) -> (TrackSpacing, view)   a scrolling tab track's model: the region draws
--                                             the track's fill, `spacing.line` line and round caps (HudTracks.frame),
--                                             and the tabs scroll bare (no line of their own: the returned spacing's
--                                             line 0) inside that line, in a view `region` less the line at each end
--   MoonLayout.inset(mode, V, D) -> px          the panel's content inset at each edge: wide PanelPadding (its ring
--                                             outside the frame); compact CompactPadding inside its RingWidth ring (the
--                                             phone and Tablet boards' border-box: a 698 panel's content 670 across).
--                                             The one owner of the content box: the header's, edge line's and body's
--                                             padding, the compact header's room and every compact body room read it
--   MoonLayout.bodyEdge(pad, reach) -> (short, strip)   the panel body's clip, px, for its content inset `pad`: the
--                                             body's frame (its clip) stops `short` (pad less reach) short of the
--                                             panel's right and pads its content `strip` (reach) in from there, so the
--                                             content box keeps `pad` and a focus ring (`reach`: ButtonFocusGap and
--                                             RingWidth out) round a box at the content's edge stays inside the clip,
--                                             inside the panel's edge
--   MoonLayout.barInset(D) -> px                where every MOON scroller's bar stands (the boards' bar: ScrollBarWidth
--                                             wide, `right: 2px` inside a scroller as wide as its content box): its
--                                             right edge ScrollBarWidth in from the right of the scroller's content box
--                                             (the body's: the panel's content box, MoonLayout.inset in; a lane
--                                             scroller's: its lane). Its look is Led at RingTransparency (MoonFade.bar)
--   MoonLayout.scrollFade(phone, V) -> px?      a MOON scroller's bottom fade while more lies under it: ScrollFade on a
--                                             phone (EdgeSlot.phone; PhoneShop, PhoneStats, PhoneGoals and every phone
--                                             board's 24), none elsewhere
--   MoonLayout.figure(n, T) -> words          the balance's figure: grouped ("9,999,999"), or from FigureCompactFrom
--                                             in millions by FigureCompactFormat ("10.0M")
--   MoonLayout.toastSlot(screenW, toast, open, topInset, s, D) -> (x, y)   the points toast's top centre in the
--                                             panel's ScreenGui (its origin under the top inset): closed, centred
--                                             ScreenMargin x s under the inset; open, centred in the topbar strip
--                                             above the panel (`toast`: its size, device px), kept ScreenMargin x s
--                                             inside the screen's sides
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonLayout. Mirror of studio/player/client/MoonLayout.luau in the
-- project folder.
local EdgeSlot = require("./EdgeSlot")
local MoonContentRules = require("./MoonContentRules")
local MoonRules = require("./MoonRules")
local SettingsRules = require("./SettingsRules")

-- Kit.Display's spacing system, as far as the layout reads it
export type Display = {
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	ScreenMargin: number,
	ButtonGap: number,
}

-- Kit.MoonPanel's geometry, as far as the layout reads it
export type Panel = {
	PanelPadding: number,
	DiscColumn: number,
	PanelWidthMin: number,
	PanelWidthMax: number,
	PanelHeightFull: number,
	IndexWidth: number,
	GridMin: number,
	GridMax: number,
	PaneWidth: number,
	ColumnGap: number,
	HeaderMinWidth: number,
}

-- the tab track's spacing (HudTracks.track's padding, gap and line; MoonLook.track's padX)
export type TrackSpacing = { padding: number, gap: number, line: number, padX: number }
-- Kit.MoonPanel and Kit.Display, as far as the tab track's spacing reads them
export type TrackPanel = {
	CompactTrackPadding: number,
	CompactTrackLine: number,
	CompactTabPaddingX: number,
	TabPaddingX: number,
}
export type TrackDisplay = { TrackPadding: number, RingWidth: number }
-- Kit.MoonPanel and Kit.Display, as far as the content inset reads them
export type InsetPanel = { PanelPadding: number, CompactPadding: number }
export type InsetDisplay = { RingWidth: number }

-- the compact header's parts (MoonLayout.headerFit), px: SAVING OFF's warn icon, its words and the gap between them
export type SavingParts = { icon: number, words: number, gap: number }
export type HeaderParts = {
	room: number,
	words: number,
	gap: number,
	texts: { number },
	height: number,
	spacing: TrackSpacing,
	saving: SavingParts?,
}
export type Saving = "Words"
export type HeaderFit = { track: number, scrolls: boolean, saving: Saving? }
export type Mode = "Wide" | "Compact"
export type Columns = { index: number, grid: number, pane: number }
export type Insets = { top: number, left: number, right: number, bottom: number }
export type Rect = { x: number, y: number, width: number, height: number }
-- the edge disc column as EdgeSlot placed it, device px: its innermost column's left edge, and the gap the panel keeps
-- from it (MoonLayout.discColumn's)
export type DiscColumn = { left: number, gap: number }
export type Sizing = "Full" | "Pane" | "Content"
-- a size in px (reference px for the panel and its content, device px for the toast)
export type Size = { width: number, height: number }
-- Kit.MoonPanel's figure words, as far as MoonLayout.figure reads them
export type FigureWords = {
	Thousands: string,
	FigureCompactFrom: number,
	FigureCompactUnit: number,
	FigureCompactFormat: string,
}

local MODE: { Wide: Mode, Compact: Mode } = table.freeze({
	Wide = "Wide" :: Mode,
	Compact = "Compact" :: Mode,
})

local SIZING: { Full: Sizing, Pane: Sizing, Content: Sizing } = table.freeze({
	Full = "Full" :: Sizing,
	Pane = "Pane" :: Sizing,
	Content = "Content" :: Sizing,
})

local SAVING: { Words: Saving } = table.freeze({
	Words = "Words" :: Saving,
})

local MoonLayout = {}

MoonLayout.Mode = MODE
MoonLayout.Sizing = SIZING
MoonLayout.Saving = SAVING

function MoonLayout.hudScale(h: number, D: Display): number
	return SettingsRules.scale(h, D)
end

function MoonLayout.besideDisc(W: number, s: number, V: Panel): number
	return W - V.DiscColumn * s
end

function MoonLayout.panelScale(W: number, h: number, D: Display, V: Panel): (number, number)
	local s = MoonLayout.hudScale(h, D)
	return math.min(s, MoonLayout.besideDisc(W, s, V) / V.PanelWidthMin), s
end

function MoonLayout.mode(W: number, h: number, D: Display, V: Panel, override: Mode?): Mode
	if override ~= nil then
		return override
	end
	local p = MoonLayout.panelScale(W, h, D, V)
	if p >= 1 then
		return MODE.Wide
	end
	return MODE.Compact
end

function MoonLayout.panelWidth(W: number, h: number, D: Display, V: Panel): number
	local p, s = MoonLayout.panelScale(W, h, D, V)
	return math.min(V.PanelWidthMax, MoonLayout.besideDisc(W, s, V) / p)
end

function MoonLayout.fullHeight(h: number, topInset: number, p: number, D: Display, V: Panel): number
	return math.min(V.PanelHeightFull, (h - topInset) / p - 2 * D.ScreenMargin)
end

-- the panel's fixed parts across: its padding on both sides, the index and pane lanes and the two gaps between lanes
local function fixedAcross(V: Panel): number
	return 2 * V.PanelPadding + V.IndexWidth + V.PaneWidth + 2 * V.ColumnGap
end

function MoonLayout.columns(panelW: number, V: Panel): Columns
	return {
		index = V.IndexWidth,
		grid = math.clamp(panelW - fixedAcross(V), V.GridMin, V.GridMax),
		pane = V.PaneWidth,
	}
end

function MoonLayout.compact(h: number, insets: Insets, disc: DiscColumn, D: Display): Rect
	local left = EdgeSlot.margin(insets.left, D.ScreenMargin)
	local top = EdgeSlot.margin(insets.top, D.ScreenMargin)
	local bottom = h - EdgeSlot.margin(insets.bottom, D.ScreenMargin)
	return { x = left, y = top, width = disc.left - disc.gap - left, height = bottom - top }
end

function MoonLayout.discColumn(
	screenW: number,
	screenH: number,
	s: number,
	count: number,
	E: EdgeSlot.Spacing,
	jumpTop: number?,
	safeRight: number?,
	phone: boolean?
): DiscColumn
	local left = screenW - EdgeSlot.extent(count, screenH, s, E, jumpTop, safeRight)
	if phone == true then
		return { left = left, gap = E.TargetSpacing }
	end
	return { left = left, gap = EdgeSlot.grid(count, screenH, s, E, jumpTop).gap * s }
end

function MoonLayout.wideOrigin(insets: Insets, s: number, D: Display): (number, number)
	local margin = D.ScreenMargin * s
	return EdgeSlot.margin(insets.left, margin), insets.top + margin
end

function MoonLayout.tabSize(sizing: Sizing, content: Size, headerW: number, room: Size, V: Panel): (number, number)
	if sizing == SIZING.Full then
		return room.width, room.height
	end
	local h = math.min(content.height, room.height)
	if sizing == SIZING.Pane then
		return room.width, h
	end
	-- the header's width past HeaderMinWidth is the figure's extra width MoonContentRules.panelWidth allows for
	local figureExtra = math.max(0, headerW - V.HeaderMinWidth)
	return math.min(room.width, MoonContentRules.panelWidth(content.width, figureExtra, V)), h
end

function MoonLayout.inset(mode: Mode, V: InsetPanel, D: InsetDisplay): number
	if mode == MODE.Compact then
		return V.CompactPadding + D.RingWidth
	end
	return V.PanelPadding
end

function MoonLayout.bodyEdge(pad: number, reach: number): (number, number)
	return pad - reach, reach
end

function MoonLayout.barInset(D: { ScrollBarWidth: number }): number
	return D.ScrollBarWidth
end

function MoonLayout.scrollFade(phone: boolean, V: { ScrollFade: number }): number?
	return if phone then V.ScrollFade else nil
end

function MoonLayout.figure(n: number, T: FigureWords): string
	if n >= T.FigureCompactFrom then
		return string.format(T.FigureCompactFormat, n / T.FigureCompactUnit)
	end
	return MoonRules.number(n, T.Thousands)
end

function MoonLayout.toastSlot(
	screenW: number,
	toast: Size,
	open: boolean,
	topInset: number,
	s: number,
	D: Display
): (number, number)
	local margin = D.ScreenMargin * s
	if not open then
		return screenW / 2, margin
	end
	local half = toast.width / 2
	return math.clamp(screenW / 2, margin + half, math.max(margin + half, screenW - margin - half)),
		(topInset - toast.height) / 2 - topInset
end

function MoonLayout.trackSpacing(mode: Mode, V: TrackPanel, D: TrackDisplay): TrackSpacing
	if mode == MODE.Compact then
		local pad = V.CompactTrackPadding
		return { padding = pad, gap = pad, line = V.CompactTrackLine, padX = V.CompactTabPaddingX }
	end
	return { padding = D.TrackPadding, gap = D.TrackPadding, line = D.RingWidth, padX = V.TabPaddingX }
end

function MoonLayout.compactHeight(sizing: Sizing, contentH: number, roomH: number, chrome: number): number
	if sizing ~= SIZING.Content then
		return roomH
	end
	return math.min(roomH, contentH + chrome)
end

function MoonLayout.sizingNow(sizing: Sizing, now: (() -> Sizing?)?): Sizing
	if now == nil then
		return sizing
	end
	local s: Sizing? = now()
	if s == nil then
		return sizing
	end
	return s
end

function MoonLayout.trackWidth(texts: { number }, height: number, spacing: TrackSpacing, padX: number): number
	local w = 2 * (spacing.line + spacing.padding) + math.max(#texts - 1, 0) * spacing.gap
	for _, t in texts do
		w += math.max(height, t + 2 * padX)
	end
	return w
end

-- SAVING OFF's width (none: 0): its tag's warn icon, the gap and its words
local function savingWidth(parts: SavingParts?): number
	if parts == nil then
		return 0
	end
	return parts.icon + parts.gap + parts.words
end

function MoonLayout.headerFit(parts: HeaderParts): HeaderFit
	local show: Saving? = if parts.saving ~= nil then SAVING.Words else nil
	local s = savingWidth(parts.saving)
	local room = math.max(0, parts.room - parts.words - parts.gap - (if s > 0 then parts.gap + s else 0))
	local width = MoonLayout.trackWidth(parts.texts, parts.height, parts.spacing, parts.spacing.padX)
	return { track = room, scrolls = width > room, saving = show }
end

function MoonLayout.scrollTrack(spacing: TrackSpacing, region: number): (TrackSpacing, number)
	local bare: TrackSpacing = { padding = spacing.padding, gap = spacing.gap, line = 0, padX = spacing.padX }
	return bare, math.max(0, region - 2 * spacing.line)
end

return table.freeze(MoonLayout)
