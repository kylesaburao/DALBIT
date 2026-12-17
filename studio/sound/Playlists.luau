--!strict
-- The zone playlists (phase 5d, README section 14), on the server: for each zone in Kit.Sound.Playlists, its music
-- player (the AudioPlayer named by the list's first key: a house zone's in Workspace.Dalbit.Building.Sound.Sound_<zone>,
-- a placed zone's found by its tag, below) plays the tracks of its list in force (from the start its Kit.Sound.Rotation
-- list) in turn, one at a time, so the emitters it is wired to, and anything reading it (ClubRig's analyzer), keep
-- working. The order between tracks is
-- DalbitSound.Shuffle's draw: a shuffle, every track once before any repeats and a new round never starting with the
-- track that just played; where the zone has a Kit.Sound.PartyShare, its party tracks on the list take that share of
-- the plays, never two running (ECLIPSE's hard set on a normal night); a staff SKIP plays the list's next instead. A
-- track plays for its TimeLength on the server clock, then the next starts. Kit.Sound.Sync.lead seconds before a
-- track's end the next is loaded on a silent probe, so it starts at the end with no gap; its asset is published on the
-- player as NextAsset meanwhile, for the clients to load it too. One that doesn't load within
-- Kit.Sound.Sync.loadTimeout sits out of that zone's draws for a backoff (LoadRetry: Kit.Sound.Sync.retryBase doubling
-- to retryMax per failure in a row) and the next is drawn in its place (if the lead runs out first, the next starts as
-- soon as it loads); a zone with none left that loads loops its built track, with Track, TrackStart and NextAsset
-- cleared, and tries its list again when the earliest backoff ends. Each start sets the player's Asset and Volume (the track's Kit.Sound.Assets entry)
-- and its attributes Track (the asset key) and TrackStart (the server time it starts at), which MusicSync reads on each
-- client to seek to the shared moment. NextStart, also on the player, is the server time the next track starts,
-- published as soon as it is known (Transport): at each start its natural end, TrackStart plus the track's length; for
-- a skip or pick, one reach (Kit.Sound.Sync.PressLead) after the new track has loaded, and the track then starts
-- exactly then, so the deck DJ's PLAY press (the club's DjGear) lands on its first frame; a next track that loads past
-- the planned end starts, and is republished, one reach on. It is cleared while a skip or pick loads, while paused (a
-- resume publishes it again) and while the built track loops. Every playlist player carries the tag Kit.Sound.Sync.tag
-- and its zone's name as its Zone attribute (set first), so readers find a zone's player by them
-- (ReplicatedStorage.DalbitSound.MusicState); ReplicatedStorage.SoundSync (a Configuration) carries Tag, TailTag (the local mark of a crossfade's tail, MusicFade) and
-- Tolerance for the clients. The transport's decisions (what a start, pause, resume, seek or list change does) are
-- DalbitSound.PlaylistRules', pure; this module applies them to the player.
-- The placed zones (Kit.Sound.Placed; brief 42): a zone whose player a context constructor builds outside the Building
-- (the stadium's Hanmadang) is found, not waited for: DalbitSound.PlacedZones watches for the AudioPlayer tagged
-- Kit.Sound.PlacedTag whose Kit.Sound.PlacedZoneAttribute is the zone's name, from the start and before the house
-- zones' waits, and starts it like a house zone once it appears (warning once if it hasn't after Kit.Sound.PlacedWait
-- seconds), so a place without it starts the house zones as before. Before it starts, PlacedChain puts its level
-- chain (its gain and peak limiter, Kit.Sound.PlacedLevel) between its player and emitters. From then on it is a zone
-- like the others: the playlist tag and Zone attribute (so MusicState and MusicSync find it), SoundSync's Track_,
-- Paused_ and List_, the staff's verbs, seek and setList. The house event mode's lists never reach a placed zone from
-- here; the stadium's own event (the sky server's) calls setList(zone, Kit.Sound.Party[zone]) and back setList(zone,
-- Kit.Sound.Rotation[zone]), as the house event does for its zones. placed(zone) returns whether a placed zone's player
-- has appeared (nil for a zone that isn't placed).
-- CROSSFADE (brief 61 item 44): fade(zone, seconds) sets a zone's overlap (the hall's, by its player DJ). With it set the
-- next track is loaded that many seconds earlier and starts that long before the playing one ends, NextStart saying so
-- (MusicFadeRules' plannedEnd); the clients overlap the tails (MusicFade). A skip or pick is a hard cut as before.
-- The staff's controls (phase 5q, the STAFF panel's MUSIC and /music, through ServerScriptService.DalbitSky.Sky; README
-- section 14) and the phase 6 DJ: skip(zone) starts the track after the one playing in the zone's list as the STAFF
-- panel shows it (Shuffle.after; wrapping at the end, and after the track a SKIP is still loading, so presses in a row
-- walk the list) one reach after it loads; pick(zone, key) plays the asset `key` the same way; after either the shuffle
-- carries on from that track, which is taken out of its round (Shuffle.played), so it isn't drawn again straight after.
-- A SKIP's track that doesn't load backs off as any other and the next is drawn in its place. pause(zone) holds the track
-- where it is: the player's PausedAt attribute is set to the seconds reached (ReplicatedStorage.DalbitSound.Transport)
-- and then it stops, so every client holds its copy there, and the next track's preload is called off; resume(zone)
-- carries on from PausedAt: TrackStart is set that far before now, PausedAt cleared and the player started, and the
-- next track is loaded on time from the new start. Every track start clears PausedAt, so a skip or pick while paused
-- plays; Track, TrackStart and the player's TimePosition stay coherent through each, which ECLIPSE's cue maps (ClubRig)
-- read. setList(zone, keys) puts `keys` in place of the zone's list (the event mode's Kit.Sound.Party, and back): the
-- draw goes on from the zone's same bags, so a track played under one list isn't repeated under the other until the
-- rest of its round has played (DalbitSound.Shuffle); the track playing carries on if it is on the new list and the
-- zone isn't paused (a next already drawn from the old list is dropped and drawn again from the new one, so a change
-- inside the lead can leave a short gap while it loads), else the next starts now. A track off the zone's own
-- Kit.Sound.Rotation list plays at the zone's built track's volume (its first key's Assets entry), so a party list
-- borrowed from another zone keeps this zone's level. current(zone) returns the playing key, paused(zone) whether it is
-- paused and list(zone) a copy of its list. seek(zone, seconds) moves the playing track to `seconds` in (from its end
-- when negative; Transport.seek): TrackStart that far before now, the player's TimePosition, NextStart and the next
-- track's preload from the new start, as a resume does; while paused, PausedAt moves there instead (a Studio and staff
-- test hook: Sound's watch on Kit.Sound.Staff.SeekAttribute). Clients take it as a jump: MusicSync re-seeks, ClubCues
-- skips the cues passed, DjGear plans from the new start. A call for a zone not yet started, or with no playlist, does
-- nothing and returns nil; a skip, pick, pause, resume, seek or setList that does nothing (no such zone, no such asset,
-- nothing playing to pause, seek or resume, an empty list) warns once per zone and reason. staff(verb, zone, key) is
-- the staff's entry point: `verb` a key of Kit.Sound.Staff.verbs (skip, pause, resume, pick: the call each names),
-- `key` a pick's track; it returns whether the call was made, and warns once per zone and reason for a verb that isn't
-- one or a pick with no track.
-- The player DJ's hand-over (brief 61, docs/detail-notes/61/dj-workflow.md section 3; DalbitMix calls these): hand(zone, at)
-- schedules the stop at the decks' anchor on each client's music clock for the zone's player and calls off its next track's preload and start, marks the zone handed and returns the track
-- that was on and its TrackStart (a paused one's start as a resume would set it now), for the decks to take over, and
-- true (the zone is the decks'). While nothing of its list plays (the built track looping) it hands nothing: it warns
-- once, returns nil, nil and false, and the zone plays on unhanded. That start is a server time (workspace:GetServerTimeNow's clock) at which the
-- track was at 0 s playing at speed 1 (the zone's players never change PlaybackSpeed), so its position at server time t
-- is t - start; for a paused track it is now less PausedAt, so its position now is where it held. While handed the zone's own transport refuses: skip, pick, pause, resume,
-- seek and staff each warn once and do nothing, and a setList takes the list (published) but starts nothing, so an
-- event's list plays from the release. release(zone, endsAt) hands the zone back: the next drawn track (from the list in
-- force) loads and starts at the decks' end, endsAt (server seconds), less the decks' default CROSSFADE
-- (DalbitWork's WorkConfig Decks.Fade.Default), so it rises under their last seconds; loaded past that, one reach on
-- (PlaylistRules.releaseAt). The handed mark clears as it starts (its TrackStart already set, so no client restarts the
-- old track), or as the built track loops when none loads. A hand while handed (the decks left, a release pending)
-- calls that release off, and its next track's NextStart, and returns nil, nil and true: the zone is still the decks',
-- they carry on with what they hold, and the caller owns its release again. A release of a zone not handed, or with no
-- finite end time, warns once and does nothing. handed(zone)
-- returns whether the zone is handed (nil for no such zone).
-- For the STAFF panel (which can't rely on the players, as they stream), ReplicatedStorage.SoundSync carries each
-- zone's Track_<zone> (the key playing), Paused_<zone> (true while paused), List_<zone> (its list, comma-joined) and
-- Handed_<zone> (true while handed to a player DJ's decks).
-- Names: the Building's tree from PlaceNames (Root, Building, SoundPrefix) and BuildNames.Sound.Folder; its own from
-- DalbitSound's SoundNames.
-- ModuleScript at ServerScriptService.DalbitSound.Playlists; the Script beside it calls start().
-- Mirror of studio/sound/Playlists.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the kit's modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlaceNamesT = typeof(require(ServerStorage.DalbitBuild.PlaceNames))
type BuildNamesT = typeof(require(ServerStorage.DalbitBuild.BuildNames))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))

-- the names this module needs before it has the names tables: the kit's folder (PlaceNames.Build owns it) and its
-- names modules
local BOOT = table.freeze({
	Build = "DalbitBuild",
	PlaceNames = "PlaceNames",
	BuildNames = "BuildNames",
})

local build = ServerStorage:WaitForChild(BOOT.Build)
local P = require(build:WaitForChild(BOOT.PlaceNames)) :: PlaceNamesT
local B = require(build:WaitForChild(BOOT.BuildNames)) :: BuildNamesT
local Kit = require(build:WaitForChild(P.Kit)) :: KitT
local Plan = require(build:WaitForChild(P.Plan)) :: PlanT
local MixConfig = require(ReplicatedStorage.DalbitMix.MixConfig)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local N = require(ReplicatedStorage.DalbitSound.SoundNames)
type TransportT = typeof(require(ReplicatedStorage.DalbitSound.Transport))
type ShuffleT = typeof(require(script.Parent.Shuffle))
local Transport =
	require(ReplicatedStorage:WaitForChild(N.Module.Folder):WaitForChild(N.Module.Transport)) :: TransportT
local Shuffle = require((script.Parent :: Instance):WaitForChild(N.Module.Shuffle)) :: ShuffleT
local MusicFadeRules = require(ReplicatedStorage.DalbitSound.MusicFadeRules)
local PlaylistRules = require("./PlaylistRules")
local PlacedZones = require("./PlacedZones")
local PlacedChain = require("./PlacedChain")
local LoadRetry = require("./LoadRetry")
local S = Kit.Sound
local rules = PlaylistRules.new(Transport)
local Act = PlaylistRules.Act
-- a release's overlap: the house's next track starts this long before the player DJ's decks end (their CROSSFADE default)
local HAND_FADE = WorkConfig.build(Kit :: WorkConfig.KitView, Plan).Decks.Fade.Default
local RETRY: LoadRetry.Config = { base = S.Sync.retryBase, max = S.Sync.retryMax }
local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
-- a placed player carries its zone under Kit's name for the attribute the Building's players carry as SoundNames'
if S.PlacedZoneAttribute ~= N.Attr.Zone then
	warn("DalbitSound.Playlists: Kit.Sound.PlacedZoneAttribute isn't SoundNames' Zone; MusicState reads the latter")
end

-- one zone's playlist: its name, its player, the built track (asset and volume as built), this server's copy of its
-- list, its bags (Shuffle), the key playing (now), its TrackStart (start), its length (nil while the built track
-- loops), PausedAt (paused, nil while playing), the token that a newer start or preload takes over, and the key a skip
-- or pick is loading (cued) under the token it took (cuedToken), until it plays
type Zone = {
	name: string,
	player: AudioPlayer,
	built: { asset: string, volume: number },
	list: { string },
	bags: typeof(Shuffle.bags()),
	now: string?,
	start: number?,
	length: number?,
	paused: number?,
	token: number,
	cued: string?,
	cuedToken: number,
	fade: number?, -- the CROSSFADE the zone's DJ set (seconds, see Playlists.fade), nil for none
	loads: LoadRetry.Record, -- the tracks that failed to load, out of the draw until their retry time
	pending: PlaylistRules.Pending?,
	handAt: number?,
	handed: boolean?, -- true while a player DJ's decks have the zone (Playlists.hand), else nil
}

local Playlists = {}
local zones: { [string]: Zone } = {}
local rng = Random.new()
local function random(): number
	return rng:NextNumber()
end
local config: Configuration? = nil -- ReplicatedStorage.SoundSync, made by start()

-- each skipped call warns once per zone and reason
local warned: { [string]: boolean } = {}
local function warnOnce(zone: string, reason: string)
	local key = zone .. " " .. reason
	if warned[key] == nil then
		warned[key] = true
		warn("DalbitSound.Playlists: " .. zone .. ": " .. reason)
	end
end

-- the zone's playlist, or nil with a warning naming the call it skips
local function zoneFor(zone: string, call: string): Zone?
	local z = zones[zone]
	if z == nil then
		warnOnce(tostring(zone), call .. " skipped: no playlist started for that zone")
	end
	return z
end

-- the zone's state for the STAFF panel, on SoundSync
local function publish(z: Zone)
	local sync = config :: Configuration
	sync:SetAttribute(N.Prefix.Track .. z.name, z.now)
	sync:SetAttribute(N.Prefix.Paused .. z.name, z.paused ~= nil)
	sync:SetAttribute(N.Prefix.List .. z.name, table.concat(z.list, N.ListSeparator))
	sync:SetAttribute(N.Prefix.HandAt .. z.name, z.handAt)
	sync:SetAttribute(N.Prefix.Handed .. z.name, z.handed == true)
end

-- a skip, pick or staff verb on a handed zone is refused: true (with a warning, once per zone and call) when it is
local function refused(z: Zone, call: string): boolean
	if rules.refuses(z) then
		warnOnce(z.name, call .. " refused: a player DJ's decks have the zone")
		return true
	end
	return false
end

-- the volume `key` plays at in zone z: its own, on the zone's own list; else the zone's built track's
local function volume(z: Zone, key: string): number
	return S.Assets[rules.volumeKey(S.Rotation[z.name], key)].volume
end

-- the next key of the zone's list, after the one playing
local function draw(z: Zone): string?
	return Shuffle.draw(
		LoadRetry.ready(z.loads, z.list, workspace:GetServerTimeNow()),
		S.Party[z.name],
		S.PartyShare[z.name],
		z.now,
		z.bags,
		random
	)
end

-- whether the asset `a` loads, and its length: a silent probe player (wired to nothing) loads it while the zone's
-- music plays on; nil if it doesn't load within Kit.Sound.Sync.loadTimeout or the zone moves on meanwhile. A probe
-- that loads is returned too, kept until its track starts so the asset stays loaded; the caller destroys it.
local function probe(z: Zone, a: { id: number }, my: number): (number?, AudioPlayer?)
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
-- withdrawn or slow: one that doesn't load sits out of the draw for a backoff (LoadRetry) and the next is drawn; nil
-- once none left that is due loads (or the zone moves on). The next track's asset is published on the player (NextAsset) as soon as it loads, so each
-- client can load it before it starts (MusicSync).
local function nextTrack(z: Zone, my: number, first: string?): (string?, number?, AudioPlayer?)
	local key = first
	while z.token == my do
		if key == nil then
			key = draw(z)
		end
		if key == nil then
			if #z.list == 0 then
				warnOnce(z.name, "its list is empty, so no next track")
			end
			return nil
		end
		local a = S.Assets[key]
		local length, q = probe(z, a, my)
		if length ~= nil and q ~= nil then
			LoadRetry.loaded(z.loads, key)
			z.player:SetAttribute(N.Attr.NextAsset, q.Asset)
			return key, length, q
		elseif z.token ~= my then
			return nil
		end
		LoadRetry.failed(z.loads, RETRY, key, workspace:GetServerTimeNow())
		warn(
			"DalbitSound: " .. key .. " (" .. a.id .. ") didn't load in " .. z.name .. "; out of its draws for a while"
		)
		key = nil
	end
	return nil
end

local advance: (z: Zone, key: string?) -> () -- below: starts the next track

-- a zone with no track left that loads loops its built track, no list track published as playing, and tries its list
-- again when the earliest backoff ends (unless a start or staff verb has taken the zone over by then)
local function fallBack(z: Zone)
	warn("DalbitSound: no track of " .. z.name .. " loads; looping the built track")
	local p = z.player
	z.handAt = nil
	z.now, z.start, z.length, z.paused, z.cued, z.handed = nil, nil, nil, nil, nil, nil
	p:SetAttribute(N.Attr.Track, nil)
	p:SetAttribute(N.Attr.TrackStart, nil)
	p:SetAttribute(N.Attr.NextAsset, nil)
	p:SetAttribute(N.Attr.PausedAt, nil)
	p:SetAttribute(N.Attr.NextStart, nil)
	p.Asset, p.Volume, p.Looping = z.built.asset, z.built.volume, true
	p:Play()
	publish(z)
	local wait = LoadRetry.wait(z.loads, workspace:GetServerTimeNow())
	if wait ~= nil then
		local my = z.token
		task.delay(wait, function()
			if z.token == my then
				advance(z, nil)
			end
		end)
	end
end

local carryOn: (z: Zone, my: number, start: number, length: number) -> () -- below: the next track at the end of this one

-- the zone's track `key` (`length` seconds) plays on from `offset` seconds into it (0 for a new track, loaded on probe
-- `q`, starting at the server time `at`, now or just past; PausedAt for a resume, already loaded); its end is
-- published as NextStart; Kit.Sound.Sync.lead seconds before its end the next is loaded, and it starts at the end, so
-- the music runs on without a gap
local function play(z: Zone, my: number, key: string, length: number, q: AudioPlayer?, offset: number, at: number?)
	local p, a = z.player, S.Assets[key]
	if not rules.resuming(z, key, offset) then
		p:Stop()
		p.Asset = ASSET_URI .. a.id
		p.Volume = volume(z, key)
	end
	p.Looping = false -- a retry after the built track looped
	z.now, z.length, z.paused, z.cued = key, length, nil, nil
	local go = rules.play(length, offset, at, workspace:GetServerTimeNow())
	local start = go.start
	p.TimePosition = go.position
	-- the start first, so a client seeking on the play already has it; PausedAt cleared last, so a client never sees
	-- an unpaused player with the old start
	z.start = start
	p:SetAttribute(N.Attr.Track, key)
	p:SetAttribute(N.Attr.TrackStart, start)
	-- with a CROSSFADE set the next track starts that long before this one ends, so it is loaded that much earlier
	local fade = MusicFadeRules.seconds(z.fade, length)
	p:SetAttribute(N.Attr.NextStart, if fade > 0 then MusicFadeRules.plannedEnd(start, length, fade) else go.nextStart)
	p:SetAttribute(N.Attr.PausedAt, nil)
	p:Play()
	p:SetAttribute(N.Attr.NextAsset, nil)
	z.handAt = nil
	z.handed = nil -- a release's track: the zone is the house's again, published after its start
	publish(z)
	if q ~= nil then
		q:Destroy()
	end
	task.delay(Transport.loadAt(start, length, S.Sync.lead + fade, workspace:GetServerTimeNow()), function()
		carryOn(z, my, start, length)
	end)
end

-- Kit.Sound.Sync.lead before the end of the track that started at `start` (`length` seconds): the next is loaded, and
-- starts at the end; nothing once the zone has moved on (token)
function carryOn(z: Zone, my: number, start: number, length: number)
	if z.token ~= my then
		return
	end
	local nextKey, nextLength, nextQ = nextTrack(z, my)
	if z.token ~= my then
		return
	end
	-- at the end less the CROSSFADE, which the rule reads as a shorter track; loaded past it, one reach on (NextStart
	-- republished)
	local fade = MusicFadeRules.seconds(z.fade, length)
	local at, moved = rules.carry(start, length - fade, nextKey ~= nil, workspace:GetServerTimeNow(), S.Sync.PressLead)
	if moved then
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
		play(z, my, nextKey, nextLength :: number, nextQ, 0, at)
	else
		fallBack(z)
	end
end

-- start `key` (or the next drawn) on the zone's player one reach (Kit.Sound.Sync.PressLead) after it has loaded, that
-- start published as NextStart once known (cleared meanwhile); any earlier start or preload still running gives way.
-- A given key (a skip's or pick's) is cued while it loads and taken out of its round (Shuffle.played) once it has.
function advance(z: Zone, key: string?)
	z.token += 1
	local my = z.token
	z.cued, z.cuedToken = key, my
	z.player:SetAttribute(N.Attr.NextStart, nil)
	local nextKey, length, q = nextTrack(z, my, key)
	if key ~= nil and z.token == my then
		-- the track that loaded in place of one that failed, so a SKIP meanwhile goes on from it
		z.cued = nextKey
	end
	local at: number? = nil
	if z.token == my and nextKey ~= nil then
		at = Transport.pressAt(workspace:GetServerTimeNow(), S.Sync.PressLead)
		z.player:SetAttribute(N.Attr.NextStart, at)
		task.wait((at :: number) - workspace:GetServerTimeNow())
	end
	if z.token ~= my then
		if q ~= nil then
			q:Destroy()
		end
	elseif nextKey ~= nil then
		if key ~= nil then
			Shuffle.played(z.bags, nextKey)
		end
		play(z, my, nextKey, length :: number, q, 0, at)
	else
		fallBack(z)
	end
end

-- the zone's playlist on its player: it stops looping on its own, carries its zone and the playlist tag, and starts its
-- list (Kit.Sound.Rotation) on the zone's own bags
local function begin(name: string, player: AudioPlayer)
	local built = { asset = player.Asset, volume = player.Volume }
	player.Looping = false
	-- the zone first, so a reader that finds the player by its tag (MusicState) knows its zone at once
	player:SetAttribute(N.Attr.Zone, name)
	CollectionService:AddTag(player, S.Sync.tag)
	local z: Zone = {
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
		cued = nil,
		cuedToken = 0,
		fade = nil,
		loads = LoadRetry.new(),
		handed = nil,
	}
	zones[name] = z
	publish(z)
	task.spawn(advance, z)
end

-- a placed zone's finding (PlacedZones): the AudioPlayers tagged Kit.Sound.PlacedTag, by their
-- Kit.Sound.PlacedZoneAttribute
local function placedSource(): PlacedZones.Source<Instance>
	return {
		tagged = function(): { Instance }
			return CollectionService:GetTagged(S.PlacedTag)
		end,
		added = function(callback: (Instance) -> ()): () -> ()
			local connection = CollectionService:GetInstanceAddedSignal(S.PlacedTag):Connect(callback)
			return function()
				connection:Disconnect()
			end
		end,
		zoneOf = function(instance: Instance): string?
			local zone = instance:GetAttribute(S.PlacedZoneAttribute)
			return if type(zone) == "string" then zone else nil
		end,
		isPlayer = function(instance: Instance): boolean
			return instance:IsA(N.Class.AudioPlayer)
		end,
		delay = function(seconds: number, callback: () -> ())
			task.delay(seconds, callback)
		end,
		warn = function(message: string)
			warn(message)
		end,
		wait = S.PlacedWait,
	}
end

-- each placed zone's watch, kept for the server's life (the zone's): it disconnects itself once its player is found
local placedWatches: { [string]: PlacedZones.Watch } = {}

function Playlists.start()
	local sync = Instance.new("Configuration")
	sync.Name = N.Inst.SoundSync
	sync:SetAttribute(N.Attr.Tag, S.Sync.tag)
	sync:SetAttribute(N.Attr.TailTag, S.Sync.tailTag)
	sync:SetAttribute(N.Attr.Tolerance, S.Sync.tolerance)
	sync.Parent = ReplicatedStorage
	config = sync
	local sound: Instance? = nil
	placedWatches = PlacedZones.start(S.Playlists, S.Placed, {
		source = function(): PlacedZones.Source<Instance>
			return placedSource()
		end,
		placed = function(name: string, player: Instance)
			local list = S.Playlists[name]
			assert(
				table.find(S.Placed[name].sounds, list[1]),
				"Kit.Sound.Playlists." .. name .. ": its first key names no placed player"
			)
			PlacedChain.apply(name, player :: AudioPlayer, S)
			begin(name, player :: AudioPlayer)
		end,
		-- the Building's players, in turn as they replicate
		house = function(name: string)
			local list = S.Playlists[name]
			assert(
				table.find(S.Zones[name].sounds, list[1]),
				"Kit.Sound.Playlists." .. name .. ": its first key names no player"
			)
			if sound == nil then
				sound = workspace:WaitForChild(P.Root):WaitForChild(P.Building):WaitForChild(B.Sound.Folder)
			end
			begin(name, (sound :: Instance):WaitForChild(P.SoundPrefix .. name):WaitForChild(list[1]) :: AudioPlayer)
		end,
		warn = function(message: string)
			warn(message)
		end,
	})
end

function Playlists.skip(zone: string)
	local z = zoneFor(zone, "skip")
	if z == nil or refused(z, "skip") then
		return
	end
	-- from the track a skip or pick is still loading, else the one playing
	local from = if z.cued ~= nil and z.cuedToken == z.token then z.cued else z.now
	local key = Shuffle.after(z.list, from)
	if key == nil then
		warnOnce(zone, "skip skipped: its list is empty")
		return
	end
	task.spawn(advance, z, key)
end

function Playlists.pick(zone: string, key: string)
	local z = zoneFor(zone, "pick")
	if z == nil or refused(z, "pick") then
		return
	end
	if S.Assets[key] == nil then
		warnOnce(zone, "pick skipped: no asset " .. tostring(key))
		return
	end
	task.spawn(advance, z, key)
end

-- the zone's CROSSFADE in seconds (the hall DJ's, through DalbitWork's decks), or nil to take it off: each next track after
-- this one's load point starts that long before the playing one ends (never more than half of it), and every client lays
-- the old track's tail under it (MusicFade). Published on SoundSync as Crossfade_<zone>. A call that is not a positive
-- finite number warns once and leaves the zone as it was
function Playlists.fade(zone: string, seconds: number?)
	local z = zoneFor(zone, "fade")
	if z == nil then
		return
	end
	if seconds ~= nil and MusicFadeRules.seconds(seconds, math.huge) == 0 then
		warnOnce(zone, "fade skipped: not a positive number of seconds")
		return
	end
	z.fade = seconds
	local sync = config :: Configuration
	sync:SetAttribute(N.Prefix.Crossfade .. zone, seconds)
end

function Playlists.pause(zone: string)
	local z = zoneFor(zone, "pause")
	if z == nil then
		return
	end
	local act, pausedAt = rules.pause(z, workspace:GetServerTimeNow())
	if act == Act.Refuse then
		warnOnce(zone, "pause refused: a player DJ's decks have the zone")
		return
	elseif act == Act.Warn then
		warnOnce(zone, "pause skipped: no track of its list is playing")
		return
	elseif act ~= Act.Hold or pausedAt == nil then
		return
	end
	-- calls off the next track's preload and start
	z.token += 1
	z.paused = pausedAt
	local p = z.player
	-- PausedAt first, so a client that sees the stop already holds; no next start while paused
	p:SetAttribute(N.Attr.PausedAt, pausedAt)
	p:SetAttribute(N.Attr.NextStart, nil)
	p:Stop()
	p.TimePosition = pausedAt
	publish(z)
end

function Playlists.resume(zone: string)
	local z = zoneFor(zone, "resume")
	if z == nil then
		return
	end
	local act, offset = rules.resume(z)
	if act == Act.Refuse then
		warnOnce(zone, "resume refused: a player DJ's decks have the zone")
		return
	elseif act ~= Act.Play or offset == nil then
		return
	end
	z.token += 1
	play(z, z.token, z.now :: string, z.length :: number, nil, offset)
end

function Playlists.seek(zone: string, seconds: number)
	local z = zoneFor(zone, "seek")
	if z == nil then
		return
	end
	local act, offset = rules.seek(z, seconds)
	if act == Act.Refuse then
		warnOnce(zone, "seek refused: a player DJ's decks have the zone")
		return
	elseif act == Act.Warn or offset == nil then
		warnOnce(zone, "seek skipped: no track of its list is playing, or no number of seconds")
		return
	end
	if act == Act.Hold then
		z.paused = offset
		z.player:SetAttribute(N.Attr.PausedAt, offset)
		z.player.TimePosition = offset
		publish(z)
		return
	end
	-- calls off the next track's preload and start; play schedules them again from the new start
	z.token += 1
	play(z, z.token, z.now :: string, z.length :: number, nil, offset)
end

function Playlists.setList(zone: string, keys: { string })
	local z = zoneFor(zone, "setList")
	if z == nil then
		return
	end
	local act = rules.setList(z, keys)
	if act == Act.Warn then
		warnOnce(zone, "setList skipped: an empty list")
		return
	end
	for _, key in keys do
		assert(S.Assets[key], "Playlists.setList: no asset " .. tostring(key))
	end
	z.list = table.clone(keys)
	publish(z)
	if act == Act.Wait then
		local endsAt = rules.redraw(z.pending, keys)
		if endsAt ~= nil then
			Playlists.release(zone, endsAt)
		end
		return
	end
	local start, length = z.start, z.length
	if act == Act.Carry and start ~= nil and length ~= nil then
		-- the playing track carries on untouched; a next already drawn from the old list is dropped and drawn again
		z.token += 1
		task.delay(
			Transport.loadAt(start, length, S.Sync.lead, workspace:GetServerTimeNow()),
			carryOn,
			z,
			z.token,
			start,
			length
		)
	else
		task.spawn(advance, z)
	end
end

-- the staff's verbs: each Kit.Sound.Staff.verbs key with the Playlists call it names; true when the call is made
local staffCalls: { [string]: (zone: string, key: string?) -> boolean } = {
	skip = function(zone: string): boolean
		Playlists.skip(zone)
		return true
	end,
	pause = function(zone: string): boolean
		Playlists.pause(zone)
		return true
	end,
	resume = function(zone: string): boolean
		Playlists.resume(zone)
		return true
	end,
	pick = function(zone: string, key: string?): boolean
		if key == nil then
			warnOnce(zone, "pick skipped: no track named")
			return false
		end
		Playlists.pick(zone, key)
		return true
	end,
}
for verb in S.Staff.verbs do
	if staffCalls[verb] == nil then
		warn(
			"DalbitSound.Playlists: Kit.Sound.Staff.verbs."
				.. tostring(verb)
				.. " names no Playlists call; it does nothing"
		)
	end
end

function Playlists.staff(verb: string, zone: string, key: string?): boolean
	local call = if S.Staff.verbs[verb] ~= nil then staffCalls[verb] else nil
	if call == nil then
		warnOnce(tostring(zone), "staff call skipped: " .. tostring(verb) .. " is no Kit.Sound.Staff verb")
		return false
	end
	local z = zones[zone]
	if z ~= nil and refused(z, "staff " .. verb) then
		return false
	end
	return call(zone, key)
end

-- a release's next track: loaded, then started at the decks' end less the overlap (PlaylistRules.releaseAt), NextStart
-- published once known; the built track loops when none loads; nothing once the zone has moved on (token)
local function handBack(z: Zone, my: number, endsAt: number)
	local nextKey, length, q = nextTrack(z, my)
	if z.token ~= my then
		if q ~= nil then
			q:Destroy()
		end
		return
	end
	z.pending = { endsAt = endsAt, key = nextKey }
	local at = rules.releaseAt(endsAt, HAND_FADE, workspace:GetServerTimeNow(), S.Sync.PressLead)
	if nextKey ~= nil then
		z.player:SetAttribute(N.Attr.NextStart, at)
	end
	local left = at - workspace:GetServerTimeNow()
	if left > 0 then
		task.wait(left)
	end
	if z.token ~= my then
		if q ~= nil then
			q:Destroy()
		end
		return
	end
	z.pending = nil
	if nextKey ~= nil and length ~= nil then
		play(z, my, nextKey, length, q, 0, at)
	else
		fallBack(z)
	end
end

function Playlists.hand(zone: string, at: number): (string?, number?, boolean)
	local z = zoneFor(zone, "hand")
	if z == nil then
		return nil, nil, false
	end
	local act, key, start = rules.hand(z, workspace:GetServerTimeNow())
	if act == Act.Warn then
		warnOnce(zone, "hand with nothing of the list playing: nothing handed, the zone plays on")
		return nil, nil, false
	end
	-- calls off the next track's preload and start, a skip or pick loading, and a release pending (handBack)
	z.token += 1
	z.pending = nil
	z.cued = nil
	z.player:SetAttribute(N.Attr.NextAsset, nil)
	if act == Act.Keep then
		z.player:SetAttribute(N.Attr.NextStart, nil)
		return nil, nil, true
	end
	z.handed = true
	z.handAt = at
	local p = z.player
	p:SetAttribute(N.Attr.NextStart, nil)
	publish(z)
	-- Leave the replicated player running through the last listener's switch. A release cancels this stop.
	task.delay(math.max(0, at + MixConfig.Listener.BufferSeconds - workspace:GetServerTimeNow()), function()
		if z.handAt == at then
			p:Stop()
		end
	end)

	return key, start, true
end

function Playlists.release(zone: string, endsAt: number)
	local z = zoneFor(zone, "release")
	if z == nil then
		return
	end
	if rules.release(z, endsAt) ~= Act.Advance then
		warnOnce(zone, "release skipped: the zone isn't handed, or no finite end time")
		return
	end
	z.token += 1
	z.pending = { endsAt = endsAt, key = nil }
	z.player:SetAttribute(N.Attr.NextAsset, nil)
	z.player:SetAttribute(N.Attr.NextStart, nil)
	task.spawn(handBack, z, z.token, endsAt)
end

function Playlists.handed(zone: string): boolean?
	local z = zones[zone]
	return if z ~= nil then z.handed == true else nil
end

function Playlists.current(zone: string): string?
	local z = zones[zone]
	return if z ~= nil then z.now else nil
end

function Playlists.paused(zone: string): boolean?
	local z = zones[zone]
	return if z ~= nil then z.paused ~= nil else nil
end

function Playlists.placed(zone: string): boolean?
	local watch = placedWatches[zone]
	return if watch ~= nil then watch.found() else nil
end

function Playlists.list(zone: string): { string }?
	local z = zones[zone]
	return if z ~= nil then table.clone(z.list) else nil
end

return Playlists
