--!strict
-- The player's volumes (phase 5q, README section 29), on each client: every sound the player hears runs through its
-- group's local fader, set to the player's setting for that group (the attribute Prefix .. group, Setting_Music and so
-- on; the panel sets it locally at once and the server keeps it). The new audio API takes no SoundGroups, so the
-- groups are local AudioFaders at the end of each chain (MixerGraph): for every Wire into an AudioEmitter or an
-- AudioDeviceOutput, its source's group fader goes between them, made here, fed from the source by a local Wire, and
-- the Wire is re-pointed from it. A client's change to a replicated Wire stays on this client (properties replicate
-- from the server only) and holds until the server sets that property again, which nothing does after the build; a
-- model that streams out and in comes back as fresh Wires, taken here again as they arrive. The fader sits after
-- every server and room fader (Playlists sets each track's Volume on its player; MusicRooms, the walla, the rain and
-- the sizzle set theirs), so the mix's own values are never touched, and after the player, so ClubRig's analyzer,
-- wired off the set's player, follows the music at any volume.
-- The groups (Config.Settings, Kit.Settings): a player tagged MusicTag, or MusicTailTag (the
-- local tag MusicFade puts on a crossfade's tail before it wires it), is MusicGroup; one in a model with a Humanoid (a
-- character's sounds, an NPC's footsteps) CharacterGroup; one whose asset has an attribute AssetPrefix .. <id> in
-- Settings.Groups that group (the playlists' tracks, and the effects: the sizzle, the kitchen, the lift dings, the
-- doors, the cars' hum and chime); anything else DefaultGroup (the walla, rain, wind, the street, the garden, the
-- taxis). Chains that start elsewhere (voice chat's microphones, the listener) get no group fader. Every legacy Sound
-- (the classic character sounds) with no SoundGroup goes in a local SoundGroup at LegacyGroup's volume.
-- Tipsy's muffle (brief 37 answers 105 to 115; TipsyMuffle) is started here and fed every Wire after the graph: each
-- AudioDeviceOutput gets one local low-pass and echo chain in front of it, every Wire into the output re-pointed to the
-- chain's input (the listener's, so every emitter and audio-API voice chat, and chains wired straight to an output),
-- and the legacy SoundGroup carries an equalizer and an echo. The graph takes a chain's input for an output (a Wire
-- into it gets its group fader as into the output) and leaves the rest of the chain alone, so the fader stays before
-- the muffle in whatever order the two see a Wire.
-- A group is read when a source's fader is made, and the music tag (Playlists adds it after the zone's player is built)
-- can reach this client after the player's Wires, so a player's tag added or removed regroups it (MixerGraph.regroup):
-- its faders move to the group it now has, whatever order the tag and the Wires arrive in.
-- It follows Workspace and SoundService as instances arrive (streamed carriers, the clients' own taxis, street cars and
-- NPC footsteps), and a Wire whose ends change, and drops what it holds for an instance as that instance leaves the game
-- (InstanceGone; its tables are strong, since a weak one loses a server-built player's fader while the player is still
-- there). Nothing it makes or sets replicates. Its names: SettingsNames.
-- ResidenceMix silences exterior sources at this client's final group
-- faders. Entering or leaving reapplies the current sliders. The source
-- transports, room faders, microphone and listener are untouched.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Mixer. Mirror of
-- studio/player/client/Mixer.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local ResidenceMix = require("./ResidenceMix")

local folder = script.Parent
local PlayerNames = require("./PlayerNames")
local Names = require("./SettingsNames")
local InstanceGone = require("./InstanceGone")
local MixerGraph = require("./MixerGraph")
local SettingsRules = require("./SettingsRules")
local TipsyMuffle = require("./TipsyMuffle")
local CONFIG = PlayerNames.Config
local settings = folder:WaitForChild(CONFIG.Player):WaitForChild(CONFIG.Settings)
local groups = settings:WaitForChild(CONFIG.Groups)
local function cfg(name: string): any
	return settings:GetAttribute(name)
end

local player = Players.LocalPlayer
local rules = SettingsRules.fromConfig(cfg)
local PREFIX: string = cfg("Prefix")
local MAP = table.freeze({
	MusicGroup = cfg("MusicGroup"),
	CharacterGroup = cfg("CharacterGroup"),
	DefaultGroup = cfg("DefaultGroup"),
})
local MUSIC_TAG: string = cfg("MusicTag")
local TAIL_TAG: string = cfg("MusicTailTag")
local LEGACY: string = cfg("LegacyGroup")

-- Roblox's audio classes as the graph sorts them: the player, the outputs, the chains that start elsewhere than a
-- player, and the class prefix every other audio processor shares
local PLAYER_CLASS = "AudioPlayer"
local OUTPUTS = table.freeze({ AudioEmitter = true, AudioDeviceOutput = true })
local SOURCES = table.freeze({ AudioListener = true, AudioDeviceInput = true })
local AUDIO_PREFIX = "Audio"
local ASSET_ID = "^rbxassetid://(%d+)$" -- an AudioPlayer's Asset: its id

-- in a model with a Humanoid, at any depth: a character's or an NPC's
local function inCharacter(inst: Instance): boolean
	local m = inst:FindFirstAncestorWhichIsA("Model")
	while m ~= nil do
		if m:FindFirstChildOfClass(PlayerNames.Roblox.Humanoid) ~= nil then
			return true
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

-- the legacy Sounds' group
local legacy = Instance.new("SoundGroup")
legacy.Name = Names.FaderPrefix .. LEGACY
legacy.Parent = SoundService

-- the tipsy muffle: in front of every device output and on the legacy group
local muffle = TipsyMuffle.start(legacy)
local MUFFLE_ROLE = TipsyMuffle.ROLE

local apartment = ResidenceMix.new(legacy, inCharacter)
local KIND = MixerGraph.KIND
local graph = MixerGraph.new({
	kind = function(inst: Instance): string
		-- a muffle chain's input stands in for its output; the rest of the chain is the muffle's own
		local role = muffle.role(inst)
		if role == MUFFLE_ROLE.Input then
			return KIND.Output
		elseif role == MUFFLE_ROLE.Inner then
			return KIND.Other
		end
		local class = inst.ClassName
		if class == PLAYER_CLASS then
			return KIND.Player
		elseif OUTPUTS[class] == true then
			return KIND.Output
		elseif SOURCES[class] == nil and string.sub(class, 1, #AUDIO_PREFIX) == AUDIO_PREFIX then
			return KIND.Node
		end
		return KIND.Other
	end,
	source = function(w: Wire): Instance?
		return w.SourceInstance
	end,
	target = function(w: Wire): Instance?
		return w.TargetInstance
	end,
	setSource = function(w: Wire, inst: Instance)
		w.SourceInstance = inst
	end,
	classify = function(p: AudioPlayer): string
		local id = string.match(p.Asset, ASSET_ID)
		return MixerGraph.classify({
			tagged = CollectionService:HasTag(p, MUSIC_TAG),
			tail = CollectionService:HasTag(p, TAIL_TAG),
			character = inCharacter(p),
			assetGroup = if id ~= nil then groups:GetAttribute(Names.AssetPrefix .. id) else nil,
		}, MAP)
	end,
	fader = function(source: Instance, group: string): (AudioFader, Wire)
		local f = Instance.new("AudioFader")
		f.Name = Names.FaderPrefix .. group
		f.Volume = 0 -- set by the graph before this path reaches an output
		f.Parent = source
		local w = Instance.new("Wire")
		w.SourceInstance = source
		w.TargetInstance = f
		w.Parent = f
		return f, w
	end,
	volume = apartment.volume,
	rename = function(f: AudioFader, group: string)
		f.Name = Names.FaderPrefix .. group
	end,
	onGone = InstanceGone.when,
}, MAP.MusicGroup)

-- waiting Wires are tried again once, after the arrivals of the moment
local retryDue = false
local function retrySoon()
	if not retryDue then
		retryDue = true
		task.defer(function()
			retryDue = false
			graph:retry()
		end)
	end
end

-- Wires whose ends are followed: each one's connections, which end with it (disconnected as it leaves the game)
local watched: { [Wire]: { RBXScriptConnection } } = {}
local function consider(w: Wire)
	graph:consider(w)
	muffle.wrap(w)
	retrySoon()
end

local function watch(w: Wire)
	local function changed()
		consider(w)
	end
	local connections = {
		w:GetPropertyChangedSignal("SourceInstance"):Connect(changed),
		w:GetPropertyChangedSignal("TargetInstance"):Connect(changed),
	}
	watched[w] = connections
	InstanceGone.when(w, function()
		for _, connection in connections do
			connection:Disconnect()
		end
		watched[w] = nil
	end)
end

local function take(inst: Instance)
	if inst:IsA("Wire") then
		if watched[inst] == nil then
			watch(inst)
		end
		consider(inst)
	elseif inst:IsA("Sound") then
		if inst.SoundGroup == nil or inst.SoundGroup == legacy then
			apartment.legacy(inst)
		end
	end
end

-- the group volumes: the player's settings, the defaults until they arrive
local function apply(name: string)
	local v = player:GetAttribute(PREFIX .. name)
	if type(v) ~= "number" then
		v = rules.defaults[name]
	end
	graph:setVolume(name, v)
	if name == LEGACY then
		legacy.Volume = v
	end
end
for name, kind in rules.kinds do
	if kind == SettingsRules.KIND.Slider then
		-- script-lifetime: the player's settings for as long as they play
		player:GetAttributeChangedSignal(PREFIX .. name):Connect(function()
			apply(name)
		end)
		apply(name)
	end
end

-- SoundService listens at the character. Hold its last position through
-- respawn. On initial join a camera may already be inside the apartment.
local function listen()
	local body = player.Character
	local root = if body ~= nil then body.PrimaryPart else nil
	if root ~= nil then
		apartment.move(root.Position)
	end
end
local camera = workspace.CurrentCamera
if camera ~= nil then
	apartment.move(camera.CFrame.Position)
end
listen()
local listening = RunService.PostSimulation:Connect(listen)

for _, root: Instance in { workspace, SoundService } do
	root.DescendantAdded:Connect(take) -- script-lifetime: the client's whole session
	for _, inst in root:GetDescendants() do
		take(inst)
	end
end

-- a player's music tag added or removed: its faders take the group it now has
local function tagChanged(inst: Instance)
	if inst.ClassName == PLAYER_CLASS then
		graph:regroup(inst)
	end
end
-- script-lifetime: the client's whole session
CollectionService:GetInstanceAddedSignal(MUSIC_TAG):Connect(tagChanged)
CollectionService:GetInstanceRemovedSignal(MUSIC_TAG):Connect(tagChanged)

-- the muffle ends with the script
local stopping: RBXScriptConnection? = nil
stopping = script.Destroying:Connect(function()
	if stopping ~= nil then
		stopping:Disconnect()
	end
	listening:Disconnect()
	apartment.restore()
	muffle.stop()
end)
