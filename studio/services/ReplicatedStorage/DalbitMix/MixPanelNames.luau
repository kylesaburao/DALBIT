--!strict
-- MixPanelNames: the hall player DJ panel's element names, its words, the gamepad focus rows and the focus graph, all
-- as data. Pure Luau, no Roblox API; requires MixNames and MixPanelConfig.
--   Element     the panel's shared elements (Panel, Title, Tabs, Crossfader, ...)
--   DeckPart    a deck's parts (Screen, Waveform, Jog, Play, TempoFader, ...); PadPart(i) names a hot cue pad
--   ChannelPart a channel strip's parts (High, Mid, Low, Filter, Fader, Meter)
--   Tab, Mode, InputKind, Kind   the tab, layout mode, input kind and element kind names
--   Names.deck(id, part), Names.channel(id, part)   an element's name for one deck or channel
--   Text        the longest words each element holds (upper case, no middle dot), what the layout sizes against
--   DeckGroups  a deck's buttons in rows of related controls, in order; KnobOrder the channel knobs' order
--   focusColumns / focusGraph   the D-pad grid (dj-workflow.md "The inputs"): deck A, channel A, the crossfader and the
--               panel's own controls, channel B, deck B; a column is rows, a row is names left to right
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelNames. Tested by tests/mix_panel_layout.luau.
local MixNames = require("./MixNames")
local MixPanelConfig = require("./MixPanelConfig")

local Deck = MixNames.Deck
local SEPARATOR = "."
local DECK_PREFIX = "Deck"
local CHANNEL_PREFIX = "Channel"
local PAD_PREFIX = "Pad"

export type Links = { Up: string?, Down: string?, Left: string?, Right: string? }
export type Graph = { [string]: Links }
export type Present = { [string]: boolean }

local Element = table.freeze({
	Panel = "Panel",
	Title = "Title",
	Tabs = "Tabs",
	TabDeckA = "TabDeckA",
	TabMixer = "TabMixer",
	TabDeckB = "TabDeckB",
	More = "More",
	MoreMenu = "MoreMenu",
	MoreInvite = "MoreInvite",
	MoreLeave = "MoreLeave",
	HeadphoneLevel = "HeadphoneLevel",
	Hype = "Hype",
	PhaseMeter = "PhaseMeter",
	Crossfader = "Crossfader",
})

local DeckPart = table.freeze({
	Screen = "Screen",
	NameRow = "NameRow",
	TrackRow = "TrackRow",
	Bpm = "Bpm",
	Tempo = "Tempo",
	Time = "Time",
	Jog = "Jog",
	Waveform = "Waveform",
	Overview = "Overview",
	Load = "Load",
	Cue = "Cue",
	Play = "Play",
	Sync = "Sync",
	Headphone = "Headphone",
	Loop4 = "Loop4",
	Loop8 = "Loop8",
	NudgeDown = "NudgeDown",
	NudgeUp = "NudgeUp",
	TempoFader = "TempoFader",
	TempoFineDown = "TempoFineDown",
	TempoFineUp = "TempoFineUp",
})

local ChannelPart = table.freeze({
	High = "High",
	Mid = "Mid",
	Low = "Low",
	Filter = "Filter",
	Fader = "Fader",
	Meter = "Meter",
})

local Tab = table.freeze({ DeckA = "DeckA", Mixer = "Mixer", DeckB = "DeckB" })
local Mode = table.freeze({ Full = "full", Scaled = "scaled", Tabs = "tabs" })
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
})

local function padPart(index: number): string
	return PAD_PREFIX .. tostring(index)
end

local pads: { string } = {}
for index = 1, MixPanelConfig.Count.HotCuePads do
	table.insert(pads, padPart(index))
end
local PadParts: { string } = table.freeze(pads)

local function deck(id: string, part: string): string
	return DECK_PREFIX .. id .. SEPARATOR .. part
end

local function channel(id: string, part: string): string
	return CHANNEL_PREFIX .. id .. SEPARATOR .. part
end

-- The longest words each element holds, so the layout gives it room (upper case, one row each).
local Text: { [string]: string } = table.freeze({
	[Element.Title] = "HALL DECKS  SONG 2 OF 3  TURN CAP IN 9:19",
	[Element.HeadphoneLevel] = "HEADPHONE LEVEL",
	[Element.Hype] = "HYPE",
	[Element.More] = "MORE",
	[Element.MoreInvite] = "INVITE B2B",
	[Element.MoreLeave] = "LEAVE DECKS",
	[Element.TabDeckA] = "DECK A",
	[Element.TabMixer] = "MIXER",
	[Element.TabDeckB] = "DECK B",
	[DeckPart.NameRow] = "LOAD AGAIN TO REPLACE",
	[DeckPart.Bpm] = "BPM 122.0",
	[DeckPart.Tempo] = "TEMPO +0.0%",
	[DeckPart.Time] = "1:58 / -0:16",
	[DeckPart.Load] = "LOAD",
	[DeckPart.Cue] = "CUE",
	[DeckPart.Play] = "PLAY",
	[DeckPart.Sync] = "SYNC",
	[DeckPart.Headphone] = "HEADPHONE",
	[DeckPart.Loop4] = "LOOP 4",
	[DeckPart.Loop8] = "LOOP 8",
	[DeckPart.NudgeDown] = "NUDGE -",
	[DeckPart.NudgeUp] = "NUDGE +",
	[ChannelPart.High] = "HIGH",
	[ChannelPart.Mid] = "MID",
	[ChannelPart.Low] = "LOW",
	[ChannelPart.Filter] = "FILTER",
	-- the title in a tab, where the screen is narrower: the song and the cap
	TitleTabs = "SONG 2 OF 3  TURN CAP IN 9:19",
})

local DeckGroups: { { string } } = table.freeze({
	PadParts,
	table.freeze({ DeckPart.Load, DeckPart.Cue, DeckPart.Play, DeckPart.Sync, DeckPart.Headphone }),
	table.freeze({ DeckPart.Loop4, DeckPart.Loop8, DeckPart.NudgeDown, DeckPart.NudgeUp }),
})

local KnobOrder: { string } = table.freeze({ ChannelPart.High, ChannelPart.Mid, ChannelPart.Low, ChannelPart.Filter })

local function freezeRows(rows: { { string } }): { { string } }
	for index, row in rows do
		rows[index] = table.freeze(row)
	end
	return table.freeze(rows)
end

local function deckColumn(id: string): { { string } }
	local transport: { string } = {}
	for _, part in DeckGroups[2] do
		table.insert(transport, deck(id, part))
	end
	local loops: { string } = {}
	for _, part in DeckGroups[3] do
		table.insert(loops, deck(id, part))
	end
	local padRow: { string } = {}
	for _, part in pads do
		table.insert(padRow, deck(id, part))
	end
	return freezeRows({
		{ deck(id, DeckPart.Jog) },
		padRow,
		transport,
		loops,
		{ deck(id, DeckPart.TempoFineDown), deck(id, DeckPart.TempoFader), deck(id, DeckPart.TempoFineUp) },
	})
end

local function channelColumn(id: string): { { string } }
	return freezeRows({
		{ channel(id, ChannelPart.High), channel(id, ChannelPart.Mid) },
		{ channel(id, ChannelPart.Low), channel(id, ChannelPart.Filter) },
		{ channel(id, ChannelPart.Fader) },
	})
end

local focusColumns: { { { string } } } = table.freeze({
	deckColumn(Deck.A),
	channelColumn(Deck.A),
	freezeRows({
		{ Element.TabDeckA, Element.TabMixer, Element.TabDeckB, Element.More },
		{ Element.HeadphoneLevel, Element.Hype },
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

return table.freeze({
	Element = Element,
	DeckPart = DeckPart,
	ChannelPart = ChannelPart,
	PadParts = PadParts,
	Tab = Tab,
	Mode = Mode,
	InputKind = InputKind,
	Kind = Kind,
	Text = Text,
	DeckGroups = DeckGroups,
	KnobOrder = KnobOrder,
	focusColumns = focusColumns,
	deck = deck,
	channel = channel,
	padPart = padPart,
	focusGraph = focusGraph,
})
