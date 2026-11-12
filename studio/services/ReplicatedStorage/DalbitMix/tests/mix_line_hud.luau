--!strict
-- Offline test of what the line's client HUD draws (DalbitMix/MixLineView.luau: stripOf, mineOf, clock, model). Each test names the
-- failure it catches; the words are MixNames.Words and the times come from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_hud.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixLineNames = require("../MixLineNames")
local MixLineView = require("../MixLineView")
local MixNames = require("../MixNames")

local Words, Verb, LineState = MixNames.Words, MixNames.Verb, MixNames.LineState
local RowId, PartKind, PartRole = MixLineView.RowId, MixLineView.PartKind, MixLineView.PartRole
local S, M = MixLineNames.Strip, MixLineNames.Mine
local NOW = 1000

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

local function getter(values: { [string]: unknown }): (string) -> unknown
	return function(name: string): unknown
		return values[name]
	end
end
local function strip(values: { [string]: unknown }): MixLineView.Strip
	return MixLineView.stripOf(getter(values))
end
local function mine(values: { [string]: unknown }): MixLineView.Mine
	return MixLineView.mineOf(getter(values))
end
local function rowOf(model: MixLineView.Model, id: string): MixLineView.Row?
	for _, row in model.rows do
		if row.id == id then
			return row
		end
	end
	return nil
end
local function words(row: MixLineView.Row?): { string }
	local out: { string } = {}
	if row ~= nil then
		for _, part in row.parts do
			table.insert(out, part.text)
		end
	end
	return out
end
local function same(a: { string }, b: { string }): boolean
	return table.concat(a, "|") == table.concat(b, "|")
end
local function buttonOf(row: MixLineView.Row?, verb: string): MixLineView.Part?
	if row == nil then
		return nil
	end
	for _, part in row.parts do
		if part.verb == verb then
			return part
		end
	end
	return nil
end

local STRANGER = mine({})
local DECKS = strip({ [S.CanSkip] = true }) -- a player DJs and a skip vote may start

test("attributes of the wrong type are absent, so a stray attribute cannot put a number in a label", function()
	local s = strip({ [S.VoteText] = 5, [S.CanSkip] = "yes", [S.VoteEndsAt] = "soon" })
	expect(s.voteText == nil and s.canSkip == false and s.voteEndsAt == nil, "a wrong-typed value was read")
end)

test("a stranger's prompt reads Join, an empty action word None, a known word its action", function()
	expect(STRANGER.action == MixLineNames.Action.Join, "no attribute must be Join")
	expect(mine({ [M.Action] = "" }).action == MixLineNames.Action.None, "empty must be None")
	expect(mine({ [M.Action] = Words.LeaveLine }).action == MixLineNames.Action.Leave, "LEAVE DJ LINE must be Leave")
	expect(mine({ [M.Action] = Words.TakeDecks }).action == MixLineNames.Action.Take, "TAKE THE DECKS must be Take")
end)

test("the clock rounds up and splits minutes, so 0:24 shows for 23.2 s left and the last second reads 0:01", function()
	expect(MixLineView.clock(23.2) == "0:24", "23.2 s must read 0:24")
	expect(MixLineView.clock(0.1) == "0:01", "0.1 s must read 0:01")
	expect(MixLineView.clock(61) == "1:01", "61 s must read 1:01")
	expect(MixLineView.clock(-3) == "0:00", "a past time must read 0:00")
end)

test("a listener's vote card is SKIP DJ alone (a danger button that starts a vote): no row names the DJ", function()
	local row = rowOf(MixLineView.model(DECKS, STRANGER, NOW, true), RowId.Vote)
	expect(same(words(row), { Words.SkipDj }), "vote card words wrong: " .. table.concat(words(row), "|"))
	local skip = buttonOf(row, Verb.VoteStart)
	expect(
		skip ~= nil and skip.role == PartRole.Danger and skip.kind == PartKind.Button,
		"SKIP DJ must be a danger button"
	)
end)

test("no SKIP DJ when a vote may not start, and none for the DJ or guest who would be voted on", function()
	local closed = strip({ [S.CanSkip] = false })
	expect(rowOf(MixLineView.model(closed, STRANGER, NOW, true), RowId.Vote) == nil, "a vote card shown while closed")
	local players: { string } = { LineState.OnDecks, LineState.Guest }
	for _, state in players do
		local row = rowOf(MixLineView.model(DECKS, mine({ [M.State] = state }), NOW, true), RowId.Vote)
		expect(row == nil, state .. " must not see SKIP DJ")
	end
end)

test("the vote card is only for listeners in the hall and only while it has something to say", function()
	expect(rowOf(MixLineView.model(DECKS, STRANGER, NOW, false), RowId.Vote) == nil, "vote card shown outside the hall")
	expect(rowOf(MixLineView.model(strip({}), STRANGER, NOW, true), RowId.Vote) == nil, "vote card shown with nothing")
end)

test("a voter sees SKIP DJ? YES NO and the clock; after voting the tally replaces the buttons", function()
	local vote = strip({ [S.VoteText] = "YES 1 OF 3 NEEDED", [S.VoteEndsAt] = NOW + 23.2 })
	local before = rowOf(MixLineView.model(vote, mine({ [M.CanVote] = true }), NOW, true), RowId.Vote)
	expect(
		same(words(before), { Words.SkipDj .. "?", Words.Yes, Words.No, "0:24" }),
		"voter row wrong: " .. table.concat(words(before), "|")
	)
	local yes, no = buttonOf(before, Verb.VoteYes), buttonOf(before, Verb.VoteNo)
	expect(yes ~= nil and yes.role == PartRole.Danger, "YES must be danger")
	expect(no ~= nil and no.role == PartRole.Secondary, "NO must be secondary")
	local after = rowOf(MixLineView.model(vote, mine({ [M.CanVote] = false }), NOW, true), RowId.Vote)
	expect(
		same(words(after), { "YES 1 OF 3 NEEDED", "0:24" }) and buttonOf(after, Verb.VoteYes) == nil,
		"a spent voter must see the tally only"
	)
	local reserve = if after ~= nil then after.parts[1].reserve else nil
	expect(
		reserve ~= nil and #reserve >= #"YES 99 OF 99 NEEDED",
		"the tally reserves its widest words, so a count's new digit never wraps the card: " .. tostring(reserve)
	)
end)

test("a result shows for its window and then the vote card returns to SKIP DJ, or goes", function()
	local result = strip({ [S.CanSkip] = true, [S.Result] = Words.VoteFailed, [S.ResultEndsAt] = NOW + 3 })
	expect(
		same(words(rowOf(MixLineView.model(result, STRANGER, NOW, true), RowId.Vote)), { Words.VoteFailed }),
		"result not shown"
	)
	local late = MixLineView.model(result, STRANGER, NOW + 3, true)
	expect(same(words(rowOf(late, RowId.Vote)), { Words.SkipDj }), "an ended result must go")
	local skipped = strip({ [S.Result] = Words.DjSkipped, [S.ResultEndsAt] = NOW + 3 })
	expect(rowOf(MixLineView.model(skipped, STRANGER, NOW + 3, true), RowId.Vote) == nil, "an ended skip left a card")
end)

test("a waiting player sees YOU ARE 3RD and LEAVE DJ LINE sending LeaveLine", function()
	local row = rowOf(
		MixLineView.model(strip({}), mine({ [M.State] = LineState.Waiting, [M.Place] = "YOU ARE 3RD" }), NOW, true),
		RowId.Line
	)
	expect(same(words(row), { "YOU ARE 3RD", Words.LeaveLine }), "waiting row wrong")
	local leave = buttonOf(row, Verb.LeaveLine)
	expect(leave ~= nil and leave.role == PartRole.Danger, "LEAVE DJ LINE must be danger")
end)

test(
	"a called-up player sees the call as words and the dim 45 s clock, no button: the take is the booth prompt (BC-CARDS-4)",
	function()
		local calledEnds = NOW + MixConfig.Line.CallUpSeconds
		local m = mine({ [M.State] = LineState.CalledUp, [M.CalledEndsAt] = calledEnds })
		local row = rowOf(MixLineView.model(strip({}), m, NOW, true), RowId.Line)
		expect(
			same(words(row), { Words.CalledUp, MixLineView.clock(MixConfig.Line.CallUpSeconds) }),
			"call-up row wrong"
		)
		expect(
			row ~= nil and row.parts[1].kind == PartKind.Text and not row.parts[1].dim,
			"the call must be bright words"
		)
		expect(row ~= nil and row.parts[2].kind == PartKind.Text and row.parts[2].dim, "the clock must be dim words")
		expect(buttonOf(row, Verb.TakeDecks) == nil, "no TAKE THE DECKS button on the card")
	end
)

test("a B2B invite shows B2B WITH NAME, ACCEPT, DECLINE and the clock, and goes when it expires", function()
	local m = mine({ [M.Invite] = "MINA", [M.InviteEndsAt] = NOW + MixConfig.B2b.InviteSeconds })
	local row = rowOf(MixLineView.model(strip({}), m, NOW, true), RowId.Invite)
	expect(
		same(
			words(row),
			{ "B2B WITH MINA", Words.Accept, Words.Decline, MixLineView.clock(MixConfig.B2b.InviteSeconds) }
		),
		"invite row wrong"
	)
	expect(
		buttonOf(row, Verb.Accept) ~= nil and buttonOf(row, Verb.Decline) ~= nil,
		"ACCEPT and DECLINE must send their verbs"
	)
	expect(
		rowOf(MixLineView.model(strip({}), m, NOW + MixConfig.B2b.InviteSeconds, true), RowId.Invite) == nil,
		"an expired invite stayed"
	)
end)

test("a refusal's words show as a row of their own", function()
	local row = rowOf(MixLineView.model(strip({}), mine({ [M.Notice] = Words.Unlock }), NOW, true), RowId.Notice)
	expect(same(words(row), { Words.Unlock }), "notice row wrong")
end)

-- the turn-end card of a model's Set row; errors when there is none
local function cardOf(model: MixLineView.Model): MixLineView.Card
	local row = rowOf(model, RowId.Set)
	local card = if row ~= nil then row.card else nil
	if card == nil then
		error("no turn-end card", 2)
	end
	return card
end
local function pay(moon: number): string
	return string.format(Words.MoonPay, moon)
end

test(
	"a completed turn's card: the set word, its grades dim beside it, SHIFT and JOBS rows, REJOIN DJ LINE as the primary, no clock (BC-CARDS-1)",
	function()
		local ends = NOW + 15
		local grades = Words.Clean .. Words.GradeSeparator .. Words.Clean .. Words.GradeSeparator .. Words.Smooth
		local m = mine({
			[M.SetWord] = Words.GreatSet,
			[M.SetWordEndsAt] = ends,
			[M.SetOutcome] = MixLineNames.Outcome.Completed,
			[M.SetGrades] = grades,
			[M.SetShift] = 50,
			[M.SetJobs] = 15,
		})
		local model = MixLineView.model(strip({}), m, NOW, true)
		local card = cardOf(model)
		expect(card.word == Words.GreatSet and card.detail == grades, "headline wrong")
		expect(#card.lines == 2, "two pay rows")
		expect(card.lines[1].label == Words.Shift and card.lines[1].value == pay(50), "SHIFT row wrong")
		expect(card.lines[2].label == Words.Jobs and card.lines[2].value == pay(15), "JOBS row wrong")
		local action = card.action
		expect(action ~= nil and action.text == Words.RejoinLine, "REJOIN DJ LINE missing")
		expect(
			action ~= nil and action.verb == Verb.JoinLine and action.role == PartRole.Primary,
			"REJOIN must be primary"
		)
		expect(model.refreshAt == ends, "the card goes at its end and no clock ticks: " .. tostring(model.refreshAt))
		local back = mine({ [M.SetWord] = Words.SetDone, [M.SetWordEndsAt] = ends, [M.State] = LineState.Waiting })
		expect(
			cardOf(MixLineView.model(strip({}), back, NOW, true)).action == nil,
			"REJOIN offered to a player in line"
		)
		expect(rowOf(MixLineView.model(strip({}), m, ends, true), RowId.Set) == nil, "an ended card stayed")
		local unpaid = mine({
			[M.SetWord] = Words.SetDone,
			[M.SetWordEndsAt] = ends,
			[M.SetOutcome] = MixLineNames.Outcome.Completed,
			[M.SetShift] = 0,
			[M.SetJobs] = 0,
		})
		expect(
			#cardOf(MixLineView.model(strip({}), unpaid, NOW, true)).lines == 0,
			"a row with nothing earned is drawn"
		)
	end
)

test("a pay row with nothing earned is left out: SHIFT alone when no JOB paid, never NONE or +0 (item 169)", function()
	local m = mine({
		[M.SetWord] = Words.SetDone,
		[M.SetWordEndsAt] = NOW + 15,
		[M.SetOutcome] = MixLineNames.Outcome.Completed,
		[M.SetShift] = 75,
		[M.SetJobs] = 0,
	})
	local card = cardOf(MixLineView.model(strip({}), m, NOW, true))
	expect(#card.lines == 1, "one row: " .. tostring(#card.lines))
	expect(card.lines[1].label == Words.Shift and card.lines[1].value == pay(75), "SHIFT row wrong")
end)

test("a turn left early reads LEFT EARLY with its JOBS dim beside it, no SHIFT row, and REJOIN DJ LINE", function()
	local m = mine({
		[M.SetWord] = Words.LeftEarly,
		[M.SetWordEndsAt] = NOW + 15,
		[M.SetOutcome] = MixLineNames.Outcome.Left,
		[M.SetShift] = 0,
		[M.SetJobs] = 10,
	})
	local card = cardOf(MixLineView.model(strip({}), m, NOW, true))
	expect(card.word == Words.LeftEarly, "headline word")
	expect(
		card.detail == string.format(Words.LabelValue, Words.Jobs, pay(10)),
		"JOBS beside it: " .. tostring(card.detail)
	)
	expect(#card.lines == 0, "no SHIFT row on a turn that paid none")
	expect(card.action ~= nil and card.action.verb == Verb.JoinLine, "REJOIN DJ LINE")
end)

test("a turn left early or skipped with no JOB paid shows its word alone: no JOBS +0 MOON (item 169)", function()
	for _, word in { Words.LeftEarly, Words.Skipped } do
		local m = mine({
			[M.SetWord] = word,
			[M.SetWordEndsAt] = NOW + 15,
			[M.SetOutcome] = if word == Words.Skipped then MixLineNames.Outcome.Forfeit else MixLineNames.Outcome.Left,
			[M.SetShift] = 0,
			[M.SetJobs] = 0,
		})
		local card = cardOf(MixLineView.model(strip({}), m, NOW, true))
		expect(card.word == word, "headline word")
		expect(card.detail == nil, word .. " has a detail: " .. tostring(card.detail))
		expect(#card.lines == 0, word .. " has a pay row")
	end
end)

test("a card the player closed (gamepad B) is left out, and the next turn's card shows (item 169)", function()
	local ends = NOW + 15
	local m = mine({
		[M.SetWord] = Words.SetDone,
		[M.SetWordEndsAt] = ends,
		[M.SetOutcome] = MixLineNames.Outcome.Completed,
		[M.SetShift] = 50,
	})
	local closed = MixLineView.model(strip({}), m, NOW, true, ends)
	expect(rowOf(closed, RowId.Set) == nil, "a closed card still shows")
	expect(closed.refreshAt == nil, "a closed card still schedules a redraw: " .. tostring(closed.refreshAt))
	local later = mine({ [M.SetWord] = Words.LeftEarly, [M.SetWordEndsAt] = ends + 60 })
	expect(rowOf(MixLineView.model(strip({}), later, NOW, true, ends), RowId.Set) ~= nil, "the next card is hidden")
	expect(rowOf(MixLineView.model(strip({}), m, NOW, true, nil), RowId.Set) ~= nil, "an open card is hidden")
end)

test(
	"a skipped DJ's card shows the bar's clock on a disabled DJ LINE BACK IN in place of REJOIN, ticking each second",
	function()
		local barEnds = NOW + 14 * 60 + 20
		local m = mine({
			[M.SetWord] = Words.Skipped,
			[M.SetWordEndsAt] = NOW + 15,
			[M.SetOutcome] = MixLineNames.Outcome.Forfeit,
			[M.SetShift] = 0,
			[M.SetJobs] = 5,
			[M.BarEndsAt] = barEnds,
		})
		local model = MixLineView.model(strip({}), m, NOW, true)
		local card = cardOf(model)
		local action = card.action
		expect(action ~= nil and action.text == string.format(Words.BackIn, "14:20"), "the bar's words")
		expect(
			action ~= nil and action.kind == PartKind.Button and action.verb == nil,
			"a disabled button sends nothing"
		)
		expect(model.refreshAt == NOW + 1, "the bar's clock ticks: " .. tostring(model.refreshAt))
	end
)

test(
	"gamepad focus goes to the card's REJOIN DJ LINE once the card shows (Metrics: focus after each state change), never to a disabled button or with no gamepad",
	function()
		local ends = NOW + 15
		local open = cardOf(
			MixLineView.model(strip({}), mine({ [M.SetWord] = Words.SetDone, [M.SetWordEndsAt] = ends }), NOW, true)
		)
		expect(MixLineView.takesFocus(open, true, true), "a shown card with REJOIN takes the gamepad's focus")
		expect(
			not MixLineView.takesFocus(open, false, true),
			"a card hidden under the open DJ panel takes no focus yet"
		)
		expect(not MixLineView.takesFocus(open, true, false), "no focus moves without a gamepad")
		local barred = mine({ [M.SetWord] = Words.Skipped, [M.SetWordEndsAt] = ends, [M.BarEndsAt] = NOW + 600 })
		local card = cardOf(MixLineView.model(strip({}), barred, NOW, true))
		expect(not MixLineView.takesFocus(card, true, true), "focus on a disabled DJ LINE BACK IN")
		expect(not MixLineView.takesFocus(nil, true, true), "focus with no card")
	end
)

test("a stranger with nothing to say gets no rows", function()
	expect(#MixLineView.model(strip({}), STRANGER, NOW, true).rows == 0, "rows drawn for nothing")
end)

test("refreshAt is the next clock second, so the HUD redraws once a second and not per frame", function()
	local m = mine({ [M.State] = LineState.CalledUp, [M.CalledEndsAt] = NOW + 10.4 })
	local at = MixLineView.model(strip({}), m, NOW, true).refreshAt
	expect(
		at ~= nil and math.abs(at - (NOW + 0.4)) < 1e-6,
		"next change must be the 9.4 to 9 boundary at +0.4 s, got " .. tostring(at)
	)
	expect(MixLineView.model(DECKS, STRANGER, NOW, true).refreshAt == nil, "a strip with no clock has no timed change")
	local result = strip({ [S.Result] = Words.VoteFailed, [S.ResultEndsAt] = NOW + 3 })
	expect(MixLineView.model(result, STRANGER, NOW, true).refreshAt == NOW + 3, "a result must refresh at its end")
end)

test("every word the HUD draws is upper case and free of the middle dot", function()
	local vote = strip({ [S.VoteText] = "YES 1 OF 3 NEEDED", [S.VoteEndsAt] = NOW + 20 })
	local m = mine({
		[M.CanVote] = true,
		[M.State] = LineState.Waiting,
		[M.Place] = "YOU ARE 3RD",
		[M.Invite] = "MINA",
		[M.InviteEndsAt] = NOW + 9,
	})
	for _, row in MixLineView.model(vote, m, NOW, true).rows do
		for _, part in row.parts do
			expect(part.text == string.upper(part.text), part.text .. " is not upper case")
			expect(string.find(part.text, "\u{00B7}", 1, true) == nil, part.text .. " has a middle dot")
		end
	end
end)

-- the index of each row in the model, by id
local function places(model: MixLineView.Model): { [string]: number }
	local out: { [string]: number } = {}
	for i, row in model.rows do
		out[row.id] = i
	end
	return out
end

test(
	"the vote card is the last card with buttons and the notice the last row, so a vote's coming and going moves no other card",
	function()
		local ends = NOW + MixConfig.Line.CallUpSeconds
		local m = mine({
			[M.State] = LineState.Waiting,
			[M.Place] = "YOU ARE 3RD",
			[M.Invite] = "MINA",
			[M.InviteEndsAt] = ends,
			[M.SetWord] = Words.SetDone,
			[M.SetWordEndsAt] = ends,
			[M.Notice] = Words.Unlock,
		})
		local before = places(MixLineView.model(strip({}), m, NOW, true))
		local cases: { [string]: MixLineView.Model } = {
			["SKIP DJ"] = MixLineView.model(DECKS, m, NOW, true),
			["a vote"] = MixLineView.model(
				strip({ [S.VoteText] = "YES 1 OF 3 NEEDED", [S.VoteEndsAt] = NOW + 9 }),
				m,
				NOW,
				true
			),
			["a skip result"] = MixLineView.model(
				strip({ [S.Result] = Words.DjSkipped, [S.ResultEndsAt] = NOW + 3 }),
				m,
				NOW,
				true
			),
		}
		for what, model in cases do
			local after = places(model)
			expect(after[RowId.Vote] ~= nil, "no vote card on " .. what)
			for _, id in { RowId.Line, RowId.Invite, RowId.Set } do
				expect(after[id] == before[id], id .. " moved on " .. what)
			end
			expect(
				after[RowId.Vote] == #model.rows - 1 and after[RowId.Notice] == #model.rows,
				"order wrong on " .. what
			)
		end
	end
)

test("every row has words: no row only keeps a place", function()
	local m = mine({ [M.State] = LineState.Waiting, [M.Place] = "YOU ARE 3RD" })
	for _, model in { MixLineView.model(strip({}), m, NOW, true), MixLineView.model(DECKS, m, NOW, true) } do
		for _, row in model.rows do
			for _, part in row.parts do
				expect(part.text ~= "", row.id .. " has a part with no words")
			end
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
