--!strict
-- A show venue's house hold wired to its player DJ (brief 61 item 181), on the server: thin glue over VenueHold. ClubLifeVenues
-- starts it with the venue's VenueStage handle.
--   VenueHoldWire.start(owner, entry, handle)
--       -- for a venue a player can DJ (the enabled DalbitMix MixVenues entry whose show is entry.Id; none: nothing), while
--       -- its zone is handed to the player's decks (ReplicatedStorage.SoundSync's Handed_<zone>, DalbitSound's
--       -- SoundNames.Prefix.Handed, true while handed) the stage holds: handle.hold(true, source, spot), with
--       --   spot: MixVenues.Stage's Stands (the player stands at their middle; the first is the stand published for
--       --   them, DjStand) whose NPC DJs step back NpcStepBackStuds;
--       --   source: the deck the show is lit from (MixShowDeck.litAt over the decks' state Configuration's ShowDeck and
--       --   ShowAt, MixVenueNames.Attr) as DalbitMix's DeckPlaying over that Configuration's state, its length from
--       --   ClubLifeDeps.TrackData; nil with none lit, no Configuration or no state (each reason warned once);
--       -- and both stands lit for the player: MixShowStands.Attr on the venue's Configuration (entry.Names.Config),
--       -- the stands as MixShowStands.encode writes them, nil while not held. The hand
--       -- is read once at the start and on each change; the connection goes when owner goes (ShowStands cleared then).
--       -- No SoundSync within SOUND_SYNC_WAIT_SECONDS: warned, no hold.
-- Owns no module state.
-- Mirror of studio/club/VenueHoldWire.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./ClubLifeDeps")
local VenueHold = require("./VenueHold")
local VenueStage = require("./VenueStage")
local DeckPlaying = require(ReplicatedStorage.DalbitMix.DeckPlaying)
local MixShowDeck = require(ReplicatedStorage.DalbitMix.MixShowDeck)
local MixShowStands = require(ReplicatedStorage.DalbitMix.MixShowStands)
local MixVenueNames = require(ReplicatedStorage.DalbitMix.MixVenueNames)
local MixVenues = require(ReplicatedStorage.DalbitMix.MixVenues)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)

type Playing = DeckPlaying.Playing

local MODULE = "VenueHoldWire"
-- how long the hold waits for DalbitSound's SoundSync at start: Playlists makes it as the server starts, so this only bounds a
-- place without the music
local SOUND_SYNC_WAIT_SECONDS = 30
local REASON = table.freeze({
	NoSync = "no SoundSync: the stage never holds for a player DJ",
	NoState = "the decks' state Configuration is missing: no music on air",
	NoConfig = "the venue's Configuration is missing: its stands are not lit for the player",
})

local VenueHoldWire = {}

-- the venue's player DJ entry: the enabled MixVenues entry whose show is this venue
local function mixEntryOf(venueId: string): MixVenues.Entry?
	for _, mixEntry in MixVenues.enabled(MixVenues.build(D.Kit :: MixVenues.KitView)) do
		local show = mixEntry.show
		if show ~= nil and show.id == venueId then
			return mixEntry
		end
	end
	return nil
end

local function lengthOf(key: string): number?
	local track = D.TrackData[key]
	return if track ~= nil then track.duration else nil
end

-- the deck the show is lit from, read off the decks' state
local function litDeck(state: Instance, now: number): string?
	local Attr = MixVenueNames.Attr
	return MixShowDeck.litAt(state:GetAttribute(Attr.ShowDeck), state:GetAttribute(Attr.ShowAt), now)
end

function VenueHoldWire.start(owner: Script, entry: VenueStage.Entry, handle: VenueStage.Handle)
	local mixEntry = mixEntryOf(entry.Id)
	if mixEntry == nil then
		return
	end
	local warner = D.ClubWarn.new(MODULE .. " " .. entry.Id, warn)
	local stateName = mixEntry.names.state
	local function source(): Playing?
		local state = ReplicatedStorage:FindFirstChild(stateName)
		if state == nil then
			warner(REASON.NoState, stateName)
			return nil
		end
		local now = workspace:GetServerTimeNow()
		local deck = litDeck(state, now)
		if deck == nil then
			return nil
		end
		local playing, why = DeckPlaying.fromState(state:GetAttributes(), deck, now, lengthOf)
		if why ~= nil then
			warner(why)
		end
		return playing
	end
	local names = entry.Names
	local configName = if names ~= nil then names.Config else nil
	local function stands(value: string?)
		local config = if configName ~= nil then ReplicatedStorage:FindFirstChild(configName) else nil
		if config == nil then
			if value ~= nil then
				warner(REASON.NoConfig, configName)
			end
			return
		end
		config:SetAttribute(MixShowStands.Attr, value)
	end
	local Stage = MixVenues.Stage
	local hold = VenueHold.new({
		hold = handle.hold,
		source = source,
		spot = { stand = Stage.Stands[1], room = Stage.Stands, back = Stage.NpcStepBackStuds },
		lit = Stage.Stands,
		stands = stands,
		encode = MixShowStands.encode,
	})
	local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync, SOUND_SYNC_WAIT_SECONDS)
	if sync == nil then
		warner(REASON.NoSync)
		return
	end
	local handedName = SoundNames.Prefix.Handed .. entry.Zone
	local function read()
		hold.handed(sync:GetAttribute(handedName) == true)
	end
	local changed = sync:GetAttributeChangedSignal(handedName):Connect(read)
	local gone: RBXScriptConnection? = nil
	gone = owner.Destroying:Connect(function()
		changed:Disconnect()
		if gone ~= nil then
			gone:Disconnect()
		end
		stands(nil)
	end)
	read()
end

return table.freeze(VenueHoldWire)
