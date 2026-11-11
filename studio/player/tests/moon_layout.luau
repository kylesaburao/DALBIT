--!strict
-- Offline tests for the wide MOON panel's layout (brief 61 items 107 to 113 and 136): the pure module
-- studio/player/client/MoonLayout.luau on Kit's values (Kit.Display's spacing system, Kit.MoonPanel's geometry). The
-- expected values are written by hand from the boards' note n1 ("Breakpoints": its table of screens, each with its
-- mode, p and text px) and the director's lane answer (brief 61 item 136: index 160, grid 512 to 580, so the
-- 1728 x 1117 grid is 534), not computed through MoonLayout. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_layout.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudLayout = require("../client/HudLayout")
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonRules = require("../client/MoonRules")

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

-- no safe insets but the topbar (a desktop), and the phone boards' (the topbar's 44, 47 at each side, 21 at the foot)
local DESKTOP: MoonLayout.Insets = { top = V.TopbarReference, left = 0, right = 0, bottom = 0 }
local PHONE: MoonLayout.Insets = { top = 44, left = 47, right = 47, bottom = 21 }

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
	local disc = { left = 844 - 47 - 44, gap = 8 } -- the board's discs
	compact({ W = 844, h = 390, insets = PHONE, disc = disc, p = 0.70, x = 47, y = 44, width = 698, height = 325 })
end)

test("667 x 375: compact (ui-loop metric 1)", function()
	local insets: MoonLayout.Insets = { top = PHONE.top, left = 0, right = 0, bottom = 0 }
	local disc = { left = 667 - 16 - 44, gap = 8 } -- the phone boards' discs, ScreenMargin in
	compact({ W = 667, h = 375, insets = insets, disc = disc, p = 0.54, x = 16, y = 44, width = 583, height = 315 })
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
	local words = string.format(V.SpendActionFormat, V.Confirm, MoonRules.price(V.MoonWidestPrice, V))
	eq(words, "CONFIRM MOON 12,500", "the worst case's words")
	local need = HudLayout.estimateWidth(words, D.ChipTextSize, D.TextAdvanceEstimate) + 2 * D.ChipPaddingX
	assert(need <= V.ConfirmWidth, string.format("needs %.1f, ConfirmWidth %d", need, V.ConfirmWidth))
	assert(V.ConfirmWidth - D.Unit < need, "ConfirmWidth is a step wider than the worst case needs")
	assert(V.ConfirmWidth % D.Unit == 0, "ConfirmWidth is off the grid")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_layout: " .. table.concat(failed, "; "))
end
