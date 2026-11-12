--!strict
-- Offline tests for the content-sized MOON tabs' screen space (brief 61 items 176, 177, 185 and 189): STATS and GOALS stood
-- in the panel's room by studio/player/client/MoonTabFit.luau, their groups' sizes from MoonContentRules and
-- MoonGoalsGrid, on Kit's values, at every size of studio/player/tests/screen_matrix.luau (every disc present, touch
-- over the jump button). Text widths are MoonTabFit.measure's (HudFontMetrics: the engine's own advances), the same the
-- tabs read, never an estimate.
-- The failures it catches, per tab and screen:
--   - two groups, or a group and a divider, overlap;
--   - a group stands outside the panel's content box: across (OUT AND ABOUT's values cut off past a phone panel's edge,
--     item 185), or down without the body scrolling (GOALS run below the panel with no scroll);
--   - empty room: a wide panel larger than its content (or its header's floor), a wide line that doesn't fill its room
--     with its groups BlockGap apart (the Tabs board; STATS in the 880 px floor, GOALS across the 1168 px panel), or a
--     compact line that leaves a dead column at its right while its gaps are under ContentGroupGapMost;
--   - a GOALS name that would step down or cut on a desktop screen (item 189.3: the real names fit at the board width);
--   - columns past their content: a compact line's groups wider than their content, or spread further apart than
--     ContentGroupGapMost (STATS' three groups across a 1115 x 658 panel);
--   - a GOALS row that loses its count or reward (every goal an action row, THIS WEEK's and FIRST NIGHT's too), off the
--     one pitch (item 189.1: every row ButtonHeight, RowGap apart), or a value column that ends short of its group's
--     right edge;
--   - the content less than BlockGap under the header while wide (STATS; GOALS takes the board's PaneGap, unled);
--   - a scrolling tab track that leaves its selected tab out of view.
-- The portrait phone (390 x 844) is left out: there the compact panel beside the disc column has about 160 px across, under
-- a GOALS row's fixed parts, and no board draws the MOON panel in portrait (an open question for the builder).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_tab_fit.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EdgeSlot = require("../client/EdgeSlot")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudListRules = require("../client/HudListRules")
local HudNames = require("../client/HudNames")
local GoalsConfig = require("../../services/ReplicatedStorage/DalbitGoals/GoalsConfig")
local GoalsNames = require("../../services/ReplicatedStorage/DalbitGoals/GoalsNames")
local KitArg = require("./kit_arg")
local MoonContentRules = require("../client/MoonContentRules")
local MoonGoalsGrid = require("../client/MoonGoalsGrid")
local MoonLayout = require("../client/MoonLayout")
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
local PLAN: MoonGoalsGrid.Plan = {
	words = WORDS,
	timed = { SECTION.Tonight, SECTION.Week },
	amounts = V,
	measure = MEASURE,
	T = V,
	H = D,
}

type Tab = "STATS" | "GOALS"
local TAB: { Stats: Tab, Goals: Tab } = table.freeze({ Stats = "STATS" :: Tab, Goals = "GOALS" :: Tab })
local TABS: { Tab } = { TAB.Stats, TAB.Goals }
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

-- the wide header's own width (MOON, the figure, the tab track, SAVING OFF), as MoonPanel's headerWidth adds it
local function wideHeader(): number
	local spacing = MoonLayout.trackSpacing(MODE.Wide, V, D)
	local texts: { number } = {}
	for i, tab in string.split(V.Tabs, ",") do
		texts[i] = measure(V["Tab_" .. tab])
	end
	local track = MoonLayout.trackWidth(texts, D.TargetHeight, spacing, spacing.padX)
	local words = measure(V.ButtonText) + D.SectionGap + widthAt("9,999,999", D.TitleTextSize)
	local saving = D.IconMedium + D.RowGap + measure(V.SavingOff)
	return words + V.HeaderGap + track + V.HeaderGap + saving + 2 * D.PanelPadding
end

-- the panel's room on a screen, as MoonPanel lays it out
local function caseOf(sc: ScreenMatrix.Screen): Case
	local insets = ScreenMatrix.insets(sc, D, V.TopbarReference)
	local mode = MoonLayout.mode(sc.w, sc.h, D, V)
	if mode == MODE.Wide then
		local p = MoonLayout.panelScale(sc.w, sc.h, D, V)
		local w = MoonLayout.panelWidth(sc.w, sc.h, D, V)
		local h = MoonLayout.fullHeight(sc.h - insets.bottom, insets.top, p, D, V)
		return {
			screen = sc,
			mode = mode,
			room = MoonTabFit.room(mode, w - 2 * D.PanelPadding, h - V.PanelChrome, ROOM),
			pad = D.PanelPadding,
			chrome = V.PanelChrome,
			panelRoomW = w,
			panelRoomH = h,
			headerW = wideHeader(),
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
		room = MoonTabFit.room(MODE.Compact, rect.width - 2 * V.CompactPadding, rect.height - V.CompactChrome, ROOM),
		pad = V.CompactPadding,
		chrome = V.CompactChrome,
		panelRoomW = rect.width,
		panelRoomH = rect.height,
		headerW = 0,
	}
end

-- a tab's groups' sizes (the same in every room)
local function sizesOf(tab: Tab): ({ MoonTabFit.Size }, { MoonGoalsGrid.Group }?)
	local sizes: { MoonTabFit.Size } = {}
	if tab == TAB.Stats then
		for i, g in STATS do
			sizes[i] =
				{ width = MoonContentRules.factWidth(g, MEASURE, D.RowGap), height = MoonContentRules.factHeight(g, D) }
		end
		return sizes, nil
	end
	local groups = MoonGoalsGrid.groups(GOALS, PLAN)
	for i, g in groups do
		sizes[i] = { width = g.width, height = g.height }
	end
	return sizes, groups
end

-- a tab's room in a case: STATS a data tab's (MoonTabFit.dataRoom), GOALS the panel's with no lead (MoonTabFit.unled)
local function roomOf(tab: Tab, c: Case): MoonTabFit.Room
	return if tab == TAB.Stats then MoonTabFit.dataRoom(c.room, ROOM) else MoonTabFit.unled(c.room)
end

-- the matrix and the native 1115 x 658 window the desktop GOALS capture and board-check's FAIL were taken at (compact)
local SCREENS: { ScreenMatrix.Screen } = table.clone(ScreenMatrix.Screens)
table.insert(SCREENS, { name = "1115x658 capture", w = 1115, h = 658, touch = false, phone = false, notch = false })

-- the tabs' gaps (MoonStatsTab's and MoonGoalsTab's): a wide line filled, BlockGap apart
local GAPS: MoonTabFit.Gaps =
	{ across = V.ContentGroupGap, most = V.ContentGroupGapMost, down = D.BlockGap, fill = D.BlockGap }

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
			continue -- portrait: no board yet (see the header)
		end
		local c = caseOf(sc)
		for _, tab: Tab in TABS do
			local sizes, goals = sizesOf(tab)
			local room = roomOf(tab, c)
			local p = MoonTabFit.place(sizes, room, GAPS)
			for i, b in p.boxes do
				if b.width < sizes[i].width - PX_TOL then
					-- a narrowed group: only its words give way (GOALS' fixed parts all stand)
					if goals ~= nil then
						assert(
							goals[i].fixed <= b.width,
							string.format("%s: group %d's fixed parts overflow its %.1f px", where(tab, c), i, b.width)
						)
						-- item 186.3: a name steps down one tier before it is cut; what is still cut there
						local cut = 0
						for _, rows in goals[i].rows do
							for _, spec in rows do
								local w = MoonGoalsGrid.rowWidth(spec, goals[i].columns, MEASURE, V)
								local down = w
									- MEASURE(spec.name, MoonGoalsGrid.Tier.Words)
									+ MEASURE(spec.name, HudNames.Tier.Heading)
								cut = math.max(cut, down - b.width)
							end
						end
						print(
							string.format("      %s: group %d cut %.1f px at the HEADING tier", where(tab, c), i, cut)
						)
					end
					print(
						string.format(
							"      %s: group %d narrowed by %.1f px",
							where(tab, c),
							i,
							sizes[i].width - b.width
						)
					)
				end
			end
			fn(tab, c, p, MoonTabFit.content(p, room))
		end
	end
end

test("no two groups overlap, and no divider crosses a group, at every matrix size", function()
	eachCase(function(tab, c, p)
		for i, a in p.boxes do
			for j, b in p.boxes do
				assert(i == j or not overlaps(a, b), string.format("%s: groups %d and %d overlap", where(tab, c), i, j))
			end
			for _, d in p.dividers do
				local across = d.x > a.x + PX_TOL and d.x < a.x + a.width - PX_TOL
				local inside = across and d.y < a.y + a.height and a.y < d.y + d.height
				assert(not inside, string.format("%s: a divider crosses group %d", where(tab, c), i))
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

test(
	"a wide panel is its content's size up to its room; a compact line's groups are content wide, spread at most the cap",
	function()
		eachCase(function(tab, c, p, fit)
			local w, h = panelOf(c, fit)
			if c.mode == MODE.Wide then
				local want = math.max(V.HeaderMinWidth, c.headerW, p.width + 2 * c.pad)
				assert(
					math.abs(w - math.min(want, c.panelRoomW)) <= PX_TOL,
					string.format("%s: the panel is %.1f wide for %.1f", where(tab, c), w, want)
				)
				-- as tall as its content up to its room, then the body scrolls (item 189.2)
				local tall = math.min(p.height + c.chrome, c.panelRoomH)
				assert(
					math.abs(h - tall) <= PX_TOL,
					string.format("%s: the panel is %.1f tall for %.1f", where(tab, c), h, tall)
				)
				-- the Tabs board's GOALS (its worst case: TONIGHT's three and THIS WEEK's five) fits a wide panel whole
				assert(tab ~= TAB.Goals or not fit.scrolls, where(tab, c) .. ": the board's GOALS scrolls")
				return
			end
			local sizes = sizesOf(tab)
			for _, line in p.lines do
				local last = p.boxes[line[#line]]
				local short = c.room.width - (last.x + last.width)
				assert(
					math.abs(p.boxes[line[1]].x) <= PX_TOL,
					where(tab, c) .. ": a line starts off the content's edge"
				)
				local capped = false
				for k = 2, #line do
					local prev, b = p.boxes[line[k - 1]], p.boxes[line[k]]
					local gap = b.x - (prev.x + prev.width)
					assert(
						gap >= GAPS.across - PX_TOL and gap <= GAPS.most + PX_TOL,
						string.format(
							"%s: groups %.1f px apart, past %d..%d",
							where(tab, c),
							gap,
							GAPS.across,
							GAPS.most
						)
					)
					capped = capped or gap >= GAPS.most - PX_TOL
					local want = math.min(sizes[line[k]].width, c.room.width)
					assert(math.abs(b.width - want) <= PX_TOL, where(tab, c) .. ": a group wider than its content")
				end
				assert(
					math.abs(short) <= PX_TOL or (capped and short > 0),
					string.format(
						"%s: a line ends %.1f px short of the content edge, its gaps under the cap",
						where(tab, c),
						short
					)
				)
				if #line > 1 then
					print(string.format("      %s: a line of %d, %.1f px left at its end", where(tab, c), #line, short))
				end
			end
			assert(
				fit.scrolls or math.abs(h - (p.height + c.chrome)) <= PX_TOL,
				string.format(
					"%s: the panel is %.1f tall for its content's %.1f",
					where(tab, c),
					h,
					p.height + c.chrome
				)
			)
		end)
	end
)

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
		-- the boards' TONIGHT: three SWAP rows; FIRST NIGHT: six; each list RowGap apart and padded RowGap
		local tonight = MoonGoalsGrid.rows(GOALS[2], WORDS, false)
		local first = MoonGoalsGrid.rows(GOALS[1], WORDS, false)
		local title, gap = HudListRules.titleHeight(D), D.RowGap
		eq(MoonGoalsGrid.sectionHeight(tonight, D), title + 3 * D.ButtonHeight + 2 * gap + 2 * gap, "TONIGHT")
		eq(MoonGoalsGrid.sectionHeight(first, D), title + 6 * D.ButtonHeight + 5 * gap + 2 * gap, "FIRST NIGHT")
		eq(MoonGoalsGrid.sectionGap(D) + gap, D.BlockGap, "a list's last row and the next title BlockGap apart")
		eq(
			MoonGoalsGrid.groupHeight({ tonight, first }, D),
			MoonGoalsGrid.sectionHeight(tonight, D)
				+ MoonGoalsGrid.sectionHeight(first, D)
				+ MoonGoalsGrid.sectionGap(D),
			"sections"
		)
	end
)

test(
	"wide: each line fills its room, its groups BlockGap apart, none narrower than its content (no name cut)",
	function()
		eachCase(function(tab, c, p)
			if c.mode ~= MODE.Wide then
				return
			end
			local sizes = sizesOf(tab)
			local room = roomOf(tab, c)
			for _, line in p.lines do
				for k, i in line do
					local b = p.boxes[i]
					assert(b.width >= sizes[i].width - PX_TOL, string.format("%s: group %d narrowed", where(tab, c), i))
					if k > 1 then
						local prev = p.boxes[line[k - 1]]
						local gap = b.x - (prev.x + prev.width)
						assert(
							math.abs(gap - D.BlockGap) <= PX_TOL,
							string.format("%s: groups %.1f apart", where(tab, c), gap)
						)
					end
				end
				local last = p.boxes[line[#line]]
				assert(
					math.abs(last.x + last.width - room.width) <= PX_TOL,
					string.format(
						"%s: a line ends %.1f px short of its room",
						where(tab, c),
						room.width - last.x - last.width
					)
				)
			end
			eq(#p.dividers, 0, where(tab, c) .. ": no divider in a filled line")
			if tab == TAB.Stats then
				assert(
					p.width <= V.HeaderMinWidth - 2 * D.PanelPadding + PX_TOL,
					where(tab, c) .. ": STATS past its floor"
				)
			end
		end)
	end
)

-- item 185: the compact header (MOON and the figure, the tab track, SAVING OFF) at Montserrat's widths stays inside the
-- panel, and on the phone boards' 844 x 390 the track shows every tab without scrolling
test("the compact header fits inside the panel; at 844 x 390 the whole tab track shows", function()
	local spacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
	local texts: { number } = {}
	for i, tab in string.split(V.Tabs, ",") do
		texts[i] = measure(V["Tab_" .. tab])
	end
	local words = measure(V.ButtonText) + D.RowGap + widthAt("9,999,999", V.CompactFigureSize)
	local saving = { icon = D.IconMedium, words = measure(V.SavingOff), gap = D.RowGap }
	for _, sc in SCREENS do
		local c = caseOf(sc)
		if sc.h > sc.w or c.mode ~= MODE.Compact then
			continue -- portrait has no board; wide headers have their own width (wideHeader)
		end
		local room = c.panelRoomW - 2 * V.CompactPadding
		local fit = MoonLayout.headerFit({
			room = room,
			words = words,
			gap = V.CompactHeaderGap,
			texts = texts,
			height = D.TargetHeight,
			spacing = spacing,
			padXMin = V.CompactTabPaddingXMin,
			saving = saving,
		})
		local savingW = if fit.saving == MoonLayout.Saving.Words
			then saving.icon + saving.gap + saving.words
			else saving.icon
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
			assert(not fit.scrolls, sc.name .. ": the tab track scrolls where the phone boards show it whole")
		end
	end
end)

test("a placement's key changes with its boxes; the first room is the widest panel's (wide) or the body's", function()
	local room = MoonTabFit.room(MODE.Wide, 500, 500, ROOM)
	local a = MoonTabFit.place({ { width = 100, height = 50 }, { width = 120, height = 60 } }, room, GAPS)
	local b = MoonTabFit.place({ { width = 100, height = 50 }, { width = 130, height = 60 } }, room, GAPS)
	eq(MoonTabFit.key(a) == MoonTabFit.key(a), true, "the same placement")
	eq(MoonTabFit.key(a) == MoonTabFit.key(b), false, "a wider group")
	local wide = MoonTabFit.firstRoom(MODE.Wide, 0, 0, ROOM)
	eq(wide.width, V.PanelWidthMax - 2 * V.PanelPadding, "wide width")
	eq(wide.height, V.PanelHeightFull - V.PanelChrome, "wide height")
	local compact = MoonTabFit.firstRoom(MODE.Compact, 600, 200, ROOM)
	eq(compact.width, 600 - 2 * V.CompactPadding, "compact width")
	eq(compact.height, 200, "compact height")
end)

test("the content stands BlockGap under the header while wide; compact keeps the boards' RowGap", function()
	eq(MoonTabFit.lead(MODE.Wide, ROOM) + 2 * V.PaneGap, D.BlockGap, "wide: the lead and the edge line's clearance")
	eq(MoonTabFit.lead(MODE.Compact, ROOM), 0, "compact: no lead")
	local p = MoonTabFit.place({ { width = 100, height = 50 } }, MoonTabFit.room(MODE.Wide, 500, 500, ROOM), GAPS)
	eq(p.boxes[1].y, MoonTabFit.lead(MODE.Wide, ROOM), "the first line starts the lead down")
	eq(p.height, 50 + MoonTabFit.lead(MODE.Wide, ROOM), "the content's height holds the lead")
end)

test("a scrolling track keeps its selected tab in view, scrolled the least", function()
	eq(MoonLayout.scrollToShow(0, 300, 360, 250), 110, "past the right end: its right edge at the view's")
	eq(MoonLayout.scrollToShow(200, 40, 90, 250), 40, "past the left end: its left edge at the view's")
	eq(MoonLayout.scrollToShow(50, 100, 200, 250), 50, "in view: no scroll")
	eq(MoonLayout.scrollToShow(50, -10, 20, 250), 0, "never under 0")
end)

test("the ladder: more room between groups than inside them", function()
	assert(GAPS.across > D.SectionGap and GAPS.down > D.SectionGap, "a group gap no larger than a section gap")
	assert(D.SectionGap > D.RowGap, "a section gap no larger than a row gap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
