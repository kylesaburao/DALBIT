--!strict
-- MixLinePanelLayout: where the DJ LINE panel's parts stand, and where the panel stands on the screen, as pure
-- numbers (brief 61 items 159, 165, 177 and 179; docs/detail-notes/61/dj-ui/DjLine.dc.html and PhoneDjLine.dc.html, whose
-- Build notes are the rules, on the house components of docs/ui-spec/moonlight-hud/components.md). Pure Luau, no Roblox
-- API; requires MixLinePanel (the rows' names) and MixNames (the heading's words). Values are passed in: Kit.Display's
-- spacing and sizes (Display), Kit.DjLine.Look (Look), and a measure of words and MOON Amounts. Sizes are px at scale 1,
-- the screen's are screen px.
-- The panel is an EdgePanel of the components: its plate PaneWidth wide with its RingWidth edge line outside it and
-- PanelPadding inside, so its content is the ActionStack's StackWidth; one height in every state (item 177.2), the
-- tallest the board draws (state 7: the header, two value rows, the line action, the rule, the vote's title and its
-- pair), quiet states keeping the room at the bottom. Inside the padding: the header (TitleHeight: the heading DJ LINE at
-- the left, the tag at the right), SectionGap, the line group, then (when the set block has rows) SectionGap less TightGap,
-- a Hairline rule, SectionGap less TightGap again, and the set block. In the line group rows of words stand RowGap apart
-- and SectionGap above a row of buttons; in the set block every row stands RowGap apart. Row heights: a label and value
-- or a line of words Look.ItemHeight, a set title Look.TitleHeight, a tally ButtonHeight, a row of buttons an ActionStack
-- (Wide: one slot a button, ButtonHeight each RowGap apart; Halves: one Pair slot). A row of words is its parts RowGap
-- apart (an attached part right after the one before); a Pair row is its first part at the left and the rest as one run on
-- the right edge. The width is fixed: a value too wide for its row beside its label steps down to LabelTextSize, and past
-- that takes the whole row at LabelTextSize, right-aligned, its label gone; the height never changes.
--   MixLinePanelLayout.isPhone(w, h, look) -> boolean   a phone: the screen's short side is Look.PhoneShortSide or less
--   MixLinePanelLayout.scale(viewH, d) -> number         the panel's scale: viewH over ReferenceHeight within 1..MaxScale (item
--       129: it never scales under 1, so text stays LabelTextSize and targets ButtonHeight)
--   MixLinePanelLayout.height(d, look) -> number         the plate's one height at scale 1 (without the edge line)
--   MixLinePanelLayout.panel(rows, d, look, measure) -> Panel   the plate's size at scale 1 (w PaneWidth, h the one height,
--       or the rows' own height should they ever pass it) and every part's rect from the plate's top left: Heading, Text,
--       Amount (a part of either kind, at its text size), Stack (a row of buttons: the ActionStack's box and its slots) and
--       Rule.
--   MixLinePanelLayout.box(panel, d) -> { w, h }         the drawn box at scale 1: the plate with its edge line outside
--   MixLinePanelLayout.place(input, d) -> Rect   the drawn box on the screen: its right edge ButtonGap (at the HUD scale)
--       left of the rail's leftmost column (on a phone, while it is open, the DJ LINE disc's column), its top level with the
--       DJ LINE disc's, moved up only as far as it must to end ScreenMargin (at the HUD scale) over the bottom safe inset and
--       TargetSpacing over each touch control it overlaps across (the jump button, the RUN disc), never above ScreenMargin
--       under the topbar; where it can't fit over a control it moves left to end TargetSpacing short of it instead.
--   MixLinePanelLayout.overlaps(a, b) -> boolean
-- Types: Rect, Display, Look, Measure, Part, Panel, PlaceInput. Names: Kind (Heading, Text, Amount, Stack, Rule), Align.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLinePanelLayout. Tested by tests/mix_line_panel_layout.luau and
-- studio/player/tests/dj_panel_clear.luau.
local MixLinePanel = require("./MixLinePanel")
local MixNames = require("./MixNames")

export type Rect = { x: number, y: number, w: number, h: number }
export type Display = {
	ReferenceHeight: number,
	MaxScale: number,
	ScreenMargin: number,
	ButtonGap: number,
	PanelPadding: number,
	SectionGap: number,
	RowGap: number,
	TightGap: number,
	Hairline: number,
	RingWidth: number,
	ButtonHeight: number,
	PaneWidth: number,
	TargetSpacing: number,
	LabelTextSize: number,
	ChipTextSize: number,
	MessageTextSize: number,
}
export type Look = { TitleHeight: number, ItemHeight: number, PhoneShortSide: number }
-- a drawn part: its row and part (nil for the heading and the rule; a Stack's part is its first), its kind, its rect, its
-- text size, its alignment and, for a Stack, its slots
export type Part = {
	row: number?,
	part: number?,
	kind: string,
	rect: Rect,
	size: number,
	align: string,
	slots: number?,
}
export type Panel = { w: number, h: number, parts: { Part } }
export type PlaceInput = {
	viewH: number, -- the screen's height, px
	hud: number, -- the HUD scale (SettingsRules.scale)
	panel: { w: number, h: number }, -- the drawn box at its own scale, screen px
	right: number, -- screen x of the left edge of the rail's leftmost column (or the DJ LINE disc's column), px
	discTop: number, -- screen y of the DJ LINE disc's top, px
	topbar: number, -- the topbar's inset, px
	safeBottom: number, -- the bottom safe inset, px
	controls: { Rect }, -- the touch controls shown (DjLineScreen.rail's), px; none off touch or while hidden
}
-- words at a text size, and a MOON amount's Amount at a text size, px wide
export type Measure = { text: (text: string, size: number) -> number, amount: (moon: number, size: number) -> number }

local Kind = table.freeze({ Heading = "Heading", Text = "Text", Amount = "Amount", Stack = "Stack", Rule = "Rule" })
local Align = table.freeze({ Left = "Left", Right = "Right" })
local Form, Group, Tier, PartKind = MixLinePanel.Form, MixLinePanel.Group, MixLinePanel.Tier, MixLinePanel.PartKind
local Words = MixNames.Words
-- the board's tallest state (7: in the line with a vote running), by its rows' forms and groups and each row's parts:
-- the one height every state keeps
local TALLEST: { { form: string, group: string, parts: number } } = table.freeze({
	{ form = Form.Tag, group = Group.Head, parts = 1 },
	{ form = Form.Pair, group = Group.Line, parts = 2 },
	{ form = Form.Pair, group = Group.Line, parts = 2 },
	{ form = Form.Wide, group = Group.Line, parts = 1 },
	{ form = Form.Title, group = Group.Set, parts = 2 },
	{ form = Form.Halves, group = Group.Set, parts = 2 },
})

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

-- the layout under way: the parts, the cursor's y, the content's left and width, and the last row's group and form
type Lay = {
	parts: { Part },
	y: number,
	x: number,
	inner: number,
	group: string?,
	form: string?,
	d: Display,
	look: Look,
	measure: Measure,
}

local function add(lay: Lay, row: number?, part: number?, kind: string, rect: Rect, size: number, align: string)
	table.insert(
		lay.parts,
		{ row = row, part = part, kind = kind, rect = rect, size = size, align = align, slots = nil }
	)
end

local function isButtons(form: string): boolean
	return form == Form.Wide or form == Form.Halves
end

-- the gap above a row: SectionGap after the header and above a line group's buttons that follow words; the rule with
-- SectionGap less TightGap on each side into the set block; RowGap otherwise
local function gapAbove(lay: Lay, form: string, group: string): number
	local d = lay.d
	if lay.group == nil then
		return 0
	elseif lay.group == Group.Head then
		return d.SectionGap
	elseif lay.group ~= group then
		local around = d.SectionGap - d.TightGap
		add(lay, nil, nil, Kind.Rule, { x = lay.x, y = lay.y + around, w = lay.inner, h = d.Hairline }, 0, Align.Left)
		return 2 * around + d.Hairline
	elseif group == Group.Line and isButtons(form) and not isButtons(lay.form :: string) then
		return d.SectionGap
	end
	return d.RowGap
end

-- a part's width at a text size: its words, or its Amount
local function widthOf(lay: Lay, part: MixLinePanel.Part, size: number): number
	local moon = part.amount
	if part.kind == PartKind.Amount and moon ~= nil then
		return lay.measure.amount(moon, size)
	end
	return lay.measure.text(part.text, size)
end

-- the run of parts from `first` on, at their own sizes or all at `size`: each part's width and size, and the run's width
local function runOf(lay: Lay, row: MixLinePanel.Row, first: number, size: number?): ({ number }, { number }, number)
	local widths, sizes, total = {}, {}, 0
	for j = first, #row.parts do
		local part = row.parts[j]
		local px = if size ~= nil then size else sizeOf(part.tier, lay.d)
		local w = widthOf(lay, part, px)
		if j > first and part.attached ~= true then
			total += lay.d.RowGap
		end
		widths[j], sizes[j] = w, px
		total += w
	end
	return widths, sizes, total
end

-- a run laid from x, left to right
local function layRun(lay: Lay, i: number, row: MixLinePanel.Row, first: number, x: number, h: number, size: number?)
	local widths, sizes = runOf(lay, row, first, size)
	for j = first, #row.parts do
		local part = row.parts[j]
		if j > first and part.attached ~= true then
			x += lay.d.RowGap
		end
		local w = math.min(widths[j], lay.inner)
		local kind = if part.kind == PartKind.Amount then Kind.Amount else Kind.Text
		add(lay, i, j, kind, { x = x, y = lay.y, w = w, h = h }, sizes[j], Align.Left)
		x += w
	end
end

-- a line of words from the left
local function line(lay: Lay, i: number, row: MixLinePanel.Row, h: number): number
	layRun(lay, i, row, 1, lay.x, h, nil)
	return h
end

-- the first part at the left and the rest as one run on the right edge; a run too wide beside it steps down to
-- LabelTextSize, and past that takes the whole row, the first part gone
local function sides(lay: Lay, i: number, row: MixLinePanel.Row, h: number): number
	local d = lay.d
	local left = row.parts[1]
	local leftSize = sizeOf(left.tier, d)
	local leftW = widthOf(lay, left, leftSize)
	if #row.parts < 2 then
		add(lay, i, 1, Kind.Text, { x = lay.x, y = lay.y, w = math.min(leftW, lay.inner), h = h }, leftSize, Align.Left)
		return h
	end
	local _, _, runW = runOf(lay, row, 2, nil)
	local size: number? = nil
	if leftW + d.SectionGap + runW > lay.inner then
		size = d.LabelTextSize
		_, _, runW = runOf(lay, row, 2, size)
	end
	if leftW + d.SectionGap + runW <= lay.inner then
		add(lay, i, 1, Kind.Text, { x = lay.x, y = lay.y, w = leftW, h = h }, leftSize, Align.Left)
	end
	layRun(lay, i, row, 2, lay.x + lay.inner - math.min(runW, lay.inner), h, size)
	return h
end

-- a row of buttons: an ActionStack of `slots` rows, ButtonHeight each, RowGap apart
local function stack(lay: Lay, i: number, slots: number): number
	local d = lay.d
	local h = slots * d.ButtonHeight + (slots - 1) * d.RowGap
	table.insert(lay.parts, {
		row = i,
		part = 1,
		kind = Kind.Stack,
		rect = { x = lay.x, y = lay.y, w = lay.inner, h = h },
		size = d.LabelTextSize,
		align = Align.Left,
		slots = slots,
	})
	return h
end

-- the header: the heading DJ LINE at the left (TITLE), the tag at the right
local function header(lay: Lay, i: number, row: MixLinePanel.Row): number
	local d, h = lay.d, lay.look.TitleHeight
	local size = d.MessageTextSize
	local heading = { x = lay.x, y = lay.y, w = lay.measure.text(Words.DjLine, size), h = h }
	add(lay, nil, nil, Kind.Heading, heading, size, Align.Left)
	local tag = row.parts[1]
	local tagSize = sizeOf(tag.tier, d)
	local w = math.min(lay.measure.text(tag.text, tagSize), lay.inner - heading.w - d.SectionGap)
	add(lay, i, 1, Kind.Text, { x = lay.x + lay.inner - w, y = lay.y, w = w, h = h }, tagSize, Align.Right)
	return h
end

local function rowHeight(lay: Lay, i: number, row: MixLinePanel.Row): number
	local look, form = lay.look, row.form
	if form == Form.Tag then
		return header(lay, i, row)
	elseif form == Form.Wide then
		return stack(lay, i, #row.parts)
	elseif form == Form.Halves then
		return stack(lay, i, 1)
	elseif form == Form.Item then
		return line(lay, i, row, look.ItemHeight)
	elseif form == Form.Title then
		return sides(lay, i, row, look.TitleHeight)
	elseif form == Form.Tally then
		return sides(lay, i, row, lay.d.ButtonHeight)
	end
	return sides(lay, i, row, look.ItemHeight)
end

local function lay(rows: { MixLinePanel.Row }, d: Display, look: Look, measure: Measure): (number, { Part })
	local l: Lay = {
		parts = {},
		y = d.PanelPadding,
		x = d.PanelPadding,
		inner = d.PaneWidth - 2 * d.PanelPadding,
		group = nil,
		form = nil,
		d = d,
		look = look,
		measure = measure,
	}
	for i, row in rows do
		l.y += gapAbove(l, row.form, row.group)
		l.y += rowHeight(l, i, row)
		l.group, l.form = row.group, row.form
	end
	return l.y + d.PanelPadding, l.parts
end

local function noWidth(): number
	return 0
end
local NO_MEASURE: Measure = { text = noWidth, amount = noWidth }

function MixLinePanelLayout.height(d: Display, look: Look): number
	local rows: { MixLinePanel.Row } = {}
	for i, shape in TALLEST do
		local parts: { MixLinePanel.Part } = {}
		for _ = 1, shape.parts do
			table.insert(parts, {
				kind = if isButtons(shape.form) then PartKind.Button else PartKind.Text,
				text = "",
				amount = nil,
				robux = nil,
				attached = nil,
				tier = Tier.Item,
				verb = nil,
				act = nil,
				role = nil,
				enabled = true,
			})
		end
		rows[i] = { id = shape.form, form = shape.form, group = shape.group, parts = parts }
	end
	local h = lay(rows, d, look, NO_MEASURE)
	return h
end

function MixLinePanelLayout.panel(rows: { MixLinePanel.Row }, d: Display, look: Look, measure: Measure): Panel
	local h, parts = lay(rows, d, look, measure)
	return { w = d.PaneWidth, h = math.max(h, MixLinePanelLayout.height(d, look)), parts = parts }
end

function MixLinePanelLayout.box(panel: Panel, d: Display): { w: number, h: number }
	return { w = panel.w + 2 * d.RingWidth, h = panel.h + 2 * d.RingWidth }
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
