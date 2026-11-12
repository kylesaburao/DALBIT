--!strict
-- Offline tests for the HUD face's measured text metrics (brief 61 item 186.2): the pure data module
-- studio/player/client/HudFontMetrics.luau against Kit.Display. It fails when Kit.Display's HudFont, HudFontWeight or
-- any text tier's size (TextTiers -> Tier<Name>Size -> <Size>TextSize) no longer matches the key the rows were read at
-- (a font, weight or size change needs a new Studio read, the module's header says how), when a Kit size has no row,
-- when a row misses a character or its line height, and when width() stops summing advances, scaling a size without a
-- row from the REFERENCE row, or counting a character outside the rows as the widest capital. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_font_metrics.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudFontMetrics = require("../client/HudFontMetrics")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display
local M = HudFontMetrics
local KEY = M.Key

-- Kit.Display's names a tier's text size is read through: Tier<Name>Size names a size, <Size>TextSize is its px
local NAME = table.freeze({ Tiers = "TextTiers", Tier = "Tier", Size = "Size", TextSize = "TextSize" })
local EPS = 1e-9 -- float sums compared exactly but for rounding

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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %.6f, got %.6f", what, expected, actual), 2)
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local function advance(px: number, char: string): number
	return M.Sizes[px].Advance[string.byte(char) - M.FIRST + 1]
end

test("the key is Kit.Display's HudFont, HudFontWeight and every tier's text size", function()
	eq(KEY.HudFont, D.HudFont, "Kit.Display.HudFont (a new face needs a new Studio read)")
	eq(KEY.HudFontWeight, D.HudFontWeight, "Kit.Display.HudFontWeight (a new weight needs a new Studio read)")
	local tiers = string.split(D[NAME.Tiers], ",")
	truthy(#tiers > 0, "Kit.Display.TextTiers names the tiers")
	for _, tier in tiers do
		local size: string = D[NAME.Tier .. tier .. NAME.Size]
		local px: number = D[size .. NAME.TextSize]
		eq(KEY.Sizes[size], px, tier .. "'s size " .. size .. NAME.TextSize .. " (a new size needs a new Studio read)")
		truthy(M.Sizes[px] ~= nil, tier .. "'s size " .. px .. " has its measured row")
	end
	for size, px in KEY.Sizes do
		eq(D[size .. NAME.TextSize], px, "Kit.Display." .. size .. NAME.TextSize)
	end
end)

test("every row holds each printable character, its line height and its widest capital", function()
	truthy(M.Sizes[M.REFERENCE] ~= nil, "the REFERENCE row")
	for px, r in M.Sizes do
		eq(#r.Advance, M.LAST - M.FIRST + 1, px .. "'s advances")
		eq(r.Height, px, px .. "'s line height (Montserrat's at a whole px)")
		local widest = 0
		for code = string.byte("A"), string.byte("Z") do
			widest = math.max(widest, r.Advance[code - M.FIRST + 1])
		end
		eq(r.Widest, widest, px .. "'s widest capital")
		for i, a in r.Advance do
			truthy(a > 0, px .. ": code " .. (M.FIRST + i - 1) .. " has an advance")
		end
	end
end)

test("width is the sum of the row's advances at a measured size", function()
	for px in M.Sizes do
		near(M.width("", px), 0, px .. ": no text")
		near(M.width("MOON 24", px), M.width("MOON", px) + M.width(" 24", px), px .. ": a text is its parts")
		local sum = 0
		for _, c in { "M", "o", "o", "n" } do
			sum += advance(px, c)
		end
		near(M.width("Moon", px), sum, px .. ": its own case, each character's advance")
	end
end)

test("a size without a row scales the REFERENCE row; a measured size reads its own", function()
	local half = M.REFERENCE / 2
	truthy(M.Sizes[half] == nil, "the scaled size has no row of its own")
	near(M.width("WAGYU", half), M.width("WAGYU", M.REFERENCE) * half / M.REFERENCE, "half the REFERENCE")
	local label: number = KEY.Sizes.Label
	near(M.width("A", label), advance(label, "A"), "the Label size's own row")
	truthy(
		advance(label, "A") ~= advance(M.REFERENCE, "A") * label / M.REFERENCE,
		"the Label row differs from the scaled one, so the row read is its own"
	)
end)

test("a character outside the rows counts as the row's widest capital, and nothing raises", function()
	for px, r in M.Sizes do
		near(M.width("é", px), r.Widest, px .. ": an accented letter")
		near(M.width("달빛", px), 2 * r.Widest, px .. ": two Hangul syllables")
		near(M.width("\255", px), r.Widest, px .. ": a byte that isn't UTF-8")
		near(M.width("\t", px), r.Widest, px .. ": a control character")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_font_metrics: " .. table.concat(failed, "; "))
end
