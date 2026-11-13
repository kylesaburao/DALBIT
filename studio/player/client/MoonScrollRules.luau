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
--       spanning left..right whole in a view `view` wide over a canvas `canvas` wide, clear of the fade (`fade` px:
--       Kit.MoonPanel.StripFade on the slot strip, ScrollFade on the tab track) at each end where it shows
--       (MoonParts.fades: more of the track lies past that end); within 0..canvas - view; a tab wider than its clear
--       room shows its start
-- The tab track's cut (brief 61 item 196.1; the boards PhoneItem at 667 and PhoneStats: the next pill cut under the end
-- fade): wherever a fade shows, the view's edge cuts through a tab's words with at least half the fade of them inside
-- the view (CUE_SHARE: the words reach the fade's clear half), so the player sees that more tabs lie past that end; an
-- edge that falls in the padding between two tabs' words, or a word that shows only under the fade's dense half, cues
-- nothing (the g2 r5 capture at 667 x 375 with 99,999: an empty well after GOALS, EVENTS unseen). Its model is the
-- track's own: MoonLayout.trackWidth's arithmetic, each tab's words `texts` px wide centred in its span.
--   MoonScrollRules.cutsWords(x, view, texts, height, spacing, padX, fade) -> boolean   whether the view at scroll x
--       cuts as the rule says at each end where a fade shows (an end with no fade passes)
--   MoonScrollRules.trackView(texts, height, spacing, padX, view, fade) -> view   a scrolling tab track's view: `view`
--       (the region's, less its line: MoonLayout.scrollTrack) or the widest narrower one at which every tab, selected,
--       has a scroll that shows it whole and clear of the fades and cuts as the rule says (the first tab at the track's
--       start, the last at its end); `view` when the track fits it or no width does. One width whichever tab is
--       selected, so the region never moves on a tab switch
--   MoonScrollRules.trackScroll(x, texts, height, spacing, padX, index, view, fade) -> x   the tab track's scroll for
--       its selected tab `index` from scroll x: tabScroll's, or the nearest to it that keeps the tab whole and clear of
--       the fades and cuts as the rule says; tabScroll's when none does
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonScrollRules. Mirror of studio/player/client/MoonScrollRules.luau
-- in the project folder.
local MoonLayout = require("./MoonLayout")
local MoonParts = require("./MoonParts")

local MoonScrollRules = {}

-- how far a row may reach past a window's edge and still count as whole: MoonParts.fades' half px of layout rounding
local SLACK = 0.5
-- the share of a fade a cut tab's words reach into the view: half, so they stand in the fade's clear half (the boards'
-- cut pill reads as words, not as glass)
local CUE_SHARE = 0.5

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

-- each tab's words across the canvas: their start and end, centred in the tab's span (MoonScrollRules.tabSpan)
local function wordSpans(
	texts: { number },
	height: number,
	spacing: MoonLayout.TrackSpacing,
	padX: number
): ({ number }, { number })
	local from, to = table.create(#texts), table.create(#texts)
	local left = spacing.line + spacing.padding
	for i, t in texts do
		local w = math.max(height, t + 2 * padX)
		from[i] = left + (w - t) / 2
		to[i] = from[i] + t
		left += w + spacing.gap
	end
	return from, to
end

-- whether `edge` cuts a tab's words with `cue` px of them inside the view: on the view's end edge (`isEnd`) the words
-- start `cue` or more before it, on its start edge they end `cue` or more after it
local function edgeCuts(edge: number, from: { number }, to: { number }, cue: number, isEnd: boolean): boolean
	for i, a in from do
		local b = to[i]
		if isEnd and edge >= a + cue - SLACK and edge <= b + SLACK then
			return true
		elseif not isEnd and edge >= a - SLACK and edge <= b - cue + SLACK then
			return true
		end
	end
	return false
end

-- the cut rule at scroll x for a view `view` wide over a canvas `canvas` wide
local function cuts(x: number, view: number, canvas: number, from: { number }, to: { number }, cue: number): boolean
	local start, finish = MoonParts.fades(x, canvas, view)
	return (not start or edgeCuts(x, from, to, cue, false)) and (not finish or edgeCuts(x + view, from, to, cue, true))
end

function MoonScrollRules.cutsWords(
	x: number,
	view: number,
	texts: { number },
	height: number,
	spacing: MoonLayout.TrackSpacing,
	padX: number,
	fade: number
): boolean
	local from, to = wordSpans(texts, height, spacing, padX)
	return cuts(x, view, MoonLayout.trackWidth(texts, height, spacing, padX), from, to, fade * CUE_SHARE)
end

-- the track as one model: its words' spans, its canvas, the cue and the fade
type Model = {
	texts: { number },
	height: number,
	spacing: MoonLayout.TrackSpacing,
	padX: number,
	from: { number },
	to: { number },
	canvas: number,
	cue: number,
	fade: number,
}

local function modelOf(
	texts: { number },
	height: number,
	spacing: MoonLayout.TrackSpacing,
	padX: number,
	fade: number
): Model
	local from, to = wordSpans(texts, height, spacing, padX)
	return {
		texts = texts,
		height = height,
		spacing = spacing,
		padX = padX,
		from = from,
		to = to,
		canvas = MoonLayout.trackWidth(texts, height, spacing, padX),
		cue = fade * CUE_SHARE,
		fade = fade,
	}
end

-- tab `index`'s scroll in a view `view` wide from scroll x: tabScroll's, or the nearest to it that keeps the tab whole
-- and clear of the fades and cuts as the rule says, and whether one does. The scrolls that pass form spans whose ends are
-- the canvas's ends, the tab's edges against the fades, or where a word's cut starts or stops counting at either edge,
-- so the nearest passing one of those is the nearest that passes
local function scrollFor(m: Model, index: number, view: number, x: number): (number, boolean)
	local left, right = MoonScrollRules.tabSpan(m.texts, m.height, m.spacing, m.padX, index)
	local least = MoonScrollRules.tabScroll(x, left, right, view, m.canvas, m.fade)
	local most = math.max(0, m.canvas - view)
	local best, gap = least, math.huge
	local function try(at: number)
		local d = math.abs(at - least)
		if at < 0 or at > most or d >= gap then
			return
		end
		local a, b = clearRoom(at, view, m.canvas, m.fade)
		if left >= a - SLACK and right <= b + SLACK and cuts(at, view, m.canvas, m.from, m.to, m.cue) then
			best, gap = at, d
		end
	end
	try(least)
	try(0)
	try(most)
	try(left - m.fade)
	try(right + m.fade - view)
	for i, a in m.from do
		local b = m.to[i]
		try(a)
		try(b - m.cue)
		try(a + m.cue - view)
		try(b - view)
	end
	return best, gap < math.huge
end

-- whether every tab, selected, has a scroll that passes in a view `view` wide
local function everyTab(m: Model, view: number): boolean
	for i in m.texts do
		local _, ok = scrollFor(m, i, view, 0)
		if not ok then
			return false
		end
	end
	return true
end

function MoonScrollRules.trackView(
	texts: { number },
	height: number,
	spacing: MoonLayout.TrackSpacing,
	padX: number,
	view: number,
	fade: number
): number
	local m = modelOf(texts, height, spacing, padX, fade)
	if m.canvas <= view + SLACK then
		return view
	end
	-- the widths at which a tab's scroll starts or stops passing: an edge's limit at the view's end less one at its start
	-- (the canvas's ends, a tab's edges against the fades, a word's cut starting or stopping counting), widest first
	local ends: { number } = { m.canvas }
	local starts: { number } = { 0 }
	for i, a in m.from do
		local left, right = MoonScrollRules.tabSpan(texts, height, spacing, padX, i)
		table.insert(ends, a + m.cue)
		table.insert(ends, m.to[i])
		table.insert(ends, right + fade)
		table.insert(starts, a)
		table.insert(starts, m.to[i] - m.cue)
		table.insert(starts, left - fade)
	end
	local widths: { number } = { view }
	for _, e in ends do
		for _, b in starts do
			local v = e - b
			if v > 0 and v < view then
				table.insert(widths, v)
			end
		end
	end
	table.sort(widths, function(p: number, q: number): boolean
		return p > q
	end)
	for _, v in widths do
		if everyTab(m, v) then
			return v
		end
	end
	return view
end

function MoonScrollRules.trackScroll(
	x: number,
	texts: { number },
	height: number,
	spacing: MoonLayout.TrackSpacing,
	padX: number,
	index: number,
	view: number,
	fade: number
): number
	return (scrollFor(modelOf(texts, height, spacing, padX, fade), index, view, x))
end

return table.freeze(MoonScrollRules)
