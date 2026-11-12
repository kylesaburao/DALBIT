--!strict
-- MixShowDeckFeed: a venue's decks feeding the show deck rule (MixShowDeck) on the judge's cadence, and what it publishes (brief 61
-- item 146; docs/detail-notes/61/venue-dj-prep.md section 3). Pure Luau, no Roblox API; requires MixBeat, MixNames, MixShowDeck and
-- MixState (types). MixVenue feeds it each tick of the decks (MixDecks' sampled, every MixConfig.Judge.SampleSeconds while the
-- players hold the venue) for a venue whose MixVenues entry has showDeck, resets it as each turn takes the decks, and publishes
-- what sample returns as MixVenueNames.Attr's ShowDeck and ShowAt on the decks' state Configuration.
--   MixShowDeckFeed.new() -> Feed                      Dark, its first sample published whatever it gives
--   MixShowDeckFeed.reset(feed)                        a new turn: Dark again, its next sample published whatever it gives (so
--       a show deck left from the last turn never stays lit)
--   MixShowDeckFeed.seed(feed, showDeck, showAt, now)  starts the feed from a published switch as read off the attributes
--       (MixShowDeck.seeded at server time now), not from Dark, so a second feed over the same mix (the DJ's own client's,
--       MixOnAirLocal) agrees with the server's wherever the two overlap; its samples then publish only what changes
--   MixShowDeckFeed.sample(feed, mix, now, trackOf) -> MixShowDeck.Change?   one sample at server time now: each deck with a track
--       whose analysis trackOf(key) gives (nil: the deck is left out, as an empty one) through MixShowDeck.deckInput over the
--       mix's deck, channel and crossfader, one MixShowDeck.step; the Change when the published values change (or the first
--       sample since new or reset: the state's show deck, nil for none, and its switch time, now when none is pending), else nil
-- Types: Feed. ModuleScript at ReplicatedStorage.DalbitMix.MixShowDeckFeed. Tested by tests/mix_show_deck_feed.luau.
local MixBeat = require("./MixBeat")
local MixNames = require("./MixNames")
local MixShowDeck = require("./MixShowDeck")
local MixState = require("./MixState")

export type Feed = { state: MixShowDeck.State, fresh: boolean }

local Deck, NoTrack = MixNames.Deck, MixNames.Encoding.NoTrack

local MixShowDeckFeed = {}

function MixShowDeckFeed.new(): Feed
	return { state = MixShowDeck.new(), fresh = true }
end

function MixShowDeckFeed.reset(feed: Feed)
	feed.state, feed.fresh = MixShowDeck.new(), true
end

function MixShowDeckFeed.seed(feed: Feed, showDeck: unknown, showAt: unknown, now: number)
	feed.state, feed.fresh = MixShowDeck.seeded(showDeck, showAt, now), false
end

function MixShowDeckFeed.sample(
	feed: Feed,
	mix: MixState.MixState,
	now: number,
	trackOf: (key: string) -> MixBeat.Track?
): MixShowDeck.Change?
	local decks: { [string]: MixShowDeck.DeckInput } = {}
	for _, id in Deck.Ids do
		local deck = mix.decks[id]
		local track = if deck.track ~= NoTrack then trackOf(deck.track) else nil
		if track ~= nil then
			decks[id] = MixShowDeck.deckInput(id, deck, track, mix.channels[id], mix.crossfader, now)
		end
	end
	local state, change = MixShowDeck.step(feed.state, { now = now, decks = decks })
	feed.state = state
	if change == nil and feed.fresh then
		change = { showDeck = state.deck, showAt = if state.at ~= nil then state.at else now }
	end
	feed.fresh = false
	return change
end

return table.freeze(MixShowDeckFeed)
