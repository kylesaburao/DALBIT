-- Offline tests for the STAFF panel's widths (the pure module studio/sky/client/PanelWidth.luau): the content width
-- from the chip sets (the longest label plus the padding, rounded up to the unit, times the columns with the gaps
-- between, the widest set winning) and a chip's width in a row. The widths, paddings and units are the tests' own.
-- Run from the repo root:
--     luau studio/sky/tests/panelwidth.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PanelWidth = require("../client/PanelWidth")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- a label's width: its length times ten, the tests' own text size
local function widthOf(text: string): number
	return #text * 10
end

test("one set: the longest label plus the padding each side, rounded up to the unit", function()
	-- "abcde" 50 wide, plus 3 each side = 56, rounded up to 8 = 56; "abcdef" 60 + 6 = 66 -> 72
	eq(PanelWidth.content({ { labels = { "ab", "abcde" }, columns = 1 } }, widthOf, 3, 8, 4), 56, "exact unit")
	eq(PanelWidth.content({ { labels = { "abcdef" }, columns = 1 } }, widthOf, 3, 8, 4), 72, "rounded up")
end)

test("columns multiply the chip width and add a gap between each", function()
	-- a chip 56 wide, three to a row, 4 between: 56 * 3 + 4 * 2 = 176
	eq(PanelWidth.content({ { labels = { "abcde" }, columns = 3 } }, widthOf, 3, 8, 4), 176, "three columns")
end)

test("the widest set wins", function()
	local sets = {
		{ labels = { "abcde" }, columns = 3 }, -- 176
		{ labels = { "abcdefghijklmnopqrstu" }, columns = 1 }, -- 210 + 6 = 216 -> 216
		{ labels = { "a" }, columns = 2 }, -- 16 * 2 + 4 = 36
	}
	eq(PanelWidth.content(sets, widthOf, 3, 8, 4), 216, "widest")
end)

test("no sets and empty sets are no width", function()
	eq(PanelWidth.content({}, widthOf, 3, 8, 4), 0, "no sets")
	eq(PanelWidth.content({ { labels = {}, columns = 1 } }, widthOf, 0, 8, 4), 0, "an empty set")
end)

test("a cell fills the content width with its columns and their gaps", function()
	eq(PanelWidth.cell(176, 3, 4), 56, "three columns")
	eq(PanelWidth.cell(100, 1, 4), 100, "one column")
	eq(PanelWidth.cell(104, 2, 4), 50, "two columns")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("panelwidth: " .. table.concat(failed, ", "))
end
