--!strict
-- MixLayoutFull: the hall player DJ panel's full mode at its design size (the Main board, docs/detail-notes/61/dj-ui/):
-- the header (title, HYPE, MORE), the centre wave strip (lanes A and B, their phrase counts and the phase meter), the two decks (screen, hot cue row, pads,
-- jog, tempo fader) either side of the mixer (headphone level, the two strips, the crossfader), and an open LOAD list
-- under the strip over its deck's column. Pure numbers, no Roblox API; requires MixLayoutCtx, MixLayoutDeck, MixLayoutOverlays,
-- MixLayoutParts, MixNames, MixPanelConfig, MixPanelNames and MixStripConfig.
--   buildFull(ctx) -> height   the panel from the origin at scale 1, MixPanelConfig.Full.Width by Full.Height (taller only
--                              if its columns need it); sets the panel's height. The header's title row is the Main
--                              board's slot (Text[Element.Title] at its estimate), grown to ctx.title's measured width
--                              up to the room the header's other words leave (SONG, TURN CAP, HYPE and MORE, a section
--                              gap apart); past that the view cuts its words (MixPanelText). The header's tag
--                              (Element.LineNotice) takes the span from TURN CAP to HYPE
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutFull. Tested through tests/mix_panel_layout.luau.
local MixLayoutCtx = require("./MixLayoutCtx")
local MixLayoutDeck = require("./MixLayoutDeck")
local MixLayoutOverlays = require("./MixLayoutOverlays")
local MixLayoutParts = require("./MixLayoutParts")
local MixNames = require("./MixNames")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")
local MixStripConfig = require("./MixStripConfig")

local Element, DeckPart, Kind, Text =
	MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.Kind, MixPanelNames.Text
local Deck = MixNames.Deck
local Tone, Align = MixPanelNames.Tone, MixPanelNames.Align
local put, putWord, textWidth, deckName =
	MixLayoutCtx.put, MixLayoutCtx.putWord, MixLayoutCtx.textWidth, MixLayoutCtx.deckName
local addHype, addMore, addAir = MixLayoutParts.addHype, MixLayoutParts.addMore, MixLayoutParts.addAir
local addLineNotice = MixLayoutParts.addLineNotice
local addTrackAndNotice, addStrip = MixLayoutParts.addTrackAndNotice, MixLayoutParts.addStrip
local stripWidth, stripMinHeight = MixLayoutParts.stripWidth, MixLayoutParts.stripMinHeight
local addHeadphoneLevel, headphoneLevelWidth = MixLayoutParts.addHeadphoneLevel, MixLayoutParts.headphoneLevelWidth
local addTaggedCrossfader, addTempoColumn = MixLayoutParts.addTaggedCrossfader, MixLayoutParts.addTempoColumn
local addJog = MixLayoutParts.addJog
local addDeckControls = MixLayoutDeck.addFullControls
local addReading, addDeckReadings = MixLayoutParts.addReading, MixLayoutParts.addDeckReadings
local readingWidth = MixLayoutParts.readingWidth
local addWaveStrip = MixLayoutParts.addWaveStrip
local addList, coverUnder = MixLayoutOverlays.addList, MixLayoutOverlays.coverUnder
local FULL_TRANSPORT_ROWS = 3 -- the full panel's transport pads: two columns of three

type Ctx = MixLayoutCtx.Ctx
type Metrics = MixLayoutCtx.Metrics

local function screenHeight(m: Metrics): number
	return 2 * m.textRowH + 2 * m.unit + MixStripConfig.OverviewH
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
	local nameW = textWidth(m, Text[DeckPart.Name], m.valueSize)
	putWord(ctx, deckName(id, DeckPart.Name), x, y, m.textRowH, nameW, {
		parent = screen,
		text = Text[DeckPart.Name],
		tone = Tone.Value,
	})
	local airW = addAir(ctx, id, x + w, y, m.textRowH, screen)
	local trackX = x + nameW + m.gap
	addTrackAndNotice(
		ctx,
		id,
		{ x = trackX, y = y, w = x + w - airW - m.gap - trackX, h = m.textRowH },
		screen,
		nil,
		x + w
	)
	local readY = y + m.textRowH + m.unit
	addDeckReadings(ctx, id, x, readY, m.textRowH, screen)
	local timeW = textWidth(m, Text[DeckPart.Time], m.valueSize)
	putWord(ctx, deckName(id, DeckPart.Time), x + w - timeW, readY, m.textRowH, timeW, {
		parent = screen,
		text = Text[DeckPart.Time],
		tone = Tone.Value,
		align = Align.Right,
	})
	local overH = MixStripConfig.OverviewH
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
	local clusterY = hotY + m.rowH + m.gap
	local clusterH = y + h - clusterY
	local gridW, gridH = transportFullWidth(m), transportFullHeight(m)
	addDeckControls(ctx, id, x, hotY, w, clusterY + (clusterH - gridH) / 2, MixPanelConfig.Full.TransportCell)
	local jog = math.min(w - gridW - m.knob - 2 * m.gap, clusterH)
	addJog(ctx, id, x + gridW + m.gap, clusterY + (clusterH - jog) / 2, jog)
	addTempoColumn(ctx, id, x + w - m.knob, clusterY, clusterH)
end

local function addFullMixer(ctx: Ctx, x: number, y: number, w: number, h: number)
	local m = ctx.m
	local levelW = headphoneLevelWidth(m)
	addHeadphoneLevel(ctx, x + (w - levelW) / 2, y, levelW)
	local stripY = y + m.knob + m.gap
	local stripH = h - 2 * (m.knob + m.gap)
	addStrip(ctx, Deck.A, x + m.gap, stripY, stripH)
	addStrip(ctx, Deck.B, x + w - m.gap - stripWidth(m), stripY, stripH)
	addTaggedCrossfader(ctx, x + m.gap, y + h - m.rowH, w - 2 * m.gap)
	-- the column's hairlines left and right (the Main board's 18% rules)
	put(ctx, Element.MixerRuleLeft, Kind.Graphic, x, y, m.hairline, h)
	put(ctx, Element.MixerRuleRight, Kind.Graphic, x + w - m.hairline, y, m.hairline, h)
end

local function addFullHeader(ctx: Ctx, x: number, y: number, w: number)
	local m = ctx.m
	local moreW = addMore(ctx, x + w, y, m.knob)
	local hypeW = addHype(ctx, x + w - moreW - m.gap, y, m.knob)
	local title = ctx.title
	local words = if title ~= nil then title.words else Text[Element.Title]
	-- the board's slot, grown to the title's measured width up to the room the header's other words leave
	local slot = textWidth(m, Text[Element.Title], m.valueSize)
	local readings = readingWidth(m, { label = Element.SongLabel, value = Element.Song })
		+ m.section
		+ readingWidth(m, { label = Element.CapLabel, value = Element.Cap })
	local room = w - moreW - m.gap - hypeW - 3 * m.section - readings
	local titleW = math.max(slot, math.min(if title ~= nil then title.width else slot, room))
	putWord(ctx, Element.Title, x, y, m.knob, titleW, { text = words, tone = Tone.Value })
	local songRight = addReading(
		ctx,
		{ label = Element.SongLabel, value = Element.Song },
		{ label = Element.SongLabel, value = Element.Song },
		x + titleW + m.section,
		y,
		m.knob,
		nil
	)
	local capRight = addReading(
		ctx,
		{ label = Element.CapLabel, value = Element.Cap },
		{ label = Element.CapLabel, value = Element.Cap },
		songRight + m.section,
		y,
		m.knob,
		nil
	)
	-- the tag: what the title, SONG and TURN CAP leave before HYPE
	addLineNotice(ctx, capRight + m.section, x + w - moreW - m.gap - hypeW - m.section, y, m.knob)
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
	local lanesH = addWaveStrip(ctx, pad, lanesY, inner, MixStripConfig.Profile.Desktop)
	local bodyY = lanesY + lanesH + m.gap
	local mixerMin = 2 * (m.knob + m.gap) + stripMinHeight(m)
	-- the Main board's height, the body taking what the rows over it leave; never under what its columns need
	local bodyH = math.max(full.Height - pad - bodyY, deckMinHeight(m), mixerMin)
	local deckX = { [Deck.A] = pad, [Deck.B] = pad + deckW + 2 * m.section + full.MixerWidth }
	addFullDeck(ctx, Deck.A, deckX[Deck.A], bodyY, deckW, bodyH)
	addFullMixer(ctx, pad + deckW + m.section, bodyY, full.MixerWidth, bodyH)
	addFullDeck(ctx, Deck.B, deckX[Deck.B], bodyY, deckW, bodyH)
	local open = ctx.listDeck
	if open ~= nil then
		-- over the deck's whole column (the States board's 358 px deck column), under the strip, which stays whole
		local list = deckName(open, DeckPart.TrackList)
		addList(ctx, list, { x = deckX[open], y = bodyY, w = deckW, h = 0 }, bodyH)
		coverUnder(ctx, list)
	end
	local height = bodyY + bodyH + pad
	ctx.entries[Element.Panel].rect.h = height
	return height
end

return table.freeze({
	buildFull = buildFull,
})
