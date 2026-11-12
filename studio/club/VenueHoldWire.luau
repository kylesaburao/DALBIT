--!strict
-- A show venue's house hold wired to its player DJ (brief 61 item 181), on the server: thin glue over VenueHold. ClubLifeVenues
-- starts it with the venue's VenueStage handle.
--   VenueHoldWire.start(owner, entry, handle)
--       -- for a venue a player can DJ (VenueDeckSource.entryOf: the enabled DalbitMix MixVenues entry whose show is
--       -- entry.Id or whose zone is entry.Zone; none: nothing), while its zone is handed to the player's decks
--       -- (ReplicatedStorage.SoundSync's Handed_<zone>, DalbitSound's SoundNames.Prefix.Handed, true while handed) the stage
--       -- holds: handle.hold(true, source, spot), with
--       --   spot: MixVenues.Stage's Stands (the player stands at their middle; the first is the stand published for
--       --   them, DjStand) whose NPC DJs step back NpcStepBackStuds;
--       --   source: the deck on air (VenueDeckSource.read: the deck the show is lit from, with its speed); nil with none
--       --   lit, no Configuration or no state (each reason warned once);
--       -- and both stands lit for the player: MixShowStands.Attr on the venue's Configuration (entry.Names.Config),
--       -- the stands as MixShowStands.encode writes them, nil while not held. The hand
--       -- is read once at the start and on each change; the connection goes when owner goes (ShowStands cleared then).
--       -- No SoundSync within VenueDeckSource.SyncWaitSeconds: warned, no hold.
-- Owns no module state.
-- Mirror of studio/club/VenueHoldWire.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./ClubLifeDeps")
local VenueDeckSource = require("./VenueDeckSource")
local VenueHold = require("./VenueHold")
local VenueStage = require("./VenueStage")
local MixShowStands = require(ReplicatedStorage.DalbitMix.MixShowStands)
local MixVenues = require(ReplicatedStorage.DalbitMix.MixVenues)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)

type Playing = VenueDeckSource.Playing

local MODULE = "VenueHoldWire"
local REASON = table.freeze({
	NoSync = "no SoundSync: the stage never holds for a player DJ",
	NoConfig = "the venue's Configuration is missing: its stands are not lit for the player",
})

local VenueHoldWire = {}

function VenueHoldWire.start(owner: Script, entry: VenueStage.Entry, handle: VenueStage.Handle)
	local mixEntry = VenueDeckSource.entryOf(entry.Id, entry.Zone)
	if mixEntry == nil then
		return
	end
	local warner = D.ClubWarn.new(MODULE .. " " .. entry.Id, warn)
	local function source(): Playing?
		return VenueDeckSource.read(mixEntry, warner)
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
	local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync, VenueDeckSource.SyncWaitSeconds)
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
