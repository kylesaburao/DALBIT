--!strict
-- MixOnAirLocal: what a venue rig's on-air source reads on one client while it is bound to the venue (MixOnAir's pure part,
-- brief 61 item 193.5, "Instant for the DJ"; docs/detail-notes/61/dj-latency-audit.md "Local-first contract" section 3): the
-- deck lit and each deck's loaded track key. Pure Luau, no Roblox API; requires MixConfig, MixJudge (types), MixNames,
-- MixShowDeck, MixShowDeckFeed and MixState (types).
-- The rule:
--   - while the engine says this client has presses the server hasn't echoed (pending > 0, which the engine keeps at 0 for a
--     client that owns no deck) and has the venue's merged state, the client predicts: it runs its own MixShowDeckFeed over the
--     merged state, seeded from the published ShowDeck/ShowAt as they stand when it starts, sampled on each update and, as the
--     lit deck is read, once each MixConfig.Judge.SampleSeconds; the lit deck is MixShowDeck.litAt over the feed's own switch,
--     and each deck's loaded key is the merged state's track, so the DJ's own LOAD is handed to prepare at the press;
--   - once pending is 0 (every press echoed) the feed goes and the published values rule again: the lit deck is litAt over
--     ShowDeck/ShowAt, and the loaded keys are the published Track attributes, read at that moment. When the feed's show deck
--     is the published one, the earlier of the two switch times is kept until the published pair next changes, so the
--     hand-back never swaps the lit deck back between two picks that agree and the DJ's lights are never behind the
--     listeners'; when they differ, the published pick lands at its own ShowAt;
--   - with no engine, no pending presses or no merged state nothing is predicted: the lit deck is litAt over the published
--     values and each deck's key is its Track attribute, handed to prepare when it changes: every listener's
--     rule.
-- Other clients and the server (the stage hold, the dancers) read only the published values, so the DJ's lights can lead the
-- listeners' by up to the server's echo.
--   MixOnAirLocal.new(engine, container) -> Local   engine nil: never predicts; container: the venue's MixVenues names.audio
--   MixOnAirLocal.update(l, published, now, prepare?)   on the engine's change for the container (a press, a value, a
--       published burst, an echo): starts, samples or ends the prediction, and hands each new loaded key to prepare
--   MixOnAirLocal.loadPublished(l, deck, value, prepare?)   a deck's published Track attribute (raw): its loaded key, handed to
--       prepare when it changes; ignored while predicting (the merged state, which holds the published one, rules then)
--   MixOnAirLocal.lit(l, showDeck, showAt, now) -> DeckId?   the deck lit at server time now, given the published values as read
--       off the attributes; while predicting it samples the feed first when a judge interval has passed
--   MixOnAirLocal.key(l, deck) -> string?           the deck's loaded key
--   MixOnAirLocal.keys(l) -> { [string]: string? }  every loaded key by deck (read-only)
--   MixOnAirLocal.predicting(l) -> boolean          a local feed runs
--   MixOnAirLocal.reset(l)                          the session at the venue ended: nothing predicted or loaded
-- Types: Engine, Published, Local. ModuleScript at ReplicatedStorage.DalbitMix.MixOnAirLocal. Tested by
-- tests/mix_on_air_local.luau.
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")
local MixJudge = require("./MixJudge")
local MixNames = require("./MixNames")
local MixShowDeck = require("./MixShowDeck")
local MixShowDeckFeed = require("./MixShowDeckFeed")
local MixState = require("./MixState")

type DeckId = MixNames.DeckId

-- the DJ's engine for the venue, keyed by the venue's chain container (the injected shape; no caller passes one yet)
export type Engine = {
	state: (container: string) -> MixState.MixState?, -- the merged state; nil while the chain isn't built
	pending: (container: string) -> number, -- the presses and values not yet echoed; 0 for a client owning no deck
	trackOf: (container: string, key: string) -> MixJudge.TrackInfo?, -- the venue's analysis and length of a track
}
-- the published values as read off the venue's state Configuration at one moment
export type Published = {
	showDeck: unknown, -- MixVenueNames.Attr.ShowDeck
	showAt: unknown, -- MixVenueNames.Attr.ShowAt
	tracks: { [string]: unknown }, -- by deck: its Track attribute
}
type Carry = { showDeck: DeckId?, showAt: number?, publishedDeck: unknown, publishedAt: unknown }
export type Local = {
	engine: Engine?,
	container: string,
	trackOf: (key: string) -> MixBeat.Track?,
	feed: MixShowDeckFeed.Feed?, -- set while predicting
	showDeck: DeckId?, -- the feed's switch, as it would publish it
	showAt: number?,
	sampledAt: number?, -- the feed's last sample
	carry: Carry?, -- the feed's switch kept past the hand-back while the published pair is unchanged
	loaded: { [string]: string? },
}

local Deck, NoTrack = MixNames.Deck, MixNames.Encoding.NoTrack
local SAMPLE_SECONDS = MixConfig.Judge.SampleSeconds

local MixOnAirLocal = {}

function MixOnAirLocal.new(engine: Engine?, container: string): Local
	local function trackOf(key: string): MixBeat.Track?
		local info = if engine ~= nil then engine.trackOf(container, key) else nil
		return if info ~= nil then info.analysis else nil
	end
	return {
		engine = engine,
		container = container,
		trackOf = trackOf,
		feed = nil,
		showDeck = nil,
		showAt = nil,
		sampledAt = nil,
		carry = nil,
		loaded = {},
	}
end

-- a Track attribute's or a deck state's track as a loaded key: nil for an empty deck or no string
local function keyOf(value: unknown): string?
	return if type(value) == "string" and value ~= NoTrack then value else nil
end

local function load(l: Local, deck: string, key: string?, prepare: ((key: string) -> boolean)?)
	if key == l.loaded[deck] then
		return
	end
	l.loaded[deck] = key
	if key ~= nil and prepare ~= nil then
		prepare(key)
	end
end

-- the merged state while this client predicts, else nil
local function merged(l: Local): MixState.MixState?
	local engine = l.engine
	if engine == nil or engine.pending(l.container) <= 0 then
		return nil
	end
	return engine.state(l.container)
end

local function sample(l: Local, feed: MixShowDeckFeed.Feed, mix: MixState.MixState, now: number)
	local change = MixShowDeckFeed.sample(feed, mix, now, l.trackOf)
	l.sampledAt = now
	if change ~= nil then
		l.showDeck, l.showAt = change.showDeck, change.showAt
	end
end

local function start(l: Local, published: Published, now: number): MixShowDeckFeed.Feed
	local feed = MixShowDeckFeed.new()
	MixShowDeckFeed.seed(feed, published.showDeck, published.showAt, now)
	l.feed, l.carry = feed, nil
	l.showDeck = MixShowDeck.publishedDeck(published.showDeck)
	l.showAt = if type(published.showAt) == "number" then published.showAt else nil
	return feed
end

-- the earlier of two switch times: nil (or a ShowAt that is no number) has landed already, as litAt reads it
local function earlier(mine: number?, published: unknown): number?
	if mine == nil or type(published) ~= "number" then
		return nil
	end
	return math.min(mine, published)
end

local function handBack(l: Local, published: Published, prepare: ((key: string) -> boolean)?)
	l.feed, l.sampledAt = nil, nil
	l.carry = if l.showDeck == MixShowDeck.publishedDeck(published.showDeck)
		then {
			showDeck = l.showDeck,
			showAt = earlier(l.showAt, published.showAt),
			publishedDeck = published.showDeck,
			publishedAt = published.showAt,
		}
		else nil
	for _, id in Deck.Ids do
		load(l, id, keyOf(published.tracks[id]), prepare)
	end
end

function MixOnAirLocal.update(l: Local, published: Published, now: number, prepare: ((key: string) -> boolean)?)
	local mix = merged(l)
	if mix == nil then
		if l.feed ~= nil then
			handBack(l, published, prepare)
		end
		return
	end
	local feed = l.feed
	sample(l, if feed ~= nil then feed else start(l, published, now), mix, now)
	for _, id in Deck.Ids do
		load(l, id, keyOf(mix.decks[id].track), prepare)
	end
end

function MixOnAirLocal.loadPublished(l: Local, deck: string, value: unknown, prepare: ((key: string) -> boolean)?)
	if l.feed ~= nil then
		return
	end
	load(l, deck, keyOf(value), prepare)
end

function MixOnAirLocal.lit(l: Local, showDeck: unknown, showAt: unknown, now: number): DeckId?
	local feed = l.feed
	if feed ~= nil then
		local last = l.sampledAt
		if last == nil or now - last >= SAMPLE_SECONDS then
			local mix = merged(l)
			if mix ~= nil then
				sample(l, feed, mix, now)
			end
		end
		return MixShowDeck.litAt(l.showDeck, l.showAt, now)
	end
	local carry = l.carry
	if carry ~= nil and carry.publishedDeck == showDeck and carry.publishedAt == showAt then
		return MixShowDeck.litAt(carry.showDeck, carry.showAt, now)
	end
	return MixShowDeck.litAt(showDeck, showAt, now)
end

function MixOnAirLocal.key(l: Local, deck: string): string?
	return l.loaded[deck]
end

function MixOnAirLocal.keys(l: Local): { [string]: string? }
	return l.loaded
end

function MixOnAirLocal.predicting(l: Local): boolean
	return l.feed ~= nil
end

function MixOnAirLocal.reset(l: Local)
	l.feed, l.showDeck, l.showAt, l.sampledAt, l.carry = nil, nil, nil, nil, nil
	table.clear(l.loaded)
end

return table.freeze(MixOnAirLocal)
