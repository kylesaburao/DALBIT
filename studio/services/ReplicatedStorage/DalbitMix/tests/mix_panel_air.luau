--!strict
-- Offline test of the deck name row's air tag and notice (DalbitMix/MixPanelAir.luau). Each test names the failure it catches. Run
-- from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_air.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixNames = require("../MixNames")
local MixPanelAir = require("../MixPanelAir")

local Deck, Words, LoadStatus = MixNames.Deck, MixNames.Words, MixNames.LoadStatus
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

local function input(deck: string, onAir: boolean, loaded: boolean?): MixPanelAir.Input
	return { deck = deck, rated = nil, nextDj = false, load = nil, onAir = onAir, loaded = loaded ~= false }
end

test("a deck on air reads ON AIR, both decks of a blend alike, and a deck not on air reads nothing", function()
	expect(MixPanelAir.word(input(Deck.A, true)) == Words.OnAir, "a deck on air is not ON AIR")
	expect(MixPanelAir.word(input(Deck.B, true)) == Words.OnAir, "the second deck of a blend is not ON AIR")
	expect(MixPanelAir.word(input(Deck.B, false, false)) == "", "an empty deck shows a tag")
	-- failure caught: ON AIR following loudness, so a quiet passage or the quieter blend deck loses it
end)

test("a loaded deck not on air reads IN MIX, idle or paused, and ON AIR still wins", function()
	expect(MixPanelAir.word(input(Deck.A, false, true)) == Words.InMix, "a loaded idle deck is not IN MIX")
	expect(MixPanelAir.word(input(Deck.B, true, true)) == Words.OnAir, "IN MIX beats ON AIR")
	expect(MixPanelAir.word(input(Deck.A, true, false)) == Words.OnAir, "ON AIR needs a track")
	-- failure caught: the tag disagreeing with the strip lane ring (Mix for a loaded deck not on air)
end)

test("a rating beats NEXT DJ beats LOADING beats the air words", function()
	local both = input(Deck.A, true)
	both.load = LoadStatus.Loading
	expect(MixPanelAir.word(both) == Words.Loading, "LOADING does not beat ON AIR")
	both.nextDj = true
	expect(MixPanelAir.word(both) == Words.NextDj, "NEXT DJ does not beat LOADING")
	both.rated = MixNames.Rating.Clean
	expect(MixPanelAir.word(both) == MixNames.Rating.Clean, "the rating does not beat NEXT DJ")
	local idle = input(Deck.B, false, true)
	idle.load = LoadStatus.Loading
	expect(MixPanelAir.word(idle) == Words.Loading, "LOADING does not beat IN MIX")
end)

test("onAir (the jog's lit ring) is the rule's answer, whatever word shows over it", function()
	local rated = input(Deck.A, true)
	rated.rated = MixNames.Rating.Clean
	expect(MixPanelAir.onAir(rated), "a rating word turns the on-air ring off")
	expect(not MixPanelAir.onAir(input(Deck.B, false)), "a deck not on air is on air")
	-- failure caught: the ring following the air tag's words, so a rating or NEXT DJ puts it out
end)

test("the notice reads LOAD FAILED over LOAD AGAIN TO REPLACE, and nothing otherwise", function()
	expect(
		MixPanelAir.notice(LoadStatus.Failed, true) == Words.LoadFailed,
		"a failed load hides behind the replace flag"
	)
	expect(MixPanelAir.notice(nil, true) == Words.LoadAgain, "the replace flag shows nothing")
	expect(MixPanelAir.notice(LoadStatus.Loading, false) == nil, "a loading deck shows a notice")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
