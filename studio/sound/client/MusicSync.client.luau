--!strict
-- Every player hears the same moment of each zone's music (phase 5d, README section 14), on each client: for every
-- AudioPlayer with the playlist tag (ReplicatedStorage.SoundSync's Tag), once it is loaded, a player that is not
-- playing is started when the server clock is inside the track from its TrackStart attribute (this client's copy
-- stops itself at the old track's end, which can come before the new track's attributes arrive, and the server's
-- own IsPlaying never changes at a track change); then its TimePosition is set to the time since TrackStart, when
-- it is more than Tolerance seconds off. While the player carries PausedAt (the staff's pause, phase 5q), this
-- client's copy is stopped and held at PausedAt seconds instead; a resume clears it with a new TrackStart, and the
-- copy plays on from there. The rule is ReplicatedStorage.DalbitSound.Transport's. It runs when a track starts, when
-- the asset changes, on a pause or resume, when this client finishes loading it, when the player stops and when the
-- player streams in, so a late joiner starts mid-track (or holds a paused one). A player the server has stopped is
-- not started: past the track's end the clock is outside the window.
-- While a track plays, the next one's asset (the player's NextAsset attribute, published by the server as it
-- preloads it) is loaded on a silent local player wired to nothing, so the track change finds it loaded; it is
-- dropped once that track has started. Nothing it sets replicates. A player that loses the tag or leaves this client
-- (streamed out) has its connections disconnected and its preload dropped; it is followed afresh when it is back.
-- A zone with a CROSSFADE set (SoundSync's Crossfade_<zone>) overlaps its tracks: MusicFade lays the old track's tail under
-- the new one, called at the start of every sync.
-- A zone handed to a player DJ's decks (SoundSync's Handed_<zone> true, for the player's Zone; Playlists.hand) is left
-- stopped: its copy stops, its next track's preload is dropped as the hand arrives, and MusicFade forgets it, so the
-- release's track starts with no tail of the old. After the release it stays stopped until the player shows a new
-- TrackStart or asset (Transport.held), so the old track is never restarted whichever attribute arrives first. Each sync
-- runs on a change of Handed_<zone> too.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.MusicSync. Mirror of
-- studio/sound/client/MusicSync.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the names module's own name: the one name this script needs before it has the names
local SOUND_NAMES = "SoundNames"
type SoundNamesT = typeof(require(script.Parent.SoundNames))
local ListenerClock = require("../DalbitMix/ListenerClock")
local MusicFade = require(script.Parent.MusicFade)
local folder = script.Parent :: Instance
local N = require(folder:WaitForChild(SOUND_NAMES)) :: SoundNamesT

local config = ReplicatedStorage:WaitForChild(N.Inst.SoundSync)
local Transport = require(script.Parent.Transport)
local crossfade = MusicFade.new(config)

-- Roblox's property names this script follows on a player (properties, not names the sound system owns)
local ASSET, IS_READY, IS_PLAYING = "Asset", "IsReady", "IsPlaying"

local function state(player: AudioPlayer)
	local paused = player:GetAttribute(N.Attr.PausedAt)
	local start = player:GetAttribute(N.Attr.TrackStart)
	return {
		start = if type(start) == "number" then start else nil,
		pausedAt = if type(paused) == "number" then paused else nil,
		now = ListenerClock.now(),
		ready = player.IsReady,
		length = player.TimeLength,
		position = player.TimePosition,
		playing = player.IsPlaying,
		tolerance = config:GetAttribute(N.Attr.Tolerance) :: number,
	}
end

-- whether the player's zone is handed to a player DJ's decks
local function handed(player: AudioPlayer): boolean
	local zone = player:GetAttribute(N.Attr.Zone)
	return type(zone) == "string" and config:GetAttribute(N.Prefix.Handed .. zone) == true
end

-- one followed player: its connections, the silent player loading its NextAsset and, through a hand-over, the track
-- its copy had (Transport.held)
type Followed = { connections: { RBXScriptConnection }, preload: AudioPlayer?, mark: Transport.Mark? }

-- true (its copy stopped) while the player's zone is handed, or its release's track hasn't arrived
local function hold(player: AudioPlayer, f: Followed): boolean
	local start = player:GetAttribute(N.Attr.TrackStart)
	local seen = { start = if type(start) == "number" then start else nil, asset = player.Asset }
	local held, mark = Transport.held(handed(player), f.mark, seen)
	f.mark = mark
	if held then
		crossfade.forget(player)
		if player.IsPlaying then
			player:Stop()
		end
	end
	return held
end

local function sync(player: AudioPlayer, f: Followed)
	if hold(player, f) then
		return
	end
	crossfade.observe(player) -- a CROSSFADE zone's new track gets the old one's tail (MusicFade)
	local stop, play, seek = Transport.client(state(player))
	if stop then
		-- the seek from where the stopped copy stands
		player:Stop()
		local s = state(player)
		s.playing = false
		stop, play, seek = Transport.client(s)
	end
	if play then
		player:Play()
	end
	if seek ~= nil then
		player.TimePosition = seek
	end
end

-- players followed now, each until it loses the tag or leaves this client
local followed: { [Instance]: Followed } = {}
-- the players warned of as having no Zone, by full name
local warnedZone: { [string]: boolean } = {}

local function follow(instance: Instance)
	if followed[instance] ~= nil then
		return
	end
	if not instance:IsA("AudioPlayer") then
		warn(
			"DalbitSound.MusicSync: "
				.. instance:GetFullName()
				.. " has the playlist tag but is no AudioPlayer; not synced"
		)
		return
	end
	local player = instance :: AudioPlayer
	local f: Followed = { connections = {}, preload = nil, mark = nil }
	followed[player] = f
	local function again()
		sync(player, f)
	end
	local function on(signal: RBXScriptSignal, callback: () -> ())
		table.insert(f.connections, signal:Connect(callback))
	end
	on(player:GetAttributeChangedSignal(N.Attr.NextAsset), function()
		if f.preload ~= nil then
			f.preload:Destroy()
		end
		local asset = player:GetAttribute(N.Attr.NextAsset)
		local preload = Instance.new("AudioPlayer")
		preload.Asset = if type(asset) == "string" then asset else ""
		preload.Parent = script
		f.preload = preload
	end)
	on(player:GetAttributeChangedSignal(N.Attr.TrackStart), again)
	on(player:GetAttributeChangedSignal(N.Attr.PausedAt), again)
	on(player:GetPropertyChangedSignal(ASSET), again)
	on(player:GetPropertyChangedSignal(IS_READY), function()
		local preload = f.preload
		if preload ~= nil and player.IsReady and preload.Asset == player.Asset then
			preload:Destroy()
			f.preload = nil
		end
		sync(player, f)
	end)
	on(player:GetPropertyChangedSignal(IS_PLAYING), again)
	local zone = player:GetAttribute(N.Attr.Zone)
	if type(zone) == "string" then
		on(config:GetAttributeChangedSignal(N.Prefix.Handed .. zone), function()
			if handed(player) and f.preload ~= nil then
				f.preload:Destroy() -- the next track the house had loading won't play
				f.preload = nil
			end
			sync(player, f)
		end)
	elseif warnedZone[player:GetFullName()] == nil then
		warnedZone[player:GetFullName()] = true -- once per player: it can stream out and in again
		warn(
			"DalbitSound.MusicSync: "
				.. player:GetFullName()
				.. " has no Zone; a hand-over to a player DJ won't stop it"
		)
	end
	sync(player, f)
end

local function unfollow(instance: Instance)
	local f = followed[instance]
	if f == nil then
		return
	end
	followed[instance] = nil
	crossfade.forget(instance :: AudioPlayer)
	for _, connection in f.connections do
		connection:Disconnect()
	end
	if f.preload ~= nil then
		f.preload:Destroy()
	end
end

local tag = config:GetAttribute(N.Attr.Tag)
if type(tag) ~= "string" then
	warn("DalbitSound.MusicSync: SoundSync has no Tag; no music sync")
	return
end
for _, player in CollectionService:GetTagged(tag) do
	follow(player)
end
-- the client's lifetime: the playlist players come and go with streaming, this script stays
CollectionService:GetInstanceAddedSignal(tag):Connect(follow)
CollectionService:GetInstanceRemovedSignal(tag):Connect(unfollow)
