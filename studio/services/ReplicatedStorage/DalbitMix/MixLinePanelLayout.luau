--!strict
-- MixLinePanelLayout: where the DJ LINE panel's parts stand, and where the panel stands on the screen, as pure
-- numbers (brief 61 items 159 and 165; docs/detail-notes/61/dj-ui/DjLine.dc.html and PhoneDjLine.dc.html, whose Build notes
-- are the rules). Pure Luau, no Roblox API; requires MixLinePanel (the rows' names) and MixNames (the heading's words). Values are passed in: Kit.Display's
-- spacing and text sizes (Display), Kit.DjLine.Look (Look), and a text measure. Sizes are px at scale 1 (the boards' own),
-- the screen's are screen px.
--   MixLinePanelLayout.isPhone(w, h, look) -> boolean   a phone: the screen's short side is Look.PhoneShortSide or less
--   MixLinePanelLayout.scale(viewH, d) -> number         the panel's scale: viewH over ReferenceHeight within 1..MaxScale (item 129: it
--                                                  never scales under 1, so text stays LabelTextSize and targets TargetHeight)
--   MixLinePanelLayout.panel(rows, d, look, phone, measure) -> Panel   the panel's box and every part's rect at scale 1, from its
--       outer top left (its edge line, RingWidth, inside the box). Inside the edge line and PanelPadding: the header
--       (LabelHeight: the heading DJ LINE at the left, the tag at the right), SectionGap, the line group, then (when the set
--       block has rows) RowGap, a Hairline rule and RowGap, and the set block. In the line group, rows of words stand RowGap
--       apart and SectionGap above a row of buttons; in the set block every row stands RowGap apart. Row heights: a label and
--       value or a line of words Look.ItemHeight, a title Look.TitleHeight, a tally TargetHeight, a button MainButtonHeight
--       when it is the PRIMARY (or the solid spend) and TargetHeight otherwise, stacked buttons RowGap apart, halves RowGap
--       apart side by side (the row as tall as its taller, each centred in it). The width is Look.PanelWidth; on desktop and
--       tablet it grows in whole Units to its widest row (a label, SectionGap and its value; a title and its clock; the
--       heading and the tag; a button's words, its price RowGap after them, PillLargePaddingX each side). On a phone it
--       stays Look.PanelWidth: a value wider than its row moves under its label, right-aligned (Look.StackedGap and an
--       ItemHeight row more), at LabelTextSize when it is wider still.
--   MixLinePanelLayout.place(input, d) -> Rect   the panel's box on the screen: its right edge ButtonGap (at the HUD scale) left of
--       the rail's leftmost column (on a phone, while it is open, the DJ LINE disc's column), its top level with the DJ LINE
--       disc's, moved up only as far as it must to end ScreenMargin (at the HUD scale) over the bottom safe inset and
--       TargetSpacing over each touch control it overlaps across (the jump button, the RUN disc), never above ScreenMargin
--       under the topbar; where it can't fit over a control it moves left to end TargetSpacing short of it instead.
--   MixLinePanelLayout.overlaps(a, b) -> boolean
-- Types: Rect, Display, Look, Part, Panel, PlaceInput. Names: Kind (Heading, Text, Button, Rule), Align.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLinePanelLayout. Tested by studio/player/tests/dj_line_layout.luau and
-- studio/player/tests/dj_panel_clear.luau.
local MixLinePanel = require("./MixLinePanel")
local MixNames = require("./MixNames")

export type Rect = { x: number, y: number, w: number, h: number }
export type Display = {
	Unit: number,
	ReferenceHeight: number,
	MaxScale: number,
	ScreenMargin: number,
	ButtonGap: number,
	PanelPadding: number,
	SectionGap: number,
	RowGap: number,
	ChipPaddingX: number,
	PillLargePaddingX: number,
	Hairline: number,
	RingWidth: number,
	LabelHeight: number,
	TargetHeight: number,
	MainButtonHeight: number,
	TargetSpacing: number,
	LabelTextSize: number,
	ChipTextSize: number,
	MessageTextSize: number,
}
export type Look = {
	PanelWidth: number,
	TitleHeight: number,
	ItemHeight: number,
	StackedGap: number,
	PhoneShortSide: number,
}
-- a drawn part: its row and part (nil for the heading and the rule), its kind, its rect, its text size and its alignment
export type Part = { row: number?, part: number?, kind: string, rect: Rect, size: number, align: string }
export type Panel = { w: number, h: number, parts: { Part } }
export type PlaceInput = {
	viewH: number, -- the screen's height, px
	hud: number, -- the HUD scale (SettingsRules.scale)
	panel: { w: number, h: number }, -- the panel's box at its own scale, screen px
	right: number, -- screen x of the left edge of the rail's leftmost column (or the DJ LINE disc's column), px
	discTop: number, -- screen y of the DJ LINE disc's top, px
	topbar: number, -- the topbar's inset, px
	safeBottom: number, -- the bottom safe inset, px
	controls: { Rect }, -- the touch controls shown (DjLineScreen.rail's), px; none off touch or while hidden
}
export type Measure = (text: string, size: number) -> number

local Kind = table.freeze({ Heading = "Heading", Text = "Text", Button = "Button", Rule = "Rule" })
local Align = table.freeze({ Left = "Left", Right = "Right", Centre = "Centre" })
local Form, Group, Tier = MixLinePanel.Form, MixLinePanel.Group, MixLinePanel.Tier
local PartRole = MixLinePanel.PartRole
local Words = MixNames.Words
local HALF = 0.5

local MixLinePanelLayout = {}
MixLinePanelLayout.Kind = Kind
MixLinePanelLayout.Align = Align

function MixLinePanelLayout.isPhone(w: number, h: number, look: Look): boolean
	return math.min(w, h) <= look.PhoneShortSide
end

function MixLinePanelLayout.scale(viewH: number, d: Display): number
	return math.clamp(viewH / d.ReferenceHeight, 1, d.MaxScale)
end

-- a tier's text size, px
local function sizeOf(tier: string, d: Display): number
	if tier == Tier.Title then
		return d.MessageTextSize
	elseif tier == Tier.Item then
		return d.ChipTextSize
	end
	return d.LabelTextSize
end

-- a button's height: the PRIMARY and the solid spend are the main buttons
local function buttonHeight(part: MixLinePanel.Part, d: Display): number
	return if part.role == PartRole.Primary or part.role == PartRole.SpendMain
		then d.MainButtonHeight
		else d.TargetHeight
end

-- a button's least width: its words, its price RowGap after them, PillLargePaddingX each side
local function buttonWidth(part: MixLinePanel.Part, d: Display, measure: Measure): number
	local w = measure(part.text, d.LabelTextSize)
	if part.price ~= nil then
		w += d.RowGap + measure(part.price, d.LabelTextSize)
	end
	return w + 2 * d.PillLargePaddingX
end

-- the widest a row's content is on one line, px
local function rowWidth(row: MixLinePanel.Row, d: Display, measure: Measure): number
	local parts = row.parts
	if row.form == Form.Wide then
		local widest = 0
		for _, part in parts do
			widest = math.max(widest, buttonWidth(part, d, measure))
		end
		return widest
	elseif row.form == Form.Halves then
		local widest = 0
		for _, part in parts do
			widest = math.max(widest, buttonWidth(part, d, measure))
		end
		return 2 * widest + d.RowGap
	end
	local w = 0
	for i, part in parts do
		w += measure(part.text, sizeOf(part.tier, d)) + (if i > 1 then d.SectionGap else 0)
	end
	return w
end

-- the panel's width at scale 1 with its edge line: Look.PanelWidth, or on desktop and tablet its widest row in whole Units
local function widthOf(rows: { MixLinePanel.Row }, d: Display, look: Look, phone: boolean, measure: Measure): number
	if phone then
		return look.PanelWidth
	end
	local edge = d.RingWidth + d.PanelPadding
	local widest = 0
	for _, row in rows do
		local w = rowWidth(row, d, measure)
		if row.form == Form.Tag then
			w += measure(Words.DjLine, d.LabelTextSize) + d.SectionGap
		end
		widest = math.max(widest, w)
	end
	return math.max(look.PanelWidth, math.ceil((widest + 2 * edge) / d.Unit) * d.Unit)
end

-- the layout under way: the parts, the cursor's y, the inner box's left and width, and the last row's group and form
type Lay = {
	parts: { Part },
	y: number,
	x: number,
	inner: number,
	group: string?,
	form: string?,
	d: Display,
	look: Look,
	phone: boolean,
	measure: Measure,
}

local function add(lay: Lay, row: number?, part: number?, kind: string, rect: Rect, size: number, align: string)
	table.insert(lay.parts, { row = row, part = part, kind = kind, rect = rect, size = size, align = align })
end

local function isButtons(form: string): boolean
	return form == Form.Wide or form == Form.Halves
end

-- the gap above a row: SectionGap after the header and above a line group's buttons that follow words; the rule's RowGaps
-- into the set block; RowGap otherwise
local function gapAbove(lay: Lay, row: MixLinePanel.Row): number
	local d = lay.d
	if lay.group == nil then
		return 0
	elseif lay.group == Group.Head then
		return d.SectionGap
	elseif lay.group ~= row.group then
		add(lay, nil, nil, Kind.Rule, { x = lay.x, y = lay.y + d.RowGap, w = lay.inner, h = d.Hairline }, 0, Align.Left)
		return 2 * d.RowGap + d.Hairline
	elseif row.group == Group.Line and isButtons(row.form) and not isButtons(lay.form :: string) then
		return d.SectionGap
	end
	return d.RowGap
end

-- words at the left and words at the right of one row, h tall; on a phone a right part too wide moves under its label
local function sides(lay: Lay, i: number, row: MixLinePanel.Row, h: number): number
	local d, measure = lay.d, lay.measure
	local left, right = row.parts[1], row.parts[2]
	local leftSize = sizeOf(left.tier, d)
	local leftW = measure(left.text, leftSize)
	add(lay, i, 1, Kind.Text, { x = lay.x, y = lay.y, w = leftW, h = h }, leftSize, Align.Left)
	if right == nil then
		return h
	end
	local size = sizeOf(right.tier, d)
	local w = measure(right.text, size)
	if not lay.phone or leftW + d.SectionGap + w <= lay.inner then
		add(lay, i, 2, Kind.Text, { x = lay.x + lay.inner - w, y = lay.y, w = w, h = h }, size, Align.Right)
		return h
	end
	if w > lay.inner then
		size = d.LabelTextSize
		w = math.min(lay.inner, measure(right.text, size))
	end
	local y = lay.y + h + lay.look.StackedGap
	add(lay, i, 2, Kind.Text, { x = lay.x + lay.inner - w, y = y, w = w, h = h }, size, Align.Right)
	return h + lay.look.StackedGap + h
end

-- full-width buttons stacked RowGap apart
local function wide(lay: Lay, i: number, row: MixLinePanel.Row): number
	local d = lay.d
	local y = 0
	for j, part in row.parts do
		if j > 1 then
			y += d.RowGap
		end
		local h = buttonHeight(part, d)
		add(lay, i, j, Kind.Button, { x = lay.x, y = lay.y + y, w = lay.inner, h = h }, d.LabelTextSize, Align.Centre)
		y += h
	end
	return y
end

-- two buttons in equal halves RowGap apart, each centred in the row's height
local function halves(lay: Lay, i: number, row: MixLinePanel.Row): number
	local d = lay.d
	local h = 0
	for _, part in row.parts do
		h = math.max(h, buttonHeight(part, d))
	end
	local w = (lay.inner - d.RowGap) / 2
	for j, part in row.parts do
		local bh = buttonHeight(part, d)
		local rect = { x = lay.x + (j - 1) * (w + d.RowGap), y = lay.y + (h - bh) * HALF, w = w, h = bh }
		add(lay, i, j, Kind.Button, rect, d.LabelTextSize, Align.Centre)
	end
	return h
end

local function rowHeight(lay: Lay, i: number, row: MixLinePanel.Row): number
	local d, look = lay.d, lay.look
	local form = row.form
	if form == Form.Tag then
		local size = d.LabelTextSize
		local heading = { x = lay.x, y = lay.y, w = lay.measure(Words.DjLine, size), h = d.LabelHeight }
		add(lay, nil, nil, Kind.Heading, heading, size, Align.Left)
		local w = lay.measure(row.parts[1].text, size)
		add(lay, i, 1, Kind.Text, { x = lay.x + lay.inner - w, y = lay.y, w = w, h = d.LabelHeight }, size, Align.Right)
		return d.LabelHeight
	elseif form == Form.Wide then
		return wide(lay, i, row)
	elseif form == Form.Halves then
		return halves(lay, i, row)
	elseif form == Form.Title then
		return sides(lay, i, row, look.TitleHeight)
	elseif form == Form.Tally then
		return sides(lay, i, row, d.TargetHeight)
	end
	return sides(lay, i, row, look.ItemHeight)
end

function MixLinePanelLayout.panel(
	rows: { MixLinePanel.Row },
	d: Display,
	look: Look,
	phone: boolean,
	measure: Measure
): Panel
	local w = widthOf(rows, d, look, phone, measure)
	local edge = d.RingWidth + d.PanelPadding
	local lay: Lay = {
		parts = {},
		y = edge,
		x = edge,
		inner = w - 2 * edge,
		group = nil,
		form = nil,
		d = d,
		look = look,
		phone = phone,
		measure = measure,
	}
	for i, row in rows do
		lay.y += gapAbove(lay, row)
		lay.y += rowHeight(lay, i, row)
		lay.group, lay.form = row.group, row.form
	end
	return { w = w, h = lay.y + edge, parts = lay.parts }
end

function MixLinePanelLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

function MixLinePanelLayout.place(input: PlaceInput, d: Display): Rect
	local w, h = input.panel.w, input.panel.h
	local x = input.right - d.ButtonGap * input.hud - w
	local least = input.topbar + d.ScreenMargin * input.hud
	local floor = input.viewH - input.safeBottom - d.ScreenMargin * input.hud
	for _, control in input.controls do
		local across = x < control.x + control.w and control.x < x + w
		if across then
			local over = control.y - d.TargetSpacing
			if over - h >= least then
				floor = math.min(floor, over)
			else
				x = math.min(x, control.x - d.TargetSpacing - w)
			end
		end
	end
	local y = math.max(least, math.min(input.discTop, floor - h))
	return { x = x, y = y, w = w, h = h }
end

return table.freeze(MixLinePanelLayout)
