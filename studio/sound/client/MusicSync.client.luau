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
-- dropped once that track has started. Nothing it sets replicates.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.MusicSync. Mirror of
-- studio/sound/client/MusicSync.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the names module's own name: the one name this script needs before it has the names
local SOUND_NAMES = "SoundNames"
local folder = script.Parent
local N = require(folder:WaitForChild(SOUND_NAMES))

local config = ReplicatedStorage:WaitForChild(N.Inst.SoundSync)
local Transport = require(folder:WaitForChild(N.Module.Transport))

local function state(player)
	local paused = player:GetAttribute(N.Attr.PausedAt)
	return {
		start = player:GetAttribute(N.Attr.TrackStart),
		pausedAt = if type(paused) == "number" then paused else nil,
		now = workspace:GetServerTimeNow(),
		ready = player.IsReady,
		length = player.TimeLength,
		position = player.TimePosition,
		playing = player.IsPlaying,
		tolerance = config:GetAttribute(N.Attr.Tolerance),
	}
end

local function sync(player)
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
	if seek then
		player.TimePosition = seek
	end
end

-- players already followed (a player streamed out and in again is tagged afresh)
local followed = setmetatable({}, { __mode = "k" })

local function follow(player)
	if followed[player] then
		return
	end
	followed[player] = true
	local function again()
		sync(player)
	end
	local preload = nil -- the silent player loading NextAsset
	player:GetAttributeChangedSignal(N.Attr.NextAsset):Connect(function()
		if preload ~= nil then
			preload:Destroy()
		end
		local asset = player:GetAttribute(N.Attr.NextAsset)
		preload = Instance.new("AudioPlayer")
		preload.Asset = if asset ~= nil then asset else ""
		preload.Parent = script
	end)
	player:GetAttributeChangedSignal(N.Attr.TrackStart):Connect(again)
	player:GetAttributeChangedSignal(N.Attr.PausedAt):Connect(again)
	player:GetPropertyChangedSignal("Asset"):Connect(again)
	player:GetPropertyChangedSignal("IsReady"):Connect(function()
		if preload ~= nil and player.IsReady and preload.Asset == player.Asset then
			preload:Destroy()
			preload = nil
		end
		sync(player)
	end)
	player:GetPropertyChangedSignal("IsPlaying"):Connect(again)
	sync(player)
end

local tag = config:GetAttribute(N.Attr.Tag)
for _, player in CollectionService:GetTagged(tag) do
	follow(player)
end
CollectionService:GetInstanceAddedSignal(tag):Connect(follow)
