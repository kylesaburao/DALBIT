--!strict
-- Offline layout test of the left-edge cards (studio/player/client/LeftStackRules.luau, brief 61 item 149) on Kit's own
-- Kit.Display: the hall DJ line's strip and turn cards stand at the left edge under the chat window, clear of it and of the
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
local R: LeftStackRules.RowSpacing =
	{ StripPaddingX = D.StripPaddingX, SectionGap = D.SectionGap, RowGap = D.RowGap, ChipHeight = D.ChipHeight }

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

-- the worst-case cards with 20-character names: every row the model gives at once, and with `alternates` also the vote's
-- strip and the call-up's line, which take the strip's and the line's places
local function worstRows(alternates: boolean?): { MixLineView.Row }
	local strip: MixLineView.Strip = {
		onDecks = string.format(Words.OnTheDecks, NAME),
		next = string.format(Words.NextInLine, NAME, 99),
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
	}
	local rows = MixLineView.model(strip, mine, NOW, true).rows
	if alternates ~= true then
		return rows
	end
	-- the vote's row and the call-up's, which replace the strip's and the line's
	local voteStrip = table.clone(strip)
	voteStrip.voteText, voteStrip.voteEndsAt = string.format(Words.VoteTally, 99, 99), LATER
	local voter = table.clone(mine)
	voter.canVote = true
	for _, row in MixLineView.model(voteStrip, voter, NOW, true).rows do
		if row.id == MixLineView.RowId.Strip then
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

-- a row's parts' widths, reference px
local function widths(row: MixLineView.Row): { number }
	local out: { number } = {}
	for _, part in row.parts do
		local w = HudLayout.estimateWidth(part.text, D.ChipTextSize, D.TextAdvanceEstimate)
		if part.kind == PartKind.Button then
			w += 2 * D.ChipPaddingX
		end
		table.insert(out, w)
	end
	return out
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
		local box = LeftStackRules.row(widths(row), room, R)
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

test("wrap: a card wider than its room breaks into lines; one that fits keeps one ChipHeight line", function()
	local one = LeftStackRules.row({ 100, 50 }, 1000, R)
	expect(#one.lines == 1, "a card that fits wrapped")
	expect(one.w == 100 + R.SectionGap + 50 + 2 * R.StripPaddingX, "one line's width")
	expect(one.h == R.ChipHeight + 2 * R.RowGap, "one line's height is rowLook's")
	local room = 2 * R.StripPaddingX + 100 + R.SectionGap + 40
	local two = LeftStackRules.row({ 100, 50, 30 }, room, R)
	expect(#two.lines == 2 and two.lines[1][1] == 1 and two.lines[2][1] == 2 and two.lines[2][2] == 3, "the lines")
	expect(two.xs[2] == R.StripPaddingX and two.line[3] == 2, "a new line starts at the padding")
	expect(two.h == 2 * R.ChipHeight + 3 * R.RowGap, "two lines RowGap apart inside the insets")
	expect(two.w <= room, "the card is wider than its room")
end)

test("wrap: no part of a worst-case card is wider than its room's line at any matrix size", function()
	for _, size in MATRIX do
		local s = scaleOf(size[2])
		local inner = LeftStackRules.room(size[1], L, s) / s - 2 * R.StripPaddingX
		for _, row in worstRows(true) do
			for _, w in widths(row) do
				expect(w <= inner, string.format("%dx%d: a %.1f px part in a %.1f px line", size[1], size[2], w, inner))
			end
		end
	end
end)

test("kept: a card never gets shorter while the stack is up, whatever its words do (item 145)", function()
	local look = R.ChipHeight + 2 * R.RowGap
	expect(LeftStackRules.kept(look, nil) == look, "nothing kept yet: the height the parts need")
	expect(LeftStackRules.kept(look, look + 52) == look + 52, "a taller kept height stays")
	expect(LeftStackRules.kept(look + 52, look) == look + 52, "a card that grows keeps its new height")
	-- the strip at the 667 x 375 room: ON THE DECKS with 20-character names (wraps), a clock ticking at a line's edge, a vote,
	-- a result and the kept place (a Spacer: the one-line look); its kept height never falls, so no card under it rises
	local s = scaleOf(375)
	local room = LeftStackRules.room(667, L, s) / s
	local inner = room - 2 * R.StripPaddingX
	local name = string.rep("W", 20)
	local onDecks =
		{ HudLayout.estimateWidth(string.format(Words.OnTheDecks, name), D.ChipTextSize, D.TextAdvanceEstimate) }
	local steps: { { number } } = {
		onDecks,
		{ inner - 30, R.SectionGap },
		{ inner - 30, 0 },
		{ 60, 40, 30, 30 },
		{ 80 },
	}
	local kept: number? = nil
	for i, parts in steps do
		local h = LeftStackRules.kept(LeftStackRules.row(parts, room, R).h, kept)
		expect(kept == nil or h >= kept, "step " .. i .. " shortened the strip")
		kept = h
	end
	expect(LeftStackRules.kept(look, kept) == kept, "the kept place is as tall as the strip was")
end)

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

-- the shortest player name (in wide capitals) whose ON THE DECKS strip, with NEXT and SKIP DJ, wraps on a w x h screen
local function wrapsAt(w: number, h: number): number
	local s = scaleOf(h)
	local room = LeftStackRules.room(w, L, s) / s
	for n = 1, 20 do
		local name = string.rep("W", n)
		local rows = MixLineView.model(
			{
				onDecks = string.format(Words.OnTheDecks, name),
				next = string.format(Words.NextInLine, name, 9),
				canSkip = true,
				voteText = nil,
				voteEndsAt = nil,
				result = nil,
				resultEndsAt = nil,
				played = nil,
			},
			MixLineView.mineOf(function(): unknown
				return nil
			end),
			NOW,
			true
		).rows
		if #LeftStackRules.row(widths(rows[1]), room, R).lines > 1 then
			return n
		end
	end
	return math.huge
end

-- the numbers each matrix size gives, for the report: scale, the room (screen px), the centre column, the lines of each card
-- shown at once (strip, line, invite, set, notice) and their stack's height (screen px)
for _, size in MATRIX do
	local s = scaleOf(size[2])
	local left, right = LeftStackRules.centreColumn(size[1], L, s)
	local lines: { string } = {}
	local height = -D.RowGap
	for _, row in worstRows() do
		local box = LeftStackRules.row(widths(row), LeftStackRules.room(size[1], L, s) / s, R)
		table.insert(lines, tostring(#box.lines))
		height += box.h + D.RowGap
	end
	print(
		string.format(
			"INFO %dx%d s %.3f x %.1f room %.1f centre %.1f..%.1f lines %s stack %.1f of %d px strip wraps at %s",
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
