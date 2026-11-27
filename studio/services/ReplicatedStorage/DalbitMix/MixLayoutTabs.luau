--!strict
-- MixLayoutTabs: the hall player DJ panel's tabs mode at its design size (the Tablet and PhoneCompact boards,
-- docs/detail-notes/61/dj-ui/): the DECK A, MIXER and DECK B tabs track with the DECKS disc, the centre wave strip under the
-- header on every tab (lanes A and B, their phrase counts, the phase meter), then a deck tab (its header with the track
-- title, TOOLS and the air tag; a deck holder's line notice takes the title's place; the time row (time, BPM and TEMPO) with
-- the slim overview, the cluster, and its LOAD list under the strip) or the mixer tab (SONG, HYPE and MORE in the header, a deck holder's line notice from the tabs to HYPE, taking SONG's place; the
-- strips at the ends with their knobs four across, the headphone level between them), and both PLAY buttons and the
-- crossfader pinned along the bottom. Pure numbers, no Roblox
-- API; requires MixLayoutCtx, MixLayoutDeck, MixLayoutOverlays, MixLayoutParts, MixNames, MixPanelConfig, MixStripConfig and
-- MixPanelNames.
--   A deck tab's header holds TOOLS beside the air tag (BACK while ctx.tools has the deck's page open, MixLayoutDeck).
--   buildTabs(ctx, tab, panelW, panelH) -> height   the panel from the origin at scale 1, panelW wide and panelH tall
--                                           (MixPanelFit.tabsHeight's): the Tablet board's profile, or the PhoneCompact
--                                           board's (MixPanelConfig.Tabs.Compact) when panelW is under Tabs.Width
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutTabs. Tested through tests/mix_panel_layout.luau.
local MixLayoutCtx = require("./MixLayoutCtx")
local MixLayoutDeck = require("./MixLayoutDeck")
local MixLayoutOverlays = require("./MixLayoutOverlays")
local MixLayoutParts = require("./MixLayoutParts")
local MixNames = require("./MixNames")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")
local MixStripConfig = require("./MixStripConfig")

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
local addHeadphoneLevelStacked, addLineNotice = MixLayoutParts.addHeadphoneLevelStacked, MixLayoutParts.addLineNotice
local addCrossfader, addJog = MixLayoutParts.addCrossfader, MixLayoutParts.addJog
local addTabsControls, addToolsToggle = MixLayoutDeck.addTabsControls, MixLayoutDeck.addToolsToggle
local addReading, addDeckReadings = MixLayoutParts.addReading, MixLayoutParts.addDeckReadings
local readingWidth = MixLayoutParts.readingWidth
local addWaveStrip, addTempoFader = MixLayoutParts.addWaveStrip, MixLayoutParts.addTempoFader
local addList, coverUnder = MixLayoutOverlays.addList, MixLayoutOverlays.coverUnder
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

-- The deck tab's header: tabs, the track title, TOOLS, the air tag and the DECKS disc (BPM and TEMPO are in the time row).
local function addDeckHeader(ctx: Ctx, id: string, x: number, y: number, w: number): number
	local m = ctx.m
	local trackH = m.knob + 2 * m.trackPad
	local tabsRight = addTabsTrack(ctx, x, y, TAB_ELEMENT[if id == Deck.A then Tab.DeckA else Tab.DeckB])
	local right = addDecksDisc(ctx, x + w, y, trackH)
	local rightEdge = right - addAir(ctx, id, right, y, trackH, nil) - m.gap
	rightEdge -= addToolsToggle(ctx, id, rightEdge, y, trackH) + m.gap
	local noticeRight = right
	local trackX = tabsRight + m.gap
	-- a deck holder's line notice takes the track title's place (the title row hides while it shows)
	addLineNotice(ctx, trackX, rightEdge, y, trackH)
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
	local tabsRight = addTabsTrack(ctx, x, y, TAB_ELEMENT[Tab.Mixer])
	local right = addDecksDisc(ctx, x + w, y, trackH)
	local moreW = addMore(ctx, right, y, trackH)
	local hypeW = addHype(ctx, right - moreW - m.gap, y, trackH)
	local song = { label = Element.SongLabel, value = Element.Song }
	local songX = right - moreW - m.gap - hypeW - m.section - readingWidth(m, song)
	addReading(ctx, song, song, songX, y, trackH, nil)
	-- it takes SONG's place too (the reading hides while the tag shows), so the longest words fit the narrowest phone
	addLineNotice(ctx, tabsRight + m.gap, right - moreW - m.gap - hypeW - m.section, y, trackH)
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
	local gridAt = { x = cx, y = mid(gridH), cell = cell }
	cx += gridW
	table.insert(edges, cx)
	cx += p.Gap
	addTabsControls(ctx, id, gridAt, { x = cx, w = hotW, columns = HOT_TABS_COLUMNS })
	cx += hotW
	table.insert(edges, cx)
	cx += p.Gap
	-- never taller than the cluster, so it keeps TargetSpacing from the pinned row under it
	local jog = math.min(p.Jog, h)
	addJog(ctx, id, cx + (p.Jog - jog) / 2, mid(jog), jog)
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

-- The deck tab's body from the strip's foot: the time row (time, BPM and TEMPO, then the slim
-- overview) and the cluster, a unit between the rows or less where the cluster's two rows of pads would not otherwise fit
-- (the 315 px compact panel); returns the cluster's column edges (addCluster's).
local function addDeckBody(ctx: Ctx, id: string, x: number, y: number, w: number, h: number, p: Profile): { number }
	local m = ctx.m
	local rowsH = 2 * m.rowH + m.gap
	local between = math.clamp((h - m.textRowH - rowsH) / 2, 0, m.unit)
	local timeY = y + between
	local timeW = textWidth(m, Text[DeckPart.Time], m.valueSize)
	putWord(ctx, deckName(id, DeckPart.Time), x, timeY, m.textRowH, timeW, {
		text = Text[DeckPart.Time],
		tone = Tone.Value,
	})
	local overX = x + timeW + m.gap
	overX = addDeckReadings(ctx, id, overX, timeY, m.textRowH, nil) + m.gap
	local overH = MixStripConfig.OverviewH
	put(
		ctx,
		deckName(id, DeckPart.Overview),
		Kind.Graphic,
		overX,
		timeY + (m.textRowH - overH) / 2,
		x + w - overX,
		overH
	)
	local clusterY = timeY + m.textRowH + between
	return addCluster(ctx, id, x, clusterY, w, y + h - clusterY, p)
end

-- The mixer tab's body: the strips at the ends, their knobs four across, and the headphone level between them.
local function addMixerBody(ctx: Ctx, x: number, y: number, w: number, h: number, p: Profile)
	local m = ctx.m
	local columns = #MixPanelNames.KnobOrder
	local stripW = stripWidth(m, columns)
	addStrip(ctx, Deck.A, x, y, h, columns)
	addStrip(ctx, Deck.B, x + w - stripW, y, h, columns)
	addHeadphoneLevelStacked(ctx, x + stripW + p.Gap, y, w - 2 * stripW - 2 * p.Gap)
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
		headerH = addDeckHeader(ctx, if tab == Tab.DeckA then Deck.A else Deck.B, pad, pad, inner)
	end
	-- the wave strip under the header on every tab (one slot, one height), a unit between the rows; the body under it ends
	-- TargetSpacing over the pinned row, so no control (nor the LOAD list over them) crowds PLAY
	local stripY = pad + headerH + m.unit
	local stripH = addWaveStrip(ctx, pad, stripY, inner, MixStripConfig.Profile.Phone)
	local stripFoot = stripY + stripH
	local bodyY = stripFoot + m.unit
	local pinnedY = panelH - pad - m.rowH
	local bodyH = pinnedY - m.targetSpacing - bodyY
	if tab == Tab.Mixer then
		addMixerBody(ctx, pad, bodyY, inner, bodyH, profile)
	else
		local id = if tab == Tab.DeckA then Deck.A else Deck.B
		local edges = addDeckBody(ctx, id, pad, stripFoot, inner, bodyH + m.unit, profile)
		if ctx.listDeck == id then
			-- the LOAD list under the strip over the time row and the cluster's first columns: at least List.Width wide, its
			-- right edge on a column's, so it covers each control under it whole or none of it
			local right = pad + inner
			for _, edge in edges do
				if edge - pad >= MixPanelConfig.List.Width then
					right = math.min(right, edge)
					break
				end
			end
			local list = deckName(id, DeckPart.TrackList)
			addList(ctx, list, { x = pad, y = bodyY, w = right - pad, h = 0 }, bodyH)
			coverUnder(ctx, list)
		end
	end
	addPinned(ctx, pad, pinnedY, inner)
	return panelH
end

return table.freeze({
	buildTabs = buildTabs,
})
