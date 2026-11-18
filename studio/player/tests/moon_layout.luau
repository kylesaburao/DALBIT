--!strict
-- Offline tests for the wide MOON panel's layout (brief 61 items 107 to 113 and 136): the pure module
-- studio/player/client/MoonLayout.luau on Kit's values (Kit.Display's spacing system, Kit.MoonPanel's geometry). The
-- expected values are written by hand from the boards' note n1 ("Breakpoints": its table of screens, each with its
-- mode, p and text px) and the director's lane answer (brief 61 item 136: index 160, grid 512 to 580, so the
-- 1728 x 1117 grid is 534), not computed through MoonLayout. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_layout.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local AmountRules = require("../client/AmountRules")
local EdgeBox = require("../client/EdgeBox")
local EdgeSlot = require("../client/EdgeSlot")
local HotbarRules = require("../../services/ReplicatedStorage/DalbitFood/HotbarRules")
local HudLayout = require("../client/HudLayout")
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonNames = require("../client/MoonNames")
local MoonRules = require("../client/MoonRules")
local SettingsRules = require("../client/SettingsRules")

local Kit = KitArg.load(...)
local D, V = Kit.Display, Kit.MoonPanel
local MODE = MoonLayout.Mode

-- n1 gives p to two decimals, text px to one and widths to the whole px: each expectation holds within half its last
-- digit
local P_TOL, TEXT_TOL, PX_TOL = 0.005, 0.05, 0.5
-- the house's screen text minimum and touch target (note n1: "12 px minimum, 44 px targets"), device px
local MIN_TEXT, MIN_TARGET = 12, 44
-- the boards' panel sizes (note n1 "Size"): the full height, the narrowest and widest wide panel, the disc column
local BOARD_FULL, BOARD_MIN, BOARD_MAX, BOARD_DISCS = 630, 1100, 1168, 112

-- no safe insets but the topbar (a desktop), and the phone boards' (Kit.Display's TopbarPhone, NotchSide at each side,
-- NotchBottom at the foot)
local DESKTOP: MoonLayout.Insets = { top = V.TopbarReference, left = 0, right = 0, bottom = 0 }
local PHONE: MoonLayout.Insets =
	{ top = D.TopbarPhone, left = D.NotchSide, right = D.NotchSide, bottom = D.NotchBottom }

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

local function near(actual: number, expected: number, tol: number, what: string)
	if math.abs(actual - expected) > tol then
		error(
			string.format(
				"%s: expected %s (within %s), got %s",
				what,
				tostring(expected),
				tostring(tol),
				tostring(actual)
			),
			2
		)
	end
end

-- a wide row of n1's table: the screen, its p and text px, the panel's width (reference px) and SHOP's grid
type WideRow = { W: number, h: number, p: number, text: number, width: number, grid: number }

local function wide(row: WideRow)
	local what = string.format("%dx%d", row.W, row.h)
	eq(MoonLayout.mode(row.W, row.h, D, V), MODE.Wide, what .. " mode")
	local p = MoonLayout.panelScale(row.W, row.h, D, V)
	near(p, row.p, P_TOL, what .. " p")
	near(D.LabelTextSize * p, row.text, TEXT_TOL, what .. " text px")
	assert(D.LabelTextSize * p >= MIN_TEXT, what .. ": text under the minimum")
	local width = MoonLayout.panelWidth(row.W, row.h, D, V)
	near(width, row.width, PX_TOL, what .. " width")
	near(MoonLayout.fullHeight(row.h, V.TopbarReference, p, D, V), BOARD_FULL, PX_TOL, what .. " full height")
	near(MoonLayout.columns(width, V).grid, row.grid, PX_TOL, what .. " grid")
end

-- a compact row: the screen, its insets, its p, the disc column as placed (its left edge and gap, device px), and the
-- compact panel's device px (flush to the safe insets, ScreenMargin in where an inset is smaller, the column's gap
-- short of the discs)
type CompactRow = {
	W: number,
	h: number,
	insets: MoonLayout.Insets,
	disc: MoonLayout.DiscColumn,
	p: number,
	x: number,
	y: number,
	width: number,
	height: number,
}

local function compact(row: CompactRow)
	local what = string.format("%dx%d", row.W, row.h)
	eq(MoonLayout.mode(row.W, row.h, D, V), MODE.Compact, what .. " mode")
	near(MoonLayout.panelScale(row.W, row.h, D, V), row.p, P_TOL, what .. " p")
	local rect = MoonLayout.compact(row.h, row.insets, row.disc, D)
	near(rect.x, row.x, PX_TOL, what .. " left")
	near(rect.y, row.y, PX_TOL, what .. " top")
	near(rect.width, row.width, PX_TOL, what .. " width")
	near(rect.height, row.height, PX_TOL, what .. " height")
	assert(rect.x + rect.width + row.disc.gap <= row.disc.left, what .. ": over the disc column")
end

test("Kit's geometry: the boards' widths, full height and disc column", function()
	eq(V.PanelWidthMin, BOARD_MIN, "PanelWidthMin")
	eq(V.PanelWidthMax, BOARD_MAX, "PanelWidthMax")
	eq(V.PanelHeightFull, BOARD_FULL, "PanelHeightFull")
	eq(V.DiscColumn, BOARD_DISCS, "DiscColumn")
	eq(V.IndexWidth, 160, "IndexWidth (item 136)")
	eq(V.GridMin, 512, "GridMin (item 136)")
	eq(V.GridMax, 580, "GridMax (item 136)")
end)

test("1280 x 720: wide, p 1.00, 12 px, the widest panel", function()
	wide({ W = 1280, h = 720, p = 1.00, text = 12, width = 1168, grid = 580 })
end)

test("1280 x 800: wide, p 1.05, 12.6 px, the narrowest panel", function()
	wide({ W = 1280, h = 800, p = 1.05, text = 12.6, width = 1100, grid = 512 })
end)

test("1366 x 768: wide, p 1.07, 12.8 px, the widest panel", function()
	wide({ W = 1366, h = 768, p = 1.07, text = 12.8, width = 1168, grid = 580 })
end)

test("1440 x 900: wide, p 1.18, 14.2 px, the narrowest panel (the Wide1440 board)", function()
	wide({ W = 1440, h = 900, p = 1.18, text = 14.2, width = 1100, grid = 512 })
end)

test("1512 x 982: wide, p 1.24, 14.8 px, the narrowest panel", function()
	wide({ W = 1512, h = 982, p = 1.24, text = 14.8, width = 1100, grid = 512 })
end)

test("1728 x 1117: wide, p 1.40, 16.8 px, grid 534", function()
	wide({ W = 1728, h = 1117, p = 1.40, text = 16.8, width = 1122, grid = 534 })
end)

test("1920 x 1080: wide, p 1.40, 16.8 px, the widest panel", function()
	wide({ W = 1920, h = 1080, p = 1.40, text = 16.8, width = 1168, grid = 580 })
end)

test("1920 x 1200: wide, p 1.40, 16.8 px, the widest panel", function()
	wide({ W = 1920, h = 1200, p = 1.40, text = 16.8, width = 1168, grid = 580 })
end)

test("1280 x 600: compact, p 0.83", function()
	-- discs ButtonSize x s (53.3) ScreenMargin x s (13.3) in, ButtonGap x s apart: left at 1213.3, gap 13.3
	local disc = { left = 1280 - 13.33 - 53.33, gap = 13.33 }
	compact({ W = 1280, h = 600, insets = DESKTOP, disc = disc, p = 0.83, x = 16, y = 58, width = 1184, height = 526 })
end)

test("1024 x 768: compact, p 0.82 (the Tablet board: 912 x 694)", function()
	local disc = { left = 1024 - 16 - 64, gap = 16 } -- the board's discs
	compact({ W = 1024, h = 768, insets = DESKTOP, disc = disc, p = 0.82, x = 16, y = 58, width = 912, height = 694 })
end)

test("844 x 390: compact (the phone boards: 698 x 325)", function()
	local disc = { left = 844 - PHONE.right - 44, gap = 8 } -- the board's discs
	compact({ W = 844, h = 390, insets = PHONE, disc = disc, p = 0.70, x = 47, y = 44, width = 698, height = 325 })
end)

test("667 x 375: compact (ui-loop metric 1)", function()
	local insets: MoonLayout.Insets = { top = PHONE.top, left = 0, right = 0, bottom = 0 }
	local disc = { left = 667 - 16 - 44, gap = 8 } -- the phone boards' discs, ScreenMargin in
	compact({ W = 667, h = 375, insets = insets, disc = disc, p = 0.54, x = 16, y = 44, width = 583, height = 315 })
end)

-- the phone boards' disc: 44 px, ButtonSize at the phones' HUD scale (MinScale) rounded to the board's whole px
local BOARD_DISC = 44

-- item 186: on a phone the open MOON panel's disc stands alone (EdgeSlot.alone), flush to the safe inset at the right or
-- ScreenMargin x s in (EdgeSlot.margin), and the panel stands TargetSpacing short of it, flush to the left inset or
-- ScreenMargin in: through EdgeSlot, discColumn and compact, the panel reaches the board's width
-- (within the board's rounding of the disc, ButtonSize x s - BOARD_DISC)
test("phones: the compact panel beside its lone disc reaches the boards' widths (item 186)", function()
	local cases = {
		{ W = 844, h = 390, insets = PHONE, board = 698 }, -- the phone boards
		{ W = 667, h = 375, insets = { top = PHONE.top, left = 0, right = 0, bottom = 0 }, board = 583 }, -- metric 1
	}
	for _, case in cases do
		local what = string.format("%dx%d", case.W, case.h)
		local ins: MoonLayout.Insets = case.insets
		local s = MoonLayout.hudScale(case.h, D)
		local guiW, guiH = case.W - ins.left - ins.right, case.h - ins.top - ins.bottom
		local phone = EdgeSlot.phone(case.W, case.h, D.PhoneShortSide)
		assert(phone, what .. ": a phone")
		local column = MoonLayout.discColumn(guiW, guiH, s, 1, D, nil, ins.right, phone)
		local rect = MoonLayout.compact(case.h, ins, { left = column.left + ins.left, gap = column.gap }, D)
		local discRight = case.W - EdgeSlot.margin(ins.right, D.ScreenMargin * s)
		local left = EdgeSlot.margin(ins.left, D.ScreenMargin)
		near(column.gap, D.TargetSpacing, PX_TOL, what .. " gap")
		near(rect.width, discRight - D.ButtonSize * s - D.TargetSpacing - left, PX_TOL, what .. " width")
		local rounding = D.ButtonSize * s - BOARD_DISC
		assert(
			rect.width + rounding >= case.board - PX_TOL,
			string.format("%s: the panel %.1f px wide, short of the board's %d", what, rect.width, case.board)
		)
		print(string.format("      %s: the panel %.1f px wide, the board %d", what, rect.width, case.board))
	end
end)

test("compact sizes are device px: text and targets at the house minimum under UIScale 1", function()
	eq(D.LabelTextSize, MIN_TEXT, "LabelTextSize")
	eq(D.TargetHeight, MIN_TARGET, "TargetHeight")
end)

test("a forced mode wins over the screen's", function()
	eq(MoonLayout.mode(1280, 720, D, V, MODE.Compact), MODE.Compact, "forced compact")
	eq(MoonLayout.mode(844, 390, D, V, MODE.Wide), MODE.Wide, "forced wide")
end)

test("the lanes sum to the panel at GridMin and GridMax, and the grid stays in its range", function()
	for _, w in { V.PanelWidthMin, V.PanelWidthMax } do
		local c = MoonLayout.columns(w, V)
		eq(c.index + V.ColumnGap + c.grid + V.ColumnGap + c.pane + 2 * D.PanelPadding, w, "the lanes at " .. w)
	end
	eq(MoonLayout.columns(V.PanelWidthMin - D.Unit, V).grid, V.GridMin, "under the narrowest")
	eq(MoonLayout.columns(V.PanelWidthMax + D.Unit, V).grid, V.GridMax, "over the widest")
end)

test("a short screen cuts the full height", function()
	-- a screen 640 px tall at p 1, under the boards' topbar: (640 - 58) / 1 - 2 x 16 = 550
	near(MoonLayout.fullHeight(640, V.TopbarReference, 1, D, V), 550, PX_TOL, "640 tall at p 1")
end)

test("CONFIRM with the worst-case MOON price fits ConfirmWidth at the ITEM tier", function()
	local amount = string.format(V.SpendActionFormat, V.Confirm, MoonRules.price(V.MoonWidestPrice, V))
	local words = AmountRules.plain(amount)
	eq(words, "CONFIRM MOON 12,500", "the worst case's words")
	-- the coin's form is never wider than the words
	local estimate = function(s: string): number
		return HudLayout.estimateWidth(s, D.ChipTextSize, D.TextAdvanceEstimate)
	end
	local coin = AmountRules.layout(amount, true, estimate, AmountRules.metrics(D.ChipTextSize, D))
	assert(coin.width + 2 * D.ChipPaddingX <= V.ConfirmWidth, "the coin's form fits ConfirmWidth")
	local need = HudLayout.estimateWidth(words, D.ChipTextSize, D.TextAdvanceEstimate) + 2 * D.ChipPaddingX
	assert(need <= V.ConfirmWidth, string.format("needs %.1f, ConfirmWidth %d", need, V.ConfirmWidth))
	assert(V.ConfirmWidth - D.Unit < need, "ConfirmWidth is a step wider than the worst case needs")
	assert(V.ConfirmWidth % D.Unit == 0, "ConfirmWidth is off the grid")
end)

test("the disc column as EdgeSlot stands it: one column, two on a phone, three over its jump button", function()
	-- 1280 x 600 under a 58 topbar: a GUI 542 tall at s 600 / 720; six discs fit one column at ButtonGap
	local s = 600 / 720
	local one = MoonLayout.discColumn(1280, 542, s, 6, D)
	near(one.left, 1280 - 16 * s - 64 * s, PX_TOL, "one column's left")
	near(one.gap, 16 * s, PX_TOL, "ButtonGap")
	-- a phone's safe GUI 750 x 325 at s 0.7: seven discs don't fit at ButtonGap (5 rows), and RowGap (5.6 px) is under
	-- TargetSpacing, so two columns ButtonGap apart: 750 - 11.2 (margin) - 56 (a pitch) - 44.8 (a disc) = 638
	local two = MoonLayout.discColumn(750, 325, 0.7, 7, D)
	near(two.left, 638, PX_TOL, "two columns' left")
	near(two.gap, 11.2, PX_TOL, "ButtonGap")
	-- on touch, over the jump button's top (Roblox's small-screen rule in that GUI): eight discs in three columns
	local jump = EdgeSlot.jumpRule(750, 325, Kit.Player)
	local three = MoonLayout.discColumn(750, 325, 0.7, 8, D, jump.y)
	near(three.left, 750 - 11.2 - 2 * 56 - 44.8, PX_TOL, "three columns' left")
	-- the notch phone's safe GUI: the edge column flush to the 47 px inset, so none of the margin inside the GUI; on a
	-- phone the panel keeps TargetSpacing from it
	local notch = MoonLayout.discColumn(750, 325, 0.7, 1, D, nil, D.NotchSide, true)
	near(notch.left, 750 - 44.8, PX_TOL, "flush to the notch's inset")
	near(notch.gap, D.TargetSpacing, PX_TOL, "TargetSpacing on a phone")
	-- no inset: the same as none given
	local none = MoonLayout.discColumn(1280, 542, s, 6, D, nil, 0)
	near(none.left, one.left, PX_TOL, "a zero inset keeps the margin")
end)

test("the wide panel's origin: ScreenMargin in and under the top inset, or flush to a wider inset", function()
	local x, y = MoonLayout.wideOrigin(DESKTOP, 1, D)
	eq(x, 16, "desktop left")
	eq(y, 74, "desktop top (the Shop board's 74)")
	x, y = MoonLayout.wideOrigin({ top = 58, left = PHONE.left, right = 0, bottom = 0 }, 1.2, D)
	eq(x, PHONE.left, "a wider left inset")
	near(y, 58 + 19.2, PX_TOL, "ScreenMargin at s 1.2")
end)

test("tabSize: Full the room, Pane the room's width by its rows, Content its rows from the header's floor", function()
	local SZ = MoonLayout.Sizing
	local room = { width = 1168, height = 630 }
	local w, h = MoonLayout.tabSize(SZ.Full, { width = 300, height = 200 }, 700, room, V)
	eq(w, 1168, "Full width")
	eq(h, 630, "Full height")
	w, h = MoonLayout.tabSize(SZ.Pane, { width = 300, height = 400 }, 700, room, V)
	eq(w, 1168, "Pane width")
	eq(h, 400, "Pane height")
	w, h = MoonLayout.tabSize(SZ.Content, { width = 500, height = 900 }, 700, room, V)
	eq(w, 880, "Content at HeaderMinWidth")
	eq(h, 630, "Content cut at the full height")
	w = MoonLayout.tabSize(SZ.Content, { width = 500, height = 300 }, 940, room, V)
	eq(w, 940, "Content at a header grown by its figure")
	w, h = MoonLayout.tabSize(SZ.Content, { width = 1000, height = 281 }, 700, room, V)
	eq(w, 1000, "Content at its rows' width")
	eq(h, 281, "Content at its rows' height")
	eq(MoonLayout.tabSize(SZ.Content, { width = 1300, height = 281 }, 700, room, V), 1168, "never past the room")
end)

test("figure: grouped up to 9,999,999, in millions from 10,000,000", function()
	eq(MoonLayout.figure(1240, V), "1,240", "1,240")
	eq(MoonLayout.figure(9999999, V), "9,999,999", "the worst case grouped")
	eq(MoonLayout.figure(10000000, V), "10.0M", "the first in millions")
end)

test("toastSlot: closed ScreenMargin under the inset, open centred in the topbar strip", function()
	local x, y = MoonLayout.toastSlot(1280, { width = 200, height = 40 }, false, 58, 1, D)
	eq(x, 640, "closed: centred")
	eq(y, 16, "closed: ScreenMargin under the inset")
	x, y = MoonLayout.toastSlot(1280, { width = 200, height = 40 }, true, 58, 1, D)
	eq(x, 640, "open: centred")
	eq(y, -49, "open: centred in the 58 px strip above the GUI's origin")
	x = MoonLayout.toastSlot(300, { width = 400, height = 40 }, true, 58, 1, D)
	eq(x, 216, "a toast wider than the screen keeps ScreenMargin at its left")
end)

-- the compact header's row across, device px, estimated: MOON, RowGap, the worst-case figure at CompactFigureSize,
-- CompactHeaderGap, then the tab track (each tab's word with CompactTabPaddingX each side, TrackPadding between and
-- RingWidth plus TrackPadding inside its ends), the compact content inset each side (MoonLayout.inset)
local function compactHeader(): number
	local adv = D.TextAdvanceEstimate
	local words = HudLayout.estimateWidth(V.ButtonText, D.LabelTextSize, adv)
		+ D.RowGap
		+ HudLayout.estimateWidth(MoonLayout.figure(9999999, V), V.CompactFigureSize, adv)
	-- the boards' tabs: the food client's WRAPS tab (brief 74) and the sky car's VIP tab (brief 69 item 62) come after
	-- them, and the track scrolls to them with the edge fade, so the 698 panel holds the track of the others
	local tabs: { string } = {}
	for _, tab in string.split(V.Tabs, ",") do
		if tab ~= MoonNames.Tab.Vip and tab ~= MoonNames.Tab.Wraps then
			table.insert(tabs, tab)
		end
	end
	local track = 2 * (D.RingWidth + D.TrackPadding) + (#tabs - 1) * D.TrackPadding
	for _, tab in tabs do
		track += HudLayout.estimateWidth(V["Tab_" .. tab], D.LabelTextSize, adv) + 2 * V.CompactTabPaddingX
	end
	return 2 * MoonLayout.inset(MODE.Compact, V, D) + words + V.CompactHeaderGap + track
end

test(
	"the compact header fits the phone boards' 698 px panel with the worst-case figure (the WRAPS and VIP tabs scroll)",
	function()
		local need = compactHeader()
		print(string.format("      the compact header needs %.1f px", need))
		assert(need <= 698, string.format("the compact header needs %.1f px of 698", need))
	end
)

-- BC-MOON-14 (States N): a Full tab may size to its content for now (OWNED with nothing yet)
test("a tab's sizing now: its `now` wins while it gives one, else the registered sizing", function()
	local function contentNow(): MoonLayout.Sizing?
		return MoonLayout.Sizing.Content
	end
	local function none(): MoonLayout.Sizing?
		return nil
	end
	eq(MoonLayout.sizingNow(MoonLayout.Sizing.Full, contentNow), MoonLayout.Sizing.Content, "empty: its content")
	eq(MoonLayout.sizingNow(MoonLayout.Sizing.Full, none), MoonLayout.Sizing.Full, "with items: Full")
	eq(MoonLayout.sizingNow(MoonLayout.Sizing.Pane, nil), MoonLayout.Sizing.Pane, "no `now`")
end)

-- BC-MOON-6 (PhoneStats 246 tall, PhoneEvents 198): a compact panel sizes to a content tab, never past its room
test(
	"compact: a Content tab's panel is its content and chrome tall, never past the room; Full and Pane the room",
	function()
		local Z = MoonLayout.Sizing
		eq(MoonLayout.compactHeight(Z.Content, 150, 330, V.CompactChrome), 150 + V.CompactChrome, "STATS: its content")
		eq(MoonLayout.compactHeight(Z.Content, 900, 330, V.CompactChrome), 330, "never past the room")
		eq(MoonLayout.compactHeight(Z.Full, 150, 330, V.CompactChrome), 330, "SHOP: the room")
		eq(MoonLayout.compactHeight(Z.Pane, 150, 330, V.CompactChrome), 330, "ALBUM: the room")
	end
)

-- BC-MOON-22 (the Phone* boards and Tablet): the compact tab track's padding 2, gap 2 and a 1px line, so the track is
-- 50 tall; the wide track keeps the house's (TrackPadding, RingWidth; the Tabs board)
test("the tab track's spacing: compact padding 2, gap 2, a 1px line (50 tall); wide the house's", function()
	local BOARD_PAD, BOARD_LINE, BOARD_TRACK = 2, 1, 50
	local c = MoonLayout.trackSpacing(MODE.Compact, V, D)
	eq(c.padding, BOARD_PAD, "compact padding")
	eq(c.gap, BOARD_PAD, "compact gap")
	eq(c.line, BOARD_LINE, "compact line")
	eq(c.padX, V.CompactTabPaddingX, "compact tab padding")
	eq(HudLayout.tabsHeight(1, D.TargetHeight, c.gap, c.padding, c.line), BOARD_TRACK, "compact track height")
	local w = MoonLayout.trackSpacing(MODE.Wide, V, D)
	eq(w.padding, D.TrackPadding, "wide padding")
	eq(w.gap, D.TrackPadding, "wide gap")
	eq(w.line, D.RingWidth, "wide line")
	eq(w.padX, V.TabPaddingX, "wide tab padding")
end)

-- board-check R3-1: the compact header over the size matrix (ui-loop metric 1, the phone boards' 844 x 390 and the
-- native 1115 x 658; 844 x 390 also under Studio's phone override's insets), every disc present, touch over its jump
-- button on the phones: the balance, the tab track
-- and, while saving is off, SAVING OFF (its words, else its warn icon alone) stand inside the panel's padding, the
-- track keeping its tabs' padding and scrolling within its own region, never over the panel's edge. Widths are
-- HudLayout's estimates at the tiers' sizes.
type Screen = { W: number, h: number, insets: MoonLayout.Insets, touch: boolean }
local STUDIO_TOP: MoonLayout.Insets = { top = V.TopbarReference, left = 0, right = 0, bottom = 0 }
local MATRIX: { Screen } = {
	{ W = 667, h = 375, insets = STUDIO_TOP, touch = true },
	{ W = 844, h = 390, insets = PHONE, touch = true },
	{ W = 844, h = 390, insets = STUDIO_TOP, touch = true }, -- Studio's phone override (its own topbar, no notch)
	{ W = 1024, h = 768, insets = STUDIO_TOP, touch = false },
	{ W = 1115, h = 658, insets = STUDIO_TOP, touch = false },
	{ W = 1280, h = 600, insets = STUDIO_TOP, touch = false },
}
local ALL_DISCS = #string.split(D.EdgeButtons, ",")

-- the compact panel's rect on a screen, as MoonPanel lays it out beside the disc column of `count` present discs (every
-- disc when nil)
local function compactRect(sc: Screen, count: number?): MoonLayout.Rect
	local s = MoonLayout.hudScale(sc.h, D)
	local guiW, guiH = sc.W - sc.insets.left - sc.insets.right, sc.h - sc.insets.top - sc.insets.bottom
	local jumpTop = if sc.touch then EdgeSlot.jumpRule(guiW, guiH, Kit.Player).y else nil
	local phone = EdgeSlot.phone(sc.W, sc.h, D.PhoneShortSide)
	local n = if count ~= nil then count else ALL_DISCS
	local column = MoonLayout.discColumn(guiW, guiH, s, n, D, jumpTop, sc.insets.right, phone)
	return MoonLayout.compact(sc.h, sc.insets, { left = column.left + sc.insets.left, gap = column.gap }, D)
end

local function estimate(text: string, px: number): number
	return HudLayout.estimateWidth(text, px, D.TextAdvanceEstimate)
end

-- item 188.1: SAVING OFF has its own slot and the track's region is exactly the room it leaves, so a drawn track wider
-- than its estimate scrolls in its clip rather than reaching SAVING OFF
test("R3-1: the compact header (words, track, SAVING OFF) stays inside the panel across the size matrix", function()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local texts: { number } = {}
	for i, tab in string.split(V.Tabs, ",") do
		texts[i] = estimate(V["Tab_" .. tab], D.LabelTextSize)
	end
	-- the balance: the coin (never wider than the figure's text size), TightGap, the figure; SAVING OFF's tag
	local words = V.CompactFigureSize + D.TightGap + estimate("1,240", V.CompactFigureSize)
	local saving = {
		icon = D.LabelTextSize + 2 * D.TagPaddingX,
		words = estimate(V.SavingOff, D.LabelTextSize),
		gap = D.TightGap,
	}
	for _, sc in MATRIX do
		local room = compactRect(sc).width - 2 * MoonLayout.inset(MODE.Compact, V, D)
		for _, off in { false, true } do
			local what = string.format("%dx%d%s", sc.W, sc.h, if off then " saving off" else "")
			local fit = MoonLayout.headerFit({
				room = room,
				words = words,
				gap = V.CompactHeaderGap,
				texts = texts,
				height = D.TargetHeight,
				spacing = spacing,
				saving = if off then saving else nil,
			})
			local savingW = 0
			if fit.saving == MoonLayout.Saving.Words then
				savingW = saving.icon + saving.gap + saving.words
			end
			eq(fit.saving ~= nil, off, what .. ": SAVING OFF shown")
			local used = words
				+ V.CompactHeaderGap
				+ fit.track
				+ (if savingW > 0 then V.CompactHeaderGap + savingW else 0)
			assert(
				math.abs(used - room) < 1e-6,
				string.format("%s: the header takes %.1f of %.1f px, not the whole room", what, used, room)
			)
			local natural = MoonLayout.trackWidth(texts, D.TargetHeight, spacing, spacing.padX)
			assert(
				fit.scrolls or natural <= fit.track,
				what .. ": the track is wider than its region but doesn't scroll"
			)
			print(
				string.format(
					"      %s: room %.1f, track %.1f%s",
					what,
					room,
					fit.track,
					if fit.scrolls then " (scrolls)" else ""
				)
			)
		end
	end
end)

-- the g2 batch-E capture at 667 x 375: the tabs were squeezed (11 to 15 px text to text against the boards' 18) and
-- the scrolling track's end was a flat cut through its line (EVENTS). The tabs keep CompactTabPaddingX at any room, and a
-- scrolling track's model is the bare track inside its region's line: the region draws the line and round caps, the
-- view is the region less the line at each end
test("the compact tab track keeps its spacing in any room, scrolling bare inside its region's line", function()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local texts = { 30, 35, 44, 40, 32, 37, 42 }
	local natural = MoonLayout.trackWidth(texts, D.TargetHeight, spacing, spacing.padX)
	for _, room in { 10000, natural + 200, natural + 100, 300, 120 } do
		local fit = MoonLayout.headerFit({
			room = room,
			words = 100,
			gap = V.CompactHeaderGap,
			texts = texts,
			height = D.TargetHeight,
			spacing = spacing,
		})
		eq(fit.track, room - 100 - V.CompactHeaderGap, room .. ": the region is the room left")
		eq(fit.scrolls, natural > fit.track, room .. ": scrolls exactly when wider")
		local bare, view = MoonLayout.scrollTrack(spacing, fit.track)
		eq(bare.padX, V.CompactTabPaddingX, room .. ": the tabs keep their padding")
		eq(bare.gap, spacing.gap, room .. ": and their gap")
		eq(bare.line, 0, room .. ": bare: the region draws the line")
		eq(view, fit.track - 2 * spacing.line, room .. ": the view inside the line")
	end
	eq(2 * V.CompactTabPaddingX + V.CompactTrackPadding, 18, "the boards' 18 px text to text")
end)

-- the g2 r5 captures (STATS and GOALS at 667 x 375, the phone SHOP at 844 x 390): the body's bar drew 4 px in from the
-- ring and SHOP's 10, where every board draws its bar `right: 2px` inside the content box, 14 in from the ring at 844
-- (PhoneStats: the bar's right at 729, the ring's inner edge at 743); and the compact content box was 674 at 844 where
-- the boards' border-box gives 670. The compact content inset is CompactPadding inside the ring (the 698 panel's 670),
-- every scroller's bar stands MoonLayout.barInset in from its content box's right, inside the ring, and the body's clip
-- keeps a focus ring round a box at the content's edge (bodyEdge) inside the panel's edge
test("the compact content box and every scroller's bar stand as the boards draw them", function()
	local BOARD_PANEL, BOARD_CONTENT, BOARD_BAR_FROM_RING, BOARD_FADE = 698, 670, 14, 24
	local ring = D.RingWidth
	local inset = MoonLayout.inset(MODE.Compact, V, D)
	eq(BOARD_PANEL - 2 * inset, BOARD_CONTENT, "the 844 board's content box")
	eq(MoonLayout.inset(MODE.Wide, V, D), D.PanelPadding, "wide: PanelPadding (its ring outside the frame)")
	-- the bar's right edge from the panel's ring, for the body (content box `inset` in) and a lane scroller (its lane
	-- the content box)
	local barRight = BOARD_PANEL - inset - MoonLayout.barInset(D)
	eq((BOARD_PANEL - ring) - barRight, BOARD_BAR_FROM_RING, "the bar 14 in from the ring (PhoneStats)")
	assert(barRight - D.ScrollBarWidth >= 0, "the bar inside the panel")
	local reach = D.ButtonFocusGap + D.RingWidth
	local function clip(mode: MoonLayout.Mode)
		local pad = MoonLayout.inset(mode, V, D)
		local short, strip = MoonLayout.bodyEdge(pad, reach)
		local frameRight = BOARD_PANEL - short
		local contentRight = frameRight - strip
		eq(contentRight, BOARD_PANEL - pad, mode .. ": the content box keeps the inset")
		assert(frameRight >= contentRight + reach, mode .. ": a focus ring at the content's edge is clipped")
		local ringFrom = if mode == MODE.Compact then BOARD_PANEL - ring else BOARD_PANEL
		assert(frameRight <= ringFrom, mode .. ": the body's clip reaches the ring")
	end
	clip(MODE.Compact)
	clip(MODE.Wide)
	eq(MoonLayout.scrollFade(true, V), BOARD_FADE, "a phone's scrollers fade at the bottom (the boards' 24)")
	eq(MoonLayout.scrollFade(false, V), nil, "no bottom fade off a phone")
end)

-- board-check R3-7: with the compact MOON panel open, nothing off the rail shows over it: the touch RUN disc (Sprint: ButtonSize
-- at the HUD scale, SprintDiscGap of Roblox's small-screen jump button left of it, in a GUI over the whole screen) hides
-- while the open panel's published box meets it (EdgeBox.meets), and the tools' hotbar (one slot and every slot; the
-- panel's box and, on touch, the jump button's its obstacles: HotbarRules.obstacles) hides where HotbarRules.layout finds
-- no room clear of them (HotbarRules.visible's `covered`), never over the panel or the jump button, across the
-- size matrix with every count of present discs (the discs that come and go absent, then each present). Rects are screen
-- px.
test("R3-7: the RUN disc and the hotbar never show over the open compact MOON panel", function()
	local HOTBAR, SLOTS = Kit.Food.Tools.Hotbar, 10
	local hits: { string } = {}
	local optional = 0
	for _ in EdgeSlot.presence(D.EdgePresence) do
		optional += 1
	end
	for _, sc in MATRIX do
		for count = ALL_DISCS - optional, ALL_DISCS do
			local panel = compactRect(sc, count)
			local box: EdgeBox.Box = { x = panel.x, y = panel.y, w = panel.width, h = panel.height }
			local s = MoonLayout.hudScale(sc.h, D)
			local what = string.format("%dx%d, %d discs", sc.W, sc.h, count)
			if sc.touch then
				local jump = EdgeSlot.jumpRule(sc.W, sc.h, Kit.Player)
				local d = D.ButtonSize * s
				local right = jump.x - jump.size * Kit.Player.SprintDiscGap
				local disc: EdgeBox.Box = { x = right - d, y = jump.y + jump.size / 2 - d / 2, w = d, h = d }
				local shown = EdgeBox.clearOf(disc, box)
				if not shown then
					print(
						string.format(
							"      %s: the RUN disc (%d,%d %dx%d) meets the panel: hidden",
							what,
							disc.x,
							disc.y,
							d,
							d
						)
					)
				end
				if shown and EdgeBox.meets(disc, box) then
					table.insert(hits, what .. ": the RUN disc over the panel")
				end
			end
			local guiH = sc.h - sc.insets.top
			local scale = SettingsRules.scale(guiH, D)
			local inGui = { x = box.x, y = box.y - sc.insets.top, w = box.w, h = box.h }
			-- the jump button's box in the hotbar's GUI (on touch, Sprint publishes it)
			local jumpBox: EdgeBox.Box? = nil
			if sc.touch then
				local j = EdgeSlot.jumpRule(sc.W, sc.h, Kit.Player)
				jumpBox = { x = j.x, y = j.y - sc.insets.top, w = j.size, h = j.size }
			end
			for _, slots in { 1, SLOTS } do
				local l = HotbarRules.layout(HOTBAR, slots, sc.W, guiH, scale, HotbarRules.obstacles(inGui, jumpBox))
				local bar: EdgeBox.Box = { x = l.x * scale, y = l.y * scale, w = l.width * scale, h = l.height * scale }
				local shown = HotbarRules.visible(slots, false, false, l.covered)
				local where = string.format("%s, %d slots", what, slots)
				if l.covered then
					print(string.format("      %s: no room for the hotbar beside the panel: hidden", where))
				end
				if shown and EdgeBox.meets(bar, inGui) then
					table.insert(hits, where .. ": the hotbar over the panel")
				end
				if shown and jumpBox ~= nil and EdgeBox.meets(bar, jumpBox) then
					table.insert(hits, where .. ": the hotbar over the jump button beside the panel")
				end
			end
		end
	end
	assert(#hits == 0, table.concat(hits, "; "))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_layout: " .. table.concat(failed, "; "))
end
