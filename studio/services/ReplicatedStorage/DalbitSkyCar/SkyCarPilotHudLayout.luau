--!strict
-- The player sky car's flying screens' sizes and places (brief 69 items 18, 20, 28, 40, 54; the boards
-- docs/ui-spec/player-sky-car/Pilot.dc.html and Parts.dc.html sections 1 and 2): pure Luau on plain numbers, no Roblox
-- API, so the offline test measures it over the screen matrix. Every size is px at Kit.Display.ReferenceHeight until a
-- function scales it by the panel scale max(PanelMinScale, the HUD scale), as the sky car ride panel does
-- (SkyCarHudLayout); a text's width comes from the caller's `measure` (the HUD face's box), never a typed width. Every
-- Rect is GUI px from the GUI's top left (a ScreenGui inside the safe area, under the topbar's inset).
-- The desktop panel stands in the lift HUD's slot, as the scheduled ride's does (SkyCarHudLayout.place): a Slot Pane,
-- Width wide (wider where its words need it, up to PaneWidth), PanelPadding inside its box; the boards' box is the glass
-- sheet and its edge line stands inside it, so the box is the sheet and the line adds nothing to the layout. Top to bottom:
--   Pilot      the title (ListLineHeight) with the state word at its right; SectionGap; the facts (SPEED, HEIGHT:
--              ValueRowHeight each, RowGap apart; while a clearance line is found, RowGap under HEIGHT's row a line of
--              its own, LabelHeight tall, at the left; with none found the line takes no room); SectionGap; the pair row
--              (LOCK and EXIT: Half buttons, ButtonHeight)
--   Passenger  the title, TightGap, the pilot's name (LabelHeight, META); SectionGap; the facts. No state word, no controls
-- The touch layout keeps the same parts clear of the thumbstick and Roblox's touch controls:
--   the readout pill   ScreenMargin in from the left and the top, ButtonHeight tall (SkyCarReadoutPill): SectionGap, the
--                      state slot (its widest word), SectionGap, a hairline, SectionGap, SPEED and its value, SectionGap,
--                      HEIGHT and its value with, while one is found, the clearance line (META) TightGap under them, the
--                      two lines stacked and centred in the pill (with none found HEIGHT's row alone), SectionGap
--   LOCK and EXIT      PairWidth each, RowGap apart, ScreenMargin from the top; ScreenMargin from the right where no rail
--                      disc reaches their row, else their right edge on the column's (RowGap left of the right menu
--                      column, so no disc covers them); where the top row leaves less than their own width between the
--                      pill and them (the small phone) they join the column's top instead
--   the column         UP, DOWN and BOOST (and LOCK and EXIT when joined), ColumnWidth wide, RowGap apart, standing
--                      from the GUI's bottom up, its right edge RowGap left of the right menu column's left edge
--                      (`railLeft`, from EdgeSlot.extent: the board's rule on every screen)
--   the toast          the row under the pill (ScreenMargin on a desktop: the top), centred between the thumbstick
--                      area and the column (clear of the column where the room is narrower than the toast); the client pins
--                      it there (HudToastStack's `at`)
--   SkyCarPilotHudLayout.spec(display, lift, screens) -> Spec   read by name from Kit.Display, Kit.Lifts.Hud and
--       Kit.SkyCar.Screen (ColumnWidth, PairWidth)
--   SkyCarPilotHudLayout.sheetHeight(mode, s, note) -> px    the Pane's glass sheet's height for a mode, with or
--       without the clearance line (note)
--   SkyCarPilotHudLayout.size(mode, texts, measure, px, s) -> Size     the panel's box, wide enough for its words in
--       every state (fixed for the mode, so no state changes it); its height is the tallest, the clearance line's
--       (sheetH), and flatH the height with none
--   SkyCarPilotHudLayout.noteHeight(s) -> px   what the clearance line adds to a panel: RowGap and LabelHeight
--   SkyCarPilotHudLayout.pillColumnHeight(s, note) -> px   the readout pill's HEIGHT column: its row, and with a
--       clearance line TightGap and LabelHeight more
--   SkyCarPilotHudLayout.place(screen, size, s, slot) -> Placement   SkyCarHudLayout.place's: the lift HUD's slot
--   SkyCarPilotHudLayout.scale(viewH, s) -> number         the panel scale max(PanelMinScale, the HUD scale)
--   SkyCarPilotHudLayout.stateWidth(texts, measure, px) -> px   the readout pill's state slot: its widest word
--   SkyCarPilotHudLayout.pillWidth(texts, measure, px, s) -> px   the readout pill's width at scale 1 (the state slot,
--       SPEED and HEIGHT with their widest values, the HEIGHT column at least as wide as the clearance line,
--       SectionGap between the parts and each side, a hairline)
--   SkyCarPilotHudLayout.touch(screen, pillW, toastW, s) -> TouchPlacement   the touch screen's rects, widths at scale 1
--   SkyCarPilotHudLayout.toastBox(room, w, h) -> Rect   a toast w x h px centred in the touch placement's toast rect
--   SkyCarPilotHudLayout.thumbArea(w, h, insets, s) -> Rect   Roblox's thumbstick zone in GUI px (Kit.SkyCar.Screen.ThumbShare)
-- Types: Spec, Px, Measure, Mode, Texts, Size, Rect, TouchScreen, TouchPlacement.
-- Test: tests/skycar_pilot_hud_layout.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotHudLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudLayout.luau.
local SkyCarHudLayout = require("./SkyCarHudLayout")

export type Mode = "Pilot" | "Passenger"
export type Rect = { x: number, y: number, w: number, h: number }
export type Measure = SkyCarHudLayout.Measure
-- the tiers' text sizes, px: the title, a META label, the words of an action
export type Px = { title: number, meta: number, action: number, value: number, heading: number }
export type Spec = {
	base: SkyCarHudLayout.Spec,
	LabelHeight: number,
	KeyPaddingX: number,
	ColumnWidth: number,
	PairWidth: number,
	PanelWidth: number, -- the panel's least width: the boards' 288
	PillToastHeight: number,
	ThumbW: number, -- Roblox's thumbstick zone's share of the screen's width and of its height
	ThumbH: number,
}
-- a pair row's button: its words and the key cap it carries on some input (nil: none)
export type Half = { text: string, cap: string? }
-- every text a panel can show: the title, the state words, the widest pilot name, every Half the pair row can hold (LOCK,
-- LOCKED and EXIT, each with each cap it carries), the speed's and height's widest values and their labels, and the
-- clearance line's widest words (notes: META, a line of its own under HEIGHT's row)
export type Texts = {
	title: string,
	states: { string },
	pilot: string,
	halves: { Half },
	labels: { string },
	values: { string },
	notes: { string },
}
export type Size = {
	mode: Mode,
	panelW: number, -- the panel's box: the glass sheet, its edge line inside it
	panelH: number,
	sheetW: number,
	sheetH: number,
	contentW: number,
	flatH: number, -- the sheet's height with no clearance line (sheetH is with it)
	half: number, -- a pair row's Half button
}
export type Insets = { left: number, top: number }
-- railLeft: the right menu column's left edge in GUI px (the GUI's width less EdgeSlot.extent); railTop: the highest
-- present disc's top edge in GUI px (EdgeSlot.top; math.huge with none)
export type TouchScreen = {
	viewH: number,
	guiW: number,
	guiH: number,
	railLeft: number,
	railTop: number,
	thumb: Rect,
}
export type TouchPlacement = {
	scale: number,
	pill: Rect,
	lock: Rect,
	exit: Rect,
	up: Rect,
	down: Rect,
	boost: Rect,
	toast: Rect,
	joined: boolean, -- LOCK and EXIT stand in the column
}

-- Kit tables, read by name
type KitTable = { [string]: any }

local SkyCarPilotHudLayout = {}

function SkyCarPilotHudLayout.spec(display: KitTable, lift: KitTable, screens: KitTable): Spec
	local D = display
	return {
		base = SkyCarHudLayout.spec(display, lift),
		LabelHeight = D.LabelHeight,
		KeyPaddingX = D.KeyPaddingX,
		ColumnWidth = screens.ColumnWidth,
		PairWidth = screens.PairWidth,
		PanelWidth = screens.PanelWidth,
		PillToastHeight = D.PillToastHeight,
		ThumbW = screens.ThumbShare.W,
		ThumbH = screens.ThumbShare.H,
	}
end

local function widest(texts: { string }, px: number, measure: Measure): number
	local w = 0
	for _, text in texts do
		w = math.max(w, measure(text, px))
	end
	return w
end

function SkyCarPilotHudLayout.noteHeight(s: Spec): number
	return s.base.RowGap + s.LabelHeight
end

local function factsHeight(s: Spec, note: boolean): number
	return 2 * s.base.ValueRowHeight + s.base.RowGap + if note then SkyCarPilotHudLayout.noteHeight(s) else 0
end

function SkyCarPilotHudLayout.sheetHeight(mode: Mode, s: Spec, note: boolean): number
	local b = s.base
	if mode == "Pilot" then
		return 2 * b.PanelPadding
			+ b.ListLineHeight
			+ b.SectionGap
			+ factsHeight(s, note)
			+ b.SectionGap
			+ b.ButtonHeight
	end
	local header = b.ListLineHeight + b.TightGap + s.LabelHeight
	return 2 * b.PanelPadding + header + b.SectionGap + factsHeight(s, note)
end

function SkyCarPilotHudLayout.pillColumnHeight(s: Spec, note: boolean): number
	local b = s.base
	return b.ValueRowHeight + if note then b.TightGap + s.LabelHeight else 0
end

-- a key cap's width: at least KeyCapSize, wider for its words (HousePromptRules.keyCap)
local function capWidth(cap: string, measure: Measure, px: Px, s: Spec): number
	return math.max(s.base.KeyCapSize, math.ceil(measure(cap, px.meta)) + 2 * s.KeyPaddingX)
end

-- the widest Half button's need: its words, RowGap and its cap where it has one, ChipPaddingX each side
local function halfNeed(texts: Texts, measure: Measure, px: Px, s: Spec): number
	local need = 0
	for _, half in texts.halves do
		local capW = if half.cap ~= nil then s.base.RowGap + capWidth(half.cap, measure, px, s) else 0
		need = math.max(need, measure(half.text, px.action) + capW + 2 * s.base.ChipPaddingX)
	end
	return need
end

function SkyCarPilotHudLayout.size(mode: Mode, texts: Texts, measure: Measure, px: Px, s: Spec): Size
	local b = s.base
	local frame = 2 * b.PanelPadding
	-- one width for both modes (the boards: 288 in every state), from every word either can show
	local titleRow = measure(texts.title, px.title) + b.RowGap + widest(texts.states, px.meta, measure)
	local need = math.max(
		math.max(b.Width, s.PanelWidth) - frame,
		titleRow,
		2 * halfNeed(texts, measure, px, s) + b.RowGap,
		widest({ texts.pilot }, px.meta, measure)
	)
	-- a fact's label and value share a row; the clearance line has a row of its own
	local factsRow = widest(texts.labels, px.meta, measure) + b.RowGap + widest(texts.values, px.value, measure)
	need = math.max(need, factsRow, widest(texts.notes, px.meta, measure))
	local panelW =
		math.clamp(math.ceil((need + frame) / b.Unit - 1e-9) * b.Unit, math.max(b.Width, s.PanelWidth), b.PaneWidth)
	local sheetH = SkyCarPilotHudLayout.sheetHeight(mode, s, true)
	local contentW = panelW - frame
	return {
		mode = mode,
		panelW = panelW,
		panelH = sheetH,
		sheetW = panelW,
		sheetH = sheetH,
		contentW = contentW,
		flatH = SkyCarPilotHudLayout.sheetHeight(mode, s, false),
		half = (contentW - b.RowGap) / 2,
	}
end

function SkyCarPilotHudLayout.place(
	screen: SkyCarHudLayout.Screen,
	size: Size,
	s: Spec,
	slot: SkyCarHudLayout.Slot
): SkyCarHudLayout.Placement
	return SkyCarHudLayout.place(screen, size.panelW, size.panelH, s.base, slot)
end

function SkyCarPilotHudLayout.scale(viewH: number, s: Spec): number
	local b = s.base
	return math.max(b.PanelMinScale, math.clamp(viewH / b.ReferenceHeight, b.MinScale, b.MaxScale))
end

function SkyCarPilotHudLayout.stateWidth(texts: Texts, measure: Measure, px: Px): number
	return widest(texts.states, px.heading, measure)
end

function SkyCarPilotHudLayout.pillWidth(texts: Texts, measure: Measure, px: Px, s: Spec): number
	local b = s.base
	local fact = widest(texts.labels, px.meta, measure) + b.RowGap + widest(texts.values, px.value, measure)
	-- SectionGap each side and between the parts: the state slot, the hairline, SPEED's fact, HEIGHT's column (its fact,
	-- or the clearance line under it where that is wider)
	local column = math.max(fact, widest(texts.notes, px.meta, measure))
	local inner = SkyCarPilotHudLayout.stateWidth(texts, measure, px) + b.Hairline + fact + column
	return math.ceil(inner + 5 * b.SectionGap)
end

function SkyCarPilotHudLayout.touch(screen: TouchScreen, pillW: number, toastW: number, s: Spec): TouchPlacement
	local b = s.base
	local k = SkyCarPilotHudLayout.scale(screen.viewH, s)
	local m, bh, gap = b.ScreenMargin * k, b.ButtonHeight * k, b.RowGap * k
	local colW = s.ColumnWidth * k
	local pairW = s.PairWidth * k
	local colR = screen.railLeft - gap
	local colL = colR - colW
	local pill: Rect = { x = m, y = m, w = pillW * k, h = bh }
	local boost: Rect = { x = colL, y = screen.guiH - bh, w = colW, h = bh }
	local down: Rect = { x = colL, y = boost.y - gap - bh, w = colW, h = bh }
	local up: Rect = { x = colL, y = down.y - gap - bh, w = colW, h = bh }
	-- where a rail disc reaches the pair's row (railTop within the row and the gap under it) the pair stands left of the rail
	-- like the column; above the discs it stands in the corner
	local reached = screen.railTop < m + bh + gap
	local pairX = (if reached then colR else screen.guiW - m) - (2 * pairW + gap)
	local joined = pairX < pill.x + pill.w + 2 * pairW + gap
	local lock: Rect, exit: Rect
	if joined then
		exit = { x = colL, y = up.y - gap - bh, w = colW, h = bh }
		lock = { x = colL, y = exit.y - gap - bh, w = colW, h = bh }
	else
		lock = { x = pairX, y = m, w = pairW, h = bh }
		exit = { x = pairX + pairW + gap, y = m, w = pairW, h = bh }
	end
	local toastH = s.PillToastHeight * k
	local room = { left = screen.thumb.x + screen.thumb.w, right = colL }
	local toastWidth = toastW * k
	-- centred in the room; where it is narrower than the toast, the toast keeps clear of the column and stands over the
	-- thumbstick zone's edge instead
	local toastX = math.max(m, math.min((room.left + room.right) / 2 - toastWidth / 2, colL - gap - toastWidth))
	local toast: Rect = { x = toastX, y = pill.y + pill.h + gap, w = toastWidth, h = toastH }
	return {
		scale = k,
		pill = pill,
		lock = lock,
		exit = exit,
		up = up,
		down = down,
		boost = boost,
		toast = toast,
		joined = joined,
	}
end

function SkyCarPilotHudLayout.toastBox(room: Rect, w: number, h: number): Rect
	return { x = room.x + (room.w - w) / 2, y = room.y, w = w, h = h }
end

-- Roblox's thumbstick zone in GUI px, for a screen w x h px whose GUI stands inside `insets`
function SkyCarPilotHudLayout.thumbArea(w: number, h: number, insets: Insets, s: Spec): Rect
	return { x = -insets.left, y = h * (1 - s.ThumbH) - insets.top, w = w * s.ThumbW, h = h * s.ThumbH }
end

return table.freeze(SkyCarPilotHudLayout)
