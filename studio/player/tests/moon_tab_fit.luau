--!strict
-- Offline tests for the data tabs' screen space (brief 61 items 176, 177, 185, 189, 191.6 and 192.1, the accepted
-- boards): STATS, EVENTS and GOALS stood in the panel's room by studio/player/client/MoonTabFit.luau, their groups'
-- sizes from MoonContentRules and MoonGoalsGrid, on Kit's values, at every size of studio/player/tests/screen_matrix.luau
-- (every disc present, touch over the jump button). Text widths are MoonTabFit.measure's (HudFontMetrics: the engine's
-- own advances), the same the tabs read, never an estimate.
-- The failures it catches, per tab and screen:
--   - two groups overlap;
--   - a group stands outside the panel's content box: across, or down without the body scrolling;
--   - the panel off its width: STATS and EVENTS not at the panel's floor (the wider of HeaderMinWidth and the header,
--     item 189.2), GOALS not across the whole panel (the Tabs board's 1168);
--   - a wide line that isn't the board's equal columns BlockGap apart, or a group narrower than its content (and the
--     fallback, content and an equal share of the spare, where a group is wider than its share);
--   - a compact tab off its board's columns (PhoneStats, PhoneEvents; GOALS one column, item 191.6);
--   - a compact tab's content not SectionGap clear of the body's right (the phone boards' padding-right between the
--     scrolling content and the scroll bar or panel edge), at 844 x 390 and 667 x 375 and every compact screen;
--   - a GOALS row that loses its count or reward, off the one pitch (every row ButtonHeight, RowGap apart), or a real
--     goal name that cuts at 844 x 390, 667 x 375 or 640 x 360 (it steps down and fits, HudTypeRules.fit);
--   - the board's worst-case GOALS (TONIGHT's three, THIS WEEK's five) scrolling a wide panel;
--   - a scrolling tab track that leaves its selected tab out of view or under its end fade (667 x 375);
--   - a scrolling tab track whose faded end cuts no tab's words (the next tab unseen: the 99,999 capture at 667 x 375),
--     at any balance width on any compact header or at any region width, or a tab it can't bring into view;
--   - the full track with the WRAPS tab (brief 74) and the VIP tab (the last, brief 69 item 62) fitting whole at 844 x 390, the boards' track
--     scrolling there, or VIP selected out of view or under the end fade;
--   - a section title shown partly at the STATS body's scroll edges (667 x 375).
-- The portrait phone (390 x 844) is left out: no board draws the MOON panel in portrait.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_tab_fit.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EdgeSlot = require("../client/EdgeSlot")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudListRules = require("../client/HudListRules")
local HudNames = require("../client/HudNames")
local HudAmountRules = require("../client/HudAmountRules")
local HudTypeRules = require("../client/HudTypeRules")
local HudTypes = require("../client/HudTypes")
local GoalsConfig = require("../../services/ReplicatedStorage/DalbitGoals/GoalsConfig")
local GoalsNames = require("../../services/ReplicatedStorage/DalbitGoals/GoalsNames")
local KitArg = require("./kit_arg")
local MoonContentRules = require("../client/MoonContentRules")
local MoonGoalsGrid = require("../client/MoonGoalsGrid")
local MoonLayout = require("../client/MoonLayout")
local MoonNames = require("../client/MoonNames")
local MoonParts = require("../client/MoonParts")
local MoonScrollRules = require("../client/MoonScrollRules")
local MoonTabFit = require("../client/MoonTabFit")
local ScreenMatrix = require("./screen_matrix")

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
local MODE, SIZING = MoonLayout.Mode, MoonLayout.Sizing
-- a px tolerance for sums of fractional text widths
local PX_TOL = 1
local ALL_DISCS = #string.split(D.EdgeButtons, ",")

local MEASURE = MoonTabFit.measure(D)
local ROOM = MoonTabFit.roomTokens(V, D)
-- the compact panel's content inset each side (MoonLayout.inset: CompactPadding inside the ring)
local COMPACT_INSET = MoonLayout.inset(MODE.Compact, V, D)
local GAP = D.BlockGap -- between groups and columns (the boards' 32)
-- a text's width at a text size, px (HudFontMetrics, in capitals)
local function widthAt(text: string, px: number): number
	return HudFontMetrics.width(string.upper(text), px)
end
local function measure(text: string): number
	return widthAt(text, D.LabelTextSize)
end

-- the boards' STATS (Tabs, PhoneStats), each value at the widest the counters show on the boards and a five-digit count
local STATS: { MoonContentRules.Group } = {
	{
		id = MoonNames.StatGroup.Table,
		heading = "AT THE TABLE",
		facts = {
			{ label = "MEALS EATEN", value = "12,345" },
			{ label = "PERFECTLY GRILLED", value = "17" },
			{ label = "BURNT", value = "3" },
			{ label = "TOASTS", value = "9" },
			{ label = "BANCHAN REFILLS", value = "12" },
		},
	},
	{
		id = MoonNames.StatGroup.Work,
		heading = "ON SHIFT",
		facts = {
			{ label = "SHIFTS", value = "4" },
			{ label = "TRAYS CARRIED", value = "61" },
			{ label = "DRINKS MIXED", value = "8" },
			{ label = "GUESTS SEATED", value = "20" },
			{ label = "TRACKS PLAYED", value = "15" },
			{ label = "GREAT SETS", value = "2" },
		},
	},
	{
		id = MoonNames.StatGroup.Night,
		heading = "OUT AND ABOUT",
		facts = {
			{ label = "VENUES VISITED", value = "3" },
			{ label = "CELEBRITIES MET", value = "2" },
			{ label = "PHOTOCARDS", value = "6" },
			{ label = "UMBRA FOUND", value = "YES" },
			{ label = "NIGHTS OUT", value = "5" },
		},
	},
}

-- the boards' GOALS (Tabs, PhoneGoals) with the live capture's longest words
local function row(words: string, have: number, need: number, points: number, swap: boolean?): MoonGoalsGrid.Row
	return {
		words = words,
		have = have,
		need = need,
		points = points,
		done = have >= need,
		slot = if swap == true then words else nil,
		swap = swap,
	}
end
local SECTION = GoalsNames.Section
local GOALS: { MoonGoalsGrid.Section } = {
	{
		id = SECTION.First,
		words = "FIRST NIGHT",
		bonus = 100,
		rows = {
			row("SIT AND ORDER", 1, 1, 20),
			row("EAT A MEAL", 1, 1, 20),
			row("RAISE A TOAST", 0, 1, 20),
			row("BUY YOUR FIRST ITEM", 0, 1, 20),
			row("WORK YOUR FIRST SHIFT", 0, 1, 30),
			row("FIND ECLIPSE", 0, 1, 30),
		},
	},
	{
		id = SECTION.Tonight,
		words = "TONIGHT",
		bonus = 50,
		rows = {
			row("TOAST WITH 3 PEOPLE", 0, 1, 20, true),
			row("GRILL 6 PIECES PERFECTLY", 2, 6, 30, true),
			row("SEE THE SKY GARDEN AT NIGHT", 0, 1, 20, true),
		},
	},
	{
		id = SECTION.Week,
		words = "THIS WEEK",
		bonus = 150,
		rows = {
			row("WORK 3 SHIFTS", 1, 3, 60),
			row("EAT 6 MEALS", 4, 6, 60),
			row("VISIT 4 VENUES IN ONE NIGHT", 2, 4, 60),
			row("COLLECT A NEW PHOTOCARD", 0, 1, 60),
			row("COOK 3 PERFECT DISHES", 0, 3, 60),
		},
	},
	{ id = SECTION.Nights, words = "NIGHTS OUT", rows = { row("NEXT AT 7 NIGHTS", 5, 7, 100) } },
}
local WORDS: MoonGoalsGrid.Words = GoalsConfig.Words
-- a text's width at a size (MoonTabFit's measure, by px)
local function wordWidth(text: string, px: number): number
	return widthAt(text, px)
end
-- an amount as Amount draws it (the coin form while Kit's coin id is set)
local function amountWidth(spec: HudTypes.AmountSpec): number
	local px: number = D[D["Tier" .. spec.tier .. "Size"] .. "TextSize"]
	return HudAmountRules.width(spec, V, px, D.MoonCoinImage ~= "", wordWidth, D)
end
local PLAN: MoonGoalsGrid.Plan = {
	words = WORDS,
	timed = { SECTION.Tonight, SECTION.Week },
	measure = MEASURE,
	amount = amountWidth,
	T = V,
	H = D,
}

-- the board's EVENTS (Tabs, PhoneEvents) while an event is on
local EVENTS: { MoonContentRules.Group } = MoonContentRules.events({
	status = { state = Kit.Events.On, source = Kit.Events.Automatic, ends = Kit.Events.EndsAutomatic },
	venues = {},
	schedule = {
		{ night = "NIGHT 7", when = "TONIGHT", ahead = 0 },
		{ night = "NIGHT 10", when = "TOMORROW", ahead = 1 },
		{ night = "NIGHT 13", when = "IN 2 NIGHTS", ahead = 2 },
	},
	players = "12",
	clock = "22:40",
	weather = "CLEAR",
	crowd = "BUSY",
}, Kit.Events, MoonNames.EventGroup)

type Tab = "STATS" | "EVENTS" | "GOALS"
local TAB: { Stats: Tab, Events: Tab, Goals: Tab } =
	table.freeze({ Stats = "STATS" :: Tab, Events = "EVENTS" :: Tab, Goals = "GOALS" :: Tab })
local TABS: { Tab } = { TAB.Stats, TAB.Events, TAB.Goals }
type Case = {
	screen: ScreenMatrix.Screen,
	mode: MoonLayout.Mode,
	room: MoonTabFit.Room,
	pad: number,
	chrome: number,
	panelRoomW: number,
	panelRoomH: number,
	headerW: number,
}

-- the header's balance at the worst case the boards draw (9,999,999): the coin, then the figure, at text size px
local function balanceAt(px: number): number
	local spec: HudTypes.AmountSpec =
		{ currency = HudNames.Currency.Moon, value = 9999999, tier = HudNames.Tier.Figure }
	return HudAmountRules.width(spec, V, px, true, widthAt, D)
end
-- SAVING OFF's tag (HudChips.tag with its icon): the icon alone in the tag, TightGap, then its words
local SAVING_TAG = { icon = D.LabelTextSize + 2 * D.TagPaddingX, words = measure(V.SavingOff), gap = D.TightGap }

-- the wide header's own width (the balance, the tab track, SAVING OFF), as MoonPanel's headerWidth adds it
local function wideHeader(): number
	local spacing = MoonLayout.trackSpacing(MODE.Wide, V, D)
	local texts: { number } = {}
	for i, tab in string.split(V.Tabs, ",") do
		texts[i] = measure(V["Tab_" .. tab])
	end
	local track = MoonLayout.trackWidth(texts, D.TargetHeight, spacing, spacing.padX)
	local words = balanceAt(D.TitleTextSize)
	local saving = SAVING_TAG.icon + SAVING_TAG.gap + SAVING_TAG.words
	return words + V.HeaderGap + track + V.HeaderGap + saving + 2 * D.PanelPadding
end

-- the panel's room on a screen, as MoonPanel lays it out (wide, with the panel's floor: HeaderMinWidth or the header)
local function caseOf(sc: ScreenMatrix.Screen): Case
	local insets = ScreenMatrix.insets(sc, D, V.TopbarReference)
	local mode = MoonLayout.mode(sc.w, sc.h, D, V)
	if mode == MODE.Wide then
		local p = MoonLayout.panelScale(sc.w, sc.h, D, V)
		local w = MoonLayout.panelWidth(sc.w, sc.h, D, V)
		local h = MoonLayout.fullHeight(sc.h - insets.bottom, insets.top, p, D, V)
		local headerW = wideHeader()
		local floor = math.max(V.HeaderMinWidth, headerW) - 2 * D.PanelPadding
		return {
			screen = sc,
			mode = mode,
			room = MoonTabFit.room(mode, w - 2 * D.PanelPadding, h - V.PanelChrome, floor),
			pad = D.PanelPadding,
			chrome = V.PanelChrome,
			panelRoomW = w,
			panelRoomH = h,
			headerW = headerW,
		}
	end
	local s = MoonLayout.hudScale(sc.h, D)
	local guiW, guiH = sc.w - insets.left - insets.right, sc.h - insets.top - insets.bottom
	local jumpTop = if sc.touch then EdgeSlot.jumpRule(guiW, guiH, Kit.Player).y else nil
	local column = MoonLayout.discColumn(guiW, guiH, s, ALL_DISCS, D, jumpTop)
	local rect = MoonLayout.compact(sc.h, insets, { left = column.left + insets.left, gap = column.gap }, D)
	return {
		screen = sc,
		mode = MODE.Compact,
		room = MoonTabFit.room(
			MODE.Compact,
			rect.width - 2 * COMPACT_INSET,
			rect.height - V.CompactChrome,
			nil,
			EdgeSlot.phone(sc.w, sc.h, D.PhoneShortSide)
		),
		pad = COMPACT_INSET,
		chrome = V.CompactChrome,
		panelRoomW = rect.width,
		panelRoomH = rect.height,
		headerW = 0,
	}
end

-- a fact tab's groups
local function factGroups(tab: Tab): { MoonContentRules.Group }
	return if tab == TAB.Stats then STATS else EVENTS
end

-- a tab's groups' sizes (the same in every room), and GOALS' groups
local function sizesOf(tab: Tab): ({ MoonTabFit.Size }, { MoonGoalsGrid.Group }?)
	local sizes: { MoonTabFit.Size } = {}
	if tab ~= TAB.Goals then
		for i, g in factGroups(tab) do
			sizes[i] = { width = MoonContentRules.factWidth(g, MEASURE, D), height = MoonContentRules.factHeight(g, D) }
		end
		return sizes, nil
	end
	local groups = MoonGoalsGrid.groups(GOALS, PLAN)
	for i, g in groups do
		sizes[i] = { width = g.width, height = g.height }
	end
	return sizes, groups
end

-- a tab's room in a case, as its tab places it: STATS and EVENTS a data tab's (MoonTabFit.dataRoom), GOALS the panel's,
-- each SectionGap clear of the body's right while compact (MoonTabFit.clearRoom)
local function roomOf(tab: Tab, c: Case): MoonTabFit.Room
	local room = if tab == TAB.Goals then c.room else MoonTabFit.dataRoom(c.room, ROOM)
	return MoonTabFit.clearRoom(room, D.SectionGap)
end

-- a tab's declared compact columns, as its tab places them: GOALS' always, STATS' and EVENTS' on a phone room only
local function columnsOf(tab: Tab, room: MoonTabFit.Room): { { number } }?
	if tab == TAB.Goals then
		return MoonGoalsGrid.Compact
	end
	if room.phone ~= true then
		return nil
	end
	local ids: { string } = {}
	for i, g in factGroups(tab) do
		ids[i] = g.id :: string
	end
	local declared = if tab == TAB.Stats then MoonContentRules.Compact.Stats else MoonContentRules.Compact.Events
	return MoonTabFit.columnsOf(ids, declared)
end

local function placeOf(tab: Tab, c: Case): MoonTabFit.Placement
	return MoonTabFit.place((sizesOf(tab)), roomOf(tab, c), GAP, columnsOf(tab, c.room))
end

-- the matrix and the native 1115 x 658 window the desktop GOALS capture was taken at (compact)
local SCREENS: { ScreenMatrix.Screen } = table.clone(ScreenMatrix.Screens)
table.insert(SCREENS, { name = "1115x658 capture", w = 1115, h = 658, touch = false, phone = false, notch = false })

local function overlaps(a: MoonTabFit.Box, b: MoonTabFit.Box): boolean
	return a.x < b.x + b.width - PX_TOL
		and b.x < a.x + a.width - PX_TOL
		and a.y < b.y + b.height - PX_TOL
		and b.y < a.y + a.height - PX_TOL
end

local function where(tab: Tab, c: Case): string
	return string.format("%s at %s (%s)", tab, c.screen.name, c.mode)
end

-- the panel's size for a placement, as MoonPanel takes it from the model: wide, MoonLayout.tabSize's Content rule;
-- compact, the room's width by the content's height
local function panelOf(c: Case, fit: MoonTabFit.Fit): (number, number)
	if c.mode == MODE.Wide then
		return MoonLayout.tabSize(
			SIZING.Content,
			{ width = fit.width + 2 * c.pad, height = fit.height + c.chrome },
			c.headerW,
			{ width = c.panelRoomW, height = c.panelRoomH },
			V
		)
	end
	return c.panelRoomW, MoonLayout.compactHeight(SIZING.Content, fit.height, c.panelRoomH, c.chrome)
end

local function eachCase(fn: (tab: Tab, c: Case, p: MoonTabFit.Placement, fit: MoonTabFit.Fit) -> ())
	for _, sc in SCREENS do
		if sc.h > sc.w then
			continue -- portrait: no board (see the header)
		end
		local c = caseOf(sc)
		for _, tab: Tab in TABS do
			local p = placeOf(tab, c)
			fn(tab, c, p, MoonTabFit.content(p, roomOf(tab, c)))
		end
	end
end

test("no two groups overlap at any matrix size", function()
	eachCase(function(tab, c, p)
		for i, a in p.boxes do
			for j, b in p.boxes do
				assert(i == j or not overlaps(a, b), string.format("%s: groups %d and %d overlap", where(tab, c), i, j))
			end
		end
	end)
end)

test("every group stands inside the panel's content box; past its room's height the body scrolls", function()
	eachCase(function(tab, c, p, fit)
		local w, h = panelOf(c, fit)
		local innerW, innerH = w - 2 * c.pad, h - c.chrome
		for i, b in p.boxes do
			assert(
				b.x >= -PX_TOL and b.x + b.width <= innerW + PX_TOL,
				string.format(
					"%s: group %d spans %.1f..%.1f across %.1f px",
					where(tab, c),
					i,
					b.x,
					b.x + b.width,
					innerW
				)
			)
			if not fit.scrolls then
				assert(
					b.y + b.height <= innerH + PX_TOL,
					string.format("%s: group %d ends %.1f px down in %.1f", where(tab, c), i, b.y + b.height, innerH)
				)
			end
		end
		assert(h <= c.panelRoomH + PX_TOL, where(tab, c) .. ": the panel is taller than its room")
	end)
end)

test("wide: STATS and EVENTS at the panel's floor, GOALS across the whole panel, as tall as the content", function()
	eachCase(function(tab, c, p, fit)
		if c.mode ~= MODE.Wide then
			return
		end
		local w, h = panelOf(c, fit)
		local want = if tab == TAB.Goals
			then c.panelRoomW
			else math.min(math.max(V.HeaderMinWidth, c.headerW), c.panelRoomW)
		assert(
			math.abs(w - want) <= PX_TOL,
			string.format("%s: the panel is %.1f wide for %.1f", where(tab, c), w, want)
		)
		local tall = math.min(p.height + c.chrome, c.panelRoomH)
		assert(
			math.abs(h - tall) <= PX_TOL,
			string.format("%s: the panel is %.1f tall for %.1f", where(tab, c), h, tall)
		)
		assert(tab ~= TAB.Goals or not fit.scrolls, where(tab, c) .. ": the board's GOALS scrolls a wide panel")
	end)
end)

test(
	"wide: a line is the board's equal columns BlockGap apart, filling its room, none narrower than its content",
	function()
		eachCase(function(tab, c, p)
			if c.mode ~= MODE.Wide then
				return
			end
			local sizes = sizesOf(tab)
			local room = roomOf(tab, c)
			for _, line in p.lines do
				local share = (room.width - (#line - 1) * GAP) / #line
				for k, i in line do
					local b = p.boxes[i]
					assert(b.width >= sizes[i].width - PX_TOL, string.format("%s: group %d narrowed", where(tab, c), i))
					assert(
						math.abs(b.width - share) <= PX_TOL,
						string.format("%s: group %d off its share", where(tab, c), i)
					)
					if k > 1 then
						local prev = p.boxes[line[k - 1]]
						eq(math.floor(b.x - (prev.x + prev.width) + 0.5), GAP, where(tab, c) .. ": the gap")
					end
				end
				local last = p.boxes[line[#line]]
				assert(
					math.abs(last.x + last.width - room.width) <= PX_TOL,
					where(tab, c) .. ": a line short of its room"
				)
			end
			if tab == TAB.Goals then
				eq(#p.lines, 1, where(tab, c) .. ": GOALS' two columns side by side")
				eq(#p.lines[1], 2, where(tab, c) .. ": two columns")
			end
		end)
	end
)

test("wide: a group wider than its share takes its width and an equal share of the spare", function()
	local room = MoonTabFit.room(MODE.Wide, 1000, 500)
	local p = MoonTabFit.place({ { width = 600, height = 10 }, { width = 100, height = 10 } }, room, GAP)
	local spare = (1000 - GAP - 700) / 2
	eq(p.boxes[1].width, 600 + spare, "the wide group")
	eq(p.boxes[2].width, 100 + spare, "the narrow group")
	eq(p.boxes[2].x + p.boxes[2].width, 1000, "the line fills the room")
	local even = MoonTabFit.place({ { width = 300, height = 10 }, { width = 100, height = 10 } }, room, GAP)
	eq(even.boxes[1].width, even.boxes[2].width, "equal columns while every group fits its share")
end)

test(
	"compact: on a phone each tab stands in its board's columns; elsewhere STATS and EVENTS take the Tabs lines",
	function()
		local SG, EG = MoonNames.StatGroup, MoonNames.EventGroup
		local function ids(tab: Tab, column: { number }): string
			local out: { string } = {}
			for _, i in column do
				table.insert(out, factGroups(tab)[i].id :: string)
			end
			return table.concat(out, ",")
		end
		local held = 0
		eachCase(function(tab, c, p)
			if c.mode ~= MODE.Compact then
				return
			end
			if tab == TAB.Goals then
				if c.screen.phone then
					eq(#p.columns, 1, where(tab, c) .. ": one column on a phone (item 191.6)")
					for i, b in p.boxes do
						eq(
							b.width,
							c.room.width - D.SectionGap,
							string.format("%s: group %d the full width less the clear", where(tab, c), i)
						)
					end
				end
				print(string.format("      %s: %d column(s)", where(tab, c), #p.columns))
				return
			end
			if c.room.phone ~= true then
				-- a desktop or tablet compact panel: the Tabs board's lines, never the phone table stretched
				eq(#p.columns, 0, where(tab, c) .. ": no phone columns off a phone")
				local room = roomOf(tab, c)
				local order = 0
				for _, line in p.lines do
					local last = p.boxes[line[#line]]
					assert(
						math.abs(last.x + last.width - room.width) <= PX_TOL,
						where(tab, c) .. ": a line short of its room"
					)
					for _, i in line do
						order += 1
						eq(i, order, where(tab, c) .. ": the groups in order")
					end
				end
				print(string.format("      %s: %d line(s), %d across first", where(tab, c), #p.lines, #p.lines[1]))
				return
			end
			if #p.columns == 1 then
				print("      " .. where(tab, c) .. ": one column (a group wider than its board column's share)")
				return
			end
			held += 1
			eq(#p.columns, 2, where(tab, c) .. ": the board's two columns")
			local first = if tab == TAB.Stats then SG.Table .. "," .. SG.Night else EG.Event .. "," .. EG.Schedule
			local second = if tab == TAB.Stats then SG.Work else EG.Server
			eq(ids(tab, p.columns[1]), first, where(tab, c) .. ": the first column")
			eq(ids(tab, p.columns[2]), second, where(tab, c) .. ": the second column")
		end)
		assert(held > 0, "no compact screen holds a board's two columns")
		eq(#MoonTabFit.columnsOf({ "A", "B" }, { { "B" } }), 1, "an unnamed id joins the last column")
	end
)

-- the phone boards (PhoneStats, PhoneEvents, PhoneGoals) pad the scrolling body's content SectionGap on its right, clear
-- of the scroll bar and the panel's edge; measured against the body's own room, never the tab's cleared one
test("compact: STATS, EVENTS and GOALS end SectionGap clear of the body's right (844 x 390, 667 x 375)", function()
	local seen: { [string]: boolean } = {}
	eachCase(function(tab, c, p)
		if c.mode ~= MODE.Compact then
			eq(MoonTabFit.clearRoom(c.room, D.SectionGap).width, c.room.width, where(tab, c) .. ": wide keeps its room")
			return
		end
		local edge = c.room.width - D.SectionGap
		local right = 0
		for i, b in p.boxes do
			right = math.max(right, b.x + b.width)
			assert(
				b.x + b.width <= edge + PX_TOL,
				string.format("%s: group %d ends at %.1f, past %.1f", where(tab, c), i, b.x + b.width, edge)
			)
		end
		assert(
			math.abs(right - edge) <= PX_TOL,
			string.format("%s: content ends at %.1f for %.1f", where(tab, c), right, edge)
		)
		assert(math.abs(p.width - edge) <= PX_TOL, where(tab, c) .. ": the content's width")
		seen[string.format("%s %dx%d", tab, c.screen.w, c.screen.h)] = true
	end)
	for _, tab in TABS do
		for _, size in { "844x390", "667x375" } do
			assert(seen[tab .. " " .. size], tab .. " at " .. size .. " not checked")
		end
	end
end)

test(
	"GOALS: every goal an action row with its count and reward, on one pitch, its values on its group's edges",
	function()
		for _, g in MoonGoalsGrid.groups(GOALS, PLAN) do
			for _, rows in g.rows do
				for _, spec in rows do
					assert(spec.action ~= nil or spec.tag ~= nil or spec.amount ~= nil, spec.name .. ": an empty row")
					eq(HudListRules.kind(spec), HudListRules.Kind.Action, spec.name .. ": drawn as an action row")
					if spec.action == nil and spec.tag == nil then
						assert(spec.count ~= nil and spec.amount ~= nil, spec.name .. ": its count and reward")
					end
					eq(HudListRules.rowHeight(spec, D), D.ButtonHeight, spec.name .. ": the one pitch")
					local w, fixed = MoonGoalsGrid.rowWidth(spec, g.columns, MEASURE, V)
					assert(w <= g.width and fixed <= g.fixed, spec.name .. ": wider than its group")
				end
			end
		end
		local tonight = MoonGoalsGrid.rows(GOALS[2], WORDS, false)
		local title, gap = HudListRules.titleHeight(D), D.RowGap
		eq(MoonGoalsGrid.sectionHeight(tonight, D), title + gap + 3 * D.ButtonHeight + 2 * gap, "TONIGHT, flush")
		eq(MoonGoalsGrid.sectionGap(D), D.BlockGap, "sections BlockGap apart")
		eq(
			MoonGoalsGrid.groupHeight({ tonight }, D),
			MoonGoalsGrid.sectionHeight(tonight, D) + HudListRules.outset(D),
			"room under the last list for its focus ring"
		)
	end
)

-- item 191.6: every real goal name, in its group's placed box, comes back whole from HudTypeRules.fit (a tier down at
-- most) on the phones and every wide screen
test("GOALS: no real goal name cuts at 844 x 390, 667 x 375, 640 x 360 or any wide screen", function()
	local function pxOf(tier: HudNames.Tier): number
		return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
	end
	local checked = 0
	eachCase(function(tab, c, p)
		local phone = c.screen.phone
		if tab ~= TAB.Goals or (c.mode ~= MODE.Wide and not phone) then
			return
		end
		local _, groups = sizesOf(tab)
		for i, g in groups :: { MoonGoalsGrid.Group } do
			for _, rows in g.rows do
				for _, spec in rows do
					local room = p.boxes[i].width - g.fixed
					local _, shown = HudTypeRules.fit(MoonGoalsGrid.Tier.Words, spec.name, room, wordWidth, pxOf)
					eq(shown, spec.name, where(tab, c) .. ": " .. spec.name .. " in " .. math.floor(room) .. " px")
					checked += 1
				end
			end
		end
	end)
	assert(checked > 0, "no name checked")
end)

-- item 185: the compact header (the balance, the tab track, SAVING OFF) at Montserrat's widths stays inside the
-- panel, and on the phone boards' 844 x 390 the track without SAVING OFF shows every tab without scrolling
test("the compact header fits inside the panel; at 844 x 390 the whole tab track shows", function()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local texts: { number } = {}
	for i, tab in string.split(V.Tabs, ",") do
		texts[i] = measure(V["Tab_" .. tab])
	end
	local words = balanceAt(V.CompactFigureSize)
	local saving = SAVING_TAG
	for _, sc in SCREENS do
		local c = caseOf(sc)
		if sc.h > sc.w or c.mode ~= MODE.Compact then
			continue -- portrait has no board; wide headers have their own width (wideHeader)
		end
		local room = c.panelRoomW - 2 * COMPACT_INSET
		local fit = MoonLayout.headerFit({
			room = room,
			words = words,
			gap = V.CompactHeaderGap,
			texts = texts,
			height = D.TargetHeight,
			spacing = spacing,
			saving = saving,
		})
		eq(fit.saving, MoonLayout.Saving.Words, sc.name .. ": SAVING OFF shows its words (the boards' Tag)")
		local savingW = saving.icon + saving.gap + saving.words
		local used = words + V.CompactHeaderGap + fit.track + V.CompactHeaderGap + savingW
		assert(used <= room + PX_TOL, string.format("%s: the header takes %.1f of %.1f px", sc.name, used, room))
		print(
			string.format(
				"      %s: header room %.1f, track %.1f%s",
				sc.name,
				room,
				fit.track,
				if fit.scrolls then " (scrolls)" else ""
			)
		)
		if sc.w == 844 then
			-- the browse boards (PhoneShop, PhoneStats: no SAVING OFF) show the track whole; with SAVING OFF and the
			-- worst balance it may scroll (PhoneStats' and PhoneGoals' worst case)
			-- the boards' tabs: the food client's WRAPS tab (brief 74) and the sky car's VIP tab (brief 69 item 62) come
			-- after them and the track scrolls to them
			local boards: { number } = {}
			for i, tab in string.split(V.Tabs, ",") do
				if tab ~= MoonNames.Tab.Vip and tab ~= MoonNames.Tab.Wraps then
					table.insert(boards, texts[i])
				end
			end
			local plain = MoonLayout.headerFit({
				room = room,
				words = words,
				gap = V.CompactHeaderGap,
				texts = boards,
				height = D.TargetHeight,
				spacing = spacing,
			})
			assert(not plain.scrolls, sc.name .. ": the tab track scrolls where the phone boards show it whole")
		end
	end
end)

-- the g2 r3 captures at 667 x 375 (MOON's disc alone on a phone, item 186.1): SAVING OFF showed its warn ring alone
-- beside a track of equal slots; the boards' Tag (PhoneStats, PhoneGoals) keeps its words. The g2 batch-E capture at
-- 667 x 375: the tabs squeezed to 11 to 15 px text to text where the boards keep 2 CompactTabPaddingX + the gap; the
-- tabs keep their spacing whatever the balance and however many discs stand on the rail, and a track wider than its
-- region scrolls
test("SAVING OFF keeps its words on every compact header; the tabs keep the boards' spacing", function()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local texts: { number } = {}
	for i, tab in string.split(V.Tabs, ",") do
		texts[i] = measure(V["Tab_" .. tab])
	end
	for _, sc in SCREENS do
		if sc.h > sc.w or MoonLayout.mode(sc.w, sc.h, D, V) ~= MODE.Compact then
			continue
		end
		local insets = ScreenMatrix.insets(sc, D, V.TopbarReference)
		local s = MoonLayout.hudScale(sc.h, D)
		local guiW, guiH = sc.w - insets.left - insets.right, sc.h - insets.top - insets.bottom
		local jumpTop = if sc.touch then EdgeSlot.jumpRule(guiW, guiH, Kit.Player).y else nil
		local phone = EdgeSlot.phone(sc.w, sc.h, D.PhoneShortSide)
		for _, count in { 1, ALL_DISCS } do
			local column = MoonLayout.discColumn(guiW, guiH, s, count, D, jumpTop, nil, phone)
			local rect = MoonLayout.compact(sc.h, insets, { left = column.left + insets.left, gap = column.gap }, D)
			for _, balance in { 135, 9999999 } do
				local spec: HudTypes.AmountSpec =
					{ currency = HudNames.Currency.Moon, value = balance, tier = HudNames.Tier.Figure }
				local what = string.format("%s, %d disc(s), balance %d", sc.name, count, balance)
				local fit = MoonLayout.headerFit({
					room = rect.width - 2 * COMPACT_INSET,
					words = HudAmountRules.width(spec, V, V.CompactFigureSize, true, widthAt, D),
					gap = V.CompactHeaderGap,
					texts = texts,
					height = D.TargetHeight,
					spacing = spacing,
					saving = SAVING_TAG,
				})
				eq(fit.saving, MoonLayout.Saving.Words, what .. ": SAVING OFF's words")
				local natural = MoonLayout.trackWidth(texts, D.TargetHeight, spacing, spacing.padX)
				eq(
					fit.scrolls,
					natural > fit.track,
					what .. ": the track scrolls exactly when it is wider than its region"
				)
				-- the drawn tabs keep CompactTabPaddingX and the gap however narrow the region (the boards' 18)
				local bare = MoonLayout.scrollTrack(spacing, fit.track)
				eq(bare.padX, V.CompactTabPaddingX, what .. ": the tabs' padding")
				eq(bare.gap, spacing.gap, what .. ": the gap between tabs")
				if count == 1 and balance == 135 then
					print(
						string.format(
							"      %s: track %.1f%s",
							what,
							fit.track,
							if fit.scrolls then " (scrolls)" else ""
						)
					)
				end
			end
		end
	end
end)

test("a placement's key changes with its boxes; the first room is the widest panel's (wide) or the body's", function()
	local room = MoonTabFit.room(MODE.Wide, 500, 500)
	local a = MoonTabFit.place({ { width = 100, height = 50 }, { width = 300, height = 60 } }, room, GAP)
	local b = MoonTabFit.place({ { width = 100, height = 50 }, { width = 310, height = 60 } }, room, GAP)
	eq(MoonTabFit.key(a) == MoonTabFit.key(a), true, "the same placement")
	eq(MoonTabFit.key(a) == MoonTabFit.key(b), false, "a wider group")
	local wide = MoonTabFit.firstRoom(MODE.Wide, 0, 0, ROOM)
	eq(wide.width, V.PanelWidthMax - 2 * V.PanelPadding, "wide width")
	eq(wide.height, V.PanelHeightFull - V.PanelChrome, "wide height")
	local compact = MoonTabFit.firstRoom(MODE.Compact, 600, 200, ROOM)
	eq(compact.width, 600 - 2 * COMPACT_INSET, "compact width: inside the content inset (CompactPadding in the ring)")
	eq(compact.height, 200, "compact height")
end)

test("the content starts at the body's top, the edge line's PaneGap above it (the boards' 12 px)", function()
	local p = MoonTabFit.place({ { width = 100, height = 50 } }, MoonTabFit.room(MODE.Wide, 500, 500), GAP)
	eq(p.boxes[1].y, 0, "the first line at the top")
	eq(p.height, 50, "the content's height")
	local floor = MoonTabFit.dataRoom(MoonTabFit.room(MODE.Wide, 1128, 500, 908), ROOM)
	eq(floor.width, 908, "a data tab's wide room: the panel's floor")
	local first = MoonTabFit.dataRoom(MoonTabFit.room(MODE.Wide, 1128, 500), ROOM)
	eq(first.width, V.HeaderMinWidth - 2 * V.PanelPadding, "with no floor yet: HeaderMinWidth inside the padding")
end)

-- the capture run's small phone, 667 x 375 (the matrix's mouse and phone screens of that size)
local SMALL_PHONE = { w = 667, h = 375 }

-- every balance width the header shows: each count of digits at its narrowest (1, 11, 111 ...) and widest (9, 99,
-- 999 ...) up to 9,999,999, and one in millions (MoonLayout.figure's FigureCompactFormat)
local BALANCES: { number } = {}
for digits = 1, 7 do
	table.insert(BALANCES, (10 ^ digits - 1) / 9)
	table.insert(BALANCES, 10 ^ digits - 1)
end
table.insert(BALANCES, 2 * V.FigureCompactFrom)

-- the tab track's model as MoonPanel draws it: each tab's word box in the house's whole-px rule (HudTypeRules.box)
local function tabTexts(): { number }
	local texts: { number } = {}
	for i, tab in string.split(V.Tabs, ",") do
		texts[i] = HudTypeRules.box(V["Tab_" .. tab], D.LabelTextSize, HudFontMetrics.width)
	end
	return texts
end

-- a scrolling track's view and canvas as MoonPanel draws them: the bare track inside its region's line
-- (MoonLayout.scrollTrack), the view MoonScrollRules.trackView's, the canvas the model's width
local function trackModel(texts: { number }, region: number): (MoonLayout.TrackSpacing, number, number, number)
	local bare, room = MoonLayout.scrollTrack(MoonLayout.trackSpacing(MODE.Compact, V, D), region)
	local view = MoonScrollRules.trackView(texts, D.TargetHeight, bare, bare.padX, room, V.ScrollFade)
	return bare, room, view, MoonLayout.trackWidth(texts, D.TargetHeight, bare, bare.padX)
end

-- tab `i` selected from scroll `from`: the scroll MoonPanel takes (MoonScrollRules.trackScroll), and whether the tab
-- lies whole and clear of each fade that shows and each faded end cuts a tab's words
local function selectedOk(
	texts: { number },
	bare: MoonLayout.TrackSpacing,
	view: number,
	canvas: number,
	i: number,
	from: number
): (boolean, string)
	local h = D.TargetHeight
	local x = MoonScrollRules.trackScroll(from, texts, h, bare, bare.padX, i, view, V.ScrollFade)
	local left, right = MoonScrollRules.tabSpan(texts, h, bare, bare.padX, i)
	local start, finish = MoonParts.fades(x, canvas, view)
	local clearFrom = x + (if start then V.ScrollFade else 0)
	local clearTo = x + view - (if finish then V.ScrollFade else 0)
	local whole = left >= clearFrom - PX_TOL and right <= clearTo + PX_TOL
	local cut = MoonScrollRules.cutsWords(x, view, texts, h, bare, bare.padX, V.ScrollFade)
	return whole and cut,
		string.format(
			"tab %d spans %.1f..%.1f at scroll %.1f, the clear view %.1f..%.1f, cut %s",
			i,
			left,
			right,
			x,
			clearFrom,
			clearTo,
			tostring(cut)
		)
end

-- item 185 and board-check's capture run 4 (GOALS cut flat at the track's end at 667 x 375): on the 667 x 375 header
-- at Montserrat's widths, with SAVING OFF and without, every tab when selected lies whole in the track's view and clear
-- of the fade at each end where more lies past, whether the track stood at its start or its end
test("the selected tab lies fully inside the track at 667 x 375", function()
	local texts = tabTexts()
	local words = balanceAt(V.CompactFigureSize)
	local checked, flushCut = 0, 0
	for _, sc in SCREENS do
		if sc.w ~= SMALL_PHONE.w or sc.h ~= SMALL_PHONE.h then
			continue
		end
		local c = caseOf(sc)
		for _, withSaving in { true, false } do
			local fit = MoonLayout.headerFit({
				room = c.panelRoomW - 2 * COMPACT_INSET,
				words = words,
				gap = V.CompactHeaderGap,
				texts = texts,
				height = D.TargetHeight,
				spacing = MoonLayout.trackSpacing(MODE.Compact, V, D),
				saving = if withSaving then SAVING_TAG else nil,
			})
			local bare, _, view, canvas = trackModel(texts, fit.track)
			for i in texts do
				for _, from in { 0, math.max(0, canvas - view) } do
					local ok, what = selectedOk(texts, bare, view, canvas, i, from)
					assert(ok, sc.name .. ": " .. what)
					-- the plain rule (the tab's edge flush with the view's) left a tab under a fade or cut
					local left, right = MoonScrollRules.tabSpan(texts, D.TargetHeight, bare, bare.padX, i)
					local flush = if right > from + view then right - view elseif left < from then left else from
					local fs, ff = MoonParts.fades(flush, canvas, view)
					if
						(ff and right > flush + view - V.ScrollFade + PX_TOL)
						or (fs and left < flush + V.ScrollFade - PX_TOL)
					then
						flushCut += 1
					end
					checked += 1
				end
			end
		end
	end
	assert(checked > 0, "no 667 x 375 header checked")
	assert(flushCut > 0, "the 667 x 375 track never scrolls a tab to an end where a fade shows: the case is gone")
end)

-- item 196.1, the g2 r5 capture at 667 x 375 with a 99,999 balance: the scrolling track's view ended in the padding
-- after GOALS, EVENTS' words only under the fade's dense end, so the player saw an empty well and no next tab. Across
-- every compact header (every balance width from 1 to 9,999,999, SAVING OFF and not, MOON's disc alone and every disc)
-- the region's view cuts a tab's words at each faded end at the track's start and its end (MoonScrollRules.trackView
-- never falls back), and every tab, selected from either end, shows whole and clear of the fades with each faded end
-- cutting a tab's words (MoonScrollRules.trackScroll), so every tab is reachable and the next one always shows cut
test("the scrolling tab track's faded ends always cut a tab's words, at every balance width", function()
	local texts = tabTexts()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local h = D.TargetHeight
	local checked, plainFails = 0, 0
	for _, sc in SCREENS do
		if sc.h > sc.w or MoonLayout.mode(sc.w, sc.h, D, V) ~= MODE.Compact then
			continue
		end
		local insets = ScreenMatrix.insets(sc, D, V.TopbarReference)
		local s = MoonLayout.hudScale(sc.h, D)
		local guiW, guiH = sc.w - insets.left - insets.right, sc.h - insets.top - insets.bottom
		local jumpTop = if sc.touch then EdgeSlot.jumpRule(guiW, guiH, Kit.Player).y else nil
		local phone = EdgeSlot.phone(sc.w, sc.h, D.PhoneShortSide)
		for _, count in { 1, ALL_DISCS } do
			local column = MoonLayout.discColumn(guiW, guiH, s, count, D, jumpTop, nil, phone)
			local rect = MoonLayout.compact(sc.h, insets, { left = column.left + insets.left, gap = column.gap }, D)
			for _, balance in BALANCES do
				local spec: HudTypes.AmountSpec =
					{ currency = HudNames.Currency.Moon, value = balance, tier = HudNames.Tier.Figure }
				local words = HudAmountRules.width(spec, V, V.CompactFigureSize, true, widthAt, D)
				for _, withSaving in { true, false } do
					local saving: MoonLayout.SavingParts? = if withSaving then SAVING_TAG else nil
					local fit = MoonLayout.headerFit({
						room = rect.width - 2 * COMPACT_INSET,
						words = words,
						gap = V.CompactHeaderGap,
						texts = texts,
						height = h,
						spacing = spacing,
						saving = saving,
					})
					if not fit.scrolls then
						continue
					end
					local what = string.format("%s, %d disc(s), balance %d", sc.name, count, balance)
					local bare, room, view, canvas = trackModel(texts, fit.track)
					assert(view <= room, what .. ": the view past its region")
					eq(
						MoonScrollRules.cutsWords(0, view, texts, h, bare, bare.padX, V.ScrollFade),
						true,
						what .. ": at its start"
					)
					eq(
						MoonScrollRules.cutsWords(canvas - view, view, texts, h, bare, bare.padX, V.ScrollFade),
						true,
						what .. ": at its end"
					)
					if not MoonScrollRules.cutsWords(0, room, texts, h, bare, bare.padX, V.ScrollFade) then
						plainFails += 1
					end
					for i in texts do
						for _, from in { 0, canvas - view } do
							local ok, why = selectedOk(texts, bare, view, canvas, i, from)
							assert(ok, what .. ": " .. why)
							checked += 1
						end
					end
				end
			end
		end
	end
	assert(checked > 0, "no scrolling compact header checked")
	assert(plainFails > 0, "the region's whole room always cuts a tab's words: the 99,999 capture's case is gone")
end)

-- the cut rule on its own, over every region a compact header can give the track (px by px, from the narrowest the
-- size matrix gives to the track's own width): the view never falls back and every tab selected from either end shows
-- whole with each faded end cutting a tab's words
test("the cut rule holds at every region width", function()
	local texts = tabTexts()
	local _, _, _, canvas = trackModel(texts, 0)
	local checked = 0
	for region = math.floor(canvas / 2), math.ceil(canvas) do
		local bare, _, view = trackModel(texts, region)
		local h = D.TargetHeight
		local what = "region " .. region
		eq(MoonScrollRules.cutsWords(0, view, texts, h, bare, bare.padX, V.ScrollFade), true, what .. ": at its start")
		eq(
			MoonScrollRules.cutsWords(canvas - view, view, texts, h, bare, bare.padX, V.ScrollFade),
			true,
			what .. ": at its end"
		)
		for i in texts do
			for _, from in { 0, math.max(0, canvas - view) } do
				local ok, why = selectedOk(texts, bare, view, canvas, i, from)
				assert(ok, what .. ": " .. why)
				checked += 1
			end
		end
	end
	assert(checked > 0, "no region checked")
end)

-- The tab track at 844 x 390 with the food client's WRAPS tab (brief 74) and the sky car's VIP tab (brief 69 item 62:
-- VIP is the last tab; the counts come from Kit's tab list and MoonNames, no literal). The phone boards draw the
-- track without them, whole; with them the track scrolls and VIP is its last, scrolled-to tab. It catches: the track
-- showing all of its tabs at 844 x 390 (VIP squeezed in, or the scroll never reached), the boards' tabs no longer
-- fitting whole, VIP not the last tab, and VIP selected out of view or under the end fade or with the fade cutting no
-- tab's words (the case the other tests cover only from the tabs they pick)
test(
	"844 x 390: the full track with VIP scrolls, the boards' track fits whole, and VIP selected shows clear of the fade",
	function()
		local texts = tabTexts()
		local names = string.split(V.Tabs, ",")
		local last = #names
		eq(names[last], MoonNames.Tab.Vip, "VIP is the last tab")
		local boards: { number } = {}
		for i, tab in names do
			if tab ~= MoonNames.Tab.Vip and tab ~= MoonNames.Tab.Wraps then
				table.insert(boards, texts[i])
			end
		end
		eq(#boards, last - 2, "the boards' tabs are every tab but WRAPS and VIP")
		local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
		local words = balanceAt(V.CompactFigureSize)
		local checked = 0
		for _, sc in SCREENS do
			if sc.w ~= 844 or sc.h ~= 390 then
				continue
			end
			local c = caseOf(sc)
			if c.mode ~= MODE.Compact then
				continue
			end
			local function headerOf(list: { number }): MoonLayout.HeaderFit
				return MoonLayout.headerFit({
					room = c.panelRoomW - 2 * COMPACT_INSET,
					words = words,
					gap = V.CompactHeaderGap,
					texts = list,
					height = D.TargetHeight,
					spacing = spacing,
				})
			end
			eq(headerOf(boards).scrolls, false, sc.name .. ": the boards' tabs fit whole")
			local fit = headerOf(texts)
			eq(fit.scrolls, true, sc.name .. ": the track with VIP scrolls")
			local bare, _, view, canvas = trackModel(texts, fit.track)
			for _, from in { 0, math.max(0, canvas - view) } do
				local ok, why = selectedOk(texts, bare, view, canvas, last, from)
				assert(ok, sc.name .. ", VIP selected from " .. from .. ": " .. why)
				checked += 1
			end
			eq(
				MoonScrollRules.cutsWords(canvas - view, view, texts, D.TargetHeight, bare, bare.padX, V.ScrollFade),
				true,
				sc.name .. ": the faded end cuts a tab's words"
			)
		end
		assert(checked > 0, "no 844 x 390 screen checked")
	end
)

-- board-check's capture run 4 (STATS' OUT AND ABOUT cut through its letters at 667 x 375): the compact STATS body as
-- MoonPanel sizes it, scrolled from its top to its end; at each scroll the titles shown are whole, a title partly past
-- either edge is hidden, and at the top the body's bottom edge does cross a title
test("a heading row at a scroll edge is never partly shown (STATS at 667 x 375)", function()
	local title = HudListRules.titleHeight(D)
	local crossed = 0
	for _, sc in SCREENS do
		if sc.w ~= SMALL_PHONE.w or sc.h ~= SMALL_PHONE.h then
			continue
		end
		local c = caseOf(sc)
		local p = placeOf(TAB.Stats, c)
		local fit = MoonTabFit.content(p, c.room)
		local window = MoonLayout.compactHeight(SIZING.Content, fit.height, c.panelRoomH, c.chrome) - c.chrome
		local last = math.max(0, p.height - window)
		local scroll = 0
		while true do
			for i, box in p.boxes do
				local top = box.y - scroll
				local shows = MoonScrollRules.headingShows(top, title, 0, window)
				local whole = top >= 0 and top + title <= window
				local partly = not whole and top < window and top + title > 0
				eq(shows, whole, string.format("%s: title %d at %.1f in %.1f", sc.name, i, top, window))
				if partly and scroll == 0 then
					crossed += 1
				end
			end
			if scroll >= last then
				break
			end
			scroll = math.min(last, scroll + D.Unit)
		end
	end
	assert(crossed > 0, "at its top the 667 x 375 STATS body crosses no title: the capture's case is gone")
end)

test("the ladder: more room between groups than inside them", function()
	assert(GAP > D.SectionGap, "a group gap no larger than a section gap")
	assert(D.SectionGap > D.RowGap, "a section gap no larger than a row gap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
