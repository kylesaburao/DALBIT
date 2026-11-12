--!strict
-- Offline test of the DJ LINE panel's content model (DalbitMix/MixLinePanel.luau, brief 61 item 159): who's next (never the DJ),
-- the player's place, JOIN or LEAVE DJ LINE, the barred line, SKIP DJ, a running vote's YES and NO with its clock, the B2B
-- invite, the vote's result and the notices, from what the server publishes. Each test names the failure it catches; every time
-- is read from MixConfig and every word from MixNames.Words. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_panel.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixLineNames = require("../MixLineNames")
local MixLinePanel = require("../MixLinePanel")
local MixLineRules = require("../MixLineRules")
local MixLineView = require("../MixLineView")
local MixNames = require("../MixNames")

local Words, Verb, LineState = MixNames.Words, MixNames.Verb, MixNames.LineState
local Action = MixLineNames.Action
local RowId, PartKind = MixLinePanel.RowId, MixLinePanel.PartKind
local VoteCfg, LineCfg = MixConfig.Vote, MixConfig.Line
local NOW = 1000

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

local function strip(): MixLineView.Strip
	local s: MixLineView.Strip = MixLineView.stripOf(function(_name: string): unknown
		return nil
	end)
	return s
end
local function mine(state: string?, action: string): MixLineView.Mine
	local m = MixLineView.mineOf(function(_name: string): unknown
		return nil
	end)
	m.state, m.action = state, action
	return m
end
local function hall(nextName: string?, nextMore: number): MixLinePanel.Hall
	return { nextName = nextName, nextMore = nextMore }
end
local function extra(): MixLinePanel.Extra
	return { barredUntil = nil, turnResult = nil, turnResultEndsAt = nil }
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
local function button(r: MixLinePanel.Row?, verb: string): MixLinePanel.Part?
	if r == nil then
		return nil
	end
	for _, part in r.parts do
		if part.kind == PartKind.Button and part.verb == verb then
			return part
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
	expect(MixLinePanel.hall(line, nameOf).nextName == nil, "an empty line names someone")
	MixLineRules.invite(line, 1, 2, 1, true)
	MixLineRules.accept(line, 2, 2)
	MixLineRules.join(line, 2, 3) -- a guest keeps their own place in the line
	MixLineRules.join(line, 3, 4)
	MixLineRules.join(line, 4, 5)
	local h = MixLinePanel.hall(line, nameOf)
	expect(h.nextName == "SORA" and h.nextMore == 1, "next: " .. tostring(h.nextName) .. " +" .. h.nextMore)
	local model = MixLinePanel.model(strip(), mine(nil, Action.Join), h, extra(), NOW)
	expect(
		words(row(model, RowId.Next)) == string.format(Words.PanelNextMore, "SORA", 1),
		words(row(model, RowId.Next))
	)
	expect(not anyText(model, "MINA"), "the panel names the DJ")
	local one = MixLinePanel.model(strip(), mine(nil, Action.Join), hall("SORA", 0), extra(), NOW)
	expect(words(row(one, RowId.Next)) == string.format(Words.PanelNext, "SORA"), words(row(one, RowId.Next)))
	expect(row(MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0), extra(), NOW), RowId.Next) == nil)
end)

test("JOIN DJ LINE for a stranger; a waiting player sees their place and LEAVE DJ LINE", function()
	local model = MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0), extra(), NOW)
	local join = button(row(model, RowId.Line), Verb.JoinLine)
	expect(
		join ~= nil and join.text == Words.JoinLine and join.enabled,
		"no JOIN DJ LINE: " .. words(row(model, RowId.Line))
	)
	local waiting = mine(LineState.Waiting, Action.Leave)
	waiting.place = "YOU ARE 3RD"
	model = MixLinePanel.model(strip(), waiting, hall("JOON", 1), extra(), NOW)
	local r = row(model, RowId.Line)
	expect(words(r) == "YOU ARE 3RD | " .. Words.LeaveLine, words(r))
	expect(button(r, Verb.LeaveLine) ~= nil, "LEAVE DJ LINE sends no LeaveLine")
	expect(button(r, Verb.JoinLine) == nil, "a waiting player offered JOIN")
end)

test("the call-up: YOU'RE UP, TAKE THE DECKS with its clock, refreshing on the second", function()
	local called = mine(LineState.CalledUp, Action.Take)
	called.calledEndsAt = NOW + LineCfg.CallUpSeconds - 0.5
	local model = MixLinePanel.model(strip(), called, hall(nil, 0), extra(), NOW)
	local r = row(model, RowId.Line)
	expect(button(r, Verb.TakeDecks) ~= nil, "no TAKE THE DECKS: " .. words(r))
	expect(words(r) == Words.CalledUp .. " | " .. MixLineView.clock(LineCfg.CallUpSeconds - 0.5), words(r))
	expect(model.refreshAt == NOW + 0.5, "refreshAt " .. tostring(model.refreshAt))
end)

test("barred: a disabled DJ LINE BACK IN mm:ss in place of JOIN, gone when the bar ends", function()
	local e = extra()
	e.barredUntil = NOW + VoteCfg.BarSeconds - 40
	local model = MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0), e, NOW)
	local r = row(model, RowId.Line)
	expect(r ~= nil and #r.parts == 1, words(r))
	local part = (r :: MixLinePanel.Row).parts[1]
	expect(not part.enabled and part.verb == nil, "the barred line can be pressed")
	expect(part.text == string.format(Words.BackIn, MixLineView.clock(VoteCfg.BarSeconds - 40)), part.text)
	expect(part.text == "DJ LINE BACK IN 14:20", part.text)
	expect(model.refreshAt == NOW + 1, "the bar's clock does not tick")
	local after = MixLinePanel.model(strip(), mine(nil, Action.Join), hall(nil, 0), e, e.barredUntil :: number)
	expect(button(row(after, RowId.Line), Verb.JoinLine) ~= nil, "no JOIN once the bar ends")
end)

test("SKIP DJ when a vote may start; none while a vote runs or for a player on the decks", function()
	local s = strip()
	s.canSkip = true
	local model = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0), extra(), NOW)
	local skip = button(row(model, RowId.Skip), Verb.VoteStart)
	expect(skip ~= nil and skip.text == Words.SkipDj, "no SKIP DJ")
	local dj = MixLinePanel.model(s, mine(LineState.OnDecks, Action.None), hall(nil, 0), extra(), NOW)
	expect(#dj.rows == 0, "the DJ gets panel rows: the DJ uses the DJ panel")
	s.voteText, s.voteEndsAt = string.format(Words.VoteTally, 1, 3), NOW + VoteCfg.Seconds
	expect(row(MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0), extra(), NOW), RowId.Skip) == nil)
end)

test("a running vote: SKIP DJ? YES NO and its clock for a voter, the tally and clock after voting", function()
	local s = strip()
	s.voteText, s.voteEndsAt = string.format(Words.VoteTally, 2, 3), NOW + 24
	local voter = mine(nil, Action.Join)
	voter.canVote = true
	local r = row(MixLinePanel.model(s, voter, hall(nil, 0), extra(), NOW), RowId.Vote)
	expect(button(r, Verb.VoteYes) ~= nil and button(r, Verb.VoteNo) ~= nil, "no YES and NO: " .. words(r))
	expect(words(r) == Words.SkipDj .. "? | " .. Words.Yes .. " | " .. Words.No .. " | 0:24", words(r))
	local voted = row(MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0), extra(), NOW), RowId.Vote)
	expect(words(voted) == "YES 2 OF 3 NEEDED | 0:24", words(voted))
	local over = MixLinePanel.model(s, voter, hall(nil, 0), extra(), NOW + 24)
	expect(row(over, RowId.Vote) == nil, "the vote outlives its clock")
end)

test("the vote's result shows as a panel line until it ends", function()
	local s = strip()
	s.result, s.resultEndsAt = Words.DjSkipped, NOW + VoteCfg.ResultSeconds
	local model = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0), extra(), NOW)
	expect(words(row(model, RowId.Result)) == Words.DjSkipped, words(row(model, RowId.Result)))
	expect(model.refreshAt == NOW + VoteCfg.ResultSeconds, "the result's end refreshes nothing")
	s.canSkip = true
	expect(row(model, RowId.Skip) == nil, "SKIP DJ beside the result")
	local later = MixLinePanel.model(s, mine(nil, Action.Join), hall(nil, 0), extra(), NOW + VoteCfg.ResultSeconds)
	expect(row(later, RowId.Result) == nil, "the result outlives its time")
end)

test("the B2B invite: B2B WITH <HOST>, ACCEPT, DECLINE and its clock", function()
	local m = mine(nil, Action.Join)
	m.invite, m.inviteEndsAt = "MINA", NOW + MixConfig.B2b.InviteSeconds
	local r = row(MixLinePanel.model(strip(), m, hall(nil, 0), extra(), NOW), RowId.Invite)
	expect(button(r, Verb.Accept) ~= nil and button(r, Verb.Decline) ~= nil, words(r))
	expect(string.find(words(r), string.format(Words.B2bWith, "MINA"), 1, true) == 1, words(r))
	local gone = MixLinePanel.model(strip(), m, hall(nil, 0), extra(), NOW + MixConfig.B2b.InviteSeconds)
	expect(row(gone, RowId.Invite) == nil, "an expired invite shows")
end)

test("the notices are panel lines: MISSED, BACK OF DJ LINE and LEFT THE DJ LINE", function()
	for _, word in { Words.Missed, Words.LeftLine } do
		local m = mine(nil, Action.Join)
		m.notice = word
		local model = MixLinePanel.model(strip(), m, hall(nil, 0), extra(), NOW)
		expect(words(row(model, RowId.Notice)) == word, words(row(model, RowId.Notice)))
	end
	expect(Words.Missed == "MISSED, BACK OF DJ LINE", Words.Missed)
end)

test("the client reads the panel's attributes by MixLineNames' names; a wrong type reads as absent", function()
	local hallValues: { [string]: unknown } = {
		[MixLineNames.PanelHall.NextName] = "JOON",
		[MixLineNames.PanelHall.NextMore] = 2,
	}
	local h = MixLinePanel.hallOf(function(name: string): unknown
		return hallValues[name]
	end)
	expect(h.nextName == "JOON" and h.nextMore == 2, "hallOf")
	local mineValues: { [string]: unknown } = {
		[MixLineNames.PanelMine.BarredUntil] = NOW + 5,
		[MixLineNames.PanelMine.TurnResult] = MixLineNames.Outcome.Forfeit,
		[MixLineNames.PanelMine.TurnResultEndsAt] = "soon",
		[MixLineNames.PanelMine.MarkAt] = NOW,
	}
	local e = MixLinePanel.extraOf(function(name: string): unknown
		return mineValues[name]
	end)
	expect(e.barredUntil == NOW + 5 and e.turnResult == MixLineNames.Outcome.Forfeit, "extraOf")
	expect(MixLinePanel.markOf(function(name: string): unknown
		return mineValues[name]
	end) == NOW, "markOf")
	expect(e.turnResultEndsAt == nil, "a string read as a time")
	local empty = MixLinePanel.hallOf(function(_name: string): unknown
		return nil
	end)
	expect(empty.nextName == nil and empty.nextMore == 0, "an empty hall")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
