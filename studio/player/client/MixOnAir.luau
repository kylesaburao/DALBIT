--!strict
-- MixOnAir: a venue rig's on-air music while a player DJ holds the venue's music (brief 61 item 146), the source RigStadium's
-- onAir composes (RigStadium's header: Source, OnAir). Roblox glue over MixOnAirLocal (pure: the deck lit and each deck's
-- loaded key, from the published switch or, on the DJ's own client, predicted) and MixOnAirRules (pure: the pick). For the
-- rig's zone's player DJ venue (the enabled MixVenues entry whose zone it is):
--   - while ReplicatedStorage.SoundSync's HandAt_<zone> has arrived on this client's music clock, the source is the lit deck's local
--     AudioPlayer (MixEngine.deckPlayer in the venue's chain, names.audio) and that deck's loaded key, the lit deck being the
--     state Configuration's (names.state) MixVenueNames.Attr ShowDeck from its ShowAt (server time) on, the other deck until
--     then (MixShowDeck.litAt), and each key its Track attribute; no deck lit: no music (nil, nil);
--   - the DJ's own lights ("Instant for the DJ", brief 61 item 193.5): while this client is bound to the
--     venue and has presses the server hasn't echoed, the lit deck and the keys are predicted from the engine's merged state
--     (MixOnAirLocal's rule, sampled on the engine's change for the venue's container and as the source is read), and a LOAD
--     pressed here is handed to prepare at the press. Listeners and the server's own readers (the stage hold, the dancers)
--     follow the published values only, so the DJ's lights can differ from the listeners' by up to the server's echo. Each
--     MixOnAir instance on a client (one per rig) runs its own prediction; they agree because each reads the same
--     engine's state for the venue;
--   - otherwise the house source it was given;
--   - while handed on a client that has no deck audio for the venue (MixBound bound it elsewhere, or its chain isn't built
--     yet), the house source, warned once.
--   Prepare on LOAD: while this client is bound to the venue (MixBound), each key a deck of the venue's state loads (its Track
--   attribute set to a key), and each already loaded as it binds, is handed to the rig's prepare once.
--   MixOnAir.new(zone, scope, engine?) -> OnAir?   nil when no enabled venue plays that zone (the rig then follows the house
--       alone). Its watches live in scope: the caller cleans it when the rig's session stops. engine: the DJ's engine for
--       the venue (Engine: state, pending, trackOf and changed, fired with a container); nil: MixEngine's own (its state,
--       pending, trackOf and changed), whose pending is 0 on a client that owns no deck there
-- Types: Source, OnAir (RigStadium's, by shape), Engine. ModuleScript at ReplicatedStorage.DalbitPlayer.MixOnAir. Mirror of
-- studio/player/client/MixOnAir.luau. Its pure parts are tested by ReplicatedStorage's DalbitMix/tests/mix_on_air_rules.luau and
-- mix_on_air_local.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LineWhenChild = require("./LineWhenChild")
local MixBound = require("./MixBound")
local ListenerClock = require("../DalbitMix/ListenerClock")
local MixEngine = require("./MixEngine")
local MixNames = require("../DalbitMix/MixNames")
local MixJudge = require("../DalbitMix/MixJudge")
local MixOnAirLocal = require("../DalbitMix/MixOnAirLocal")
local MixOnAirRules = require("../DalbitMix/MixOnAirRules")
local MixState = require("../DalbitMix/MixState")
local MixVenueNames = require("../DalbitMix/MixVenueNames")
local Scope = require("../DalbitShared/Scope")
local Transport = require("../DalbitSound/Transport")
local SoundNames = require("../DalbitSound/SoundNames")

export type Source = () -> (AudioPlayer?, string?)
export type OnAir = (house: Source, prepare: (trackKey: string) -> boolean) -> Source
-- MixOnAirLocal.Engine's accessors and the engine's change signal, fired with the container whose merged state changed
export type Engine = {
	state: (container: string) -> MixState.MixState?,
	pending: (container: string) -> number,
	trackOf: (container: string, key: string) -> MixJudge.TrackInfo?,
	changed: RBXScriptSignal,
}

local WARN = "DalbitPlayer.MixOnAir: "
local Attr, Deck, Pick = MixNames.Attr, MixNames.Deck, MixOnAirRules.Pick
local SHOW = MixVenueNames.Attr
-- each deck's Track attribute on the venue's state
local TRACKS: { [string]: string } = {}
for _, deck in Deck.Ids do
	TRACKS[deck] = Attr.key(deck, Attr.Deck.Track)
end
table.freeze(TRACKS)

-- the engine a MixOnAir reads when it is given none: MixEngine's per-container accessors and its change signal
local ENGINE: Engine = table.freeze({
	state = MixEngine.state,
	pending = MixEngine.pending,
	trackOf = MixEngine.trackOf,
	changed = MixEngine.changed,
})

local MixOnAir = {}

-- the enabled venue whose decks take over zone, or nil
local function venueOf(zone: string): MixBound.Entry?
	for _, entry in MixBound.entries() do
		if entry.zone == zone then
			return entry
		end
	end
	return nil
end

function MixOnAir.new(zone: string, scope: Scope.Scope, engine: Engine?): OnAir?
	local entry = venueOf(zone)
	if entry == nil then
		return nil
	end
	local deckEngine: Engine = if engine ~= nil then engine else ENGINE
	local names = entry.names
	local showDeck: unknown, showAt: unknown = nil, nil -- the state's published switch, as last read
	local handAt: unknown = nil
	local here = false -- this client is bound to the venue
	local state: Instance? = nil
	local view = MixOnAirLocal.new(deckEngine, names.audio) -- the deck lit and each deck's loaded key while bound
	local players: { [string]: AudioPlayer } = {} -- each deck's local player, as last found
	local prepare: ((trackKey: string) -> boolean)? = nil
	local warned = false

	local function readShow()
		local config = state
		showDeck = if config ~= nil then config:GetAttribute(SHOW.ShowDeck) else nil
		showAt = if config ~= nil then config:GetAttribute(SHOW.ShowAt) else nil
	end
	local function readTrack(deck: string)
		local config = state
		local value = if config ~= nil then config:GetAttribute(TRACKS[deck]) else nil
		MixOnAirLocal.loadPublished(view, deck, value, prepare)
	end
	-- the engine changed the venue's merged state: the published values read now, so the hand-back reads the echo's burst
	local function readEngine(container: string)
		if container ~= names.audio then
			return
		end
		local config = state
		local tracks: { [string]: unknown } = {}
		for deck, name in TRACKS do
			tracks[deck] = if config ~= nil then config:GetAttribute(name) else nil
		end
		local published: MixOnAirLocal.Published = {
			showDeck = if config ~= nil then config:GetAttribute(SHOW.ShowDeck) else nil,
			showAt = if config ~= nil then config:GetAttribute(SHOW.ShowAt) else nil,
			tracks = tracks,
		}
		MixOnAirLocal.update(view, published, ListenerClock.now(), prepare)
	end

	LineWhenChild(ReplicatedStorage, SoundNames.Inst.SoundSync, scope, function(sync: Instance)
		local key = SoundNames.Prefix.HandAt .. zone
		local function readHanded()
			handAt = sync:GetAttribute(key)
		end
		readHanded()
		scope:add(sync:GetAttributeChangedSignal(key):Connect(readHanded))
	end)

	MixBound.watch(scope, function(bound: MixBound.Entry, session: Scope.Scope)
		if bound.id ~= entry.id then
			return
		end
		here = true
		session:add(function()
			here, state, showDeck, showAt = false, nil, nil, nil
			MixOnAirLocal.reset(view)
			table.clear(players)
		end)
		session:add(deckEngine.changed:Connect(readEngine))
		LineWhenChild(ReplicatedStorage, names.state, session, function(config: Instance)
			state = config
			readShow()
			for _, deck in Deck.Ids do
				readTrack(deck)
			end
			session:add(config.AttributeChanged:Connect(function(attribute: string)
				if attribute == SHOW.ShowDeck or attribute == SHOW.ShowAt then
					readShow()
				end
				for deck, name in TRACKS do
					if attribute == name then
						readTrack(deck)
					end
				end
			end))
		end)
	end)

	-- the deck's local player, found again once it has gone
	local function playerOf(deck: string): AudioPlayer?
		local cached: AudioPlayer? = players[deck]
		if cached ~= nil and cached.Parent ~= nil then
			return cached
		end
		local found = MixEngine.deckPlayer(deck, names.audio)
		if found ~= nil then
			players[deck] = found
		end
		return found
	end

	return function(house: Source, prep: (trackKey: string) -> boolean): Source
		prepare = prep
		for _, key in MixOnAirLocal.keys(view) do
			if key ~= nil then
				prep(key)
			end
		end
		return function(): (AudioPlayer?, string?)
			local now = ListenerClock.now()
			local handed = Transport.handDelay(handAt, now, here and ListenerClock.holdsDeck()) == 0
			if not handed then
				return house()
			end
			local deck = MixOnAirLocal.lit(view, showDeck, showAt, now)
			local player = if here and deck ~= nil then playerOf(deck) else nil
			local pick = MixOnAirRules.pick(handed, here and (deck == nil or player ~= nil), deck)
			if pick == Pick.Deck and deck ~= nil then
				return player, MixEngine.playingTrack(names.audio, deck) or MixOnAirLocal.key(view, deck)
			elseif pick == Pick.Dark then
				return nil, nil
			end
			if pick == Pick.Fallback and not warned then
				warned = true
				warn(
					WARN
						.. zone
						.. " is handed to "
						.. entry.word
						.. "'s decks but this client has no audio of them; the rig follows the house"
				)
			end
			return house()
		end
	end
end

return table.freeze(MixOnAir)
