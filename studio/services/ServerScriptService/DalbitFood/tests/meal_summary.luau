--!strict
-- Offline test of MealSummaryRules (ServerScriptService/DalbitFood), with the real Kit (Kit comes in as source text with the stubs' host; studio/npc/tests/kitload.luau
-- loads it), Plan straight from studio/build. Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/meal_summary.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local MealSummaryRules = require("../MealSummaryRules")
local words = Kit.Food.Eat.Summary.Words

-- a codec that keeps the value itself under a text key, so the test needs no JSON library
local stored: { any } = {}
local bad: { [string]: any } = {}
local codec: MealSummaryRules.Codec = {
	encode = function(value: any): string
		table.insert(stored, value)
		return "k" .. tostring(#stored)
	end,
	decode = function(text: string): any
		local value = bad[text] or stored[tonumber(string.sub(text, 2)) or 0]
		assert(value ~= nil, "not JSON")
		return value
	end,
}
local summary: MealSummaryRules.Summary = {
	dishes = 4,
	perfect = 3,
	wraps = {
		{ title = "Classic Ssam", classic = true, new = true },
		{ title = "Free Wrap", classic = false, new = true },
		{ title = "Old Favorite", classic = true, new = false },
	},
	toasts = 2,
	bond = 7,
	spills = 1,
	moon = 12,
}

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

test("Tablet rows run in order and end with the player's own MOON", function()
	local rows = MealSummaryRules.rows(summary, words, "Tablet")
	local labels = {}
	for _, r in rows do
		table.insert(labels, r.label)
	end
	local want = {
		words.Dishes,
		words.Perfect,
		words.Wraps,
		words.Wraps,
		words.Wraps,
		words.Toasts,
		words.Bond,
		words.Spills,
		words.Moon,
	}
	assert(table.concat(labels, "|") == table.concat(want, "|"), "order: " .. table.concat(labels, "|"))
	assert(rows[#rows].value == tostring(summary.moon), "the last row is not the own MOON")
	assert(
		rows[1].value == tostring(summary.dishes) and rows[2].value == tostring(summary.perfect),
		"dishes or perfect"
	)
end)

test("the Card view has no MOON row", function()
	local rows = MealSummaryRules.rows(summary, words, "Card")
	for _, r in rows do
		assert(r.label ~= words.Moon, "a MOON row on the card")
	end
	assert(#rows == #MealSummaryRules.rows(summary, words, "Tablet") - 1, "the card differs by more than MOON")
	assert(rows[#rows].label == words.Spills, "the card does not end at spills")
end)

test("only a new classic is marked NEW; titles are upper case", function()
	local rows = MealSummaryRules.rows(summary, words, "Card")
	assert(rows[3].value == "CLASSIC SSAM " .. words.NewMark, "new classic unmarked: " .. rows[3].value)
	assert(rows[4].value == "FREE WRAP", "a free wrap was marked: " .. rows[4].value)
	assert(rows[5].value == "OLD FAVORITE", "a known classic was marked: " .. rows[5].value)
end)

test("no wraps still gives one WRAPS row of 0", function()
	local empty: MealSummaryRules.Summary = table.clone(summary)
	empty.wraps = {}
	local rows = MealSummaryRules.rows(empty, words, "Card")
	assert(rows[3].label == words.Wraps and rows[3].value == "0", "no zero WRAPS row")
end)

test("encode leaves the player's own MOON out of the shared attribute", function()
	local raw = codec.decode(MealSummaryRules.encode(summary, codec))
	assert(raw.moon == nil, "moon was encoded")
	assert(
		raw.dishes == summary.dishes and raw.spills == summary.spills and #raw.wraps == #summary.wraps,
		"totals lost"
	)
end)

test("decode returns the table's totals and flags with moon 0", function()
	local got = MealSummaryRules.decode(MealSummaryRules.encode(summary, codec), codec)
	assert(got ~= nil, "nil")
	assert(got.moon == 0, "moon came back")
	assert(got.dishes == summary.dishes and got.perfect == summary.perfect and got.toasts == summary.toasts, "totals")
	assert(got.bond == summary.bond and got.spills == summary.spills, "bond or spills")
	assert(got.wraps[1].new and got.wraps[1].classic and not got.wraps[3].new, "flags")
end)

test("decode gives nil for text that is not a summary", function()
	assert(MealSummaryRules.decode("garbage", codec) == nil, "garbage decoded")
	bad.bad1 = 5
	assert(MealSummaryRules.decode("bad1", codec) == nil, "a number decoded")
	bad.bad2 = { dishes = 1, perfect = 0, wraps = {}, toasts = 0, spills = 0 }
	assert(MealSummaryRules.decode("bad2", codec) == nil, "a missing bond decoded")
	bad.bad3 = { dishes = -1, perfect = 0, wraps = {}, toasts = 0, bond = 0, spills = 0 }
	assert(MealSummaryRules.decode("bad3", codec) == nil, "a negative count decoded")
	bad.bad4 = { dishes = 1, perfect = 0, wraps = { { title = 1 } }, toasts = 0, bond = 0, spills = 0 }
	assert(MealSummaryRules.decode("bad4", codec) == nil, "a malformed wrap decoded")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
