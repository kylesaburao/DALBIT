--!strict
-- Offline layout test of the left-edge cards (studio/player/client/LeftStackRules.luau, brief 61 item 149) on Kit's own
-- Kit.Display: the hall DJ line's cards stand at the left edge under the chat window, clear of it and of the
-- topbar, and never reach the screen's centre column, at every size of the screen-size matrix (docs/ops/ui-loop.md stage 2
-- metric 1, and the 1000 x 585 and 1510 x 855 windows) with worst-case words (20-character names, docs/ops/ui-loop.md metric
-- 2). The cards are MixLineView.model's rows; a part's width is HudLayout.estimateWidth at Kit.Display.TextAdvanceEstimate (a
-- bound above the HUD face's advance) and a button's adds ChipPaddingX each side. Each test names the failure it catches.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/left_stack.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau). It prints one line per test and the totals;
-- it exits with an error when a test fails.
local Kit = require("./kit_arg").load(...)
local HudLayout = require("../client/HudLayout")
local LeftStackRules = require("../client/LeftStackRules")
local MixLineNames = require("../../services/ReplicatedStorage/DalbitMix/MixLineNames")
local MixLineView = require("../../services/ReplicatedStorage/DalbitMix/MixLineView")
local MixConfig = require("../../services/ReplicatedStorage/DalbitMix/MixConfig")
local MixNames = require("../../services/ReplicatedStorage/DalbitMix/MixNames")
local MixPanelConfig = require("../../services/ReplicatedStorage/DalbitMix/MixPanelConfig")
local SettingsRules = require("../client/SettingsRules")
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

local D = Kit.Display
local Words, LineState, PartKind = MixNames.Words, MixNames.LineState, MixLineView.PartKind
local L: LeftStackRules.Spacing =
	{ ScreenMargin = D.ScreenMargin, RowGap = D.RowGap, ButtonSize = D.ButtonSize, ButtonGap = D.ButtonGap }
local R: LeftStackRules.RowSpacing = {
	PadLeft = D.PanelPadding,
	PadRight = D.Unit,
	PadEnd = D.PanelPadding,
	PadY = D.Unit,
	SectionGap = D.SectionGap,
	RowGap = D.RowGap,
	ChipHeight = D.ChipHeight,
}
local C: LeftStackRules.CardSpacing = {
	PadX = D.PanelPadding,
	PadY = D.SectionGap,
	Gap = D.RowGap,
	HeadGap = D.SectionGap,
	WordHeight = D.MessageTextSize,
	RowHeight = D.LabelHeight,
	Hairline = D.Hairline,
}

-- the screen-size matrix (ui-loop stage 2 metric 1) and the two MacBook windows of brief 61 items 141 and 149, viewport px
local MATRIX: { { number } } =
	{ { 1280, 600 }, { 1366, 768 }, { 1920, 1080 }, { 1024, 768 }, { 667, 375 }, { 1000, 585 }, { 1510, 855 } }
-- chat windows to clear, as fractions of the GUI's height their bottom reaches (none, the DJ board's window, deeper ones):
-- the real window's box is read at run time (TopStack), so the rule is checked over a range of them
local CHAT_BOTTOMS: { number } = { 0.25, 0.4, 0.5 }
local NAME = string.rep("W", 20) -- a 20-character player name, wide capitals (metric 2)
local NOW = 1000
local LATER = NOW + 30

local function scaleOf(h: number): number
	return SettingsRules.scale(h, {
		ReferenceHeight = D.ReferenceHeight,
		MinScale = D.MinScale,
		MaxScale = D.MaxScale,
		ScreenMargin = D.ScreenMargin,
		ButtonGap = D.ButtonGap,
	})
end

-- the longest of the line's own words, the stand-in for a notice (a refusal's words, set by the server)
local function longestWord(): string
	local longest = ""
	local words: { [string]: string } = Words
	for _, word in words do
		if #word > #longest then
			longest = word
		end
	end
	return longest
end

-- the worst-case cards with 20-character names: every row the model gives at once, and with `alternates` also the voter's
-- vote card and the call-up's line, which take the vote card's and the line's places
local function worstRows(alternates: boolean?): { MixLineView.Row }
	local strip: MixLineView.Strip = {
		canSkip = true,
		voteText = nil,
		voteEndsAt = nil,
		result = nil,
		resultEndsAt = nil,
		played = nil,
	}
	local mine: MixLineView.Mine = {
		state = LineState.Waiting,
		place = string.format(Words.YourPlace, "99TH"),
		action = MixLineNames.Action.Leave,
		calledEndsAt = nil,
		canVote = false,
		invite = NAME,
		inviteEndsAt = LATER,
		notice = longestWord(),
		setWord = Words.GreatSet,
		setWordEndsAt = LATER,
		setOutcome = MixLineNames.Outcome.Completed,
		setGrades = table.concat(table.create(MixConfig.Turn.Songs, Words.Smooth), Words.GradeSeparator),
		setShift = 9999,
		setJobs = 9999,
		barEndsAt = nil,
	}
	local rows = MixLineView.model(strip, mine, NOW, true).rows
	if alternates ~= true then
		return rows
	end
	-- the voter's vote card and the call-up's line, which replace the SKIP DJ card and the waiting line
	local voteStrip = table.clone(strip)
	voteStrip.voteText, voteStrip.voteEndsAt = string.format(Words.VoteTally, 99, 99), LATER
	local voter = table.clone(mine)
	voter.canVote = true
	for _, row in MixLineView.model(voteStrip, voter, NOW, true).rows do
		if row.id == MixLineView.RowId.Vote then
			table.insert(rows, row)
		end
	end
	local called = table.clone(mine)
	called.state, called.calledEndsAt = LineState.CalledUp, LATER
	for _, row in MixLineView.model(strip, called, NOW, true).rows do
		if row.id == MixLineView.RowId.Line then
			table.insert(rows, row)
		end
	end
	return rows
end

local function estimate(text: string, px: number): number
	return HudLayout.estimateWidth(text, px, D.TextAdvanceEstimate)
end

-- a row's parts' widths, reference px (a part's reserve when it has one: the widest words it takes), and which are buttons
-- (their words at LabelTextSize, ChipPaddingX each side; words at ChipTextSize)
local function widths(row: MixLineView.Row): ({ number }, { boolean })
	local out: { number }, buttons: { boolean } = {}, {}
	for _, part in row.parts do
		local words = if part.reserve ~= nil then part.reserve else part.text
		local isButton = part.kind == PartKind.Button
		local w = if isButton
			then estimate(words, D.LabelTextSize) + 2 * D.ChipPaddingX
			else estimate(words, D.ChipTextSize)
		table.insert(out, w)
		table.insert(buttons, isButton)
	end
	return out, buttons
end

-- a row's box at `room` reference px: its plate, or the turn-end card's box
local function boxOf(row: MixLineView.Row, room: number): { w: number, h: number, lines: number }
	local card = row.card
	if card ~= nil then
		local head = { estimate(card.word, D.MessageTextSize) }
		local detail = if card.detail ~= nil
			then card.detail
			elseif card.jobs ~= nil then string.format(
				Words.LabelValue,
				Words.Jobs,
				string.format(Words.MoonPay, card.jobs)
			)
			else nil
		if detail ~= nil then
			table.insert(head, estimate(detail, D.LabelTextSize))
		end
		local pay: { number } = {}
		for _, line in card.lines do
			table.insert(
				pay,
				estimate(line.label, D.LabelTextSize)
					+ C.HeadGap
					+ estimate(string.format(Words.MoonPay, line.moon), D.LabelTextSize)
			)
		end
		local action = card.action
		local size = if action ~= nil
			then { w = estimate(action.text, D.LabelTextSize) + 2 * D.ChipPaddingX, h = D.MainButtonHeight }
			else nil
		local box = LeftStackRules.card(C, head, pay, size, room)
		return { w = box.w, h = box.h, lines = if box.split then 2 else 1 }
	end
	local w, buttons = widths(row)
	local box = LeftStackRules.row(w, room, R, buttons)
	return { w = box.w, h = box.h, lines = #box.lines }
end

-- where the cards stand on a w x h screen under a chat window reaching `chatBottom` of the GUI (nil: none): each card's box
-- in GUI px
type Placed = { s: number, top: number, boxes: { LeftStackRules.Box } }
local function place(w: number, h: number, chatBottom: number?): Placed
	local s = scaleOf(h)
	local chat: LeftStackRules.Box? = nil
	if chatBottom ~= nil then
		chat = { x = L.ScreenMargin * s, y = 0, w = MixPanelConfig.Chat.Width, h = h * chatBottom }
	end
	local x, top = LeftStackRules.x(L, s), LeftStackRules.firstTop(chat, L, s)
	local room = LeftStackRules.room(w, L, s) / s
	local boxes: { LeftStackRules.Box } = {}
	local y = top
	for _, row in worstRows(true) do
		local box = boxOf(row, room)
		table.insert(boxes, { x = x, y = y, w = box.w * s, h = box.h * s })
		y += (box.h + D.RowGap) * s
	end
	return { s = s, top = top, boxes = boxes }
end

local function eachCase(fn: (w: number, h: number, chatBottom: number?) -> ())
	for _, size in MATRIX do
		fn(size[1], size[2], nil)
		for _, bottom in CHAT_BOTTOMS do
			fn(size[1], size[2], bottom)
		end
	end
end

local function label(w: number, h: number, chatBottom: number?): string
	return string.format("%dx%d chat %s", w, h, if chatBottom ~= nil then tostring(chatBottom) else "none")
end

test(
	"centre: no card reaches the centre column (ButtonSize wide on the middle, ButtonGap kept) at any matrix size",
	function()
		eachCase(function(w, h, chatBottom)
			local placed = place(w, h, chatBottom)
			local left = LeftStackRules.centreColumn(w, L, placed.s)
			for i, box in placed.boxes do
				expect(
					box.x + box.w <= left - L.ButtonGap * placed.s,
					string.format(
						"%s: card %d ends at %.1f, past %.1f",
						label(w, h, chatBottom),
						i,
						box.x + box.w,
						left
					)
				)
			end
		end)
	end
)

test("edge: every card stands ScreenMargin in from the screen's left edge", function()
	eachCase(function(w, h, chatBottom)
		local placed = place(w, h, chatBottom)
		for i, box in placed.boxes do
			expect(
				box.x == L.ScreenMargin * placed.s,
				label(w, h, chatBottom) .. ": card " .. i .. " is off the left edge"
			)
		end
	end)
end)

test("chat: the first card stands RowGap under the chat window, never over it", function()
	eachCase(function(w, h, chatBottom)
		local placed = place(w, h, chatBottom)
		if chatBottom ~= nil then
			local bottom = h * chatBottom
			expect(placed.top >= bottom + L.RowGap * placed.s, label(w, h, chatBottom) .. ": the cards reach the chat")
		end
	end)
end)

test("topbar: the cards stand at least ScreenMargin under the topbar's inset, with or without a chat window", function()
	eachCase(function(w, h, chatBottom)
		local placed = place(w, h, chatBottom)
		expect(placed.top >= L.ScreenMargin * placed.s, label(w, h, chatBottom) .. ": the cards reach the topbar")
	end)
end)

test("column: the cards stack downward, RowGap apart, none over another", function()
	eachCase(function(w, h, chatBottom)
		local placed = place(w, h, chatBottom)
		for i = 2, #placed.boxes do
			local above, box = placed.boxes[i - 1], placed.boxes[i]
			expect(above.y + above.h + L.RowGap * placed.s <= box.y + 1e-9, label(w, h, chatBottom) .. ": card " .. i)
		end
	end)
end)

test(
	"plate (BC-CARDS-8, the HallStrip board): a line is ChipHeight with a Unit above and below, PanelPadding in on the left, a Unit after a last button, PanelPadding after last words, fully round while one line",
	function()
		local one = LeftStackRules.row({ 100, 50 }, 1000, R, { false, true })
		expect(#one.lines == 1 and one.round, "a card that fits wrapped, or is not round")
		expect(one.h == D.ChipHeight + 2 * D.Unit, "one line is " .. one.h .. " tall, not the board's 52")
		expect(one.xs[1] == D.PanelPadding, "the first part stands PanelPadding in")
		expect(one.w == D.PanelPadding + 100 + R.SectionGap + 50 + D.Unit, "a last button nests a Unit from the end")
		local words = LeftStackRules.row({ 100, 50 }, 1000, R, { true, false })
		expect(words.w == D.PanelPadding + 100 + R.SectionGap + 50 + D.PanelPadding, "last words keep PanelPadding")
		local room = R.PadLeft + 100 + R.SectionGap + 40 + R.PadEnd
		local two = LeftStackRules.row({ 100, 50, 30 }, room, R)
		expect(#two.lines == 2 and two.lines[1][1] == 1 and two.lines[2][1] == 2 and two.lines[2][2] == 3, "the lines")
		expect(two.xs[2] == R.PadLeft and two.line[3] == 2, "a new line starts at the padding")
		expect(two.h == 2 * R.ChipHeight + R.RowGap + 2 * R.PadY, "two lines RowGap apart inside the insets")
		expect(not two.round, "a wrapped card takes CornerRadius corners")
		expect(two.w <= room, "the card is wider than its room")
	end
)

test(
	"reserve (item 154.3): a card's lines are set at its first lay from its widest words, so measuring its parts or a count's new digit never wraps it again",
	function()
		local tally = string.format(Words.VoteTally, 9, 23)
		local reserve = string.format(Words.VoteTally, 99, 99)
		local clock = MixLineView.clock(24)
		local wordsNow = { estimate(tally, D.ChipTextSize), estimate(clock, D.ChipTextSize) }
		local widest = { estimate(reserve, D.ChipTextSize), estimate(clock, D.ChipTextSize) }
		-- a room the tally and its clock fit on one line now, but not at their widest
		local room = R.PadLeft + wordsNow[1] + R.SectionGap + wordsNow[2] + R.PadEnd + 1
		expect(#LeftStackRules.row(wordsNow, room, R).lines == 1, "the case: one line now")
		local lineOf = LeftStackRules.wrap(widest, room, R)
		local first = LeftStackRules.row({ 0, 0 }, room, R, nil, lineOf) -- the first lay, nothing measured yet
		local measured = LeftStackRules.row(wordsNow, room, R, nil, lineOf)
		local grown = LeftStackRules.row(widest, room, R, nil, lineOf)
		expect(
			first.h == measured.h and measured.h == grown.h,
			"the card's height moved as its words were measured or grew"
		)
		expect(grown.h == 2 * R.ChipHeight + R.RowGap + 2 * R.PadY, "it reserves the wrapped height from the start")
	end
)

test(
	"card: the worst-case turn-end card fits its room at every matrix size and keeps one height while it shows",
	function()
		for _, size in MATRIX do
			local s = scaleOf(size[2])
			local room = LeftStackRules.room(size[1], L, s) / s
			for _, row in worstRows() do
				if row.card ~= nil then
					local box = boxOf(row, room)
					expect(box.w <= room, string.format("%dx%d: the card is wider than its room", size[1], size[2]))
				end
			end
		end
		local room = 400
		local fixed = LeftStackRules.card(C, { 100, 300 }, { 80, 80 }, { w = 120, h = D.MainButtonHeight }, room)
		local ticked = LeftStackRules.card(C, { 100, 300 }, { 80, 80 }, { w = 130, h = D.MainButtonHeight }, room)
		expect(fixed.h == ticked.h, "a wider action word changed the card's height")
		local oneLine = LeftStackRules.card(C, { 100, 120 }, { 80 }, nil, room)
		expect(
			oneLine.h == 2 * C.PadY + C.WordHeight + C.Gap + C.Hairline + C.Gap + C.RowHeight and not oneLine.split,
			"the card's rows: padding, the word, the hairline, a pay line"
		)
		expect(oneLine.rule, "a card with pay lines has its hairline")
		local unpaid = LeftStackRules.card(C, { 100, 120 }, {}, { w = 120, h = D.MainButtonHeight }, room)
		expect(
			unpaid.h == 2 * C.PadY + C.WordHeight + C.Gap + D.MainButtonHeight and not unpaid.rule,
			"a card with no pay lines has no hairline: the word sits straight above its button (item 169.4)"
		)
	end
)

test("wrap: no part of a worst-case card is wider than its room's line at any matrix size", function()
	for _, size in MATRIX do
		local s = scaleOf(size[2])
		local inner = LeftStackRules.room(size[1], L, s) / s - R.PadLeft - R.PadEnd
		for _, row in worstRows(true) do
			for _, w in (widths(row)) do
				expect(w <= inner, string.format("%dx%d: a %.1f px part in a %.1f px line", size[1], size[2], w, inner))
			end
		end
	end
end)

test("kept: a card never gets shorter while the stack is up, whatever its words do (item 145)", function()
	local look = R.ChipHeight + 2 * R.PadY
	expect(LeftStackRules.kept(look, nil) == look, "nothing kept yet: the height the parts need")
	expect(LeftStackRules.kept(look, look + 52) == look + 52, "a taller kept height stays")
	expect(LeftStackRules.kept(look + 52, look) == look + 52, "a card that grows keeps its new height")
	-- a card at the 667 x 375 room: B2B WITH a 20-character name (wraps), a clock ticking at a line's edge, a vote and a
	-- result (the one-line look); its kept height never falls, so no card under it rises
	local s = scaleOf(375)
	local room = LeftStackRules.room(667, L, s) / s
	local inner = room - R.PadLeft - R.PadEnd
	local name = string.rep("W", 20)
	local invite =
		{ HudLayout.estimateWidth(string.format(Words.B2bWith, name), D.ChipTextSize, D.TextAdvanceEstimate) }
	local steps: { { number } } = {
		invite,
		{ inner - 30, R.SectionGap },
		{ inner - 30, 0 },
		{ 60, 40, 30, 30 },
		{ 80 },
	}
	local kept: number? = nil
	for i, parts in steps do
		local h = LeftStackRules.kept(LeftStackRules.row(parts, room, R).h, kept)
		expect(kept == nil or h >= kept, "step " .. i .. " shortened the card")
		kept = h
	end
	expect(LeftStackRules.kept(look, kept) == kept, "a one-line card keeps the height the card had")
end)

test(
	"chat box: the union of the chat window (the message list) and its input bar; nil when either has no size, the window is disabled or chat is inactive",
	function()
		local window: LeftStackRules.Box = { x = 16, y = 8, w = 400, h = 200 }
		local bar: LeftStackRules.Box = { x = 16, y = 214, w = 420, h = 40 }
		local box = LeftStackRules.chatBox(window, bar, true, true)
		expect(box ~= nil, "no box for a shown chat")
		local b = box :: LeftStackRules.Box
		expect(b.x == 16 and b.y == 8 and b.w == 420 and b.h == 246, "the union with the bar below the window")
		local first = LeftStackRules.firstTop(box, L, 1)
		expect(first >= bar.y + bar.h + L.RowGap, "the cards clear the input bar, not only the message list")
		expect(
			LeftStackRules.chatBox(window, { x = 16, y = 214, w = 0, h = 40 }, true, true) == nil,
			"a bar with no size"
		)
		expect(
			LeftStackRules.chatBox({ x = 16, y = 8, w = 400, h = 0 }, bar, true, true) == nil,
			"a window with no size"
		)
		expect(LeftStackRules.chatBox(nil, bar, true, true) == nil, "no window configuration")
		expect(LeftStackRules.chatBox(window, nil, true, true) == nil, "no input bar configuration")
		expect(LeftStackRules.chatBox(window, bar, false, true) == nil, "a disabled chat window")
		expect(LeftStackRules.chatBox(window, bar, true, false) == nil, "chat inactive (GetCore ChatActive false)")
		expect(LeftStackRules.chatBox(window, bar, true, nil) ~= nil, "an unread ChatActive keeps the chat's box")
	end
)

test("yield: the cards step aside while an open panel's box overlaps theirs, not for one beside them", function()
	local cards: LeftStackRules.Box = { x = 16, y = 200, w = 300, h = 120 }
	expect(LeftStackRules.yields({ x = 16, y = 300, w = 900, h = 200 }, cards), "an overlapping panel")
	expect(not LeftStackRules.yields({ x = 900, y = 100, w = 300, h = 400 }, cards), "a right-edge panel")
	expect(not LeftStackRules.yields(nil, cards), "no panel")
	expect(not LeftStackRules.yields({ x = 0, y = 0, w = 900, h = 900 }, { x = 16, y = 200, w = 0, h = 0 }), "no cards")
end)

test("top: the status pills keep the Top column; the DJ cards are the Left column's", function()
	local columns: { [string]: string } = TopStackRules.ColumnOf
	expect(columns[TopStackRules.Slot.Dj] == TopStackRules.Column.Left, "the DJ cards are not on the left")
end)

-- the shortest player name (in wide capitals) whose B2B invite card, with ACCEPT, DECLINE and its clock, wraps on a w x h
-- screen
local function wrapsAt(w: number, h: number): number
	local s = scaleOf(h)
	local room = LeftStackRules.room(w, L, s) / s
	for n = 1, 20 do
		local name = string.rep("W", n)
		local rows = MixLineView.model(
			{
				canSkip = false,
				voteText = nil,
				voteEndsAt = nil,
				result = nil,
				resultEndsAt = nil,
				played = nil,
			},
			MixLineView.mineOf(function(attribute: string): unknown
				if attribute == MixLineNames.Mine.Invite then
					return name
				elseif attribute == MixLineNames.Mine.InviteEndsAt then
					return LATER
				end
				return nil
			end),
			NOW,
			true
		).rows
		if boxOf(rows[1], room).lines > 1 then
			return n
		end
	end
	return math.huge
end

-- the numbers each matrix size gives, for the report: scale, the room (screen px), the centre column, the lines of each card
-- shown at once (line, invite, set, vote, notice) and their stack's height (screen px)
for _, size in MATRIX do
	local s = scaleOf(size[2])
	local left, right = LeftStackRules.centreColumn(size[1], L, s)
	local lines: { string } = {}
	local height = -D.RowGap
	for _, row in worstRows() do
		local box = boxOf(row, LeftStackRules.room(size[1], L, s) / s)
		table.insert(lines, tostring(box.lines))
		height += box.h + D.RowGap
	end
	print(
		string.format(
			"INFO %dx%d s %.3f x %.1f room %.1f centre %.1f..%.1f lines %s stack %.1f of %d px invite wraps at %s",
			size[1],
			size[2],
			s,
			LeftStackRules.x(L, s),
			LeftStackRules.room(size[1], L, s),
			left,
			right,
			table.concat(lines, ","),
			height * s,
			size[2],
			tostring(wrapsAt(size[1], size[2]))
		)
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("left_stack tests failed")
end
