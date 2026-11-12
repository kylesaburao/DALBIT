--!strict
-- Offline tests for the music ECLIPSE's light readers read (the pure module studio/club/client/ClubMusic.luau), over
-- stand-in instances. Run from the repo root:
--     luau studio/club/tests/club_music.luau
-- It checks: houseOf finds the AudioPlayer ClubRig's ObjectValue Music names and nothing else; the house source gives
-- that player and its key (a string only); compose returns the house itself with no composer, and with one hands it
-- the house and the prepare and reads the source it gives (a deck on air, then the house again as the deck leaves,
-- mid-session); songGap scales a gap by the speed above 1 only.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ClubClientNames = require("../client/ClubClientNames")
local ClubMusic = require("../client/ClubMusic")
local RaveRigNames = require("../client/RaveRigNames")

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

-- a stand-in instance: its class, children by name, attributes and Value
type Fake = {
	class: string,
	children: { [string]: Fake },
	attrs: { [string]: any },
	Value: Fake?,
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
