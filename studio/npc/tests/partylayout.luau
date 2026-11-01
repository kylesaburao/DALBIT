-- Offline tests for the party HUD's and the DESK panel's geometry (PartyLayout): the content width inside a panel, the
-- picker's equal-column grid (wrap, scroll, the scrollbar's gutter), stacked rows, halves and drawn segments. Run from
-- the repo root:
--     luau studio/npc/tests/partylayout.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (the HUD spec's px), not Kit's.
local PartyLayout = require("../client/PartyLayout")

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

test("a 420 panel holds 376 of content, the CANCEL width, in a 416 frame", function()
	local inner = PartyLayout.inner(PANEL, RING, PAD)
	eq(inner, 376, "inner")
	eq(PartyLayout.frame(inner, PAD), 416, "frame")
end)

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

test("the picker card stacks to the spec's 164 with its edge line", function()
	local h = PartyLayout.frame(PartyLayout.stack({ 16, 36, 36 }, 16), PAD)
	eq(h + 2 * RING, 164, "picker")
	eq(PartyLayout.stack({}, 16), 0, "empty stack")
end)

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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
