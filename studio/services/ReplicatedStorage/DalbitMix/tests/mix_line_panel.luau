--!strict
-- Offline test of the DJ LINE panel's content model (DalbitMix/MixLinePanel.luau, brief 61 items 159 and 165; the DjLine board's
-- states): the tag (the count, LINE EMPTY, DECKS FREE, a notice, DJ ROLE LOCKED), NEXT (never the DJ; YOU at the head), YOUR
-- PLACE, JOIN or LEAVE DJ LINE, the call-up, the bar, the role's unlocks, the confirms, SKIP DJ and why it is unavailable, a running
-- vote, its result and the B2B invite, with no hint lines. Each test names the failure it catches; every time is read from
-- MixConfig and every word from MixNames.Words. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_panel.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixLineConfig = require("../MixLineConfig")
local MixLineNames = require("../MixLineNames")
local MixLinePanel = require("../MixLinePanel")
local MixLineRules = require("../MixLineRules")
local MixLineView = require("../MixLineView")
local MixNames = require("../MixNames")

local Words, Verb, LineState = MixNames.Words, MixNames.Verb, MixNames.LineState
local Action, Refusal = MixLineNames.Action, MixLineNames.Refusal
local RowId, PartKind, PartRole = MixLinePanel.RowId, MixLinePanel.PartKind, MixLinePanel.PartRole
local Act, Ask = MixLinePanel.Act, MixLinePanel.Ask
local VoteCfg, LineCfg = MixConfig.Vote, MixConfig.Line
local NOW = 1000
-- the role's prices as a client words them (the test's own figures: the client reads Kit's)
local UNLOCK: MixLinePanel.Unlock =
	{ price = "2,500 MOON", pass = "R$ 299", passName = "DJ PASS", now = "3,120 MOON", after = "620" }

local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function none(_name: string): unknown
	return nil
end
local function strip(): MixLineView.Strip
	return MixLineView.stripOf(none)
end
local function mine(state: string?, action: string): MixLineView.Mine
	local m = MixLineView.mineOf(none)
	m.state, m.action = state, action
	return m
end
local function hall(nextName: string?, nextMore: number, onDecks: boolean): MixLinePanel.Hall
	return { nextName = nextName, nextMore = nextMore, onDecks = onDecks, skipRefusal = nil, skipOpensAt = nil }
end
local function extra(): MixLinePanel.Extra
	return MixLinePanel.extraOf(none)
end

local function row(model: MixLinePanel.Model, id: string): MixLinePanel.Row?
	for _, r in model.rows do
		if r.id == id then
			return r
		end
	end
	return nil
end
local function words(r: MixLinePanel.Row?): string
	if r == nil then
		return "<none>"
	end
	local out: { string } = {}
	for _, part in r.parts do
		table.insert(out, part.text)
	end
	return table.concat(out, " | ")
end
local function said(model: MixLinePanel.Model, id: string): string
	return words(row(model, id))
end
local function pressable(model: MixLinePanel.Model, text: string): MixLinePanel.Part?
	for _, r in model.rows do
		for _, part in r.parts do
			if part.kind == PartKind.Button and part.text == text then
				return part
			end
		end
	end
	return nil
end
local function anyText(model: MixLinePanel.Model, needle: string): boolean
	for _, r in model.rows do
		for _, part in r.parts do
			if string.find(part.text, needle, 1, true) ~= nil then
				return true
			end
		end
	end
	return false
end

test("who's next: the first waiting player and how many more, never the DJ or the B2B guest", function()
	local line = MixLineRules.new()
	for _, id in { 1, 2, 3, 4, 5 } do
		MixLineRules.setInHall(line, id, true, 0)
	end
	MixLineRules.join(line, 1, 0)
	MixLineRules.takeDecks(line, 1, 0)
	local names = { [1] = "MINA", [2] = "JOON", [3] = "SORA", [4] = "HANA", [5] = "DARA" }
	local nameOf = function(id: number): string
		return names[id]
	end
	local idle = MixLinePanel.hall(line, nameOf, 1)
	expect(idle.nextName == nil and idle.onDecks, "an empty line names someone, or the DJ is not on")
	MixLineRules.invite(line, 1, 2, 1, true)
	MixLineRules.accept(line, 2, 2)
	MixLineRules.join(line, 2, 3)
	MixLineRules.join(line, 3, 4)
	MixLineRules.join(line, 4, 5)
	local h = MixLinePanel.hall(line, nameOf, 6)
	expect(h.nextName == "SORA" and h.nextMore == 1, "next: " .. tostring(h.nextName) .. " +" .. h.nextMore)
	local model = MixLinePanel.model(strip(), mine(nil, Action.Join), h, extra(), NOW, nil, nil)
	expect(said(model, RowId.Next) == Words.NextLabel .. " | SORA", said(model, RowId.Next))
	expect(said(model, RowId.Tag) == string.format(Words.InLine, 2), said(model, RowId.Tag))
	expect(not anyText(model, "MINA"), "the panel names the DJ")
end)

test("the tag: DECKS FREE with nobody on, LINE EMPTY while a player DJs, the count capped at MaxCount+", function()
	local free = MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0, false), extra(), NOW, nil, nil)
	expect(said(free, RowId.Tag) == Words.DecksFree, said(free, RowId.Tag))
	expect(row(free, RowId.Set) == nil, "a skip block with nobody to skip")
	expect(row(free, RowId.Next) == nil, "a NEXT row for an empty line")
	local empty = MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)
	expect(said(empty, RowId.Tag) == Words.LineEmpty, said(empty, RowId.Tag))
	local max = MixLineConfig.Panel.MaxCount
	local many = MixLinePanel.model(strip(), mine(nil, Action.Join), hall("JOON", max, true), extra(), NOW, nil, nil)
	expect(said(many, RowId.Tag) == string.format(Words.InLineOver, max), said(many, RowId.Tag))
end)

test("JOIN DJ LINE for a stranger; a waiting player sees YOUR PLACE and LEAVE DJ LINE, which asks first", function()
	local model = MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)
	local join = pressable(model, Words.JoinLine)
	expect(join ~= nil and join.verb == Verb.JoinLine and join.role == PartRole.Primary and join.enabled, "JOIN")
	local e = extra()
	e.place = 3
	model = MixLinePanel.model(strip(), mine(LineState.Waiting, Action.Leave), hall("JOON", 3, true), e, NOW, nil, nil)
	expect(said(model, RowId.Place) == Words.YourPlaceLabel .. " | 3RD", said(model, RowId.Place))
	local leave = pressable(model, Words.LeaveLine)
	expect(leave ~= nil and leave.act == Act.AskLeave and leave.verb == nil, "LEAVE DJ LINE sends at once")
	expect(leave ~= nil and leave.role == PartRole.Secondary, "LEAVE DJ LINE is not SECONDARY")
end)

test("LEAVE's confirm: LEAVE AND LOSE 3RD? with LEAVE and STAY, the rest unavailable while it asks", function()
	local e = extra()
	e.place = 3
	local s = strip()
	s.canSkip = true
	local model =
		MixLinePanel.model(s, mine(LineState.Waiting, Action.Leave), hall("JOON", 3, true), e, NOW, Ask.Leave, nil)
	expect(model.ask == Ask.Leave, "the ask lapsed")
	expect(said(model, RowId.Ask) == "LEAVE AND LOSE 3RD? | LEAVE | STAY", said(model, RowId.Ask))
	local leave = pressable(model, Words.LeaveConfirm)
	expect(leave ~= nil and leave.verb == Verb.LeaveLine and leave.role == PartRole.Danger and leave.enabled, "LEAVE")
	local stay = pressable(model, Words.Stay)
	expect(stay ~= nil and stay.act == Act.Cancel and stay.enabled, "STAY")
	local skip = pressable(model, Words.SkipDj)
	expect(skip ~= nil and not skip.enabled, "SKIP DJ stays live while LEAVE asks")
	expect(row(model, RowId.Place) == nil, "YOUR PLACE beside its confirm")
	local stranger = MixLinePanel.model(s, mine(nil, Action.Join), hall("JOON", 3, true), e, NOW, Ask.Leave, nil)
	expect(stranger.ask == nil and row(stranger, RowId.Ask) == nil, "a LEAVE confirm outlived the place")
end)

test("next up: NEXT reads YOU at the head of the line, with no place row", function()
	local e = extra()
	e.place = 1
	local model =
		MixLinePanel.model(strip(), mine(LineState.Waiting, Action.Leave), hall("ME", 3, true), e, NOW, nil, nil)
	expect(said(model, RowId.Next) == Words.NextLabel .. " | " .. Words.NextYou, said(model, RowId.Next))
	expect(row(model, RowId.Place) == nil, "a place row at the head")
end)

test("the call-up: YOU'RE UP, its clock and TAKE THE DECKS, no NEXT row, refreshing on the second", function()
	local called = mine(LineState.CalledUp, Action.Take)
	called.calledEndsAt = NOW + LineCfg.CallUpSeconds - 0.5
	local model = MixLinePanel.model(strip(), called, hall("ME", 2, true), extra(), NOW, nil, nil)
	local expected = Words.YoureUp
		.. " | "
		.. MixLineView.clock(LineCfg.CallUpSeconds - 0.5)
		.. " | "
		.. Words.TakeDecks
	expect(said(model, RowId.Line) == expected, said(model, RowId.Line))
	local take = pressable(model, Words.TakeDecks)
	expect(take ~= nil and take.verb == Verb.TakeDecks and take.role == PartRole.Primary, "TAKE THE DECKS")
	expect(row(model, RowId.Next) == nil, "a NEXT row naming the called player")
	expect(model.refreshAt == NOW + 0.5, "refreshAt " .. tostring(model.refreshAt))
end)

test("barred: BACK IN mm:ss unavailable in place of JOIN, gone when the bar ends", function()
	local e = extra()
	e.barredUntil = NOW + VoteCfg.BarSeconds - 40
	local model = MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0, true), e, NOW, nil, nil)
	local back = pressable(model, "BACK IN 14:20")
	expect(back ~= nil and not back.enabled and back.verb == nil, said(model, RowId.Line))
	expect(model.refreshAt == NOW + 1, "the bar's clock does not tick")
	local after =
		MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0, true), e, e.barredUntil :: number, nil, nil)
	expect(pressable(after, Words.JoinLine) ~= nil, "no JOIN once the bar ends")
end)

test(
	"no DJ role: DJ ROLE LOCKED, UNLOCK <price> (asks first) and the pass with its price; none when not offered",
	function()
		local e = extra()
		e.locked = true
		local model = MixLinePanel.model(strip(), mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, nil, UNLOCK)
		expect(said(model, RowId.Tag) == Words.DjRoleLocked, said(model, RowId.Tag))
		expect(said(model, RowId.Line) == "UNLOCK 2,500 MOON | DJ PASS R$ 299", said(model, RowId.Line))
		local unlock = pressable(model, "UNLOCK 2,500 MOON")
		expect(unlock ~= nil and unlock.act == Act.AskUnlock and unlock.role == PartRole.Spend, "UNLOCK")
		local pass = pressable(model, "DJ PASS R$ 299")
		expect(pass ~= nil and pass.act == Act.Pass and pass.role == PartRole.Robux, "DJ PASS")
		local hidden = table.clone(UNLOCK)
		hidden.pass = nil
		local alone = MixLinePanel.model(strip(), mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, nil, hidden)
		expect(said(alone, RowId.Line) == "UNLOCK 2,500 MOON", said(alone, RowId.Line))
	end
)

test("UNLOCK's confirm: UNLOCK THE DJ ROLE?, the balance, CONFIRM <price> and CANCEL; the set block hides", function()
	local e = extra()
	e.locked = true
	local s = strip()
	s.canSkip = true
	local model = MixLinePanel.model(s, mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, Ask.Unlock, UNLOCK)
	local expected = Words.UnlockAsk .. " | 3,120 MOON NOW, 620 AFTER | CONFIRM 2,500 MOON | " .. Words.Cancel
	expect(said(model, RowId.Ask) == expected, said(model, RowId.Ask))
	local confirm = pressable(model, "CONFIRM 2,500 MOON")
	expect(confirm ~= nil and confirm.act == Act.Unlock and confirm.enabled, "CONFIRM")
	expect(row(model, RowId.Set) == nil, "the set block beside a spend")
end)

test("SKIP DJ asks first: START A SKIP VOTE? with VOTE YES and CANCEL, JOIN unavailable meanwhile", function()
	local s = strip()
	s.canSkip = true
	local model = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)
	local skip = pressable(model, Words.SkipDj)
	expect(skip ~= nil and skip.act == Act.AskSkip and skip.verb == nil and skip.role == PartRole.Danger, "SKIP DJ")
	local asked = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, Ask.Skip, nil)
	local expected = Words.SkipAsk .. " | " .. Words.VoteYes .. " | " .. Words.Cancel
	expect(said(asked, RowId.Set) == expected, said(asked, RowId.Set))
	local yes = pressable(asked, Words.VoteYes)
	expect(yes ~= nil and yes.verb == Verb.VoteStart and yes.enabled, "VOTE YES")
	local join = pressable(asked, Words.JoinLine)
	expect(join ~= nil and not join.enabled, "JOIN live while the skip asks")
	s.canSkip = false
	local lapsed = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, Ask.Skip, nil)
	expect(lapsed.ask == nil, "a skip confirm outlived the chance")
end)

test("SKIP DJ unavailable says why: voting opens in, too few, used, a handover; the DJ gets no rows", function()
	local h = hall(nil, 0, true)
	h.skipRefusal, h.skipOpensAt = Refusal.TooEarly, NOW + 72
	local early = MixLinePanel.model(strip(), mine(nil, Action.Join), h, extra(), NOW, nil, nil)
	local skip = pressable(early, Words.SkipDj)
	expect(skip ~= nil and not skip.enabled, "SKIP DJ live too early")
	expect(said(early, RowId.Set) == Words.SkipDj .. " | VOTING OPENS IN 1:12", said(early, RowId.Set))
	local cases = {
		[Refusal.TooFew] = string.format(Words.TooFewToVote, VoteCfg.MinVoters),
		[Refusal.VoteSpent] = Words.VoteUsed,
		[Refusal.Handover] = Words.NoVoteHandover,
	}
	for refusal, reason in cases do
		h.skipRefusal, h.skipOpensAt = refusal, nil
		local model = MixLinePanel.model(strip(), mine(nil, Action.Join), h, extra(), NOW, nil, nil)
		expect(said(model, RowId.Set) == Words.SkipDj .. " | " .. reason, said(model, RowId.Set))
	end
	local dj = MixLinePanel.model(strip(), mine(LineState.OnDecks, Action.None), h, extra(), NOW, nil, nil)
	expect(#dj.rows == 0, "the DJ gets panel rows: the DJ uses the DJ panel")
end)

test("a running vote: SKIP DJ?, its clock, YES and NO for a voter; the tally and VOTED once voted", function()
	local s = strip()
	s.voteText, s.voteEndsAt = string.format(Words.VoteTally, 2, 3), NOW + 24
	local voter = mine(nil, Action.Join)
	voter.canVote = true
	local model = MixLinePanel.model(s, voter, hall(nil, 0, true), extra(), NOW, nil, nil)
	expect(said(model, RowId.Set) == "SKIP DJ? | 0:24 | YES | NO", said(model, RowId.Set))
	expect((pressable(model, Words.Yes) :: MixLinePanel.Part).verb == Verb.VoteYes, "YES")
	local e = extra()
	e.voted = true
	local voted = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0, true), e, NOW, nil, nil)
	expect(said(voted, RowId.Set) == "SKIP DJ? | 0:24 | YES 2 OF 3 NEEDED | VOTED", said(voted, RowId.Set))
	local over = MixLinePanel.model(s, voter, hall(nil, 0, true), extra(), NOW + 24, nil, nil)
	expect(pressable(over, Words.Yes) == nil, "the vote outlives its clock")
end)

test("the vote's result in the set block until it ends, with no hint line", function()
	local s = strip()
	s.result, s.resultEndsAt = Words.DjSkipped, NOW + VoteCfg.ResultSeconds
	s.canSkip = true
	local model = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)
	expect(said(model, RowId.Set) == Words.DjSkipped, said(model, RowId.Set))
	expect(model.refreshAt == NOW + VoteCfg.ResultSeconds, "the result's end refreshes nothing")
end)

test("the B2B invite: B2B INVITE, its clock, DECLINE and ACCEPT, the host unnamed", function()
	local m = mine(nil, Action.Join)
	m.invite, m.inviteEndsAt = "MINA", NOW + 14
	local model = MixLinePanel.model(strip(), m, hall(nil, 0, true), extra(), NOW, nil, nil)
	expect(said(model, RowId.Invite) == "B2B INVITE | 0:14 | DECLINE | ACCEPT", said(model, RowId.Invite))
	expect(not anyText(model, "MINA"), "the invite names the DJ")
	expect((pressable(model, Words.Accept) :: MixLinePanel.Part).verb == Verb.Accept, "ACCEPT")
	local gone = MixLinePanel.model(strip(), m, hall(nil, 0, true), extra(), NOW + 14, nil, nil)
	expect(row(gone, RowId.Invite) == nil, "an expired invite shows")
end)

test("a notice takes the tag: MISSED, BACK OF DJ LINE and LEFT THE DJ LINE; no consequence hints anywhere", function()
	for _, word in { Words.Missed, Words.LeftLine } do
		local m = mine(nil, Action.Join)
		m.notice = word
		local model = MixLinePanel.model(strip(), m, hall("JOON", 0, true), extra(), NOW, nil, nil)
		expect(said(model, RowId.Tag) == word, said(model, RowId.Tag))
		expect(not (row(model, RowId.Tag) :: MixLinePanel.Row).parts[1].dim, "the notice drawn at the hint tier")
	end
	local called = mine(LineState.CalledUp, Action.Take)
	called.calledEndsAt = NOW + 10
	local model = MixLinePanel.model(strip(), called, hall("ME", 0, true), extra(), NOW, nil, nil)
	expect(not anyText(model, "MISS"), "a consequence hint under the call-up")
end)

test("the client reads the panel's attributes by MixLineNames' names; a wrong type reads as absent", function()
	local H, M = MixLineNames.PanelHall, MixLineNames.PanelMine
	local hallValues: { [string]: unknown } = {
		[H.NextName] = "JOON",
		[H.NextMore] = 2,
		[H.OnDecks] = true,
		[H.SkipRefusal] = Refusal.TooEarly,
		[H.SkipOpensAt] = NOW + 5,
	}
	local h = MixLinePanel.hallOf(function(name: string): unknown
		return hallValues[name]
	end)
	expect(h.nextName == "JOON" and h.nextMore == 2 and h.onDecks, "hallOf")
	expect(h.skipRefusal == Refusal.TooEarly and h.skipOpensAt == NOW + 5, "hallOf's skip")
	local mineValues: { [string]: unknown } = {
		[M.Place] = 3,
		[M.Voted] = true,
		[M.Locked] = true,
		[M.BarredUntil] = NOW + 5,
		[M.TurnResult] = MixLineNames.Outcome.Forfeit,
		[M.TurnResultEndsAt] = "soon",
		[M.MarkAt] = NOW,
		[M.MarkEndsAt] = NOW + 20,
	}
	local function get(name: string): unknown
		return mineValues[name]
	end
	local e = MixLinePanel.extraOf(get)
	expect(e.place == 3 and e.voted and e.locked and e.barredUntil == NOW + 5, "extraOf")
	expect(e.turnResult == MixLineNames.Outcome.Forfeit and e.turnResultEndsAt == nil, "a string read as a time")
	local markAt, markEndsAt = MixLinePanel.markOf(get)
	expect(markAt == NOW and markEndsAt == NOW + 20, "markOf")
	local empty = MixLinePanel.hallOf(none)
	expect(empty.nextName == nil and empty.nextMore == 0 and not empty.onDecks, "an empty hall")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
