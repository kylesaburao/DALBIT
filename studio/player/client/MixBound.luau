--!strict
-- MixBound: the venue this client's player DJ parts are bound to (brief 61 items 140 and 146 to 148), the one general rebind
-- the DJ panel (MixPanel), the decks' controls (MixEngine), the line's HUD (MixLineHud), the DJ LINE panel (DjLine) and the venue
-- rig's on-air source (MixOnAir) share. The choice is MixBind's (pure): the venue whose decks the player owns a deck of, or whose
-- line holds them (MixVenueNames.Attr.LineVenue), else the one Kit.DjLine.MusicAreaAttribute names, else the venue bound now,
-- else the first (the hall). Roblox glue: it reads each enabled venue's state Configuration (MixVenues' names.state under
-- ReplicatedStorage: its decks' MixNames Owner attributes) and the LocalPlayer's LineVenue and MusicAreaAttribute, and chooses
-- again when any of them changes.
--   MixBound.entries() -> { Entry }   the enabled MixVenues entries over Kit, in their order
--   MixBound.watch(scope, onBind)     calls onBind(entry, session) for the venue bound now and again on every change of
--       venue, with a fresh Scope each time: everything a consumer makes for that venue goes in session, which is cleaned
--       before the next onBind (and when scope is cleaned), so nothing of the last venue outlives the change. No venue
--       enabled: onBind is never called, warned once
--   MixBound.tracks(entry) -> Tracks  the entry's beat analyses by track key (MixVenues' analysis: DalbitClub.HallTrackData, or
--       DalbitClub.Show.TrackData, required only when a Show venue is bound), read-only
-- Types: Entry, Tracks, OnBind. ModuleScript at ReplicatedStorage.DalbitPlayer.MixBound. Mirror of
-- studio/player/client/MixBound.luau. Its rule is tested offline by ReplicatedStorage's DalbitMix/tests/mix_bind.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require("../DalbitShared/Kit")
local MixBind = require("../DalbitMix/MixBind")
local MixNames = require("../DalbitMix/MixNames")
local MixVenueNames = require("../DalbitMix/MixVenueNames")
local MixVenues = require("../DalbitMix/MixVenues")
local Scope = require("../DalbitShared/Scope")
local ShowTypes = require("../DalbitClub/Show/ShowTypes")

export type Entry = MixVenues.Entry
export type Tracks = { [string]: ShowTypes.TrackAnalysis }
export type OnBind = (entry: Entry, session: Scope.Scope) -> ()

local WARN = "DalbitPlayer.MixBound: "
local Attr = MixNames.Attr
local LINE_VENUE = MixVenueNames.Attr.LineVenue
-- each deck's owner attribute on a venue's state Configuration
local OWNERS: { string } = {}
for _, deck in MixNames.Deck.Ids do
	table.insert(OWNERS, Attr.key(deck, Attr.Deck.Owner))
end
table.freeze(OWNERS)

local MixBound = {}

function MixBound.entries(): { Entry }
	return MixVenues.enabled(MixVenues.build(Kit))
end

function MixBound.tracks(entry: Entry): Tracks
	if entry.analysis == MixVenueNames.Analysis.Show then
		return require("../DalbitClub/Show/TrackData") :: Tracks
	end
	return require("../DalbitClub/HallTrackData") :: Tracks
end

function MixBound.watch(scope: Scope.Scope, onBind: OnBind)
	local player = Players.LocalPlayer
	local entries = MixBound.entries()
	local order: { MixVenueNames.VenueId } = {}
	for _, entry in entries do
		table.insert(order, entry.id)
	end
	if #order == 0 then
		warn(WARN .. "no venue is enabled in MixVenues; nothing binds")
		return
	end
	local bound: Entry? = nil
	local session: Scope.Scope? = nil
	-- each venue's state Configuration while it is under ReplicatedStorage, and its owner watches
	local configs: { [string]: Instance } = {}
	local watching: { [string]: Scope.Scope } = {}

	local function owns(): { [string]: boolean }
		local out: { [string]: boolean } = {}
		for id, config in configs do
			for _, key in OWNERS do
				if config:GetAttribute(key) == player.UserId then
					out[id] = true
				end
			end
		end
		return out
	end

	local function update()
		local now = if bound ~= nil then bound.id else nil
		local choice = MixBind.choose(order, {
			owns = owns(),
			lineVenue = player:GetAttribute(LINE_VENUE),
			area = player:GetAttribute(Kit.DjLine.MusicAreaAttribute),
			bound = now,
		})
		if choice == now then
			return
		end
		if session ~= nil then
			session:clean()
			session = nil
		end
		local entry = if choice ~= nil then MixVenues.find(entries, choice) else nil
		bound = entry
		if entry ~= nil then
			local fresh = Scope.new()
			session = fresh
			onBind(entry, fresh)
		end
	end

	local function track(child: Instance)
		for _, entry in entries do
			local known: Instance? = configs[entry.id]
			if child.Name == entry.names.state and known == nil then
				configs[entry.id] = child
				local held = Scope.new()
				watching[entry.id] = held
				for _, key in OWNERS do
					held:add(child:GetAttributeChangedSignal(key):Connect(update))
				end
				update()
			end
		end
	end
	local function untrack(child: Instance)
		for id, config in configs do
			if config == child then
				configs[id] = nil
				watching[id]:clean()
				watching[id] = nil
				local replacement = ReplicatedStorage:FindFirstChild(child.Name)
				if replacement ~= nil then
					track(replacement)
				else
					update()
				end
			end
		end
	end

	scope:add(ReplicatedStorage.ChildAdded:Connect(track))
	scope:add(ReplicatedStorage.ChildRemoved:Connect(untrack))
	scope:add(player:GetAttributeChangedSignal(LINE_VENUE):Connect(update))
	scope:add(player:GetAttributeChangedSignal(Kit.DjLine.MusicAreaAttribute):Connect(update))
	scope:add(function()
		for id in watching do
			watching[id]:clean()
		end
		table.clear(watching)
		table.clear(configs)
		if session ~= nil then
			session:clean()
			session = nil
		end
		bound = nil
	end)
	for _, entry in entries do
		local config = ReplicatedStorage:FindFirstChild(entry.names.state)
		if config ~= nil then
			track(config)
		end
	end
	update()
end

return table.freeze(MixBound)
