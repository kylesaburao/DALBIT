--!strict
-- MixLinePanel: the DJ LINE panel's content (brief 61 item 159), as plain data: what the server adds to the line's published view
-- for it, how a client reads that back, and the panel's rows. No look: the rows say what shows and what a press sends, and the
-- panel's client draws them from its boards. Pure Luau, no Roblox API; requires MixLineData, MixLineDisc, MixLineNames, MixLineRules,
-- MixLineView (the strip and mine a client reads, the clock, the part names) and MixNames. Time and names are passed in; nothing is
-- kept.
-- The server's side (MixLine publishes these with the strip and mine; MixLinePublish writes them as the attributes
-- MixLineNames.PanelHall and PanelMine name):
--   MixLinePanel.hall(line, nameOf) -> Hall   who's next: the first player waiting who is not the DJ or guest, and how many more
--   MixLinePanel.extra(line, id, now, result) -> Extra   the player's bar end while it runs, and their own last turn's result
--       (result: its Outcome name as word, until endsAt; nil when none shows)
-- The client's side (get(name) is the attribute's value, any type; a value of the wrong type counts as absent):
--   MixLinePanel.hallOf(get) -> Hall, MixLinePanel.extraOf(get) -> Extra, MixLinePanel.markOf(get) -> number? (MarkAt, for
--       MixLineDisc.pending)
--   MixLinePanel.model(strip, mine, hall, extra, now) -> Model   the panel's rows in order, only those with something to say:
--       Next (NEXT JOON +2: nothing names the DJ), Line (YOU ARE 3RD with LEAVE DJ LINE; YOU'RE UP, TAKE THE DECKS with its clock;
--       JOIN DJ LINE; or, while barred, DJ LINE BACK IN 14:20 disabled), Vote (a running vote: SKIP DJ? YES NO and its clock for a
--       voter who has not voted, else its tally and clock), Skip (SKIP DJ while a vote may start and none runs or shows its result),
--       Result (DJ SKIPPED or VOTE FAILED while it shows), Invite (B2B WITH <HOST>, ACCEPT, DECLINE and its clock), Notice (the
--       player's notice: MISSED, BACK OF DJ LINE; LEFT THE DJ LINE; UNLOCK). A player on the decks gets no rows (they use the DJ
--       panel). Each part is Text (dim or not) or Button (the MixNames.Verb a press sends, a PartRole; enabled false: shown, not
--       pressable, no verb). refreshAt is the server time the words next change (a clock's next second or an end), nil when none.
-- Types: Hall, Extra, Published, Part, Row, Model. Names: RowId; PartKind and PartRole are MixLineView's.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLinePanel. Tested by tests/mix_line_panel.luau and the server's
-- tests/mix_line_panel_server.luau.
local MixLineData = require("./MixLineData")
local MixLineDisc = require("./MixLineDisc")
local MixLineNames = require("./MixLineNames")
local MixLineRules = require("./MixLineRules")
local MixLineView = require("./MixLineView")
local MixNames = require("./MixNames")

export type Hall = { nextName: string?, nextMore: number }
export type Extra = { barredUntil: number?, turnResult: string?, turnResultEndsAt: number? }
-- what MixLine hands its publisher beside the strip and mine: the hall's part, each viewed player's part, and every player's mark
export type Published = { hall: Hall, mine: { [number]: Extra }, marks: { [number]: number } }
export type Part = { kind: string, text: string, dim: boolean, verb: string?, role: string?, enabled: boolean }
export type Row = { id: string, parts: { Part } }
export type Model = { rows: { Row }, refreshAt: number? }
type Line = MixLineData.Line

local Words, Verb, LineState = MixNames.Words, MixNames.Verb, MixNames.LineState
local PartKind, PartRole = MixLineView.PartKind, MixLineView.PartRole
local RowId = table.freeze({
	Next = "Next",
	Line = "Line",
	Vote = "Vote",
	Skip = "Skip",
	Result = "Result",
	Invite = "Invite",
	Notice = "Notice",
})
local Format = table.freeze({ Question = "%s?" })

local MixLinePanel = {}
MixLinePanel.RowId = RowId
MixLinePanel.PartKind = PartKind
MixLinePanel.PartRole = PartRole

function MixLinePanel.hall(line: Line, nameOf: (number) -> string): Hall
	local first: number? = nil
	local more = 0
	for _, id in line.queue do
		if not MixLineData.isPair(line, id) then
			if first == nil then
				first = id
			else
				more += 1
			end
		end
	end
	return { nextName = if first ~= nil then nameOf(first) else nil, nextMore = more }
end

function MixLinePanel.extra(line: Line, id: number, now: number, result: MixLineView.Result?): Extra
	local extra: Extra = { barredUntil = nil, turnResult = nil, turnResultEndsAt = nil }
	if MixLineRules.isBarred(line, id, now) then
		extra.barredUntil = line.bars[id]
	end
	if result ~= nil and now < result.endsAt then
		extra.turnResult, extra.turnResultEndsAt = result.word, result.endsAt
	end
	return extra
end

local function str(get: (string) -> unknown, name: string): string?
	local value = get(name)
	return if type(value) == "string" then value else nil
end

local function num(get: (string) -> unknown, name: string): number?
	local value = get(name)
	return if type(value) == "number" then value else nil
end

function MixLinePanel.hallOf(get: (string) -> unknown): Hall
	local H = MixLineNames.PanelHall
	return { nextName = str(get, H.NextName), nextMore = num(get, H.NextMore) or 0 }
end

function MixLinePanel.extraOf(get: (string) -> unknown): Extra
	local M = MixLineNames.PanelMine
	return {
		barredUntil = num(get, M.BarredUntil),
		turnResult = str(get, M.TurnResult),
		turnResultEndsAt = num(get, M.TurnResultEndsAt),
	}
end

function MixLinePanel.markOf(get: (string) -> unknown): number?
	return num(get, MixLineNames.PanelMine.MarkAt)
end

-- one row being built: its parts and the times its words next change
type Draft = { parts: { Part }, changes: { number } }

local function text(words: string, dim: boolean): Part
	return { kind = PartKind.Text, text = words, dim = dim, verb = nil, role = nil, enabled = true }
end

local function button(words: string, verb: string?, role: string): Part
	return { kind = PartKind.Button, text = words, dim = false, verb = verb, role = role, enabled = verb ~= nil }
end

-- the server time a clock to `endsAt` next shows other words: the next whole second left, or the end
local function nextChange(endsAt: number, now: number): number
	return endsAt - (math.ceil(endsAt - now) - 1)
end

local function addClock(d: Draft, endsAt: number, now: number)
	table.insert(d.changes, nextChange(endsAt, now))
	table.insert(d.parts, text(MixLineView.clock(endsAt - now), true))
end

local function nextRow(hall: Hall): Draft?
	local name = hall.nextName
	if name == nil then
		return nil
	end
	local words = if hall.nextMore > 0
		then string.format(Words.PanelNextMore, name, hall.nextMore)
		else string.format(Words.PanelNext, name)
	return { parts = { text(words, false) }, changes = {} }
end

local function lineRow(mine: MixLineView.Mine, extra: Extra, now: number): Draft?
	local d: Draft = { parts = {}, changes = {} }
	local barredUntil = extra.barredUntil
	if mine.state == LineState.Waiting then
		if mine.place ~= nil then
			table.insert(d.parts, text(mine.place, false))
		end
		table.insert(d.parts, button(Words.LeaveLine, Verb.LeaveLine, PartRole.Danger))
	elseif mine.state == LineState.CalledUp then
		table.insert(d.parts, button(Words.CalledUp, Verb.TakeDecks, PartRole.Primary))
		local endsAt = mine.calledEndsAt
		if endsAt ~= nil and now < endsAt then
			addClock(d, endsAt, now)
		end
	elseif mine.state ~= nil then
		return nil
	elseif barredUntil ~= nil and now < barredUntil then
		local clock = MixLineView.clock(barredUntil - now)
		table.insert(d.parts, button(string.format(Words.BackIn, clock), nil, PartRole.Secondary))
		table.insert(d.changes, nextChange(barredUntil, now))
	else
		table.insert(d.parts, button(Words.JoinLine, Verb.JoinLine, PartRole.Primary))
	end
	return d
end

local function voteRow(strip: MixLineView.Strip, mine: MixLineView.Mine, now: number): Draft?
	local tally, endsAt = strip.voteText, strip.voteEndsAt
	if tally == nil or endsAt == nil or now >= endsAt then
		return nil
	end
	local d: Draft = { parts = {}, changes = {} }
	if mine.canVote then
		table.insert(d.parts, text(string.format(Format.Question, Words.SkipDj), false))
		table.insert(d.parts, button(Words.Yes, Verb.VoteYes, PartRole.Danger))
		table.insert(d.parts, button(Words.No, Verb.VoteNo, PartRole.Secondary))
	else
		table.insert(d.parts, text(tally, false))
	end
	addClock(d, endsAt, now)
	return d
end

local function resultRow(strip: MixLineView.Strip, now: number): Draft?
	local word, endsAt = strip.result, strip.resultEndsAt
	if word == nil or endsAt == nil or now >= endsAt then
		return nil
	end
	return { parts = { text(word, false) }, changes = { endsAt } }
end

local function inviteRow(mine: MixLineView.Mine, now: number): Draft?
	local host, endsAt = mine.invite, mine.inviteEndsAt
	if host == nil or endsAt == nil or now >= endsAt then
		return nil
	end
	local d: Draft = { parts = {}, changes = {} }
	table.insert(d.parts, text(string.format(Words.B2bWith, host), false))
	table.insert(d.parts, button(Words.Accept, Verb.Accept, PartRole.Primary))
	table.insert(d.parts, button(Words.Decline, Verb.Decline, PartRole.Secondary))
	addClock(d, endsAt, now)
	return d
end

function MixLinePanel.model(
	strip: MixLineView.Strip,
	mine: MixLineView.Mine,
	hall: Hall,
	extra: Extra,
	now: number
): Model
	local model: Model = { rows = {}, refreshAt = nil }
	if MixLineDisc.onDecks(mine.state) then
		return model
	end
	local vote = voteRow(strip, mine, now)
	local result = resultRow(strip, now)
	local skip: Draft? = nil
	if strip.canSkip and vote == nil and result == nil then
		skip = { parts = { button(Words.SkipDj, Verb.VoteStart, PartRole.Danger) }, changes = {} }
	end
	local notice: Draft? = if mine.notice ~= nil then { parts = { text(mine.notice, false) }, changes = {} } else nil
	local drafts: { { id: string, draft: Draft? } } = {
		{ id = RowId.Next, draft = nextRow(hall) },
		{ id = RowId.Line, draft = lineRow(mine, extra, now) },
		{ id = RowId.Vote, draft = vote },
		{ id = RowId.Skip, draft = skip },
		{ id = RowId.Result, draft = result },
		{ id = RowId.Invite, draft = inviteRow(mine, now) },
		{ id = RowId.Notice, draft = notice },
	}
	for _, entry in drafts do
		local d = entry.draft
		if d ~= nil then
			table.insert(model.rows, { id = entry.id, parts = d.parts })
			for _, change in d.changes do
				if model.refreshAt == nil or change < model.refreshAt then
					model.refreshAt = change
				end
			end
		end
	end
	return model
end

return table.freeze(MixLinePanel)
