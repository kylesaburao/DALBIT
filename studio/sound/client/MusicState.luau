--!strict
-- The zone music's state, for any reader on the server or a client (README section 14): where a zone's playlist player
-- is and what it plays, read from the attributes DalbitSound.Playlists (their one writer) publishes on it, with the
-- names in SoundNames.Attr. A zone's player is the AudioPlayer with the playlist tag (ReplicatedStorage.SoundSync's
-- Tag) whose Zone attribute is the zone's Kit.Sound.Playlists name; on a client it is there only while streamed in. A
-- placed zone's player (Kit.Sound.Placed: the stadium's, built outside the Building) carries the same tag and attribute
-- once Playlists has found and started it, so find and watch serve it too (watch picks it up when it appears).
--   MusicState.Attrs                     -- the transport's attributes, in a frozen list: Track, TrackStart, PausedAt,
--                                        -- NextStart (what changed() follows)
--   MusicState.decode(track, start, pausedAt, nextStart, length, now, into) -- pure: the Music for those attribute
--                                        -- values (any type; a wrong type reads as absent), the player's TimeLength
--                                        -- and the server time now; nil unless track is a string. Written into
--                                        -- `into` when given (no allocation), else a new record
--   MusicState.read(player, now, into)   -- decode over the player's own attributes and TimeLength; now is the reader's
--                                        -- music clock (a client's ListenerClock.now(), the server's own clock on the server)
--   MusicState.zone(player)              -- the player's zone name (its Zone attribute), or nil
--   MusicState.tag()                     -- the playlist tag, or nil before SoundSync is there
--   MusicState.find(zone)                -- the zone's player now, or nil (no SoundSync yet, or not streamed in): one
--                                        -- scan of the tagged players, for occasional use
--   MusicState.watch(zone)               -- a Watch that keeps the zone's player as it streams in and out, for readers
--                                        -- every frame: player(), read(now, into) and destroy() (disconnects; after it
--                                        -- player() is nil, with a warning once)
--   MusicState.changed(player, callback) -- connects callback to each of Attrs on the player; returns the connections
--                                        -- for the caller's lifetime to disconnect
-- Music: key (Track), start (TrackStart, a server time), pausedAt (PausedAt, seconds into the track), paused,
-- nextStart (NextStart, a server time), seconds (Transport.at: PausedAt while paused, else now minus TrackStart; nil
-- with neither), length (TimeLength, 0 until loaded) and now.
-- ModuleScript at ReplicatedStorage.DalbitSound.MusicState. Mirror of studio/sound/client/MusicState.luau in the
-- project folder. Its pure part (decode) is tested offline by studio/sound/tests/musicstate.luau.
local N = require("./SoundNames")
local Transport = require("./Transport")

local MusicState = {}

export type Music = {
	key: string,
	start: number?,
	pausedAt: number?,
	paused: boolean,
	nextStart: number?,
	seconds: number?,
	length: number,
	now: number,
}

export type Watch = {
	player: () -> AudioPlayer?,
	read: (now: number, into: Music?) -> Music?,
	destroy: () -> (),
}

MusicState.Attrs = table.freeze({ N.Attr.Track, N.Attr.TrackStart, N.Attr.PausedAt, N.Attr.NextStart })

local function number(value: unknown): number?
	return if type(value) == "number" then value else nil
end

function MusicState.decode(
	track: unknown,
	start: unknown,
	pausedAt: unknown,
	nextStart: unknown,
	length: number,
	now: number,
	into: Music?
): Music?
	if type(track) ~= "string" then
		return nil
	end
	local s, p = number(start), number(pausedAt)
	local seconds = if s ~= nil or p ~= nil then Transport.at(if s ~= nil then s else 0, p, now) else nil
	if into == nil then
		return {
			key = track,
			start = s,
			pausedAt = p,
			paused = p ~= nil,
			nextStart = number(nextStart),
			seconds = seconds,
			length = length,
			now = now,
		}
	end
	into.key, into.start, into.pausedAt, into.paused = track, s, p, p ~= nil
	into.nextStart, into.seconds, into.length, into.now = number(nextStart), seconds, length, now
	return into
end

function MusicState.read(player: AudioPlayer, now: number, into: Music?): Music?
	return MusicState.decode(
		player:GetAttribute(N.Attr.Track),
		player:GetAttribute(N.Attr.TrackStart),
		player:GetAttribute(N.Attr.PausedAt),
		player:GetAttribute(N.Attr.NextStart),
		player.TimeLength,
		now,
		into
	)
end

function MusicState.zone(player: Instance): string?
	local zone = player:GetAttribute(N.Attr.Zone)
	return if type(zone) == "string" then zone else nil
end

-- services found on use, so the offline tests can require this module for decode
function MusicState.tag(): string?
	local sync = game:GetService("ReplicatedStorage"):FindFirstChild(N.Inst.SoundSync)
	if sync == nil then
		return nil
	end
	local tag = sync:GetAttribute(N.Attr.Tag)
	return if type(tag) == "string" then tag else nil
end

-- the instance as zone `zone`'s player, or nil
local function playerOf(instance: Instance, zone: string): AudioPlayer?
	if instance:IsA(N.Class.AudioPlayer) and MusicState.zone(instance) == zone then
		return instance :: AudioPlayer
	end
	return nil
end

function MusicState.find(zone: string): AudioPlayer?
	local tag = MusicState.tag()
	if tag == nil then
		return nil
	end
	for _, instance in game:GetService("CollectionService"):GetTagged(tag) do
		local player = playerOf(instance, zone)
		if player ~= nil then
			return player
		end
	end
	return nil
end

function MusicState.watch(zone: string): Watch
	local current: AudioPlayer? = nil
	local connections: { RBXScriptConnection } = {}
	local live, warned = true, false
	-- follows the tag once it is known (SoundSync can arrive after the watch is made)
	local function follow()
		if #connections > 0 then
			return
		end
		local tag = MusicState.tag()
		if tag == nil then
			return
		end
		local tagged = game:GetService("CollectionService")
		table.insert(
			connections,
			tagged:GetInstanceAddedSignal(tag):Connect(function(instance: Instance)
				local player = playerOf(instance, zone)
				if player ~= nil then
					current = player
				end
			end)
		)
		table.insert(
			connections,
			tagged:GetInstanceRemovedSignal(tag):Connect(function(instance: Instance)
				if instance == current then
					current = nil
				end
			end)
		)
		current = MusicState.find(zone)
	end
	local function player(): AudioPlayer?
		if not live then
			if not warned then
				warned = true
				warn("DalbitSound.MusicState: the watch on " .. zone .. " is used after destroy(); no player")
			end
			return nil
		end
		follow()
		return current
	end
	return table.freeze({
		player = player,
		read = function(now: number, into: Music?): Music?
			local p = player()
			return if p ~= nil then MusicState.read(p, now, into) else nil
		end,
		destroy = function()
			live, current = false, nil
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
		end,
	})
end

function MusicState.changed(player: Instance, callback: () -> ()): { RBXScriptConnection }
	local connections = {}
	for _, name in MusicState.Attrs do
		table.insert(connections, player:GetAttributeChangedSignal(name):Connect(callback))
	end
	return connections
end

return table.freeze(MusicState)
