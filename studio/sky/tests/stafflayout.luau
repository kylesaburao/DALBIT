--!strict
-- Offline tests for the STAFF panel's dashboard geometry (the pure module studio/sky/client/StaffLayout.luau): the
-- controls' flow (wrapping, never squeezing, no label past its control's edge, an over-wide label capped and marked),
-- the column padding on every side, a scrolling column's view, fade and canvas, a chosen row scrolled clear, the category rail's rows, the panel closed and open with the pane away from the
-- discs on the right and on the left, its height from its content, one column at a time on a phone, phone mode
-- (touch-first, or the footprint), and which viewports are phones (by width alone, against the side-by-side
-- footprint, printed in its test's line) with Kit's own values (Kit.Atmosphere.Panel and Kit.Display, loaded offline
-- through studio/npc/tests/kitload.luau) and the disc's slot from EdgeSlot. The other tests' widths and values are their
-- own. The phone-open test checks one board size as a sample. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sky/tests/stafflayout.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StaffLayout = require("../client/StaffLayout")
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../../build/Plan")
local EdgeSlot = require("../../player/client/EdgeSlot")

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
local MARGIN, GAP, DISC, PAD, RING = 10, 6, 40, 12, 2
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

test(
	"scroll: a fitting column shows whole; a taller one stops ColumnPadding above its foot, the fade on the view",
	function()
		local FADE = 20 -- the tests' own fade height
		local fits = StaffLayout.scroll(CONTENT + 2 * PAD, CONTENT, PAD, FADE)
		eq(fits.scrolls, false, "content and padding fit: no scroll, no fade")
		eq(fits.viewH, CONTENT + 2 * PAD, "the view is the whole column")
		eq(fits.canvasH, fits.viewH, "the canvas fits the view")
		eq(fits.padBottom, PAD, "ColumnPadding under the content")
		local columnH = CONTENT + 2 * PAD - 1
		local tall = StaffLayout.scroll(columnH, CONTENT, PAD, FADE)
		eq(tall.scrolls, true, "a px too tall: it scrolls, the fade shown")
		eq(tall.viewH, columnH - PAD, "the view stops ColumnPadding above the column's foot")
		eq(tall.padBottom, FADE, "the fade's height under the content")
		eq(tall.canvasH, PAD + CONTENT + FADE, "the canvas: padding over, the content, the fade's room under")
		local endOffset = tall.canvasH - tall.viewH -- scrolled to the end
		eq(PAD + CONTENT - endOffset, tall.viewH - FADE, "scrolled to the end, the last line stands clear of the fade")
	end
)

test("reveal: a selected row under the foot's fade or above the view scrolls whole into the clear", function()
	-- the failure it catches: the lit last row left behind the fade (or cut at the top) when it is chosen
	local FADE, ROW = 20, 44
	local view = StaffLayout.scroll(CONTENT, 2 * CONTENT, PAD, FADE)
	local low: StaffLayout.Band = { y = 2 * CONTENT - 2 * ROW, h = ROW } -- a low row, under the fade at the top
	local y = StaffLayout.reveal(view, 0, low, PAD, RING)
	eq(PAD + low.y + low.h + RING - y, view.viewH - FADE, "its ring's foot at the fade's top")
	local high: StaffLayout.Band = { y = 0, h = ROW } -- the first row, above the view once scrolled down
	eq(StaffLayout.reveal(view, y, high, PAD, RING), PAD - RING, "its ring's top at the view's top")
	eq(StaffLayout.reveal(view, PAD - RING, high, PAD, RING), PAD - RING, "a row in the clear: no move")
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

test("isPhone: by width alone, against the side-by-side footprint", function()
	local wide = MARGIN + DISC + GAP + V.RailWidth + V.PaneWidth + RING + MARGIN
	eq(StaffLayout.footprint(RIGHT, V, RING), wide, "the footprint")
	local fr = StaffLayout.frame({ w = wide, h = 1 }, RIGHT, V, true, false, CONTENT)
	eq(fr.panel.x - RING, MARGIN, "frame's open panel and its edge line end ScreenMargin from the far edge")
	eq(StaffLayout.isPhone({ w = wide, h = 1 }, RIGHT, V, RING), false, "both fit exactly in screen px, however short")
	eq(StaffLayout.isPhone({ w = wide - 1, h = 10 * wide }, RIGHT, V, RING), true, "a px too narrow, however tall")
end)

test("phone: a touch-first device, or a footprint that doesn't fit", function()
	local wide = StaffLayout.footprint(RIGHT, V, RING)
	eq(StaffLayout.phone(true, { w = 10 * wide, h = wide }, RIGHT, V, RING), true, "touch-first on a wide screen")
	eq(StaffLayout.phone(false, { w = wide, h = 1 }, RIGHT, V, RING), false, "not touch-first, the footprint fits")
	eq(StaffLayout.phone(false, { w = wide - 1, h = 1 }, RIGHT, V, RING), true, "not touch-first, a px too narrow")
end)

do
	local P, D = Kit.Atmosphere.Panel, Kit.Display
	local values: StaffLayout.Values = {
		RailWidth = P.RailWidth,
		PaneWidth = P.PaneWidth,
		ColumnPadding = P.ColumnPadding,
		ScreenMargin = D.ScreenMargin,
		ButtonSize = D.ButtonSize,
		ButtonGap = D.ButtonGap,
	}
	local spacing = {
		ScreenMargin = D.ScreenMargin,
		ButtonSize = D.ButtonSize,
		ButtonGap = D.ButtonGap,
		RowGap = D.RowGap,
		TargetSpacing = D.TargetSpacing,
	}
	local shown: { [string]: boolean } = {} -- every disc present
	local function disc(h: number): StaffLayout.Disc
		local slot = EdgeSlot.place(D.EdgeButtons, P.EdgeName, shown, h, 1, spacing)
		assert(slot ~= nil, "the STAFF disc has a slot")
		return { inset = slot.inset, rise = slot.rise, size = slot.size, right = true }
	end
	local at = disc(1080)
	local width = StaffLayout.footprint(at, values, D.RingWidth)
	-- the open panel on a phone at the boards' sizes: with the rail's cover (EdgeSlot.standing, the STAFF disc alone) no
	-- disc stands under the panel; with every disc present the inner columns do. One board size stands for the boards.
	for _, size in { { 844, 390 } } do
		local w, h = size[1], size[2]
		test(
			string.format("phone open at %d x %d: no rail disc under the panel while the STAFF disc stands alone", w, h),
			function()
				local jump = EdgeSlot.jumpRule(w, h, Kit.Player)
				local k = math.clamp(h / D.ReferenceHeight, D.MinScale, D.MaxScale)
				-- every disc's slot in the GUI's own units (screen px over the HUD scale)
				local function slotOf(name: string, present: { [string]: boolean }): EdgeSlot.Slot
					local slot = EdgeSlot.place(D.EdgeButtons, name, present, h, k, spacing, jump.y)
					assert(slot ~= nil, name .. " has a slot")
					return EdgeSlot.inUnits(slot, k)
				end
				local function discsUnder(present: { [string]: boolean }): number
					local own = slotOf(P.EdgeName, present)
					local f = StaffLayout.frame(
						{ w = w / k, h = h / k },
						{ inset = own.inset, rise = own.rise, size = own.size, right = true },
						values,
						true,
						true,
						values.ColumnPadding
					)
					local under = 0
					for _, name in string.split(D.EdgeButtons, ",") do
						if name ~= P.EdgeName and present[name] ~= false then
							local other = slotOf(name, present)
							local x = w / k - other.inset - other.size
							local y = h / k / 2 - other.rise - other.size / 2
							if
								x < f.panel.x + f.panel.w
								and f.panel.x < x + other.size
								and y < f.panel.y + f.panel.h
								and f.panel.y < y + other.size
							then
								under += 1
							end
						end
					end
					return under
				end
				local alone = EdgeSlot.standing(D.EdgeButtons, P.EdgeName, shown, P.EdgeName)
				eq(discsUnder(alone), 0, "discs under the panel with the cover")
				assert(
					discsUnder(shown) > 0,
					"the uncovered rail has a disc under the panel: the test measures nothing else"
				)
			end
		)
	end
	test(
		string.format(
			"isPhone with Kit's values: footprint %d px (disc inset %d), 1280 by 720 and 1920 by 1080 desktops",
			width,
			at.inset
		),
		function()
			eq(StaffLayout.isPhone({ w = width, h = 1080 }, at, values, D.RingWidth), false, "exactly the footprint")
			eq(StaffLayout.isPhone({ w = width - 1, h = 1080 }, at, values, D.RingWidth), true, "a px under it")
			eq(StaffLayout.isPhone({ w = 1280, h = 720 }, disc(720), values, D.RingWidth), false, "1280 by 720")
			eq(StaffLayout.isPhone({ w = 1920, h = 1080 }, at, values, D.RingWidth), false, "1920 by 1080")
		end
	)
end

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stafflayout: " .. table.concat(failed, ", "))
end
