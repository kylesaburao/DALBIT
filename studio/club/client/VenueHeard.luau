--!strict
-- The music a client hears in a venue, as the readers that keep time with it read it (DanceBounce's bounce and each
-- client's NPC runner, brief 61 item 242): its song, its tempo, its first downbeat, its shared beat and whether it is
-- hyped, in one place.
--   VenueHeard.build(id, scope, warnOnce) -> Venue
--       -- the venue's pieces: its Configuration (VenueHere.config; not there yet is an error), its song
--       -- (VenueMusic.song: the house track, or the deck on air while a player DJ holds the venue's music), its shared
--       -- beat while its ShowBeatDancers attribute is on (DanceTempo.grids over ClubBeatPlace.source(id); no source:
--       -- warned once, the cue map's grid) and its hype rule. May yield (VenueMusic's and DalbitPlayer's arrival), so
--       -- a caller builds it in its own thread (VenueSets). The watches are scope's
--   VenueHeard.song(venue) -> (Heard?, string?)
--       -- what it hears now, its song and hype (key, seconds, speed, paused, hyped; the beat's fields as last read);
--       -- nil and VenueHeard.Why.NoAudio while its AudioPlayer isn't there (ECLIPSE's streams in with its Rig), nil and
--       -- Why.NoSong with no track or no place in it. Never yields; the Heard is the venue's one table, refilled
--   VenueHeard.beat(venue, heard)      -- fills heard's beat: bpm, downbeat and grid (a hyped reader asks only once
--       -- hyped, so a track no one keeps time to looks up no shared beat)
--   VenueHeard.read(venue) -> (Heard?, string?) -- song, then beat
--   VenueHeard.of(id, scope) -> () -> Heard?
--       -- a reader of read's Heard for a venue, its build spawned at once (warned once on failure, then nil for good);
--       -- nil until built. Never yields
-- Heard: key (the track's Kit.Sound.Assets key), seconds (the song's seconds on this client's ListenerClock, as
-- DanceTempo.track and the deck give them), speed (song seconds per real second: a deck's PlaybackSpeed, else 1),
-- paused, bpm (the Configuration's Tempo_<key>, Kit.Emotes' TempoPrefix; nil when unpublished), downbeat (the first
-- cue of its CueMap_<key>, CueMapPrefix, parsed once per track), grid (the shared beat for key, nil while off or with no
-- Track) and hyped. Hyped: in ECLIPSE DanceTempo.hyped (a hard track, or the event, SkySync's: DancePlay.eventOf); in
-- any other venue a key of its own hard set by the same rule (VenueSets.hardOf over Kit.Sound.Party and its Kit.ShowVenues
-- entry's Lists.Hard), or its own event (VenueSets.eventOf: VenueCrowdRules.eventAttribute on
-- ReplicatedStorage.<Kit.ShowCrowd.folder>.<name>). Every name is ClubClientNames'.
-- State: each Venue's own (its parsed downbeats); the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueHeard. Mirror of studio/club/client/VenueHeard.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./ClubClientNames")
local ClubBeatPlace = require("./ClubBeatPlace")
local ClubMusic = require("./ClubMusic")
local ClubWarn = require("./ClubWarn")
local DanceTempo = require("./DanceTempo")
local VenueHere = require("./VenueHere")
local VenueMusic = require("./VenueMusic")
local VenueNames = require("./VenueNames")
local VenueSets = require("./VenueSets")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local VenueHeard = {}

VenueHeard.Why = table.freeze({ NoAudio = "NoAudio", NoSong = "NoSong" })

local MODULE = "VenueHeard"
local BUILD_FAILED = "the venue's music failed to build: nothing heard there"

export type Heard = {
	key: string,
	seconds: number,
	speed: number,
	paused: boolean,
	bpm: number?,
	downbeat: number,
	grid: DanceTempo.Grid?,
	hyped: boolean,
}

export type Venue = {
	id: string,
	config: Configuration,
	song: ClubMusic.Song,
	grid: ((key: string?) -> DanceTempo.Grid?)?,
	hyped: (key: string) -> boolean,
	downbeats: { [string]: number }, -- each track's first downbeat, parsed once
	tempoPrefix: string,
	cuePrefix: string,
	heard: Heard, -- read's one table, refilled each read
}

-- whether a key is hyped in the venue, by the header's rule
local function hypedOf(id: string, warnOnce: ClubWarn.Warner): (key: string) -> boolean
	local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
	ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer)
	-- required once its folder has arrived (a string require does not wait for replication)
	local DancePlay = require("../DalbitPlayer/DancePlay")
	local eventOn = DancePlay.eventOf(life)
	if id == VenueNames.Default then
		return function(key: string): boolean
			return DanceTempo.hyped(eventOn(), key)
		end
	end
	-- DalbitSky has arrived: eventOf has required from it
	local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")
	local hard = VenueSets.hardOf(Kit.ShowVenues[id], Kit.Sound.Party)
	local attribute = VenueCrowdRules.eventAttribute(Kit.ShowCrowd, id)
	return function(key: string): boolean
		return DanceTempo.hyped(VenueSets.eventOf(ReplicatedStorage, Kit.ShowCrowd, attribute, warnOnce), key, hard)
	end
end

function VenueHeard.build(id: string, scope: Scope.Scope, warnOnce: ClubWarn.Warner): Venue
	local config = VenueHere.config(id)
	if config == nil then
		error("its Configuration has not arrived")
	end
	local emotes = ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer):WaitForChild(N.Inst.Emotes)
	local ok, source = pcall(ClubBeatPlace.source, id)
	if not ok then
		warnOnce("no shared beat source, so the cue map's grid", id .. ": " .. tostring(source))
	end
	return {
		id = id,
		config = config,
		song = VenueMusic.song(id, scope, warnOnce),
		grid = if ok
			then DanceTempo.grids(source, function(): boolean
				return config:GetAttribute(N.Config.ShowBeatDancers) == true
			end, warnOnce)
			else nil,
		hyped = hypedOf(id, warnOnce),
		downbeats = {},
		tempoPrefix = emotes:GetAttribute(N.Emotes.TempoPrefix),
		cuePrefix = emotes:GetAttribute(N.Emotes.CueMapPrefix),
		heard = {
			key = "",
			seconds = 0,
			speed = 1,
			paused = false,
			bpm = nil,
			downbeat = 0,
			grid = nil,
			hyped = false,
		},
	}
end

-- the track's first downbeat in the venue, parsed once per track
local function downbeatOf(v: Venue, key: string): number
	local known = v.downbeats[key]
	if known ~= nil then
		return known
	end
	local map = v.config:GetAttribute(v.cuePrefix .. key)
	local downbeat = DanceTempo.downbeat(if type(map) == "string" then map else nil)
	v.downbeats[key] = downbeat
	return downbeat
end

function VenueHeard.song(v: Venue): (Heard?, string?)
	local audio, key, seconds, speed, paused = v.song()
	if audio == nil then
		return nil, VenueHeard.Why.NoAudio
	end
	if key == nil or seconds == nil then
		return nil, VenueHeard.Why.NoSong
	end
	local h = v.heard
	h.key, h.seconds, h.speed, h.paused = key, seconds, speed, paused
	h.hyped = v.hyped(key)
	return h, nil
end

function VenueHeard.beat(v: Venue, h: Heard)
	local bpm = v.config:GetAttribute(v.tempoPrefix .. h.key)
	h.grid = if v.grid ~= nil then v.grid(h.key) else nil
	h.bpm = if type(bpm) == "number" then bpm else nil
	h.downbeat = downbeatOf(v, h.key)
end

function VenueHeard.read(v: Venue): (Heard?, string?)
	local h, why = VenueHeard.song(v)
	if h ~= nil then
		VenueHeard.beat(v, h)
	end
	return h, why
end

function VenueHeard.of(id: string, scope: Scope.Scope): () -> Heard?
	local warnOnce = ClubWarn.new(MODULE, warn)
	local sets = VenueSets.new(function(venue: string): Venue
		return VenueHeard.build(venue, scope, warnOnce)
	end, function(fn: () -> ())
		task.spawn(fn)
	end, warnOnce, BUILD_FAILED)
	sets.get(id)
	return function(): Heard?
		local v = sets.get(id)
		if v == nil then
			return nil
		end
		return (VenueHeard.read(v))
	end
end

return table.freeze(VenueHeard)
