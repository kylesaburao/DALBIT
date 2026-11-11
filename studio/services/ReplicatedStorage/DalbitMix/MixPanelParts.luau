--!strict
-- MixPanelParts: the DJ panel's repeated parts, shared by the full panel and the tabs: a deck's air tag and track row,
-- a channel strip, the headphone level, the crossfader, the tempo fader, the transport and hot cue pads and the jog.
-- Pure numbers; requires MixPanelCtx, MixPanelConfig, MixNames and MixPanelNames. Each add function takes the context
-- and the rect it fills, drawn at scale 1.
--   addStrip(ctx, id, x, y, h), stripWidth(m), stripMinHeight(m), addHeadphoneLevel(ctx, x, y, w),
--   headphoneLevelWidth(m), addCrossfader(ctx, x, y, w), addTempoColumn(ctx, id, x, y, h),
--   addTransport(ctx, id, layout, x, y, cell, byColumn), addHotPads(ctx, id, x, y, padW, columns),
--   addJog(ctx, id, x, y, size), addAir(ctx, id, right, y, band, parent): number, addTrackAndNotice(ctx, id, rect, parent)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelParts. Tested through tests/mix_panel_layout.luau.

local MixNames = require("./MixNames")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")
local MixPanelCtx = require("./MixPanelCtx")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Kind = MixPanelNames.Kind
local Text = MixPanelNames.Text
local Deck = MixNames.Deck
type Rect = MixPanelCtx.Rect
type Metrics = MixPanelCtx.Metrics
type Ctx = MixPanelCtx.Ctx
local put, putWord, textWidth, deckName, channelName =
	MixPanelCtx.put, MixPanelCtx.putWord, MixPanelCtx.textWidth, MixPanelCtx.deckName, MixPanelCtx.channelName
local KNOB_ROWS = 2 -- a strip's knob grid is two rows

-- The deck's air tag at the right of its name row; returns its width.
local function addAir(ctx: Ctx, id: string, right: number, y: number, band: number, parent: string?): number
	local m = ctx.m
	local airW = textWidth(m, Text[DeckPart.Air]) + 2 * m.unit
	putWord(ctx, deckName(id, DeckPart.Air), right - airW, y, band, airW, {
		parent = parent,
		text = Text[DeckPart.Air],
	})
	return airW
end

-- The track title's row, and the notice (LOAD AGAIN TO REPLACE, LOAD FAILED) that takes its place for a moment.
local function addTrackAndNotice(ctx: Ctx, id: string, rect: Rect, parent: string?)
	local m = ctx.m
	local y = rect.y + (m.textRowH - rect.h) / 2
	put(ctx, deckName(id, DeckPart.TrackRow), Kind.Text, rect.x, y, rect.w, rect.h, { parent = parent })
	put(ctx, deckName(id, DeckPart.Notice), Kind.Overlay, rect.x, y, rect.w, rect.h, {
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

local function stripWidth(m: Metrics): number
	return knobsWidth(m) + m.unit + m.knob + m.unit + meterThickness(m)
end

local function stripMinHeight(m: Metrics): number
	return knobsHeight(m) + m.gap + m.rowH
end

-- A channel strip: the knobs in a grid with HEADPHONE under them, then the fader and the 15 cell meter. Deck B's is the
-- mirror, so the faders face the crossfader.
local function addStrip(ctx: Ctx, id: string, x: number, y: number, h: number)
	local m = ctx.m
	local cols, cw = MixPanelConfig.Count.KnobColumns, knobCellW(m)
	local mirrored = id == Deck.B
	local knobsW = knobsWidth(m)
	local meterW = meterThickness(m)
	local knobsX, faderX, meterX = x, x + knobsW + m.unit, x + knobsW + m.unit + m.knob + m.unit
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
	put(ctx, channelName(id, ChannelPart.Fader), Kind.Fader, faderX, y, m.knob, h)
	put(
		ctx,
		channelName(id, ChannelPart.Meter),
		Kind.Meter,
		meterX,
		y,
		meterW,
		h,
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

-- The tempo fader, with the fine buttons stacked above and below it when they are shown (touch).
local function addTempoColumn(ctx: Ctx, id: string, x: number, y: number, h: number)
	local m = ctx.m
	local trackY, trackH = y, h
	if m.fine then
		put(ctx, deckName(id, DeckPart.TempoFineDown), Kind.Button, x, y, m.knob, m.knob, { text = Text.FineDownShort })
		put(
			ctx,
			deckName(id, DeckPart.TempoFineUp),
			Kind.Button,
			x,
			y + h - m.knob,
			m.knob,
			m.knob,
			{ text = Text.FineUpShort }
		)
		trackY, trackH = y + m.knob + m.gap, h - 2 * (m.knob + m.gap)
	end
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
		for second, part in group do
			local col, row = first - 1, second - 1
			if not byColumn then
				col, row = second - 1, first - 1
			end
			put(
				ctx,
				deckName(id, part),
				Kind.Button,
				x + col * (cell + m.gap),
				y + row * (m.rowH + m.gap),
				cell,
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
		})
	end
end

local function addJog(ctx: Ctx, id: string, x: number, y: number, size: number)
	put(ctx, deckName(id, DeckPart.Jog), Kind.Jog, x, y, size, size)
end

return table.freeze({
	addAir = addAir,
	addTrackAndNotice = addTrackAndNotice,
	addStrip = addStrip,
	stripWidth = stripWidth,
	stripMinHeight = stripMinHeight,
	addHeadphoneLevel = addHeadphoneLevel,
	headphoneLevelWidth = headphoneLevelWidth,
	addCrossfader = addCrossfader,
	addTempoColumn = addTempoColumn,
	addTransport = addTransport,
	addHotPads = addHotPads,
	addJog = addJog,
})
