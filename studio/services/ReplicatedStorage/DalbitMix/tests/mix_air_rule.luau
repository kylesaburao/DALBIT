--!strict
-- Offline test of the on-air rule (DalbitMix/MixAirRule.luau). Each test names the failure it catches; every threshold is read from
-- MixConfig.OnAir. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_air_rule.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixAirRule = require("../MixAirRule")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixState = require("../MixState")

local Deck = MixNames.Deck
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local FLOOR = MixConfig.OnAir
local UP = MixConfig.Defaults.Fader
local LEFT, RIGHT = 0, 1

local function deckState(playing: boolean, preview: boolean): MixState.DeckState
	local d = table.clone(MixState.empty().decks[Deck.A])
	d.playing, d.preview = playing, preview
	return d
end
local function channel(fader: number): MixState.ChannelState
	local c = table.clone(MixState.empty().channels[Deck.A])
	c.fader = fader
	return c
end

test(
	"a playing deck with its fader up and the crossfader through is on air, whatever the passage's loudness",
	function()
		-- the rule takes no level at all, so a quiet passage cannot take a deck off air
		expect(
			MixAirRule.onAir(Deck.A, deckState(true, false), channel(UP), LEFT),
			"A is not on air with the crossfader on A"
		)
		expect(
			MixAirRule.onAir(Deck.B, deckState(true, false), channel(UP), RIGHT),
			"B is not on air with the crossfader on B"
		)
		-- failure caught: ON AIR dropping in a quiet section
	end
)

test("a paused deck and a CUE preview are not on air", function()
	expect(not MixAirRule.onAir(Deck.A, deckState(false, false), channel(UP), LEFT), "a paused deck is on air")
	expect(not MixAirRule.onAir(Deck.A, deckState(true, true), channel(UP), LEFT), "a previewing deck is on air")
end)

test("a fader at the floor is not on air, one just above it is", function()
	expect(not MixAirRule.onAir(Deck.A, deckState(true, false), channel(FLOOR.FaderFloor), LEFT), "fader at the floor")
	expect(
		MixAirRule.onAir(Deck.A, deckState(true, false), channel(FLOOR.FaderFloor * 2), LEFT),
		"fader above the floor"
	)
end)

test("a crossfader cut is not on air and both decks are through at the centre", function()
	expect(
		not MixAirRule.onAir(Deck.A, deckState(true, false), channel(UP), RIGHT),
		"A on air with the crossfader on B"
	)
	expect(not MixAirRule.onAir(Deck.B, deckState(true, false), channel(UP), LEFT), "B on air with the crossfader on A")
	local centre = MixConfig.Defaults.Crossfader
	expect(MixAirRule.onAir(Deck.A, deckState(true, false), channel(UP), centre), "A is cut at the centre")
	expect(MixAirRule.onAir(Deck.B, deckState(true, false), channel(UP), centre), "B is cut at the centre")
end)

test("through reads the floors from MixConfig.OnAir", function()
	expect(not MixAirRule.through(true, FLOOR.FaderFloor, 1), "fader at the floor")
	expect(not MixAirRule.through(true, 1, FLOOR.GainFloor), "gain at the floor")
	expect(MixAirRule.through(true, 1, 1), "full fader and gain")
	expect(not MixAirRule.through(false, 1, 1), "not playing")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
