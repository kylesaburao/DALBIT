--!strict
-- Offline test of what the line's client HUD draws (DalbitMix/MixLineView.luau: stripOf, mineOf, clock, model): the left cards
-- are the call-up and the turn-end card only (brief 61 item 159; the DJ LINE panel holds the rest). Each test names the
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

test("attributes of the wrong type are absent, so a stray attribute cannot put a number in a label", function()
	local s = strip({ [S.VoteText] = 5, [S.CanSkip] = "yes", [S.VoteEndsAt] = "soon" })
	expect(s.voteText == nil and s.canSkip == false and s.voteEndsAt == nil, "a wrong-typed value was read")
end)

test("a paused line reads as closed on the strip and the view, only from true, and draws no card of its own", function()
	expect(strip({ [S.Closed] = true }).closed == true, "the strip did not read Closed")
	expect(mine({ [M.Closed] = true }).closed == true, "the view did not read Closed")
	expect(
		strip({ [S.Closed] = "yes" }).closed == nil and mine({}).closed == nil,
		"a stray or absent Closed read as true"
	)
	local waiting = mine({ [M.State] = LineState.Waiting, [M.Closed] = true })
	expect(#MixLineView.model(waiting, 0, nil).rows == 0, "a paused line drew a card in the left stack")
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

test(
	"a called-up player sees the call as words and the dim 45 s clock, no button: the take is the booth prompt (BC-CARDS-4)",
	function()
		local calledEnds = NOW + MixConfig.Line.CallUpSeconds
		local m = mine({ [M.State] = LineState.CalledUp, [M.CalledEndsAt] = calledEnds })
		local row = rowOf(MixLineView.model(m, NOW), RowId.Line)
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

-- the turn-end card of a model's Set row; errors when there is none
local function cardOf(model: MixLineView.Model): MixLineView.Card
	local row = rowOf(model, RowId.Set)
	local card = if row ~= nil then row.card else nil
	if card == nil then
		error("no turn-end card", 2)
	end
	return card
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
		local model = MixLineView.model(m, NOW)
		local card = cardOf(model)
		expect(card.word == Words.GreatSet and card.detail == grades, "headline wrong")
		expect(#card.lines == 2, "two pay rows")
		expect(card.lines[1].label == Words.Shift and card.lines[1].moon == 50, "SHIFT row wrong")
		expect(card.lines[2].label == Words.Jobs and card.lines[2].moon == 15, "JOBS row wrong")
		local action = card.action
		expect(action ~= nil and action.text == Words.RejoinLine, "REJOIN DJ LINE missing")
		expect(
			action ~= nil and action.verb == Verb.JoinLine and action.role == PartRole.Primary,
			"REJOIN must be primary"
		)
		expect(model.refreshAt == ends, "the card goes at its end and no clock ticks: " .. tostring(model.refreshAt))
		local back = mine({ [M.SetWord] = Words.SetDone, [M.SetWordEndsAt] = ends, [M.State] = LineState.Waiting })
		expect(cardOf(MixLineView.model(back, NOW)).action == nil, "REJOIN offered to a player in line")
		expect(rowOf(MixLineView.model(m, ends), RowId.Set) == nil, "an ended card stayed")
		local unpaid = mine({
			[M.SetWord] = Words.SetDone,
			[M.SetWordEndsAt] = ends,
			[M.SetOutcome] = MixLineNames.Outcome.Completed,
			[M.SetShift] = 0,
			[M.SetJobs] = 0,
		})
		expect(#cardOf(MixLineView.model(unpaid, NOW)).lines == 0, "a row with nothing earned is drawn")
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
	local card = cardOf(MixLineView.model(m, NOW))
	expect(#card.lines == 1, "one row: " .. tostring(#card.lines))
	expect(card.lines[1].label == Words.Shift and card.lines[1].moon == 75, "SHIFT row wrong")
end)

test("a turn left early reads LEFT EARLY with its JOBS dim beside it, no SHIFT row, and REJOIN DJ LINE", function()
	local m = mine({
		[M.SetWord] = Words.LeftEarly,
		[M.SetWordEndsAt] = NOW + 15,
		[M.SetOutcome] = MixLineNames.Outcome.Left,
		[M.SetShift] = 0,
		[M.SetJobs] = 10,
	})
	local card = cardOf(MixLineView.model(m, NOW))
	expect(card.word == Words.LeftEarly, "headline word")
	expect(card.detail == nil and card.jobs == 10, "JOBS beside it: " .. tostring(card.jobs))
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
		local card = cardOf(MixLineView.model(m, NOW))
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
	local closed = MixLineView.model(m, NOW, ends)
	expect(rowOf(closed, RowId.Set) == nil, "a closed card still shows")
	expect(closed.refreshAt == nil, "a closed card still schedules a redraw: " .. tostring(closed.refreshAt))
	local later = mine({ [M.SetWord] = Words.LeftEarly, [M.SetWordEndsAt] = ends + 60 })
	expect(rowOf(MixLineView.model(later, NOW, ends), RowId.Set) ~= nil, "the next card is hidden")
	expect(rowOf(MixLineView.model(m, NOW, nil), RowId.Set) ~= nil, "an open card is hidden")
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
		local model = MixLineView.model(m, NOW)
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
		local open = cardOf(MixLineView.model(mine({ [M.SetWord] = Words.SetDone, [M.SetWordEndsAt] = ends }), NOW))
		expect(MixLineView.takesFocus(open, true, true), "a shown card with REJOIN takes the gamepad's focus")
		expect(
			not MixLineView.takesFocus(open, false, true),
			"a card hidden under the open DJ panel takes no focus yet"
		)
		expect(not MixLineView.takesFocus(open, true, false), "no focus moves without a gamepad")
		local barred = mine({ [M.SetWord] = Words.Skipped, [M.SetWordEndsAt] = ends, [M.BarEndsAt] = NOW + 600 })
		local card = cardOf(MixLineView.model(barred, NOW))
		expect(not MixLineView.takesFocus(card, true, true), "focus on a disabled DJ LINE BACK IN")
		expect(not MixLineView.takesFocus(nil, true, true), "focus with no card")
	end
)

test("a stranger with nothing to say gets no rows", function()
	expect(#MixLineView.model(STRANGER, NOW).rows == 0, "rows drawn for nothing")
end)

test("refreshAt is the next clock second, so the HUD redraws once a second and not per frame", function()
	local m = mine({ [M.State] = LineState.CalledUp, [M.CalledEndsAt] = NOW + 10.4 })
	local at = MixLineView.model(m, NOW).refreshAt
	expect(
		at ~= nil and math.abs(at - (NOW + 0.4)) < 1e-6,
		"next change must be the 9.4 to 9 boundary at +0.4 s, got " .. tostring(at)
	)
	expect(MixLineView.model(STRANGER, NOW).refreshAt == nil, "nothing shown has a timed change")
end)

test(
	"item 159: the left cards are the call-up and the turn-end card; the waiting place, invite, vote and notice are the panel's",
	function()
		local m = mine({
			[M.CanVote] = true,
			[M.State] = LineState.Waiting,
			[M.Place] = "YOU ARE 3RD",
			[M.Invite] = "MINA",
			[M.InviteEndsAt] = NOW + 9,
			[M.Notice] = Words.Missed,
		})
		expect(#MixLineView.model(m, NOW).rows == 0, "a waiting place, an invite or a notice drew a card")
	end
)

test("every word the HUD draws is upper case and free of the middle dot", function()
	local m = mine({ [M.State] = LineState.CalledUp, [M.CalledEndsAt] = NOW + 20 })
	for _, row in MixLineView.model(m, NOW).rows do
		for _, part in row.parts do
			expect(part.text == string.upper(part.text), part.text .. " is not upper case")
			expect(string.find(part.text, "\u{00B7}", 1, true) == nil, part.text .. " has a middle dot")
		end
	end
end)

-- the director's call 2 (BC-DJ-8): the strip carries the turn cap's end, so the DJ panel's header shows TURN CAP from it
test("cap: the strip carries the running turn's cap end, none with no turn or once its handover began", function()
	local MixLineRules = require("../MixLineRules")
	local line = MixLineRules.new()
	for _, id in { 1, 2 } do
		MixLineRules.setInHall(line, id, true, 0)
	end
	expect(MixLineView.strip(line, 0, nil).capEndsAt == nil, "an idle booth has a cap")
	MixLineRules.join(line, 1, 0)
	MixLineRules.takeDecks(line, 1, 0)
	local cap = MixLineRules.capSeconds(line)
	expect(
		MixLineView.strip(line, 10, nil).capEndsAt == cap,
		"the running turn's cap end is not its start plus the cap"
	)
	MixLineRules.join(line, 2, 5)
	MixLineRules.tick(line, cap)
	expect(MixLineView.strip(line, cap, nil).capEndsAt == nil, "a turn handing over still shows a cap")
	expect(strip({ [S.CapEndsAt] = 1234 }).capEndsAt == 1234, "stripOf does not read CapEndsAt")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
