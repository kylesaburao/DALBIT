--!strict
-- Offline tests for the content-sized MOON tabs' shape (brief 61 S6; the Tabs board's STATS and EVENTS): the pure module
-- studio/player/client/MoonContentRules.luau on Kit.MoonPanel's spacing and content tokens, against the boards' group
-- heights written by hand (a group of a heading and five facts, 136 px; four facts, 112 px), and GOALS' grid
-- (studio/player/client/MoonGoalsGrid.luau; BC-MOON-3, the Tabs board's GOALS). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_content.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local KitArg = require("./kit_arg")
local MoonContentRules = require("../client/MoonContentRules")
local MoonGoalsGrid = require("../client/MoonGoalsGrid")
local MoonRules = require("../client/MoonRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local Kit = KitArg.load(...)
local S, V = Kit.MoonPanel, Kit.MoonPanel
-- the Tabs board's measures: a heading row and a fact row, the gap between rows, a group of five facts and of four, the
-- gap between label and value, between groups and the narrowest panel
local BOARD_ROW, BOARD_GAP, BOARD_FIVE, BOARD_FOUR = 16, 8, 136, 112
local BOARD_VALUE_GAP, BOARD_GROUP_GAP, BOARD_MIN = 24, 48, 880
local function measure(text: string): number
	return 7 * #text
end

local function group(heading: string, state: string?, facts: number): MoonContentRules.Group
	local g: MoonContentRules.Group = { heading = heading, state = state, facts = {} }
	for i = 1, facts do
		table.insert(g.facts, { label = "FACT " .. i, value = tostring(i) })
	end
	return g
end

test("groups: each heading starts a group and its facts follow", function()
	local lines: { MoonRules.StatLine } = {
		{ heading = "AT THE TABLE" },
		{ label = "MEALS", value = "42" },
		{ label = "TOASTS", value = "9" },
		{ heading = "ON SHIFT" },
		{ label = "SHIFTS", value = "4" },
	}
	local groups = MoonContentRules.groups(lines)
	eq(#groups, 2, "two groups")
	eq(groups[1].heading, "AT THE TABLE", "first heading")
	eq(#groups[1].facts, 2, "first facts")
	eq(groups[1].facts[2].value, "9", "a fact's value")
	eq(#groups[2].facts, 1, "second facts")
	eq(#MoonContentRules.groups({}), 0, "no lines, no groups")
end)

test("height: a group is its heading row over its facts, RowGap apart (the Tabs board's 136 and 112)", function()
	eq(MoonContentRules.rowsHeight(0, S), 0, "no rows")
	eq(MoonContentRules.rowsHeight(1, S), BOARD_ROW, "one row")
	eq(S.LabelHeight, BOARD_ROW, "Kit: a row is the board's")
	eq(S.RowGap, BOARD_GAP, "Kit: the gap is the board's")
	eq(
		MoonContentRules.groupHeight(group("AT THE TABLE", nil, 5), S),
		BOARD_FIVE,
		"STATS' tallest group: heading and 5 facts"
	)
	eq(
		MoonContentRules.groupHeight(group("SERVER", nil, 4), S),
		BOARD_FOUR,
		"EVENTS' tallest group: heading and 4 facts"
	)
	eq(MoonContentRules.groupHeight(group("EMPTY", nil, 0), S), BOARD_ROW, "a heading alone")
end)

test("height: the content is as tall as its tallest group", function()
	local groups = { group("A", nil, 5), group("B", nil, 3), group("C", nil, 4) }
	eq(MoonContentRules.contentHeight(groups, S), BOARD_FIVE, "the tallest")
	eq(MoonContentRules.contentHeight({}, S), 0, "no groups")
end)

test("width: a column is its longest label, LabelValueGap and its longest value", function()
	eq(V.LabelValueGap, BOARD_VALUE_GAP, "Kit: the gap is the board's")
	eq(
		MoonContentRules.columnWidth({ 70, 120, 90 }, { 14, 40 }, V),
		120 + BOARD_VALUE_GAP + 40,
		"longest label and value"
	)
	eq(MoonContentRules.columnWidth({}, {}, V), BOARD_VALUE_GAP, "no words: the gap alone")
end)

test("width: the heading's words and state count among the labels and values", function()
	local g = group("SCHEDULE", "EVERY 3 NIGHTS", 2)
	local labels = measure("SCHEDULE") -- wider than "FACT 1"
	local values = measure("EVERY 3 NIGHTS") -- wider than "1"
	eq(MoonContentRules.groupWidth(g, measure, V), labels + BOARD_VALUE_GAP + values, "heading and state set the width")
	local plain = group("ON", nil, 1)
	eq(
		MoonContentRules.groupWidth(plain, measure, V),
		measure("FACT 1") + BOARD_VALUE_GAP + measure("1"),
		"facts set it"
	)
end)

test("width: groups add up with ContentGroupGap between them, and the panel is never under HeaderMinWidth", function()
	eq(V.ContentGroupGap, BOARD_GROUP_GAP, "Kit: the gap is the board's")
	eq(MoonContentRules.contentWidth({ 200, 300, 150 }, V), 650 + 2 * BOARD_GROUP_GAP, "three groups, two gaps")
	eq(MoonContentRules.contentWidth({ 200 }, V), 200, "one group, no gap")
	eq(MoonContentRules.contentWidth({}, V), 0, "no groups")
	eq(V.HeaderMinWidth, BOARD_MIN, "Kit: the narrowest panel is the board's")
	eq(MoonContentRules.panelWidth(700, 0, V), BOARD_MIN, "narrow content: HeaderMinWidth")
	eq(MoonContentRules.panelWidth(1000, 0, V), 1000, "wide content: its own width")
	eq(MoonContentRules.panelWidth(900, 40, V), BOARD_MIN + 40, "the figure's extra width counts")
end)

-- BC-MOON-3 (the Tabs board's GOALS): two column groups, each a grid of words, count, reward and an action column at
-- least 120 px, 16 px between columns (the board's px, written by hand)
local BOARD_ACTION_MIN, BOARD_COLUMN_GAP = 120, 16
test("GOALS: wide, the timed sections in the second group, the rest first; compact, one group", function()
	local ids = { "FirstNight", "Tonight", "Week", "NightsOut" }
	local timed = { "Tonight", "Week" }
	local wide = MoonGoalsGrid.split(ids, true, timed)
	eq(#wide, 2, "two groups")
	eq(table.concat(wide[1], ","), "1,4", "FIRST NIGHT and NIGHTS OUT")
	eq(table.concat(wide[2], ","), "2,3", "TONIGHT and THIS WEEK")
	eq(#MoonGoalsGrid.split({ "Tonight", "Week" }, true, timed), 1, "no empty group")
	eq(table.concat(MoonGoalsGrid.split(ids, false, timed)[1], ","), "1,2,3,4", "compact: one group in order")
end)

test("GOALS: a group's columns as wide as their widest text, the action column at least 120, 16 apart", function()
	eq(V.GoalsActionMin, BOARD_ACTION_MIN, "Kit: the action column's least width is the board's")
	eq(V.GoalsColumnGap, BOARD_COLUMN_GAP, "Kit: the column gap is the board's")
	local function tenEach(text: string): number
		return 10 * #text
	end
	local c = MoonGoalsGrid.columns({
		{ words = "EAT 2 MEALS", count = "2 / 2", reward = "+20 MOON", action = nil },
		{ words = "TAKE A PHOTO", count = "10 / 10", reward = "+100 MOON", action = "SWAP" },
	}, { { words = "TONIGHT", bonus = "ALL THREE +50 MOON" } }, tenEach, V)
	eq(c.words, 120, "words")
	eq(c.count, 70, "count")
	eq(c.reward, 90, "reward")
	eq(c.action, BOARD_ACTION_MIN, "action at its least")
	eq(c.width, 120 + 70 + 90 + BOARD_ACTION_MIN + 3 * BOARD_COLUMN_GAP, "the group's width")
	eq(c.x.action, c.width - c.action, "the action column ends at the right edge")
	local wideHead = MoonGoalsGrid.columns({ { words = "A", count = "1", reward = "2" } }, {
		{ words = "A VERY LONG HEADING", bonus = "ALL SIX +100 MOON" },
	}, tenEach, V)
	eq(wideHead.width, 190 + V.GoalsHeadingGap + 170, "a heading and its bonus widen the group")
	eq(wideHead.x.action + wideHead.action, wideHead.width, "the columns keep the right edge")
end)

-- R2-3 (board-check round 2a): a GOALS row with a button (SWAP, INVITE) is the button's height plus RowGap, so the
-- buttons clear each other and the heading; a row of words alone is FactHeight
test("GOALS: a row with a button is ChipHeight plus RowGap tall; a row of words FactHeight", function()
	eq(MoonGoalsGrid.rowHeight({ words = "GRILL", action = "SWAP", chip = true }, V), V.ChipHeight + V.RowGap, "SWAP")
	eq(MoonGoalsGrid.rowHeight({ words = "EAT", action = "DONE", chip = false }, V), V.FactHeight, "DONE is words")
	eq(MoonGoalsGrid.rowHeight({ words = "PHOTO" }, V), V.FactHeight, "no action")
end)

-- board-check R3-6: GOALS stands its two column groups side by side wherever they fit the panel's room, not only in the
-- wide mode: the native 1115 x 658 screen is compact, its panel about 987 px inside its padding; a phone's (about 547 at
-- 844 x 390) takes one column (PhoneGoals)
test("GOALS: two groups side by side where they and ContentGroupGap fit the room, else one", function()
	local gap = V.ContentGroupGap
	eq(MoonGoalsGrid.sideBySide({ 420, 440 }, 987, gap), true, "the native compact panel holds two groups")
	eq(MoonGoalsGrid.sideBySide({ 420, 440 }, 547, gap), false, "a phone's panel takes one column")
	eq(MoonGoalsGrid.sideBySide({ 420, 440 }, 420 + gap + 440, gap), true, "exactly the room")
	eq(MoonGoalsGrid.sideBySide({ 420 }, 100, gap), true, "one group always stands")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
