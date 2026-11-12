--!strict
-- ClubMusic: the music ECLIPSE's light rig reads (brief 61 item 146), for every client reader of ClubRig's set (RigClub,
-- ClubLightsRig, EclipseShadow): the house set, or through a player DJ's on-air composer the deck on air. Pure: the
-- instances it reads are passed in, and it requires no service.
--   Source    a reader giving the playing AudioPlayer and its Kit.Sound.Assets key (nil, nil with no music); the key is
--             nil when the player names none
--   OnAir     a source composer, onAir(house, prepare) -> Source: DalbitPlayer's MixOnAir.new gives one for a zone a
--             player DJ venue plays (its header); house is the source to fall back on, prepare(key) the reader's compile
--             of a track key ahead of a switch to it (true once prepared)
--   ClubMusic.houseOf(cs) -> AudioPlayer?     the set's player: the AudioPlayer ClubRig's ObjectValue Music
--       (RaveRigNames.Rig.Music) names under ClubRig's script cs, or nil (no script, no value, or not an AudioPlayer)
--   ClubMusic.house(scriptOf, track) -> Source   the house source: houseOf(scriptOf()) and its attribute track (a key
--       only when a string)
--   ClubMusic.compose(house, onAir?, prepare) -> Source   house through onAir when given, else house itself
--   ClubMusic.prepared(key) -> true            the prepare of a reader that compiles nothing ahead
--   ClubMusic.songGap(gap, speed?) -> number   a wall-time gap in song seconds at PlaybackSpeed speed: gap * speed above
--       1, so a song-time grid built on it keeps gap in wall time; gap itself at or below 1 or with no speed (as
--       VenueHeadLevels' songRate)
-- The song a venue's other client readers follow (brief 61 item 193.5: ClubShake, DanceBounce, DjScreens, DjGear, through
-- VenueMusic.song):
--   Track     the house player's place, track(player) -> (key?, seconds?, paused): its key, its song seconds on the
--             server clock and whether it is paused (VenueMusic's: DanceTempo.track and SoundNames' PausedAt)
--   Song      a reader, song() -> (player?, key?, seconds?, speed, paused)
--   ClubMusic.song(house, onAir?, track) -> Song   house() is the venue's player (nil while it isn't there). Through
--       onAir (composed over house as an AudioPlayer, with the prepare `prepared`), while its source gives a player other
--       than house's (a player DJ's deck on air): that deck, its key, its TimePosition, its PlaybackSpeed and paused while
--       it isn't playing. Otherwise (no composer, the house given back, or no deck lit): house's player with track's key,
--       seconds and paused at speed 1 (its seconds run on the server clock), or nil, nil, nil, 1, false with no player.
--       The reader holds nothing: onAir's watches are its maker's scope's
--   ClubMusic.onAirOf(make, warn, detail) -> OnAir?   the composer make() gives (its OnAir and why there is none), made
--       under pcall: none, warned through warn (a ClubWarn: once per reason and detail) with Words.NoAir and detail; a
--       failure (a module that didn't load), warned with Words.AirFailed and detail and the error, gives nil, so the
--       reader follows the house rather than its setup failing
-- Names: Words (below). Types: Source, OnAir, Prepare, Track, Song. ModuleScript at ReplicatedStorage.DalbitClub.ClubMusic. Mirror of
-- studio/club/client/ClubMusic.luau. Tested by tests/club_music.luau.
local ClubClientNames = require("./ClubClientNames")
local RaveRigNames = require("./RaveRigNames")

export type Source = () -> (AudioPlayer?, string?)
export type Prepare = (trackKey: string) -> boolean
export type OnAir = (house: Source, prepare: Prepare) -> Source
export type Track = (player: Instance) -> (string?, number?, boolean)
export type Song = () -> (Instance?, string?, number?, number, boolean)

local CLASS = ClubClientNames.Class
local MUSIC = RaveRigNames.Rig.Music

local ClubMusic = {}

ClubMusic.Words = table.freeze({
	NoAir = "no DalbitPlayer.MixOnAir: the venue's music readers follow the house alone",
	AirFailed = "the player DJ's on-air music failed to load: the venue's music readers follow the house alone",
})
local WORDS = ClubMusic.Words

function ClubMusic.houseOf(cs: Instance?): AudioPlayer?
	local ref = if cs ~= nil then cs:FindFirstChild(MUSIC) else nil
	local value = if ref ~= nil and ref:IsA(CLASS.ObjectValue) then (ref :: ObjectValue).Value else nil
	return if value ~= nil and value:IsA(CLASS.AudioPlayer) then value :: AudioPlayer else nil
end

function ClubMusic.house(scriptOf: () -> Instance?, track: string): Source
	return function(): (AudioPlayer?, string?)
		local m = ClubMusic.houseOf(scriptOf())
		if m == nil then
			return nil, nil
		end
		local value = m:GetAttribute(track)
		return m, if type(value) == "string" then value else nil
	end
end

function ClubMusic.compose(house: Source, onAir: OnAir?, prepare: Prepare): Source
	if onAir == nil then
		return house
	end
	return onAir(house, prepare)
end

function ClubMusic.prepared(_trackKey: string): boolean
	return true
end

function ClubMusic.songGap(gap: number, speed: number?): number
	return if speed ~= nil and speed > 1 then gap * speed else gap
end

-- the house player as a source: its AudioPlayer and no key (the house's key is track's, read on the house path)
local function houseSource(house: () -> Instance?): Source
	return function(): (AudioPlayer?, string?)
		local m = house()
		return if m ~= nil and m:IsA(CLASS.AudioPlayer) then m :: AudioPlayer else nil, nil
	end
end

function ClubMusic.song(house: () -> Instance?, onAir: OnAir?, track: Track): Song
	local source: Source? = if onAir ~= nil then onAir(houseSource(house), ClubMusic.prepared) else nil
	return function(): (Instance?, string?, number?, number, boolean)
		local home = house()
		local deck, deckKey = nil, nil
		if source ~= nil then
			deck, deckKey = source()
		end
		if deck ~= nil and deck ~= home then
			return deck, deckKey, deck.TimePosition, deck.PlaybackSpeed, not deck.IsPlaying
		end
		if home == nil then
			return nil, nil, nil, 1, false
		end
		local key, seconds, paused = track(home)
		return home, key, seconds, 1, paused
	end
end

function ClubMusic.onAirOf(
	make: () -> (OnAir?, string?),
	warn: (reason: string, detail: string?) -> (),
	detail: string
): OnAir?
	local ok, onAir, missing = pcall(make)
	if not ok then
		warn(WORDS.AirFailed, detail .. ": " .. tostring(onAir))
		return nil
	end
	if missing ~= nil then
		warn(WORDS.NoAir, detail)
	end
	return onAir
end

return table.freeze(ClubMusic)
