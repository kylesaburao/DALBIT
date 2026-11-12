--!strict
-- DeckPlaying: one deck's published state as the club's Playing record (ClubLifeMusic.Playing's shape), so a venue's beat,
-- drops and DJ mix state can follow the deck on air while a player holds its decks (brief 61 item 181; VenueDance.onAir).
-- Pure Luau, no Roblox API; requires DeckMath, MixNames and MixState.
--   DeckPlaying.REASON                                  -- why a call gave no Playing for a deck that has a track (below)
--   DeckPlaying.of(deck, now, lengthOf) -> (Playing?, reason?)
--       -- deck a decoded MixState.DeckState, now the server time, lengthOf(key) the track's length in seconds (nil when
--       -- unknown): { key = its Track, pos = DeckMath.position at now (its tempo, nudge and loop; held at the length),
--       -- now, paused = not Playing, length, start = the server time the track's start would have played at its speed
--       -- (Anchor - Pos / DeckMath.speed: the same at every now until the deck re-anchors at another speed),
--       -- nextStart = nil (a deck has no house schedule), speed = DeckMath.speed (song seconds per server second) }. nil
--       -- with no reason for an empty deck (Encoding.NoTrack)
--   DeckPlaying.fromState(attributes, deckId, now, lengthOf) -> (Playing?, reason?)
--       -- the deck deckId (a MixNames.Deck id) of a mix state's published attributes (MixState.decode), as of gives it
--       -- Reasons: NO_STATE (the attributes don't decode), NO_DECK (deckId names no deck), NO_LENGTH (lengthOf knows no length
--       -- for the deck's track). The caller warns with them.
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/deck_playing.luau.
local DeckMath = require("./DeckMath")
local MixNames = require("./MixNames")
local MixState = require("./MixState")

type DeckState = MixState.DeckState

-- ClubLifeMusic.Playing's shape: the track's key, its place in seconds, the server time now, whether it is paused, its
-- length, the server time it started and the next start as published
export type Playing = {
	key: string,
	pos: number,
	now: number,
	paused: boolean,
	length: number,
	start: number,
	nextStart: unknown,
	speed: number?,
}

local DeckPlaying = {}

DeckPlaying.REASON = table.freeze({
	NO_STATE = "the mix state's attributes don't decode",
	NO_DECK = "the deck id names no deck",
	NO_LENGTH = "no length is known for the deck's track",
})

function DeckPlaying.of(deck: DeckState, now: number, lengthOf: (key: string) -> number?): (Playing?, string?)
	if deck.track == MixNames.Encoding.NoTrack then
		return nil, nil
	end
	local length = lengthOf(deck.track)
	if length == nil then
		return nil, DeckPlaying.REASON.NO_LENGTH .. " (" .. deck.track .. ")"
	end
	return {
		key = deck.track,
		pos = DeckMath.position(deck, now, length),
		now = now,
		paused = not deck.playing,
		length = length,
		start = deck.anchor - deck.pos / DeckMath.speed(deck),
		nextStart = nil,
		speed = DeckMath.speed(deck),
	},
		nil
end

function DeckPlaying.fromState(
	attributes: { [string]: unknown },
	deckId: string,
	now: number,
	lengthOf: (key: string) -> number?
): (Playing?, string?)
	local state, why = MixState.decode(attributes)
	if state == nil then
		return nil, DeckPlaying.REASON.NO_STATE .. " (" .. tostring(why) .. ")"
	end
	local deck = state.decks[deckId]
	if deck == nil then
		return nil, DeckPlaying.REASON.NO_DECK .. " (" .. deckId .. ")"
	end
	return DeckPlaying.of(deck, now, lengthOf)
end

return table.freeze(DeckPlaying)
