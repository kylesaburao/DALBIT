--!strict
-- A venue's player DJ deck on air, on the server (brief 61 items 181 and 190): thin glue over DeckOnAir, shared by HANMADANG's
-- stage hold (VenueHoldWire) and ECLIPSE's (ClubLifeHold).
--   VenueDeckSource.entryOf(show, zone) -> MixVenues.Entry?
--       the enabled DalbitMix MixVenues entry (MixVenues.enabled over MixVenues.build) whose show id is show (when given) or
--       whose zone is zone (DeckOnAir.indexOf); nil for none. ECLIPSE's entry is built disabled, so it has none until it is on
--   VenueDeckSource.read(entry, warn) -> Playing?
--       the deck on air at entry's venue now (DeckOnAir.read): the deck its show is lit from on ReplicatedStorage.<the entry's
--       state Configuration> (MixShowDeck.litAt over its MixVenueNames.Attr ShowDeck and ShowAt) as DalbitMix's DeckPlaying
--       gives it, its length from ClubLifeDeps.TrackData; nil with none lit, no Configuration or no state (each reason to warn)
--   VenueDeckSource.SyncWaitSeconds   -- how long a hold's glue waits for DalbitSound's SoundSync at start: Playlists makes it
--                                     -- as the server starts, so this only bounds a place without the music
-- Owns no module state: the entries are built once from Kit as it loads and never change.
-- Mirror of studio/club/VenueDeckSource.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./ClubLifeDeps")
local DeckOnAir = require("./DeckOnAir")
local DeckPlaying = require(ReplicatedStorage.DalbitMix.DeckPlaying)
local MixShowDeck = require(ReplicatedStorage.DalbitMix.MixShowDeck)
local MixVenueNames = require(ReplicatedStorage.DalbitMix.MixVenueNames)
local MixVenues = require(ReplicatedStorage.DalbitMix.MixVenues)

export type Playing = DeckOnAir.Playing
export type Warn = DeckOnAir.Warn

local ENTRIES = table.freeze(MixVenues.enabled(MixVenues.build(D.Kit :: MixVenues.KitView)))

local function lengthOf(key: string): number?
	local track = D.TrackData[key]
	return if track ~= nil then track.duration else nil
end

local DEPS: DeckOnAir.Deps = table.freeze({
	names = { ShowDeck = MixVenueNames.Attr.ShowDeck, ShowAt = MixVenueNames.Attr.ShowAt },
	litAt = MixShowDeck.litAt,
	fromState = DeckPlaying.fromState,
	lengthOf = lengthOf,
})

local function view(entry: MixVenues.Entry): (string, string?)
	local show = entry.show
	return entry.zone, if show ~= nil then show.id else nil
end

local VenueDeckSource = {}

VenueDeckSource.SyncWaitSeconds = 30

function VenueDeckSource.entryOf(show: string?, zone: string): MixVenues.Entry?
	local i = DeckOnAir.indexOf(ENTRIES, view, show, zone)
	return if i ~= nil then ENTRIES[i] else nil
end

function VenueDeckSource.read(entry: MixVenues.Entry, warn: Warn): Playing?
	local stateName = entry.names.state
	local state = ReplicatedStorage:FindFirstChild(stateName)
	local attributes = if state ~= nil then state:GetAttributes() else nil
	return DeckOnAir.read(attributes, workspace:GetServerTimeNow(), DEPS, warn, stateName)
end

return table.freeze(VenueDeckSource)
