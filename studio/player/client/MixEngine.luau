--!strict
-- MixEngine: the player DJ's audio on this client (docs/detail-notes/61/dj-workflow.md section 3), for the one venue this
-- client is bound to (MixBound: the hall, or HANMADANG while the player is there or holds its line or decks). While that
-- venue's state Configuration (its MixVenues names.state under ReplicatedStorage: HallMix for the hall) exists, it builds a
-- local copy of both decks in the venue's chain folder (names.audio) and keeps it on the state: per deck an AudioPlayer,
-- AudioPitchShifter, AudioEqualizer, low-pass and high-pass AudioFilter, channel AudioFader and crossfader AudioFader, the
-- last wired to what the venue zone's player is wired to (MusicFade.outputs), so the zone's fader still scales the mix. A
-- change of venue tears the chain down (its folder and the Player attributes below cleared) and builds the new venue's.
-- Each chain wire lives under its target node, so the Channel-to-Crossfader wire is a child of the crossfader; the
-- crossfader's output wires are tracked apart (Chain.outs) and only they are rewired. No Configuration: nothing is built
-- and the venue's own music is untouched.
-- The rules are MixAudioRules (pure); this module is the Roblox glue: it applies them when an attribute changes and on a
-- Listener.CheckSeconds tick that lives as long as the scope. The chain sits in a local Folder under SoundService; nothing
-- here replicates.
--   MixEngine.start(scope)                  follow the bound venue (MixBound.watch) and its Configuration for the scope's life
--   MixEngine.setHeadphone(deck, on, level) PHONES for a deck, local to this client: it is heard only while this player
--                                           owns the deck and it is on, as a branch from the shifter's output (after the
--                                           key-lock shifter, before the equalizer) to an AudioDeviceOutput at level 0..1
--   MixEngine.loadAttribute(deck)           the attribute on the local Player holding that deck's MixNames.LoadStatus (Loading while a set
--                                           track is not ready, Failed for MixConfig.Load.FailedSeconds after it timed out or has no asset),
--                                           nil otherwise: what the panel's LOADING and LOAD FAILED read
--   MixEngine.errorAttribute(deck)          the attribute on the local Player holding that deck's error in ms (this copy's
--                                           TimePosition minus the target, set each tick while the deck plays and cleared
--                                           when it stops): what the two-client sync check reads
--   MixEngine.deckPlayer(deck, container)   the deck's local AudioPlayer in a venue's chain (SoundService's folder named
--                                           container, a MixVenues names.audio; the deck's folder, its Player node); nil
--                                           while that chain isn't built (this client is bound to another venue, or the
--                                           state isn't there), and nil warned for no such deck: what the venue rig's
--                                           on-air source reads
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixEngine. Mirror of studio/player/client/MixEngine.luau in the project
-- folder. Started by MixAudio.client.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Kit = require("../DalbitShared/Kit")
local MixAudioRules = require("../DalbitMix/MixAudioRules")
local MixBound = require("./MixBound")
local MixConfig = require("../DalbitMix/MixConfig")
local MixNames = require("../DalbitMix/MixNames")
local MixState = require("../DalbitMix/MixState")
local MusicFade = require("../DalbitSound/MusicFade")
local MusicState = require("../DalbitSound/MusicState")
local Scope = require("../DalbitShared/Scope")

local MixEngine = {}

local WARN = "DalbitPlayer.MixEngine: "
local READY = "IsReady" -- Roblox's property name on an AudioPlayer
local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
local Node, Action = MixAudioRules.Names.Node, MixAudioRules.Action

type Chain = {
	player: AudioPlayer,
	shifter: AudioPitchShifter,
	low: AudioEqualizer,
	lowpass: AudioFilter,
	highpass: AudioFilter,
	channel: AudioFader,
	crossfader: AudioFader,
	track: string,
	level: number,
	startedAt: number?, -- the clock time the current track was set while it is still loading
	failedAt: number?, -- the clock time the current track failed to load
	phones: { fader: AudioFader, out: AudioDeviceOutput }?,
	outs: { Wire }, -- the crossfader's wires to the venue zone's outputs, replaced whenever route() rewires
}

function MixEngine.errorAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.ErrorAttribute)
end

function MixEngine.loadAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.LoadAttribute)
end

function MixEngine.deckPlayer(deck: string, container: string): AudioPlayer?
	if table.find(MixNames.Deck.Ids, deck) == nil then
		warn(WARN .. "deckPlayer: no deck " .. tostring(deck))
		return nil
	end
	local folder = SoundService:FindFirstChild(container)
	local chain = if folder ~= nil then folder:FindFirstChild(deck) else nil
	local player = if chain ~= nil then chain:FindFirstChild(Node.Player) else nil
	return if player ~= nil and player:IsA("AudioPlayer") then player else nil
end

local function phonesAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.PhonesAttribute)
end

local function phonesLevelAttribute(deck: string): string
	return MixNames.Attr.key(deck, MixAudioRules.Names.PhonesLevelAttribute)
end

function MixEngine.setHeadphone(deck: string, on: boolean, level: number)
	local player = Players.LocalPlayer
	if table.find(MixNames.Deck.Ids, deck) == nil or level ~= level then
		warn(WARN .. "setHeadphone ignored: no deck " .. tostring(deck) .. " or a NaN level")
		return
	end
	player:SetAttribute(phonesLevelAttribute(deck), math.clamp(level, 0, 1))
	player:SetAttribute(phonesAttribute(deck), on)
end

-- an instance named and parented last, handed back with its own type
local function placed<T>(item: T & Instance, name: string, parent: Instance): T
	item.Name = name
	item.Parent = parent
	return item
end

-- a wire from source to target, parented to `home` (an instance of ours, so it goes when ours does)
local function wire(source: Instance, target: Instance, home: Instance): Wire
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	w.Parent = home
	return w
end

local function build(id: string, folder: Folder, windowSize: Enum.AudioWindowSize): Chain
	local deck = placed(Instance.new("Folder"), id, folder)
	local chain: Chain = {
		player = placed(Instance.new("AudioPlayer"), Node.Player, deck),
		shifter = placed(Instance.new("AudioPitchShifter"), Node.Shifter, deck),
		low = placed(Instance.new("AudioEqualizer"), Node.Equalizer, deck),
		lowpass = placed(Instance.new("AudioFilter"), Node.Lowpass, deck),
		highpass = placed(Instance.new("AudioFilter"), Node.Highpass, deck),
		channel = placed(Instance.new("AudioFader"), Node.Channel, deck),
		crossfader = placed(Instance.new("AudioFader"), Node.Crossfader, deck),
		track = MixNames.Encoding.NoTrack,
		level = 1,
		startedAt = nil,
		failedAt = nil,
		phones = nil,
		outs = {},
	}
	chain.player.Looping = false
	chain.shifter.WindowSize = windowSize
	chain.low.MidRange = NumberRange.new(MixConfig.Audio.EqMid.Min, MixConfig.Audio.EqMid.Max)
	for _, filter in { chain.lowpass, chain.highpass } do
		filter.Q = MixConfig.Audio.FilterQ
	end
	local order: { Instance } =
		{ chain.player, chain.shifter, chain.low, chain.lowpass, chain.highpass, chain.channel, chain.crossfader }
	for i = 1, #order - 1 do
		wire(order[i], order[i + 1], order[i + 1])
	end
	return chain
end

local function filterType(name: string): Enum.AudioFilterType?
	return Enum.AudioFilterType:FromName(name)
end

-- the nodes set from a target and its playback
local function setNodes(chain: Chain, target: MixAudioRules.DeckTarget, playback: MixAudioRules.Playback)
	chain.player.PlaybackSpeed = playback.rate
	chain.shifter.Pitch = playback.pitch
	chain.low.LowGain, chain.low.MidGain, chain.low.HighGain = target.eq.lowDb, target.eq.midDb, target.eq.highDb
	chain.lowpass.Bypass, chain.lowpass.Frequency = target.lowpass.bypass, target.lowpass.hz
	chain.highpass.Bypass, chain.highpass.Frequency = target.highpass.bypass, target.highpass.hz
	chain.channel.Volume = playback.volume
	chain.crossfader.Volume = target.crossGain
end

function MixEngine.start(scope: Scope.Scope)
	local windowSize = Enum.AudioWindowSize:FromName(MixConfig.KeyLock.WindowSize)
	local lowType, highType =
		filterType(MixConfig.Audio.FilterTypes.Lowpass), filterType(MixConfig.Audio.FilterTypes.Highpass)
	if windowSize == nil or lowType == nil or highType == nil then
		warn(WARN .. "MixConfig names an unknown shifter window or filter type; no venue's mix is built")
		return
	end
	local warned: { [string]: boolean } = {}
	local function warnOnce(reason: string)
		if not warned[reason] then
			warned[reason] = true
			warn(WARN .. reason)
		end
	end

	local session: Scope.Scope? = nil -- the built chain's lifetime: ends when the Configuration goes or the venue changes
	local function run(config: Instance, entry: MixBound.Entry, zone: MusicState.Watch)
		local mine = Scope.new()
		session = mine
		local folder = placed(Instance.new("Folder"), entry.names.audio, SoundService)
		mine:add(folder)
		mine:add(function()
			for _, id in MixNames.Deck.Ids do
				Players.LocalPlayer:SetAttribute(MixEngine.loadAttribute(id), nil)
				Players.LocalPlayer:SetAttribute(MixEngine.errorAttribute(id), nil)
			end
		end)
		local chains: { [string]: Chain } = {}
		for _, id in MixNames.Deck.Ids do
			chains[id] = build(id, folder, windowSize)
			chains[id].lowpass.FilterType, chains[id].highpass.FilterType = lowType, highType
		end
		local zonePlayer: AudioPlayer? = nil
		local outputs: { Instance } = {}
		-- the crossfaders are wired to the venue zone player's targets, again when its player or a target changes
		local function route()
			local music = zone.player()
			if music == nil then
				warnOnce(
					"the " .. entry.zone .. " zone's player isn't on this client; the mix is not heard until it is"
				)
				return
			end
			local alive: { boolean } = {}
			for i, target in outputs do
				alive[i] = target.Parent ~= nil
			end
			if MixAudioRules.routeIntact(music == zonePlayer, alive) then
				return
			end
			zonePlayer, outputs = music, MusicFade.outputs(music)
			if #outputs == 0 then
				warnOnce(
					"the "
						.. entry.zone
						.. " zone's player has no outputs on this client yet; the mix is not heard until it does"
				)
			end
			for _, chain in chains do
				for _, w in chain.outs do
					w:Destroy()
				end
				table.clear(chain.outs)
				for _, target in outputs do
					table.insert(chain.outs, wire(chain.crossfader, target, chain.crossfader))
				end
			end
		end
		local function phones(id: string, chain: Chain, owned: boolean)
			local local_ = Players.LocalPlayer
			local on = owned and local_:GetAttribute(phonesAttribute(id)) == true
			if on and chain.phones == nil then
				local fader = placed(Instance.new("AudioFader"), Node.Phones, chain.shifter)
				local out = placed(Instance.new("AudioDeviceOutput"), Node.PhonesOut, fader)
				out.Player = local_
				wire(chain.shifter, fader, fader)
				wire(fader, out, out)
				chain.phones = { fader = fader, out = out }
			elseif not on and chain.phones ~= nil then
				chain.phones.fader:Destroy()
				chain.phones = nil
			end
			local level = local_:GetAttribute(phonesLevelAttribute(id))
			if chain.phones ~= nil then
				chain.phones.fader.Volume = if type(level) == "number" then level else MixConfig.Audio.HeadphoneLevel
			end
		end
		-- one deck: its track, its transport against the target, its nodes, its error
		local function deckStep(id: string, chain: Chain, target: MixAudioRules.DeckTarget, owned: boolean)
			local local_ = Players.LocalPlayer
			if target.track ~= chain.track then
				local asset = Kit.Sound.Assets[target.track]
				chain.track = target.track
				chain.player:Stop()
				chain.startedAt = if target.track ~= MixNames.Encoding.NoTrack then os.clock() else nil
				chain.failedAt = nil
				if asset == nil and chain.startedAt ~= nil then
					chain.failedAt, chain.startedAt = os.clock(), nil
				end
				if asset ~= nil then
					chain.player.Asset = ASSET_URI .. asset.id
					chain.level = asset.volume
				else
					chain.player.Asset = ""
					if target.track ~= MixNames.Encoding.NoTrack then
						warnOnce(
							"deck "
								.. id
								.. " has track "
								.. target.track
								.. ", which Kit.Sound.Assets doesn't list; it stays silent"
						)
					end
				end
			end
			local decision = MixAudioRules.sync(chain.player.TimePosition, target)
			setNodes(chain, target, MixAudioRules.playback(target, decision, chain.level))
			phones(id, chain, owned)
			local ready = chain.player.IsReady and chain.player.TimeLength > 0
			local clock = os.clock()
			if ready then
				chain.startedAt = nil
			elseif chain.startedAt ~= nil and MixAudioRules.loadFailed(chain.startedAt, true, clock) then
				chain.failedAt, chain.startedAt = clock, nil
			end
			local_:SetAttribute(
				MixEngine.loadAttribute(id),
				MixAudioRules.loadStatus(chain.startedAt, chain.failedAt, ready, clock)
			)
			if not ready or target.track == MixNames.Encoding.NoTrack then
				local_:SetAttribute(MixEngine.errorAttribute(id), nil)
				return
			end
			if target.playing and target.position < chain.player.TimeLength then
				if not chain.player.IsPlaying then
					chain.player.TimePosition = target.position
					chain.player:Play()
				elseif decision.action == Action.Seek then
					chain.player.TimePosition = decision.seekTo :: number
				end
				local_:SetAttribute(MixEngine.errorAttribute(id), decision.errorMs)
				return
			end
			if chain.player.IsPlaying then
				chain.player:Stop()
			end
			if decision.action == Action.Seek then
				chain.player.TimePosition = decision.seekTo :: number
			end
			local_:SetAttribute(MixEngine.errorAttribute(id), nil)
		end
		local function apply()
			local state, bad = MixState.decode(config:GetAttributes())
			if state == nil then
				warnOnce(
					"the "
						.. entry.names.state
						.. " state is unreadable ("
						.. tostring(bad)
						.. "); the mix keeps its last settings"
				)
				return
			end
			route()
			local durations: { [string]: number } = {}
			for id, chain in chains do
				if chain.player.TimeLength > 0 then
					durations[id] = chain.player.TimeLength
				end
			end
			local targets = MixAudioRules.targets(state, workspace:GetServerTimeNow(), durations)
			for id, chain in chains do
				deckStep(id, chain, targets[id], state.decks[id].owner == Players.LocalPlayer.UserId)
			end
		end
		mine:add(config.AttributeChanged:Connect(apply))
		for _, id in MixNames.Deck.Ids do
			for _, name in { phonesAttribute(id), phonesLevelAttribute(id) } do
				mine:add(Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(apply))
			end
		end
		for _, chain in chains do
			mine:add(chain.player:GetPropertyChangedSignal(READY):Connect(apply))
		end
		mine:add(config.Destroying:Connect(function()
			mine:clean()
			session = nil
		end))
		local alive = true
		mine:add(function()
			alive = false
		end)
		apply()
		task.spawn(function()
			while alive do
				task.wait(MixConfig.Listener.CheckSeconds)
				if alive then
					apply()
				end
			end
		end)
	end

	-- the bound venue's chain: built while its state is there, torn down when the venue changes
	MixBound.watch(scope, function(entry: MixBound.Entry, bound: Scope.Scope)
		local zone = MusicState.watch(entry.zone)
		bound:add(zone.destroy)
		local function watchFor(child: Instance)
			if child.Name == entry.names.state and session == nil then
				run(child, entry, zone)
			end
		end
		bound:add(ReplicatedStorage.ChildAdded:Connect(watchFor))
		bound:add(function()
			if session ~= nil then
				session:clean()
				session = nil
			end
		end)
		local existing = ReplicatedStorage:FindFirstChild(entry.names.state)
		if existing ~= nil then
			run(existing, entry, zone)
		end
	end)
end

return table.freeze(MixEngine)
