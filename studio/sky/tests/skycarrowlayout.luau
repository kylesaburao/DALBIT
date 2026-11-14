--!strict
-- Offline tests for the SKY CARS rows' boxes (the pure module studio/sky/client/SkyCarRowLayout.luau, brief 69 item 60):
-- one line where the longest name fits beside the columns, stacked where it doesn't, the same columns on every row, a
-- pair's halves inside the action column and an action across the stacked row. The widths are the tests' own.
-- Run from the repo root:
--     luau studio/sky/tests/skycarrowlayout.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarRowLayout = require("../client/SkyCarRowLayout")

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

local function measure(width: number, name: number): SkyCarRowLayout.Measure
	return {
		width = width,
		name = name,
		plate = 40,
		riders = 30,
		single = 100,
		half = 30,
		gap = 10,
		tight = 4,
		chip = 40,
		line = 20,
	}
end

test("a wide pane keeps every row on one line, its columns right-aligned to the edge", function()
	local row = SkyCarRowLayout.compute(measure(400, 150), false)
	-- fails if a pane with room for the name still stacks, or a column strays from the right edge
	eq(row.stacked, false, "stacked")
	eq(row.height, 40, "height is the chip's")
	local action = row.action :: SkyCarRowLayout.Rect
	eq(action.x + action.w, 400, "the action ends at the edge")
	eq(row.riders.x + row.riders.w + 10, action.x, "riders a gap before the action")
	eq(row.plate.x + row.plate.w + 10, row.riders.x, "plate a gap before the riders")
	eq(row.name.x + row.name.w + 10, row.plate.x, "the name takes what is left")
end)

test("a narrow pane stacks every row: the action across the full width under the line", function()
	local row = SkyCarRowLayout.compute(measure(260, 150), false)
	-- fails if a row too narrow for its name stays on one line (the name cut to nothing) or the action isn't full width
	eq(row.stacked, true, "stacked")
	local action = row.action :: SkyCarRowLayout.Rect
	eq(action.x, 0, "action at the left")
	eq(action.w, 260, "action the full width")
	eq(action.y, 24, "action under the line and the tight gap")
	eq(row.height, 64, "height")
	eq(row.riders.x + row.riders.w, 260, "riders at the right edge of the first line")
	eq(row.name.x + row.name.w + 4, row.plate.x, "the name ends a tight gap before the plate")
end)

test("the decision turns exactly where the name stops fitting", function()
	local fits = SkyCarRowLayout.compute(measure(400, 400 - 100 - 30 - 40 - 30), false)
	local over = SkyCarRowLayout.compute(measure(400, 400 - 100 - 30 - 40 - 30 + 1), false)
	-- fails if the threshold drifts from the name's room (a name cut short, or a stack with room to spare)
	eq(fits.stacked, false, "a name that just fits stays inline")
	eq(over.stacked, true, "one px more stacks")
end)

test("a pair sits inside the action column inline, so NO and YES never move the other columns", function()
	local one = SkyCarRowLayout.compute(measure(400, 150), false)
	local two = SkyCarRowLayout.compute(measure(400, 150), true)
	-- fails if asking changes a column's place or the pair spills out of the single action's width
	eq(two.riders.x, one.riders.x, "riders stay")
	eq(two.name.w, one.name.w, "name stays")
	eq(two.action, nil, "a pair has no single action")
	local halves = two.pair :: { SkyCarRowLayout.Rect }
	local action = one.action :: SkyCarRowLayout.Rect
	eq(halves[1].x, action.x, "NO at the column's left")
	eq(halves[2].x + halves[2].w, action.x + action.w, "YES ends at the column's right")
	eq(halves[2].x - (halves[1].x + halves[1].w), 4, "a tight gap between them")
end)

test("a pair stacked splits the full width", function()
	local row = SkyCarRowLayout.compute(measure(260, 150), true)
	local halves = row.pair :: { SkyCarRowLayout.Rect }
	-- fails if the stacked pair doesn't fill the row (the board's two halves across the pane)
	eq(halves[1].x, 0, "NO at the left")
	eq(halves[2].x + halves[2].w, 260, "YES at the right")
	eq(halves[1].w, halves[2].w, "equal halves")
	eq(halves[1].y, 24, "under the line")
end)

test("a pair wider than SEND AWAY widens the action column for every row", function()
	local m = measure(400, 150)
	m.half = 60
	local row = SkyCarRowLayout.compute(m, false)
	-- fails if the column is sized for the single action only, so a pair overflows it
	eq((row.action :: SkyCarRowLayout.Rect).w, 124, "2 halves and a tight gap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
