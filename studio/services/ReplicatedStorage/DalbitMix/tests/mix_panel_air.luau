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

local function input(deck: string, a: number, b: number): MixPanelAir.Input
	return { deck = deck, rated = nil, nextDj = false, load = nil, levels = { [Deck.A] = a, [Deck.B] = b } }
end

test("the louder audible deck reads ON AIR and the other audible deck IN MIX", function()
	expect(MixPanelAir.word(input(Deck.A, 0.6, 0.3)) == Words.OnAir, "the louder deck is not ON AIR")
	expect(MixPanelAir.word(input(Deck.B, 0.6, 0.3)) == Words.InMix, "the quieter audible deck is not IN MIX")
	-- failure caught: both decks reading ON AIR, or the louder deck reading IN MIX
end)

test("a silent deck reads nothing and a missing level reads nothing", function()
	expect(MixPanelAir.word(input(Deck.B, 0.6, 0)) == "", "a silent deck shows a tag")
	local bare = input(Deck.A, 0, 0)
	bare.levels = {}
	expect(MixPanelAir.word(bare) == "", "an unknown level shows a tag")
end)

test("a rating beats NEXT DJ beats LOADING beats the air words", function()
	local both = input(Deck.A, 0.6, 0.3)
	both.load = LoadStatus.Loading
	expect(MixPanelAir.word(both) == Words.Loading, "LOADING does not beat ON AIR")
	both.nextDj = true
	expect(MixPanelAir.word(both) == Words.NextDj, "NEXT DJ does not beat LOADING")
	both.rated = MixNames.Rating.Clean
	expect(MixPanelAir.word(both) == MixNames.Rating.Clean, "the rating does not beat NEXT DJ")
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
