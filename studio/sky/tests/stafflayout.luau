--!strict
-- Offline tests for the STAFF panel's dashboard geometry (the pure module studio/sky/client/StaffLayout.luau): the
-- controls' flow (wrapping, never squeezing, no label past its control's edge, an over-wide label capped and marked),
-- the column padding on every side, the category rail's rows, the panel closed and open with the pane away from the
-- discs on the right and on the left, its height from its content, one column at a time on a phone, and which
-- viewports are phones with Kit's own values (Kit.Atmosphere.Panel and Kit.Display, loaded offline through
-- studio/npc/tests/kitload.luau). The other tests' widths and values are their own. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sky/tests/stafflayout.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StaffLayout = require("../client/StaffLayout")
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../../build/Plan")

local kitSrc, stubsHostSrc = ...
assert(type(kitSrc) == "string" and type(stubsHostSrc) == "string", "pass Kit's source and the stubs' host (header)")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> unknown)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the tests' own values, in the Panel's shape
local MARGIN, GAP, DISC, PAD = 10, 6, 40, 12
local V: StaffLayout.Values = {
	RailWidth = 200,
	PaneWidth = 300,
	ColumnPadding = PAD,
	ScreenMargin = MARGIN,
	ButtonSize = DISC,
	ButtonGap = GAP,
}
local SCREEN: StaffLayout.Screen = { w = 1000, h = 500 }
local CONTENT = 300 -- a column's content height that fits SCREEN
local RIGHT: StaffLayout.Disc = { inset = MARGIN, rise = 0, size = DISC, right = true }
local LEFT: StaffLayout.Disc = { inset = MARGIN, rise = 0, size = DISC, right = false }

test("flow: controls sized from label plus padding, wrapping rather than squeezing", function()
	local padX, gap, h, contentW = 5, 4, 20, 100
	local widths = { 30, 30, 30, 10.2, 60 }
	local f = StaffLayout.flow(widths, contentW, gap, padX, h)
	eq(#f.rects, #widths, "one rect per label")
	for i, r in f.rects do
		eq(r.w, math.ceil(widths[i]) + padX * 2, "rect " .. i .. ": its label plus padding, never squeezed")
		eq(r.clipped, false, "rect " .. i .. " fits")
		eq(r.x >= 0 and r.x + r.w <= contentW, true, "rect " .. i .. " inside the column")
		eq(r.h, h, "rect " .. i .. " height")
	end
	-- 40 + 4 + 40 = 84; a third 40 would pass 100, so it wraps
	eq(f.rects[2].x, 44, "second beside the first, gap apart")
	eq(f.rects[3].x, 0, "third wraps")
	eq(f.rects[3].y, h + gap, "third on the second row")
	eq(f.rects[4].y, h + gap, "a short one stays on the row")
	eq(f.rects[5].x, 0, "a wide one wraps")
	eq(f.height, 3 * h + 2 * gap, "three rows")
	for i = 2, #f.rects do
		local a, b = f.rects[i - 1], f.rects[i]
		if a.y == b.y then
			eq(b.x >= a.x + a.w + gap, true, "rects " .. i - 1 .. " and " .. i .. " gap apart")
		end
	end
end)

test("flow: an over-wide label is capped at the column, alone on its row, and marked clipped", function()
	local f = StaffLayout.flow({ 20, 150, 20 }, 100, 4, 5, 20)
	eq(f.rects[2].w, 100, "capped at the column")
	eq(f.rects[2].x, 0, "starts its own row")
	eq(f.rects[2].clipped, true, "marked for the ellipsis")
	eq(f.rects[3].y, 2 * 24, "the next one wraps after it")
	eq(StaffLayout.flow({}, 100, 4, 5, 20).height, 0, "an empty flow has no height")
end)

test("column padding: the content inset by ColumnPadding on every side", function()
	for _, phone in { false, true } do
		for _, open in { false, true } do
			local fr = StaffLayout.frame(SCREEN, RIGHT, V, open, phone, CONTENT)
			for _, col in { fr.rail, fr.pane } do
				if col ~= nil then
					local r, c = col.rect, col.content
					eq(c.x - r.x, PAD, "left")
					eq(c.y - r.y, PAD, "top")
					eq(r.x + r.w - (c.x + c.w), PAD, "right")
					eq(r.y + r.h - (c.y + c.h), PAD, "bottom")
				end
			end
		end
	end
end)

test("the rail: header, then each group's heading and its rows, gap between", function()
	local rowH, headH, groupH, gap = 44, 36, 28, 2
	local bands = StaffLayout.rail({ { rows = 4 }, { rows = 4 }, { rows = 2 } }, rowH, headH, groupH, gap)
	eq(bands.head.y, 0, "header at the top")
	eq(bands.head.h, headH, "header height")
	eq(#bands.groups, 3, "three groups")
	eq(#bands.groups[3].rows, 2, "the last group's rows")
	local y = headH
	local function follows(b: StaffLayout.Band, h: number, what: string)
		eq(b.y, y + gap, what .. " a gap after the last")
		eq(b.h, h, what .. " height")
		y = b.y + b.h
	end
	for g, group in bands.groups do
		follows(group.head, groupH, "group " .. g .. " heading")
		for i, row in group.rows do
			follows(row, rowH, "group " .. g .. " row " .. i)
		end
	end
	eq(bands.height, y, "the rail's height ends at its last row")
	eq(bands.height, headH + 3 * (gap + groupH) + 10 * (gap + rowH), "the sum")
end)

test("desktop closed: the rail alone, beside the disc, ButtonGap from it", function()
	local fr = StaffLayout.frame(SCREEN, RIGHT, V, false, false, CONTENT)
	eq(fr.pane, nil, "no pane")
	local rail = fr.rail
	assert(rail ~= nil, "a rail")
	eq(fr.panel.w, V.RailWidth, "the rail's width")
	eq(rail.rect.x, 0, "the rail fills the panel")
	eq(fr.panel.x + fr.panel.w, SCREEN.w - MARGIN - DISC - GAP, "ButtonGap left of the disc")
	eq(fr.back, false, "no back chip")
end)

test("desktop open, discs right: the pane left of the rail, the panel grows left", function()
	local closed = StaffLayout.frame(SCREEN, RIGHT, V, false, false, CONTENT)
	local fr = StaffLayout.frame(SCREEN, RIGHT, V, true, false, CONTENT)
	local rail, pane = fr.rail, fr.pane
	assert(rail ~= nil and pane ~= nil, "both columns")
	eq(fr.panel.w, V.RailWidth + V.PaneWidth, "both widths")
	eq(fr.panel.x + fr.panel.w, closed.panel.x + closed.panel.w, "the near edge stays by the disc")
	eq(pane.rect.x, 0, "the pane on the left")
	eq(rail.rect.x, V.PaneWidth, "the rail by the disc")
	eq(fr.paneLeft, true, "pane left")
	eq(fr.panel.x >= MARGIN, true, "inside the screen's margin")
end)

test("desktop open, discs left: the pane right of the rail, the panel grows right", function()
	local closed = StaffLayout.frame(SCREEN, LEFT, V, false, false, CONTENT)
	local fr = StaffLayout.frame(SCREEN, LEFT, V, true, false, CONTENT)
	local rail, pane = fr.rail, fr.pane
	assert(rail ~= nil and pane ~= nil, "both columns")
	eq(closed.panel.x, MARGIN + DISC + GAP, "ButtonGap right of the disc")
	eq(fr.panel.x, closed.panel.x, "the near edge stays by the disc")
	eq(rail.rect.x, 0, "the rail by the disc")
	eq(pane.rect.x, V.RailWidth, "the pane on the right")
	eq(fr.paneLeft, false, "pane right")
end)

test("the height: its content's, capped by the screen's margins, centred on the disc within them", function()
	local fr = StaffLayout.frame(SCREEN, RIGHT, V, true, false, CONTENT)
	eq(fr.panel.h, CONTENT + 2 * PAD, "the content and its padding")
	eq(fr.panel.y + fr.panel.h / 2, SCREEN.h / 2, "centred on a disc at the middle")
	local rail = fr.rail
	assert(rail ~= nil, "a rail")
	eq(rail.rect.h, fr.panel.h, "the column as tall as the panel")
	local tall = StaffLayout.frame(SCREEN, RIGHT, V, true, false, 10 * SCREEN.h)
	eq(tall.panel.h, SCREEN.h - 2 * MARGIN, "never past the screen's margins")
	eq(tall.panel.y, MARGIN, "the capped panel stands ScreenMargin from the top")
	local high: StaffLayout.Disc = { inset = MARGIN, rise = SCREEN.h, size = DISC, right = true }
	local raised = StaffLayout.frame(SCREEN, high, V, true, false, CONTENT)
	eq(raised.panel.y, MARGIN, "a high disc: the panel stops at the top margin")
end)

test("phone: one column at a time, the pane with its back chip", function()
	local narrow: StaffLayout.Screen = { w = 300, h = 300 }
	local nav = StaffLayout.frame(narrow, RIGHT, V, false, true, CONTENT)
	eq(nav.pane, nil, "closed: the rail alone")
	assert(nav.rail ~= nil, "a rail")
	eq(nav.panel.w, V.RailWidth, "the rail's width")
	eq(nav.back, false, "no back chip on the rail")
	local open = StaffLayout.frame(narrow, RIGHT, V, true, true, CONTENT)
	eq(open.rail, nil, "open: the pane alone")
	local pane = open.pane
	assert(pane ~= nil, "a pane")
	eq(open.back, true, "the pane's back chip")
	eq(open.paneLeft, false, "one column has no side")
	local room = narrow.w - MARGIN - DISC - GAP - MARGIN
	eq(open.panel.w, room, "the pane capped at the room beside the disc")
	eq(open.panel.x, MARGIN, "inside the far margin")
	eq(pane.rect.w, open.panel.w, "the pane fills the panel")
end)

test("isPhone: too narrow for both columns, or too short for the whole rail", function()
	local railH = 100
	local wide = V.RailWidth + V.PaneWidth + DISC + GAP + 2 * MARGIN
	local high = railH + 2 * PAD + 2 * MARGIN
	eq(StaffLayout.isPhone({ w = wide, h = high }, 1, V, railH), false, "both fit exactly")
	eq(StaffLayout.isPhone({ w = wide - 1, h = high }, 1, V, railH), true, "a px too narrow")
	eq(StaffLayout.isPhone({ w = wide, h = high - 1 }, 1, V, railH), true, "a px too short")
	eq(StaffLayout.isPhone({ w = 2 * wide, h = 2 * high }, 2, V, railH), false, "in the GUI's units at the scale")
	eq(StaffLayout.isPhone({ w = wide, h = high }, 2, V, railH), true, "the same px at twice the scale")
end)

test("isPhone with Kit's values: 844 by 390 a phone, 1280 by 720 and 1920 by 1080 desktops", function()
	local P, D = Kit.Atmosphere.Panel, Kit.Display
	local values: StaffLayout.Values = {
		RailWidth = P.RailWidth,
		PaneWidth = P.PaneWidth,
		ColumnPadding = P.ColumnPadding,
		ScreenMargin = D.ScreenMargin,
		ButtonSize = D.ButtonSize,
		ButtonGap = D.ButtonGap,
	}
	-- the brief's rail (item 6): EVERYWHERE's four categories, VENUES' four, PEOPLE's two; its header a chip tall
	local bands = StaffLayout.rail(
		{ { rows = 4 }, { rows = 4 }, { rows = 2 } },
		P.CategoryHeight,
		D.ChipHeight,
		P.GroupHeadHeight,
		P.RailGap
	)
	local function phone(w: number, h: number): boolean
		local s = math.clamp(h / D.ReferenceHeight, D.MinScale, D.MaxScale)
		return StaffLayout.isPhone({ w = w, h = h }, s, values, bands.height)
	end
	eq(phone(844, 390), true, "844 by 390")
	eq(phone(1280, 720), false, "1280 by 720")
	eq(phone(1920, 1080), false, "1920 by 1080")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stafflayout: " .. table.concat(failed, ", "))
end
