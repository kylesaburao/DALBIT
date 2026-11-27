--!strict
-- MixPanelNames: the hall player DJ panel's element names, its words, the gamepad focus rows and the focus graph, all
-- as data. Pure Luau, no Roblox API; requires MixConfig, MixNames and MixStripConfig.
--   Element     the panel's shared elements (Panel, Title, Tabs, Crossfader, ...)
--   DeckPart    a deck's parts (TrackList is its LOAD list over the deck's column, Screen, Lane (its wave strip lane), Jog, Play, TempoFader, ...); PadPart(i) names a hot cue pad
--   ChannelPart a channel strip's parts (High, Mid, Low, Filter, Fader, Meter)
--   Tab, Mode, InputKind, Kind   the tab, layout mode, input kind and element kind names
--   Names.deck(id, part), Names.channel(id, part)   an element's name for one deck or channel
--   Names.displayTitle(name)   a library track's name without its trailing parenthesised library and artist credit
--   Words       format words: the BRAKE length's (BrakePart, BrakeOne, BrakeMany) and the LOOP pad's (Loop)
--   JumpArrow   the jump pads by part: true when the arrow drawn on it points left
--   Text        the longest words each element holds (upper case, no middle dot), what the layout sizes against
--   TransportFull, TransportTabs   a deck's transport pads by column (full, six) or by row (tabs, five); TransportTabsSpan the
--               cells a tabs pad spans (CUE two); KnobOrder the knobs' order
--   Tone, Align a text's tier (Value or Label) and its alignment in its rect
--   Role        what a button means to the house colours (Plain, Danger, Tertiary, Strong, Pad, Tab, TabSelected);
--               MixPanelInk maps a role to its look
--   focusColumns / focusGraph   the D-pad grid (dj-workflow.md "The inputs"): deck A, channel A, the crossfader and the
--               panel's own controls, channel B, deck B; a column is rows, a row is names left to right
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelNames. Tested by tests/mix_panel_layout.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixStripConfig = require("./MixStripConfig")

local Deck = MixNames.Deck
local SEPARATOR = "."
local DECK_PREFIX = "Deck"
local CHANNEL_PREFIX = "Channel"
local PAD_PREFIX = "Pad"
local PERCENT = 100
-- the tempo fader's end words: the range in whole percent, signed (the boards' -8 and +8)
local RANGE_WORDS = table.freeze({ Top = "%d", Foot = "%+d" })
local TEMPO_REACH = math.round(MixConfig.Tempo.Range * PERCENT)

export type Links = { Up: string?, Down: string?, Left: string?, Right: string? }
export type Graph = { [string]: Links }
export type Present = { [string]: boolean }

local Element = table.freeze({
	Panel = "Panel",
	Title = "Title",
	SongLabel = "SongLabel",
	Song = "Song",
	CapLabel = "CapLabel",
	Cap = "Cap",
	LineNotice = "LineNotice", -- a deck holder's line notice (LEAVE THE DECKS FIRST), the header's tag
	Tabs = "Tabs",
	TabDeckA = "TabDeckA",
	TabMixer = "TabMixer",
	TabDeckB = "TabDeckB",
	DecksDisc = "DecksDisc",
	More = "More",
	MoreMenu = "MoreMenu",
	MoreInvite = "MoreInvite",
	MoreLeave = "MoreLeave",
	GuestPicker = "GuestPicker",
	HeadphoneLevel = "HeadphoneLevel",
	Hype = "Hype",
	PhaseMeter = "PhaseMeter",
	PhaseReadout = "PhaseReadout",
	Crossfader = "Crossfader",
	MixerRuleLeft = "MixerRuleLeft", -- the full panel's hairlines either side of the mixer column
	MixerRuleRight = "MixerRuleRight",
	Chat = "Chat",
	KeyRow = "KeyRow",
})

local DeckPart = table.freeze({
	Screen = "Screen",
	Name = "Name",
	TrackRow = "TrackRow",
	Air = "Air",
	Notice = "Notice",
	TrackList = "TrackList",
	BpmLabel = "BpmLabel",
	Bpm = "Bpm",
	TempoLabel = "TempoLabel",
	Tempo = "Tempo",
	Time = "Time",
	Jog = "Jog",
	Lane = "Lane", -- the deck's lane of the centre wave strip (MixStripLayout)
	LaneTag = "LaneTag", -- the deck's letter at its lane's left
	PhraseHint = "PhraseHint", -- TO PHRASE, in the strip's right gutter beside the deck's lane
	PhraseCount = "PhraseCount", -- the beats to the deck's next phrase, after its hint
	PhaseTag = "PhaseTag", -- the deck's letter at its end of the strip's phase meter
	CrossTag = "CrossTag", -- the deck's letter at its end of the full panel's crossfader
	Overview = "Overview",
	Load = "Load",
	Cue = "Cue",
	Play = "Play",
	Sync = "Sync",
	-- the beat grid's controls (MixGridRules): LOOP is on the deck face, the rest on its TOOLS page
	Size = "Size", -- cycles the deck's shared size (MixConfig.Grid.Sizes); LOOP and the jump arrows use it
	Loop = "Loop", -- LOOP at the shared size: its words carry the number
	Tools = "Tools", -- opens the deck's TOOLS page; reads BACK while it is open on a phone
	Back = "Back", -- closes the TOOLS page, where LOAD stands on the full panel
	Halve = "Halve",
	Double = "Double",
	JumpBack = "JumpBack",
	JumpFwd = "JumpFwd",
	Quantize = "Quantize",
	TempoFader = "TempoFader",
	TempoTop = "TempoTop", -- the tempo fader's top word: -Tempo.Range in percent
	TempoFoot = "TempoFoot", -- its foot word: +Tempo.Range in percent
	TempoFineDown = "TempoFineDown",
	TempoFineUp = "TempoFineUp",
	Brake = "Brake",
	BrakeLength = "BrakeLength", -- cycles the BRAKE length (MixConfig.Brake.Beats); its words name the length
	Key = "Key", -- KEY: the deck's key lock, lit while on
})

local ChannelPart = table.freeze({
	High = "High",
	Mid = "Mid",
	Low = "Low",
	Filter = "Filter",
	Headphone = "Headphone",
	Fader = "Fader",
	Meter = "Meter",
	Tag = "Tag", -- the channel's deck letter under its fader
	Region = "Region", -- a rect kept clear for another system (the hall chat window, the key hint row): never drawn
})

local Tab = table.freeze({ DeckA = "DeckA", Mixer = "Mixer", DeckB = "DeckB" })
local Mode = table.freeze({ Full = "full", Tabs = "tabs" })
local InputKind = table.freeze({ Mouse = "mouse", Touch = "touch", Gamepad = "gamepad" })
local Kind = table.freeze({
	Container = "Container", -- holds other elements (they name it as parent); may overlap them
	Overlay = "Overlay", -- opens over the panel (the MORE menu), so it may overlap what is under it
	Button = "Button",
	Knob = "Knob",
	Fader = "Fader",
	Jog = "Jog",
	Text = "Text",
	Graphic = "Graphic",
	Meter = "Meter",
	Region = "Region", -- a rect kept clear for another system (the hall chat window, the key hint row): never drawn
})

-- A text's tier (the boards): a Value at Kit.Display.ChipTextSize in Primary, a Label (the word naming a value or a control) at
-- LabelTextSize in Secondary; a text with no tone is at LabelTextSize in Primary (a track title in the full panel, a tag).
local Tone = table.freeze({ Value = "Value", Label = "Label" })
-- A text's alignment in its rect; a text with none is left-aligned.
local Align = table.freeze({ Left = "Left", Right = "Right", Center = "Center" })

-- What a button means to the house colours (MixPanelInk maps a role to its look, the client to its tokens): Plain a key
-- (Secondary), Danger, Tertiary (MORE: words only), Strong (HYPE and the DECKS disc: the full Led ring), Pad (a hot cue
-- pad: tinted while a recall is held), Tab and TabSelected (the tabs: no ring, the selected one tinted).
local Role = table.freeze({
	Plain = "Plain",
	Danger = "Danger",
	Tertiary = "Tertiary",
	Strong = "Strong",
	Pad = "Pad",
	Tab = "Tab",
	TabSelected = "TabSelected",
})

local function padPart(index: number): string
	return PAD_PREFIX .. tostring(index)
end

local pads: { string } = {}
for index = 1, MixConfig.HotCue.Count do
	table.insert(pads, padPart(index))
end
local PadParts: { string } = table.freeze(pads)

local function deck(id: string, part: string): string
	return DECK_PREFIX .. id .. SEPARATOR .. part
end

local function channel(id: string, part: string): string
	return CHANNEL_PREFIX .. id .. SEPARATOR .. part
end

-- the BRAKE length's words (MixPanelInputRules.brakeLengthWord): 1/%d BEAT for a part of a beat, %d BEAT, %d BEATS
local Words = table.freeze({
	BrakePart = "1/%d BEAT",
	BrakeOne = "%d BEAT",
	BrakeMany = "%d BEATS",
	Loop = "LOOP %d", -- the LOOP pad at the shared size
})

local WIDEST_SIZE = MixConfig.Grid.Sizes[#MixConfig.Grid.Sizes] -- the longest number the shared size shows

-- The longest words each element holds, so the layout gives it room (upper case, one row each).
local Text: { [string]: string } = table.freeze({
	[Element.Title] = "HALL DECKS",
	[Element.SongLabel] = "SONG",
	[Element.Song] = "2 OF 3",
	[Element.CapLabel] = "TURN CAP",
	-- the samples of a changing value are its widest (0 and 4 are the HUD face's widest digits, + wider than -), since
	-- a value's row is laid out to its sample's measured width (MixLayoutCtx.textWidth)
	[Element.Cap] = "00:00", -- the cap's minutes and seconds left, at most two digits each
	[Element.LineNotice] = MixNames.Words.LeaveDecksFirst, -- a line notice's words: shown cut to the slot the header leaves (MixLayoutParts.addLineNotice)
	[Element.HeadphoneLevel] = "HEADPHONE LEVEL",
	HeadphoneLevelShort = "LEVEL", -- the words under the dial where the mixer tab's centre column is too narrow for the full ones
	[Element.Hype] = "HYPE",
	[Element.More] = "MORE",
	[Element.MoreInvite] = "INVITE B2B",
	[Element.MoreLeave] = "LEAVE DECKS",
	[Element.TabDeckA] = "DECK A",
	[Element.TabMixer] = "MIXER",
	[Element.TabDeckB] = "DECK B",
	[Element.PhaseReadout] = "B +000 MS", -- an offset up to half a beat runs to three digits of ms
	[DeckPart.PhraseHint] = MixStripConfig.Words.Hint,
	[DeckPart.PhraseCount] = MixStripConfig.Words.Count,
	[DeckPart.Name] = "DECK A",
	[DeckPart.Air] = "LOADING", -- the longest of ON AIR, IN MIX and LOADING
	[DeckPart.Notice] = "LOAD AGAIN TO REPLACE", -- takes the track title's place for 2 s; LOAD FAILED (shorter) the same
	[DeckPart.BpmLabel] = "BPM",
	[DeckPart.Bpm] = "000.0", -- a BPM to one decimal (MixPanelClientConfig.Format.Bpm), three digits at most
	[DeckPart.TempoLabel] = "TEMPO",
	[DeckPart.TempoTop] = string.format(RANGE_WORDS.Top, -TEMPO_REACH),
	[DeckPart.TempoFoot] = string.format(RANGE_WORDS.Foot, TEMPO_REACH),
	[DeckPart.Tempo] = "+0.0%", -- a signed tempo to one decimal (Format.Tempo), within MixConfig.Tempo.Range
	[DeckPart.Time] = "0:00 / -0:00", -- played and left, m:ss each
	[DeckPart.Load] = "LOAD",
	[DeckPart.Cue] = "CUE",
	[DeckPart.Play] = "PLAY",
	[DeckPart.Sync] = "SYNC",
	[DeckPart.Loop] = string.format(Words.Loop, WIDEST_SIZE),
	[DeckPart.Size] = tostring(WIDEST_SIZE), -- SIZE's value; its hint is Text.SizeHint
	[DeckPart.Tools] = "TOOLS",
	[DeckPart.Back] = "BACK",
	[DeckPart.Halve] = "HALVE",
	[DeckPart.Double] = "DOUBLE",
	[DeckPart.Quantize] = "QUANTIZE",
	[DeckPart.JumpBack] = "<", -- the jump pads' words (their name and the layout's sizing); the panel draws JumpArrow instead
	[DeckPart.JumpFwd] = ">",
	[DeckPart.Brake] = "BRAKE",
	[DeckPart.BrakeLength] = "1/2 BEAT", -- the widest of the BRAKE length's words (MixPanelInputRules.brakeLengthWord)
	[DeckPart.Key] = "KEY",
	[DeckPart.TempoFineDown] = "TEMPO -",
	[DeckPart.TempoFineUp] = "TEMPO +",
	[ChannelPart.High] = "HIGH",
	[ChannelPart.Mid] = "MID",
	[ChannelPart.Low] = "LOW",
	[ChannelPart.Filter] = "FILTER",
	[ChannelPart.Headphone] = "HEADPHONE",
	-- the two-line SIZE button's hint over its value (BRAKE's hint is its own word)
	SizeHint = "SIZE",
	-- the stacked fine buttons in the full panel's 44 px tempo column
	FineDownShort = "-",
	FineUpShort = "+",
	-- the pinned PLAY buttons name their deck
	PlayA = "PLAY A",
	PlayB = "PLAY B",
	-- a readout's value while its deck has no track (BPM --)
	EmptyReadout = "--",
})

-- A library track's name ends in its credit, the library and the artist in brackets ("Terrace After Dark (Soulful Mix)
-- (DistroKid, Deep Vocallo)"); the deck shows the title before it. Only the last group goes, so a mix's own name stays;
-- a name with no trailing group, or nothing before it, is shown as it is.
local function displayTitle(name: string): string
	local title = string.match(name, "^(.-)%s*%b()%s*$")
	if title == nil or title == "" then
		return name
	end
	return title
end

-- The deck's transport pads in the full panel: two columns of three, column by column, and in the tabs: three columns of
-- two (PLAY is pinned along the bottom), row by row. CUE sits bottom left, nearest the jog (the boards).
local TransportFull: { { string } } = table.freeze({
	table.freeze({ DeckPart.Load, DeckPart.Cue, DeckPart.Play }),
	table.freeze({ DeckPart.Sync, DeckPart.Loop, DeckPart.Brake }),
})
local TransportTabs: { { string } } = table.freeze({
	table.freeze({ DeckPart.Load, DeckPart.Brake, DeckPart.Loop }),
	table.freeze({ DeckPart.Cue, DeckPart.Sync }),
})

-- a transport pad that spans more than one of the tabs' cells: CUE under LOAD and BRAKE (the PhoneDeck board)
local TransportTabsSpan: { [string]: number } = table.freeze({ [DeckPart.Cue] = 2 })

local KnobOrder: { string } = table.freeze({ ChannelPart.High, ChannelPart.Mid, ChannelPart.Low, ChannelPart.Filter })

local function freezeRows(rows: { { string } }): { { string } }
	for index, row in rows do
		rows[index] = table.freeze(row)
	end
	return table.freeze(rows)
end

local function deckColumn(id: string): { { string } }
	local padRow: { string } = {}
	for _, part in pads do
		table.insert(padRow, deck(id, part))
	end
	table.insert(padRow, deck(id, DeckPart.Tools))
	local function row(parts: { string }): { string }
		local names: { string } = {}
		for _, part in parts do
			table.insert(names, deck(id, part))
		end
		return names
	end
	-- the face and the TOOLS page share these rows, a name present only on one of them (the graph keeps what is on screen)
	return freezeRows({
		padRow,
		row({ DeckPart.JumpBack, DeckPart.Size, DeckPart.JumpFwd, DeckPart.Halve, DeckPart.Double }),
		row({ DeckPart.Load, DeckPart.Back, DeckPart.Sync, DeckPart.BrakeLength }),
		row({ DeckPart.Cue, DeckPart.Loop, DeckPart.Key }),
		row({ DeckPart.Play, DeckPart.Brake, DeckPart.Quantize }),
		row({ DeckPart.Jog, DeckPart.TempoFineDown, DeckPart.TempoFader, DeckPart.TempoFineUp }),
	})
end

local function channelColumn(id: string): { { string } }
	return freezeRows({
		{ channel(id, ChannelPart.High), channel(id, ChannelPart.Mid) },
		{ channel(id, ChannelPart.Low), channel(id, ChannelPart.Filter) },
		{ channel(id, ChannelPart.Headphone) },
		{ channel(id, ChannelPart.Fader) },
	})
end

local focusColumns: { { { string } } } = table.freeze({
	deckColumn(Deck.A),
	channelColumn(Deck.A),
	freezeRows({
		{ Element.TabDeckA, Element.TabMixer, Element.TabDeckB, Element.Hype, Element.More, Element.DecksDisc },
		{ Element.HeadphoneLevel },
		{ Element.Crossfader },
	}),
	channelColumn(Deck.B),
	deckColumn(Deck.B),
	freezeRows({ { Element.MoreInvite }, { Element.MoreLeave } }),
})

type Spot = { column: number, row: number, index: number }

local function present(rows: { { string } }, here: Present): { { string } }
	local kept: { { string } } = {}
	for _, row in rows do
		local items: { string } = {}
		for _, name in row do
			if here[name] == true then
				table.insert(items, name)
			end
		end
		if #items > 0 then
			table.insert(kept, items)
		end
	end
	return kept
end

local function visibleColumns(here: Present): { { { string } } }
	local columns: { { { string } } } = {}
	for _, column in focusColumns do
		local rows = present(column, here)
		if #rows > 0 then
			table.insert(columns, rows)
		end
	end
	return columns
end

local function pick(row: { string }?, index: number, fromEnd: boolean): string?
	if row == nil then
		return nil
	end
	if fromEnd then
		return row[#row]
	end
	return row[math.min(index, #row)]
end

local function linksOf(columns: { { { string } } }, spot: Spot): Links
	local column = columns[spot.column]
	local row = column[spot.row]
	local links: Links = {}
	local above, below = column[spot.row - 1], column[spot.row + 1]
	links.Up = pick(above, spot.index, false)
	links.Down = pick(below, spot.index, false)
	if spot.index > 1 then
		links.Left = row[spot.index - 1]
	else
		local before = columns[spot.column - 1]
		links.Left = pick(if before ~= nil then before[math.min(spot.row, #before)] else nil, 1, true)
	end
	if spot.index < #row then
		links.Right = row[spot.index + 1]
	else
		local after = columns[spot.column + 1]
		links.Right = pick(if after ~= nil then after[math.min(spot.row, #after)] else nil, 1, false)
	end
	return links
end

-- The D-pad's links between the named elements that are on screen. A row's ends continue into the next column's same
-- row (or its last row), so every present name is reachable from every other.
local function focusGraph(here: Present): Graph
	local columns = visibleColumns(here)
	local graph: Graph = {}
	for columnIndex, column in columns do
		for rowIndex, row in column do
			for index, name in row do
				graph[name] = linksOf(columns, { column = columnIndex, row = rowIndex, index = index })
			end
		end
	end
	return graph
end

-- the jump pads draw MixStripArrow's triangle, not their words: true points left (the strip's drawn arrow, WaveStrip board)
local JumpArrow: { [string]: boolean } = table.freeze({
	[DeckPart.JumpBack] = true,
	[DeckPart.JumpFwd] = false,
})

return table.freeze({
	Element = Element,
	JumpArrow = JumpArrow,
	DeckPart = DeckPart,
	ChannelPart = ChannelPart,
	PadParts = PadParts,
	Tab = Tab,
	Mode = Mode,
	InputKind = InputKind,
	Kind = Kind,
	Text = Text,
	Words = Words,
	Tone = Tone,
	Align = Align,
	TransportFull = TransportFull,
	TransportTabs = TransportTabs,
	TransportTabsSpan = TransportTabsSpan,
	Role = Role,
	KnobOrder = KnobOrder,
	focusColumns = focusColumns,
	deck = deck,
	channel = channel,
	padPart = padPart,
	focusGraph = focusGraph,
	displayTitle = displayTitle,
})
