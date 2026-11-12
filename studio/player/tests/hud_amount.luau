--!strict
-- Offline tests for the house Amount's words (brief 61 items 171 and 179; components.md section 2 "Amount"): the pure
-- module studio/player/client/HudAmountRules.luau on Kit.MoonPanel's words (Thousands, the compact figure, PriceFormat,
-- RobuxFormat) and AmountRules' marks. It fails when a figure loses its thousands separators or its compact form,
-- when a sign is lost or shown unasked, when a MOON amount stops carrying the coin (or its word form until the coin's id
-- is set), when a Robux amount takes the coin or loses R$, or when a Button's price (HudAmountRules.action) loses its
-- format, its coin or shows its figure twice. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_amount.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local AmountRules = require("../client/AmountRules")
local HudAmountRules = require("../client/HudAmountRules")
local HudNames = require("../client/HudNames")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local W = Kit.MoonPanel
local Currency, Tier = HudNames.Currency, HudNames.Tier
local KIND = AmountRules.Kind

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function spec(currency: HudNames.Currency, value: number, sign: boolean?): HudTypes.AmountSpec
	return { currency = currency, value = value, tier = Tier.Value, sign = sign }
end

-- a figure grouped by Kit.MoonPanel.Thousands, written out from its digits
local function grouped(...: string): string
	return table.concat({ ... }, W.Thousands)
end

test("the figure: thousands grouped, the compact form from FigureCompactFrom, never a sign", function()
	eq(HudAmountRules.figure(999, W), "999", "under a thousand")
	eq(HudAmountRules.figure(12500, W), grouped("12", "500"), "a five-digit price")
	local below = W.FigureCompactFrom - 1
	eq(string.find(HudAmountRules.figure(below, W), W.Thousands, 1, true) ~= nil, true, "just under the compact form")
	eq(
		HudAmountRules.figure(W.FigureCompactFrom, W),
		string.format(W.FigureCompactFormat, W.FigureCompactFrom / W.FigureCompactUnit),
		"from FigureCompactFrom"
	)
	eq(HudAmountRules.figure(-450, W), "450", "a negative value's figure is its size")
end)

test("the sign: minus below 0 always, plus only when asked, none otherwise", function()
	eq(HudAmountRules.sign(-5, nil), AmountRules.Sign.Minus, "a debit")
	eq(HudAmountRules.sign(-5, true), AmountRules.Sign.Minus, "a signed debit")
	eq(HudAmountRules.sign(20, true), AmountRules.Sign.Plus, "a signed gain")
	eq(HudAmountRules.sign(20, nil), nil, "an unsigned amount")
	eq(HudAmountRules.sign(0, false), nil, "zero unsigned")
end)

test("MOON: the coin's form carries the coin, then the signed figure; the word form reads PriceFormat", function()
	local words = HudAmountRules.words(spec(Currency.Moon, 1240), W)
	eq(AmountRules.has(words), true, "a MOON amount is marked for the coin")
	local figure = grouped("1", "240")
	eq(AmountRules.plain(words), string.format(W.PriceFormat, figure), "its words until the coin's id is set")
	local pieces = AmountRules.pieces(words)
	eq(pieces[1].kind, KIND.Icon, "the coin first")
	eq(pieces[#pieces].text, figure, "the figure last")
	local gain = HudAmountRules.words(spec(Currency.Moon, 20, true), W)
	eq(AmountRules.plain(gain), AmountRules.Sign.Plus .. string.format(W.PriceFormat, "20"), "a signed gain's words")
	local g = AmountRules.pieces(gain)
	eq(g[1].kind, KIND.Icon, "the coin first (the boards' coin, then +20)")
	eq(g[#g].text, AmountRules.Sign.Plus .. "20", "then the signed figure")
end)

test("Robux: R$ and the figure in RobuxFormat, never the coin", function()
	local words = HudAmountRules.words(spec(Currency.Robux, 10000), W)
	eq(AmountRules.has(words), false, "a Robux amount has no coin")
	eq(words, string.format(W.RobuxFormat, grouped("10", "000")), "BUY R$ 10,000's price")
	eq(
		HudAmountRules.words(spec(Currency.Robux, -49), W),
		AmountRules.Sign.Minus .. string.format(W.RobuxFormat, "49"),
		"a Robux debit"
	)
end)

test("a Button's price: Robux as words, MOON marked once after the words (the coin then the figure)", function()
	local word = "Unlock"
	eq(HudAmountRules.action(word, nil, W), word, "no price: the words alone")
	local robux = spec(Currency.Robux, 199)
	local robuxWords = HudAmountRules.words(robux, W)
	eq(HudAmountRules.action(word, robux, W), string.format(W.RobuxActionFormat, word, robuxWords), "BUY R$ 199")
	eq(HudAmountRules.action("", robux, W), robuxWords, "a price alone")
	local moon = spec(Currency.Moon, 2500)
	local marked = HudAmountRules.words(moon, W)
	local priced = HudAmountRules.action(word, moon, W)
	eq(priced, string.format(W.SpendActionFormat, word, marked), "UNLOCK, the coin, 2,500")
	eq(AmountRules.has(priced), true, "the MOON price keeps its coin for Amount")
	local _, figures = string.gsub(AmountRules.plain(priced), grouped("2", "500"), "")
	eq(figures, 1, "the figure once")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_amount: " .. table.concat(failed, "; "))
end
