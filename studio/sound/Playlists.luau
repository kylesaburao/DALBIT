-- The zone playlists (phase 5d, README section 14), on the server: for each zone in Kit.Sound.Playlists, its music
-- player in Workspace.Dalbit.Building.Sound.Sound_<zone> (the AudioPlayer named by the list's first key) plays the
-- tracks of its list in force (from the start its Kit.Sound.Rotation list) in turn, one at a time, so the emitters it
-- is wired to, and anything reading it (ClubRig's analyzer), keep working. The order is DalbitSound.Shuffle's draw: a
-- shuffle, every track once before any repeats and a new round never starting with the track that just played; where
-- the zone has a Kit.Sound.PartyShare, its party tracks on the list take that share of the plays, never two running
-- (ECLIPSE's hard set on a normal night). A track plays for its TimeLength on the server clock, then the next
-- starts. Kit.Sound.Sync.lead seconds before a track's end the next is loaded on a silent probe, so it starts at the
-- end with no gap; its asset is published on the player as NextAsset meanwhile, for the clients to load it too. One
-- that doesn't load within Kit.Sound.Sync.loadTimeout is dropped from that zone's list for the server's life (a
-- withdrawn library track) and the next drawn in its place (if the lead runs out first, the next starts as soon as it
-- loads), and a zone with none left that loads loops its built track. Each start sets the player's Asset and Volume
-- (the track's Kit.Sound.Assets entry) and its attributes Track (the asset key) and TrackStart
-- (the server time it starts at), which MusicSync reads on each client to seek to the shared moment. NextStart, also
-- on the player, is the server time the next track starts, published as soon as it is known (Transport): at each start
-- its natural end, TrackStart plus the track's length; for a skip or pick, one reach (Kit.Sound.Sync.PressLead) after
-- the new track has loaded, and the track then starts exactly then, so the deck DJ's PLAY press (the club's DjGear)
-- lands on its first frame; a next track that loads past the planned end starts, and is republished, one reach on.
-- It is cleared while a skip or pick loads, while paused (a resume publishes it again) and while the built track loops.
-- Every playlist player carries the tag Kit.Sound.Sync.tag; ReplicatedStorage.SoundSync (a Configuration) carries
-- Tag and Tolerance for the clients.
-- The staff's controls (phase 5q, the STAFF panel's MUSIC and /music, through ServerScriptService.DalbitSky.Sky;
-- README section 14) and the phase 6 DJ: skip(zone) starts the next track one reach after it loads; pick(zone, key)
-- plays the asset `key` the same way and carries on with the shuffle after it; pause(zone) holds the track where it is: the player's PausedAt
-- attribute is set to the seconds reached (ReplicatedStorage.DalbitSound.Transport) and then it stops, so every
-- client holds its copy there, and the next track's preload is called off; resume(zone) carries on from PausedAt:
-- TrackStart is set that far before now, PausedAt cleared and the player started, and the next track is loaded on
-- time from the new start. Every track start clears PausedAt, so a skip or pick while paused plays; Track, TrackStart
-- and the player's TimePosition stay coherent through each, which ECLIPSE's cue maps (ClubRig) read. setList(zone,
-- keys) puts `keys` in place of the zone's list (the event mode's Kit.Sound.Party, and back): the draw goes on from
-- the zone's same bags, so a track played under one list isn't repeated under the other until the rest of its round
-- has played (DalbitSound.Shuffle); the track playing carries on if it is on the new list and the zone isn't paused (a next already
-- drawn from the old list is dropped and drawn again from the new one, so a change inside the lead can leave a short
-- gap while it loads), else the next starts now. A track off the zone's own Kit.Sound.Rotation list plays at the
-- zone's built track's volume (its first key's Assets entry), so a party list borrowed from another zone keeps this
-- zone's level. current(zone) returns
-- the playing key, paused(zone) whether it is paused and list(zone) a copy of its list. seek(zone, seconds) moves the
-- playing track to `seconds` in (from its end when negative; Transport.seek): TrackStart that far before now, the
-- player's TimePosition, NextStart and the next track's preload from the new start, as a resume does; while paused,
-- PausedAt moves there instead (a Studio and staff test hook: Sound's watch on Kit.Sound.Staff.SeekAttribute).
-- Clients take it as a jump: MusicSync re-seeks, ClubCues skips the cues passed, DjGear plans from the new start. A call for a zone not yet
-- started, or with no playlist, does nothing and returns nil.
-- For the STAFF panel (which can't rely on the players, as they stream), ReplicatedStorage.SoundSync carries each
-- zone's Track_<zone> (the key playing), Paused_<zone> (true while paused) and List_<zone> (its list, comma-joined).
-- ModuleScript at ServerScriptService.DalbitSound.Playlists; the Script beside it calls start().
-- Mirror of studio/sound/Playlists.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local N = require(ReplicatedStorage.DalbitSound.SoundNames)
local Transport = require(ReplicatedStorage:WaitForChild(N.Module.Folder):WaitForChild(N.Module.Transport))
local Shuffle = require(script.Parent:WaitForChild(N.Module.Shuffle))
local S = Kit.Sound
local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id

local Playlists = {}
local zones = {} -- zone name -> { name, player, built (its asset and volume as built), list (this server's copy), bags,
-- now, start (its TrackStart), length (nil while the built track loops), paused (PausedAt, nil while playing), token }
local rng = Random.new()
local function random()
	return rng:NextNumber()
end
local config = nil -- ReplicatedStorage.SoundSync, made by start()

-- the zone's state for the STAFF panel, on SoundSync
local function publish(z)
	config:SetAttribute(N.Prefix.Track .. z.name, z.now)
	config:SetAttribute(N.Prefix.Paused .. z.name, z.paused ~= nil)
	config:SetAttribute(N.Prefix.List .. z.name, table.concat(z.list, N.ListSeparator))
end

-- the volume `key` plays at in zone z: its own, on the zone's own list; else the zone's built track's
local function volume(z, key)
	local own = S.Rotation[z.name]
	return S.Assets[if table.find(own, key) then key else own[1]].volume
end

-- the next key of the zone's list, after the one playing
local function draw(z)
	return Shuffle.draw(z.list, S.Party[z.name], S.PartyShare[z.name], z.now, z.bags, random)
end

-- whether the asset `a` loads, and its length: a silent probe player (wired to nothing) loads it while the zone's
-- music plays on; nil if it doesn't load within Kit.Sound.Sync.loadTimeout or the zone moves on meanwhile. A probe
-- that loads is returned too, kept until its track starts so the asset stays loaded; the caller destroys it.
local function probe(z, a, my)
	local q = Instance.new("AudioPlayer")
	q.Asset = ASSET_URI .. a.id
	q.Parent = script
	local waited = 0
	while not (q.IsReady and q.TimeLength > 0) and waited < S.Sync.loadTimeout and z.token == my do
		waited += task.wait()
	end
	if q.IsReady and q.TimeLength > 0 and z.token == my then
		return q.TimeLength, q
	end
	q:Destroy()
	return nil
end

-- the next track that loads, `key` first if given, else drawn: its key, length and probe. A library track can be
-- withdrawn: one that doesn't load is dropped for this server's life and the next drawn; nil once none left loads
-- (or the zone moves on). The next track's asset is published on the player (NextAsset) as soon as it loads, so each
-- client can load it before it starts (MusicSync).
local function nextTrack(z, my, key)
	while z.token == my do
		key = key or draw(z)
		local a = S.Assets[key]
		local length, q = probe(z, a, my)
		if length ~= nil then
			z.player:SetAttribute(N.Attr.NextAsset, q.Asset)
			return key, length, q
		elseif z.token ~= my then
			return nil
		end
		local i = table.find(z.list, key)
		if i == nil or #z.list <= 1 then
			return nil
		end
		table.remove(z.list, i)
		publish(z)
		warn("DalbitSound: " .. key .. " (" .. a.id .. ") didn't load; dropped from " .. z.name)
		key = nil
	end
	return nil
end

-- a zone with no track left that loads loops its built track
local function fallBack(z)
	warn("DalbitSound: no track of " .. z.name .. " loads; looping the built track")
	local p = z.player
	z.now, z.length, z.paused = nil, nil, nil
	p:SetAttribute(N.Attr.PausedAt, nil)
	p:SetAttribute(N.Attr.NextStart, nil)
	p.Asset, p.Volume, p.Looping = z.built.asset, z.built.volume, true
	p:Play()
	publish(z)
end

local carryOn -- below: the next track at the end of this one

-- the zone's track `key` (`length` seconds) plays on from `offset` seconds into it (0 for a new track, loaded on probe
-- `q`, starting at the server time `at`, now or just past; PausedAt for a resume, already loaded); its end is
-- published as NextStart; Kit.Sound.Sync.lead seconds before its end the next is loaded, and it starts at the end, so
-- the music runs on without a gap
local function play(z, my, key, length, q, offset, at)
	local p, a = z.player, S.Assets[key]
	local resuming = offset > 0 and z.now == key
	if not resuming then
		p:Stop()
		p.Asset = ASSET_URI .. a.id
		p.Volume = volume(z, key)
	end
	z.now, z.length, z.paused = key, length, nil
	local now = workspace:GetServerTimeNow()
	local start = if at ~= nil then at else Transport.resume(offset, now)
	p.TimePosition = if at ~= nil then Transport.offset(at, now) else offset
	-- the start first, so a client seeking on the play already has it; PausedAt cleared last, so a client never sees
	-- an unpaused player with the old start
	z.start = start
	p:SetAttribute(N.Attr.Track, key)
	p:SetAttribute(N.Attr.TrackStart, start)
	p:SetAttribute(N.Attr.NextStart, Transport.nextStart(start, length))
	p:SetAttribute(N.Attr.PausedAt, nil)
	p:Play()
	publish(z)
	if q ~= nil then
		q:Destroy()
	end
	task.delay(Transport.loadAt(start, length, S.Sync.lead, workspace:GetServerTimeNow()), function()
		carryOn(z, my, start, length)
	end)
end

-- Kit.Sound.Sync.lead before the end of the track that started at `start` (`length` seconds): the next is loaded, and
-- starts at the end; nothing once the zone has moved on (token)
function carryOn(z, my, start, length)
	if z.token ~= my then
		return
	end
	local nextKey, nextLength, nextQ = nextTrack(z, my)
	if z.token ~= my then
		return
	end
	-- at the end; loaded past it, one reach on (NextStart republished)
	local planned = Transport.nextStart(start, length)
	local at = Transport.nextAt(planned, workspace:GetServerTimeNow(), S.Sync.PressLead)
	if nextKey ~= nil and at ~= planned then
		z.player:SetAttribute(N.Attr.NextStart, at)
	end
	local left = at - workspace:GetServerTimeNow()
	if left > 0 then
		task.wait(left)
	end
	if z.token ~= my then
		if nextQ ~= nil then
			nextQ:Destroy()
		end
	elseif nextKey ~= nil then
		play(z, my, nextKey, nextLength, nextQ, 0, at)
	else
		fallBack(z)
	end
end

-- start `key` (or the next drawn) on the zone's player one reach (Kit.Sound.Sync.PressLead) after it has loaded, that
-- start published as NextStart once known (cleared meanwhile); any earlier start or preload still running gives way
local function advance(z, key)
	z.token += 1
	local my = z.token
	z.player:SetAttribute(N.Attr.NextStart, nil)
	local nextKey, length, q = nextTrack(z, my, key)
	local at = nil
	if z.token == my and nextKey ~= nil then
		at = Transport.pressAt(workspace:GetServerTimeNow(), S.Sync.PressLead)
		z.player:SetAttribute(N.Attr.NextStart, at)
		task.wait(at - workspace:GetServerTimeNow())
	end
	if z.token ~= my then
		if q ~= nil then
			q:Destroy()
		end
	elseif nextKey ~= nil then
		play(z, my, nextKey, length, q, 0, at)
	else
		fallBack(z)
	end
end

function Playlists.start()
	config = Instance.new("Configuration")
	config.Name = N.Inst.SoundSync
	config:SetAttribute(N.Attr.Tag, S.Sync.tag)
	config:SetAttribute(N.Attr.Tolerance, S.Sync.tolerance)
	config.Parent = ReplicatedStorage
	local sound = workspace:WaitForChild("Dalbit"):WaitForChild("Building"):WaitForChild("Sound")
	for name, list in S.Playlists do
		assert(
			table.find(S.Zones[name].sounds, list[1]),
			"Kit.Sound.Playlists." .. name .. ": its first key names no player"
		)
		local player = sound:WaitForChild("Sound_" .. name):WaitForChild(list[1])
		local built = { asset = player.Asset, volume = player.Volume }
		player.Looping = false
		CollectionService:AddTag(player, S.Sync.tag)
		local z = {
			name = name,
			player = player,
			built = built,
			list = table.clone(S.Rotation[name]),
			bags = Shuffle.bags(),
			now = nil,
			start = nil,
			length = nil,
			paused = nil,
			token = 0,
		}
		zones[name] = z
		publish(z)
		task.spawn(advance, z)
	end
end

function Playlists.skip(zone)
	local z = zones[zone]
	if z ~= nil then
		task.spawn(advance, z)
	end
end

function Playlists.pick(zone, key)
	local z = zones[zone]
	if z ~= nil and S.Assets[key] ~= nil then
		task.spawn(advance, z, key)
	end
end

function Playlists.pause(zone)
	local z = zones[zone]
	if z == nil or z.now == nil or z.length == nil or z.paused ~= nil then
		return
	end
	-- calls off the next track's preload and start
	z.token += 1
	z.paused = Transport.pause(z.start, workspace:GetServerTimeNow(), z.length)
	local p = z.player
	-- PausedAt first, so a client that sees the stop already holds; no next start while paused
	p:SetAttribute(N.Attr.PausedAt, z.paused)
	p:SetAttribute(N.Attr.NextStart, nil)
	p:Stop()
	p.TimePosition = z.paused
	publish(z)
end

function Playlists.resume(zone)
	local z = zones[zone]
	if z == nil or z.paused == nil then
		return
	end
	z.token += 1
	play(z, z.token, z.now, z.length, nil, z.paused)
end

function Playlists.seek(zone, seconds)
	local z = zones[zone]
	if z == nil or z.now == nil or z.length == nil or type(seconds) ~= "number" then
		return
	end
	local offset = Transport.seek(seconds, z.length)
	if z.paused ~= nil then
		z.paused = offset
		z.player:SetAttribute(N.Attr.PausedAt, offset)
		z.player.TimePosition = offset
		publish(z)
		return
	end
	-- calls off the next track's preload and start; play schedules them again from the new start
	z.token += 1
	play(z, z.token, z.now, z.length, nil, offset)
end

function Playlists.setList(zone, keys)
	local z = zones[zone]
	if z == nil or #keys == 0 then
		return
	end
	for _, key in keys do
		assert(S.Assets[key], "Playlists.setList: no asset " .. tostring(key))
	end
	z.list = table.clone(keys)
	publish(z)
	if z.now ~= nil and z.length ~= nil and z.paused == nil and table.find(keys, z.now) ~= nil then
		-- the playing track carries on untouched; a next already drawn from the old list is dropped and drawn again
		z.token += 1
		task.delay(
			Transport.loadAt(z.start, z.length, S.Sync.lead, workspace:GetServerTimeNow()),
			carryOn,
			z,
			z.token,
			z.start,
			z.length
		)
	else
		task.spawn(advance, z)
	end
end

function Playlists.current(zone)
	local z = zones[zone]
	return z and z.now
end

function Playlists.paused(zone)
	local z = zones[zone]
	return z and z.paused ~= nil
end

function Playlists.list(zone)
	local z = zones[zone]
	return z and table.clone(z.list)
end

return Playlists
