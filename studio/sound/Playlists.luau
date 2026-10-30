-- The zone playlists (phase 5d, README section 14), on the server: for each zone in Kit.Sound.Playlists, its music
-- player in Workspace.Dalbit.Building.Sound.Sound_<zone> (the AudioPlayer named by the list's first key) plays the
-- list's tracks in turn, one at a time, so the emitters it is wired to, and anything reading it (ClubRig's
-- analyzer), keep working. The order is a shuffle: every track once before any repeats, and a new round never
-- starts with the track that just played. A track plays for its TimeLength on the server clock, then the next
-- starts. Each next track is loaded on a silent probe first, so the music plays on until it is ready; one that
-- doesn't load within Kit.Sound.Sync.loadTimeout is dropped from that zone's list for the server's life (a withdrawn
-- library track), and a zone with none left that loads loops its built track. Each start sets the player's Asset
-- and Volume (the track's Kit.Sound.Assets entry) and its attributes Track (the asset key) and TrackStart
-- (workspace:GetServerTimeNow() as it starts), which MusicSync reads on each client to seek to the shared moment.
-- Every playlist player carries the tag Kit.Sound.Sync.tag; ReplicatedStorage.SoundSync (a Configuration) carries
-- Tag and Tolerance for the clients.
-- The phase 6 DJ: skip(zone) starts the next track now; pick(zone, key) plays the asset `key` now and carries on
-- with the shuffle after it; current(zone) returns the playing key.
-- ModuleScript at ServerScriptService.DalbitSound.Playlists; the Script beside it calls start().
-- Mirror of studio/sound/Playlists.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local S = Kit.Sound

local Playlists = {}
local zones = {} -- zone name -> { name, player, built (its asset and volume as built), list (this server's copy), bag,
-- now, token }
local rng = Random.new()

-- the next key from the zone's shuffled bag, refilled when empty
local function draw(z)
	if #z.bag == 0 then
		z.bag = table.clone(z.list)
		rng:Shuffle(z.bag)
		if #z.bag > 1 and z.bag[1] == z.now then
			z.bag[1], z.bag[#z.bag] = z.bag[#z.bag], z.bag[1]
		end
	end
	return table.remove(z.bag, 1)
end

-- whether the asset `a` loads, and its length: a silent probe player (wired to nothing) loads it while the zone's
-- music plays on; nil if it doesn't load within Kit.Sound.Sync.loadTimeout or the zone moves on meanwhile
local function probe(z, a, my)
	local q = Instance.new("AudioPlayer")
	q.Asset = "rbxassetid://" .. a.id
	q.Parent = script
	local waited = 0
	while not (q.IsReady and q.TimeLength > 0) and waited < S.Sync.loadTimeout and z.token == my do
		waited += task.wait()
	end
	local length = q.IsReady and q.TimeLength > 0 and q.TimeLength or nil
	q:Destroy()
	return length
end

-- start `key` (or the next drawn) on the zone's player once it has loaded; any earlier start still loading gives way
local function advance(z, key)
	z.token += 1
	local my = z.token
	key = key or draw(z)
	local a = S.Assets[key]
	local length = probe(z, a, my)
	if z.token ~= my then
		return
	end
	local p = z.player
	if not length then
		-- a library track can be withdrawn: drop it for this server's life; with none left that loads, the zone
		-- falls back to its built track on a loop
		local i = table.find(z.list, key)
		if i and #z.list > 1 then
			table.remove(z.list, i)
			warn("DalbitSound: " .. key .. " (" .. a.id .. ") didn't load; dropped from " .. z.name)
			task.defer(advance, z)
		else
			warn("DalbitSound: no track of " .. z.name .. " loads; looping the built track")
			p.Asset, p.Volume, p.Looping = z.built.asset, z.built.volume, true
			p:Play()
		end
		return
	end
	p:Stop()
	p.Asset = "rbxassetid://" .. a.id
	p.Volume = a.volume
	z.now = key
	p.TimePosition = 0
	-- the start first, so a client seeking on the play already has it
	p:SetAttribute("Track", key)
	p:SetAttribute("TrackStart", workspace:GetServerTimeNow())
	p:Play()
	task.delay(length, function()
		if z.token == my then
			advance(z)
		end
	end)
end

function Playlists.start()
	local config = Instance.new("Configuration")
	config.Name = "SoundSync"
	config:SetAttribute("Tag", S.Sync.tag)
	config:SetAttribute("Tolerance", S.Sync.tolerance)
	config.Parent = ReplicatedStorage
	local sound = workspace:WaitForChild("Dalbit"):WaitForChild("Building"):WaitForChild("Sound")
	for name, list in S.Playlists do
		assert(table.find(S.Zones[name].sounds, list[1]), "Kit.Sound.Playlists." .. name .. ": its first key names no player")
		local player = sound:WaitForChild("Sound_" .. name):WaitForChild(list[1])
		local built = { asset = player.Asset, volume = player.Volume }
		player.Looping = false
		CollectionService:AddTag(player, S.Sync.tag)
		local z = { name = name, player = player, built = built, list = table.clone(list), bag = {}, now = nil, token = 0 }
		zones[name] = z
		task.spawn(advance, z)
	end
end

local function zoneOf(zone)
	local z = zones[zone]
	assert(z, "Playlists: no playlist zone " .. tostring(zone))
	return z
end

function Playlists.skip(zone)
	task.spawn(advance, zoneOf(zone))
end

function Playlists.pick(zone, key)
	assert(S.Assets[key], "Playlists.pick: no asset " .. tostring(key))
	task.spawn(advance, zoneOf(zone), key)
end

function Playlists.current(zone)
	return zoneOf(zone).now
end

return Playlists
