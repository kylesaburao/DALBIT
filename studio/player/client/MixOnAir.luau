--!strict
-- MixOnAir: a venue rig's on-air music while a player DJ holds the venue's music (brief 61 item 146), the source RigStadium's
-- onAir composes (RigStadium's header: Source, OnAir). Roblox glue over MixShowDeck.litAt (pure: the deck lit from the
-- published switch) and MixOnAirRules (pure: the pick). For the rig's zone's player DJ venue (the enabled MixVenues entry whose zone it is):
--   - while ReplicatedStorage.SoundSync's Handed_<zone> (SoundNames.Prefix.Handed) is true, the source is the lit deck's local
--     AudioPlayer (MixEngine.deckPlayer in the venue's chain, names.audio) and that deck's Track key from the venue's state
--     Configuration (names.state), the lit deck being the state's MixVenueNames.Attr ShowDeck from its ShowAt (server time) on,
--     the other deck until then (MixShowDeck.litAt); no deck lit: no music (nil, nil);
--   - otherwise the house source it was given;
--   - while handed on a client that has no deck audio for the venue (MixBound bound it elsewhere, or its chain isn't built
--     yet), the house source, warned once.
--   Prepare on LOAD: while this client is bound to the venue (MixBound), each key a deck of the venue's state loads (its Track
--   attribute set to a key), and each already loaded as it binds, is handed to the rig's prepare once.
--   MixOnAir.new(zone, scope) -> OnAir?   nil when no enabled venue plays that zone (the rig then follows the house alone).
--       Its watches live in scope: the caller cleans it when the rig's session stops
-- Types: Source, OnAir (RigStadium's, by shape). ModuleScript at ReplicatedStorage.DalbitPlayer.MixOnAir. Mirror of
-- studio/player/client/MixOnAir.luau. Its pure parts are tested by ReplicatedStorage's DalbitMix/tests/mix_on_air_rules.luau and
-- mix_show_deck_feed.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LineWhenChild = require("./LineWhenChild")
local MixBound = require("./MixBound")
local MixEngine = require("./MixEngine")
local MixNames = require("../DalbitMix/MixNames")
local MixOnAirRules = require("../DalbitMix/MixOnAirRules")
local MixShowDeck = require("../DalbitMix/MixShowDeck")
local MixVenueNames = require("../DalbitMix/MixVenueNames")
local Scope = require("../DalbitShared/Scope")
local SoundNames = require("../DalbitSound/SoundNames")

export type Source = () -> (AudioPlayer?, string?)
export type OnAir = (house: Source, prepare: (trackKey: string) -> boolean) -> Source

local WARN = "DalbitPlayer.MixOnAir: "
local Attr, Deck, Pick = MixNames.Attr, MixNames.Deck, MixOnAirRules.Pick
local SHOW = MixVenueNames.Attr
-- each deck's Track attribute on the venue's state
local TRACKS: { [string]: string } = {}
for _, deck in Deck.Ids do
	TRACKS[deck] = Attr.key(deck, Attr.Deck.Track)
end
table.freeze(TRACKS)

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

function MixOnAir.new(zone: string, scope: Scope.Scope): OnAir?
	local entry = venueOf(zone)
	if entry == nil then
		return nil
	end
	local names = entry.names
	local showDeck: unknown, showAt: unknown = nil, nil -- the state's published switch, as last read
	local handed = false
	local here = false -- this client is bound to the venue
	local state: Instance? = nil
	local loaded: { [string]: string? } = {} -- each deck's loaded key while bound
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
		local key = if type(value) == "string" and value ~= MixNames.Encoding.NoTrack then value else nil
		if key == loaded[deck] then
			return
		end
		loaded[deck] = key
		local prep = prepare
		if key ~= nil and prep ~= nil then
			prep(key)
		end
	end

	LineWhenChild(ReplicatedStorage, SoundNames.Inst.SoundSync, scope, function(sync: Instance)
		local key = SoundNames.Prefix.Handed .. zone
		local function readHanded()
			handed = sync:GetAttribute(key) == true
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
			table.clear(loaded)
			table.clear(players)
		end)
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
		for _, key in loaded do
			if key ~= nil then
				prep(key)
			end
		end
		return function(): (AudioPlayer?, string?)
			if not handed then
				return house()
			end
			local deck = MixShowDeck.litAt(showDeck, showAt, workspace:GetServerTimeNow())
			local player = if here and deck ~= nil then playerOf(deck) else nil
			local pick = MixOnAirRules.pick(handed, here and (deck == nil or player ~= nil), deck)
			if pick == Pick.Deck and deck ~= nil then
				return player, loaded[deck]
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
