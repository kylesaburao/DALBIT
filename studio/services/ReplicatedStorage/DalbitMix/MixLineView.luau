--!strict
-- MixLineView: what the line shows, as plain data from a Line (docs/detail-notes/61/dj-workflow.md sections 1 and 2): the hall's
-- strip (whether a skip vote may start, the vote's tally, its result, the turn's played tracks; it names no player) and each
-- player's own view (their place, what the console prompt does for them, their call-up, the vote they may cast, the B2B invite
-- they hold). Pure Luau, no Roblox API;
-- requires MixConfig, MixLineNames, MixLineRules and MixNames. Time and names are passed in; nothing is kept.
--   MixLineView.strip(line, now, result) -> Strip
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
--   MixLineView.model(strip, mine, now, inHall, closedEndsAt?) -> Model   the rows to draw in order, only those with something
--       to say: Line
--       (the waiting place with LEAVE DJ LINE, or the call-up's YOU'RE UP, TAKE THE DECKS with its dim clock: words only, the
--       take is the booth prompt), Invite (B2B WITH <NAME> with ACCEPT and DECLINE), Set (the turn-end card, below), Vote (only
--       while inHall: SKIP DJ for a listener while a vote may start, the vote's SKIP DJ? YES NO for a voter or its tally, then
--       its result; the last card with buttons, so its coming and going moves no other), Notice (a refusal's words, a passing
--       message, last). Nothing names the player on the decks. Each part is Text (dim or not) or Button (a PartRole, and the
--       MixNames.Verb the press sends; a Button with no verb is drawn unavailable); `reserve` is the widest words a part takes
--       while its row keeps its shape (the vote's tally at the Metrics board's largest counts), nil when its words never grow.
--       refreshAt is the server time the words next change (a clock's next second or an expiry), nil when they never do on
--       their own.
--   The Set row holds no parts but a Card (the Moments and States boards; brief 61 item 169.1): the headline word (GREAT SET,
--       GOOD SET, SET DONE, LEFT EARLY, SKIPPED) with its dim detail beside it (a completed turn's grades; otherwise its
--       jobs: the MOON the turn's jobs paid, drawn as JOBS and that MOON amount), the pay lines of a completed turn (SHIFT,
--       then JOBS, each with moon: the MOON the player got, one number each; MixLineCardView words each as a MOON amount)
--       and the action: REJOIN DJ LINE (Primary, JoinLine) for a player out of the line, the disabled DJ LINE BACK IN <clock>
--       while a vote's bar runs, none for a player in the line or on the decks. Pay with nothing earned is left out: no line
--       and no detail for it. No clock shows the card's own end. The card ends at its setWordEndsAt; a card the player closed
--       (gamepad B: closedEndsAt is its setWordEndsAt) is left out, and a later card, with another end, shows.
--   MixLineView.takesFocus(card, shown, gamepad) -> boolean   the card's action takes the gamepad's focus (the Metrics board:
--       the turn-end card's REJOIN DJ LINE): a card whose action can be pressed, once it shows on the screen, with a gamepad
--       in use; never a disabled action
-- Types: Strip, Mine, Result, SetCard, Part, Row, Card, PayLine, Model. Names: RowId, PartKind, PartRole.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineView. Tested through the server's tests/mix_line.luau and tests/mix_line_hud.luau.
local MixConfig = require("./MixConfig")
local MixLineNames = require("./MixLineNames")
local MixLineRules = require("./MixLineRules")
local MixNames = require("./MixNames")

export type Result = { word: string, endsAt: number }
export type Strip = {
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
	-- the turn-end card, set by the caller from a SetCard: its headline word (GREAT SET, GOOD SET or SET DONE after a
	-- completed turn, LEFT EARLY, SKIPPED), its end, its MixLineNames.Outcome name, the completed turn's grades and the MOON
	-- its SHIFT and JOBS paid
	setWord: string?,
	setWordEndsAt: number?,
	setOutcome: string?,
	setGrades: string?,
	setShift: number?,
	setJobs: number?,
	barEndsAt: number?, -- a vote's bar on the player ends (DJ LINE BACK IN), while it runs
}
-- a finished turn's card for one player (the server keeps one until endsAt): word and outcome as Mine's setWord and setOutcome,
-- grades the turn's ratings joined by Words.GradeSeparator (nil unless Completed), shift and jobs the MOON paid
export type SetCard = { word: string, endsAt: number, outcome: string, grades: string?, shift: number, jobs: number }
export type Part = { kind: string, text: string, dim: boolean, verb: string?, role: string?, reserve: string? }
export type PayLine = { label: string, moon: number }
export type Card = { word: string, detail: string?, jobs: number?, lines: { PayLine }, action: Part? }
export type Row = { id: string, parts: { Part }, card: Card? }
export type Model = { rows: { Row }, refreshAt: number? }
type Line = MixLineRules.Line

local Action, Words, LineState = MixLineNames.Action, MixNames.Words, MixNames.LineState
local WORDS: { [string]: string } = table.freeze({
	[Action.Join] = Words.JoinLine,
	[Action.Leave] = Words.LeaveLine,
	[Action.Take] = Words.TakeDecks,
	[Action.None] = "",
})

local RowId = table.freeze({ Vote = "Vote", Line = "Line", Invite = "Invite", Notice = "Notice", Set = "Set" })
local PartKind = table.freeze({ Text = "Text", Button = "Button" })
local PartRole = table.freeze({ Primary = "Primary", Secondary = "Secondary", Danger = "Danger" })
local Format = table.freeze({ Question = "%s?" })
local SECONDS_PER_MINUTE = 60
-- the largest yes and voter counts the tally's words are reserved for: the Metrics board's worst case ("Counts up to 99")
local TALLY_RESERVE_COUNT = 99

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

function MixLineView.strip(line: Line, now: number, result: Result?): Strip
	local tally = MixLineRules.tally(line)
	local canSkip = MixLineRules.canStartVote(line, now)
	local strip: Strip = {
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
		setOutcome = nil,
		setGrades = nil,
		setShift = nil,
		setJobs = nil,
		barEndsAt = nil,
	}
	local barEnd = line.bars[id]
	if barEnd ~= nil and now < barEnd then
		mine.barEndsAt = barEnd
	end
	if entry ~= nil and entry.calledAt ~= nil then
		mine.calledEndsAt = entry.calledAt + MixConfig.Line.CallUpSeconds
	end
	if turn ~= nil and invite ~= nil and invite.guest == id and now < invite.expiresAt then
		mine.invite, mine.inviteEndsAt = nameOf(turn.dj), invite.expiresAt
	end
	return mine
end

local function text(words: string, dim: boolean): Part
	return { kind = PartKind.Text, text = words, dim = dim, verb = nil, role = nil, reserve = nil }
end

-- a button; with no verb it is drawn unavailable and sends nothing
local function button(words: string, verb: string?, role: string): Part
	return { kind = PartKind.Button, text = words, dim = false, verb = verb, role = role, reserve = nil }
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
		setOutcome = str(get, M.SetOutcome),
		setGrades = str(get, M.SetGrades),
		setShift = num(get, M.SetShift),
		setJobs = num(get, M.SetJobs),
		barEndsAt = num(get, M.BarEndsAt),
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
		local part = text(tally, false)
		part.reserve = string.format(Words.VoteTally, TALLY_RESERVE_COUNT, TALLY_RESERVE_COUNT)
		add(d, part)
	end
	addClock(d, endsAt, now)
	return d
end

-- the vote card: its result while it shows, the running vote, or SKIP DJ for a listener while a vote may start
local function voteCard(strip: Strip, mine: Mine, now: number): Draft?
	local d = draft()
	local resultEnds = strip.resultEndsAt
	if strip.result ~= nil and resultEnds ~= nil and now < resultEnds then
		add(d, text(strip.result, false))
		table.insert(d.changes, resultEnds)
	elseif strip.voteText ~= nil and running(strip.voteEndsAt, now) then
		return voteRow(strip.voteText, strip.voteEndsAt, mine, now)
	elseif strip.canSkip and not onTheDecks(mine) then
		add(d, button(Words.SkipDj, MixNames.Verb.VoteStart, PartRole.Danger))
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
		add(d, text(Words.CalledUp, false))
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

-- the turn-end card, with the times its words next change (its end, the bar clock's next second)
type CardDraft = { card: Card, changes: { number } }

-- MOON paid: above 0, else nil (nothing earned is left off the card)
local function earned(points: number?): number?
	return if points ~= nil and points > 0 then points else nil
end

-- the card's action: the bar's disabled clock while it runs, REJOIN DJ LINE for a player out of the line, else none
local function cardAction(mine: Mine, now: number, changes: { number }): Part?
	local barEnd = mine.barEndsAt
	if barEnd ~= nil and now < barEnd then
		local change = nextChange(barEnd, now)
		if change ~= nil then
			table.insert(changes, change)
		end
		return button(string.format(Words.BackIn, MixLineView.clock(barEnd - now)), nil, PartRole.Secondary)
	elseif mine.state == nil then
		return button(Words.RejoinLine, MixNames.Verb.JoinLine, PartRole.Primary)
	end
	return nil
end

local function setCard(mine: Mine, now: number, closedEndsAt: number?): CardDraft?
	local word, ends = mine.setWord, mine.setWordEndsAt
	if word == nil or ends == nil or not running(ends, now) or ends == closedEndsAt then
		return nil
	end
	local changes: { number } = { ends }
	local card: Card = { word = word, detail = nil, jobs = nil, lines = {}, action = nil }
	local shift, jobs = earned(mine.setShift), earned(mine.setJobs)
	if mine.setOutcome == MixLineNames.Outcome.Completed then
		card.detail = mine.setGrades
		if shift ~= nil then
			table.insert(card.lines, { label = Words.Shift, moon = shift })
		end
		if jobs ~= nil then
			table.insert(card.lines, { label = Words.Jobs, moon = jobs })
		end
	elseif jobs ~= nil then
		card.jobs = jobs
	end
	card.action = cardAction(mine, now, changes)
	return { card = card, changes = changes }
end

function MixLineView.takesFocus(card: Card?, shown: boolean, gamepad: boolean): boolean
	local action = if card ~= nil then card.action else nil
	return shown and gamepad and action ~= nil and action.kind == PartKind.Button and action.verb ~= nil
end

function MixLineView.model(strip: Strip, mine: Mine, now: number, inHall: boolean, closedEndsAt: number?): Model
	local set = setCard(mine, now, closedEndsAt)
	local cards: { { id: string, draft: Draft?, card: Card? } } = {
		{ id = RowId.Line, draft = lineRow(mine, now) },
		{ id = RowId.Invite, draft = inviteRow(mine, now) },
		{
			id = RowId.Set,
			draft = if set ~= nil then { parts = {}, changes = set.changes } else nil,
			card = if set ~= nil then set.card else nil,
		},
		{ id = RowId.Vote, draft = if inHall then voteCard(strip, mine, now) else nil },
		{
			id = RowId.Notice,
			draft = if mine.notice ~= nil then { parts = { text(mine.notice, false) }, changes = {} } else nil,
		},
	}
	local model: Model = { rows = {}, refreshAt = nil }
	for _, entry in cards do
		local d = entry.draft
		if d ~= nil then
			table.insert(model.rows, { id = entry.id, parts = d.parts, card = entry.card })
			for _, change in d.changes do
				if model.refreshAt == nil or change < model.refreshAt then
					model.refreshAt = change
				end
			end
		end
	end
	return model
end

return table.freeze(MixLineView)
