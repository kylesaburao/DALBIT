--!strict
-- MixPanelLayout: where every element of the hall player DJ panel sits, as pure numbers (brief 61 items 89 to 93 and 114
-- to 118; the approved boards in docs/detail-notes/61/dj-ui/). No Roblox API; requires MixConfig, MixNames,
-- MixPanelConfig and MixPanelNames. A thin client script reads the result and places the GUI.
--   MixPanelLayout.compute(input): Result
--     input    viewport (px), kind (InputKind: mouse, touch, gamepad), display (the Kit.Display values it reads), open,
--              tab (Tab: which tab shows in the tabs mode), moreOpen (the MORE menu is open)
--     result   mode (Mode: full, scaled, tabs), scale, panel (the panel's rect in viewport px), elements (name to Entry:
--              rect in viewport px, kind, interactive, parent, text and textSize in px, cells for a meter), order
--              (names, parents first), colors (the DJ waveforms'), tab (tabs mode only); a closed panel has no elements
--   Modes:    tabs when the screen is under MixConfig.Input.TabsBelowWidth wide or MixPanelConfig.Design.TabsBelowHeight
--             tall, or on touch when the panel would have to scale below 1 (a touch target would shrink under
--             MixConfig.Input.TouchTarget); otherwise the full panel at its design width, scaled to the screen: full at
--             a scale of 1 or more, scaled under it. Tabs lay out in real px at scale 1, one tab at a time, with both PLAY
--             buttons and the crossfader pinned along the bottom of every tab.
--   Units:    the layout is drawn at scale 1 and scaled once at the end. Text is Kit.Display.LabelTextSize at scale 1
--             (12 px or more), so a text row is never shorter than its text; a screen under the full panel's design width
--             shows it at scale times that size. Spacing and row heights are Kit.Display's; a touch target is at least
--             MixConfig.Input.TouchTarget at scale 1 (rows are that tall in tabs and on touch).
--   Names:    MixPanelNames (elements, parts, words, focus graph). Hot cue pads: MixPanelConfig.Count.HotCuePads.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelLayout. Tested by tests/mix_panel_layout.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Tab, Mode, InputKind, Kind = MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind, MixPanelNames.Kind
local Text = MixPanelNames.Text
local Deck = MixNames.Deck
local MODULE = "MixPanelLayout"
local KNOB_ROWS = 2 -- a tall strip's knob grid is two rows
local TEXT_ROWS = 4 -- a deck screen's text rows: name, track, BPM and tempo, time

export type Rect = { x: number, y: number, w: number, h: number }
export type Rgb = { r: number, g: number, b: number }
export type Display = {
	Unit: number,
	ScreenMargin: number,
	PanelPadding: number,
	SectionGap: number,
	RowGap: number,
	ChipHeight: number,
	ChipPaddingX: number,
	TrackPadding: number,
	LabelTextSize: number,
	TextAdvanceEstimate: number,
	MaxScale: number,
	Led: Color3,
}
export type Input = {
	viewport: { w: number, h: number },
	kind: string,
	display: Display,
	open: boolean,
	tab: string,
	moreOpen: boolean,
}
export type Entry = {
	rect: Rect,
	kind: string,
	interactive: boolean,
	parent: string?,
	text: string?,
	textSize: number?,
	cells: number?,
}
export type Colors = { Low: Rgb, Mid: Rgb, High: Color3 }
export type Result = {
	open: boolean,
	mode: string,
	scale: number,
	tab: string?,
	panel: Rect,
	elements: { [string]: Entry },
	order: { string },
	colors: Colors,
}

type Metrics = {
	unit: number,
	rowH: number,
	textRowH: number,
	knob: number,
	gap: number,
	section: number,
	pad: number,
	chipPad: number,
	trackPad: number,
	textSize: number,
	advance: number,
	fine: boolean,
}
type Ctx = { m: Metrics, entries: { [string]: Entry }, order: { string } }
type Extra = { parent: string?, text: string?, cells: number? }

local INTERACTIVE = table.freeze({
	[Kind.Button] = true,
	[Kind.Knob] = true,
	[Kind.Fader] = true,
	[Kind.Jog] = true,
})

local function textWidth(m: Metrics, text: string): number
	return math.ceil(#text * m.textSize * m.advance)
end

local function newMetrics(display: Display, touchRows: boolean, fine: boolean): Metrics
	local touch = MixConfig.Input.TouchTarget
	local rowH = display.ChipHeight
	if touchRows then
		rowH = math.max(rowH, touch)
	end
	return {
		unit = display.Unit,
		rowH = rowH,
		textRowH = display.LabelTextSize + 2 * display.Unit,
		knob = touch,
		gap = display.RowGap,
		section = display.SectionGap,
		pad = display.PanelPadding,
		chipPad = display.ChipPaddingX,
		trackPad = display.TrackPadding,
		textSize = display.LabelTextSize,
		advance = display.TextAdvanceEstimate,
		fine = fine,
	}
end

local function newCtx(display: Display, touchRows: boolean, fine: boolean): Ctx
	return { m = newMetrics(display, touchRows, fine), entries = {}, order = {} }
end

local function put(ctx: Ctx, name: string, kind: string, x: number, y: number, w: number, h: number, extra: Extra?)
	local parent: string? = Element.Panel
	local text: string? = nil
	local cells: number? = nil
	if extra ~= nil then
		if extra.parent ~= nil then
			parent = extra.parent
		end
		text = extra.text
		cells = extra.cells
	end
	if name == Element.Panel then
		parent = nil
	end
	ctx.entries[name] = {
		rect = { x = x, y = y, w = w, h = h },
		kind = kind,
		interactive = INTERACTIVE[kind] == true,
		parent = parent,
		text = text,
		textSize = if text ~= nil then ctx.m.textSize else nil,
		cells = cells,
	}
	table.insert(ctx.order, name)
end

-- A button's narrowest width: its word with a unit of room each side, never under a row's height.
local function buttonMin(m: Metrics, text: string): number
	return math.max(textWidth(m, text) + 2 * m.unit, m.rowH)
end

-- A header button: its word with the chip's own side padding.
local function chipWidth(m: Metrics, text: string): number
	return math.max(textWidth(m, text) + 2 * m.chipPad, m.rowH)
end

local function partText(part: string): string
	local word = Text[part]
	if word ~= nil then
		return word
	end
	return string.rep("0", #tostring(MixPanelConfig.Count.HotCuePads))
end

-- The rows a group wraps into: indices per row, filled left to right while the narrowest widths and gaps fit.
local function packRows(mins: { number }, width: number, gap: number): { { number } }
	local rows: { { number } } = {}
	local row: { number } = {}
	local used = 0
	for index, min in mins do
		local after = used + min + (if #row > 0 then gap else 0)
		if #row > 0 and after > width then
			table.insert(rows, row)
			row, after = {}, min
		end
		table.insert(row, index)
		used = after
	end
	if #row > 0 then
		table.insert(rows, row)
	end
	return rows
end

local function groupParts(group: { string }, showPlay: boolean): { string }
	local parts: { string } = {}
	for _, part in group do
		if showPlay or part ~= DeckPart.Play then
			table.insert(parts, part)
		end
	end
	return parts
end

local function groupMins(m: Metrics, parts: { string }): { number }
	local mins: { number } = {}
	for _, part in parts do
		table.insert(mins, buttonMin(m, partText(part)))
	end
	return mins
end

local function sum(values: { number }, gap: number): number
	local total = 0
	for _, value in values do
		total += value
	end
	return total + gap * math.max(#values - 1, 0)
end

-- Places one group's buttons in as many rows as it needs, each row's spare width shared out evenly; returns the y after it.
local function addGroup(ctx: Ctx, id: string, parts: { string }, x: number, y: number, w: number): number
	local m = ctx.m
	local mins = groupMins(m, parts)
	local cursor = y
	for _, row in packRows(mins, w, m.gap) do
		local rowMins: { number } = {}
		for _, index in row do
			table.insert(rowMins, mins[index])
		end
		local extra = (w - sum(rowMins, m.gap)) / #row
		local px = x
		for position, index in row do
			local width = rowMins[position] + extra
			local part = parts[index]
			put(ctx, MixPanelNames.deck(id, part), Kind.Button, px, cursor, width, m.rowH, { text = partText(part) })
			px += width + m.gap
		end
		cursor += m.rowH + m.gap
	end
	return cursor
end

local function controlsMinWidth(ctx: Ctx, showPlay: boolean): number
	local widest = 0
	for _, group in MixPanelNames.DeckGroups do
		widest = math.max(widest, sum(groupMins(ctx.m, groupParts(group, showPlay)), ctx.m.gap))
	end
	return ctx.m.knob + ctx.m.gap + widest
end

local function addTempo(ctx: Ctx, id: string, x: number, y: number, h: number)
	local m = ctx.m
	local trackY, trackH = y, h
	if m.fine then
		local step = m.knob + m.gap
		put(ctx, MixPanelNames.deck(id, DeckPart.TempoFineDown), Kind.Button, x, y, m.knob, m.knob)
		put(ctx, MixPanelNames.deck(id, DeckPart.TempoFineUp), Kind.Button, x, y + h - m.knob, m.knob, m.knob)
		trackY, trackH = y + step, h - 2 * step
	end
	put(ctx, MixPanelNames.deck(id, DeckPart.TempoFader), Kind.Fader, x, trackY, m.knob, trackH)
end

-- A deck's buttons and tempo fader from (x, y), w wide; returns the height used.
local function addControls(ctx: Ctx, id: string, x: number, y: number, w: number, showPlay: boolean): number
	local m = ctx.m
	local flowX, flowW = x + m.knob + m.gap, w - m.knob - m.gap
	local cursor = y
	for _, group in MixPanelNames.DeckGroups do
		cursor = addGroup(ctx, id, groupParts(group, showPlay), flowX, cursor, flowW)
	end
	local h = cursor - m.gap - y
	addTempo(ctx, id, x, y, h)
	return h
end

local function textBlockHeight(m: Metrics): number
	return TEXT_ROWS * m.textRowH + (TEXT_ROWS - 1) * m.unit
end

local function screenHeight(m: Metrics): number
	local units = MixPanelConfig.Units
	return m.gap + textBlockHeight(m) + m.unit + units.Waveform * m.unit + m.unit + units.Overview * m.unit + m.gap
end

-- A deck's screen from (x, y), w wide: four text rows and the jog above the waveform and the overview.
local function addScreen(ctx: Ctx, id: string, x: number, y: number, w: number)
	local m, units = ctx.m, MixPanelConfig.Units
	local inner = w - 2 * m.gap
	local ix, iy = x + m.gap, y + m.gap
	local nameW = textWidth(m, Text[DeckPart.NameRow])
	local jog = math.min(textBlockHeight(m), inner - nameW - m.gap)
	local parent = MixPanelNames.deck(id, DeckPart.Screen)
	local function row(part: string, index: number, width: number, rx: number)
		put(ctx, MixPanelNames.deck(id, part), Kind.Text, rx, iy + index * (m.textRowH + m.unit), width, m.textRowH, {
			parent = parent,
			text = Text[part],
		})
	end
	put(ctx, parent, Kind.Container, x, y, w, screenHeight(m))
	row(DeckPart.NameRow, 0, nameW, ix)
	put(ctx, MixPanelNames.deck(id, DeckPart.TrackRow), Kind.Text, ix, iy + (m.textRowH + m.unit), nameW, m.textRowH, {
		parent = parent,
	})
	local bpmW = textWidth(m, Text[DeckPart.Bpm])
	row(DeckPart.Bpm, 2, bpmW, ix)
	row(DeckPart.Tempo, 2, textWidth(m, Text[DeckPart.Tempo]), ix + bpmW + m.gap)
	row(DeckPart.Time, 3, nameW, ix)
	put(ctx, MixPanelNames.deck(id, DeckPart.Jog), Kind.Jog, ix + inner - jog, iy, jog, jog, { parent = parent })
	local waveY = iy + textBlockHeight(m) + m.unit
	local waveH = units.Waveform * m.unit
	put(ctx, MixPanelNames.deck(id, DeckPart.Waveform), Kind.Graphic, ix, waveY, inner, waveH, { parent = parent })
	local overY = waveY + waveH + m.unit
	put(ctx, MixPanelNames.deck(id, DeckPart.Overview), Kind.Graphic, ix, overY, inner, units.Overview * m.unit, {
		parent = parent,
	})
end

local function addDeck(ctx: Ctx, id: string, x: number, y: number, w: number, showPlay: boolean, side: boolean): number
	local m = ctx.m
	local screenH = screenHeight(m)
	if side then
		local controlsW = controlsMinWidth(ctx, showPlay)
		addScreen(ctx, id, x, y, w - m.gap - controlsW)
		local h = addControls(ctx, id, x + w - controlsW, y, controlsW, showPlay)
		return math.max(h, screenH)
	end
	addScreen(ctx, id, x, y, w)
	return screenH + m.gap + addControls(ctx, id, x, y + screenH + m.gap, w, showPlay)
end

-- A deck's whole width when its screen and controls sit side by side: the screen's narrowest (its words and the jog's
-- smallest) beside the controls' narrowest.
local function sideWidth(ctx: Ctx, showPlay: boolean): number
	local m = ctx.m
	local screenMin = 2 * m.gap + textWidth(m, Text[DeckPart.NameRow]) + m.gap + m.knob
	return screenMin + m.gap + controlsMinWidth(ctx, showPlay)
end

local function knobCellW(m: Metrics): number
	local widest = m.knob
	for _, part in MixPanelNames.KnobOrder do
		widest = math.max(widest, textWidth(m, Text[part]))
	end
	return widest
end

local function knobCellH(m: Metrics): number
	return m.knob + m.textRowH
end

local function meterThickness(m: Metrics): number
	return MixPanelConfig.Units.Meter * m.unit
end

local function knobsWidth(m: Metrics): number
	local cols = MixPanelConfig.Count.KnobColumns
	return cols * knobCellW(m) + (cols - 1) * m.unit
end

local function tallStripWidth(m: Metrics): number
	return knobsWidth(m) + m.gap + meterThickness(m) + m.gap + m.knob
end

local function knobsHeight(m: Metrics): number
	return KNOB_ROWS * knobCellH(m) + (KNOB_ROWS - 1) * m.unit
end

local function addKnob(ctx: Ctx, id: string, part: string, x: number, y: number, w: number)
	put(ctx, MixPanelNames.channel(id, part), Kind.Knob, x, y, w, knobCellH(ctx.m), { text = Text[part] })
end

-- A channel strip standing tall: the knobs in a grid, then the meter and the fader, the fader on the side by the other
-- strip (mirrored for deck B).
local function addTallStrip(ctx: Ctx, id: string, x: number, y: number, h: number)
	local m = ctx.m
	local cols, cw = MixPanelConfig.Count.KnobColumns, knobCellW(m)
	local mirrored = id == Deck.B
	local knobsW = knobsWidth(m)
	local knobsX = if mirrored then x + tallStripWidth(m) - knobsW else x
	for index, part in MixPanelNames.KnobOrder do
		local col, rowIndex = (index - 1) % cols, (index - 1) // cols
		addKnob(ctx, id, part, knobsX + col * (cw + m.unit), y + rowIndex * (knobCellH(m) + m.unit), cw)
	end
	local meterW = meterThickness(m)
	local meterX = x + knobsW + m.gap
	local faderX = meterX + meterW + m.gap
	if mirrored then
		faderX, meterX = x, x + m.knob + m.gap
	end
	put(ctx, MixPanelNames.channel(id, ChannelPart.Meter), Kind.Meter, meterX, y, meterW, h, {
		cells = MixPanelConfig.Count.MeterCells,
	})
	put(ctx, MixPanelNames.channel(id, ChannelPart.Fader), Kind.Fader, faderX, y, m.knob, h)
end

local function wideStripHeight(m: Metrics): number
	return knobCellH(m) + m.unit + meterThickness(m) + m.unit + m.knob
end

-- A channel strip lying wide (a narrow tab): the knobs in one row, the meter and the fader as bars under them.
local function addWideStrip(ctx: Ctx, id: string, x: number, y: number, w: number)
	local m = ctx.m
	local count, cw = #MixPanelNames.KnobOrder, knobCellW(m)
	local step = (w - count * cw) / (count - 1) + cw
	for index, part in MixPanelNames.KnobOrder do
		addKnob(ctx, id, part, x + (index - 1) * step, y, cw)
	end
	local meterY = y + knobCellH(m) + m.unit
	put(ctx, MixPanelNames.channel(id, ChannelPart.Meter), Kind.Meter, x, meterY, w, meterThickness(m), {
		cells = MixPanelConfig.Count.MeterCells,
	})
	put(
		ctx,
		MixPanelNames.channel(id, ChannelPart.Fader),
		Kind.Fader,
		x,
		meterY + meterThickness(m) + m.unit,
		w,
		m.knob
	)
end

local function phaseHeight(m: Metrics): number
	return MixPanelConfig.Units.Phase * m.unit
end

local function addPhase(ctx: Ctx, x: number, y: number, w: number)
	put(ctx, Element.PhaseMeter, Kind.Graphic, x, y, w, phaseHeight(ctx.m))
end

local function addHeadphoneLevel(ctx: Ctx, x: number, y: number, w: number)
	put(ctx, Element.HeadphoneLevel, Kind.Knob, x, y, w, ctx.m.knob, { text = Text[Element.HeadphoneLevel] })
end

local function headphoneLevelWidth(m: Metrics): number
	return textWidth(m, Text[Element.HeadphoneLevel]) + m.gap + m.knob
end

local function addHype(ctx: Ctx, x: number, y: number, w: number)
	put(ctx, Element.Hype, Kind.Button, x, y, w, ctx.m.rowH, { text = Text[Element.Hype] })
end

local function addCrossfader(ctx: Ctx, x: number, y: number, w: number)
	put(ctx, Element.Crossfader, Kind.Fader, x, y, w, ctx.m.rowH)
end

-- The full panel's mixer column: both strips side by side, the phase meter and the crossfader under them.
local function addMixerColumn(ctx: Ctx, x: number, y: number, h: number)
	local m = ctx.m
	local stripW = tallStripWidth(m)
	local belowH = phaseHeight(m) + m.gap + m.rowH + m.gap
	local stripH = h - 2 * m.gap - belowH
	local sx, sy = x + m.gap, y + m.gap
	addTallStrip(ctx, Deck.A, sx, sy, stripH)
	addTallStrip(ctx, Deck.B, sx + stripW + m.gap, sy, stripH)
	addPhase(ctx, sx, sy + stripH + m.gap, 2 * stripW + m.gap)
	addCrossfader(ctx, sx, sy + stripH + m.gap + phaseHeight(m) + m.gap, 2 * stripW + m.gap)
end

-- The MORE menu opens below the MORE button, right-aligned with it, over whatever is under it.
local function addMoreMenu(ctx: Ctx)
	local m = ctx.m
	local more = ctx.entries[Element.More].rect
	local itemW = math.max(chipWidth(m, Text[Element.MoreInvite]), chipWidth(m, Text[Element.MoreLeave]))
	local w, h = itemW + 2 * m.gap, 2 * m.rowH + 3 * m.gap
	local x, y = more.x + more.w - w, more.y + more.h + m.unit
	put(ctx, Element.MoreMenu, Kind.Overlay, x, y, w, h)
	put(ctx, Element.MoreInvite, Kind.Button, x + m.gap, y + m.gap, itemW, m.rowH, {
		parent = Element.MoreMenu,
		text = Text[Element.MoreInvite],
	})
	put(ctx, Element.MoreLeave, Kind.Button, x + m.gap, y + 2 * m.gap + m.rowH, itemW, m.rowH, {
		parent = Element.MoreMenu,
		text = Text[Element.MoreLeave],
	})
end

local function addMoreButton(ctx: Ctx, right: number, y: number, headerH: number)
	local m = ctx.m
	local w = chipWidth(m, Text[Element.More])
	put(ctx, Element.More, Kind.Button, right - w, y + (headerH - m.rowH) / 2, w, m.rowH, { text = Text[Element.More] })
end

-- The full panel's header row: the title fills what the headphone level, HYPE and MORE leave.
local function addFullHeader(ctx: Ctx, x: number, y: number, w: number, headerH: number)
	local m = ctx.m
	addMoreButton(ctx, x + w, y, headerH)
	local right = ctx.entries[Element.More].rect.x - m.gap
	local hypeW = chipWidth(m, Text[Element.Hype])
	addHype(ctx, right - hypeW, y + (headerH - m.rowH) / 2, hypeW)
	right -= hypeW + m.gap
	local levelW = headphoneLevelWidth(m)
	addHeadphoneLevel(ctx, right - levelW, y + (headerH - m.knob) / 2, levelW)
	right -= levelW + m.gap
	put(ctx, Element.Title, Kind.Text, x, y + (headerH - m.textRowH) / 2, right - x, m.textRowH, {
		text = Text[Element.Title],
	})
end

-- The full panel at its design size, from the origin; returns its height.
local function buildFull(ctx: Ctx, designWidth: number): number
	local m = ctx.m
	local inner = designWidth - 2 * m.pad
	local mixerW = 2 * tallStripWidth(m) + 3 * m.gap
	local deckW = (inner - 2 * m.section - mixerW) / 2
	local headerH = m.knob
	local bodyY = m.pad + headerH + m.section
	put(ctx, Element.Panel, Kind.Container, 0, 0, designWidth, 0)
	addFullHeader(ctx, m.pad, m.pad, inner, headerH)
	local deckH = addDeck(ctx, Deck.A, m.pad, bodyY, deckW, true, false)
	addDeck(ctx, Deck.B, m.pad + deckW + 2 * m.section + mixerW, bodyY, deckW, true, false)
	addMixerColumn(ctx, m.pad + deckW + m.section, bodyY, deckH)
	local height = bodyY + deckH + m.pad
	ctx.entries[Element.Panel].rect.h = height
	return height
end

local TABS = table.freeze({ Element.TabDeckA, Element.TabMixer, Element.TabDeckB })

-- The tabs header: the track of three tabs, MORE at the right; returns its height.
local function addTabsHeader(ctx: Ctx, x: number, y: number, w: number): number
	local m = ctx.m
	local trackH = m.rowH + 2 * m.trackPad
	local trackW = 2 * m.trackPad + (#TABS - 1) * m.trackPad
	for _, name in TABS do
		trackW += chipWidth(m, Text[name])
	end
	put(ctx, Element.Tabs, Kind.Container, x, y, trackW, trackH)
	local tx = x + m.trackPad
	for _, name in TABS do
		local tabW = chipWidth(m, Text[name])
		put(ctx, name, Kind.Button, tx, y + m.trackPad, tabW, m.rowH, { parent = Element.Tabs, text = Text[name] })
		tx += tabW + m.trackPad
	end
	addMoreButton(ctx, x + w, y, trackH)
	return trackH
end

local function addPinned(ctx: Ctx, x: number, y: number, w: number)
	local m = ctx.m
	local playW = chipWidth(m, Text[DeckPart.Play])
	local function play(id: string, px: number)
		put(
			ctx,
			MixPanelNames.deck(id, DeckPart.Play),
			Kind.Button,
			px,
			y,
			playW,
			m.rowH,
			{ text = Text[DeckPart.Play] }
		)
	end
	play(Deck.A, x)
	play(Deck.B, x + w - playW)
	addCrossfader(ctx, x + playW + m.gap, y, w - 2 * playW - 2 * m.gap)
end

-- The mixer tab with the strips beside a centre column: the phase meter, the headphone level and HYPE.
local function addMixerBeside(ctx: Ctx, x: number, top: number, w: number, centreW: number): number
	local m = ctx.m
	local stripW = tallStripWidth(m)
	local h = math.max(knobsHeight(m), phaseHeight(m) + 2 * m.gap + m.knob + m.rowH)
	addTallStrip(ctx, Deck.A, x, top, h)
	addTallStrip(ctx, Deck.B, x + w - stripW, top, h)
	local cx = x + stripW + m.gap
	addPhase(ctx, cx, top, centreW)
	addHeadphoneLevel(ctx, cx, top + phaseHeight(m) + m.gap, centreW)
	addHype(ctx, cx, top + phaseHeight(m) + 2 * m.gap + m.knob, centreW)
	return h
end

-- The mixer tab with the strips lying one above the other, then the phase meter and the headphone level beside HYPE.
local function addMixerStacked(ctx: Ctx, x: number, top: number, w: number): number
	local m = ctx.m
	local stripH = wideStripHeight(m)
	addWideStrip(ctx, Deck.A, x, top, w)
	addWideStrip(ctx, Deck.B, x, top + stripH + m.gap, w)
	local phaseY = top + 2 * (stripH + m.gap)
	addPhase(ctx, x, phaseY, w)
	local levelY = phaseY + phaseHeight(m) + m.gap
	local levelW = headphoneLevelWidth(m)
	addHeadphoneLevel(ctx, x, levelY, levelW)
	addHype(ctx, x + levelW + m.gap, levelY, w - levelW - m.gap)
	return levelY + m.knob - top
end

-- The mixer tab: the title, both strips, the phase meter, the headphone level and HYPE. Returns its height.
local function addMixerTab(ctx: Ctx, x: number, y: number, w: number): number
	local m = ctx.m
	local titleW = textWidth(m, Text.TitleTabs)
	put(ctx, Element.Title, Kind.Text, x, y, math.min(w, titleW), m.textRowH, { text = Text.TitleTabs })
	local top = y + m.textRowH + m.gap
	local centreW = w - 2 * tallStripWidth(m) - 2 * m.gap
	local h = if centreW >= headphoneLevelWidth(m)
		then addMixerBeside(ctx, x, top, w, centreW)
		else addMixerStacked(ctx, x, top, w)
	return top + h - y
end

local function addTabContent(ctx: Ctx, tab: string, x: number, y: number, w: number): number
	if tab == Tab.Mixer then
		return addMixerTab(ctx, x, y, w)
	end
	local id = if tab == Tab.DeckA then Deck.A else Deck.B
	return addDeck(ctx, id, x, y, w, false, w >= sideWidth(ctx, false))
end

local function tabContentHeight(display: Display, kind: string, tab: string, w: number): number
	local scratch = newCtx(display, true, kind == InputKind.Touch)
	return addTabContent(scratch, tab, 0, 0, w)
end

-- The tabs panel in real px from the origin, as tall as its tallest tab so it does not jump between them.
local function buildTabs(ctx: Ctx, input: Input, width: number): number
	local m = ctx.m
	local inner = width - 2 * m.pad
	local content = 0
	for _, tab in { Tab.DeckA, Tab.Mixer, Tab.DeckB } do
		content = math.max(content, tabContentHeight(input.display, input.kind, tab, inner))
	end
	put(ctx, Element.Panel, Kind.Container, 0, 0, width, 0)
	local headerH = addTabsHeader(ctx, m.pad, m.pad, inner)
	local bodyY = m.pad + headerH + m.gap
	addTabContent(ctx, input.tab, m.pad, bodyY, inner)
	local pinnedY = bodyY + content + m.gap
	addPinned(ctx, m.pad, pinnedY, inner)
	local height = pinnedY + m.rowH + m.pad
	ctx.entries[Element.Panel].rect.h = height
	return height
end

local function validate(input: Input)
	if input.kind ~= InputKind.Mouse and input.kind ~= InputKind.Touch and input.kind ~= InputKind.Gamepad then
		error(`{MODULE}: unknown input kind {input.kind}`, 3)
	end
	if input.tab ~= Tab.DeckA and input.tab ~= Tab.Mixer and input.tab ~= Tab.DeckB then
		error(`{MODULE}: unknown tab {input.tab}`, 3)
	end
	if input.viewport.w <= 0 or input.viewport.h <= 0 then
		error(`{MODULE}: viewport must be positive`, 3)
	end
end

local function colors(display: Display): Colors
	return { Low = MixPanelConfig.WaveColors.Low, Mid = MixPanelConfig.WaveColors.Mid, High = display.Led }
end

-- Moves every entry from the panel's own origin to the screen: scaled, then offset.
local function place(ctx: Ctx, scale: number, ox: number, oy: number): { [string]: Entry }
	local out: { [string]: Entry } = {}
	for name, entry in ctx.entries do
		local r = entry.rect
		out[name] = {
			rect = { x = ox + r.x * scale, y = oy + r.y * scale, w = r.w * scale, h = r.h * scale },
			kind = entry.kind,
			interactive = entry.interactive,
			parent = entry.parent,
			text = entry.text,
			textSize = if entry.textSize ~= nil then entry.textSize * scale else nil,
			cells = entry.cells,
		}
	end
	return out
end

local function finish(ctx: Ctx, input: Input, mode: string, scale: number, height: number): Result
	local view = input.viewport
	local designW = ctx.entries[Element.Panel].rect.w
	local ox = (view.w - designW * scale) / 2
	local oy = view.h - input.display.ScreenMargin - height * scale
	local elements = place(ctx, scale, ox, oy)
	return {
		open = true,
		mode = mode,
		scale = scale,
		tab = if mode == Mode.Tabs then input.tab else nil,
		panel = elements[Element.Panel].rect,
		elements = elements,
		order = ctx.order,
		colors = colors(input.display),
	}
end

local function fullScale(input: Input, height: number): number
	local d, view = input.display, input.viewport
	local byWidth = (view.w - 2 * d.ScreenMargin) / MixPanelConfig.Design.Width
	local byHeight = MixPanelConfig.Design.MaxHeightShare * view.h / height
	return math.min(byWidth, byHeight, d.MaxScale)
end

local function closed(input: Input): Result
	return {
		open = false,
		mode = Mode.Tabs,
		scale = 1,
		tab = nil,
		panel = { x = 0, y = 0, w = 0, h = 0 },
		elements = {},
		order = {},
		colors = colors(input.display),
	}
end

local function tabsRequired(input: Input): boolean
	local view = input.viewport
	return view.w < MixConfig.Input.TabsBelowWidth or view.h < MixPanelConfig.Design.TabsBelowHeight
end

local function computeTabs(input: Input): Result
	local d = input.display
	local ctx = newCtx(d, true, input.kind == InputKind.Touch)
	local height = buildTabs(ctx, input, input.viewport.w - 2 * d.ScreenMargin)
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	return finish(ctx, input, Mode.Tabs, 1, height)
end

local function computeFull(input: Input): Result?
	local touch = input.kind == InputKind.Touch
	local ctx = newCtx(input.display, touch, touch)
	local height = buildFull(ctx, MixPanelConfig.Design.Width)
	local scale = fullScale(input, height)
	if touch and scale < 1 then
		return nil
	end
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	return finish(ctx, input, if scale < 1 then Mode.Scaled else Mode.Full, scale, height)
end

local function compute(input: Input): Result
	validate(input)
	if not input.open then
		return closed(input)
	end
	if tabsRequired(input) then
		return computeTabs(input)
	end
	local full = computeFull(input)
	if full ~= nil then
		return full
	end
	return computeTabs(input)
end

return table.freeze({
	compute = compute,
})
