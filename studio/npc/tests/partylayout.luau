-- Offline tests for the party HUD's and the DESK panel's geometry (PartyLayout): the content width inside a panel, the
-- picker's padding to its buttons' rings, the picker's equal-column grid (wrap, scroll, the scrollbar's gutter),
-- stacked rows, halves and drawn segments, the bottom card's place clear of the open MENU panel at common screen
-- sizes (the MENU panel placed by SettingsRules.panel, as MenuShell places it), the TABLE FOR N pill's rise over the
-- DESK pill, and the marker's line widths (the chevron's bars in whole px). Run from the repo root:
--     luau studio/npc/tests/partylayout.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (the HUD spec's px), not Kit's.
local PartyLayout = require("../client/PartyLayout")
local SettingsRules = require("../../player/client/SettingsRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(got: any, want: any, what: string)
	if got ~= want then
		error(string.format("%s: got %s, want %s", what, tostring(got), tostring(want)), 2)
	end
end

local function near(got: number, want: number, what: string)
	if math.abs(got - want) > 1e-6 then
		error(string.format("%s: got %s, want %s", what, tostring(got), tostring(want)), 2)
	end
end

-- the spec's panel: 420 wide with a 2 px edge line and 20 px padding; buttons 8 apart
local PANEL, RING, PAD, GAP, GUTTER = 420, 2, 20, 8, 8

test("a 420 panel holds 376 of content in a 416 frame", function()
	local inner = PartyLayout.inner(PANEL, RING, PAD)
	eq(inner, 376, "inner")
	eq(PartyLayout.frame(inner, PAD), 416, "frame")
end)

-- the picker's padding: PanelPadding to its buttons' outer edges, their rings drawn RingWidth outside their boxes
test(
	"the picker's buttons stand the spec's 22 px in from the card's outer edge, CANCEL 376 wide with its ring",
	function()
		local pad = PAD + RING
		local inner = PartyLayout.inner(PANEL, RING, pad)
		eq(inner, 372, "the content's boxes")
		eq(PartyLayout.frame(inner, pad), 416, "the frame")
		eq(PartyLayout.frame(inner, pad) + 2 * RING, PANEL, "the card with its edge line")
		eq(inner + 2 * RING, 376, "CANCEL with its ring: the spec's width")
		eq(RING + pad - RING, 343 - 321, "the card's outer edge to a button's outer edge: the spec's x")
		eq(pad - RING, PAD, "the card's frame to a button's ring: PanelPadding")
	end
)

test("three players fill one row of three 120 px buttons", function()
	local g = PartyLayout.grid(3, 3, 5, 376, GAP, GUTTER)
	eq(g.columns, 3, "columns")
	eq(g.rows, 1, "rows")
	eq(g.shownRows, 1, "shown")
	eq(g.cellWidth, 120, "cell")
	eq(g.scrolls, false, "scrolls")
end)

test("one player keeps the third's width, not the row's", function()
	local g = PartyLayout.grid(1, 3, 5, 376, GAP, GUTTER)
	eq(g.columns, 1, "columns")
	eq(g.cellWidth, 120, "cell")
end)

test("seven players wrap into three rows", function()
	local g = PartyLayout.grid(7, 3, 5, 376, GAP, GUTTER)
	eq(g.rows, 3, "rows")
	eq(g.shownRows, 3, "shown")
	eq(g.scrolls, false, "scrolls")
end)

test("past the shown rows the grid scrolls and the cells give the scrollbar its gutter", function()
	local g = PartyLayout.grid(16, 3, 5, 376, GAP, GUTTER)
	eq(g.rows, 6, "rows")
	eq(g.shownRows, 5, "shown")
	eq(g.scrolls, true, "scrolls")
	near(g.cellWidth, (376 - GUTTER - 2 * GAP) / 3, "cell")
	near(3 * g.cellWidth + 2 * GAP + GUTTER, 376, "the row and the gutter fill the content")
end)

test("no players: no rows", function()
	local g = PartyLayout.grid(0, 3, 5, 376, GAP, GUTTER)
	eq(g.rows, 0, "rows")
	eq(g.shownRows, 0, "shown")
	eq(g.columns, 0, "columns")
end)

test(
	"the picker card stacks to 168 with its edge line: the spec's 164 and its buttons' rings over and under",
	function()
		local h = PartyLayout.frame(PartyLayout.stack({ 16, 36, 36 }, 16), PAD + RING)
		eq(h + 2 * RING, 168, "picker")
		eq(h + 2 * RING - 2 * RING, 164, "less the rings: the spec's")
		eq(PartyLayout.stack({}, 16), 0, "empty stack")
	end
)

test("JOIN and NOT NOW are 184 px halves", function()
	eq(PartyLayout.halves(376, GAP), 184, "half")
end)

test("units round up to the grid", function()
	eq(PartyLayout.units(13, 4), 16, "13")
	eq(PartyLayout.units(16, 4), 16, "16")
end)

test("segments: centre, length and angle, scaled", function()
	local s = PartyLayout.segment(5, 12, 5, 19, 2)
	near(s.x, 10, "x")
	near(s.y, 31, "y")
	near(s.length, 14, "length")
	near(s.rotation, 90, "vertical")
	local d = PartyLayout.segment(1, 1, 7, 7, 1)
	near(d.rotation, 45, "down-right")
	near(d.length, math.sqrt(72), "diagonal")
	local dot = PartyLayout.segment(3, 3, 3, 3, 1)
	near(dot.length, 0, "a dot")
end)

-- the MENU panel and the edge discs (the spec's px at a 720 px reference height, the HUD scale clamped to 0.7..1.4)
local SIZES = { ReferenceHeight = 720, MinScale = 0.7, MaxScale = 1.4, ScreenMargin = 16, ButtonGap = 16 }
local BUTTON, MENU_W = 64, 440
-- screens (width, viewport height): a 720p and a 1080p desktop, a laptop, a 1440p monitor, an iPad and two landscape
-- phones (both clamped to the least scale)
local SCREENS =
	{ { 1280, 720 }, { 1366, 768 }, { 1920, 1080 }, { 2560, 1440 }, { 1024, 768 }, { 844, 390 }, { 812, 375 } }

-- the MENU panel's left edge with its ring, as MenuShell places it (SettingsRules.panel beside the column of discs)
local function menuLeft(w: number, h: number, s: number): number
	local right = SettingsRules.panel(w - SIZES.ScreenMargin * s, h / 2, BUTTON * s, 0, h, s, SIZES)
	return right - (MENU_W + RING) * s
end

test("with the MENU panel open the card stands ButtonGap clear of it at every screen size", function()
	for _, screen in SCREENS do
		local w, h = screen[1], screen[2]
		local s = SettingsRules.scale(h, SIZES)
		local gap, margin = SIZES.ButtonGap * s, SIZES.ScreenMargin * s
		local left = menuLeft(w, h, s)
		local cs = PartyLayout.cardScale(s, PANEL, left, gap, margin, SIZES.MinScale)
		local cardW = PANEL * cs
		local x = PartyLayout.cardX(w, cardW, left, gap, margin)
		local what = string.format("%dx%d", w, h)
		eq(cs <= s and cs >= SIZES.MinScale, true, what .. ": the card's scale is the HUD's or less, MinScale at least")
		eq(PartyLayout.clears(x, cardW, left, gap), true, what .. " clears")
		eq(x + cardW / 2 + gap <= left + 1e-9, true, what .. ": the card's right edge and a gap stay left of the panel")
		eq(x - cardW / 2 >= margin - 1e-9, true, what .. ": the card stays inside the screen's margin")
		eq(x <= w / 2, true, what .. ": never right of the middle")
	end
end)

test("the card keeps the HUD scale where it fits and shrinks only to the room left of the panel", function()
	-- 1366x768: room to spare; 1024x768 (an iPad): 416 px of room for the card's 420 design px
	local s = SettingsRules.scale(768, SIZES)
	local gap, margin = SIZES.ButtonGap * s, SIZES.ScreenMargin * s
	eq(PartyLayout.cardScale(s, PANEL, menuLeft(1366, 768, s), gap, margin, SIZES.MinScale), s, "1366 keeps the scale")
	local left = menuLeft(1024, 768, s)
	local cs = PartyLayout.cardScale(s, PANEL, left, gap, margin, SIZES.MinScale)
	near(cs, (left - gap - margin) / PANEL, "1024 fits the room")
	eq(cs < s, true, "1024 draws the card smaller")
	eq(PartyLayout.cardScale(s, PANEL, nil, gap, margin, SIZES.MinScale), s, "closed: the HUD scale")
	eq(PartyLayout.cardScale(s, PANEL, 100, gap, margin, SIZES.MinScale), SIZES.MinScale, "never under MinScale")
end)

test("with the MENU panel closed the card stands at the bottom centre", function()
	eq(PartyLayout.cardX(1280, PANEL, nil, 16, 16), 640, "centre")
	eq(PartyLayout.clears(640, PANEL, nil, 16), true, "nothing to clear")
end)

test("a wide screen keeps the card centred when the open panel is already clear", function()
	local w, h = 2560, 1440
	local s = SettingsRules.scale(h, SIZES)
	local left = menuLeft(w, h, s)
	eq(PartyLayout.cardX(w, PANEL * s, left, SIZES.ButtonGap * s, SIZES.ScreenMargin * s), w / 2, "centre")
end)

test("a screen too narrow for both keeps the card at the margin and says it can't clear", function()
	local x = PartyLayout.cardX(500, 294, 300, 11.2, 11.2)
	near(x, 11.2 + 147, "at the margin")
	eq(PartyLayout.clears(x, 294, 300, 11.2), false, "overlaps")
end)

test("the TABLE FOR N pill rises its pill's height and a RowGap over the DESK pill", function()
	-- the house pill: a 28 px key cap, 8 px over and under it, its 2 px ring outside; a gap of 8
	local rise = PartyLayout.promptRise(28, GAP, RING)
	eq(rise, 28 + 2 * GAP + 2 * RING + GAP, "rise")
	eq(rise - (28 + 2 * GAP + 2 * RING), GAP, "the gap between the two pills")
end)

test("the marker's lines keep their design width up close and draw at least the floor far off", function()
	near(PartyLayout.stroke(1, 2, 3), 1, "a 1 px frame at 3x draws 3 px")
	near(PartyLayout.stroke(1, 2, 1), 2, "at 1x it widens to the 2 px floor")
	near(PartyLayout.stroke(1, 2, 0.5), 4, "at 0.5x it widens to draw 2 px")
	near(PartyLayout.stroke(1, 2, 0.5) * 0.5, 2, "the floor on screen")
	near(PartyLayout.stroke(1.4, 2, 2), 1.4, "the chevron's 1.4 at 2x draws 2.8 px")
	near(PartyLayout.stroke(1, 2, 0), 1, "no size yet: the design width")
end)

test("the chevron's bars round up to whole design px and still draw at least the floor", function()
	-- the chevron's 1.4 design px at the scales that make stroke give 1.4, 4.776 and 41.74 (offsets truncate those)
	local chevron = 1.4
	for _, want in { 1.4, 4.776, 41.74 } do
		local scale = if want > chevron then RING / want else RING / chevron * 1.05
		near(PartyLayout.stroke(chevron, RING, scale), want, string.format("stroke gives %s", tostring(want)))
		local px = PartyLayout.barPx(chevron, RING, scale)
		eq(px, math.floor(px), string.format("%s: whole px", tostring(want)))
		eq(px >= want, true, string.format("%s: never thinner than the stroke", tostring(want)))
		eq(px * scale >= RING - 1e-9, true, string.format("%s: at least the floor on screen", tostring(want)))
	end
	eq(PartyLayout.barPx(chevron, RING, 0), math.ceil(chevron), "no size yet: the design width, rounded up")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
