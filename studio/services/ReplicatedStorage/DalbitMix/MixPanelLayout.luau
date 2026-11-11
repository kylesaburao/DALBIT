--!strict
-- MixPanelLayout: where every element of the hall player DJ panel sits, as pure numbers (brief 61 items 89 to 93 and 114
-- to 129; the final boards in docs/detail-notes/61/dj-ui/: Main, Tablet, PhoneCompact and Metrics). No Roblox API;
-- requires MixConfig, MixNames, MixPanelConfig and MixPanelNames. A thin client script reads the result and places the GUI.
--   MixPanelLayout.compute(input): Result
--     input    viewport (px), kind (InputKind: mouse, touch, gamepad), display (the Kit.Display values it reads), open,
--              tab (Tab: which tab shows in the tabs mode), moreOpen (the MORE menu is open), listDeck (the deck whose LOAD list is
--              open: DeckN.TrackList over the deck's column and waveform lane, or its tab's body), pickerOpen (the INVITE B2B
--              guest picker beside the MORE menu); both optional
--     result   mode (Mode: full, tabs), scale, panel (the panel's rect in viewport px), elements (name to Entry: rect in
--              viewport px, kind, role, interactive, parent, text and textSize in px, cells for a meter), order (names,
--              parents first), colors (the DJ waveforms'), tab (tabs mode only); a closed panel has no elements
--   Modes:    full when the screen is fullMinWidth (the panel, the margins and the DECKS disc column) by MixConfig.Input.TabsBelowHeight or more (item 129): the Main board at
--             clamp(height / ReferenceHeight, 1, MaxScale) and never wider than the room left of the disc column, anchored bottom left, with the hall chat window and the key hint
--             row kept clear above it (Kind.Region rects, not drawn). Under either size the DECK A, MIXER and DECK B tabs: the Tablet board's 750 px
--             wide panel at max(1, min(room / 750, (height - chat top and gap) / 325, MaxScale)), centred at the bottom in
--             the room (the width less 2 margins and the disc column, as the full mode keeps it clear, unless that is under
--             MixPanelConfig.Tabs.MinWidth: then the width less 2 margins), or the PhoneCompact board's
--             (MixPanelConfig.Tabs.Compact) when the room is under 750. Both PLAY
--             buttons and the crossfader are pinned along the bottom of every tab. The panel never scales below 1, so text
--             stays Kit.Display.LabelTextSize or more and every target MixConfig.Input.TouchTarget or more.
--   Units:    the layout is drawn at scale 1 and scaled once at the end; the chat window and key row are in screen px.
--   Names:    MixPanelNames (elements, parts, words, roles, focus graph). Hot cue pads: MixConfig.HotCue.Count.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelLayout. Tested by tests/mix_panel_layout.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Tab, Mode, InputKind, Kind = MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind, MixPanelNames.Kind
local Role = MixPanelNames.Role
local Text = MixPanelNames.Text
local Deck = MixNames.Deck
local MODULE = "MixPanelLayout"
local KNOB_ROWS = 2 -- a strip's knob grid is two rows
local FULL_TRANSPORT_ROWS = 3 -- the full panel's transport pads: two columns of three
local HOT_TABS_COLUMNS = 2 -- the tabs' hot cues: two columns of two

export type Rect = { x: number, y: number, w: number, h: number }
export type Rgb = { r: number, g: number, b: number }
export type Display = {
	Unit: number,
	ScreenMargin: number,
	ButtonSize: number,
	ButtonGap: number,
	SectionGap: number,
	RowGap: number,
	ChipPaddingX: number,
	TrackPadding: number,
	LabelTextSize: number,
	TextAdvanceEstimate: number,
	ReferenceHeight: number,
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
	listDeck: string?, -- the deck whose LOAD list is open, nil for none
	pickerOpen: boolean?, -- the INVITE B2B guest picker is open
}
export type Entry = {
	rect: Rect,
	kind: string,
	role: string,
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
	chipPad: number,
	trackPad: number,
	textSize: number,
	advance: number,
	fine: boolean,
}
type Ctx = { m: Metrics, entries: { [string]: Entry }, order: { string }, listDeck: string?, pickerOpen: boolean }
type Extra = { parent: string?, text: string?, cells: number?, role: string?, root: boolean? }
type Profile = { Cell: number, Hot: number, Jog: number, Fine: number, Gap: number, Lane: number }

local INTERACTIVE = table.freeze({
	[Kind.Button] = true,
	[Kind.Knob] = true,
	[Kind.Fader] = true,
	[Kind.Jog] = true,
})

local function textWidth(m: Metrics, text: string): number
	return math.ceil(#text * m.textSize * m.advance)
end

local function newCtx(display: Display, fine: boolean, listDeck: string?): Ctx
	local touch = MixConfig.Input.TouchTarget
	return {
		m = {
			unit = display.Unit,
			rowH = touch,
			textRowH = display.LabelTextSize + 2 * display.Unit,
			knob = touch,
			gap = display.RowGap,
			section = display.SectionGap,
			chipPad = display.ChipPaddingX,
			trackPad = display.TrackPadding,
			textSize = display.LabelTextSize,
			advance = display.TextAdvanceEstimate,
			fine = fine,
		},
		entries = {},
		order = {},
		listDeck = listDeck,
		pickerOpen = false,
	}
end

local function put(ctx: Ctx, name: string, kind: string, x: number, y: number, w: number, h: number, extra: Extra?)
	local parent: string? = Element.Panel
	local text: string? = nil
	local cells: number? = nil
	local role = Role.Plain
	if extra ~= nil then
		if extra.parent ~= nil then
			parent = extra.parent
		end
		if extra.root == true then
			parent = nil
		end
		text = extra.text
		cells = extra.cells
		if extra.role ~= nil then
			role = extra.role
		end
	end
	if name == Element.Panel then
		parent = nil
	end
	ctx.entries[name] = {
		rect = { x = x, y = y, w = w, h = h },
		kind = kind,
		role = role,
		interactive = INTERACTIVE[kind] == true,
		parent = parent,
		text = text,
		textSize = if text ~= nil then ctx.m.textSize else nil,
		cells = cells,
	}
	table.insert(ctx.order, name)
end

-- A header button's width: its word with the chip's own side padding, never under a target.
local function chipWidth(m: Metrics, text: string): number
	return math.max(textWidth(m, text) + 2 * m.chipPad, m.knob)
end

local function deckName(id: string, part: string): string
	return MixPanelNames.deck(id, part)
end

local function channelName(id: string, part: string): string
	return MixPanelNames.channel(id, part)
end

-- A text row of one word, vertically centred in a band of height band from y.
local function putWord(ctx: Ctx, name: string, x: number, y: number, band: number, w: number, extra: Extra?)
	local text = Text[string.match(name, "[^%.]+$") or name]
	local settings: Extra = { parent = Element.Panel, text = text }
	if extra ~= nil then
		settings = extra
	end
	put(ctx, name, Kind.Text, x, y + (band - ctx.m.textRowH) / 2, w, ctx.m.textRowH, settings)
end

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
		{ text = Text[Element.Hype] }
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
		{ text = Text[Element.More] }
	)
	return w
end

-- A scrolling list (the LOAD list or the guest picker): a header row, then Rows rows, in a plate padded by the row gap; no taller
-- than maxH, then fewer rows show. Overlay, so it may cover what is under it.
local function addList(ctx: Ctx, name: string, area: Rect, maxH: number)
	local m, list = ctx.m, MixPanelConfig.List
	local h = math.min(2 * m.gap + m.rowH + list.Rows * (m.rowH + m.gap), maxH)
	put(ctx, name, Kind.Overlay, area.x, area.y, math.min(list.Width, area.w), h)
end

-- The MORE menu opens below the MORE button, right-aligned with it, over whatever is under it.
local function addMoreMenu(ctx: Ctx)
	local more = ctx.entries[Element.More]
	if more == nil then
		return
	end
	local m = ctx.m
	local itemW = math.max(chipWidth(m, Text[Element.MoreInvite]), chipWidth(m, Text[Element.MoreLeave]))
	local w, h = itemW + 2 * m.gap, 2 * m.rowH + 3 * m.gap
	local x, y = more.rect.x + more.rect.w - w, more.rect.y + more.rect.h + m.unit
	put(ctx, Element.MoreMenu, Kind.Overlay, x, y, w, h)
	put(ctx, Element.MoreInvite, Kind.Button, x + m.gap, y + m.gap, itemW, m.rowH, {
		parent = Element.MoreMenu,
		text = Text[Element.MoreInvite],
	})
	if ctx.pickerOpen then
		local width = math.min(MixPanelConfig.List.Width, x - m.gap)
		local panel = ctx.entries[Element.Panel].rect
		addList(
			ctx,
			Element.GuestPicker,
			{ x = x - m.gap - width, y = y, w = width, h = 0 },
			panel.y + panel.h - y - m.gap
		)
	end
	put(ctx, Element.MoreLeave, Kind.Button, x + m.gap, y + 2 * m.gap + m.rowH, itemW, m.rowH, {
		parent = Element.MoreMenu,
		text = Text[Element.MoreLeave],
		role = Role.Danger,
	})
end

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

-- ===== The full panel =====

local function screenHeight(m: Metrics): number
	return 2 * m.textRowH + 2 * m.unit + MixPanelConfig.Units.Overview * m.unit
end

local function transportFullWidth(m: Metrics): number
	return 2 * MixPanelConfig.Full.TransportCell + m.gap
end

local function transportFullHeight(m: Metrics): number
	return FULL_TRANSPORT_ROWS * m.rowH + (FULL_TRANSPORT_ROWS - 1) * m.gap
end

local function deckMinHeight(m: Metrics): number
	return screenHeight(m) + m.gap + m.rowH + m.gap + transportFullHeight(m)
end

-- A full panel deck: the screen (name row, readouts, overview), the hot cue row, then the pads, the jog and the tempo fader.
local function addFullDeck(ctx: Ctx, id: string, x: number, y: number, w: number, h: number)
	local m = ctx.m
	local screen = deckName(id, DeckPart.Screen)
	local screenH = screenHeight(m)
	put(ctx, screen, Kind.Container, x, y, w, screenH)
	local nameW = textWidth(m, Text[DeckPart.Name])
	putWord(ctx, deckName(id, DeckPart.Name), x, y, m.textRowH, nameW, { parent = screen, text = Text[DeckPart.Name] })
	local airW = addAir(ctx, id, x + w, y, m.textRowH, screen)
	local trackX = x + nameW + m.gap
	addTrackAndNotice(ctx, id, { x = trackX, y = y, w = x + w - airW - m.gap - trackX, h = m.textRowH }, screen)
	local readY = y + m.textRowH + m.unit
	local bpmW = textWidth(m, Text[DeckPart.Bpm])
	putWord(ctx, deckName(id, DeckPart.Bpm), x, readY, m.textRowH, bpmW, { parent = screen, text = Text[DeckPart.Bpm] })
	local tempoW = textWidth(m, Text[DeckPart.Tempo])
	putWord(ctx, deckName(id, DeckPart.Tempo), x + bpmW + m.gap, readY, m.textRowH, tempoW, {
		parent = screen,
		text = Text[DeckPart.Tempo],
	})
	local timeW = textWidth(m, Text[DeckPart.Time])
	putWord(
		ctx,
		deckName(id, DeckPart.Time),
		x + w - timeW,
		readY,
		m.textRowH,
		timeW,
		{ parent = screen, text = Text[DeckPart.Time] }
	)
	local overH = MixPanelConfig.Units.Overview * m.unit
	put(
		ctx,
		deckName(id, DeckPart.Overview),
		Kind.Graphic,
		x,
		readY + m.textRowH + m.unit,
		w,
		overH,
		{ parent = screen }
	)
	local hotY = y + screenH + m.gap
	local hotW = (w - (#MixPanelNames.PadParts - 1) * m.gap) / #MixPanelNames.PadParts
	addHotPads(ctx, id, x, hotY, hotW, #MixPanelNames.PadParts)
	local clusterY = hotY + m.rowH + m.gap
	local clusterH = y + h - clusterY
	local gridW, gridH = transportFullWidth(m), transportFullHeight(m)
	addTransport(
		ctx,
		id,
		MixPanelNames.TransportFull,
		x,
		clusterY + (clusterH - gridH) / 2,
		MixPanelConfig.Full.TransportCell,
		true
	)
	local jog = math.min(w - gridW - m.knob - 2 * m.gap, clusterH)
	addJog(ctx, id, x + gridW + m.gap, clusterY + (clusterH - jog) / 2, jog)
	addTempoColumn(ctx, id, x + w - m.knob, clusterY, clusterH)
end

-- The parallel waveforms A and B with the phase meter between them, the lane tags' room at the left.
local function addLanes(ctx: Ctx, x: number, y: number, w: number): number
	local m, units = ctx.m, MixPanelConfig.Units
	local laneH, phaseH = units.Lane * m.unit, units.Phase * m.unit
	local lx = x + units.LaneTag * m.unit + m.gap
	local lw = w - (lx - x)
	put(ctx, deckName(Deck.A, DeckPart.Waveform), Kind.Graphic, lx, y, lw, laneH)
	local phaseY = y + laneH + m.unit
	local readoutW = textWidth(m, Text[Element.PhaseReadout])
	put(ctx, Element.PhaseMeter, Kind.Graphic, lx, phaseY, lw - readoutW - m.gap, phaseH)
	putWord(ctx, Element.PhaseReadout, lx + lw - readoutW, phaseY, phaseH, readoutW)
	put(ctx, deckName(Deck.B, DeckPart.Waveform), Kind.Graphic, lx, phaseY + phaseH + m.unit, lw, laneH)
	return 2 * laneH + phaseH + 2 * m.unit
end

local function addFullMixer(ctx: Ctx, x: number, y: number, w: number, h: number)
	local m = ctx.m
	local levelW = headphoneLevelWidth(m)
	addHeadphoneLevel(ctx, x + (w - levelW) / 2, y, levelW)
	local stripY = y + m.knob + m.gap
	local stripH = h - 2 * (m.knob + m.gap)
	addStrip(ctx, Deck.A, x + m.gap, stripY, stripH)
	addStrip(ctx, Deck.B, x + w - m.gap - stripWidth(m), stripY, stripH)
	addCrossfader(ctx, x + m.gap, y + h - m.rowH, w - 2 * m.gap)
end

local function addFullHeader(ctx: Ctx, x: number, y: number, w: number)
	local m = ctx.m
	local moreW = addMore(ctx, x + w, y, m.knob)
	local hypeW = addHype(ctx, x + w - moreW - m.gap, y, m.knob)
	local titleW = w - moreW - hypeW - 2 * m.gap
	putWord(ctx, Element.Title, x, y, m.knob, titleW)
end

-- The full panel at its design size, from the origin; returns its height.
local function buildFull(ctx: Ctx): number
	local m, full = ctx.m, MixPanelConfig.Full
	local pad = full.Pad
	local inner = full.Width - 2 * pad
	local deckW = (inner - 2 * m.section - full.MixerWidth) / 2
	put(ctx, Element.Panel, Kind.Container, 0, 0, full.Width, 0)
	addFullHeader(ctx, pad, pad, inner)
	local lanesY = pad + m.knob + m.gap
	local lanesH = addLanes(ctx, pad, lanesY, inner)
	local bodyY = lanesY + lanesH + m.gap
	local mixerMin = 2 * (m.knob + m.gap) + stripMinHeight(m)
	local bodyH = math.max(deckMinHeight(m), mixerMin)
	local deckX = { [Deck.A] = pad, [Deck.B] = pad + deckW + 2 * m.section + full.MixerWidth }
	addFullDeck(ctx, Deck.A, deckX[Deck.A], bodyY, deckW, bodyH)
	addFullMixer(ctx, pad + deckW + m.section, bodyY, full.MixerWidth, bodyH)
	addFullDeck(ctx, Deck.B, deckX[Deck.B], bodyY, deckW, bodyH)
	local open = ctx.listDeck
	if open ~= nil then
		-- over the deck's column and its waveform lane
		addList(
			ctx,
			deckName(open, DeckPart.TrackList),
			{ x = deckX[open], y = lanesY, w = deckW, h = 0 },
			bodyY + bodyH - lanesY
		)
	end
	local height = bodyY + bodyH + pad
	ctx.entries[Element.Panel].rect.h = height
	return height
end

-- ===== The tabs =====

local TABS = table.freeze({ Element.TabDeckA, Element.TabMixer, Element.TabDeckB })

-- The track of three tabs at (x, y); returns its right edge.
local function addTabsTrack(ctx: Ctx, x: number, y: number): number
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
	return x + trackW
end

local function addDecksDisc(ctx: Ctx, right: number, y: number, band: number): number
	local m = ctx.m
	put(ctx, Element.DecksDisc, Kind.Button, right - m.knob, y + (band - m.knob) / 2, m.knob, m.knob)
	return right - m.knob - m.gap
end

-- The deck tab's header: tabs, the track title, BPM and TEMPO (tablet only), the air tag and the DECKS disc.
local function addDeckHeader(ctx: Ctx, id: string, x: number, y: number, w: number, compact: boolean): number
	local m = ctx.m
	local trackH = m.knob + 2 * m.trackPad
	local tabsRight = addTabsTrack(ctx, x, y)
	local right = addDecksDisc(ctx, x + w, y, trackH)
	local rightEdge = right - addAir(ctx, id, right, y, trackH, nil) - m.gap
	if not compact then
		local tempoW = textWidth(m, Text[DeckPart.Tempo])
		putWord(
			ctx,
			deckName(id, DeckPart.Tempo),
			rightEdge - tempoW,
			y,
			trackH,
			tempoW,
			{ text = Text[DeckPart.Tempo] }
		)
		local bpmW = textWidth(m, Text[DeckPart.Bpm])
		putWord(
			ctx,
			deckName(id, DeckPart.Bpm),
			rightEdge - tempoW - m.gap - bpmW,
			y,
			trackH,
			bpmW,
			{ text = Text[DeckPart.Bpm] }
		)
		rightEdge -= tempoW + bpmW + 2 * m.gap
	end
	local trackX = tabsRight + m.gap
	addTrackAndNotice(
		ctx,
		id,
		{ x = trackX, y = y + (trackH - m.textRowH) / 2, w = rightEdge - trackX, h = m.textRowH },
		nil
	)
	return trackH
end

-- The mixer tab's header: tabs, HYPE, MORE and the DECKS disc.
local function addMixerHeader(ctx: Ctx, x: number, y: number, w: number): number
	local m = ctx.m
	local trackH = m.knob + 2 * m.trackPad
	addTabsTrack(ctx, x, y)
	local right = addDecksDisc(ctx, x + w, y, trackH)
	local moreW = addMore(ctx, right, y, trackH)
	addHype(ctx, right - moreW - m.gap, y, trackH)
	return trackH
end

-- The deck tab's cluster as on a player, centred: transport pads, hot cues, jog, fine tempo buttons (touch), tempo fader.
local function addCluster(ctx: Ctx, id: string, x: number, y: number, w: number, h: number, p: Profile)
	local m = ctx.m
	local gridW = 3 * p.Cell + 2 * m.gap
	local gridH = 2 * m.rowH + m.gap
	local hotW = HOT_TABS_COLUMNS * p.Hot + m.gap
	local parts = { gridW, hotW, p.Jog, m.knob }
	if m.fine then
		table.insert(parts, 3, p.Fine)
	end
	local total = p.Gap * (#parts - 1)
	for _, width in parts do
		total += width
	end
	local cx = x + (w - total) / 2
	local function mid(size: number): number
		return y + (h - size) / 2
	end
	addTransport(ctx, id, MixPanelNames.TransportTabs, cx, mid(gridH), p.Cell, false)
	cx += gridW + p.Gap
	addHotPads(ctx, id, cx, mid(gridH), p.Hot, HOT_TABS_COLUMNS)
	cx += hotW + p.Gap
	addJog(ctx, id, cx, mid(p.Jog), p.Jog)
	cx += p.Jog + p.Gap
	if m.fine then
		put(
			ctx,
			deckName(id, DeckPart.TempoFineDown),
			Kind.Button,
			cx,
			mid(gridH),
			p.Fine,
			m.rowH,
			{ text = Text[DeckPart.TempoFineDown] }
		)
		put(ctx, deckName(id, DeckPart.TempoFineUp), Kind.Button, cx, mid(gridH) + m.rowH + m.gap, p.Fine, m.rowH, {
			text = Text[DeckPart.TempoFineUp],
		})
		cx += p.Fine + p.Gap
	end
	put(ctx, deckName(id, DeckPart.TempoFader), Kind.Fader, cx, y, m.knob, h)
end

-- The deck tab's body: the waveform lane, the time row (time, overview, phase readout) and the cluster.
local function addDeckBody(ctx: Ctx, id: string, x: number, y: number, w: number, h: number, p: Profile)
	local m = ctx.m
	local tagW = MixPanelConfig.Units.LaneTag * m.unit + m.gap
	put(ctx, deckName(id, DeckPart.Waveform), Kind.Graphic, x + tagW, y, w - tagW, p.Lane)
	local timeY = y + p.Lane + m.gap
	local timeW = textWidth(m, Text[DeckPart.Time])
	putWord(ctx, deckName(id, DeckPart.Time), x, timeY, m.textRowH, timeW, { text = Text[DeckPart.Time] })
	local readoutW = textWidth(m, Text[Element.PhaseReadout])
	putWord(ctx, Element.PhaseReadout, x + w - readoutW, timeY, m.textRowH, readoutW)
	local overX = x + timeW + m.gap
	local overH = MixPanelConfig.Units.Overview * m.unit
	put(
		ctx,
		deckName(id, DeckPart.Overview),
		Kind.Graphic,
		overX,
		timeY + (m.textRowH - overH) / 2,
		x + w - readoutW - m.gap - overX,
		overH
	)
	local clusterY = timeY + m.textRowH + m.gap
	addCluster(ctx, id, x, clusterY, w, y + h - clusterY, p)
end

-- The mixer tab's body: the strips at the ends, the lanes, phase meter and headphone level between them.
local function addMixerBody(ctx: Ctx, x: number, y: number, w: number, h: number, p: Profile)
	local m = ctx.m
	local stripW = stripWidth(m)
	addStrip(ctx, Deck.A, x, y, h)
	addStrip(ctx, Deck.B, x + w - stripW, y, h)
	local cx, cw = x + stripW + p.Gap, w - 2 * stripW - 2 * p.Gap
	putWord(
		ctx,
		Element.Title,
		cx,
		y,
		m.textRowH,
		math.min(cw, textWidth(m, Text.TitleTabs)),
		{ text = Text.TitleTabs }
	)
	local waveY = y + m.textRowH + m.gap
	put(ctx, deckName(Deck.A, DeckPart.Waveform), Kind.Graphic, cx, waveY, cw, p.Lane)
	local phaseY = waveY + p.Lane + m.unit
	local phaseH = MixPanelConfig.Units.Phase * m.unit
	local readoutW = textWidth(m, Text[Element.PhaseReadout])
	put(ctx, Element.PhaseMeter, Kind.Graphic, cx, phaseY, cw - readoutW - m.gap, phaseH)
	putWord(ctx, Element.PhaseReadout, cx + cw - readoutW, phaseY, phaseH, readoutW)
	put(ctx, deckName(Deck.B, DeckPart.Waveform), Kind.Graphic, cx, phaseY + phaseH + m.unit, cw, p.Lane)
	local levelW = headphoneLevelWidth(m)
	addHeadphoneLevel(ctx, cx + (cw - levelW) / 2, y + h - m.knob, levelW)
end

local function addPinned(ctx: Ctx, x: number, y: number, w: number)
	local m = ctx.m
	local playW = MixPanelConfig.Tabs.PlayWidth
	put(ctx, deckName(Deck.A, DeckPart.Play), Kind.Button, x, y, playW, m.rowH, { text = Text.PlayA })
	put(ctx, deckName(Deck.B, DeckPart.Play), Kind.Button, x + w - playW, y, playW, m.rowH, { text = Text.PlayB })
	addCrossfader(ctx, x + playW + m.gap, y, w - 2 * playW - 2 * m.gap)
end

-- The tabs panel at its design size from the origin, width panelW; returns its height (the board's).
local function buildTabs(ctx: Ctx, tab: string, panelW: number): number
	local m, tabs = ctx.m, MixPanelConfig.Tabs
	local compact = panelW < tabs.Width
	local profile: Profile = if compact then tabs.Compact else tabs.Tablet
	local pad = tabs.Pad
	local inner = panelW - 2 * pad
	put(ctx, Element.Panel, Kind.Container, 0, 0, panelW, tabs.Height)
	local headerH
	if tab == Tab.Mixer then
		headerH = addMixerHeader(ctx, pad, pad, inner)
	else
		headerH = addDeckHeader(ctx, if tab == Tab.DeckA then Deck.A else Deck.B, pad, pad, inner, compact)
	end
	local bodyY = pad + headerH + m.gap
	local pinnedY = tabs.Height - pad - m.rowH
	local bodyH = pinnedY - m.gap - bodyY
	if tab == Tab.Mixer then
		addMixerBody(ctx, pad, bodyY, inner, bodyH, profile)
	else
		local id = if tab == Tab.DeckA then Deck.A else Deck.B
		addDeckBody(ctx, id, pad, bodyY, inner, bodyH, profile)
		if ctx.listDeck == id then
			addList(ctx, deckName(id, DeckPart.TrackList), { x = pad, y = bodyY, w = inner, h = 0 }, bodyH)
		end
	end
	addPinned(ctx, pad, pinnedY, inner)
	return tabs.Height
end

-- ===== Placing =====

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
	return { Low = MixConfig.Wave.Colors.Low, Mid = MixConfig.Wave.Colors.Mid, High = display.Led }
end

-- Moves every entry from the panel's own origin to the screen: scaled, then offset.
local function place(ctx: Ctx, scale: number, ox: number, oy: number): { [string]: Entry }
	local out: { [string]: Entry } = {}
	for name, entry in ctx.entries do
		local r = entry.rect
		out[name] = {
			rect = { x = ox + r.x * scale, y = oy + r.y * scale, w = r.w * scale, h = r.h * scale },
			kind = entry.kind,
			role = entry.role,
			interactive = entry.interactive,
			parent = entry.parent,
			text = entry.text,
			textSize = if entry.textSize ~= nil then entry.textSize * scale else nil,
			cells = entry.cells,
		}
	end
	return out
end

local function finish(ctx: Ctx, input: Input, mode: string, scale: number, origin: { x: number, y: number }): Result
	local elements = place(ctx, scale, origin.x, origin.y)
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

-- The narrowest screen that shows the full panel at scale 1: its width, the screen margin each side, and the DECKS disc
-- column (an edge disc and the gap to the panel) at the right. Under it, or under TabsBelowHeight, the tabs show.
-- The right-edge disc column and its gap to a panel, which both modes keep clear.
local function discColumn(display: Display): number
	return display.ButtonSize + display.ButtonGap
end

-- The tabs panel's room: the width less both margins and the disc column; on a screen where that leaves the compact
-- cluster too little (a landscape phone), the width less the margins, the PhoneCompact board's own full-width panel.
local function tabsRoom(width: number, display: Display): number
	local room = width - 2 * display.ScreenMargin
	local clear = room - discColumn(display)
	return if clear >= MixPanelConfig.Tabs.MinWidth then clear else room
end

local function fullMinWidth(display: Display): number
	return MixPanelConfig.Full.Width + 2 * display.ScreenMargin + discColumn(display)
end

local function isFull(input: Input): boolean
	local view = input.viewport
	return view.w >= fullMinWidth(input.display) and view.h >= MixConfig.Input.TabsBelowHeight
end

-- The hall chat window and the key hint row, in screen px, clear above the panel (the Main board): the key row 8 px over
-- the panel on a keyboard, the chat window top left under the topbar down to 8 px over whichever is lowest above. Both
-- are Kind.Region: rects kept clear for what fills them (the chat window), never drawn by the panel.
local function addClearance(result: Result, input: Input)
	local d, m = input.display, MixPanelConfig
	local panel = result.panel
	local ceiling = panel.y
	if input.kind == InputKind.Mouse then
		local keyH = m.Units.KeyRow * d.Unit
		ceiling = panel.y - d.RowGap - keyH
		result.elements[Element.KeyRow] = {
			rect = { x = panel.x, y = ceiling, w = panel.w, h = keyH },
			kind = Kind.Region,
			role = Role.Plain,
			interactive = false,
		}
		table.insert(result.order, Element.KeyRow)
	end
	local chatH = ceiling - d.RowGap - m.Chat.Top
	if chatH > 0 then
		result.elements[Element.Chat] = {
			rect = { x = d.ScreenMargin, y = m.Chat.Top, w = m.Chat.Width, h = chatH },
			kind = Kind.Region,
			role = Role.Plain,
			interactive = false,
		}
		table.insert(result.order, Element.Chat)
	end
end

local function computeFull(input: Input): Result
	local d, view = input.display, input.viewport
	local ctx = newCtx(d, input.kind == InputKind.Touch, input.listDeck)
	ctx.pickerOpen = input.pickerOpen == true
	local height = buildFull(ctx)
	local scale = math.clamp(view.h / d.ReferenceHeight, 1, d.MaxScale)
	scale = math.min(scale, (view.w - fullMinWidth(d) + MixPanelConfig.Full.Width) / MixPanelConfig.Full.Width)
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	local origin = {
		x = d.ScreenMargin,
		y = view.h - d.ScreenMargin - height * scale,
	}
	local result = finish(ctx, input, Mode.Full, scale, origin)
	addClearance(result, input)
	return result
end

local function computeTabs(input: Input): Result
	local d, view, tabs = input.display, input.viewport, MixPanelConfig.Tabs
	local ctx = newCtx(d, input.kind == InputKind.Touch, input.listDeck)
	ctx.pickerOpen = input.pickerOpen == true
	local room = tabsRoom(view.w, d)
	local panelW = math.min(tabs.Width, room)
	local height = buildTabs(ctx, input.tab, panelW)
	local fitHeight = (view.h - MixPanelConfig.Chat.Top - d.RowGap) / height
	local scale = math.max(1, math.min(room / tabs.Width, fitHeight, d.MaxScale))
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	local origin = { x = d.ScreenMargin + (room - panelW * scale) / 2, y = view.h - d.ScreenMargin - height * scale }
	return finish(ctx, input, Mode.Tabs, scale, origin)
end

local function compute(input: Input): Result
	validate(input)
	if not input.open then
		return closed(input)
	end
	if isFull(input) then
		return computeFull(input)
	end
	return computeTabs(input)
end

return table.freeze({
	compute = compute,
	fullMinWidth = fullMinWidth,
})
