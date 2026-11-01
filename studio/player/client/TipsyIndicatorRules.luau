--!strict
-- The tipsy indicator's geometry and states (brief 37 answers 116, 117, 120 to 123 and 127 to 129): pure, no Roblox
-- API, every value passed in (px at Kit.Display.ReferenceHeight, read by the caller from Kit.Display and
-- Kit.Food.Tipsy.Indicator). ReplicatedStorage.DalbitPlayer.TipsyIndicator draws from it, and the offline tests drive
-- it (studio/player/tests/tipsy_indicator.luau).
-- API:
--   TipsyIndicatorRules.stroke(iconStroke, hairline, glyph, grid) -> px: the ring's line, the glyph's own stroke at its
--     size (an icon's line on its grid scaled to the glyph's px, never under a hairline), so ring and glass match.
--   TipsyIndicatorRules.layout(sizes) -> Layout: the indicator's box (its width and height), the ring's centre and
--     radius (to the middle of its line) and each level dot's centre, px from the box's top left. The glass sits on the
--     ring's centre; the dots stand in one row under the ring, centred on it.
--   TipsyIndicatorRules.bottom(margin, scale, touch, clear?, touchClear) -> screen px from the screen's bottom to the
--     indicator's bottom: margin at the HUD scale on a desktop; on a touch screen margin above the thumbstick's top
--     (clear, screen px above the bottom; touchClear when the thumbstick isn't there to measure), never under margin.
--   TipsyIndicatorRules.segment(i, n, radius, stroke) -> (x, y, length, rotation): the i-th of the ring's n bars from
--     the top, clockwise: its centre px from the ring's centre, its length (the chord plus one stroke, so round ends
--     overlap into one line) and its rotation in degrees.
--   TipsyIndicatorRules.lit(amount, n) -> the bars a meter amount (0..1) shows, 0..n: any amount above 0 shows one.
--   TipsyIndicatorRules.dotLit(i, level) -> whether level dot i is lit (one per whole level reached).
--   TipsyIndicatorRules.brighten(old, new, reduceMotion) -> whether a change of level brightens the indicator: a dot
--     lit or gone out, never under reduce motion.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyIndicatorRules. Mirror of
-- studio/player/client/TipsyIndicatorRules.luau in the project folder.
local TipsyIndicatorRules = {}

-- the sizes a layout is worked out from, px at ReferenceHeight
export type Sizes = {
	glyph: number, -- the glass's box (Kit.Display.IconSmall)
	gap: number, -- from the glyph's box to the ring's line (Indicator.RingGap)
	stroke: number, -- the ring's line (TipsyIndicatorRules.stroke)
	dot: number, -- a level dot's diameter (Indicator.Dot)
	dotGap: number, -- between two dots (Indicator.DotGap)
	dotsGap: number, -- from the ring's outer edge to the dots (Indicator.DotsGap)
	dots: number, -- the dot count: one per level (#Kit.Food.Tipsy.Steps)
}

-- a layout, px from the box's top left
export type Layout = {
	width: number,
	height: number,
	centreX: number,
	centreY: number,
	radius: number,
	dotsY: number,
	dotX: { number },
}

function TipsyIndicatorRules.stroke(iconStroke: number, hairline: number, glyph: number, grid: number): number
	return math.max(hairline, iconStroke * glyph / grid)
end

function TipsyIndicatorRules.layout(s: Sizes): Layout
	local radius = s.glyph / 2 + s.gap + s.stroke / 2
	local ringOuter = 2 * radius + s.stroke
	local row = s.dots * s.dot + math.max(0, s.dots - 1) * s.dotGap
	local width = math.max(ringOuter, row)
	local centreX = width / 2
	local centreY = ringOuter / 2
	local dotX = table.create(s.dots)
	local first = centreX - row / 2 + s.dot / 2
	for i = 1, s.dots do
		dotX[i] = first + (i - 1) * (s.dot + s.dotGap)
	end
	return {
		width = width,
		height = ringOuter + s.dotsGap + s.dot,
		centreX = centreX,
		centreY = centreY,
		radius = radius,
		dotsY = ringOuter + s.dotsGap + s.dot / 2,
		dotX = dotX,
	}
end

function TipsyIndicatorRules.bottom(
	margin: number,
	scale: number,
	touch: boolean,
	clear: number?,
	touchClear: number
): number
	local m = margin * scale
	if not touch then
		return m
	end
	return math.max(m, (if clear ~= nil then clear else touchClear) + m)
end

function TipsyIndicatorRules.segment(
	i: number,
	n: number,
	radius: number,
	stroke: number
): (number, number, number, number)
	local half = math.pi / n
	-- the bar's middle angle, clockwise from the top (screen y grows downward)
	local mid = (2 * i - 1) * half
	local reach = radius * math.cos(half)
	local x, y = reach * math.sin(mid), -reach * math.cos(mid)
	return x, y, 2 * radius * math.sin(half) + stroke, math.deg(mid)
end

function TipsyIndicatorRules.lit(amount: number, n: number): number
	if amount <= 0 then
		return 0
	end
	return math.clamp(math.ceil(amount * n), 1, n)
end

function TipsyIndicatorRules.dotLit(i: number, level: number): boolean
	return i <= level
end

function TipsyIndicatorRules.brighten(old: number, new: number, reduceMotion: boolean): boolean
	return old ~= new and not reduceMotion
end

return table.freeze(TipsyIndicatorRules)
