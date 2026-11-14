--!strict
-- The crowd's cheer on a player DJ's HYPE, heard on every client that is in earshot (brief 61 item 55; WorkConfig.Decks).
-- The server fires HYPE by setting ReplicatedStorage.SoundSync's attribute Client.HypeAttribute .. zone to the server time
-- (Decks); a firing inside HypeGap of now (DeckRules.fired) plays the cheer, the Kit.Sound.Assets entry Client.HypeCheer
-- names (DeckRules.cheer: nothing while the place has none), through the zone's own emitters: a local AudioPlayer wired to
-- what the zone's music player is wired to (MusicFade.outputs), so it carries from the DJ's zone and no further, and the
-- Mixer puts it in the Effects group (its asset is one of Kit.Settings.Groups.Effects), at the effects volume. It is
-- destroyed when it ends.
--   DecksCheer.new(state, scope)    watch the zones' HYPE attributes for the client's life (the scope's)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.DecksCheer. Mirror of studio/player/client/DecksCheer.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DeckRules = require("../DalbitWork/DeckRules")
local Kit = require("../DalbitShared/Kit")
local ListenerClock = require("../DalbitMix/ListenerClock")
local Scope = require("../DalbitShared/Scope")
local MusicFade = require("../DalbitSound/MusicFade")
local MusicState = require("../DalbitSound/MusicState")
local SoundNames = require("../DalbitSound/SoundNames")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")

local DecksCheer = {}

local SYNC_WAIT = 30 -- seconds to wait for SoundSync before saying it is missing (the music system makes it at start)
local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id

function DecksCheer.new(state: WorkState.State, scope: Scope.Scope)
	local T, config = state.T, state.config
	local key: string? = if type(T.HypeCheer) == "string" then T.HypeCheer else nil
	local id = DeckRules.cheer(key, Kit.Sound.Assets)
	if key == nil or id == nil then
		return -- no cheer in this place: HYPE keeps its shake and its drop
	end
	local volume: number = Kit.Sound.Assets[key].volume

	local function play(zone: string)
		local music = MusicState.find(zone)
		if music == nil or music.Parent == nil then
			warn(
				WorkClientNames.Warn .. "DecksCheer: " .. zone .. "'s music isn't on this client, its cheer isn't heard"
			)
			return
		end
		local cheer = Instance.new("AudioPlayer")
		cheer.Asset = ASSET_URI .. id
		cheer.Volume = volume
		cheer.Parent = music.Parent
		for _, target in MusicFade.outputs(music) do
			local wire = Instance.new("Wire")
			wire.SourceInstance = cheer
			wire.TargetInstance = target
			wire.Parent = cheer
		end
		cheer.Ended:Connect(function()
			cheer:Destroy()
		end)
		cheer:Play()
	end

	task.spawn(function()
		local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync, SYNC_WAIT)
		if sync == nil then
			warn(WorkClientNames.Warn .. "DecksCheer: SoundSync isn't there, the crowd's cheer isn't heard")
			return
		end
		local zones: { string } = {}
		for _, chip in config.Chips do
			if chip.deck ~= nil and table.find(zones, chip.deck) == nil then
				table.insert(zones, chip.deck)
			end
		end
		for _, zone in zones do
			local name: string = T.HypeAttribute .. zone
			scope:add(sync:GetAttributeChangedSignal(name):Connect(function()
				local at = sync:GetAttribute(name)
				if DeckRules.fired(at, ListenerClock.now(), T.HypeGap) ~= nil then
					play(zone)
				end
			end))
		end
	end)
end

return DecksCheer
