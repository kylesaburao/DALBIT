--!strict
-- Offline tests for the top-centre HUD stack's rules (studio/player/client/TopStackRules.luau), pure on numbers. The
-- claims, the connections and the Position writes are Roblox glue (TopStack), not run here. Run from the repo root:
--     luau studio/player/tests/topstack.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local TopStackRules = require("../client/TopStackRules")

local passed, failed = 0, 0
local function expect(cond: any, what: string?)
	if not cond then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local T: TopStackRules.Spacing = { ScreenMargin = 16, ChipHeight = 36, RowGap = 8 }
local FIRST, GAP = TopStackRules.firstTop(T, 1), TopStackRules.gap(T, 1)
local HEIGHTS: { number } = { 0, 20, 56, 90 }
local ORDER = TopStackRules.Order

-- every combination of shown rows (2^n) and heights (4^n), as a row table by slot
local function eachCombination(fn: (rows: { [string]: TopStackRules.Row }) -> ())
	local n = #ORDER
	local shownCases = 2 ^ n
	local heightCases = (#HEIGHTS) ^ n
	for shown = 0, shownCases - 1 do
		for h = 0, heightCases - 1 do
			local rows: { [string]: TopStackRules.Row } = {}
			local sh, hh = shown, h
			for _, slot in ORDER do
				rows[slot] = { visible = sh % 2 == 1, height = HEIGHTS[hh % #HEIGHTS + 1] }
				sh, hh = sh // 2, hh // #HEIGHTS
			end
			fn(rows)
		end
	end
end

test(
	"slots: Order lists Shift, WorkLine, Goals, Dj and every Slot name once (a missing slot is never placed)",
	function()
		expect(
			#ORDER == 4 and ORDER[1] == "Shift" and ORDER[2] == "WorkLine" and ORDER[3] == "Goals" and ORDER[4] == "Dj",
			"order"
		)
		local slots: { [string]: string } = TopStackRules.Slot
		for _, name in slots do
			expect(table.find(ORDER, name) ~= nil, name .. " is not in Order")
		end
	end
)

test("overlap: no two shown rows overlap or touch, for every combination of shown rows and heights", function()
	eachCombination(function(rows)
		local tops = TopStackRules.tops(rows, FIRST, GAP)
		for i, a in ORDER do
			for j = i + 1, #ORDER do
				local b = ORDER[j]
				if tops[a] ~= nil and tops[b] ~= nil then
					expect(tops[a] + rows[a].height + GAP <= tops[b], a .. " reaches into " .. b)
				end
			end
		end
	end)
end)

test("order: a lower slot is never above a higher one", function()
	eachCombination(function(rows)
		local tops = TopStackRules.tops(rows, FIRST, GAP)
		local last = -math.huge
		for _, slot in ORDER do
			if tops[slot] ~= nil then
				expect(tops[slot] > last, slot .. " is out of Slot order")
				last = tops[slot]
			end
		end
	end)
end)

test("hidden: a hidden row has no top and takes no space (the next row stands where it would have)", function()
	eachCombination(function(rows)
		local tops = TopStackRules.tops(rows, FIRST, GAP)
		local expected = FIRST
		for _, slot in ORDER do
			if rows[slot].visible then
				expect(tops[slot] == expected, slot .. " is not flush under the shown rows above")
				expected += rows[slot].height + GAP
			else
				expect(tops[slot] == nil, slot .. " is hidden but placed")
			end
		end
	end)
end)

test(
	"first: the first shown row is under the toast band (ScreenMargin, a chip row, a RowGap), at any HUD scale",
	function()
		for _, s in { 0.7, 1, 1.4 } do
			local first = TopStackRules.firstTop(T, s)
			expect(first == (T.ScreenMargin + T.ChipHeight + T.RowGap) * s, "band")
			local tops = TopStackRules.tops({ Goals = { visible = true, height = 10 } }, first, TopStackRules.gap(T, s))
			expect(tops.Goals == first, "the one shown row starts at the first top")
			expect(first >= (T.ScreenMargin + T.ChipHeight) * s, "clear of the toast row")
		end
	end
)

test("absent: a slot nobody claimed takes no space", function()
	local tops = TopStackRules.tops({ Goals = { visible = true, height = 10 } }, FIRST, GAP)
	expect(tops.Shift == nil and tops.WorkLine == nil and tops.Goals == FIRST, "absent slots")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("topstack tests failed")
end
