--!strict
-- Offline layout test of the DJ LINE panel (DalbitMix/MixLinePanelLayout.luau, brief 61 items 159 and 165)
-- on Kit's own Kit.Display and Kit.DjLine.Look, against the boards' own figures (docs/detail-notes/61/dj-ui/DjLine.dc.html and
-- PhoneDjLine.dc.html) on the components' sizes (g2's ruling, brief 61 fix round 4: where the DjLine boards deviate from
-- Components, the build follows Components: a PaneWidth plate with its edge line outside, its content StackWidth, so the
-- drawn box is 2 RingWidth wider than the board's 320): every state at the board's one height, 293 px with the edge line
-- (states C.1 to C.21; item 177.2), the worst case (E: a 20-character name fits beside NEXT; 20 x W takes the whole row at
-- LabelTextSize, NEXT gone, the size unchanged) and the panel's place
-- at every size of the board's screen-size matrix (x from and to and its top, with 6 and 8 discs on the rail; the phones'
-- safe insets); at the tablet (1024 x 768, touch) the rail is EdgeSlot's, which stands its column ScreenMargin over the
-- jump button where the board's generator took two columns, so there the test holds the board's rule, not its figures: the
-- panel ends TargetSpacing over the RUN disc it overlaps across and covers no touch control. Rows come from MixLinePanel.model, the rail from EdgeSlot. A text's width
-- is HudLayout.estimateWidth at Kit.Display.TextAdvanceEstimate, but for the board's own measured words (NEXT, the 20 x W
-- name). Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_panel_layout.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one line per
-- test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local DjLineScreen = require("../../../../player/client/DjLineScreen")
local EdgeSlot = require("../../../../player/client/EdgeSlot")
local HudLayout = require("../../../../player/client/HudLayout")
local MixConfig = require("../MixConfig")
local MixLineNames = require("../MixLineNames")
local MixLinePanel = require("../MixLinePanel")
local MixLinePanelLayout = require("../MixLinePanelLayout")
local MixLineView = require("../MixLineView")
local MixNames = require("../MixNames")

local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local D = Kit.Display
local LOOK = Kit.DjLine.Look
local Words, LineState = MixNames.Words, MixNames.LineState
local Action, Refusal = MixLineNames.Action, MixLineNames.Refusal
local Ask = MixLinePanel.Ask
local NOW = 1000
local TOLERANCE = 0.1 -- px: the board's figures are rounded to one decimal
local WIDE_NAME = string.rep("W", 20)
-- the board's own measured widths (its render, Montserrat 500): where an estimate would not say what the board says
local MEASURED: { [string]: number } = { [Words.NextLabel] = 34, [WIDE_NAME] = 327 }
local UNLOCK: MixLinePanel.Unlock = {
	moon = Kit.Profile.RoleLocks.Dj.Moon,
	robux = Kit.Store.Passes.Dj.Robux,
	passName = Kit.Store.Passes.Dj.Name,
	now = 3120,
	after = 3120 - Kit.Profile.RoleLocks.Dj.Moon,
	short = false,
}
-- the board's one height with the edge line, px at scale 1 (DjLine.dc.html: "one height (293 px)")
local BOARD_HEIGHT = 293

local function words(text: string, size: number): number
	local known = MEASURED[text]
	return if known ~= nil then known else HudLayout.estimateWidth(text, size, D.TextAdvanceEstimate)
end
local measure: MixLinePanelLayout.Measure = {
	text = words,
	amount = function(moon: number, size: number): number
		return words(tostring(moon), size) + size -- the figure and a coin about a text size wide
	end,
}

local function near(a: number, b: number, what: string)
	expect(math.abs(a - b) <= TOLERANCE, string.format("%s: %.2f, not %.2f", what, a, b))
end

-- ---------------------------------------------------------------- the states

local function none(_: string): unknown
	return nil
end
type State = {
	state: string?,
	action: string?,
	place: number?,
	nextName: string?,
	nextMore: number?,
	onDecks: boolean?,
	canSkip: boolean?,
	vote: boolean?,
	canVote: boolean?,
	voted: boolean?,
	result: string?,
	ask: string?,
	called: boolean?,
	notice: string?,
	locked: boolean?,
	barred: boolean?,
	invite: boolean?,
	skipEarly: boolean?,
	loading: boolean?,
	refused: boolean?,
}
local function rowsOf(c: State): { MixLinePanel.Row }
	local strip = MixLineView.stripOf(none)
	strip.canSkip = c.canSkip == true
	if c.vote == true then
		strip.voteText, strip.voteEndsAt = string.format(Words.VoteTally, 2, 3), NOW + 24
	end
	if c.result ~= nil then
		strip.result, strip.resultEndsAt = c.result, NOW + MixConfig.Vote.ResultSeconds
	end
	local mine = MixLineView.mineOf(none)
	mine.state, mine.action = c.state, if c.action ~= nil then c.action else Action.Join
	mine.canVote, mine.notice = c.canVote == true, c.notice
	if c.called == true then
		mine.calledEndsAt = NOW + 41
	end
	if c.invite == true then
		mine.invite, mine.inviteEndsAt = "MINA", NOW + 14
	end
	local hall: MixLinePanel.Hall = {
		nextName = c.nextName,
		nextMore = if c.nextMore ~= nil then c.nextMore else 0,
		onDecks = c.onDecks == true,
		skipRefusal = if c.skipEarly == true then Refusal.TooEarly else nil,
		skipOpensAt = if c.skipEarly == true then NOW + 72 else nil,
	}
	local extra = MixLinePanel.extraOf(none)
	extra.place, extra.voted, extra.locked = c.place, c.voted == true, c.locked == true
	if c.barred == true then
		extra.barredUntil = NOW + MixConfig.Vote.BarSeconds - 40
	end
	return MixLinePanel.model({
		strip = strip,
		mine = mine,
		hall = hall,
		extra = extra,
		now = NOW,
		ask = c.ask,
		unlock = UNLOCK,
		loading = c.loading == true,
		refused = c.refused == true,
	}).rows
end

local W, L = LineState.Waiting, Action.Leave
-- the board's states (C.1 to C.21)
local STATES: { { name: string, c: State } } = {
	{ name = "1 empty, decks free", c = {} },
	{ name = "2 a DJ, line empty", c = { onDecks = true, canSkip = true } },
	{ name = "3 not in line", c = { onDecks = true, canSkip = true, nextName = "JOON", nextMore = 3 } },
	{
		name = "4 in the line",
		c = { state = W, action = L, place = 3, onDecks = true, canSkip = true, nextName = "JOON", nextMore = 3 },
	},
	{
		name = "5 LEAVE confirm",
		c = { state = W, action = L, place = 3, onDecks = true, canSkip = true, nextName = "JOON", ask = Ask.Leave },
	},
	{
		name = "7 vote, not voted",
		c = { state = W, action = L, place = 3, onDecks = true, nextName = "JOON", vote = true, canVote = true },
	},
	{
		name = "8 vote, voted",
		c = { state = W, action = L, place = 3, onDecks = true, nextName = "JOON", vote = true, voted = true },
	},
	{
		name = "9 SKIP confirm",
		c = { onDecks = true, canSkip = true, nextName = "JOON", ask = Ask.Skip },
	},
	{ name = "10 a result", c = { onDecks = true, nextName = "JOON", result = Words.DjSkipped } },
	{ name = "11 called up", c = { state = LineState.CalledUp, action = Action.Take, called = true } },
	{ name = "14 SKIP DJ IN", c = { onDecks = true, nextName = "JOON", skipEarly = true } },
	{
		name = "17 locked",
		c = { onDecks = true, canSkip = true, nextName = "JOON", locked = true },
	},
	{
		name = "18 UNLOCK confirm",
		c = { onDecks = true, canSkip = true, nextName = "JOON", locked = true, ask = Ask.Unlock },
	},
	{ name = "19 barred", c = { onDecks = true, canSkip = true, nextName = "JOON", barred = true } },
	{
		name = "20 B2B invite",
		c = { state = W, action = L, place = 3, onDecks = true, canSkip = true, nextName = "JOON", invite = true },
	},
	{ name = "21 loading", c = { loading = true } },
}

test("every state keeps the board's one height (293 with the edge line) and PaneWidth, its rows inside", function()
	local fixed = MixLinePanelLayout.height(D, LOOK)
	near(MixLinePanelLayout.box({ w = D.PaneWidth, h = fixed, parts = {} }, D).h, BOARD_HEIGHT, "the one height")
	local wrong: { string } = {}
	for _, s in STATES do
		local panel = MixLinePanelLayout.panel(rowsOf(s.c), D, LOOK, measure)
		local bottom = 0
		for _, part in panel.parts do
			bottom = math.max(bottom, part.rect.y + part.rect.h)
		end
		if panel.h ~= fixed or panel.w ~= D.PaneWidth or bottom > fixed - D.PanelPadding + TOLERANCE then
			table.insert(wrong, string.format("%s: %g x %g, rows to %g", s.name, panel.w, panel.h, bottom))
		end
	end
	expect(#wrong == 0, table.concat(wrong, "; "))
end)

test("parts: the heading, the tag, the rule, LEAVE DJ LINE a one-slot stack, YES and NO one Pair slot", function()
	local rows =
		rowsOf({ state = W, action = L, place = 3, onDecks = true, nextName = "JOON", vote = true, canVote = true })
	local panel = MixLinePanelLayout.panel(rows, D, LOOK, measure)
	local Kind = MixLinePanelLayout.Kind
	local pad, inner = D.PanelPadding, D.PaneWidth - 2 * D.PanelPadding
	expect(inner == D.StackWidth, "the content is not the ActionStack's StackWidth")
	local rule, stacks, heading = nil, {}, nil
	for _, part in panel.parts do
		if part.kind == Kind.Rule then
			rule = part
		elseif part.kind == Kind.Stack then
			table.insert(stacks, part)
		elseif part.kind == Kind.Heading then
			heading = part
		end
	end
	expect(heading ~= nil and heading.rect.x == pad and heading.rect.y == pad, "the heading's place")
	expect(heading ~= nil and heading.size == D.MessageTextSize, "the heading is not TITLE (MessageTextSize)")
	expect(rule ~= nil and rule.rect.h == D.Hairline and rule.rect.w == inner, "the rule")
	expect(#stacks == 2, "two stacks: the line action and the vote's pair")
	local leave, vote = stacks[1], stacks[2]
	expect(leave.slots == 1 and leave.rect.h == D.ButtonHeight, "LEAVE DJ LINE is not one ButtonHeight slot")
	expect(vote.slots == 1 and rows[vote.row :: number].form == MixLinePanel.Form.Halves, "YES and NO are not a pair")
	near(vote.rect.y + vote.rect.h, panel.h - pad, "the tallest state's last row ends at the padding")
	local r = rule :: MixLinePanelLayout.Part
	near(r.rect.y - (leave.rect.y + leave.rect.h), D.SectionGap - D.TightGap, "the gap above the rule")
end)

test("the halves: keep left, commit right (STAY | LEAVE, CANCEL | VOTE YES, CANCEL | CONFIRM)", function()
	local function pairOf(c: State): { string }
		for _, row in rowsOf(c) do
			if row.form == MixLinePanel.Form.Halves then
				return { row.parts[1].text, row.parts[2].text }
			end
		end
		return {}
	end
	local leave = pairOf({ state = W, action = L, place = 3, onDecks = true, nextName = "JOON", ask = Ask.Leave })
	expect(leave[1] == Words.Stay and leave[2] == Words.LeaveConfirm, "LEAVE's confirm")
	local skip = pairOf({ onDecks = true, canSkip = true, nextName = "JOON", ask = Ask.Skip })
	expect(skip[1] == Words.Cancel and skip[2] == Words.VoteYes, "the skip's confirm")
	local unlock = pairOf({ onDecks = true, canSkip = true, nextName = "JOON", locked = true, ask = Ask.Unlock })
	expect(unlock[1] == Words.Cancel and unlock[2] == Words.Confirm, "the unlock's confirm")
end)

test("E: a 20-character name fits beside NEXT; 20 x W takes the whole row at LabelTextSize, NEXT gone", function()
	local function nextParts(name: string): ({ MixLinePanelLayout.Part }, MixLinePanelLayout.Panel)
		local rows = rowsOf({ onDecks = true, canSkip = true, nextName = name, nextMore = 22 })
		local panel = MixLinePanelLayout.panel(rows, D, LOOK, measure)
		local out: { MixLinePanelLayout.Part } = {}
		for _, part in panel.parts do
			local row = part.row
			if row ~= nil and rows[row].id == MixLinePanel.RowId.Next then
				table.insert(out, part)
			end
		end
		return out, panel
	end
	local real = nextParts("WOOJIN_MOONWALKER_99")
	expect(#real == 2, "a 20-character name pushed NEXT out")
	local wide, panel = nextParts(WIDE_NAME)
	expect(#wide == 1 and wide[1].part == 2, "20 x W: NEXT should go and the name stay")
	local inner = D.PaneWidth - 2 * D.PanelPadding
	expect(wide[1].size == D.LabelTextSize and wide[1].rect.w <= inner, "20 x W: at LabelTextSize within the row")
	near(wide[1].rect.x + wide[1].rect.w, D.PanelPadding + inner, "20 x W: right-aligned")
	expect(panel.w == D.PaneWidth and panel.h == MixLinePanelLayout.height(D, LOOK), "the size changed")
end)

-- ---------------------------------------------------------------- the place on the screen

-- a screen of the board's matrix: its size, topbar, safe insets, touch, the expected panel x from and to and top for 6 and 8
-- discs on the rail: the board's right edge and top, its left 2 RingWidth further left at the panel's scale (the edge line
-- outside the PaneWidth plate)
type Screen = {
	w: number,
	h: number,
	topbar: number,
	side: number,
	bottom: number,
	touch: boolean,
	phone: boolean,
	six: { number },
	eight: { number },
}
local DESK = Kit.MoonPanel.TopbarReference
local PHONE_TOPBAR = D.TopbarPhone -- the phone boards' topbar
local MATRIX: { Screen } = {
	{
		w = 1920,
		h = 1080,
		topbar = DESK,
		side = 0,
		bottom = 0,
		touch = false,
		phone = false,
		six = { 1332.0, 1785.6, 647.4 },
		eight = { 1332.0, 1785.6, 647.4 },
	},
	{
		w = 1440,
		h = 900,
		topbar = DESK,
		side = 0,
		bottom = 0,
		touch = false,
		phone = false,
		six = { 915.0, 1320, 513.8 },
		eight = { 915.0, 1320, 513.8 },
	},
	{
		w = 1366,
		h = 768,
		topbar = DESK,
		side = 0,
		bottom = 0,
		touch = false,
		phone = false,
		six = { 918.0, 1263.6, 438.4 },
		eight = { 918.0, 1263.6, 438.4 },
	},
	{
		w = 1280,
		h = 720,
		topbar = DESK,
		side = 0,
		bottom = 0,
		touch = false,
		phone = false,
		six = { 860, 1184, 411 },
		eight = { 860, 1184, 411 },
	},
	{
		w = 1280,
		h = 600,
		topbar = DESK,
		side = 0,
		bottom = 0,
		touch = false,
		phone = false,
		six = { 876, 1200, 293.7 },
		eight = { 809.3, 1133.3, 293.7 },
	},
	{
		w = 844,
		h = 390,
		topbar = PHONE_TOPBAR,
		side = D.NotchSide,
		bottom = D.NotchBottom,
		touch = true,
		phone = true,
		-- the disc flush to the notch's inset (brief 61 item 186, the MOON phone boards' rail), ScreenMargin x s right of
		-- the PhoneDjLine board's
		six = { 417.0, 741.0, 64.8 },
		eight = { 417.0, 741.0, 64.8 },
	},
	{
		w = 667,
		h = 375,
		topbar = PHONE_TOPBAR,
		side = 0,
		bottom = 0,
		touch = true,
		phone = true,
		six = { 275.8, 599.8, 70.8 },
		eight = { 275.8, 599.8, 70.8 },
	},
}
local EDGE: EdgeSlot.Spacing = {
	ScreenMargin = D.ScreenMargin,
	ButtonSize = D.ButtonSize,
	ButtonGap = D.ButtonGap,
	RowGap = D.RowGap,
	TargetSpacing = D.TargetSpacing,
}
local DJLINE = Kit.DjLine.EdgeName
-- the rail's discs in order, less those named: the hall's six (no STAFF, DECKS or the away copy) and staff's eight with the
-- away copy (no DECKS, which never shows beside DJ LINE)
local function railLess(gone: { string }): { string }
	local out: { string } = {}
	for _, name in string.split(D.EdgeButtons, ",") do
		if table.find(gone, name) == nil then
			table.insert(out, name)
		end
	end
	return out
end
local STAFF, AWAY = Kit.Atmosphere.Panel.EdgeName, Kit.Food.Place.EdgeName
local SIX = railLess({ STAFF, D.EdgeDecks, AWAY })
local EIGHT = railLess({ D.EdgeDecks })
-- Roblox's touch jump button above the small-screen size (its PlayerModule's TouchJump: 120 px, its left 1.5 sizes less 10
-- in from the right, its top 1.75 sizes up from the bottom): the tablet's (no Kit value: Roblox's own)
local LARGE_JUMP, LARGE_JUMP_LEFT, LARGE_JUMP_UP = 120, 1.5 * 120 - 10, 1.75 * 120

local function hudScale(h: number): number
	return math.clamp(h / D.ReferenceHeight, D.MinScale, D.MaxScale)
end

-- the panel's drawn box on a screen for a disc set, at its one height, by the client's own two steps
-- (DjLineScreen.rail, then MixLinePanelLayout.place), in screen px; and the disc's top and the touch controls
local function placed(sc: Screen, names: { string }): (MixLinePanelLayout.Rect, number, { MixLinePanelLayout.Rect })
	local s = hudScale(sc.h)
	local shown: { [string]: boolean } = {}
	for _, n in string.split(D.EdgeButtons, ",") do
		shown[n] = table.find(names, n) ~= nil
	end
	local guiH = sc.h - sc.topbar - sc.bottom
	local guiW = sc.w - 2 * sc.side
	local jump: MixLinePanelLayout.Rect? = nil
	if sc.touch then
		local j = if sc.phone
			then EdgeSlot.jumpRule(guiW, guiH, Kit.Player)
			else { x = guiW - LARGE_JUMP_LEFT, y = guiH - LARGE_JUMP_UP, size = LARGE_JUMP }
		jump = { x = j.x, y = j.y, w = j.size, h = j.size }
	end
	local rail = DjLineScreen.rail({
		order = D.EdgeButtons,
		name = DJLINE,
		present = shown,
		keep = nil,
		w = guiW,
		h = guiH,
		s = s,
		spacing = EDGE,
		jump = jump,
		safeRight = sc.side,
		phone = sc.phone,
		runGap = Kit.Player.SprintDiscGap,
	})
	local p = MixLinePanelLayout.scale(sc.h, D)
	local r = MixLinePanelLayout.place({
		viewH = guiH,
		hud = s,
		panel = { w = (D.PaneWidth + 2 * D.RingWidth) * p, h = BOARD_HEIGHT * p },
		right = rail.right,
		discTop = rail.discTop,
		topbar = 0,
		safeBottom = 0,
		controls = rail.controls,
	}, D)
	local controls: { MixLinePanelLayout.Rect } = {}
	for _, c in rail.controls do
		table.insert(controls, { x = c.x + sc.side, y = c.y + sc.topbar, w = c.w, h = c.h })
	end
	return { x = r.x + sc.side, y = r.y + sc.topbar, w = r.w, h = r.h }, rail.discTop + sc.topbar, controls
end

test(
	"the board's matrix: the panel's x from and to and its top at every size, with 6 and 8 discs on the rail",
	function()
		local wrong: { string } = {}
		for _, sc in MATRIX do
			for _, set in { { names = SIX, want = sc.six }, { names = EIGHT, want = sc.eight } } do
				local r = placed(sc, set.names)
				local got = { r.x, r.x + r.w, r.y }
				for i, want in set.want do
					if math.abs(got[i] - want) > TOLERANCE then
						table.insert(
							wrong,
							string.format(
								"%dx%d %d discs: %.1f to %.1f, top %.1f",
								sc.w,
								sc.h,
								#set.names,
								got[1],
								got[2],
								got[3]
							)
						)
						break
					end
				end
			end
		end
		expect(#wrong == 0, table.concat(wrong, "; "))
	end
)

test(
	"the tablet: raised, the panel ends TargetSpacing over the controls it overlaps, else level with its disc",
	function()
		local sc: Screen = {
			w = 1024,
			h = 768,
			topbar = DESK,
			side = 0,
			bottom = 0,
			touch = true,
			phone = false,
			six = {},
			eight = {},
		}
		for _, names in { SIX, EIGHT } do
			local r, discTop, controls = placed(sc, names)
			expect(#controls == 2, "the jump button and the RUN disc")
			local highest = math.huge -- the top of the highest control the panel overlaps across
			for _, c in controls do
				if r.x < c.x + c.w and c.x < r.x + r.w then
					highest = math.min(highest, c.y)
				end
			end
			if r.y < discTop - TOLERANCE then
				near(highest - (r.y + r.h), D.TargetSpacing, #names .. " discs: the gap over the touch controls")
			else
				near(r.y, discTop, #names .. " discs: the panel is not level with its disc")
			end
			for _, c in controls do
				expect(not MixLinePanelLayout.overlaps(r, c), #names .. " discs: the panel over a touch control")
			end
		end
	end
)

test("isPhone: the boards' breakpoint by the short side", function()
	expect(MixLinePanelLayout.isPhone(844, 390, LOOK) and MixLinePanelLayout.isPhone(667, 375, LOOK), "phones")
	expect(
		not MixLinePanelLayout.isPhone(1024, 768, LOOK) and not MixLinePanelLayout.isPhone(1280, 600, LOOK),
		"not phones"
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
