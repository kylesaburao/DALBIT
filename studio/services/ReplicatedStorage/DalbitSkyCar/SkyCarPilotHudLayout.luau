--!strict
-- The player sky car's flying screens' sizes and places (brief 69 items 18, 20, 28, 40, 54; the boards
-- docs/ui-spec/player-sky-car/Pilot.dc.html and Parts.dc.html sections 1 and 2): pure Luau on plain numbers, no Roblox
-- API, so the offline test measures it over the screen matrix. Every size is px at Kit.Display.ReferenceHeight until a
-- function scales it by the panel scale max(PanelMinScale, the HUD scale), as the sky car ride panel does
-- (SkyCarHudLayout); a text's width comes from the caller's `measure` (the HUD face's box), never a typed width. Every
-- Rect is GUI px from the GUI's top left (a ScreenGui inside the safe area, under the topbar's inset).
-- The desktop panel stands in the lift HUD's slot, as the scheduled ride's does (SkyCarHudLayout.place): a Slot Pane,
-- Width wide (wider where its words need it, up to PaneWidth), PanelPadding inside its edge line. Top to bottom:
--   Pilot      the title (ListLineHeight) with the state word at its right; SectionGap; the facts (SPEED, HEIGHT:
--              ValueRowHeight each, RowGap apart); SectionGap; the pair row (LOCK and EXIT: Half buttons, ButtonHeight)
--   Passenger  the title, TightGap, the pilot's name (LabelHeight, META); SectionGap; the facts. No state word, no controls
-- The touch layout keeps the same parts clear of the thumbstick and Roblox's touch controls:
--   the readout pill   ScreenMargin in from the left and the top, ButtonHeight tall (the Status SlotPill)
--   LOCK and EXIT      PairWidth each, RowGap apart, ScreenMargin from the right and the top; when they would come within a
--                      ButtonHeight of the pill (a one-off action never crowds the readout) they join the column's top instead (the small phone)
--   the column         UP, DOWN and BOOST (and LOCK and EXIT when joined), ColumnWidth wide, RowGap apart, standing
--                      from the GUI's bottom up, its right edge RowGap left of where the RUN disc stands (the touch jump
--                      button's left, less Kit.Player's SprintDiscGap of its size, less the disc: Sprint's place), so BOOST
--                      stands where RUN did
--   the toast          the row under the pill (ScreenMargin on a desktop: the top), centred between the thumbstick
--                      area and the column
--   SkyCarPilotHudLayout.spec(display, lift, screens, player) -> Spec   read by name from Kit.Display, Kit.Lifts.Hud,
--       Kit.SkyCar.Screen (ColumnWidth, PairWidth) and Kit.Player (SprintDiscGap)
--   SkyCarPilotHudLayout.sheetHeight(mode, s) -> px    the Pane's glass sheet's height for a mode
--   SkyCarPilotHudLayout.size(mode, texts, measure, px, s) -> Size     the panel's box, wide enough for its words in
--       every state (fixed for the mode, so no state changes it)
--   SkyCarPilotHudLayout.place(screen, size, s, slot) -> Placement   SkyCarHudLayout.place's: the lift HUD's slot
--   SkyCarPilotHudLayout.scale(viewH, s) -> number         the panel scale max(PanelMinScale, the HUD scale)
--   SkyCarPilotHudLayout.pillWidth(texts, measure, px, s) -> px   the readout pill's width at scale 1 (the widest state
--       word, SPEED and HEIGHT with their widest values, ChipPaddingX, gaps and a divider)
--   SkyCarPilotHudLayout.touch(screen, pillW, toastW, s) -> TouchPlacement   the touch screen's rects, widths at scale 1
--   SkyCarPilotHudLayout.thumbArea(w, h, insets, s) -> Rect   Roblox's thumbstick zone in GUI px (Kit.SkyCar.Screen.ThumbShare)
--   SkyCarPilotHudLayout.bandToast(guiW, toastW, viewH, s) -> Rect    the desktop's toast: centred, ScreenMargin down
-- Types: Spec, Px, Measure, Mode, Texts, Size, Rect, TouchScreen, TouchPlacement.
-- Test: tests/skycar_pilot_hud_layout.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotHudLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudLayout.luau.
local SkyCarHudLayout = require("./SkyCarHudLayout")

export type Mode = "Pilot" | "Passenger"
export type Rect = { x: number, y: number, w: number, h: number }
export type Measure = SkyCarHudLayout.Measure
-- the tiers' text sizes, px: the title, a META label, the words of an action
export type Px = { title: number, meta: number, action: number, value: number }
export type Spec = {
	base: SkyCarHudLayout.Spec,
	LabelHeight: number,
	KeyPaddingX: number,
	ColumnWidth: number,
	PairWidth: number,
	PanelWidth: number, -- the panel's least width: the boards' 288
	ButtonSize: number, -- the RUN disc's size (Kit.Display.ButtonSize), at the HUD scale
	RunGap: number, -- Kit.Player.SprintDiscGap: the RUN disc's gap left of the jump button, a share of its size
	PillToastHeight: number,
	ThumbW: number, -- Roblox's thumbstick zone's share of the screen's width and of its height
	ThumbH: number,
}
-- a pair row's button: its words and the key cap it carries on some input (nil: none)
export type Half = { text: string, cap: string? }
-- every text a panel can show: the title, the state words, the widest pilot name, every Half the pair row can hold (LOCK,
-- LOCKED and EXIT, each with each cap it carries), the speed's and height's widest values and their labels
export type Texts = {
	title: string,
	states: { string },
	pilot: string,
	halves: { Half },
	labels: { string },
	values: { string },
}
export type Size = {
	mode: Mode,
	panelW: number, -- the panel, its edge line included
	panelH: number,
	sheetW: number,
	sheetH: number,
	contentW: number,
	half: number, -- a pair row's Half button
}
export type Insets = { left: number, top: number }
export type TouchScreen = { viewH: number, guiW: number, guiH: number, jump: Rect, thumb: Rect }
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

function SkyCarPilotHudLayout.spec(display: KitTable, lift: KitTable, screens: KitTable, player: KitTable): Spec
	local D = display
	return {
		base = SkyCarHudLayout.spec(display, lift),
		LabelHeight = D.LabelHeight,
		KeyPaddingX = D.KeyPaddingX,
		ColumnWidth = screens.ColumnWidth,
		PairWidth = screens.PairWidth,
		PanelWidth = screens.PanelWidth,
		ButtonSize = D.ButtonSize,
		RunGap = player.SprintDiscGap,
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

local function factsHeight(s: Spec): number
	return 2 * s.base.ValueRowHeight + s.base.RowGap
end

function SkyCarPilotHudLayout.sheetHeight(mode: Mode, s: Spec): number
	local b = s.base
	if mode == "Pilot" then
		return 2 * b.PanelPadding + b.ListLineHeight + b.SectionGap + factsHeight(s) + b.SectionGap + b.ButtonHeight
	end
	local header = b.ListLineHeight + b.TightGap + s.LabelHeight
	return 2 * b.PanelPadding + header + b.SectionGap + factsHeight(s)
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
	local frame = 2 * (b.RingWidth + b.PanelPadding)
	-- one width for both modes (the boards: 288 in every state), from every word either can show
	local titleRow = measure(texts.title, px.title) + b.RowGap + widest(texts.states, px.meta, measure)
	local need = math.max(
		math.max(b.Width, s.PanelWidth) - frame,
		titleRow,
		2 * halfNeed(texts, measure, px, s) + b.RowGap,
		widest({ texts.pilot }, px.meta, measure)
	)
	local factsRow = widest(texts.labels, px.meta, measure) + b.RowGap + widest(texts.values, px.value, measure)
	need = math.max(need, factsRow)
	local panelW =
		math.clamp(math.ceil((need + frame) / b.Unit - 1e-9) * b.Unit, math.max(b.Width, s.PanelWidth), b.PaneWidth)
	local sheetH = SkyCarPilotHudLayout.sheetHeight(mode, s)
	local contentW = panelW - frame
	return {
		mode = mode,
		panelW = panelW,
		panelH = sheetH + 2 * b.RingWidth,
		sheetW = panelW - 2 * b.RingWidth,
		sheetH = sheetH,
		contentW = contentW,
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

function SkyCarPilotHudLayout.pillWidth(texts: Texts, measure: Measure, px: Px, s: Spec): number
	local b = s.base
	local state = widest(texts.states, px.meta, measure)
	local fact = widest(texts.labels, px.meta, measure) + b.RowGap + widest(texts.values, px.value, measure)
	-- the state word, a hairline divider, the two facts, SectionGap between parts, ChipPaddingX and the ring each side
	local inner = state + b.Hairline + 2 * fact + 3 * b.SectionGap
	return math.ceil(inner + 2 * (b.SectionGap + b.RingWidth))
end

function SkyCarPilotHudLayout.touch(screen: TouchScreen, pillW: number, toastW: number, s: Spec): TouchPlacement
	local b = s.base
	local k = SkyCarPilotHudLayout.scale(screen.viewH, s)
	local hud = math.clamp(screen.viewH / b.ReferenceHeight, b.MinScale, b.MaxScale)
	local m, bh, gap = b.ScreenMargin * k, b.ButtonHeight * k, b.RowGap * k
	local colW = s.ColumnWidth * k
	local pairW = s.PairWidth * k
	-- the RUN disc's left edge: the jump button's, less the gap and the disc
	local runLeft = screen.jump.x - s.RunGap * screen.jump.w - s.ButtonSize * hud
	local colR = runLeft - gap
	local colL = colR - colW
	local pill: Rect = { x = m, y = m, w = pillW * k, h = bh }
	local boost: Rect = { x = colL, y = screen.guiH - bh, w = colW, h = bh }
	local down: Rect = { x = colL, y = boost.y - gap - bh, w = colW, h = bh }
	local up: Rect = { x = colL, y = down.y - gap - bh, w = colW, h = bh }
	local pairX = screen.guiW - m - (2 * pairW + gap)
	local joined = pairX < pill.x + pill.w + bh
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
	local toastX = math.max(m, (room.left + room.right) / 2 - toastWidth / 2)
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

-- Roblox's thumbstick zone in GUI px, for a screen w x h px whose GUI stands inside `insets`
function SkyCarPilotHudLayout.thumbArea(w: number, h: number, insets: Insets, s: Spec): Rect
	return { x = -insets.left, y = h * (1 - s.ThumbH) - insets.top, w = w * s.ThumbW, h = h * s.ThumbH }
end

function SkyCarPilotHudLayout.bandToast(guiW: number, toastW: number, viewH: number, s: Spec): Rect
	local k = SkyCarPilotHudLayout.scale(viewH, s)
	local w = toastW * k
	return { x = (guiW - w) / 2, y = s.base.ScreenMargin * k, w = w, h = s.PillToastHeight * k }
end

return table.freeze(SkyCarPilotHudLayout)
