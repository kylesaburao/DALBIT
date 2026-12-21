--!strict
-- Offline tests for the house text tiers' strength and step-down rules (brief 61 items 179 and 186.3; components.md
-- section 1.2 and 2 "Text"):
-- the pure module studio/player/client/HudTypeRules.luau on Kit.Display's seven tiers (TextTiers, Tier<Name>Size and
-- Tier<Name>Role, as HudLook.tier reads them). It fails when a strength changes a tier's size, when Rest or Dim lands on
-- the wrong text role, when Full doesn't keep the tier's own look, when an unknown strength passes silently, or when
-- MoonType's strengths stop matching the house rule they delegate to, or when a text that fits its tier steps down, one
-- that doesn't fails to step down one tier (Title to Value, Value to Heading; widths HudFontMetrics') or steps past it,
-- or when a text still too wide one tier down isn't cut to whole words before HudTypeRules.Ellipsis that fit its width
-- (a single over-long word to whole characters), or a text that fits is changed.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_type.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudFontMetrics = require("../client/HudFontMetrics")
local HudNames = require("../client/HudNames")
local HudTypeRules = require("../client/HudTypeRules")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")
local MoonType = require("../client/MoonType")

local Kit = KitArg.load(...)
local D = Kit.Display
local Strength, TextRole = HudNames.Strength, HudNames.TextRole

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

-- each tier's full look from Kit.Display, as HudLook.tier reads it
local function full(tier: string): HudTypes.TierLook
	return { size = D["Tier" .. tier .. "Size"], role = D["Tier" .. tier .. "Role"] }
end

local function tiers(): { string }
	return string.split(D.TextTiers, ",")
end

test("both screen densities fit at the displayed tier and keep usable controls", function()
	local t = HudNames.Tier
	for _, prefix in { "Screen", "ScreenCompact" } do
		local size = HudTypeRules.screenSizes({
			Title = D[prefix .. "Title"],
			Feature = D[prefix .. "Feature"],
			Name = D[prefix .. "Name"],
			Figure = D[prefix .. "Figure"],
			Action = D[prefix .. "Action"],
			Support = D[prefix .. "Support"],
			Meta = D[prefix .. "Meta"],
		})
		assert(
			size(t.Title) > size(t.Figure) and size(t.Figure) > size(t.Value) and size(t.Value) >= size(t.Heading),
			prefix .. " title and value hierarchy"
		)
		assert(
			size(t.Heading) > size(t.Action) and size(t.Action) > size(t.Control) and size(t.Control) > size(t.Meta),
			prefix .. " action and support hierarchy"
		)
		assert(
			size(t.Meta) >= D.LabelTextSize and D[prefix .. "Disc"] >= D.TargetHeight,
			prefix .. " text and disc floors"
		)
		assert(
			D[prefix .. "Prompt"] >= D.TargetHeight and D.ScreenGap >= D.TargetSpacing,
			prefix .. " prompt and gap floors"
		)
		local words = "SETTINGS"
		local width = HudTypeRules.box(words, D[prefix .. "Figure"], HudFontMetrics.width)
		local tier, fitted = HudTypeRules.fit(t.Title, words, width, HudFontMetrics.width, size)
		eq(tier, t.Value, prefix .. " title steps down to figure size")
		eq(fitted, words, prefix .. " measured and displayed value agree")
	end
	eq(D.ScreenReduceMotion, Kit.House.ReduceMotion, "motion setting")
	eq(D.ScreenGlassTransparency, D.GlassTransparencyDay, "daylight backing")
end)

test("Full (and no strength) keeps each of the seven tiers' own size and role", function()
	eq(#tiers(), 7, "Kit.Display.TextTiers")
	for _, tier in tiers() do
		local f = full(tier)
		for _, l in { HudTypeRules.look(f), HudTypeRules.look(f, Strength.Full) } do
			eq(l.size, f.size, tier .. " size")
			eq(l.role, f.role, tier .. " role")
		end
	end
end)

test("Rest is the tier's size in Secondary and Dim its size in Disabled, on every tier", function()
	for _, tier in tiers() do
		local f = full(tier)
		local rest, dim = HudTypeRules.look(f, Strength.Rest), HudTypeRules.look(f, Strength.Dim)
		eq(rest.size, f.size, tier .. " at Rest keeps its size")
		eq(rest.role, TextRole.Secondary, tier .. " at Rest")
		eq(dim.size, f.size, tier .. " at Dim keeps its size")
		eq(dim.role, TextRole.Disabled, tier .. " at Dim")
	end
end)

test("an unknown strength raises", function()
	local loud: any = "Loud" -- no strength of HudNames'
	local ok = pcall(function()
		HudTypeRules.look(full(HudNames.Tier.Value), loud)
	end)
	eq(ok, false, "an unknown strength")
end)

test("MoonType's strengths are the house rule's", function()
	local moonTiers: { MoonType.Tier } = { MoonType.Tier.Figure, MoonType.Tier.Item, MoonType.Tier.Tag }
	for _, tier: MoonType.Tier in moonTiers do
		local f = MoonType.look(tier)
		local strengths: { HudNames.Strength } = { Strength.Rest, Strength.Dim }
		for _, s: HudNames.Strength in strengths do
			local m, h = MoonType.look(tier, s), HudTypeRules.look(f, s)
			eq(m.size, h.size, tier .. " " .. s .. " size")
			eq(m.role, h.role, tier .. " " .. s .. " role")
		end
	end
end)

-- a tier's text size, Kit.Display's <Size>TextSize
local function tierPx(tier: HudNames.Tier): number
	return D[full(tier).size .. "TextSize"]
end

test("fit: a text that fits keeps its tier; one that doesn't steps down one tier, never two", function()
	local T = HudNames.Tier
	local words = "CELADON MAKGEOLLI BOWL"
	local atTitle = HudTypeRules.box(words, tierPx(T.Title), HudFontMetrics.width)
	local atValue = HudTypeRules.box(words, tierPx(T.Value), HudFontMetrics.width)
	local fit = function(tier: HudNames.Tier, width: number): HudNames.Tier
		return (HudTypeRules.fit(tier, words, width, HudFontMetrics.width, tierPx))
	end
	eq(fit(T.Title, atTitle), T.Title, "fits at Title")
	eq(fit(T.Title, atTitle - 1), T.Value, "steps down to Value")
	eq(fit(T.Title, atValue - 1), T.Value, "still Value: cut at its end, never two steps")
	eq(fit(T.Value, atValue - 1), T.Heading, "Value steps down to Heading")
	eq(fit(T.Heading, 1), T.Heading, "Heading has no step down")
	eq(fit(T.Meta, 1), T.Meta, "nor Meta")
	eq(HudTypeRules.stepDown(T.Title), T.Value, "Title's step")
	eq(HudTypeRules.stepDown(T.Value), T.Heading, "Value's step")
	eq(HudTypeRules.stepDown(T.Meta), nil, "Meta's none")
end)

-- the words HudTypeRules.fit shows `words` as from `tier` in `width`, with the tier's px, checked to fit their width
local function fitted(tier: HudNames.Tier, words: string, width: number): (HudNames.Tier, string, number)
	local shown: HudNames.Tier, out = HudTypeRules.fit(tier, words, width, HudFontMetrics.width, tierPx)
	local px = tierPx(shown)
	local box = HudTypeRules.box(out, px, HudFontMetrics.width)
	if box > width then
		error(string.format("%q at %s is %d px in %d px", out, shown, box, width), 2)
	end
	return shown, out, px
end

test("fit: a fitting text is untouched, its words and its tier", function()
	local T = HudNames.Tier
	local words = "HALL DECKS"
	local tier, out = fitted(T.Value, words, HudTypeRules.box(words, tierPx(T.Value), HudFontMetrics.width))
	eq(tier, T.Value, "its tier")
	eq(out, words, "its words")
end)

test("fit: a long text steps down, then is cut at a word boundary before the ellipsis and fits", function()
	local T = HudNames.Tier
	local E = HudTypeRules.Ellipsis
	local words = "TERRACE AFTER DARK (SOULFUL MIX) EXTENDED"
	local headingPx = tierPx(T.Heading)
	-- room for the first three words and the ellipsis at HEADING, never the fourth
	local three = HudTypeRules.box("TERRACE AFTER DARK" .. E, headingPx, HudFontMetrics.width)
	local four = HudTypeRules.box("TERRACE AFTER DARK (SOULFUL" .. E, headingPx, HudFontMetrics.width)
	assert(four > three, "the fourth word is wider than nothing")
	local tier, out = fitted(T.Value, words, three)
	eq(tier, T.Heading, "stepped down one tier first")
	eq(out, "TERRACE AFTER DARK" .. E, "cut after its third whole word")
	local _, between = fitted(T.Value, words, four - 1)
	eq(between, "TERRACE AFTER DARK" .. E, "a part of a word is never kept")
	local _, more = fitted(T.Value, words, four)
	eq(more, "TERRACE AFTER DARK (SOULFUL" .. E, "the next whole word once it fits")
end)

test(
	"fit: a first word too wide for its width is cut to whole characters; no room for the ellipsis shows nothing",
	function()
		local T = HudNames.Tier
		local E = HudTypeRules.Ellipsis
		local px = tierPx(T.Heading)
		local width = HudTypeRules.box("MAKG" .. E, px, HudFontMetrics.width)
		local tier, out = fitted(T.Heading, "MAKGEOLLI BOWL", width)
		eq(tier, T.Heading, "Heading stays")
		eq(out, "MAKG" .. E, "the first word's longest start that fits")
		local _, none = fitted(T.Heading, "MAKGEOLLI", HudTypeRules.box(E, px, HudFontMetrics.width) - 1)
		eq(none, "", "not even the ellipsis fits")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_type: " .. table.concat(failed, "; "))
end
