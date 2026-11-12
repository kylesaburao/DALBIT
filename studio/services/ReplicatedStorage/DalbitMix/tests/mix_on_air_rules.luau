--!strict
-- Offline test of a venue rig's on-air source choice (DalbitMix/MixOnAirRules.luau, brief 61 item 146; the lit deck it is given
-- is MixShowDeck.litAt's, tested by mix_show_deck_feed.luau): the source is the house while the zone isn't handed,
-- the house (warned) on a client without the venue's deck audio, no music with no deck lit, else the lit deck. Each test names the
-- failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_on_air_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixNames = require("../MixNames")
local MixOnAirRules = require("../MixOnAirRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local A, B = MixNames.Deck.A, MixNames.Deck.B
local Pick = MixOnAirRules.Pick

test("the pick: house, fallback, dark, deck", function()
	expect(MixOnAirRules.pick(false, true, A) == Pick.House, "not handed")
	expect(MixOnAirRules.pick(false, false, nil) == Pick.House, "not handed, not bound")
	expect(MixOnAirRules.pick(true, false, A) == Pick.Fallback, "handed without the deck audio")
	expect(MixOnAirRules.pick(true, false, nil) == Pick.Fallback, "handed, not bound, no deck lit")
	expect(MixOnAirRules.pick(true, true, nil) == Pick.Dark, "handed, no deck lit")
	expect(MixOnAirRules.pick(true, true, B) == Pick.Deck, "handed, a deck lit")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_on_air_rules: " .. table.concat(failed, ", "))
end
