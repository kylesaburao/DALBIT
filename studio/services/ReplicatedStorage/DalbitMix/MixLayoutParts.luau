--!strict
-- MixLayoutParts: the hall player DJ panel's pieces both modes draw (MixLayoutFull's and MixLayoutTabs'): the header's HYPE
-- and MORE chips, a deck's air tag and its track title row with the notice over it, a channel strip (knobs, HEADPHONE,
-- fader, meter), the headphone level, the crossfader, the tempo column, the transport pads, the hot cue pads and the jog,
-- each at scale 1 into a MixLayoutCtx context. Pure numbers, no Roblox API; requires MixLayoutCtx, MixNames,
-- MixPanelConfig, MixPanelNames and MixWaveRules (the phase meter's row gap).
--   addHype(ctx, right, y, band) / addMore(ctx, right, y, band) -> width     the chip right-aligned at right, centred in band
--   addAir(ctx, id, right, y, band, parent) -> width     addTrackAndNotice(ctx, id, rect, parent, tone?, noticeRight)
--   addReading(ctx, names, keys, x, y, band, parent) -> right   a label (Secondary) and its value (ChipTextSize)
--   readingWidth(m, keys) -> width                       the width addReading takes for those words
--   addDeckReadings(ctx, id, x, y, band, parent) -> right, deckReadingsWidth(m)   a deck's BPM and TEMPO readings
--   addPhaseReadout(ctx, right, y, band) -> width        the phase readout, a Value right-aligned to right
--   addLaneStack(ctx, x, y, w, laneH, phase) -> height   lanes A and B, tagged, with the phase meter between them or not
--   addStrip(ctx, id, x, y, h) (deck B's mirrored, the faders facing the crossfader); stripWidth(m), stripMinHeight(m)
--   addHeadphoneLevel(ctx, x, y, w), headphoneLevelWidth(m); addCrossfader(ctx, x, y, w); addTaggedCrossfader(ctx, x, y, w) (A and B at its ends)
--   addTempoColumn(ctx, id, x, y, h); addTempoFader(ctx, id, x, y, h) (the fader and its range's words); addTransport(ctx, id, layout, x, y, cell, byColumn)
--   addHotPads(ctx, id, x, y, padW, columns); addJog(ctx, id, x, y, size)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutParts. Tested through tests/mix_panel_layout.luau.
local MixLayoutCtx = require("./MixLayoutCtx")
local MixNames = require("./MixNames")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")
local MixWaveRules = require("./MixWaveRules")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Kind, Text, Tone, Align = MixPanelNames.Kind, MixPanelNames.Text, MixPanelNames.Tone, MixPanelNames.Align
local Role = MixPanelNames.Role
local spans = MixPanelNames.TransportTabsSpan
local Deck = MixNames.Deck
local put, putWord, textWidth, chipWidth =
	MixLayoutCtx.put, MixLayoutCtx.putWord, MixLayoutCtx.textWidth, MixLayoutCtx.chipWidth
local deckName, channelName = MixLayoutCtx.deckName, MixLayoutCtx.channelName
local KNOB_ROWS = 2 -- a strip's knob grid is two rows

type Ctx = MixLayoutCtx.Ctx
type Metrics = MixLayoutCtx.Metrics
type Rect = MixLayoutCtx.Rect

local function addHype(ctx: Ctx, x: number, y: number, band: number): number
	local w = chipWidth(ctx.m, Text[Element.Hype])
	put(
		ctx,
		Element.Hype,
		Kind.Button,
		x - w,
		y + (band - ctx.m.rowH) / 2,
		w,
		ctx.m.rowH,
		{ text = Text[Element.Hype], role = Role.Strong }
	)
	return w
end

local function addMore(ctx: Ctx, x: number, y: number, band: number): number
	local w = chipWidth(ctx.m, Text[Element.More])
	put(
		ctx,
		Element.More,
		Kind.Button,
		x - w,
		y + (band - ctx.m.rowH) / 2,
		w,
		ctx.m.rowH,
		{ text = Text[Element.More], role = Role.Tertiary }
	)
	return w
end

-- A reading: its label (Secondary) then its value (ChipTextSize), RowGap apart, each a word centred in the band from y.
-- keys are the Text keys of the two words, names the element names; returns the value's right edge.
-- A reading's width: its label, RowGap, then its value (keys as addReading's).
local function readingWidth(m: Metrics, keys: { label: string, value: string }): number
	return textWidth(m, Text[keys.label]) + m.gap + textWidth(m, Text[keys.value], m.valueSize)
end

local function addReading(
	ctx: Ctx,
	names: { label: string, value: string },
	keys: { label: string, value: string },
	x: number,
	y: number,
	band: number,
	parent: string?
): number
	local m = ctx.m
	local labelW = textWidth(m, Text[keys.label])
	putWord(ctx, names.label, x, y, band, labelW, { parent = parent, text = Text[keys.label], tone = Tone.Label })
	local valueX = x + labelW + m.gap
	local valueW = textWidth(m, Text[keys.value], m.valueSize)
	putWord(ctx, names.value, valueX, y, band, valueW, { parent = parent, text = Text[keys.value], tone = Tone.Value })
	return valueX + valueW
end

-- A deck's BPM and TEMPO readings from x, a section gap between them; returns the right edge.
local function addDeckReadings(ctx: Ctx, id: string, x: number, y: number, band: number, parent: string?): number
	local right = addReading(
		ctx,
		{ label = deckName(id, DeckPart.BpmLabel), value = deckName(id, DeckPart.Bpm) },
		{ label = DeckPart.BpmLabel, value = DeckPart.Bpm },
		x,
		y,
		band,
		parent
	)
	return addReading(
		ctx,
		{ label = deckName(id, DeckPart.TempoLabel), value = deckName(id, DeckPart.Tempo) },
		{ label = DeckPart.TempoLabel, value = DeckPart.Tempo },
		right + ctx.m.section,
		y,
		band,
		parent
	)
end

-- The width addDeckReadings takes.
local function deckReadingsWidth(m: Metrics): number
	return textWidth(m, Text[DeckPart.BpmLabel])
		+ textWidth(m, Text[DeckPart.Bpm], m.valueSize)
		+ textWidth(m, Text[DeckPart.TempoLabel])
		+ textWidth(m, Text[DeckPart.Tempo], m.valueSize)
		+ 2 * m.gap
		+ m.section
end

-- The phase readout right-aligned to right, a Value centred in the band from y; returns its width.
local function addPhaseReadout(ctx: Ctx, right: number, y: number, band: number): number
	local m = ctx.m
	local w = textWidth(m, Text[Element.PhaseReadout], m.valueSize)
	putWord(ctx, Element.PhaseReadout, right - w, y, band, w, {
		text = Text[Element.PhaseReadout],
		tone = Tone.Value,
		align = Align.Right,
	})
	return w
end

-- The lanes A and B, each with its deck's letter at its left, Unit apart; with phase, the phase meter between them (its
-- rows tagged A over B) and its readout at the right. Returns the stack's height.
local function addLaneStack(ctx: Ctx, x: number, y: number, w: number, laneH: number, phase: boolean): number
	local m, units = ctx.m, MixPanelConfig.Units
	local tagW = units.LaneTag * m.unit
	local lx = x + tagW + m.gap
	local lw = x + w - lx
	local function lane(id: string, ly: number)
		putWord(ctx, deckName(id, DeckPart.LaneTag), x, ly, laneH, tagW, { text = id })
		put(ctx, deckName(id, DeckPart.Waveform), Kind.Graphic, lx, ly, lw, laneH)
	end
	lane(Deck.A, y)
	local ny = y + laneH + m.unit
	if phase then
		local phaseH = units.Phase * m.unit
		-- each tag is as tall as its meter row (half the meter less half the row gap) and level with it, so the two tags
		-- are one row pitch apart, as the meter's rows are
		local rowH = (phaseH - MixWaveRules.Look.PhaseGapPixels) / 2
		local rowPitch = rowH + MixWaveRules.Look.PhaseGapPixels
		put(ctx, deckName(Deck.A, DeckPart.PhaseTag), Kind.Text, x, ny, tagW, rowH, { text = Deck.A })
		put(ctx, deckName(Deck.B, DeckPart.PhaseTag), Kind.Text, x, ny + rowPitch, tagW, rowH, { text = Deck.B })
		local readoutW = addPhaseReadout(ctx, lx + lw, ny, phaseH)
		put(ctx, Element.PhaseMeter, Kind.Graphic, lx, ny, lw - readoutW - m.gap, phaseH)
		ny += phaseH + m.unit
	end
	lane(Deck.B, ny)
	return ny + laneH - y
end

-- The deck's air tag at the right of its name row; returns its width.
local function addAir(ctx: Ctx, id: string, right: number, y: number, band: number, parent: string?): number
	local m = ctx.m
	local airW = textWidth(m, Text[DeckPart.Air]) + 2 * m.unit
	putWord(ctx, deckName(id, DeckPart.Air), right - airW, y, band, airW, {
		parent = parent,
		text = Text[DeckPart.Air],
		align = Align.Center,
	})
	return airW
end

-- The track title's row (tone: a Value on the tabs), and the notice (LOAD AGAIN TO REPLACE, LOAD FAILED) that takes the
-- title's and the air tag's place for a moment (the States board), from the title's left to noticeRight.
local function addTrackAndNotice(ctx: Ctx, id: string, rect: Rect, parent: string?, tone: string?, noticeRight: number)
	local m = ctx.m
	local y = rect.y + (m.textRowH - rect.h) / 2
	put(ctx, deckName(id, DeckPart.TrackRow), Kind.Text, rect.x, y, rect.w, rect.h, { parent = parent, tone = tone })
	put(ctx, deckName(id, DeckPart.Notice), Kind.Overlay, rect.x, y, noticeRight - rect.x, rect.h, {
		parent = parent,
		text = Text[DeckPart.Notice],
	})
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

local function knobsWidth(m: Metrics): number
	local cols = MixPanelConfig.Count.KnobColumns
	return cols * knobCellW(m) + (cols - 1) * m.gap
end

local function knobsHeight(m: Metrics): number
	return KNOB_ROWS * knobCellH(m) + (KNOB_ROWS - 1) * m.unit
end

local function meterThickness(m: Metrics): number
	return MixPanelConfig.Units.Meter * m.unit
end

-- From the knob grid's edge to the fader column: the dial (centred in its cell) keeps Units.KnobFader from the fader, and
-- the cell's label keeps the strip's Unit gap
local function knobFaderGap(m: Metrics): number
	return math.max(m.unit, MixPanelConfig.Units.KnobFader * m.unit - (knobCellW(m) - m.knob) / 2)
end

local function stripWidth(m: Metrics): number
	return knobsWidth(m) + knobFaderGap(m) + m.knob + m.unit + meterThickness(m)
end

local function stripMinHeight(m: Metrics): number
	return knobsHeight(m) + m.gap + m.rowH
end

-- A channel strip: the knobs in a grid with HEADPHONE under them, then the fader over the deck's letter and the 15 cell
-- meter level with the fader's track. Deck B's is the
-- mirror, so the faders face the crossfader.
local function addStrip(ctx: Ctx, id: string, x: number, y: number, h: number)
	local m = ctx.m
	local cols, cw = MixPanelConfig.Count.KnobColumns, knobCellW(m)
	local mirrored = id == Deck.B
	local knobsW = knobsWidth(m)
	local meterW = meterThickness(m)
	local faderGap = knobFaderGap(m)
	local knobsX, faderX, meterX = x, x + knobsW + faderGap, x + knobsW + faderGap + m.knob + m.unit
	if mirrored then
		knobsX = x + stripWidth(m) - knobsW
		faderX = x + meterW + m.unit
		meterX = x
	end
	for index, part in MixPanelNames.KnobOrder do
		local col, row = (index - 1) % cols, (index - 1) // cols
		put(
			ctx,
			channelName(id, part),
			Kind.Knob,
			knobsX + col * (cw + m.gap),
			y + row * (knobCellH(m) + m.unit),
			cw,
			knobCellH(m),
			{
				text = Text[part],
			}
		)
	end
	put(ctx, channelName(id, ChannelPart.Headphone), Kind.Button, knobsX, y + knobsHeight(m) + m.gap, knobsW, m.rowH, {
		text = Text[ChannelPart.Headphone],
	})
	-- the fader's track over the deck's letter, and the meter level with the track (the Main and Phone boards)
	local trackH = h - m.textRowH
	put(ctx, channelName(id, ChannelPart.Fader), Kind.Fader, faderX, y, m.knob, trackH)
	putWord(ctx, channelName(id, ChannelPart.Tag), faderX, y + trackH, m.textRowH, m.knob, {
		text = id,
		align = Align.Center,
	})
	put(
		ctx,
		channelName(id, ChannelPart.Meter),
		Kind.Meter,
		meterX,
		y,
		meterW,
		trackH,
		{ cells = MixPanelConfig.Count.MeterCells }
	)
end

local function addHeadphoneLevel(ctx: Ctx, x: number, y: number, w: number)
	put(ctx, Element.HeadphoneLevel, Kind.Knob, x, y, w, ctx.m.knob, { text = Text[Element.HeadphoneLevel] })
end

local function headphoneLevelWidth(m: Metrics): number
	return textWidth(m, Text[Element.HeadphoneLevel]) + m.gap + m.knob
end

local function addCrossfader(ctx: Ctx, x: number, y: number, w: number)
	put(ctx, Element.Crossfader, Kind.Fader, x, y, w, ctx.m.rowH)
end

-- The full panel's crossfader with its decks' letters at its ends (the Main board), RowGap from its rail.
local function addTaggedCrossfader(ctx: Ctx, x: number, y: number, w: number)
	local m = ctx.m
	local tagW = textWidth(m, Deck.A)
	putWord(ctx, deckName(Deck.A, DeckPart.CrossTag), x, y, m.rowH, tagW, { text = Deck.A, align = Align.Center })
	putWord(
		ctx,
		deckName(Deck.B, DeckPart.CrossTag),
		x + w - tagW,
		y,
		m.rowH,
		tagW,
		{ text = Deck.B, align = Align.Center }
	)
	addCrossfader(ctx, x + tagW + m.gap, y, w - 2 * (tagW + m.gap))
end

-- A tempo fader in its column from y, h tall: the range's words (Labels, centred) over and under its rail.
local function addTempoFader(ctx: Ctx, id: string, x: number, y: number, h: number)
	local m = ctx.m
	local row = m.textRowH
	for _, at in { { part = DeckPart.TempoTop, y = y }, { part = DeckPart.TempoFoot, y = y + h - row } } do
		put(ctx, deckName(id, at.part), Kind.Text, x, at.y, m.knob, row, {
			text = Text[at.part],
			tone = Tone.Label,
			align = Align.Center,
		})
	end
	put(ctx, deckName(id, DeckPart.TempoFader), Kind.Fader, x, y + row, m.knob, h - 2 * row)
end

-- The tempo fader with its range's words; with the fine buttons stacked above and below it instead (touch).
local function addTempoColumn(ctx: Ctx, id: string, x: number, y: number, h: number)
	local m = ctx.m
	if not m.fine then
		addTempoFader(ctx, id, x, y, h)
		return
	end
	put(ctx, deckName(id, DeckPart.TempoFineDown), Kind.Button, x, y, m.knob, m.knob, { text = Text.FineDownShort })
	put(ctx, deckName(id, DeckPart.TempoFineUp), Kind.Button, x, y + h - m.knob, m.knob, m.knob, {
		text = Text.FineUpShort,
	})
	local trackY, trackH = y + m.knob + m.gap, h - 2 * (m.knob + m.gap)
	put(ctx, deckName(id, DeckPart.TempoFader), Kind.Fader, x, trackY, m.knob, trackH)
end

local function addTransport(
	ctx: Ctx,
	id: string,
	layout: { { string } },
	x: number,
	y: number,
	cell: number,
	byColumn: boolean
)
	local m = ctx.m
	for first, group in layout do
		local across = 0 -- by row: the cells the row's pads take so far
		for second, part in group do
			local col, row = first - 1, second - 1
			local span = 1
			if not byColumn then
				span = spans[part] or 1
				col, row = across, first - 1
				across += span
			end
			put(
				ctx,
				deckName(id, part),
				Kind.Button,
				x + col * (cell + m.gap),
				y + row * (m.rowH + m.gap),
				span * cell + (span - 1) * m.gap,
				m.rowH,
				{
					text = Text[part],
				}
			)
		end
	end
end

local function addHotPads(ctx: Ctx, id: string, x: number, y: number, padW: number, columns: number)
	local m = ctx.m
	for index, part in MixPanelNames.PadParts do
		local col, row = (index - 1) % columns, (index - 1) // columns
		put(ctx, deckName(id, part), Kind.Button, x + col * (padW + m.gap), y + row * (m.rowH + m.gap), padW, m.rowH, {
			text = tostring(index),
			role = Role.Pad,
		})
	end
end

local function addJog(ctx: Ctx, id: string, x: number, y: number, size: number)
	put(ctx, deckName(id, DeckPart.Jog), Kind.Jog, x, y, size, size)
end

return table.freeze({
	addHype = addHype,
	addMore = addMore,
	addAir = addAir,
	addReading = addReading,
	readingWidth = readingWidth,
	addDeckReadings = addDeckReadings,
	deckReadingsWidth = deckReadingsWidth,
	addPhaseReadout = addPhaseReadout,
	addLaneStack = addLaneStack,
	addTrackAndNotice = addTrackAndNotice,
	addStrip = addStrip,
	stripWidth = stripWidth,
	stripMinHeight = stripMinHeight,
	addHeadphoneLevel = addHeadphoneLevel,
	headphoneLevelWidth = headphoneLevelWidth,
	addCrossfader = addCrossfader,
	addTaggedCrossfader = addTaggedCrossfader,
	addTempoColumn = addTempoColumn,
	addTempoFader = addTempoFader,
	addTransport = addTransport,
	addHotPads = addHotPads,
	addJog = addJog,
})
