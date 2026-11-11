--!strict
-- MixTrackList: what a deck's LOAD list shows, pure (values passed in, no Roblox API); requires DeckMath, MixConfig, MixNames,
-- MixPanelClientConfig and MixPanelInputRules. All the hall's tracks in order, each with its title, BPM and length, a REACH mark when
-- its BPM can meet the other deck's current BPM within Tempo.Range at the same, half or double tempo (DeckMath.sync, what SYNC
-- uses), a PLAYED mark when it was on air this turn, and ON DECK <letter> when it is loaded; never a block. The marks are
-- information only (docs/detail-notes/61/dj-workflow.md "The panel", the States board).
--   MixTrackList.rows(keys, sources, otherBpm, played, onDecks) -> { Row }
--       sources: by key { title, beats (the analysis's beat times), duration }; otherBpm: the other deck's effective BPM, nil
--       when it has no track; played: the turn's played keys; onDecks: track key to the deck id that holds it
--   MixTrackList.detail(row) -> string      "122.0 BPM | 3:40 | PLAYED | REACH" (a row with no beat grid shows no BPM)
--   MixTrackList.header(deck, otherDeck, otherBpm) -> (string, string)   "LOAD TO DECK B" and "A IS 122.0" ("" with no other BPM)
-- Types: Source, Row. Tested by tests/mix_track_list.luau.
local DeckMath = require("./DeckMath")
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixPanelClientConfig = require("./MixPanelClientConfig")
local MixPanelInputRules = require("./MixPanelInputRules")

local Words = MixNames.Words
local SECONDS_PER_MINUTE = 60

export type Source = { title: string, beats: { number }, duration: number }
export type Row = {
	key: string,
	title: string,
	bpm: number?,
	duration: number,
	reach: boolean,
	played: boolean,
	onDeck: string?,
}

local MixTrackList = {}

function MixTrackList.rows(
	keys: { string },
	sources: { [string]: Source },
	otherBpm: number?,
	played: { string },
	onDecks: { [string]: string }
): { Row }
	local rows: { Row } = {}
	for _, key in keys do
		local source = sources[key]
		if source ~= nil then
			local bpm = MixPanelInputRules.readoutBpm(source.beats, 0, 0)
			table.insert(rows, {
				key = key,
				title = source.title,
				bpm = bpm,
				duration = source.duration,
				reach = bpm ~= nil
					and otherBpm ~= nil
					and DeckMath.sync(bpm, otherBpm, MixConfig.Tempo.Range) ~= nil,
				played = table.find(played, key) ~= nil,
				onDeck = onDecks[key],
			})
		end
	end
	return rows
end

local function clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds + 0.5))
	return string.format(Words.Clock, whole // SECONDS_PER_MINUTE, whole % SECONDS_PER_MINUTE)
end

function MixTrackList.detail(row: Row): string
	local parts: { string } = {}
	if row.bpm ~= nil then
		table.insert(parts, `{string.format(MixPanelClientConfig.Format.Bpm, row.bpm)} {Words.BpmUnit}`)
	end
	table.insert(parts, clock(row.duration))
	if row.onDeck ~= nil then
		table.insert(parts, string.format(Words.OnDeck, row.onDeck))
	end
	if row.played then
		table.insert(parts, Words.Played)
	end
	if row.reach and row.onDeck == nil then
		table.insert(parts, Words.Reach)
	end
	return table.concat(parts, Words.ListSeparator)
end

function MixTrackList.header(deck: string, otherDeck: string, otherBpm: number?): (string, string)
	local deckWord = if deck == MixNames.Deck.A then Words.DeckA else Words.DeckB
	local other = ""
	if otherBpm ~= nil then
		other = string.format(Words.OtherIs, otherDeck, string.format(MixPanelClientConfig.Format.Bpm, otherBpm))
	end
	return string.format(Words.LoadTo, deckWord), other
end

return table.freeze(MixTrackList)
