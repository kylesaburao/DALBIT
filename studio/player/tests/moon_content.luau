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
local HudTypes = require("../client/HudTypes")
local MoonGoalsGrid = require("../client/MoonGoalsGrid")
local MoonNames = require("../client/MoonNames")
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
local D, V = Kit.Display, Kit.MoonPanel
local E = Kit.Events
-- the accepted Tabs board's measures: a title row, the title to its first row, a fact row and the gap between rows; a
-- group of six facts (STATS' ON SHIFT, its 200 px body) and of four (EVENTS' SERVER, its 144) and the narrowest panel
local BOARD_TITLE, BOARD_TITLE_GAP, BOARD_ROW, BOARD_GAP = 24, 16, 20, 8
local BOARD_SIX, BOARD_FOUR, BOARD_MIN = 200, 144, 880
local function measure(text: string, _: HudNames.Tier): number
	return 7 * #text
end

local function group(heading: string, state: string?, facts: number): MoonContentRules.Group
	local g: MoonContentRules.Group = { heading = heading, state = state, facts = {} }
	for i = 1, facts do
		table.insert(g.facts, { label = "FACT " .. i, value = tostring(i) })
	end
	return g
end

test("groups: each heading starts a group, its group name the id, and its facts follow", function()
	local lines: { MoonRules.StatLine } = {
		{ heading = "AT THE TABLE", group = MoonNames.StatGroup.Table },
		{ label = "MEALS", value = "42" },
		{ label = "TOASTS", value = "9" },
		{ heading = "ON SHIFT", group = MoonNames.StatGroup.Work },
		{ label = "SHIFTS", value = "4" },
	}
	local groups = MoonContentRules.groups(lines)
	eq(#groups, 2, "two groups")
	eq(groups[1].heading, "AT THE TABLE", "first heading")
	eq(groups[1].id, MoonNames.StatGroup.Table, "first id")
	eq(#groups[1].facts, 2, "first facts")
	eq(groups[1].facts[2].value, "9", "a fact's value")
	eq(#groups[2].facts, 1, "second facts")
	eq(#MoonContentRules.groups({}), 0, "no lines, no groups")
	for _, name in Kit.Profile.StatGroups do
		eq(MoonNames.StatGroup[name], name, "MoonNames.StatGroup names Kit.Profile.StatGroups' " .. name)
	end
end)

test("height: a title row, SectionGap, then fact rows on the 28 pitch (the Tabs board's 200 and 144)", function()
	eq(D.ListLineHeight, BOARD_TITLE, "Kit: a title row is the board's")
	eq(MoonContentRules.titleGap(D), BOARD_TITLE_GAP, "the title to its first row")
	eq(D.ValueRowHeight, BOARD_ROW, "Kit: a fact row is the board's")
	eq(D.RowGap, BOARD_GAP, "Kit: the gap is the board's")
	eq(MoonContentRules.factHeight(group("ON SHIFT", nil, 6), D), BOARD_SIX, "STATS' tallest group")
	eq(MoonContentRules.factHeight(group("SERVER", nil, 4), D), BOARD_FOUR, "EVENTS' tallest group")
	eq(MoonContentRules.factHeight(group("EMPTY", nil, 0), D), BOARD_TITLE + BOARD_TITLE_GAP, "a title alone")
end)

test("width: the widest of the title with its state (words, or a Tag pill) and a label, RowGap, number", function()
	local g = group("SCHEDULE", "EVERY 3 NIGHTS", 2)
	eq(
		MoonContentRules.factWidth(g, measure, D),
		measure("SCHEDULE", HudNames.Tier.Title) + D.RowGap + measure("EVERY 3 NIGHTS", HudNames.Tier.Meta),
		"title and state"
	)
	local tagged = group("EVENT", "ON", 0)
	tagged.tag = true
	eq(
		MoonContentRules.factWidth(tagged, measure, D),
		math.ceil(
			measure("EVENT", HudNames.Tier.Title) + D.RowGap + measure("ON", HudNames.Tier.Meta) + 2 * D.TagPaddingX
		),
		"a Tag pill's padding"
	)
	eq(
		MoonContentRules.factWidth(group("ON", nil, 1), measure, D),
		measure("FACT 1", HudNames.Tier.Meta) + D.RowGap + measure("1", HudNames.Tier.Value),
		"a fact sets it"
	)
	eq(V.HeaderMinWidth, BOARD_MIN, "Kit: the narrowest panel is the board's")
	eq(MoonContentRules.panelWidth(700, 0, V), BOARD_MIN, "narrow content: HeaderMinWidth")
	eq(MoonContentRules.panelWidth(1000, 0, V), 1000, "wide content: its own width")
	eq(MoonContentRules.panelWidth(900, 40, V), BOARD_MIN + 40, "the figure's extra width counts")
end)

test("events: EVENT with its Tag and the rows the event gives, SCHEDULE's nights (tonight current), SERVER", function()
	local ids = MoonNames.EventGroup
	local facts: MoonContentRules.EventFacts = {
		status = { state = E.On, source = E.Automatic, ends = E.EndsAutomatic },
		venues = { "STADIUM" },
		schedule = {
			{ night = "NIGHT 7", when = "TONIGHT", ahead = 0 },
			{ night = "NIGHT 10", when = "SOON", ahead = 1 },
		},
		players = "12",
		clock = "22:40",
		weather = "CLEAR",
		crowd = "BUSY",
	}
	local groups = MoonContentRules.events(facts, E, ids)
	eq(#groups, 3, "three groups")
	eq(groups[1].id, ids.Event, "EVENT first")
	eq(groups[1].tag, true, "its state a Tag")
	eq(#groups[1].facts, 3, "STARTED BY, ENDS and the venue on")
	eq(groups[2].id, ids.Schedule, "SCHEDULE second")
	eq(groups[2].facts[1].current, true, "tonight's night current")
	eq(MoonContentRules.factRows(groups[2])[1].state, HudNames.PickState.Selected, "drawn Selected")
	eq(groups[2].facts[2].current, false, "a later night not")
	eq(groups[3].id, ids.Server, "SERVER last")
	eq(#groups[3].facts, 4, "PLAYERS, TIME, WEATHER, CROWD")
	local off: MoonContentRules.EventFacts = table.clone(facts)
	off.status, off.venues, off.schedule = { state = E.Off }, {}, nil
	local quiet = MoonContentRules.events(off, E, ids)
	eq(#quiet[1].facts, 0, "off: EVENT has no rows")
	eq(#quiet[2].facts, 0, "no night count yet: no nights")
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
	"GOALS: a row is HudList's flush action row on its group's columns, SectionGap apart; a title reserves the action column",
	function()
		local function tenEach(text: string): number
			return 10 * #text
		end
		local T = V
		local row = {
			name = "EAT 2 MEALS",
			state = HudNames.PickState.Rest,
			count = "2 / 2",
			amount = { currency = HudNames.Currency.Moon, value = 20, tier = HudNames.Tier.Meta, sign = true },
		}
		-- the amount as drawn: the coin form while Kit's coin id is set, else its words
		local iconShown = D.MoonCoinImage ~= ""
		local function amount(spec: HudTypes.AmountSpec): number
			return HudAmountRules.width(spec, V, 12, iconShown, function(text: string): number
				return 10 * #text
			end, D)
		end
		local amountW = amount(row.amount)
		local words = 10 * #AmountRules.plain(HudAmountRules.words(row.amount, V))
		assert(not iconShown or amountW < words, "the coin form is narrower than the words MOON n")
		local plan: MoonGoalsGrid.Plan = {
			words = GoalsConfig.Words,
			timed = {},
			measure = tenEach,
			amount = amount,
			T = T,
			H = D,
		}
		local columns = MoonGoalsGrid.columns({ row }, plan)
		eq(columns.count, 50, "the count's column: its widest")
		eq(columns.amount, amountW, "the reward's column: its widest, as drawn")
		eq(columns.action, T.RowActionWidth, "an action list reserves its action column, button or not")
		local w, fixed = MoonGoalsGrid.rowWidth(row, columns, tenEach, T)
		local gap = T.SectionGap
		eq(fixed, gap + 50 + gap + amountW + gap + T.RowActionWidth, "fixed parts, no inset")
		eq(w, fixed + 110, "with its words")
		eq(
			MoonGoalsGrid.headingWidth({ words = "TONIGHT", bonus = 90 }, columns, tenEach, T),
			70 + gap + 90 + gap + T.RowActionWidth,
			"a title and its bonus, ending at the action column"
		)
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
