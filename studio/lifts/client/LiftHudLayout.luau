--!strict
-- The lift car HUD's layout (LiftHud draws it; brief 36 panel 14, docs/ui-spec/moonlight-hud/docs/panels/14-lift.md):
-- pure Luau, plain numbers, so the offline test (studio/lifts/tests/hud.luau) measures it. Every size is in GUI units:
-- px at Kit.Display.ReferenceHeight, which the HUD's UIScale (scale) turns into screen px.
-- The panel, Kit.Lifts.Hud.Width wide (wider only when the small layout's columns need it) with its edge line included:
-- a glass sheet inset by its edge line's RingWidth (the line drawn outside the sheet fills that inset), so the content
-- stands RingWidth + PanelPadding in from the panel's edge (the spec's 2 px edge and 20 px padding). Top to bottom
-- inside the sheet's PanelPadding: the title row TitleTextSize tall (the current floor, then SectionGap and the arrow's
-- cell, or LOADING in the floor's place); SectionGap, a rule Hairline thick, SectionGap; the floor buttons, ChipHeight
-- tall, RowGap apart, highest first, in FloorColumns columns (SmallColumns in the small layout) filling the content
-- width; SectionGap, a rule, SectionGap; the door discs, ButtonSize across, SectionGap apart, centred.
-- The arrow: LiftGui's triangle ArrowInk of Kit.Lifts.Hud.ArrowSize tall, resting at its cell's centre; while it glides
-- a two-step trail follows it, TrailNear and TrailFar behind it at TrailNearStrength and TrailFarStrength (trail).
-- travelTitle is the live LiftTravel sheet's heading height in device pixels.
-- API:
--   LiftHudLayout.isSmall(usable, s) -> whether a usable height (px under the topbar's inset) takes the small layout
--   LiftHudLayout.scale(viewH, d) -> the HUD's scale for a viewport viewH px tall
--   LiftHudLayout.arrowHeight(s) -> the title arrow's triangle height
--   LiftHudLayout.layout(small, floors, labelW, figureW, s, d) -> Layout
--   LiftHudLayout.slot(l, k, d) -> (x, y, w, h): floor slot k's box in the floors' block (1 the highest)
--   LiftHudLayout.panelSlot(small, screenW, screenH, panelW, panelH, margin, s, minTop?) -> (left, top): the box the
--       lift HUD takes on its Side, in whatever one unit the sizes are in; the sky car HUD (SkyCarHudLayout.place) takes
--       the same slot
--   LiftHudLayout.place(viewH, usable, width, floors, labelW, figureW, s, d) -> Placement
--   LiftHudLayout.trail(dir, s) -> { Step }: the arrow's copies, farthest first, the arrow itself last
--   LiftHudLayout.label(figure, en) -> a floor button's words: its figure and its English name
--   LiftHudLayout.texts(floors, numberOf, enOf, figureOf?) -> (chips, figures): every text the HUD can measure for any
--       list of floors (keys among floors): each floor's chip words (label) and every figure LiftGui.figures can give
--       for one (each floor's figure, figureOf's or its key, and each number from the lowest floor's to the
--       highest's), each once
--   LiftHudLayout.groupTexts(groups, numberOf, enOf, figureOf) -> (chips, figures): texts' for each group of floors (a
--       bank group's keys: LiftWorld's groups), each text once, so a ride's numbers run within its group only
--   LiftHudLayout.widths(keys, numberOf, enOf, chipW, titleW, figureOf?) -> (labelW, figureW, complete): the widest
--       chip words of keys and the widest figure a ride among them shows, from measured widths (chipW: chip words ->
--       px at ChipTextSize; titleW: figure -> px at TitleTextSize); complete is false while any of them is unmeasured
--       (its width counts 0)
-- `s` is a Spec (Kit.Lifts.Hud's values and the Kit.Display values LiftGui.Look lacks, by those names); `d` is
-- LiftGui.Look (Kit.Display's spacing system and arrow).
-- Types: Spec, Layout, Placement, Step.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftHudLayout. Mirror of studio/lifts/client/LiftHudLayout.luau in the
-- project folder.
local LiftGui = require("./LiftGui")

local LiftHudLayout = {}

-- Four stops leave less room for the noninteractive title on a compact
-- sheet. Keep the full button targets and gaps, including the door row.
function LiftHudLayout.travelTitle(
	floors: number,
	compact: boolean,
	m: { Target: number, Figure: number, Gap: number }
): number
	return if compact and floors == 4 then m.Figure + m.Gap else m.Target
end

-- the screen edge the panel stands on (Kit.Lifts.Hud.Side's values)
LiftHudLayout.Side = table.freeze({ Left = "Left", Right = "Right" })

local LABEL_JOIN = " " -- between a floor's number and its English name on its button

export type Spec = {
	-- Kit.Lifts.Hud's
	Width: number,
	ArrowSize: number,
	ArrowInk: number,
	TrailNear: number,
	TrailFar: number,
	TrailNearStrength: number,
	TrailFarStrength: number,
	SmallBelow: number,
	SmallColumns: number,
	FloorColumns: number,
	SmallBottom: number,
	Side: string,
	-- Kit.Display's
	RingWidth: number,
	ButtonSize: number,
	TitleTextSize: number,
	Hairline: number,
}

export type Layout = {
	columns: number, -- the floor buttons' columns
	rows: number, -- their rows
	cellW: number, -- a floor button's width (every one's); its height is ChipHeight
	contentW: number, -- the content's width inside PanelPadding: the title, the rules, the floors, the door row
	panelW: number, -- the panel's size, its edge line included
	panelH: number,
	ring: number, -- the edge line's width: the glass sheet stands this far in from the panel's edge on every side
	sheetW: number, -- the glass sheet's size (the panel less its edge line each side); every y and x below is from the
	sheetH: number, -- sheet's top left, the content PanelPadding in
	titleY: number, -- the title row's top ...
	titleH: number, -- ... and its height
	ruleTopY: number, -- the rule over the floors
	floorsY: number, -- the floors' block's top ...
	floorsH: number, -- ... and its height
	ruleBottomY: number, -- the rule under the floors
	doorsY: number, -- the door discs' top
	disc: number, -- a door disc's diameter
	discX: { number }, -- the door discs' lefts (door open, door close) from the content's left
	arrowX: number, -- the arrow's cell's left from the content's left (the cell is titleH tall)
	arrowW: number, -- the cell's width
	arrowH: number, -- the triangle's height
}

export type Placement = {
	scale: number,
	small: boolean,
	layout: Layout,
	left: number, -- the panel's left and top, GUI units from the usable screen's top left
	top: number,
	screenW: number, -- the usable screen in GUI units
	screenH: number,
}

-- one of the arrow's copies: its offset from the arrow's rest (GUI units, y down) and its strength (1 full ink, 0 none)
export type Step = { offset: number, strength: number }

function LiftHudLayout.isSmall(usable: number, s: Spec): boolean
	return usable > 0 and usable < s.SmallBelow
end

-- its share of ReferenceHeight, within MinScale..MaxScale (the house HUDs' one scale)
function LiftHudLayout.scale(viewH: number, d: LiftGui.Look): number
	return math.clamp(viewH / d.ReferenceHeight, d.MinScale, d.MaxScale)
end

function LiftHudLayout.arrowHeight(s: Spec): number
	return s.ArrowSize * s.ArrowInk
end

-- `w` rounded up to the spacing system's Unit
local function onGrid(w: number, d: LiftGui.Look): number
	return math.ceil(w / d.Unit - 1e-9) * d.Unit
end

-- The panel's layout for `floors` floors in the small or the desktop form: labelW the widest floor button's words at
-- ChipTextSize, figureW the widest figure the title shows at TitleTextSize (both GUI units, measured by the client).
function LiftHudLayout.layout(
	small: boolean,
	floors: number,
	labelW: number,
	figureW: number,
	s: Spec,
	d: LiftGui.Look
): Layout
	local columns = if small then s.SmallColumns else s.FloorColumns
	local rows = math.ceil(floors / columns)
	local pad, gap, section, ring = d.PanelPadding, d.RowGap, d.SectionGap, s.RingWidth
	local needW = onGrid(d.ChipPaddingX + labelW + d.ChipPaddingX, d)
	local contentW = math.max(s.Width - 2 * (ring + pad), columns * needW + (columns - 1) * gap)
	local cellW = (contentW - (columns - 1) * gap) / columns
	local floorsH = rows * d.ChipHeight + (rows - 1) * gap
	local titleH = s.TitleTextSize
	local ruleTopY = pad + titleH + section
	local floorsY = ruleTopY + s.Hairline + section
	local ruleBottomY = floorsY + floorsH + section
	local doorsY = ruleBottomY + s.Hairline + section
	local disc = s.ButtonSize
	local discLeft = (contentW - (2 * disc + section)) / 2
	local arrowH = LiftHudLayout.arrowHeight(s)
	local arrowW = math.max(s.ArrowSize, LiftGui.width(arrowH, d))
	local sheetW, sheetH = contentW + 2 * pad, doorsY + disc + pad
	return {
		columns = columns,
		rows = rows,
		cellW = cellW,
		contentW = contentW,
		panelW = sheetW + 2 * ring,
		panelH = sheetH + 2 * ring,
		ring = ring,
		sheetW = sheetW,
		sheetH = sheetH,
		titleY = pad,
		titleH = titleH,
		ruleTopY = ruleTopY,
		floorsY = floorsY,
		floorsH = floorsH,
		ruleBottomY = ruleBottomY,
		doorsY = doorsY,
		disc = disc,
		discX = { discLeft, discLeft + disc + section },
		arrowX = math.min(figureW + section, contentW - arrowW),
		arrowW = arrowW,
		arrowH = arrowH,
	}
end

-- Slot k's (1 is the highest floor) box in the floors' block, filled row by row: its left and top (GUI units from the
-- block's top left) and its size.
function LiftHudLayout.slot(l: Layout, k: number, d: LiftGui.Look): (number, number, number, number)
	local row, col = (k - 1) // l.columns, (k - 1) % l.columns
	return col * (l.cellW + d.RowGap), row * (d.ChipHeight + d.RowGap), l.cellW, d.ChipHeight
end

-- The slot of a panelW x panelH panel on a screen screenW x screenH (one unit for all, `margin` too): `margin` in from
-- `s`.Side; centred in the height, or in the small layout its bottom SmallBottom of the height up; never nearer the top
-- or the bottom than `margin` (the top wins on a screen too short for both). minTop, when given, is the least top the
-- panel may take before that clamp. Returns its left and top. Used by the lift HUD (place) and the sky car HUD.
function LiftHudLayout.panelSlot(
	small: boolean,
	screenW: number,
	screenH: number,
	panelW: number,
	panelH: number,
	margin: number,
	s: { Side: string, SmallBottom: number },
	minTop: number?
): (number, number)
	local left = if s.Side == LiftHudLayout.Side.Right then screenW - margin - panelW else margin
	local top = if small then screenH * (1 - s.SmallBottom) - panelH else (screenH - panelH) / 2
	if minTop ~= nil then
		top = math.max(top, minTop)
	end
	return left, math.max(margin, math.min(top, screenH - margin - panelH))
end

-- The panel on a screen: viewH the viewport's height (px; the scale), usable and width the ScreenGui's size under the
-- topbar's inset (px). In the panelSlot, ScreenMargin the margin.
function LiftHudLayout.place(
	viewH: number,
	usable: number,
	width: number,
	floors: number,
	labelW: number,
	figureW: number,
	s: Spec,
	d: LiftGui.Look
): Placement
	local k = LiftHudLayout.scale(viewH, d)
	local small = LiftHudLayout.isSmall(usable, s)
	local l = LiftHudLayout.layout(small, floors, labelW, figureW, s, d)
	local screenW, screenH = width / k, usable / k
	local left, top = LiftHudLayout.panelSlot(small, screenW, screenH, l.panelW, l.panelH, d.ScreenMargin, s)
	return { scale = k, small = small, layout = l, left = left, top = top, screenW = screenW, screenH = screenH }
end

-- The arrow pointing dir (1 up, -1 down) and its trail: the far copy, the near copy (behind it, against its
-- direction), then the arrow itself at its rest; drawn in that order, so each nearer one lies over the farther.
function LiftHudLayout.trail(dir: number, s: Spec): { Step }
	local back = if dir < 0 then -1 else 1 -- behind an up arrow is down (y positive)
	return {
		{ offset = back * s.TrailFar, strength = s.TrailFarStrength },
		{ offset = back * s.TrailNear, strength = s.TrailNearStrength },
		{ offset = 0, strength = 1 },
	}
end

function LiftHudLayout.label(figure: string, en: string): string
	if en == "" then
		return figure
	end
	return figure .. LABEL_JOIN .. en
end

-- key's figure by figureOf, the key itself when there is none
local function figureBy(figureOf: ((string) -> string)?, key: string): string
	return if figureOf ~= nil then figureOf(key) else key
end

-- text into out unless seen has it
local function once(out: { string }, seen: { [string]: boolean }, text: string)
	if seen[text] == nil then
		seen[text] = true
		table.insert(out, text)
	end
end

-- one group's texts (floors) into chips and figures, skipping those seen
local function textsInto(
	floors: { string },
	numberOf: (string) -> number,
	enOf: (string) -> string,
	figureOf: ((string) -> string)?,
	into: {
		chips: { string },
		figures: { string },
		chipSeen: { [string]: boolean },
		figureSeen: { [string]: boolean },
	}
)
	local lo, hi = math.huge, -math.huge
	for _, key in floors do
		local figure = figureBy(figureOf, key)
		once(into.chips, into.chipSeen, LiftHudLayout.label(figure, enOf(key)))
		once(into.figures, into.figureSeen, figure)
		local n = numberOf(key)
		lo, hi = math.min(lo, n), math.max(hi, n)
	end
	for n = lo, hi do
		once(into.figures, into.figureSeen, tostring(n))
	end
end

function LiftHudLayout.texts(
	floors: { string },
	numberOf: (string) -> number,
	enOf: (string) -> string,
	figureOf: ((string) -> string)?
): ({ string }, { string })
	return LiftHudLayout.groupTexts({ floors }, numberOf, enOf, figureOf)
end

function LiftHudLayout.groupTexts(
	groups: { { string } },
	numberOf: (string) -> number,
	enOf: (string) -> string,
	figureOf: ((string) -> string)?
): ({ string }, { string })
	local into = { chips = {}, figures = {}, chipSeen = {}, figureSeen = {} }
	for _, floors in groups do
		textsInto(floors, numberOf, enOf, figureOf, into)
	end
	return into.chips, into.figures
end

function LiftHudLayout.widths(
	keys: { string },
	numberOf: (string) -> number,
	enOf: (string) -> string,
	chipW: { [string]: number },
	titleW: { [string]: number },
	figureOf: ((string) -> string)?
): (number, number, boolean)
	local labelW, figureW, complete = 0, 0, true
	for _, key in keys do
		local width = chipW[LiftHudLayout.label(figureBy(figureOf, key), enOf(key))]
		if width ~= nil then
			labelW = math.max(labelW, width)
		else
			complete = false
		end
	end
	for _, figure in LiftGui.figures(keys, numberOf, figureOf) do
		local width = titleW[figure]
		if width ~= nil then
			figureW = math.max(figureW, width)
		else
			complete = false
		end
	end
	return labelW, figureW, complete
end

return table.freeze(LiftHudLayout)
