--!strict
-- The sky car panel's size and place (brief 68 items 65 and 73; docs/ui-spec/sky-car-hud/ Main rules R5, R7 and R8,
-- Metrics sections 1 and 2): pure Luau on plain numbers, no Roblox API, so the offline test measures it over the screen
-- matrix. Every size is px at Kit.Display.ReferenceHeight unless named screen px; a text's width comes from the
-- caller's `measure` (the HUD face's box: HudTypeRules.box of HudFontMetrics.width), never a typed width.
-- The panel is a Slot Pane (HudPane, the lift slot): its glass sheet with its edge line (RingWidth, drawn outside the
-- sheet) and PanelPadding inside. Top to bottom inside the padding: a ride's header (the title's ListLineHeight line,
-- TightGap, the status row ValueRowHeight tall) or the pick view's (the title's line alone); SectionGap, the Rule
-- (Hairline), SectionGap; the stack (ButtonHeight Buttons, RowGap apart). One height for a ride: its tallest view's.
--   SkyCarHudLayout.spec(display, lift) -> Spec   the Spec read by name from Kit.Display and Kit.Lifts.Hud
--   SkyCarHudLayout.size(texts, picks, measure, px, s) -> Size
--       texts: every text the ride's panel can show (Texts: the titles, the status words, the clocks the slot reserves
--       for, the action words); picks: the most bays its pick view lists (0: no pick view). The status row's two fixed
--       slots: the label's as wide as the widest status word (META), the clock's as wide as the widest clock (VALUE),
--       RowGap or more apart (R5). The width (R7): Kit.Lifts.Hud.Width with its edge line, wider where the ride's widest
--       content needs it (the title at TITLE; the status slots and RowGap; an action's words, RowGap and the KeyCap,
--       with ChipPaddingX each side, the key cap always reserved so no input changes it), rounded up to the Unit and
--       never past PaneWidth; fixed for the ride, so no state changes it.
--   SkyCarHudLayout.header(ride, s) -> px   a view's header: a ride's (the title's line, TightGap, the status row) or the
--       pick view's (the title's line)
--   SkyCarHudLayout.stack(rows, s) -> px    a view's stack: `rows` Buttons RowGap apart
--   SkyCarHudLayout.actionText(text, fallback, contentW, measure, px, s) -> string   an action's words: `text` where it
--       fits the content width with its key cap and padding, else `fallback` (the house word RIDE for a RIDE TO, R7)
--   SkyCarHudLayout.rowWords(contentW, s) -> px   the width a pick row's words may take: the content width less the
--       face's ring and ChipPaddingX each side (a pick row has no key cap). A bay name wider than it is cut to whole
--       characters before the ellipsis (HudTypeRules.cut at ACTION, the boards' Metrics section 2: no tier below it)
--   SkyCarHudLayout.isSmall(guiH, s) -> boolean   the lift HUD's small layout (Kit.Lifts.Hud.SmallBelow: a phone)
--   SkyCarHudLayout.place(screen, panelW, panelH, s, slot) -> Placement   the panel in the lift HUD's slot (R8, item 65;
--       `slot` is LiftHudLayout.panelSlot, passed in so this module stays loadable offline: the lift HUD's own code): it
--       lays out at max(PanelMinScale, the HUD scale); ScreenMargin in from the GUI's Side edge; centred in the usable
--       height, or in the small layout its bottom SmallBottom of the usable height up; on a desktop (not touch) at least
--       ScreenMargin under the chat's box (screen.chatBottom, read whether chat is open or not, so the panel never
--       moves in a ride); never nearer the GUI's top or bottom than ScreenMargin, the top winning on a screen too short
--       for all three. Its box includes the edge line; the sheet stands RingWidth in from it.
-- `s` is a Spec: Kit.Display's values and Kit.Lifts.Hud's (Width, SmallBelow, SmallBottom, Side), by those names. The
-- GUI is a ScreenGui inside the safe area and under the topbar's inset: every Placement is GUI px from its top left.
-- Types: Spec, Slot, Px, Measure, Texts, Size, Screen, Placement.
-- Test: tests/skycar_hud_layout.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarHudLayout. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudLayout.luau.

-- LiftHudLayout.panelSlot: (small, screenW, screenH, panelW, panelH, margin, s, minTop?) -> (left, top)
export type Slot = (
	boolean,
	number,
	number,
	number,
	number,
	number,
	{ Side: string, SmallBottom: number },
	number?
) -> (number, number)

export type Spec = {
	-- Kit.Display's
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	PanelMinScale: number,
	Unit: number,
	ScreenMargin: number,
	RingWidth: number,
	PanelPadding: number,
	SectionGap: number,
	RowGap: number,
	TightGap: number,
	Hairline: number,
	ButtonHeight: number,
	ChipPaddingX: number,
	KeyCapSize: number,
	ListLineHeight: number,
	ValueRowHeight: number,
	PaneWidth: number,
	-- Kit.Lifts.Hud's
	Width: number,
	SmallBelow: number,
	SmallBottom: number,
	Side: string,
}
-- the tiers' text sizes, px: the title (TITLE), the label (META), the clock (VALUE) and an action's words (ACTION)
export type Px = { title: number, meta: number, value: number, action: number }
-- a text's box width at a text size, px
export type Measure = (text: string, px: number) -> number
export type Texts = { titles: { string }, status: { string }, clocks: { string }, actions: { string } }
export type Size = {
	panelW: number, -- the panel, its edge line included
	panelH: number,
	sheetW: number, -- the Pane's glass sheet: the panel less its edge line each side
	sheetH: number,
	contentW: number, -- inside the padding
	labelW: number, -- the status row's label slot ...
	clockW: number, -- ... and its clock slot, at the row's right end
	header: number, -- the tallest view's header and stack (each view draws its own, the spare room at the bottom)
	stack: number,
}
-- the GUI the panel stands in: the viewport's height (the HUD scale), the GUI's size, whether the screen is touch first,
-- and the chat's box's bottom in GUI px (nil: none to clear)
export type Screen = { viewH: number, guiW: number, guiH: number, touch: boolean, chatBottom: number? }
-- the panel's box, GUI px, its edge line included, and the scale it lays out at
export type Placement = { scale: number, small: boolean, x: number, y: number, w: number, h: number }

local SkyCarHudLayout = {}

-- Kit tables, read by name
type KitTable = { [string]: any }

function SkyCarHudLayout.spec(display: KitTable, lift: KitTable): Spec
	local D = display
	return {
		ReferenceHeight = D.ReferenceHeight,
		MinScale = D.MinScale,
		MaxScale = D.MaxScale,
		PanelMinScale = D.PanelMinScale,
		Unit = D.Unit,
		ScreenMargin = D.ScreenMargin,
		RingWidth = D.RingWidth,
		PanelPadding = D.PanelPadding,
		SectionGap = D.SectionGap,
		RowGap = D.RowGap,
		TightGap = D.TightGap,
		Hairline = D.Hairline,
		ButtonHeight = D.ButtonHeight,
		ChipPaddingX = D.ChipPaddingX,
		KeyCapSize = D.KeyCapSize,
		ListLineHeight = D.ListLineHeight,
		ValueRowHeight = D.ValueRowHeight,
		PaneWidth = D.PaneWidth,
		Width = lift.Width,
		SmallBelow = lift.SmallBelow,
		SmallBottom = lift.SmallBottom,
		Side = lift.Side,
	}
end

local function widest(texts: { string }, px: number, measure: Measure): number
	local w = 0
	for _, text in texts do
		w = math.max(w, measure(text, px))
	end
	return w
end

-- an action's need: its words, RowGap and the key cap, ChipPaddingX each side
local function actionNeed(wordsW: number, s: Spec): number
	return wordsW + s.RowGap + s.KeyCapSize + 2 * s.ChipPaddingX
end

local function onGrid(w: number, s: Spec): number
	return math.ceil(w / s.Unit - 1e-9) * s.Unit
end

-- the edge line and the padding, each side
local function frame(s: Spec): number
	return 2 * (s.RingWidth + s.PanelPadding)
end

function SkyCarHudLayout.size(texts: Texts, picks: number, measure: Measure, px: Px, s: Spec): Size
	local labelW = widest(texts.status, px.meta, measure)
	local clockW = widest(texts.clocks, px.value, measure)
	local need = math.max(
		s.Width - frame(s),
		widest(texts.titles, px.title, measure),
		labelW + s.RowGap + clockW,
		actionNeed(widest(texts.actions, px.action, measure), s)
	)
	local panelW = math.clamp(onGrid(need + frame(s), s), s.Width, s.PaneWidth)
	local header, stack = SkyCarHudLayout.header(true, s), SkyCarHudLayout.stack(1, s)
	if picks > 0 then
		-- the taller view sets the one height
		local pickHeader, pickStack = SkyCarHudLayout.header(false, s), SkyCarHudLayout.stack(picks, s)
		if pickHeader + pickStack > header + stack then
			header, stack = pickHeader, pickStack
		end
	end
	local sheetH = 2 * s.PanelPadding + header + 2 * s.SectionGap + s.Hairline + stack
	return {
		panelW = panelW,
		panelH = sheetH + 2 * s.RingWidth,
		sheetW = panelW - 2 * s.RingWidth,
		sheetH = sheetH,
		contentW = panelW - frame(s),
		labelW = labelW,
		clockW = clockW,
		header = header,
		stack = stack,
	}
end

function SkyCarHudLayout.header(ride: boolean, s: Spec): number
	return if ride then s.ListLineHeight + s.TightGap + s.ValueRowHeight else s.ListLineHeight
end

function SkyCarHudLayout.stack(rows: number, s: Spec): number
	return rows * s.ButtonHeight + math.max(rows - 1, 0) * s.RowGap
end

function SkyCarHudLayout.actionText(
	text: string,
	fallback: string?,
	contentW: number,
	measure: Measure,
	px: Px,
	s: Spec
): string
	if fallback == nil or actionNeed(measure(text, px.action), s) <= contentW then
		return text
	end
	return fallback
end

function SkyCarHudLayout.rowWords(contentW: number, s: Spec): number
	return contentW - 2 * (s.RingWidth + s.ChipPaddingX)
end

function SkyCarHudLayout.isSmall(guiH: number, s: Spec): boolean
	return guiH > 0 and guiH < s.SmallBelow
end

function SkyCarHudLayout.place(screen: Screen, panelW: number, panelH: number, s: Spec, slot: Slot): Placement
	local hud = math.clamp(screen.viewH / s.ReferenceHeight, s.MinScale, s.MaxScale)
	local k = math.max(s.PanelMinScale, hud)
	local w, h, m = panelW * k, panelH * k, s.ScreenMargin * k
	local usable = screen.guiH
	local small = SkyCarHudLayout.isSmall(usable, s)
	local chat = screen.chatBottom
	local clearChat = if not screen.touch and chat ~= nil then chat + m else nil
	local left, top = slot(small, screen.guiW, usable, w, h, m, s, clearChat)
	return { scale = k, small = small, x = left, y = top, w = w, h = h }
end

return table.freeze(SkyCarHudLayout)
