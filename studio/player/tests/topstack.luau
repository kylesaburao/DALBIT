--!strict
-- Offline tests for the HUD stacks' rules (studio/player/client/TopStackRules.luau: the Top column of status pills and the
-- Left column of cards), pure on numbers. The claims, the connections, the chat window's box and the Position writes are
-- Roblox glue (TopStack), not run here. Run from the repo root:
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
local COLUMN = TopStackRules.Column
local LEFT_FIRST = 200 -- a Left column start under some chat window (LeftStackRules.firstTop, tested in left_stack.luau)
local FIRSTS = { [COLUMN.Top] = FIRST, [COLUMN.Left] = LEFT_FIRST }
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
				rows[slot] = { visible = sh % 2 == 1, width = 100, height = HEIGHTS[hh % #HEIGHTS + 1] }
				sh, hh = sh // 2, hh // #HEIGHTS
			end
			fn(rows)
		end
	end
end

local KIND = TopStackRules.Kind
local KINDS: { [string]: string } = TopStackRules.KindOf
local COLUMNS: { [string]: string } = TopStackRules.ColumnOf

-- the slots of one kind, in Slot order, in one column when given
local function slotsOf(kind: string, column: string?): { string }
	local out: { string } = {}
	for _, slot in ORDER do
		if KINDS[slot] == kind and (column == nil or COLUMNS[slot] == column) then
			table.insert(out, slot)
		end
	end
	return out
end
local CONTROLS, MESSAGES = slotsOf(KIND.Control), slotsOf(KIND.Message)

test(
	"slots: Order lists Shift, WorkGoal, WorkLine, Goals, Dj and every Slot name once (a missing slot is never placed)",
	function()
		expect(table.concat(ORDER, ",") == "Shift,WorkGoal,WorkLine,Goals,Dj", "order")
		local slots: { [string]: string } = TopStackRules.Slot
		for _, name in slots do
			expect(table.find(ORDER, name) ~= nil, name .. " is not in Order")
		end
	end
)

test(
	"columns: the status pills stand in the Top column, the DJ line's cards in the Left (brief 61 item 149)",
	function()
		expect(
			COLUMNS.Shift == COLUMN.Top
				and COLUMNS.WorkGoal == COLUMN.Top
				and COLUMNS.WorkLine == COLUMN.Top
				and COLUMNS.Goals == COLUMN.Top,
			"top pills"
		)
		expect(COLUMNS.Dj == COLUMN.Left, "the DJ cards are not in the Left column")
		for _, slot in ORDER do
			expect(COLUMNS[slot] == COLUMN.Top or COLUMNS[slot] == COLUMN.Left, slot .. " has no column")
		end
	end
)

test("columns: a row of one column never moves a row of the other, whatever shows", function()
	eachCombination(function(rows)
		local before = TopStackRules.tops(rows, FIRSTS, GAP)
		for _, slot in ORDER do
			local row = rows[slot]
			rows[slot] = { visible = not row.visible, width = row.width, height = row.height }
			local after = TopStackRules.tops(rows, FIRSTS, GAP)
			rows[slot] = row
			for _, other in ORDER do
				if COLUMNS[other] ~= COLUMNS[slot] then
					expect(before[other] == after[other], other .. " moved when " .. slot .. " came or went")
				end
			end
		end
	end)
end)

test("kinds: every slot is a Control or a Message; the shift's work goal and the work line are the Messages", function()
	for _, slot in ORDER do
		expect(KINDS[slot] == KIND.Control or KINDS[slot] == KIND.Message, slot .. " has no kind")
	end
	expect(table.concat(MESSAGES, ",") == "WorkGoal,WorkLine", "messages")
	expect(#CONTROLS + #MESSAGES == #ORDER, "a kind outside Order")
end)

test(
	"overlap: no two shown rows of a column overlap or touch, for every combination of shown rows and heights",
	function()
		eachCombination(function(rows)
			local tops = TopStackRules.tops(rows, FIRSTS, GAP)
			for i, a in ORDER do
				for j = i + 1, #ORDER do
					local b = ORDER[j]
					if tops[a] ~= nil and tops[b] ~= nil and COLUMNS[a] == COLUMNS[b] then
						local upper, lower = if tops[a] <= tops[b] then a else b, if tops[a] <= tops[b] then b else a
						expect(
							tops[upper] + rows[upper].height + GAP <= tops[lower],
							upper .. " reaches into " .. lower
						)
					end
				end
			end
		end)
	end
)

test("messages: a message's arrival and departure leave every control row's top unchanged", function()
	eachCombination(function(rows)
		for _, message in MESSAGES do
			local before = TopStackRules.tops(rows, FIRSTS, GAP)
			local row = rows[message]
			rows[message] = { visible = not row.visible, width = row.width, height = row.height }
			local after = TopStackRules.tops(rows, FIRSTS, GAP)
			rows[message] = row
			for _, control in CONTROLS do
				expect(before[control] == after[control], control .. " moved when " .. message .. " came or went")
			end
		end
	end)
end)

test(
	"controls: each column's shown controls stand flush from its first top in Slot order; a hidden one takes no space",
	function()
		eachCombination(function(rows)
			local tops = TopStackRules.tops(rows, FIRSTS, GAP)
			for _, column in COLUMN do
				local expected = FIRSTS[column]
				for _, slot in slotsOf(KIND.Control, column) do
					if rows[slot].visible then
						expect(tops[slot] == expected, slot .. " is not flush under the shown controls above")
						expected += rows[slot].height + GAP
					else
						expect(tops[slot] == nil, slot .. " is hidden but placed")
					end
				end
			end
		end)
	end
)

test("under: each column's shown messages stack flush under its lowest shown control, in Slot order", function()
	eachCombination(function(rows)
		local tops = TopStackRules.tops(rows, FIRSTS, GAP)
		for _, column in COLUMN do
			local expected = FIRSTS[column]
			for _, slot in slotsOf(KIND.Control, column) do
				if rows[slot].visible then
					expected += rows[slot].height + GAP
				end
			end
			for _, slot in slotsOf(KIND.Message, column) do
				if rows[slot].visible then
					expect(tops[slot] == expected, slot .. " is not flush under the controls and messages above")
					expected += rows[slot].height + GAP
				else
					expect(tops[slot] == nil, slot .. " is hidden but placed")
				end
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
			expect(TopStackRules.gap(T, s) == T.RowGap * s, "gap")
			local tops = TopStackRules.tops(
				{ Goals = { visible = true, width = 10, height = 10 } },
				{ [COLUMN.Top] = first },
				TopStackRules.gap(T, s)
			)
			expect(tops.Goals == first, "the one shown row starts at the first top")
			expect(first >= (T.ScreenMargin + T.ChipHeight) * s, "clear of the toast row")
		end
	end
)

test(
	"block: the shown Top rows as one block, as wide as the widest and as tall as all stacked; nil with none",
	function()
		expect(TopStackRules.block({}, GAP) == nil, "no rows")
		expect(
			TopStackRules.block({ Goals = { visible = false, width = 50, height = 10 } }, GAP) == nil,
			"a hidden row alone"
		)
		local block = TopStackRules.block({
			Shift = { visible = true, width = 80, height = 20 },
			WorkLine = { visible = true, width = 200, height = 30 },
			Goals = { visible = true, width = 120, height = 56 },
			Dj = { visible = true, width = 500, height = 90 }, -- the Left column's card is not in the Top block
		}, GAP)
		expect(block ~= nil, "a block")
		if block ~= nil then
			expect(block.w == 200, "widest Top row, not the Left card")
			expect(block.h == 20 + GAP + 56 + GAP + 30, "controls then messages stacked with the gap: " .. block.h)
		end
	end
)

test("block: every combination's block holds its rows from the block's top, which the rows then stand from", function()
	eachCombination(function(rows)
		local block = TopStackRules.block(rows, GAP)
		local tops = TopStackRules.tops(rows, FIRSTS, GAP)
		for slot, top in tops do
			if COLUMNS[slot] == COLUMN.Top then
				expect(block ~= nil, "a shown Top row without a block")
				if block ~= nil then
					local rel = top - FIRST
					expect(rel >= 0 and rel + rows[slot].height <= block.h, slot .. " outside the block")
					expect(rows[slot].width <= block.w, slot .. " wider than the block")
				end
			end
		end
	end)
end)

test("absent: a slot nobody claimed takes no space", function()
	local tops = TopStackRules.tops({ Goals = { visible = true, width = 10, height = 10 } }, FIRSTS, GAP)
	expect(tops.Shift == nil and tops.WorkLine == nil and tops.Goals == FIRST and tops.Dj == nil, "absent slots")
end)

test(
	"goal: the work goal appearing, completing or clearing under a one-row ON SHIFT pill moves no control (item 155)",
	function()
		local pill = T.ChipHeight + 2 * T.RowGap -- one ChipHeight row inside its RowGap inset: the pill's height never changes
		-- none, appearing, completing, cleared (a nil hole ends ipairs, so the steps are counted)
		local goals: { string? } = { nil, "SERVE 3 TABLES 0 OF 3", "SERVE 3 TABLES 3 OF 3", nil }
		local steps = 4
		local first: { [string]: number }? = nil
		for step = 1, steps do
			local tops = TopStackRules.tops({
				Shift = { visible = true, width = 100, height = pill },
				WorkGoal = { visible = goals[step] ~= nil, width = 100, height = pill },
				WorkLine = { visible = true, width = 100, height = pill },
				Goals = { visible = true, width = 100, height = 56 },
				Dj = { visible = true, width = 100, height = 90 },
			}, FIRSTS, GAP)
			if first == nil then
				first = tops
			else
				for _, control in CONTROLS do
					expect(tops[control] == first[control], control .. " moved when the goal changed")
				end
			end
			if goals[step] ~= nil then
				expect(tops.WorkGoal == tops.Goals + 56 + GAP, "the goal is not the first message under the controls")
				expect(tops.WorkLine == tops.WorkGoal + pill + GAP, "the work line is not under the goal")
			end
		end
	end
)

test(
	"hidden: the stacks hide while a client holds them, the hall DJ panel is open or a panel covers the rail, only then",
	function()
		local DECKS, MOON = "Decks", "Moon" -- the edge panels' names, the tests' own: only their difference matters
		expect(TopStackRules.hidden(false, DECKS, DECKS, nil), "the DJ panel open")
		expect(TopStackRules.hidden(true, nil, DECKS, nil), "held, no panel")
		expect(TopStackRules.hidden(true, DECKS, DECKS, nil), "held and the DJ panel open")
		expect(not TopStackRules.hidden(false, nil, DECKS, nil), "nothing open")
		expect(not TopStackRules.hidden(false, MOON, DECKS, nil), "another panel open and not held")
		expect(not TopStackRules.hidden(false, 5, DECKS, nil), "a stray value is no panel")
		-- a panel covering the rail on a phone (Kit.Display.EdgeCoverAttribute: the DJ LINE panel, brief 61 item 165) reaches
		-- the screen's middle: the stacks hide under it; a stray value covers nothing
		local DJLINE = "DjLine"
		expect(TopStackRules.hidden(false, DJLINE, DECKS, DJLINE), "the DJ LINE panel covering the rail")
		expect(not TopStackRules.hidden(false, DJLINE, DECKS, nil), "the DJ LINE panel open beside the rail")
		expect(not TopStackRules.hidden(false, nil, DECKS, true), "a stray cover value")
		-- the MOON panel's close (held false) while the DJ panel opens keeps them hidden, whichever comes first
		expect(
			TopStackRules.hidden(false, DECKS, DECKS, nil) and TopStackRules.hidden(true, DECKS, DECKS, nil),
			"the two causes apart"
		)
	end
)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("topstack tests failed")
end
