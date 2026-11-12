--!strict
-- Offline tests for the content-sized MOON tabs' shape (brief 61 S6; the Tabs board's STATS and EVENTS): the pure module
-- studio/player/client/MoonContentRules.luau on Kit.MoonPanel's spacing and content tokens, against a packed shape's
-- group heights written by hand (LabelHeight rows: a heading and five facts, 136 px; four facts, 112 px; no tab draws
-- that shape now), and GOALS' grid
-- (studio/player/client/MoonGoalsGrid.luau; BC-MOON-3, the Tabs board's GOALS; its rows' heights and the groups' place in
-- the panel are studio/player/tests/moon_tab_fit.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_content.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local GoalsConfig = require("../../services/ReplicatedStorage/DalbitGoals/GoalsConfig")
local KitArg = require("./kit_arg")
local MoonContentRules = require("../client/MoonContentRules")
local AmountRules = require("../client/AmountRules")
local HudAmountRules = require("../client/HudAmountRules")
local HudNames = require("../client/HudNames")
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

-- BC-MOON-3 (the Tabs board's GOALS): two column groups; each row HudList's action row (components.md "ListRow")
test("GOALS: the timed sections in the first group (the Tabs board and PhoneGoals), the rest in the second", function()
	local ids = { "FirstNight", "Tonight", "Week", "NightsOut" }
	local timed = { "Tonight", "Week" }
	local groups = MoonGoalsGrid.split(ids, timed)
	eq(#groups, 2, "two groups")
	eq(table.concat(groups[1], ","), "2,3", "TONIGHT and THIS WEEK first")
	eq(table.concat(groups[2], ","), "1,4", "then FIRST NIGHT and NIGHTS OUT")
	eq(#MoonGoalsGrid.split({ "Tonight", "Week" }, timed), 1, "no empty group")
end)

test(
	"GOALS: a row is HudList's action row on its group's columns, SectionGap apart; a title reserves the action column",
	function()
		local function tenEach(text: string): number
			return 10 * #text
		end
		local T = V
		local inset = 2 * (T.RowGap + T.ChipPaddingX)
		local row = {
			name = "EAT 2 MEALS",
			state = HudNames.PickState.Rest,
			count = "2 / 2",
			amount = { currency = HudNames.Currency.Moon, value = 20, tier = HudNames.Tier.Meta, sign = true },
		}
		local amountW = 10 * #AmountRules.plain(HudAmountRules.words(row.amount, V))
		local plan: MoonGoalsGrid.Plan = {
			words = GoalsConfig.Words,
			timed = {},
			amounts = V,
			measure = tenEach,
			T = T,
			H = Kit.Display,
		}
		local columns = MoonGoalsGrid.columns({ row }, plan)
		eq(columns.count, 50, "the count's column: its widest")
		eq(columns.amount, amountW, "the reward's column: its widest")
		eq(columns.action, T.RowActionWidth, "an action list reserves its action column, button or not")
		local w, fixed = MoonGoalsGrid.rowWidth(row, columns, tenEach, T)
		local gap = T.SectionGap
		eq(fixed, inset + gap + 50 + gap + amountW + gap + T.RowActionWidth, "fixed parts")
		eq(w, fixed + 110, "with its words")
		eq(
			MoonGoalsGrid.headingWidth({ words = "TONIGHT", bonus = "ALL THREE" }, columns, tenEach, T),
			inset + 70 + gap + 90 + gap + T.RowActionWidth,
			"a title and its bonus, ending at the action column"
		)
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
