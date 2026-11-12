--!strict
-- Offline tests for the toast's icon (brief 36 panel 16): the pure module studio/player/client/MoonToastRules.luau,
-- which reads a toast's words back against Kit.Profile's formats (a MOON grant or debit takes no glyph, its coin the
-- only icon; a gift the gift glyph; other words none), on the repo's Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_toast.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line
-- per test and the totals; it exits with an error when a test fails. Every toast is made with Kit's own formats and
-- words.
local Kit = require("./kit_arg").load(...)
local AmountRules = require("../client/AmountRules")
local MoonToastRules = require("../client/MoonToastRules")

local F = Kit.Profile
local KIND = MoonToastRules.Kind
local ICON = MoonToastRules.Icon
local PATTERNS = MoonToastRules.patterns({
	PointsToast = F.PointsToast,
	DebitToast = F.DebitToast,
	GiftToast = F.GiftToast,
})
local AMOUNT = 20 -- any whole MOON amount
local NAME = "MinJi" -- a giver's display name in its own case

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

test("every grant's toast is Points and takes no glyph: its coin is the only icon", function()
	for key, word in F.ToastWords do
		local words = string.format(F.PointsToast, AMOUNT, word)
		eq(MoonToastRules.kind(words, PATTERNS), KIND.Points, key)
		eq(MoonToastRules.iconFor(words, PATTERNS), nil, key)
	end
end)

test("a rule's debit is Debit and takes no glyph: its coin is the only icon", function()
	local words = string.format(F.DebitToast, AMOUNT, F.ToastWords.Spill)
	eq(MoonToastRules.kind(words, PATTERNS), KIND.Debit, words)
	eq(MoonToastRules.iconFor(words, PATTERNS), nil, words)
end)

test("a gift is Gift and takes the gift glyph, whatever the giver's name", function()
	local plain = string.format(F.GiftToast, NAME)
	eq(MoonToastRules.kind(plain, PATTERNS), KIND.Gift, plain)
	eq(MoonToastRules.iconFor(plain, PATTERNS), ICON.Gift, plain)
	-- a name that reads as a grant's toast, and one with pattern characters, are still a gift
	local likeGrant = string.format(F.GiftToast, string.format(F.PointsToast, AMOUNT, F.ToastWords.Meal))
	eq(MoonToastRules.kind(likeGrant, PATTERNS), KIND.Gift, likeGrant)
	local odd = string.format(F.GiftToast, "%.+[x]")
	eq(MoonToastRules.kind(odd, PATTERNS), KIND.Gift, odd)
end)

test("the food loop's notices and other words take no icon", function()
	for key, words in Kit.Food.Menu.Notice do
		eq(MoonToastRules.kind(words, PATTERNS), nil, key)
		eq(MoonToastRules.iconFor(words, PATTERNS), nil, key)
	end
	eq(MoonToastRules.kind("", PATTERNS), nil, "no words")
	eq(MoonToastRules.icon(nil), nil, "no kind")
end)

test("a format matches only the whole of what it writes", function()
	local grant = string.format(F.PointsToast, AMOUNT, F.ToastWords.Meal)
	eq(MoonToastRules.kind(string.format(F.PointsToast, 0, F.ToastWords.Meal), PATTERNS), KIND.Points, "zero MOON")
	eq(MoonToastRules.kind(string.gsub(grant, tostring(AMOUNT), ""), PATTERNS), nil, "no amount")
	eq(MoonToastRules.kind(NAME .. grant, PATTERNS), nil, "words before")
	eq(MoonToastRules.kind(string.format(F.PointsToast, AMOUNT, ""), PATTERNS), nil, "no ledger word")
	eq(MoonToastRules.kind(string.format(F.GiftToast, ""), PATTERNS), nil, "no giver")
end)

test("a gift alone has a glyph, and the names are frozen", function()
	for _, kind in KIND do
		eq(MoonToastRules.icon(kind) ~= nil, kind == KIND.Gift, kind)
	end
	eq(table.isfrozen(KIND), true, "Kind")
	eq(table.isfrozen(ICON), true, "Icon")
	eq(table.isfrozen(PATTERNS), true, "patterns")
end)

-- BC-MOON-17 (the Shop board, n1 "never a button"): the toast is a 36 px glass pill with no ring, its own pill size
test("the toast's pill: PillSize Toast, 36 px", function()
	local HudNames = require("../client/HudNames")
	eq(HudNames.PillSize.Toast, "Toast", "a Toast pill size")
	eq(Kit.Display.PillToastHeight, 36, "the board's 36 px")
end)

test("a grant's and a debit's MOON is a MOON amount; its words read as the server wrote them", function()
	local formats: MoonToastRules.Formats =
		{ PointsToast = F.PointsToast, DebitToast = F.DebitToast, GiftToast = F.GiftToast }
	local grant = string.format(F.PointsToast, AMOUNT, F.ToastWords.Meal)
	local marked = MoonToastRules.amountWords(grant, formats)
	eq(AmountRules.plain(marked), grant, "the grant's words")
	local kinds = {}
	for _, p in AmountRules.pieces(marked) do
		table.insert(kinds, if p.kind == AmountRules.Kind.Word then p.text else p.kind)
	end
	eq(
		table.concat(kinds, ","),
		"Icon,IconGap,+" .. AMOUNT .. ",Space," .. F.ToastWords.Meal,
		"coin, signed figure, word"
	)
	local debit = string.format(F.DebitToast, AMOUNT, F.ToastWords.Spill)
	eq(AmountRules.plain(MoonToastRules.amountWords(debit, formats)), debit, "the debit's words")
	eq(AmountRules.has(MoonToastRules.amountWords(debit, formats)), true, "the debit's MOON is an amount")
	local gift = string.format(F.GiftToast, NAME)
	eq(MoonToastRules.amountWords(gift, formats), gift, "a gift's words as they are")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_toast: " .. table.concat(failed, ", "))
end
