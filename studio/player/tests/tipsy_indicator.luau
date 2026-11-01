--!strict
-- Offline tests for the tipsy indicator's geometry and states (studio/player/client/TipsyIndicatorRules.luau; brief 37
-- answers 116, 117, 120 to 123 and 127 to 129). The sizes are the answers' own figures (an 18 px glyph, 4 px dots, four
-- levels) and the HUD spec's (a 1.6 icon line on a 24 grid, a 1 px hairline, a 4 px unit), so the literals here are
-- worked examples, not the game's values (those are Kit's, read by the indicator). Run from the repo root:
--     luau studio/player/tests/tipsy_indicator.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../client/TipsyIndicatorRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ...unknown)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the worked example: an 18 px glass on the 24 grid, a 4 px unit for every gap, four 4 px dots
local GLYPH, GRID, ICON_STROKE, HAIRLINE, UNIT, DOT, DOTS = 18, 24, 1.6, 1, 4, 4, 4
local STROKE = Rules.stroke(ICON_STROKE, HAIRLINE, GLYPH, GRID)
local SIZES: Rules.Sizes =
	{ glyph = GLYPH, gap = UNIT, stroke = STROKE, dot = DOT, dotGap = UNIT, dotsGap = UNIT, dots = DOTS }
local SEGMENTS = 48

test("stroke: the glyph's own line at its size, never under a hairline", function()
	near(STROKE, ICON_STROKE * GLYPH / GRID, "18 px glass")
	near(Rules.stroke(ICON_STROKE, HAIRLINE, 6, GRID), HAIRLINE, "a tiny glyph keeps a hairline")
end)

test("layout: the ring clears the glyph's box by the gap", function()
	local l = Rules.layout(SIZES)
	near(l.radius - STROKE / 2, GLYPH / 2 + UNIT, "inner edge of the ring")
	-- the glyph's box corner sits inside the ring's inner edge too: no stroke of the glass touches the ring
	assert(math.sqrt(2) * GLYPH / 2 < l.radius - STROKE / 2, "the glyph box's corners inside the ring's inner edge")
end)

test("layout: the box holds the ring and the dot row, both centred", function()
	local l = Rules.layout(SIZES)
	local ringOuter = 2 * l.radius + STROKE
	local row = DOTS * DOT + (DOTS - 1) * UNIT
	near(l.width, math.max(ringOuter, row), "width")
	near(l.centreX, l.width / 2, "ring centred across")
	near(l.centreY, ringOuter / 2, "ring at the top")
	near(l.height, ringOuter + UNIT + DOT, "height")
	near(l.dotsY, ringOuter + UNIT + DOT / 2, "dot row under the ring")
	eq(#l.dotX, DOTS, "a dot per level")
	near((l.dotX[1] + l.dotX[DOTS]) / 2, l.centreX, "dot row centred on the ring")
	for i = 2, DOTS do
		near(l.dotX[i] - l.dotX[i - 1], DOT + UNIT, "dot pitch " .. i)
	end
	assert(l.dotX[1] - DOT / 2 >= 0 and l.dotX[DOTS] + DOT / 2 <= l.width, "dots inside the box")
end)

test("segment: the first bar starts at the top, bars run clockwise and round the whole ring", function()
	local l = Rules.layout(SIZES)
	local x1, y1 = Rules.segment(1, SEGMENTS, l.radius, STROKE)
	assert(x1 > 0 and y1 < 0, "bar 1 just right of the top")
	local xq, yq = Rules.segment(SEGMENTS / 4, SEGMENTS, l.radius, STROKE)
	assert(xq > 0 and yq < 0 and math.abs(yq) < xq, "the quarter's last bar near three o'clock, still above")
	local xl, yl = Rules.segment(SEGMENTS, SEGMENTS, l.radius, STROKE)
	assert(xl < 0 and yl < 0, "the last bar just left of the top")
	for i = 1, SEGMENTS do
		local x, y, length, rotation = Rules.segment(i, SEGMENTS, l.radius, STROKE)
		local half = math.pi / SEGMENTS
		near(math.sqrt(x * x + y * y), l.radius * math.cos(half), "bar " .. i .. " on the chord")
		near(length, 2 * l.radius * math.sin(half) + STROKE, "bar " .. i .. "'s length overlaps its neighbours")
		near(rotation, math.deg((2 * i - 1) * half), "bar " .. i .. " along the ring")
	end
end)

test("bottom: the margin at the HUD scale on a desktop, a margin above the thumbstick on touch", function()
	local margin, scale, clear, fallback = 16, 1.25, 150, 128
	near(Rules.bottom(margin, scale, false, clear, fallback), margin * scale, "desktop ignores the thumbstick")
	near(Rules.bottom(margin, scale, true, clear, fallback), clear + margin * scale, "touch: above the measured stick")
	near(Rules.bottom(margin, scale, true, nil, fallback), fallback + margin * scale, "touch: above the fallback")
	near(Rules.bottom(margin, scale, true, -40, fallback), margin * scale, "never under the margin")
end)

test("lit: empty at 0, full at 1, any amount shows a bar", function()
	eq(Rules.lit(0, SEGMENTS), 0, "sober")
	eq(Rules.lit(-1, SEGMENTS), 0, "below 0")
	eq(Rules.lit(1e-6, SEGMENTS), 1, "a sip shows")
	eq(Rules.lit(0.5, SEGMENTS), SEGMENTS / 2, "half")
	eq(Rules.lit(1, SEGMENTS), SEGMENTS, "full")
	eq(Rules.lit(2, SEGMENTS), SEGMENTS, "held at full")
end)

test("dotLit: one dot per whole level", function()
	for level = 0, DOTS do
		for i = 1, DOTS do
			eq(Rules.dotLit(i, level), i <= level, "dot " .. i .. " at level " .. level)
		end
	end
end)

test("brighten: on a dot lit or gone out, never under reduce motion", function()
	eq(Rules.brighten(0, 1, false), true, "first dot lights")
	eq(Rules.brighten(2, 1, false), true, "a dot goes out")
	eq(Rules.brighten(1, 0, false), true, "the last dot goes out")
	eq(Rules.brighten(2, 2, false), false, "no change")
	eq(Rules.brighten(0, 1, true), false, "reduce motion")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tipsy_indicator: " .. #failed .. " failed")
end
