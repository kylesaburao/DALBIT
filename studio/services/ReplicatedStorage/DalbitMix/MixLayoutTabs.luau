--!strict
-- MixLayoutTabs: the hall player DJ panel's tabs mode at its design size (the Tablet and PhoneCompact boards,
-- docs/detail-notes/61/dj-ui/): the DECK A, MIXER and DECK B tabs track with the DECKS disc, a deck tab (its header with
-- the track title, BPM and TEMPO on the Tablet board, and the air tag; lanes A and B, the time row (with BPM and TEMPO on
-- the PhoneCompact board) and cluster, and
-- its LOAD list over the body) or the mixer tab (HYPE and MORE; the strips at the ends, SONG, the lanes, phase meter and
-- headphone level between them), and both PLAY buttons and the crossfader pinned along the bottom. Pure numbers, no Roblox
-- API; requires MixLayoutCtx, MixLayoutOverlays, MixLayoutParts, MixNames, MixPanelClientConfig, MixPanelConfig and
-- MixPanelNames.
--   buildTabs(ctx, tab, panelW, panelH) -> height   the panel from the origin at scale 1, panelW wide and panelH tall
--                                           (MixPanelFit.tabsHeight's): the Tablet board's profile, or the PhoneCompact
--                                           board's (MixPanelConfig.Tabs.Compact) when panelW is under Tabs.Width
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutTabs. Tested through tests/mix_panel_layout.luau.
local MixLayoutCtx = require("./MixLayoutCtx")
local MixLayoutOverlays = require("./MixLayoutOverlays")
local MixLayoutParts = require("./MixLayoutParts")
local MixNames = require("./MixNames")
local MixPanelClientConfig = require("./MixPanelClientConfig")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")

local Element, DeckPart, Tab, Kind =
	MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.Tab, MixPanelNames.Kind
local Text, Tone, Role = MixPanelNames.Text, MixPanelNames.Tone, MixPanelNames.Role
local Deck = MixNames.Deck
local put, putWord, textWidth, chipWidth =
	MixLayoutCtx.put, MixLayoutCtx.putWord, MixLayoutCtx.textWidth, MixLayoutCtx.chipWidth
local deckName = MixLayoutCtx.deckName
local addHype, addMore, addAir = MixLayoutParts.addHype, MixLayoutParts.addMore, MixLayoutParts.addAir
local addTrackAndNotice, addStrip, stripWidth =
	MixLayoutParts.addTrackAndNotice, MixLayoutParts.addStrip, MixLayoutParts.stripWidth
local addHeadphoneLevel, headphoneLevelWidth = MixLayoutParts.addHeadphoneLevel, MixLayoutParts.headphoneLevelWidth
local stripMinHeight = MixLayoutParts.stripMinHeight
local addCrossfader, addTransport = MixLayoutParts.addCrossfader, MixLayoutParts.addTransport
local addHotPads, addJog = MixLayoutParts.addHotPads, MixLayoutParts.addJog
local addReading, addDeckReadings = MixLayoutParts.addReading, MixLayoutParts.addDeckReadings
local addLaneStack, addTempoFader = MixLayoutParts.addLaneStack, MixLayoutParts.addTempoFader
local deckReadingsWidth, addPhaseReadout = MixLayoutParts.deckReadingsWidth, MixLayoutParts.addPhaseReadout
local addList = MixLayoutOverlays.addList
local HOT_TABS_COLUMNS = 2 -- the tabs' hot cues: two columns of two
local TRANSPORT_TABS_COLUMNS = 3 -- the tabs' transport pads: three columns (CUE spans two)

type Ctx = MixLayoutCtx.Ctx
type Profile = MixLayoutCtx.Profile

local TABS = table.freeze({ Element.TabDeckA, Element.TabMixer, Element.TabDeckB })
local TAB_ELEMENT: { [string]: string } =
	table.freeze({ [Tab.DeckA] = Element.TabDeckA, [Tab.Mixer] = Element.TabMixer, [Tab.DeckB] = Element.TabDeckB })

-- The track of three tabs at (x, y), the shown tab's TabSelected; returns its right edge.
local function addTabsTrack(ctx: Ctx, x: number, y: number, shown: string): number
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
		put(ctx, name, Kind.Button, tx, y + m.trackPad, tabW, m.rowH, {
			parent = Element.Tabs,
			text = Text[name],
			role = if name == shown then Role.TabSelected else Role.Tab,
		})
		tx += tabW + m.trackPad
	end
	return x + trackW
end

local function addDecksDisc(ctx: Ctx, right: number, y: number, band: number): number
	local m = ctx.m
	put(
		ctx,
		Element.DecksDisc,
		Kind.Button,
		right - m.knob,
		y + (band - m.knob) / 2,
		m.knob,
		m.knob,
		{ role = Role.Strong }
	)
	return right - m.knob - m.gap
end

-- The deck tab's header: tabs, the track title, BPM and TEMPO (tablet only), the air tag and the DECKS disc.
local function addDeckHeader(ctx: Ctx, id: string, x: number, y: number, w: number, compact: boolean): number
	local m = ctx.m
	local trackH = m.knob + 2 * m.trackPad
	local tabsRight = addTabsTrack(ctx, x, y, TAB_ELEMENT[if id == Deck.A then Tab.DeckA else Tab.DeckB])
	local right = addDecksDisc(ctx, x + w, y, trackH)
	local rightEdge = right - addAir(ctx, id, right, y, trackH, nil) - m.gap
	local noticeRight = right
	if not compact then
		local readingsW = deckReadingsWidth(m)
		addDeckReadings(ctx, id, rightEdge - readingsW, y, trackH, nil)
		rightEdge -= readingsW + m.gap
	end
	local trackX = tabsRight + m.gap
	addTrackAndNotice(
		ctx,
		id,
		{ x = trackX, y = y + (trackH - m.textRowH) / 2, w = rightEdge - trackX, h = m.textRowH },
		nil,
		Tone.Value,
		noticeRight
	)
	return trackH
end

-- The mixer tab's header: tabs, HYPE, MORE and the DECKS disc.
local function addMixerHeader(ctx: Ctx, x: number, y: number, w: number): number
	local m = ctx.m
	local trackH = m.knob + 2 * m.trackPad
	addTabsTrack(ctx, x, y, TAB_ELEMENT[Tab.Mixer])
	local right = addDecksDisc(ctx, x + w, y, trackH)
	local moreW = addMore(ctx, right, y, trackH)
	addHype(ctx, right - moreW - m.gap, y, trackH)
	return trackH
end

-- The deck tab's cluster as on a player, from the content's left edge to its right: transport pads, hot cues, jog, fine
-- tempo buttons (touch), tempo fader, the profile's Gap apart. The transport cells take the width the rest leave (never
-- under the profile's Cell), so the grid starts on the content edge and the tempo fader ends on the right one. Returns
-- the right edge of each column, left to right.
local function addCluster(ctx: Ctx, id: string, x: number, y: number, w: number, h: number, p: Profile): { number }
	local m = ctx.m
	local gridH = 2 * m.rowH + m.gap
	local hotW = HOT_TABS_COLUMNS * p.Hot + m.gap
	local rest = { hotW, p.Jog, m.knob }
	if m.fine then
		table.insert(rest, 3, p.Fine)
	end
	local restW = p.Gap * #rest
	for _, width in rest do
		restW += width
	end
	local cell = math.max(p.Cell, (w - restW - (TRANSPORT_TABS_COLUMNS - 1) * m.gap) / TRANSPORT_TABS_COLUMNS)
	local gridW = TRANSPORT_TABS_COLUMNS * cell + (TRANSPORT_TABS_COLUMNS - 1) * m.gap
	local edges: { number } = {}
	local cx = x
	local function mid(size: number): number
		return y + (h - size) / 2
	end
	addTransport(ctx, id, MixPanelNames.TransportTabs, cx, mid(gridH), cell, false)
	cx += gridW
	table.insert(edges, cx)
	cx += p.Gap
	addHotPads(ctx, id, cx, mid(gridH), p.Hot, HOT_TABS_COLUMNS)
	cx += hotW
	table.insert(edges, cx)
	cx += p.Gap
	addJog(ctx, id, cx, mid(p.Jog), p.Jog)
	cx += p.Jog
	table.insert(edges, cx)
	cx += p.Gap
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
		cx += p.Fine
		table.insert(edges, cx)
		cx += p.Gap
	end
	addTempoFader(ctx, id, cx, y, h)
	table.insert(edges, cx + m.knob)
	return edges
end

-- The deck tab's body: the lanes A and B, tagged (the Tablet, PhoneDeck and PhoneCompact boards), the time row (time, BPM
-- and TEMPO on the compact profile, then the overview RowGap after them, the phase readout) and the cluster; returns the
-- cluster's column edges (addCluster's).
local function addDeckBody(
	ctx: Ctx,
	id: string,
	x: number,
	y: number,
	w: number,
	h: number,
	p: Profile,
	compact: boolean
): { number }
	local m = ctx.m
	local timeY = y + addLaneStack(ctx, x, y, w, p.Lane, false) + m.unit
	local timeW = textWidth(m, Text[DeckPart.Time], m.valueSize)
	putWord(ctx, deckName(id, DeckPart.Time), x, timeY, m.textRowH, timeW, {
		text = Text[DeckPart.Time],
		tone = Tone.Value,
	})
	local readoutW = addPhaseReadout(ctx, x + w, timeY, m.textRowH)
	local overX = x + timeW + m.gap
	if compact then
		overX = addDeckReadings(ctx, id, overX, timeY, m.textRowH, nil) + m.gap
	end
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
	local clusterY = timeY + m.textRowH + m.unit
	return addCluster(ctx, id, x, clusterY, w, y + h - clusterY, p)
end

-- The mixer tab's body: the strips at the ends, the lanes, phase meter and headphone level between them. The strips stand
-- low enough that their knobs' centre-click marks (MixPanelClientConfig.Look.KnobClickRise over a dial) keep
-- TargetSpacing from the header's tab track and disc above them, as far as the body's room over stripMinHeight allows.
local function addMixerBody(ctx: Ctx, x: number, y: number, w: number, h: number, p: Profile)
	local m = ctx.m
	local stripW = stripWidth(m)
	local tickRoom = m.targetSpacing + MixPanelClientConfig.Look.KnobClickRise - m.unit
	local drop = math.clamp(tickRoom, 0, math.max(0, h - stripMinHeight(m)))
	addStrip(ctx, Deck.A, x, y + drop, h - drop)
	addStrip(ctx, Deck.B, x + w - stripW, y + drop, h - drop)
	local cx, cw = x + stripW + p.Gap, w - 2 * stripW - 2 * p.Gap
	addReading(
		ctx,
		{ label = Element.SongLabel, value = Element.Song },
		{ label = Element.SongLabel, value = Element.Song },
		cx,
		y,
		m.textRowH,
		nil
	)
	addLaneStack(ctx, cx, y + m.textRowH + m.gap, cw, p.Lane, true)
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

-- The tabs panel at its design size from the origin, panelW by panelH; returns its height.
local function buildTabs(ctx: Ctx, tab: string, panelW: number, panelH: number): number
	local m, tabs = ctx.m, MixPanelConfig.Tabs
	local compact = panelW < tabs.Width
	local profile: Profile = if compact then tabs.Compact else tabs.Tablet
	local pad = tabs.Pad
	local inner = panelW - 2 * pad
	put(ctx, Element.Panel, Kind.Container, 0, 0, panelW, panelH)
	local headerH
	if tab == Tab.Mixer then
		headerH = addMixerHeader(ctx, pad, pad, inner)
	else
		headerH = addDeckHeader(ctx, if tab == Tab.DeckA then Deck.A else Deck.B, pad, pad, inner, compact)
	end
	-- the boards' 5 px between the rows, on the grid: one Kit.Display.Unit, so two lanes and the cluster fit a deck tab;
	-- the body ends TargetSpacing over the pinned row, so no control (nor the LOAD list over them) crowds PLAY
	local bodyY = pad + headerH + m.unit
	local pinnedY = panelH - pad - m.rowH
	local bodyH = pinnedY - m.targetSpacing - bodyY
	if tab == Tab.Mixer then
		addMixerBody(ctx, pad, bodyY, inner, bodyH, profile)
	else
		local id = if tab == Tab.DeckA then Deck.A else Deck.B
		local edges = addDeckBody(ctx, id, pad, bodyY, inner, bodyH, profile, compact)
		if ctx.listDeck == id then
			-- the LOAD list over the lanes and the cluster's first columns: at least List.Width wide, its right edge on a
			-- column's, so it covers each control under it whole or none of it
			local right = pad + inner
			for _, edge in edges do
				if edge - pad >= MixPanelConfig.List.Width then
					right = math.min(right, edge)
					break
				end
			end
			addList(ctx, deckName(id, DeckPart.TrackList), { x = pad, y = bodyY, w = right - pad, h = 0 }, bodyH)
		end
	end
	addPinned(ctx, pad, pinnedY, inner)
	return panelH
end

return table.freeze({
	buildTabs = buildTabs,
})
