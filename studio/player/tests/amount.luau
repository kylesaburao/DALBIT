--!strict
-- Offline tests for a MOON amount's words and layout (brief 61 item 171): the pure module
-- studio/player/client/AmountRules.luau on the repo's Kit (Kit.Display's font metrics and text sizes). Each
-- amount reads as its screen words it until the coin's id is set, and as coin, gap and signed figure once it is (the
-- boards' [coin] +20); the
-- layout claims the run's width at every text tier (HudText's sizes). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/amount.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line
-- per test and the totals; it exits with an error when a test fails.
local Kit = require("./kit_arg").load(...)
local AmountRules = require("../client/AmountRules")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudTypeRules = require("../client/HudTypeRules")

local D = Kit.Display
local KIND = AmountRules.Kind
local SIZES = { "Chip", "Label", "Title", "Message", "Control" } -- HudText.Size's names: Kit.Display's <size>TextSize
local FIGURE = "1,240" -- any figure as a screen shows it
local ADVANCE = 0.6 -- a stand-in measure's px per character per px of size (any positive share)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local function measureAt(px: number): (string) -> number
	return function(words: string): number
		return #words * px * ADVANCE
	end
end

test("Kit.Display: the coin's id, name and the HUD face's metrics", function()
	eq(type(D.MoonCoinImage), "string", "MoonCoinImage: an asset id string (empty until the upload)")
	truthy(type(D.AmountName) == "string" and #D.AmountName > 0, "AmountName: the coin's accessible name")
	for _, key in { "HudFontCapHeight", "HudFontDescent", "HudFontSpace" } do
		truthy(type(D[key]) == "number" and D[key] > 0 and D[key] < 1, key .. ": a share of the text size")
	end
	eq(D.TightGap, D.Unit, "TightGap: the ladder's first step")
	truthy(type(D.CoinMin) == "number" and D.CoinMin > 0, "CoinMin: the coin's smallest height")
	truthy(D.HudFontCapHeight + D.HudFontDescent < 1, "a capital and the descent fit in one line")
end)

test("word form: an amount reads exactly as its words", function()
	local price = AmountRules.amount(FIGURE, "MOON " .. FIGURE)
	eq(AmountRules.plain(price), "MOON " .. FIGURE, "a price")
	local leaves = string.format("%s LEAVES %s", AmountRules.amount(FIGURE, FIGURE .. " MOON"), price)
	eq(AmountRules.plain(leaves), FIGURE .. " MOON LEAVES MOON " .. FIGURE, "two amounts in a sentence")
	eq(AmountRules.plain("NO AMOUNT"), "NO AMOUNT", "words without an amount")
	truthy(AmountRules.has(price) and not AmountRules.has("NO AMOUNT"), "has")
end)

test("coin form: coin, gap, signed figure (the boards' order), words round it", function()
	local text = "CONFIRM " .. AmountRules.amount("20", "+20 MOON", "+") .. "  MEAL"
	local p = AmountRules.pieces(text)
	local kinds, texts = {}, {}
	for _, piece in p do
		table.insert(kinds, piece.kind)
		table.insert(texts, if piece.text ~= nil then piece.text else tostring(piece.count))
	end
	eq(table.concat(kinds, ","), "Word,Space,Icon,IconGap,Word,Space,Word", "the pieces")
	eq(table.concat(texts, ","), "CONFIRM,1,nil,nil,+20,2,MEAL", "their words and spaces")
	local bare = AmountRules.pieces(AmountRules.amount(FIGURE, FIGURE))
	eq(#bare, 3, "a bare figure: coin, gap, figure")
	eq(bare[1].kind, KIND.Icon, "the coin first")
end)

test("metrics: the coin is the capital height and stands on the baseline", function()
	for _, size in SIZES do
		local px = D[size .. "TextSize"]
		local m = AmountRules.metrics(px, D)
		eq(
			m.icon,
			math.max(D.CoinMin, math.round(D.HudFontCapHeight * px)),
			size .. ": the coin's side, never under CoinMin"
		)
		eq(m.top + m.icon, math.round((1 - D.HudFontDescent) * px), size .. ": its foot on the baseline")
		truthy(m.top >= 0, size .. ": inside the line")
		eq(m.space, D.HudFontSpace * px, size .. ": a space")
		eq(m.gap, D.TightGap, size .. ": the coin's gap")
	end
end)

test("layout: every tier claims its width, items side by side from 0", function()
	local text = "CONFIRM " .. AmountRules.amount(FIGURE, "MOON " .. FIGURE)
	for _, size in SIZES do
		local px = D[size .. "TextSize"]
		local m = AmountRules.metrics(px, D)
		local measure = measureAt(px)
		local coin = AmountRules.layout(text, true, measure, m)
		local x = 0
		for i, item in coin.items do
			eq(item.x, x, size .. ": item " .. i .. " starts where the last ends")
			x += item.w
		end
		eq(coin.width, math.ceil(x), size .. ": the run's width")
		eq(coin.height, px, size .. ": one line")
		local want = HudTypeRules.boxOf(measure("CONFIRM"))
			+ m.space
			+ m.icon
			+ m.gap
			+ HudTypeRules.boxOf(measure(FIGURE))
		eq(coin.width, math.ceil(want), size .. ": words, space, coin, gap, figure (each word its whole-px box)")
		local word = AmountRules.layout(text, false, measure, m)
		eq(#word.items, 1, size .. ": the word form is one text")
		eq(word.items[1].text, "CONFIRM MOON " .. FIGURE, size .. ": its words")
		eq(word.width, HudTypeRules.boxOf(measure("CONFIRM MOON " .. FIGURE)), size .. ": its width")
	end
end)

test("layout: words without an amount are one text in either form", function()
	local m = AmountRules.metrics(D.ChipTextSize, D)
	local l = AmountRules.layout("GET MOON", true, measureAt(D.ChipTextSize), m)
	eq(#l.items, 1, "one item")
	eq(l.items[1].kind, KIND.Word, "a text")
end)

-- the g2 batch-E capture at 667 x 375: the compact header's 9,999,999 (the Figure tier scaled to CompactFigureSize) had
-- a 95 px word box (a measure at the Figure size, scaled) while the engine's TextBounds was 96, so hud_overlap read
-- fits=false. The g2 r5 capture at 844 x 390: a phone slot word's box was its measure rounded up, exactly its width
-- (68 in 68), and TextFits read false. A Word's box is its measure at the drawn size in the house's whole-px rule
-- (HudTypeRules.boxOf: up to the whole px and its slack), wider than the text even where the measure is a whole px
test("layout: a word's box is its measure at the drawn size in the whole-px rule (667 header, 9,999,999)", function()
	local px = Kit.MoonPanel.CompactFigureSize
	local m = AmountRules.metrics(px, D)
	local figure = "9,999,999"
	local measure = function(words: string): number
		return HudFontMetrics.width(words, px)
	end
	local l = AmountRules.layout(AmountRules.amount(figure, figure), true, measure, m)
	local word = l.items[#l.items]
	eq(word.kind, KIND.Word, "the figure last")
	eq(
		word.w,
		HudTypeRules.boxOf(HudFontMetrics.width(figure, px)),
		"the figure's box: its width at the drawn px, in the whole-px rule"
	)
	truthy(word.w > HudFontMetrics.width(figure, px), "the box is wider than the text")
	truthy(word.w == math.floor(word.w), "a whole px")
	for _, size in SIZES do
		local at = D[size .. "TextSize"]
		local w = AmountRules.layout("ODD WORDS 1.5", false, measureAt(at), AmountRules.metrics(at, D)).items[1].w
		eq(w, HudTypeRules.boxOf(measureAt(at)("ODD WORDS 1.5")), size .. ": a word box in whole px")
	end
	-- a measure that is a whole px already (the slot strip's 68) still gets a box wider than it
	local whole = AmountRules.layout("WORD", false, function(): number
		return 68
	end, AmountRules.metrics(D.LabelTextSize, D)).items[1].w
	truthy(whole > 68, "a whole-px measure's box is wider than the text")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("amount: " .. table.concat(failed, ", "))
end
