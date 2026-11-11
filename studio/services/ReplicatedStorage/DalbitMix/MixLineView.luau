--!strict
-- MixLineView: what the line shows, as plain data from a Line (docs/detail-notes/61/dj-workflow.md sections 1 and 2): the hall's
-- strip (ON THE DECKS MINA, NEXT JOON +2, SKIP DJ, the vote's tally, the result) and each player's own view (their place, what
-- the console prompt does for them, their call-up, the vote they may cast, the B2B invite they hold). Pure Luau, no Roblox API;
-- requires MixConfig, MixLineNames, MixLineRules and MixNames. Time and names are passed in; nothing is kept.
--   MixLineView.strip(line, now, nameOf, result) -> Strip
--   MixLineView.mine(line, id, now, nameOf) -> Mine
--   MixLineView.actionOf(line, id) -> a MixLineNames.Action name: Join for a stranger, Leave for a waiting player, Take for a
--       called-up one, None for anyone on the decks
--   MixLineView.actionWord(action) -> the prompt's words (MixNames.Words), "" for None
-- What a client draws from the published attributes (all pure; a client reads the attributes and passes them in):
--   MixLineView.stripOf(get) -> Strip    get(name) is the value of the HallMixLine attribute MixLineNames.Strip names (any type; a
--       value of the wrong type counts as absent)
--   MixLineView.mineOf(get) -> Mine      get(name) is the local Player's attribute MixLineNames.Mine names; no Action attribute
--       reads as Join (a stranger), an empty one as None
--   MixLineView.playedKeys(played) -> { string }   the track keys of a Strip's played text, in order
--   MixLineView.clock(secondsLeft) -> "0:24"   whole seconds, rounded up
--   MixLineView.model(strip, mine, now, inHall) -> Model   the rows to draw: Strip (the hall's one row while a player DJs or a result
--       shows, only while inHall; while inHall and any other row shows it keeps its place as one Spacer part, so a skip or the
--       decks emptying moves no card), Line (the waiting place with LEAVE DJ LINE, or the call-up with TAKE THE DECKS), Invite (B2B WITH
--       <NAME> with ACCEPT and DECLINE), Set (the finished turn's GREAT SET, GOOD SET or SET DONE, with REJOIN LINE for a player not in the line), Notice (a refusal's words). Each part is Text (dim or not) or Button (a MixNames.Verb the
--       press sends, a PartRole) or Spacer (no words: the row only keeps its height). refreshAt is the server time the words next
--       change (a clock's next second or an expiry), nil when they never do on their own.
--   MixLineView.rowLook(row, sizes) -> RowLook   how a row is drawn, from Kit.Display's sizes passed in (ChipHeight, RowGap): a row
--       with words is a glass plate (plate, its own fill, stroke); a row of Spacer parts draws nothing (no plate, background
--       transparency 1, no stroke); every row is `height` tall, its parts' line (ChipHeight) with RowGap above and below.
-- Types: Strip, Mine, Result, Part, Row, Model, Sizes, RowLook. Names: RowId, PartKind, PartRole.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineView. Tested through the server's tests/mix_line.luau and tests/mix_line_hud.luau.
local MixConfig = require("./MixConfig")
local MixLineNames = require("./MixLineNames")
local MixLineRules = require("./MixLineRules")
local MixNames = require("./MixNames")

export type Result = { word: string, endsAt: number }
export type Strip = {
	onDecks: string?, -- ON THE DECKS MINA
	next: string?, -- NEXT JOON +2
	canSkip: boolean, -- a vote may start now (SKIP DJ)
	voteText: string?, -- YES 2 OF 4 NEEDED, while a vote runs
	voteEndsAt: number?,
	result: string?, -- DJ SKIPPED or VOTE FAILED, until resultEndsAt
	resultEndsAt: number?,
	played: string?, -- the track keys on air this turn, joined by MixLineNames.Encoding.PlayedSeparator
}
export type Mine = {
	state: string?, -- a MixNames.LineState name, nil for a stranger
	place: string?, -- YOU ARE 3RD
	action: string, -- a MixLineNames.Action name
	calledEndsAt: number?,
	canVote: boolean, -- a vote runs, the player is a voter and has not voted
	invite: string?, -- the host's name, while a B2B invite is pending for the player
	inviteEndsAt: number?,
	notice: string?, -- a refusal's words (UNLOCK), set by the caller
	setWord: string?, -- GREAT SET, GOOD SET or SET DONE after a completed turn, set by the caller
	setWordEndsAt: number?,
}
export type Part = { kind: string, text: string, dim: boolean, verb: string?, role: string? }
export type Row = { id: string, parts: { Part } }
export type Model = { rows: { Row }, refreshAt: number? }
export type Sizes = { ChipHeight: number, RowGap: number }
-- plate: the glass plate draws (its fill and edge); transparency: the row's BackgroundTransparency, nil for the plate's own
export type RowLook = { plate: boolean, transparency: number?, stroke: boolean, height: number }
type Line = MixLineRules.Line

local Action, Words, LineState = MixLineNames.Action, MixNames.Words, MixNames.LineState
local WORDS: { [string]: string } = table.freeze({
	[Action.Join] = Words.JoinLine,
	[Action.Leave] = Words.LeaveLine,
	[Action.Take] = Words.TakeDecks,
	[Action.None] = "",
})

local RowId = table.freeze({ Strip = "Strip", Line = "Line", Invite = "Invite", Notice = "Notice", Set = "Set" })
local PartKind = table.freeze({ Text = "Text", Button = "Button", Spacer = "Spacer" })
local PartRole = table.freeze({ Primary = "Primary", Secondary = "Secondary", Danger = "Danger" })
local Format = table.freeze({ Question = "%s?" })
local SECONDS_PER_MINUTE = 60
local CLEAR = 1 -- a BackgroundTransparency that draws nothing

local MixLineView = {}
MixLineView.RowId = RowId
MixLineView.PartKind = PartKind
MixLineView.PartRole = PartRole

function MixLineView.actionOf(line: Line, id: number): string
	local state = MixLineRules.stateOf(line, id)
	if state == nil then
		return Action.Join
	elseif state == LineState.Waiting then
		return Action.Leave
	elseif state == LineState.CalledUp then
		return Action.Take
	end
	return Action.None
end

function MixLineView.actionWord(action: string): string
	return WORDS[action] or ""
end

local function nextText(line: Line, nameOf: (number) -> string): string?
	local first: number? = nil
	local extra = 0
	for _, id in line.queue do
		if id ~= MixLineRules.djOf(line) and id ~= MixLineRules.guestOf(line) then
			if first == nil then
				first = id
			else
				extra += 1
			end
		end
	end
	if first == nil then
		return nil
	elseif extra == 0 then
		return string.format(MixLineNames.Words.NextOne, nameOf(first))
	end
	return string.format(Words.NextInLine, nameOf(first), extra)
end

function MixLineView.strip(line: Line, now: number, nameOf: (number) -> string, result: Result?): Strip
	local dj = MixLineRules.djOf(line)
	local tally = MixLineRules.tally(line)
	local canSkip = MixLineRules.canStartVote(line, now)
	local strip: Strip = {
		onDecks = if dj ~= nil then string.format(Words.OnTheDecks, nameOf(dj)) else nil,
		next = nextText(line, nameOf),
		canSkip = canSkip,
		voteText = MixLineRules.tallyText(line),
		voteEndsAt = if tally ~= nil then tally.endsAt else nil,
		result = nil,
		resultEndsAt = nil,
		played = nil,
	}
	if result ~= nil and now < result.endsAt then
		strip.result, strip.resultEndsAt = result.word, result.endsAt
	end
	return strip
end

function MixLineView.mine(line: Line, id: number, now: number, nameOf: (number) -> string): Mine
	local entry = line.entries[id]
	local turn = line.turn
	local vote = if turn ~= nil then turn.vote else nil
	local invite = if turn ~= nil then turn.invite else nil
	local mine: Mine = {
		state = MixLineRules.stateOf(line, id),
		place = MixLineRules.placeText(line, id),
		action = MixLineView.actionOf(line, id),
		calledEndsAt = nil,
		canVote = vote ~= nil and vote.voters[id] == true and vote.ballots[id] == nil,
		invite = nil,
		inviteEndsAt = nil,
		notice = nil,
		setWord = nil,
		setWordEndsAt = nil,
	}
	if entry ~= nil and entry.calledAt ~= nil then
		mine.calledEndsAt = entry.calledAt + MixConfig.Line.CallUpSeconds
	end
	if turn ~= nil and invite ~= nil and invite.guest == id and now < invite.expiresAt then
		mine.invite, mine.inviteEndsAt = nameOf(turn.dj), invite.expiresAt
	end
	return mine
end

local function text(words: string, dim: boolean): Part
	return { kind = PartKind.Text, text = words, dim = dim, verb = nil, role = nil }
end

local function button(words: string, verb: string, role: string): Part
	return { kind = PartKind.Button, text = words, dim = false, verb = verb, role = role }
end

local function spacer(): Part
	return { kind = PartKind.Spacer, text = "", dim = false, verb = nil, role = nil }
end

local function str(get: (string) -> unknown, name: string): string?
	local value = get(name)
	return if type(value) == "string" then value else nil
end

local function num(get: (string) -> unknown, name: string): number?
	local value = get(name)
	return if type(value) == "number" then value else nil
end

local function flag(get: (string) -> unknown, name: string): boolean
	return get(name) == true
end

function MixLineView.stripOf(get: (string) -> unknown): Strip
	local S = MixLineNames.Strip
	return {
		onDecks = str(get, S.OnDecks),
		next = str(get, S.Next),
		canSkip = flag(get, S.CanSkip),
		voteText = str(get, S.VoteText),
		voteEndsAt = num(get, S.VoteEndsAt),
		result = str(get, S.Result),
		resultEndsAt = num(get, S.ResultEndsAt),
		played = str(get, S.Played),
	}
end

-- the track keys of a Strip's played text, in the order they went on air
function MixLineView.playedKeys(played: string?): { string }
	local keys: { string } = {}
	if played ~= nil and played ~= "" then
		for key in string.gmatch(played, "[^" .. MixLineNames.Encoding.PlayedSeparator .. "]+") do
			table.insert(keys, key)
		end
	end
	return keys
end

local ACTION_OF_WORD: { [string]: string } = {}
for action, word in WORDS do
	ACTION_OF_WORD[word] = action
end

function MixLineView.mineOf(get: (string) -> unknown): Mine
	local M = MixLineNames.Mine
	local word = str(get, M.Action)
	local action = if word == nil
		then Action.Join
		elseif ACTION_OF_WORD[word] ~= nil then ACTION_OF_WORD[word]
		else Action.None
	return {
		state = str(get, M.State),
		place = str(get, M.Place),
		action = action,
		calledEndsAt = num(get, M.CalledEndsAt),
		canVote = flag(get, M.CanVote),
		invite = str(get, M.Invite),
		inviteEndsAt = num(get, M.InviteEndsAt),
		notice = str(get, M.Notice),
		setWord = str(get, M.SetWord),
		setWordEndsAt = num(get, M.SetWordEndsAt),
	}
end

function MixLineView.clock(secondsLeft: number): string
	local whole = math.max(0, math.ceil(secondsLeft))
	return string.format(Words.Clock, whole // SECONDS_PER_MINUTE, whole % SECONDS_PER_MINUTE)
end

-- the server time a clock to `endsAt` next shows other words: the next second boundary, or the end; nil once it has ended
local function nextChange(endsAt: number, now: number): number?
	local left = endsAt - now
	if left <= 0 then
		return nil
	end
	return endsAt - (math.ceil(left) - 1)
end

-- one row's parts, with the times its words next change
type Draft = { parts: { Part }, changes: { number } }

local function draft(): Draft
	return { parts = {}, changes = {} }
end

local function add(d: Draft, part: Part)
	table.insert(d.parts, part)
end

local function addClock(d: Draft, endsAt: number?, now: number)
	if endsAt == nil then
		return
	end
	local change = nextChange(endsAt, now)
	if change ~= nil then
		table.insert(d.changes, change)
		add(d, text(MixLineView.clock(endsAt - now), true))
	end
end

local function running(endsAt: number?, now: number): boolean
	return endsAt ~= nil and now < endsAt
end

local function onTheDecks(mine: Mine): boolean
	return mine.state == LineState.OnDecks or mine.state == LineState.Guest
end

local function voteRow(tally: string, endsAt: number?, mine: Mine, now: number): Draft
	local d = draft()
	if mine.canVote then
		add(d, text(string.format(Format.Question, Words.SkipDj), false))
		add(d, button(Words.Yes, MixNames.Verb.VoteYes, PartRole.Danger))
		add(d, button(Words.No, MixNames.Verb.VoteNo, PartRole.Secondary))
	else
		add(d, text(tally, false))
	end
	addClock(d, endsAt, now)
	return d
end

local function stripRow(strip: Strip, mine: Mine, now: number): Draft?
	local d = draft()
	local resultEnds = strip.resultEndsAt
	if strip.result ~= nil and resultEnds ~= nil and now < resultEnds then
		add(d, text(strip.result, false))
		table.insert(d.changes, resultEnds)
	elseif strip.voteText ~= nil and running(strip.voteEndsAt, now) then
		return voteRow(strip.voteText, strip.voteEndsAt, mine, now)
	elseif strip.onDecks ~= nil then
		add(d, text(strip.onDecks, false))
		if strip.next ~= nil then
			add(d, text(strip.next, true))
		end
		if strip.canSkip and not onTheDecks(mine) then
			add(d, button(Words.SkipDj, MixNames.Verb.VoteStart, PartRole.Danger))
		end
	else
		return nil
	end
	return d
end

local function lineRow(mine: Mine, now: number): Draft?
	local d = draft()
	if mine.state == LineState.Waiting then
		if mine.place ~= nil then
			add(d, text(mine.place, false))
		end
		add(d, button(Words.LeaveLine, MixNames.Verb.LeaveLine, PartRole.Danger))
	elseif mine.state == LineState.CalledUp then
		add(d, button(Words.CalledUp, MixNames.Verb.TakeDecks, PartRole.Primary))
		addClock(d, mine.calledEndsAt, now)
	else
		return nil
	end
	return d
end

local function inviteRow(mine: Mine, now: number): Draft?
	if mine.invite == nil or not running(mine.inviteEndsAt, now) then
		return nil
	end
	local d = draft()
	add(d, text(string.format(Words.B2bWith, mine.invite), false))
	add(d, button(Words.Accept, MixNames.Verb.Accept, PartRole.Primary))
	add(d, button(Words.Decline, MixNames.Verb.Decline, PartRole.Secondary))
	addClock(d, mine.inviteEndsAt, now)
	return d
end

local function setRow(mine: Mine, now: number): Draft?
	local word = mine.setWord
	if word == nil or not running(mine.setWordEndsAt, now) then
		return nil
	end
	local d = draft()
	add(d, text(word, false))
	if mine.state == nil then
		add(d, button(Words.RejoinLine, MixNames.Verb.JoinLine, PartRole.Primary))
	end
	addClock(d, mine.setWordEndsAt, now)
	return d
end

-- the strip's kept place while any card shows: one Spacer part, so it keeps a row's height, draws nothing, and a skip result or the
-- decks emptying never moves the cards under it
local function keptStrip(): Draft
	local d = draft()
	add(d, spacer())
	return d
end

function MixLineView.model(strip: Strip, mine: Mine, now: number, inHall: boolean): Model
	local cards: { { id: string, draft: Draft? } } = {
		{ id = RowId.Line, draft = lineRow(mine, now) },
		{ id = RowId.Invite, draft = inviteRow(mine, now) },
		{ id = RowId.Set, draft = setRow(mine, now) },
		{
			id = RowId.Notice,
			draft = if mine.notice ~= nil then { parts = { text(mine.notice, false) }, changes = {} } else nil,
		},
	}
	local stripDraft = if inHall then stripRow(strip, mine, now) else nil
	if inHall and stripDraft == nil then
		for _, card in cards do
			if card.draft ~= nil then
				stripDraft = keptStrip()
				break
			end
		end
	end
	table.insert(cards, 1, { id = RowId.Strip, draft = stripDraft })
	local model: Model = { rows = {}, refreshAt = nil }
	for _, entry in cards do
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

function MixLineView.rowLook(row: Row, sizes: Sizes): RowLook
	local height = sizes.ChipHeight + 2 * sizes.RowGap
	for _, part in row.parts do
		if part.kind ~= PartKind.Spacer then
			return { plate = true, transparency = nil, stroke = true, height = height }
		end
	end
	return { plate = false, transparency = CLEAR, stroke = false, height = height }
end

return table.freeze(MixLineView)
