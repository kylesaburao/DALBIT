--!strict
-- The MOON panel's scroll edges (README section 30; brief 61 item 185; board-check's capture run 4, "no heading cut at
-- a scroll edge, the selected tab in view at 667"): what a scroller's edges may cut. Pure Luau on plain values, no
-- Roblox API, so the offline tests drive it (studio/player/tests/moon_scroll_rules.luau, and the 667 x 375 header and
-- STATS in studio/player/tests/moon_tab_fit.luau). Sizes are px along the scroll's axis.
--   MoonScrollRules.headingShows(top, height, viewTop, viewHeight) -> boolean   a section title's row shows only while
--       it lies whole inside a scroller's window (within MoonParts.fades' half px): a row partly past either edge is
--       hidden whole, never cut through its letters (MoonHeadings applies it to every scroller holding the row)
--   MoonScrollRules.tabSpan(texts, height, spacing, padX, index) -> (left, right)   tab `index`'s span across the tab
--       track's canvas: MoonLayout.trackWidth's arithmetic (the line and padding inside the track's start, each tab its
--       words and padX each side, never narrower than `height`, the gap between tabs)
--   MoonScrollRules.tabScroll(x, left, right, view, canvas, fade) -> x   the least scroll across that shows the tab
--       spanning left..right whole in a view `view` wide over a canvas `canvas` wide, clear of the strip's fade (`fade`
--       px, Kit.MoonPanel.StripFade) at each end where it shows (MoonParts.fades: more of the track lies past that
--       end); within 0..canvas - view; a tab wider than its clear room shows its start
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonScrollRules. Mirror of studio/player/client/MoonScrollRules.luau
-- in the project folder.
local MoonLayout = require("./MoonLayout")
local MoonParts = require("./MoonParts")

local MoonScrollRules = {}

-- how far a row may reach past a window's edge and still count as whole: MoonParts.fades' half px of layout rounding
local SLACK = 0.5

function MoonScrollRules.headingShows(top: number, height: number, viewTop: number, viewHeight: number): boolean
	return top >= viewTop - SLACK and top + height <= viewTop + viewHeight + SLACK
end

function MoonScrollRules.tabSpan(
	texts: { number },
	height: number,
	spacing: MoonLayout.TrackSpacing,
	padX: number,
	index: number
): (number, number)
	local left = spacing.line + spacing.padding
	for i = 1, index - 1 do
		left += math.max(height, texts[i] + 2 * padX) + spacing.gap
	end
	return left, left + math.max(height, texts[index] + 2 * padX)
end

-- the view's clear room at scroll x: inside the fade at each end where it shows
local function clearRoom(x: number, view: number, canvas: number, fade: number): (number, number)
	local start, finish = MoonParts.fades(x, canvas, view)
	return x + (if start then fade else 0), x + view - (if finish then fade else 0)
end

function MoonScrollRules.tabScroll(
	x: number,
	left: number,
	right: number,
	view: number,
	canvas: number,
	fade: number
): number
	local most = math.max(0, canvas - view)
	local now = math.clamp(x, 0, most)
	local from, to = clearRoom(now, view, canvas, fade)
	if left >= from - SLACK and right <= to + SLACK then
		return now
	end
	local want = if left < from then left - fade else right + fade - view
	-- the tab whole at least (its start where it is wider than the view), then within the canvas
	if right - left >= view then
		want = left
	else
		want = math.max(right - view, math.min(left, want))
	end
	return math.clamp(want, 0, most)
end

return table.freeze(MoonScrollRules)
