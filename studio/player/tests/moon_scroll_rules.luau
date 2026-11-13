--!strict
-- Offline tests for the MOON panel's scroll edges: the pure module studio/player/client/MoonScrollRules.luau on Kit's
-- values. The failures they catch:
--   - a heading row at a scroll edge is partly shown (a title cut through its letters at the window's top or bottom);
--   - a tab's span across the track that isn't MoonLayout.trackWidth's arithmetic (the track's own width);
--   - a selected tab left partly out of the track's view, or under the strip's fade at an end where more lies past;
--   - a scroll that moves a tab already clear in view, or leaves the canvas;
--   - a faded end of the tab track that cuts no tab's words (its edge in the padding between words, or the next words
--     only under the fade's dense half), and a region that keeps such a view.
-- The 667 x 375 cases on the real header and STATS are in studio/player/tests/moon_tab_fit.luau. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_scroll_rules.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonParts = require("../client/MoonParts")
local MoonScrollRules = require("../client/MoonScrollRules")

local Kit = KitArg.load(...)
local D, V = Kit.Display, Kit.MoonPanel
local MODE = MoonLayout.Mode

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

-- a tab spanning left..right at scroll x lies whole in the view and clear of each fade that shows
local function clear(x: number, left: number, right: number, view: number, canvas: number): boolean
	local start, finish = MoonParts.fades(x, canvas, view)
	local from = x + (if start then V.StripFade else 0)
	local to = x + view - (if finish then V.StripFade else 0)
	return left >= from and right <= to
end

test("a heading row at a scroll edge is never partly shown", function()
	local row, view = D.ListLineHeight, 10 * D.ListLineHeight
	eq(MoonScrollRules.headingShows(0, row, 0, view), true, "whole at the window's top")
	eq(MoonScrollRules.headingShows(view - row, row, 0, view), true, "whole at the window's bottom")
	eq(MoonScrollRules.headingShows(view - row / 2, row, 0, view), false, "half past the bottom edge")
	eq(MoonScrollRules.headingShows(-row / 2, row, 0, view), false, "half past the top edge")
	eq(MoonScrollRules.headingShows(view + row, row, 0, view), false, "wholly past the bottom")
	eq(MoonScrollRules.headingShows(D.RowGap, row, D.RowGap, view), true, "a window scrolled down: at its top")
	eq(MoonScrollRules.headingShows(-1, row, 0, view), false, "a whole px past the top")
	eq(MoonScrollRules.headingShows(-0.4, row, 0, view), true, "layout rounding under half a px")
end)

test("a tab's span is the track's own arithmetic (MoonLayout.trackWidth)", function()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local texts = { 30, 60, 4, 50 }
	local h = D.TargetHeight
	local _, last = MoonScrollRules.tabSpan(texts, h, spacing, spacing.padX, #texts)
	eq(last + spacing.padding + spacing.line, MoonLayout.trackWidth(texts, h, spacing, spacing.padX), "the last's end")
	local l1, r1 = MoonScrollRules.tabSpan(texts, h, spacing, spacing.padX, 1)
	eq(l1, spacing.line + spacing.padding, "the first starts inside the line and padding")
	eq(r1 - l1, math.max(h, texts[1] + 2 * spacing.padX), "the first's width")
	local l3, r3 = MoonScrollRules.tabSpan(texts, h, spacing, spacing.padX, 3)
	eq(r3 - l3, h, "a short word's tab is never narrower than the target height")
	local l2, r2 = MoonScrollRules.tabSpan(texts, h, spacing, spacing.padX, 2)
	eq(l2, r1 + spacing.gap, "the gap between tabs")
	eq(l3, r2 + spacing.gap, "the gap between tabs")
end)

test("the selected tab lies whole in the track's view, clear of the fade where more lies past", function()
	local fade = V.StripFade
	local view, canvas = 10 * fade, 20 * fade
	-- a tab past the right end: brought in, the fade at the right still showing past it
	local left, right = 12 * fade, 13 * fade
	local x = MoonScrollRules.tabScroll(0, left, right, view, canvas, fade)
	assert(clear(x, left, right, view, canvas), "past the right end: " .. x)
	eq(x, right + fade - view, "scrolled the least")
	-- a tab past the left end
	x = MoonScrollRules.tabScroll(15 * fade, 4 * fade, 5 * fade, view, canvas, fade)
	assert(clear(x, 4 * fade, 5 * fade, view, canvas), "past the left end: " .. x)
	eq(x, 3 * fade, "scrolled the least")
	-- the next-to-last tab: the fade over its end where the plain rule stops it flush with the view's edge
	left, right = canvas - 3 * fade, canvas - 1.5 * fade
	local flush = right - view
	assert(not clear(flush, left, right, view, canvas), "flush with the edge reads clear")
	x = MoonScrollRules.tabScroll(0, left, right, view, canvas, fade)
	assert(clear(x, left, right, view, canvas), "next to last: " .. x)
	-- near the ends the scroll reaches the end, where no fade shows
	x = MoonScrollRules.tabScroll(10 * fade, 0.2 * fade, fade, view, canvas, fade)
	eq(x, 0, "near the start: at the start")
	x = MoonScrollRules.tabScroll(0, canvas - fade, canvas - 0.2 * fade, view, canvas, fade)
	eq(x, canvas - view, "near the end: at the end")
end)

test("a tab clear in view keeps the scroll; the scroll stays within the canvas", function()
	local fade = V.StripFade
	local view, canvas = 10 * fade, 20 * fade
	eq(MoonScrollRules.tabScroll(5 * fade, 7 * fade, 8 * fade, view, canvas, fade), 5 * fade, "clear: no scroll")
	eq(MoonScrollRules.tabScroll(-fade, fade, 2 * fade, view, canvas, fade), 0, "never under 0")
	eq(MoonScrollRules.tabScroll(30 * fade, fade, 2 * fade, view, canvas, fade), 0, "a stale scroll past the end")
	eq(MoonScrollRules.tabScroll(0, fade, 2 * fade, view, view / 2, fade), 0, "a canvas narrower than its view")
	local wide = MoonScrollRules.tabScroll(0, 4 * fade, 16 * fade, view, canvas, fade)
	eq(wide, 4 * fade, "a tab wider than the view shows its start")
end)

-- item 196.1 (the g2 r5 capture at 667 x 375, 99,999): a view whose end falls in the padding after a tab's words, or only
-- a few px into the next tab's words (under the fade's dense half), cues nothing; an end cutting the next words by half
-- the fade or more does, and an end with no fade needs no cut
test("a faded end cuts a tab's words by half the fade or more", function()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local fade, h = V.ScrollFade, D.TargetHeight
	local texts = { 40, 40, 40, 40, 40, 40, 40, 40 }
	-- tab i's words: centred in its span
	local function words(i: number): (number, number)
		local l, r = MoonScrollRules.tabSpan(texts, h, spacing, spacing.padX, i)
		local a = (l + r - texts[i]) / 2
		return a, a + texts[i]
	end
	local function cutAt(view: number): boolean
		return MoonScrollRules.cutsWords(0, view, texts, h, spacing, spacing.padX, fade)
	end
	local _, fourthEnd = words(4)
	local fifthAt, fifthEnd = words(5)
	local padded = fourthEnd + spacing.padX -- an end in the padding after the fourth tab's words
	eq(cutAt(padded), false, "an end in the padding after a tab's words")
	eq(cutAt(fifthAt + fade / 4), false, "an end a quarter fade into the next words")
	eq(cutAt(fifthAt + fade / 2), true, "an end half a fade into the next words")
	eq(cutAt(fifthEnd), true, "an end at the next words' end")
	eq(cutAt(MoonLayout.trackWidth(texts, h, spacing, spacing.padX)), true, "the whole track: no fade, no cut needed")
	-- a region whose end falls in the padding gets a narrower view, at which every tab finds a scroll that shows it
	-- whole and cuts as the rule says
	local view = MoonScrollRules.trackView(texts, h, spacing, spacing.padX, padded, fade)
	assert(view < padded, "the region kept a view that cuts nothing")
	for i in texts do
		local x = MoonScrollRules.trackScroll(0, texts, h, spacing, spacing.padX, i, view, fade)
		eq(
			MoonScrollRules.cutsWords(x, view, texts, h, spacing, spacing.padX, fade),
			true,
			"tab " .. i .. "'s scroll cuts"
		)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_scroll_rules: " .. table.concat(failed, "; "))
end
