-- Every player hears the same moment of each zone's music (phase 5d, README section 14), on each client: for every
-- AudioPlayer with the playlist tag (ReplicatedStorage.SoundSync's Tag), once it is loaded and playing, its
-- TimePosition is set to the time since its TrackStart attribute on the server clock, when it is more than
-- Tolerance seconds off. It runs when a track starts, when this client finishes loading it, and when the player
-- streams in, so a late joiner starts mid-track. While a track plays, the next one's asset (the player's NextAsset
-- attribute, published by the server as it preloads it) is loaded on a silent local player wired to nothing, so the
-- track change finds it loaded; it is dropped once that track has started. Nothing it sets replicates.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.MusicSync. Mirror of
-- studio/sound/MusicSync.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local config = ReplicatedStorage:WaitForChild("SoundSync")

local function sync(player)
	local start = player:GetAttribute("TrackStart")
	if type(start) ~= "number" or not player.IsReady or not player.IsPlaying then
		return
	end
	local at = workspace:GetServerTimeNow() - start
	if at >= 0 and at < player.TimeLength and math.abs(player.TimePosition - at) > config:GetAttribute("Tolerance") then
		player.TimePosition = at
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
	player:GetAttributeChangedSignal("NextAsset"):Connect(function()
		if preload then
			preload:Destroy()
		end
		preload = Instance.new("AudioPlayer")
		preload.Asset = player:GetAttribute("NextAsset") or ""
		preload.Parent = script
	end)
	player:GetAttributeChangedSignal("TrackStart"):Connect(again)
	player:GetPropertyChangedSignal("IsReady"):Connect(function()
		if preload and player.IsReady and preload.Asset == player.Asset then
			preload:Destroy()
			preload = nil
		end
		sync(player)
	end)
	player:GetPropertyChangedSignal("IsPlaying"):Connect(again)
	sync(player)
end

local tag = config:GetAttribute("Tag")
for _, player in CollectionService:GetTagged(tag) do
	follow(player)
end
CollectionService:GetInstanceAddedSignal(tag):Connect(follow)
