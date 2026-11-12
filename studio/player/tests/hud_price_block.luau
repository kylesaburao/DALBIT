--!strict
-- Offline tests for the house PriceBlock's rules (brief 61 items 171 and 179; components.md section 4 "PriceBlock"): the
-- pure module studio/player/client/HudPriceBlockRules.luau, which HudPriceBlock draws from, on Kit.Display's sizes and
-- tiers and Kit.MoonPanel's words. It fails when a line's box leaves the grid (its size x LineHeight rounded up to a
-- Unit), when the block's height stops being the VALUE box, TightGap and the META box (fixed, so an empty META line
-- keeps its room), when the price leaves the Value tier or a META-only block shows one, or when a META line (Left,
-- Need, Have, Becomes, Status or none) loses its Kit word or amount or puts the amount on another tier. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_price_block.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudNames = require("../client/HudNames")
local HudPriceBlockRules = require("../client/HudPriceBlockRules")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display
local W = Kit.MoonPanel
local Tier, Currency, MetaKind = HudNames.Tier, HudNames.Currency, HudNames.PriceMetaKind
local SIZE_SUFFIX, TIER, SIZE = "TextSize", "Tier", "Size"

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

-- a tier's px: Kit.Display's Tier<Name>Size names a text size, <Size>TextSize its px
local function tierPx(tier: HudNames.Tier): number
	return D[D[TIER .. tier .. SIZE] .. SIZE_SUFFIX]
end

local function moon(value: number, tier: HudNames.Tier): HudTypes.AmountSpec
	return { currency = Currency.Moon, value = value, tier = tier }
end

test("lineBox: a line's size x LineHeight rounded up to a whole Unit", function()
	local box = HudPriceBlockRules.lineBox(tierPx(Tier.Value), D.LineHeight, D.Unit)
	eq(box % D.Unit, 0, "on the grid")
	eq(box >= tierPx(Tier.Value) * D.LineHeight, true, "holds the line")
	eq(box - D.Unit < tierPx(Tier.Value) * D.LineHeight, true, "the least whole Unit that does")
	eq(HudPriceBlockRules.lineBox(D.Unit, 1, D.Unit), D.Unit, "an exact fit stays")
end)

test("height: the VALUE box, TightGap, the META box", function()
	local v, m = tierPx(Tier.Value), tierPx(Tier.Meta)
	local lineBox = HudPriceBlockRules.lineBox
	eq(
		HudPriceBlockRules.height(v, m, D.LineHeight, D.Unit, D.TightGap),
		lineBox(v, D.LineHeight, D.Unit) + D.TightGap + lineBox(m, D.LineHeight, D.Unit),
		"the block"
	)
end)

test("price: the price on the Value tier, its currency, number and sign kept; none for a META line alone", function()
	local spec: HudTypes.PriceSpec =
		{ price = { currency = Currency.Robux, value = 199, tier = Tier.Meta, sign = true } }
	local p = HudPriceBlockRules.price(spec)
	eq(p ~= nil and p.tier, Tier.Value, "tier")
	eq(p ~= nil and p.currency, Currency.Robux, "currency")
	eq(p ~= nil and p.value, 199, "value")
	eq(p ~= nil and p.sign, true, "sign")
	eq(HudPriceBlockRules.price({ meta = { kind = MetaKind.Status, text = W.Owned } }), nil, "a held pass")
end)

test("meta: each kind's Kit word before a Meta amount, Status alone, none empty", function()
	local amount = moon(750, Tier.Value)
	local cases: { { meta: HudTypes.PriceMeta, word: string } } = {
		{ meta = { kind = MetaKind.Left, amount = amount }, word = W.BalanceLeft },
		{ meta = { kind = MetaKind.Need, amount = amount }, word = W.Need },
		{ meta = { kind = MetaKind.Have, amount = amount }, word = W.YouHave },
		{ meta = { kind = MetaKind.Becomes, amount = amount }, word = W.Becomes },
	}
	for _, case in cases do
		local line = HudPriceBlockRules.meta(case.meta, W)
		eq(line.word, case.word, case.meta.kind .. "'s word")
		eq(line.amount ~= nil and line.amount.value, 750, case.meta.kind .. "'s amount")
		eq(line.amount ~= nil and line.amount.tier, Tier.Meta, case.meta.kind .. "'s amount tier")
	end
	local status = HudPriceBlockRules.meta({ kind = MetaKind.Status, text = W.NotOnSale }, W)
	eq(status.word, W.NotOnSale, "Status words")
	eq(status.amount, nil, "Status has no amount")
	local none = HudPriceBlockRules.meta(nil, W)
	eq(none.word, "", "no line, no words")
	eq(none.amount, nil, "no line, no amount")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_price_block: " .. table.concat(failed, "; "))
end
