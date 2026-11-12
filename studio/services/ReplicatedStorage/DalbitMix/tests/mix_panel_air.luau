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

-- the server's louder deck is the one the levels read louder, unless a test sets it
local function input(deck: string, a: number, b: number): MixPanelAir.Input
	local louder = if a > b then Deck.A elseif b > a then Deck.B else nil
	return {
		deck = deck,
		rated = nil,
		nextDj = false,
		load = nil,
		levels = { [Deck.A] = a, [Deck.B] = b },
		louder = louder,
	}
end

test("the louder audible deck reads ON AIR and the other audible deck IN MIX", function()
	expect(MixPanelAir.word(input(Deck.A, 0.6, 0.3)) == Words.OnAir, "the louder deck is not ON AIR")
	expect(MixPanelAir.word(input(Deck.B, 0.6, 0.3)) == Words.InMix, "the quieter audible deck is not IN MIX")
	-- failure caught: both decks reading ON AIR, or the louder deck reading IN MIX
end)

test(
	"ON AIR is the server's held louder deck, not the levels this client reads (the panel flipped before the judge's hold)",
	function()
		local held = input(Deck.A, 0.3, 0.6)
		held.louder = Deck.A
		expect(
			MixPanelAir.word(held) == Words.OnAir,
			"the server's louder deck is not ON AIR while the other reads louder"
		)
		held.deck = Deck.B
		expect(MixPanelAir.word(held) == Words.InMix, "the deck the levels read louder is ON AIR before the hold")
		local none = input(Deck.A, 0.6, 0.3)
		none.louder = nil
		expect(MixPanelAir.word(none) == Words.InMix, "an audible deck is ON AIR while the server has no louder deck")
	end
)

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

test("onAir (the jog's lit ring) is the server's louder audible deck, whatever word shows over it", function()
	local rated = input(Deck.A, 0.6, 0.3)
	rated.rated = MixNames.Rating.Clean
	expect(MixPanelAir.onAir(rated), "a rating word turns the on-air ring off")
	expect(not MixPanelAir.onAir(input(Deck.B, 0.6, 0.3)), "the quieter deck is on air")
	local silent = input(Deck.A, 0, 0)
	silent.louder = Deck.A
	expect(not MixPanelAir.onAir(silent), "a silent deck is on air")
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
