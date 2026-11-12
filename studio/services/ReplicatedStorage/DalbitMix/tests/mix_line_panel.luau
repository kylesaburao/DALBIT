--!strict
-- Offline test of the DJ LINE panel's content model (DalbitMix/MixLinePanel.luau, brief 61 items 159, 165 and 169.2; the DjLine
-- board's states 1 to 21): the tag (the count, LINE EMPTY, DECKS FREE, LINE PAUSED, a notice, COULDN'T JOIN, DJ ROLE LOCKED,
-- nothing while loading), NEXT (never the DJ; YOU at the head), YOUR PLACE, JOIN or LEAVE DJ LINE, the call-up, the bar, the
-- role's unlocks with each price once on its button, the confirms (keep left, commit right), SKIP DJ (its clock before the vote opens, else not drawn), a running vote,
-- its result and the B2B invite in the set block, LOADING, with no hint or reason lines. Each row's form and group are the
-- board's (what the layout stacks). Each test names the failure it catches; every time is read from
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
local Form, Group, Tier = MixLinePanel.Form, MixLinePanel.Group, MixLinePanel.Tier
local VoteCfg, LineCfg = MixConfig.Vote, MixConfig.Line
local NOW = 1000
-- the role's prices and the balance as numbers (the test's own figures: the client reads Kit's)
local UNLOCK: MixLinePanel.Unlock = {
	moon = 2500,
	robux = 299,
	passName = "DJ PASS",
	now = 3120,
	after = 620,
	short = false,
}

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
-- a part's words: an Amount as [coin] and its number, a button's price after its words ([coin] or R$ and the number)
local function partWords(part: MixLinePanel.Part): string
	local moon, robux = part.amount, part.robux
	local price = if moon ~= nil then "[coin] " .. moon elseif robux ~= nil then "R$ " .. robux else nil
	if part.kind == PartKind.Amount then
		return price :: string
	end
	return if price ~= nil then part.text .. " " .. price else part.text
end
-- a row's words
local function words(r: MixLinePanel.Row?): string
	if r == nil then
		return "<none>"
	end
	local out: { string } = {}
	for _, part in r.parts do
		table.insert(out, partWords(part))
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
-- the model for one state; the rest of the input absent
local function build(
	s: MixLineView.Strip,
	m: MixLineView.Mine,
	h: MixLinePanel.Hall,
	e: MixLinePanel.Extra,
	now: number,
	ask: string?,
	unlock: MixLinePanel.Unlock?
): MixLinePanel.Model
	return MixLinePanel.model({
		strip = s,
		mine = m,
		hall = h,
		extra = e,
		now = now,
		ask = ask,
		unlock = unlock,
		loading = false,
		refused = false,
	})
end
-- the rows' ids in order
local function ids(m: MixLinePanel.Model): string
	local out: { string } = {}
	for _, r in m.rows do
		table.insert(out, r.id)
	end
	return table.concat(out, ",")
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
	local m = build(strip(), mine(nil, Action.Join), h, extra(), NOW, nil, nil)
	expect(said(m, RowId.Next) == Words.NextLabel .. " | SORA", said(m, RowId.Next))
	expect(said(m, RowId.Tag) == string.format(Words.InLine, 2), said(m, RowId.Tag))
	expect(not anyText(m, "MINA"), "the panel names the DJ")
end)

test("state 1 and 2: DECKS FREE with JOIN alone; LINE EMPTY with JOIN, then SKIP DJ in the set block", function()
	local free = build(strip(), mine(nil, Action.Join), hall(nil, 0, false), extra(), NOW, nil, nil)
	expect(ids(free) == "Tag,Line", "state 1's rows: " .. ids(free))
	expect(said(free, RowId.Tag) == Words.DecksFree, said(free, RowId.Tag))
	local s = strip()
	s.canSkip = true
	local empty = build(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)
	expect(ids(empty) == "Tag,Line,SetActs", "state 2's rows: " .. ids(empty))
	expect(said(empty, RowId.Tag) == Words.LineEmpty, said(empty, RowId.Tag))
	local max = MixLineConfig.Panel.MaxCount
	local many = build(strip(), mine(nil, Action.Join), hall("JOON", max, true), extra(), NOW, nil, nil)
	expect(said(many, RowId.Tag) == string.format(Words.InLineOver, max), said(many, RowId.Tag))
end)

test("forms, groups and tiers: the board's header, label and value rows, buttons and set block", function()
	local s = strip()
	s.voteText, s.voteEndsAt = string.format(Words.VoteTally, 2, 3), NOW + 24
	local voter = mine(LineState.Waiting, Action.Leave)
	voter.canVote = true
	local e = extra()
	e.place = 3
	local m = build(s, voter, hall("JOON", 3, true), e, NOW, nil, nil)
	expect(ids(m) == "Tag,Next,Place,Line,SetHead,SetActs", "state 7's rows: " .. ids(m))
	local want = {
		Tag = { Form.Tag, Group.Head },
		Next = { Form.Pair, Group.Line },
		Place = { Form.Pair, Group.Line },
		Line = { Form.Wide, Group.Line },
		SetHead = { Form.Title, Group.Set },
		SetActs = { Form.Halves, Group.Set },
	}
	for _, r in m.rows do
		local w = want[r.id]
		expect(r.form == w[1] and r.group == w[2], r.id .. ": " .. r.form .. " in " .. r.group)
	end
	local tag = (row(m, RowId.Tag) :: MixLinePanel.Row).parts[1]
	expect(tag.tier == Tier.Hint, "the count is not at the hint tier")
	local next = (row(m, RowId.Next) :: MixLinePanel.Row).parts
	expect(next[1].tier == Tier.Hint and next[2].tier == Tier.Hint, "NEXT's label and name tiers (both HINT)")
	local head = (row(m, RowId.SetHead) :: MixLinePanel.Row).parts
	expect(
		head[1].tier == Tier.Item and head[2].tier == Tier.Item,
		"SKIP DJ? and its clock's tiers (ITEM, under TITLE)"
	)
end)

test("state 4: a waiting player sees YOUR PLACE and LEAVE DJ LINE (SECONDARY, asks first)", function()
	local m = build(strip(), mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)
	local join = pressable(m, Words.JoinLine)
	expect(join ~= nil and join.verb == Verb.JoinLine and join.role == PartRole.Primary and join.enabled, "JOIN")
	local e = extra()
	e.place = 3
	m = build(strip(), mine(LineState.Waiting, Action.Leave), hall("JOON", 3, true), e, NOW, nil, nil)
	expect(said(m, RowId.Place) == Words.YourPlaceLabel .. " | 3RD", said(m, RowId.Place))
	local leave = pressable(m, Words.LeaveLine)
	expect(leave ~= nil and leave.act == Act.AskLeave and leave.verb == nil, "LEAVE DJ LINE sends at once")
	expect(leave ~= nil and leave.role == PartRole.Secondary, "LEAVE DJ LINE is not SECONDARY")
end)

test(
	"state 5: LEAVE DJ LINE? under NEXT, STAY (SECONDARY, left) and LEAVE (DANGER, right), SKIP DJ stepped down",
	function()
		local e = extra()
		e.place = 3
		local s = strip()
		s.canSkip = true
		local m = build(s, mine(LineState.Waiting, Action.Leave), hall("JOON", 3, true), e, NOW, Ask.Leave, nil)
		expect(m.ask == Ask.Leave, "the ask lapsed")
		expect(ids(m) == "Tag,Next,Ask,Line,SetActs", "state 5's rows: " .. ids(m))
		expect(said(m, RowId.Ask) == "LEAVE DJ LINE?", said(m, RowId.Ask))
		local ask = row(m, RowId.Ask) :: MixLinePanel.Row
		expect(ask.form == Form.Item and ask.parts[1].tier == Tier.Item, "the question's form and tier")
		expect(said(m, RowId.Line) == "STAY | LEAVE", said(m, RowId.Line))
		expect((row(m, RowId.Line) :: MixLinePanel.Row).form == Form.Halves, "LEAVE and STAY not in halves")
		local leave = pressable(m, Words.LeaveConfirm)
		expect(
			leave ~= nil and leave.verb == Verb.LeaveLine and leave.role == PartRole.Danger and leave.enabled,
			"LEAVE"
		)
		local stay = pressable(m, Words.Stay)
		expect(stay ~= nil and stay.act == Act.Cancel and stay.role == PartRole.Secondary and stay.enabled, "STAY")
		local skip = pressable(m, Words.SkipDj)
		expect(skip ~= nil and not skip.enabled, "SKIP DJ stays live while LEAVE asks")
		local stranger = build(s, mine(nil, Action.Join), hall("JOON", 3, true), e, NOW, Ask.Leave, nil)
		expect(stranger.ask == nil and row(stranger, RowId.Ask) == nil, "a LEAVE confirm outlived the place")
	end
)

test("state 6: NEXT reads YOU at the head of the line; YOUR PLACE reads 1ST", function()
	local e = extra()
	e.place = 1
	local m = build(strip(), mine(LineState.Waiting, Action.Leave), hall("ME", 3, true), e, NOW, nil, nil)
	expect(said(m, RowId.Next) == Words.NextLabel .. " | " .. Words.NextYou, said(m, RowId.Next))
	expect(said(m, RowId.Place) == Words.YourPlaceLabel .. " | 1ST", said(m, RowId.Place))
end)

test("state 11: YOU'RE UP and its clock at ITEM, TAKE THE DECKS, no NEXT row, no SKIP DJ in a handover", function()
	local called = mine(LineState.CalledUp, Action.Take)
	called.calledEndsAt = NOW + LineCfg.CallUpSeconds - 0.5
	local h = hall("ME", 2, true)
	h.skipRefusal = Refusal.Handover
	local m = build(strip(), called, h, extra(), NOW, nil, nil)
	expect(ids(m) == "Tag,Called,Line", "state 11's rows: " .. ids(m))
	local clock = MixLineView.clock(LineCfg.CallUpSeconds - 0.5)
	expect(said(m, RowId.Called) == Words.YoureUp .. " | " .. clock, said(m, RowId.Called))
	local up = row(m, RowId.Called) :: MixLinePanel.Row
	expect(up.form == Form.Pair and up.parts[1].tier == Tier.Item, "YOU'RE UP outranks the TITLE")
	local take = pressable(m, Words.TakeDecks)
	expect(take ~= nil and take.verb == Verb.TakeDecks and take.role == PartRole.Primary, "TAKE THE DECKS")
	expect(m.refreshAt == NOW + 0.5, "refreshAt " .. tostring(m.refreshAt))
end)

test("state 19: barred, BACK IN mm:ss unavailable in place of JOIN, gone when the bar ends", function()
	local e = extra()
	e.barredUntil = NOW + VoteCfg.BarSeconds - 40
	local m = build(strip(), mine(nil, Action.Join), hall(nil, 0, true), e, NOW, nil, nil)
	local back = pressable(m, string.format(Words.PanelBackIn, "14:20"))
	expect(back ~= nil and not back.enabled and back.verb == nil, said(m, RowId.Line))
	expect(back ~= nil and back.role == PartRole.Primary, "BACK IN is not the line's PRIMARY, unavailable")
	expect(m.refreshAt == NOW + 1, "the bar's clock does not tick")
	local after = build(strip(), mine(nil, Action.Join), hall(nil, 0, true), e, e.barredUntil :: number, nil, nil)
	expect(pressable(after, Words.JoinLine) ~= nil, "no JOIN once the bar ends")
end)

test(
	"state 17: DJ ROLE LOCKED, UNLOCK and DJ PASS stacked, each price once on its button; no pass when not offered",
	function()
		local e = extra()
		e.locked = true
		local s = strip()
		s.canSkip = true
		local m = build(s, mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, nil, UNLOCK)
		expect(ids(m) == "Tag,Next,Line,SetActs", "state 17's rows: " .. ids(m))
		local tag = (row(m, RowId.Tag) :: MixLinePanel.Row).parts[1]
		expect(tag.text == Words.DjRoleLocked and tag.tier == Tier.Label, "the tag: " .. tag.text)
		expect(said(m, RowId.Line) == "UNLOCK [coin] 2500 | DJ PASS R$ 299", said(m, RowId.Line))
		expect((row(m, RowId.Line) :: MixLinePanel.Row).form == Form.Wide, "the spends are not stacked")
		local unlock = pressable(m, Words.Unlock)
		expect(unlock ~= nil and unlock.amount == UNLOCK.moon and unlock.robux == nil, "UNLOCK's MOON price")
		expect(unlock ~= nil and unlock.act == Act.AskUnlock and unlock.role == PartRole.Spend, "UNLOCK")
		local pass = pressable(m, "DJ PASS")
		expect(
			pass ~= nil and pass.act == Act.Pass and pass.role == PartRole.Robux and pass.robux == UNLOCK.robux,
			"DJ PASS"
		)
		local hidden = table.clone(UNLOCK)
		hidden.robux = nil
		local alone = build(strip(), mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, nil, hidden)
		expect(said(alone, RowId.Line) == "UNLOCK [coin] 2500", said(alone, RowId.Line))
	end
)

test(
	"state 18: UNLOCK FOR [coin] 2,500?, BALANCE [coin] TO [coin], CANCEL | CONFIRM (no price); no NEXT or set",
	function()
		local e = extra()
		e.locked = true
		local s = strip()
		s.canSkip = true
		local m = build(s, mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, Ask.Unlock, UNLOCK)
		expect(ids(m) == "Tag,Ask,Balance,Line", "state 18's rows: " .. ids(m))
		expect(said(m, RowId.Ask) == Words.UnlockFor .. " | [coin] 2500 | " .. Words.Question, said(m, RowId.Ask))
		local ask = (row(m, RowId.Ask) :: MixLinePanel.Row).parts
		expect(
			ask[3].attached == true and ask[2].kind == PartKind.Amount,
			"the question mark does not follow the Amount"
		)
		local balance = Words.BalanceLabel .. " | [coin] 3120 | " .. Words.BalanceTo .. " | [coin] 620"
		expect(said(m, RowId.Balance) == balance, said(m, RowId.Balance))
		expect(said(m, RowId.Line) == Words.Cancel .. " | " .. Words.Confirm, said(m, RowId.Line))
		expect((row(m, RowId.Line) :: MixLinePanel.Row).form == Form.Halves, "CANCEL and CONFIRM are not halves")
		local confirm = pressable(m, Words.Confirm)
		expect(confirm ~= nil and confirm.act == Act.Unlock and confirm.enabled, "CONFIRM")
		expect(confirm ~= nil and confirm.role == PartRole.SpendMain, "CONFIRM is not the solid brass")
		local cancel = pressable(m, Words.Cancel)
		expect(cancel ~= nil and cancel.role == PartRole.Cancel and cancel.act == Act.Cancel, "CANCEL")
		local unknown = table.clone(UNLOCK)
		unknown.now, unknown.after = nil, nil
		local noBalance = build(s, mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, Ask.Unlock, unknown)
		expect(row(noBalance, RowId.Balance) == nil, "a balance row with no balance")
	end
)

test("state 9: SKIP DJ asks first: START A SKIP VOTE? with VOTE YES and CANCEL, JOIN unavailable meanwhile", function()
	local s = strip()
	s.canSkip = true
	local m = build(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)
	local skip = pressable(m, Words.SkipDj)
	expect(skip ~= nil and skip.act == Act.AskSkip and skip.verb == nil and skip.role == PartRole.Danger, "SKIP DJ")
	local asked = build(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, Ask.Skip, nil)
	expect(said(asked, RowId.SetHead) == Words.SkipAsk, said(asked, RowId.SetHead))
	local head = (row(asked, RowId.SetHead) :: MixLinePanel.Row).parts[1]
	expect(head.tier == Tier.Item, "START A SKIP VOTE? is not at the item tier")
	expect(said(asked, RowId.SetActs) == Words.Cancel .. " | " .. Words.VoteYes, said(asked, RowId.SetActs))
	local yes = pressable(asked, Words.VoteYes)
	expect(yes ~= nil and yes.verb == Verb.VoteStart and yes.enabled and yes.role == PartRole.Danger, "VOTE YES")
	local cancel = pressable(asked, Words.Cancel)
	expect(cancel ~= nil and cancel.role == PartRole.Cancel, "CANCEL")
	local join = pressable(asked, Words.JoinLine)
	expect(join ~= nil and not join.enabled, "JOIN live while the skip asks")
	s.canSkip = false
	local lapsed = build(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, Ask.Skip, nil)
	expect(lapsed.ask == nil, "a skip confirm outlived the chance")
end)

test("state 14 and item 169.2: SKIP DJ IN 1:12 unavailable before the vote opens; else not drawn, no reason", function()
	local h = hall(nil, 0, true)
	h.skipRefusal, h.skipOpensAt = Refusal.TooEarly, NOW + 72
	local early = build(strip(), mine(nil, Action.Join), h, extra(), NOW, nil, nil)
	local skip = pressable(early, string.format(Words.SkipDjIn, "1:12"))
	expect(skip ~= nil and not skip.enabled and skip.role == PartRole.Danger, said(early, RowId.SetActs))
	expect(#(row(early, RowId.SetActs) :: MixLinePanel.Row).parts == 1, "a reason beside SKIP DJ")
	expect(early.refreshAt == NOW + 1, "the opening clock does not tick")
	for _, refusal in { Refusal.TooFew, Refusal.VoteSpent, Refusal.Handover } do
		h.skipRefusal, h.skipOpensAt = refusal, nil
		local m = build(strip(), mine(nil, Action.Join), h, extra(), NOW, nil, nil)
		expect(row(m, RowId.SetActs) == nil and row(m, RowId.SetHead) == nil, refusal .. ": " .. ids(m))
	end
	local dj = build(strip(), mine(LineState.OnDecks, Action.None), h, extra(), NOW, nil, nil)
	expect(#dj.rows == 0, "the DJ gets panel rows: the DJ uses the DJ panel")
end)

test("states 7 and 8: SKIP DJ? and its clock, YES and NO for a voter; the tally and VOTED once voted", function()
	local s = strip()
	s.voteText, s.voteEndsAt = string.format(Words.VoteTally, 2, 3), NOW + 24
	local voter = mine(nil, Action.Join)
	voter.canVote = true
	local m = build(s, voter, hall(nil, 0, true), extra(), NOW, nil, nil)
	expect(said(m, RowId.SetHead) == "SKIP DJ? | 0:24", said(m, RowId.SetHead))
	expect(said(m, RowId.SetActs) == "YES | NO", said(m, RowId.SetActs))
	local yes, no = pressable(m, Words.Yes), pressable(m, Words.No)
	expect(yes ~= nil and yes.verb == Verb.VoteYes and yes.role == PartRole.Danger, "YES")
	expect(no ~= nil and no.verb == Verb.VoteNo and no.role == PartRole.Secondary, "NO")
	local e = extra()
	e.voted = true
	local voted = build(s, mine(nil, Action.Join), hall(nil, 0, true), e, NOW, nil, nil)
	expect(said(voted, RowId.SetActs) == "YES 2 OF 3 NEEDED | VOTED", said(voted, RowId.SetActs))
	local tally = row(voted, RowId.SetActs) :: MixLinePanel.Row
	expect(tally.form == Form.Tally and tally.parts[2].tier == Tier.Hint, "the tally's form and VOTED's tier")
	local over = build(s, voter, hall(nil, 0, true), extra(), NOW + 24, nil, nil)
	expect(pressable(over, Words.Yes) == nil, "the vote outlives its clock")
end)

test("states 10a and 10b: the result word alone as the set block's title, refreshing at its end", function()
	for _, word in { Words.DjSkipped, Words.VoteFailed } do
		local s = strip()
		s.result, s.resultEndsAt = word, NOW + VoteCfg.ResultSeconds
		s.canSkip = true
		local m = build(s, mine(nil, Action.Join), hall("JOON", 3, true), extra(), NOW, nil, nil)
		expect(ids(m) == "Tag,Next,Line,SetHead", "the result's rows: " .. ids(m))
		local head = (row(m, RowId.SetHead) :: MixLinePanel.Row).parts
		expect(#head == 1 and head[1].text == word and head[1].tier == Tier.Item, said(m, RowId.SetHead))
		expect(m.refreshAt == NOW + VoteCfg.ResultSeconds, "the result's end refreshes nothing")
	end
end)

test("state 20: the B2B invite in the set block, its clock, DECLINE and ACCEPT, the host unnamed", function()
	local m = mine(LineState.Waiting, Action.Leave)
	m.invite, m.inviteEndsAt = "MINA", NOW + 14
	local s = strip()
	s.canSkip = true
	local e = extra()
	e.place = 3
	local model20 = build(s, m, hall("JOON", 3, true), e, NOW, nil, nil)
	expect(ids(model20) == "Tag,Next,Place,Line,SetHead,SetActs", "state 20's rows: " .. ids(model20))
	expect(said(model20, RowId.SetHead) == "B2B INVITE | 0:14", said(model20, RowId.SetHead))
	expect(said(model20, RowId.SetActs) == "DECLINE | ACCEPT", said(model20, RowId.SetActs))
	expect(not anyText(model20, "MINA"), "the invite names the DJ")
	local accept = pressable(model20, Words.Accept)
	expect(accept ~= nil and accept.verb == Verb.Accept and accept.role == PartRole.Secondary, "ACCEPT")
	local gone = build(s, m, hall("JOON", 3, true), e, NOW + 14, nil, nil)
	expect(said(gone, RowId.SetActs) == Words.SkipDj, "SKIP DJ is not back once the invite ends")
end)

test("states 12, 13 and 16: CALL MISSED, LEFT THE DJ LINE and COULDN'T JOIN take the tag at the label tier", function()
	expect(Words.Missed == "CALL MISSED", "the miss's notice: " .. Words.Missed)
	for _, word in { Words.Missed, Words.LeftLine } do
		local m = mine(nil, Action.Join)
		m.notice = word
		local built = build(strip(), m, hall("JOON", 0, true), extra(), NOW, nil, nil)
		local tag = (row(built, RowId.Tag) :: MixLinePanel.Row).parts[1]
		expect(tag.text == word and tag.tier == Tier.Label, "the notice's tag: " .. tag.text .. " " .. tag.tier)
	end
	local refused = MixLinePanel.model({
		strip = strip(),
		mine = mine(nil, Action.Join),
		hall = hall("JOON", 0, true),
		extra = extra(),
		now = NOW,
		ask = nil,
		unlock = nil,
		loading = false,
		refused = true,
	})
	expect(said(refused, RowId.Tag) == Words.CouldntJoin, said(refused, RowId.Tag))
	expect(pressable(refused, Words.JoinLine) ~= nil, "JOIN is not back at rest")
	local called = mine(LineState.CalledUp, Action.Take)
	called.calledEndsAt = NOW + 10
	local m = build(strip(), called, hall("ME", 0, true), extra(), NOW, nil, nil)
	expect(not anyText(m, "MISS"), "a consequence hint under the call-up")
end)

test(
	"a paused line: LINE PAUSED takes the tag as the line's state, notices win, JOIN and LEAVE stay pressable",
	function()
		local paused = MixLineView.stripOf(function(name: string): unknown
			return if name == MixLineNames.Strip.Closed then true else nil
		end)
		expect(paused.closed == true, "the strip does not read the line's Closed attribute")
		for _, onDecks in { false, true } do
			local stranger = build(paused, mine(nil, Action.Join), hall("JOON", 2, onDecks), extra(), NOW, nil, nil)
			local tag = (row(stranger, RowId.Tag) :: MixLinePanel.Row).parts[1]
			expect(
				tag.text == Words.LinePaused and tag.tier == Tier.Hint,
				"the paused tag: " .. tag.text .. " " .. tag.tier
			)
			local join = pressable(stranger, Words.JoinLine)
			expect(
				join ~= nil and join.enabled and join.verb == Verb.JoinLine,
				"JOIN is not pressable in a paused line"
			)
			expect(
				ids(stranger)
					== ids(build(strip(), mine(nil, Action.Join), hall("JOON", 2, onDecks), extra(), NOW, nil, nil)),
				"the pause changed the rows"
			)
		end
		local e = extra()
		e.place = 1
		local waiting = build(paused, mine(LineState.Waiting, Action.Leave), hall("ME", 0, true), e, NOW, nil, nil)
		expect(said(waiting, RowId.Tag) == Words.LinePaused, said(waiting, RowId.Tag))
		local leave = pressable(waiting, Words.LeaveLine)
		expect(leave ~= nil and leave.enabled, "LEAVE is not pressable in a paused line")
		local told = mine(nil, Action.Join)
		told.notice = Words.LeftLine
		expect(
			said(build(paused, told, hall(nil, 0, true), extra(), NOW, nil, nil), RowId.Tag) == Words.LeftLine,
			"a notice lost the tag"
		)
		local locked = extra()
		locked.locked = true
		expect(
			said(build(paused, mine(nil, Action.Join), hall(nil, 0, true), locked, NOW, nil, nil), RowId.Tag)
				== Words.DjRoleLocked,
			"DJ ROLE LOCKED lost the tag"
		)
	end
)

test("state 21: LOADING before the line's attributes, JOIN unavailable, an empty tag, no set block", function()
	local s = strip()
	s.canSkip = true
	local m = MixLinePanel.model({
		strip = s,
		mine = mine(nil, Action.Join),
		hall = hall(nil, 0, true),
		extra = extra(),
		now = NOW,
		ask = nil,
		unlock = nil,
		loading = true,
		refused = false,
	})
	expect(ids(m) == "Tag,Loading,Line", "state 21's rows: " .. ids(m))
	expect(said(m, RowId.Tag) == "", said(m, RowId.Tag))
	expect(said(m, RowId.Loading) == Words.Loading, said(m, RowId.Loading))
	local join = pressable(m, Words.JoinLine)
	expect(join ~= nil and not join.enabled and join.role == PartRole.Primary, "JOIN live while loading")
end)

test("no hint or reason lines in any state (item 165.9)", function()
	local banned = { "MISS IT", "MISS AGAIN", "OPENS IN", "TOO FEW", "ONE VOTE", "DURING A HANDOVER", "LOSE" }
	local h = hall("JOON", 3, true)
	for _, refusal in { Refusal.TooEarly, Refusal.TooFew, Refusal.VoteSpent, Refusal.Handover } do
		h.skipRefusal, h.skipOpensAt = refusal, NOW + 30
		local e = extra()
		e.place = 3
		local asks: { { ask: string? } } = { { ask = Ask.Leave }, { ask = nil } }
		for _, asked in asks do
			local m = build(strip(), mine(LineState.Waiting, Action.Leave), h, e, NOW, asked.ask, nil)
			for _, needle in banned do
				expect(not anyText(m, needle), refusal .. ": " .. needle)
			end
		end
	end
end)

test("the gamepad's default focus: STAY, CANCEL, NO, DECLINE, TAKE THE DECKS, UNLOCK, else the line action", function()
	local function focused(m: MixLinePanel.Model): string
		local i, j = MixLinePanel.focus(m)
		if i == nil or j == nil then
			return "<none>"
		end
		return m.rows[i].parts[j].text
	end
	local e = extra()
	e.place = 3
	local s = strip()
	s.canSkip = true
	local waiting = mine(LineState.Waiting, Action.Leave)
	expect(focused(build(s, waiting, hall("JOON", 3, true), e, NOW, Ask.Leave, nil)) == Words.Stay, "state 5")
	expect(
		focused(build(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, Ask.Skip, nil)) == Words.Cancel,
		"9"
	)
	local vote = strip()
	vote.voteText, vote.voteEndsAt = string.format(Words.VoteTally, 2, 3), NOW + 24
	local voter = mine(LineState.Waiting, Action.Leave)
	voter.canVote = true
	expect(focused(build(vote, voter, hall("JOON", 3, true), e, NOW, nil, nil)) == Words.No, "state 7")
	local invited = mine(LineState.Waiting, Action.Leave)
	invited.invite, invited.inviteEndsAt = "MINA", NOW + 14
	expect(focused(build(s, invited, hall("JOON", 3, true), e, NOW, nil, nil)) == Words.Decline, "state 20")
	local locked = extra()
	locked.locked = true
	expect(
		focused(build(s, mine(nil, Action.Join), hall("JOON", 0, true), locked, NOW, nil, UNLOCK)) == Words.Unlock,
		"17"
	)
	expect(focused(build(s, waiting, hall("JOON", 3, true), e, NOW, nil, nil)) == Words.LeaveLine, "state 4")
	expect(focused(build(s, mine(nil, Action.Join), hall(nil, 0, true), extra(), NOW, nil, nil)) == Words.JoinLine, "2")
	local loading = MixLinePanel.model({
		strip = s,
		mine = mine(nil, Action.Join),
		hall = hall(nil, 0, true),
		extra = extra(),
		now = NOW,
		ask = nil,
		unlock = nil,
		loading = true,
		refused = false,
	})
	expect(focused(loading) == "<none>", "focus while loading")
end)

test(
	"the unlock's balance: now and after the price from the published balance; short when it doesn't cover it",
	function()
		local price = 2500
		local b = MixLinePanel.balance(3120, price)
		expect(b.now == 3120 and b.after == 620 and not b.short, "3,120 less 2,500: " .. tostring(b.after))
		local exact = MixLinePanel.balance(price, price)
		expect(exact.after == 0 and not exact.short, "the exact price is short")
		local low = MixLinePanel.balance(1000, price)
		expect(low.short and low.after == nil, "a balance under the price reads an after or is not short")
		local unknown = MixLinePanel.balance(nil, price)
		expect(unknown.now == nil and unknown.after == nil and not unknown.short, "no balance yet")
		local e = extra()
		e.locked = true
		local short = table.clone(UNLOCK)
		short.short, short.after = true, nil
		local m = build(strip(), mine(nil, Action.Join), hall("JOON", 0, true), e, NOW, Ask.Unlock, short)
		local confirm = pressable(m, Words.Confirm)
		expect(confirm ~= nil and not confirm.enabled, "CONFIRM pressable on a balance short of the price")
		expect(row(m, RowId.Balance) == nil, "a balance row with no after")
	end
)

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
