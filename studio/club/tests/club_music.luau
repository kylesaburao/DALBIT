--!strict
-- Offline tests for the music ECLIPSE's light readers read (the pure module studio/club/client/ClubMusic.luau), over
-- stand-in instances. Run from the repo root:
--     luau studio/club/tests/club_music.luau
-- It checks: houseOf finds the AudioPlayer ClubRig's ObjectValue Music names and nothing else; the house source gives
-- that player and its key (a string only); compose returns the house itself with no composer, and with one hands it
-- the house and the prepare and reads the source it gives (a deck on air, then the house again as the deck leaves,
-- mid-session); songGap scales a gap by the speed above 1 only; song (VenueMusic.song's reader) gives the house's track
-- exactly at speed 1 with no composer, off air and with no deck lit, the deck on air's key, TimePosition, speed and paused
-- while one is, switching mid-session, and follows the house again once the composer's scope is cleaned; onAirOf gives
-- the composer made, warns of none, and turns a composer that fails to load into a warning and the house.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ClubClientNames = require("../client/ClubClientNames")
local ClubMusic = require("../client/ClubMusic")
local RaveRigNames = require("../client/RaveRigNames")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")

local CLASS = ClubClientNames.Class
local TRACK = "Track"
local KEY = "club_track"
local DECK_KEY = "deck_track"

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

-- a stand-in instance: its class, children by name, attributes and Value, and an AudioPlayer's place
type Fake = {
	class: string,
	children: { [string]: Fake },
	attrs: { [string]: any },
	Value: Fake?,
	TimePosition: number,
	PlaybackSpeed: number,
	IsPlaying: boolean,
	IsA: (self: Fake, class: string) -> boolean,
	FindFirstChild: (self: Fake, name: string) -> Fake?,
	GetAttribute: (self: Fake, name: string) -> any,
}
local function fake(class: string): Fake
	return {
		class = class,
		children = {},
		attrs = {},
		Value = nil,
		TimePosition = 0,
		PlaybackSpeed = 1,
		IsPlaying = true,
		IsA = function(self: Fake, c: string): boolean
			return self.class == c
		end,
		FindFirstChild = function(self: Fake, name: string): Fake?
			return self.children[name]
		end,
		GetAttribute = function(self: Fake, name: string): any
			return self.attrs[name]
		end,
	}
end

-- ClubRig's script with its Music value naming player (nil: no value)
local function rigScript(player: Fake?): Fake
	local cs = fake("Script")
	if player ~= nil then
		local ref = fake(CLASS.ObjectValue)
		ref.Value = player
		cs.children[RaveRigNames.Rig.Music] = ref
	end
	return cs
end

-- the stand-ins as the Roblox types the module takes
local function asInstance(x: Fake?): Instance?
	return (x :: any) :: Instance?
end

test("houseOf: the AudioPlayer ClubRig's Music value names, else nil", function()
	local player = fake(CLASS.AudioPlayer)
	truthy(ClubMusic.houseOf(asInstance(rigScript(player))) == (player :: any), "the set's player")
	truthy(ClubMusic.houseOf(nil) == nil, "no script")
	truthy(ClubMusic.houseOf(asInstance(rigScript(nil))) == nil, "no value")
	truthy(ClubMusic.houseOf(asInstance(rigScript(fake("Sound")))) == nil, "not an AudioPlayer")
	local cs = rigScript(nil)
	cs.children[RaveRigNames.Rig.Music] = fake("StringValue")
	truthy(ClubMusic.houseOf(asInstance(cs)) == nil, "not an ObjectValue")
end)

test("house: the set's player and its key, a string only", function()
	local player = fake(CLASS.AudioPlayer)
	local cs: Fake? = rigScript(player)
	local house = ClubMusic.house(function(): Instance?
		return asInstance(cs)
	end, TRACK)
	local m, key = house()
	truthy(m == (player :: any) and key == nil, "no key yet")
	player.attrs[TRACK] = KEY
	m, key = house()
	truthy(m == (player :: any) and key == KEY, "the key")
	player.attrs[TRACK] = 3
	m, key = house()
	truthy(m == (player :: any) and key == nil, "a number names no key")
	cs = nil
	m, key = house()
	truthy(m == nil and key == nil, "no script: no music")
end)

test("compose: the house alone with no composer; through one, a deck on air and back mid-session", function()
	local player, deck = fake(CLASS.AudioPlayer), fake(CLASS.AudioPlayer)
	player.attrs[TRACK] = KEY
	local house = ClubMusic.house(function(): Instance?
		return asInstance(rigScript(player))
	end, TRACK)
	truthy(ClubMusic.compose(house, nil, ClubMusic.prepared) == house, "no composer: the house itself")
	local onDeck = false
	local given: { house: ClubMusic.Source?, prepare: ClubMusic.Prepare? } = { house = nil, prepare = nil }
	local function onAir(h: ClubMusic.Source, prepare: ClubMusic.Prepare): ClubMusic.Source
		given.house, given.prepare = h, prepare
		return function(): (AudioPlayer?, string?)
			if onDeck then
				return (deck :: any) :: AudioPlayer, DECK_KEY
			end
			return h()
		end
	end
	local source = ClubMusic.compose(house, onAir, ClubMusic.prepared)
	truthy(given.house == house and given.prepare == ClubMusic.prepared, "the composer takes the house and prepare")
	local m, key = source()
	truthy(m == (player :: any) and key == KEY, "off air: the house")
	onDeck = true
	m, key = source()
	truthy(m == (deck :: any) and key == DECK_KEY, "on air: the deck")
	onDeck = false
	m, key = source()
	truthy(m == (player :: any) and key == KEY, "the deck gone: the house again")
	truthy(ClubMusic.prepared(KEY) == true, "nothing to prepare")
end)

test("songGap: a wall-time gap in song seconds, scaled above speed 1 only", function()
	local gap = 0.1
	truthy(ClubMusic.songGap(gap, nil) == gap, "no speed")
	truthy(ClubMusic.songGap(gap, 1) == gap, "speed 1")
	truthy(ClubMusic.songGap(gap, 0.88) == gap, "a slower song keeps it")
	truthy(ClubMusic.songGap(gap, 1.12) == gap * 1.12, "+12%")
	truthy(ClubMusic.songGap(gap, 1.12) / 1.12 == gap, "which is gap in wall time")
end)

-- the house track's stand-in, as VenueMusic's reads it: the Track attribute, seconds from TrackStart at a fixed server
-- time (PausedAt while paused), and paused while PausedAt is a number
local START, PAUSED = "TrackStart", "PausedAt"
local NOW = 1000
local function houseTrack(player: Instance): (string?, number?, boolean)
	local f = (player :: any) :: Fake
	local key, start, pausedAt = f.attrs[TRACK], f.attrs[START], f.attrs[PAUSED]
	local seconds = if type(pausedAt) == "number" then pausedAt elseif type(start) == "number" then NOW - start else nil
	return if type(key) == "string" then key else nil, seconds, type(pausedAt) == "number"
end

-- a house player playing KEY from TrackStart, a reader of it, and a deck on air (playing DECK_KEY at +12%)
local function houseAndDeck(): (Fake, () -> Instance?, Fake)
	local player = fake(CLASS.AudioPlayer)
	player.attrs[TRACK], player.attrs[START] = KEY, NOW - 42.5
	local deck = fake(CLASS.AudioPlayer)
	deck.TimePosition, deck.PlaybackSpeed = 61.25, 1.12
	return player, function(): Instance?
		return asInstance(player)
	end, deck
end

-- what a song reader gives, as one list (nil kept)
local function read(song: ClubMusic.Song): { any }
	local m, key, seconds, speed, paused = song()
	return { m, key, seconds, speed, paused }
end
local function same(got: { any }, want: { any }, what: string)
	for i = 1, 5 do
		if got[i] ~= want[i] then
			error(what .. ": value " .. i .. " is " .. tostring(got[i]) .. ", not " .. tostring(want[i]), 2)
		end
	end
end

test("song: no composer, the house's track exactly at speed 1; no player, nothing", function()
	local player, house = houseAndDeck()
	local song = ClubMusic.song(house, nil, houseTrack)
	local key, seconds, paused = houseTrack(asInstance(player) :: Instance)
	same(read(song), { player, key, seconds, 1, paused }, "playing")
	truthy(key == KEY and seconds == 42.5 and paused == false, "the stand-in's track")
	player.attrs[PAUSED] = 30
	same(read(song), { player, KEY, 30, 1, true }, "paused")
	local gone = ClubMusic.song(function(): Instance?
		return nil
	end, nil, houseTrack)
	same(read(gone), { nil, nil, nil, 1, false }, "no player")
end)

-- a composer standing in for MixOnAir's: the house it was given until air.on, then the deck (nil: dark, no deck lit);
-- its watch, in scope, takes the air off when cleaned
type Air = { on: boolean, deck: Fake?, key: string?, house: ClubMusic.Source? }
local function composer(air: Air, scope: Scope.Scope): ClubMusic.OnAir
	scope:add(function()
		air.on = false
	end)
	return function(h: ClubMusic.Source, prepare: ClubMusic.Prepare): ClubMusic.Source
		air.house = h
		truthy(prepare == ClubMusic.prepared, "nothing prepared ahead")
		return function(): (AudioPlayer?, string?)
			if not air.on then
				return h()
			end
			return (air.deck :: any) :: AudioPlayer?, air.key
		end
	end
end

test("song: the deck on air, its key, TimePosition, speed and paused; the house again mid-session", function()
	local player, house, deck = houseAndDeck()
	local air: Air = { on = false, deck = deck, key = DECK_KEY, house = nil }
	local song = ClubMusic.song(house, composer(air, Scope.new()), houseTrack)
	local given = air.house :: ClubMusic.Source
	local m, k = given()
	truthy(m == (player :: any) and k == nil, "the composer's house: the AudioPlayer, its key left to track")
	same(read(song), { player, KEY, 42.5, 1, false }, "off air: the house")
	air.on = true
	same(read(song), { deck, DECK_KEY, 61.25, 1.12, false }, "on air: the deck")
	deck.IsPlaying = false
	same(read(song), { deck, DECK_KEY, 61.25, 1.12, true }, "a stopped deck: paused")
	deck.IsPlaying, air.key = true, nil
	same(read(song), { deck, nil, 61.25, 1.12, false }, "a deck with no key: no key")
	air.deck = player
	same(read(song), { player, KEY, 42.5, 1, false }, "the composer gives the house: the house")
	air.deck = nil
	same(read(song), { player, KEY, 42.5, 1, false }, "dark (no deck lit): the house, as before a set")
	air.on = false
	same(read(song), { player, KEY, 42.5, 1, false }, "the deck gone: the house again")
end)

test("song: a house that isn't an AudioPlayer reaches the composer as none", function()
	local sound = fake("Sound")
	local air: Air = { on = false, deck = nil, key = nil, house = nil }
	ClubMusic.song(function(): Instance?
		return asInstance(sound)
	end, composer(air, Scope.new()), houseTrack)
	local m, k = (air.house :: ClubMusic.Source)()
	truthy(m == nil and k == nil, "no AudioPlayer")
end)

test("song: the reader holds nothing; its composer's scope cleaned, it follows the house", function()
	local player, house, deck = houseAndDeck()
	local scope = Scope.new()
	local air: Air = { on = true, deck = deck, key = DECK_KEY, house = nil }
	local song = ClubMusic.song(house, composer(air, scope), houseTrack)
	truthy(scope:size() == 1, "only the composer's watch in scope")
	same(read(song), { deck, DECK_KEY, 61.25, 1.12, false }, "on air")
	scope:clean()
	same(read(song), { player, KEY, 42.5, 1, false }, "cleaned: the house")
end)

test("onAirOf: the composer made; none warned; a failed load warned and the house followed", function()
	local said: { string } = {}
	local function warn(reason: string, detail: string?)
		table.insert(said, reason .. "|" .. tostring(detail))
	end
	local air: Air = { on = true, deck = nil, key = nil, house = nil }
	local made = composer(air, Scope.new())
	truthy(ClubMusic.onAirOf(function(): (ClubMusic.OnAir?, string?)
		return made, nil
	end, warn, "club") == made and #said == 0, "made: the composer, nothing said")
	truthy(ClubMusic.onAirOf(function(): (ClubMusic.OnAir?, string?)
		return nil, "no module"
	end, warn, "club") == nil, "none")
	truthy(said[1] == ClubMusic.Words.NoAir .. "|club", "none warned by venue")
	local broken = ClubMusic.onAirOf(function(): (ClubMusic.OnAir?, string?)
		error("Requested module experienced an error while loading")
	end, warn, "stadium")
	truthy(broken == nil and #said == 2, "a failure: nil, warned")
	truthy(string.find(said[2], ClubMusic.Words.AirFailed .. "|stadium: ", 1, true) == 1, "warned with the venue")
	truthy(string.find(said[2], "error while loading", 1, true) ~= nil, "and the error")
	local player, house = houseAndDeck()
	same(read(ClubMusic.song(house, broken, houseTrack)), { player, KEY, 42.5, 1, false }, "the house followed")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
