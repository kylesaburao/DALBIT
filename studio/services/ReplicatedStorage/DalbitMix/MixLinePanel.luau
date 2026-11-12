--!strict
-- MixLinePanel: the DJ LINE panel's content (brief 61 items 159 and 165; the boards DjLine.dc.html and PhoneDjLine.dc.html), as
-- plain data: what the server adds to the line's published view for it, how a client reads that back, and the panel's rows. No
-- look and no hint lines (item 165.9): the rows say what shows (state, names, numbers) and what a press does; the panel's client
-- draws them from the boards. Pure Luau, no Roblox API; requires MixConfig, MixLineConfig, MixLineData, MixLineDisc, MixLineNames,
-- MixLineQueue, MixLineRules, MixLineView (the strip and mine a client reads, the clock) and MixNames. Time, names and prices are
-- passed in; nothing is kept.
-- The server's side (MixLine publishes these with the strip and mine; MixLinePublish writes them as the attributes
-- MixLineNames.PanelHall and PanelMine name):
--   MixLinePanel.hall(line, nameOf, now) -> Hall   who's next (the first player waiting who is not the DJ or guest) and how many
--       more, whether a player DJs (named nowhere), and why SKIP DJ may not start now (a Refusal, and when voting opens)
--   MixLinePanel.extra(line, id, now, result, may) -> Extra   the player's place, whether their ballot is in, whether they lack
--       the DJ role (may: DeckHooks.may), their bar end while it runs, and their own last turn's result (result: its Outcome name
--       as word, until endsAt)
-- The client's side (get(name) is the attribute's value, any type; a value of the wrong type counts as absent):
--   MixLinePanel.hallOf(get) -> Hall, MixLinePanel.extraOf(get) -> Extra, MixLinePanel.markOf(get) -> (markAt, markEndsAt)
--       (for MixLineDisc.pending)
--   MixLinePanel.model(strip, mine, hall, extra, now, ask, unlock) -> Model   the panel's rows in order, only those with something
--       to say. ask is the confirm the player has open (an Ask name, from a press of an Act: AskLeave, AskSkip, AskUnlock; Cancel
--       closes it), nil when none; model.ask is the one that still applies (nil when its moment passed). unlock is the role's
--       prices as the client words them from Kit (Kit.Profile.RoleLocks.Dj.Moon, Kit.Store.Passes.Dj; pass nil where Robux
--       purchases aren't allowed) and the balance before and after.
--       Tag: the notice (MISSED, BACK OF DJ LINE; LEFT THE DJ LINE; UNLOCK), else DJ ROLE LOCKED, else 4 IN LINE (MaxCount+ past
--         MixLineConfig.Panel.MaxCount), LINE EMPTY while a player DJs, or DECKS FREE.
--       Next: NEXT and the name, or YOU for the head of the line; not while the player is called up. Nothing names the DJ.
--       Place: YOUR PLACE and 3RD while waiting behind the head.
--       Line: JOIN DJ LINE (PRIMARY); LEAVE DJ LINE (asks first); YOU'RE UP, its clock and TAKE THE DECKS (PRIMARY); BACK IN 14:20
--         (unavailable) while barred; or for a player without the DJ role UNLOCK <MOON price> (asks first) and <pass name> <R$ price>.
--       Ask: LEAVE AND LOSE 3RD? with LEAVE and STAY, or UNLOCK THE DJ ROLE? with the balance, CONFIRM <price> and CANCEL.
--       Set (while a player DJs, a vote runs or its result shows; not while an unlock is asked): the result (DJ SKIPPED, VOTE
--         FAILED); a running vote's SKIP DJ? and clock with YES and NO for a voter, else the tally and VOTED; START A SKIP VOTE?
--         with VOTE YES and CANCEL while asked; or SKIP DJ (asks first), unavailable with its reason (VOTING OPENS IN 1:12, TOO FEW
--         TO VOTE, 3 NEEDED, ONE VOTE A TURN: USED, NO VOTE DURING A HANDOVER).
--       Invite: B2B INVITE, its clock, DECLINE and ACCEPT (the host unnamed).
--       While a confirm is asked every other control is unavailable. A player on the decks gets no rows (they use the DJ panel).
--       Each part is Text (dim: the hint tier) or Button (verb: the MixNames.Verb a press sends; act: an Act the client handles; a
--       PartRole; enabled false: drawn, not pressable). refreshAt is the server time the words next change, nil when none.
-- Types: Hall, Extra, PublishedMark, Published, Unlock, Part, Row, Model. Names: RowId, PartKind, PartRole, Act, Ask.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLinePanel. Tested by tests/mix_line_panel.luau and the server's
-- tests/mix_line_panel_server.luau.
local MixConfig = require("./MixConfig")
local MixLineConfig = require("./MixLineConfig")
local MixLineData = require("./MixLineData")
local MixLineDisc = require("./MixLineDisc")
local MixLineNames = require("./MixLineNames")
local MixLineQueue = require("./MixLineQueue")
local MixLineRules = require("./MixLineRules")
local MixLineView = require("./MixLineView")
local MixNames = require("./MixNames")

export type Hall = {
	nextName: string?,
	nextMore: number,
	onDecks: boolean,
	skipRefusal: string?,
	skipOpensAt: number?,
}
export type Extra = {
	place: number?,
	voted: boolean,
	locked: boolean,
	barredUntil: number?,
	turnResult: string?,
	turnResultEndsAt: number?,
}
-- a player's disc mark as published: its time, and when its news lapses (nil: until seen)
export type PublishedMark = { at: number, endsAt: number? }
-- what MixLine hands its publisher beside the strip and mine: the hall's part, each viewed player's part, and every player's mark
export type Published = { hall: Hall, mine: { [number]: Extra }, marks: { [number]: PublishedMark } }
-- the role's prices and the balance, worded by the client: price "2,500 MOON", pass "R$ 299" (nil: not offered), passName
-- "DJ PASS", now "3,120 MOON" and after "620" (nil: the balance line isn't drawn)
export type Unlock = { price: string, pass: string?, passName: string, now: string?, after: string? }
export type Part = {
	kind: string,
	text: string,
	dim: boolean,
	verb: string?,
	act: string?,
	role: string?,
	enabled: boolean,
}
export type Row = { id: string, parts: { Part } }
export type Model = { rows: { Row }, refreshAt: number?, ask: string? }
type Line = MixLineData.Line
type Strip = MixLineView.Strip
type Mine = MixLineView.Mine

local Words, Verb, LineState = MixNames.Words, MixNames.Verb, MixNames.LineState
local Refusal = MixLineNames.Refusal
local RowId = table.freeze({
	Tag = "Tag",
	Next = "Next",
	Place = "Place",
	Line = "Line",
	Ask = "Ask",
	Set = "Set",
	Invite = "Invite",
})
local PartKind = table.freeze({ Text = "Text", Button = "Button" })
local PartRole = table.freeze({
	Primary = "Primary",
	Secondary = "Secondary",
	Danger = "Danger",
	Cancel = "Cancel",
	Spend = "Spend",
	Robux = "Robux",
})
-- what a press the client handles itself does: open a confirm, close it, spend MOON on the role, open the pass's purchase
local Act = table.freeze({
	AskLeave = "AskLeave",
	AskSkip = "AskSkip",
	AskUnlock = "AskUnlock",
	Cancel = "Cancel",
	Unlock = "Unlock",
	Pass = "Pass",
})
local Ask = table.freeze({ Leave = "Leave", Skip = "Skip", Unlock = "Unlock" })
local Format = table.freeze({ Question = "%s?" })
local HEAD = 1 -- the head of the line's place

local MixLinePanel = {}
MixLinePanel.RowId = RowId
MixLinePanel.PartKind = PartKind
MixLinePanel.PartRole = PartRole
MixLinePanel.Act = Act
MixLinePanel.Ask = Ask

-- ---------------------------------------------------------------- the server's side

function MixLinePanel.hall(line: Line, nameOf: (number) -> string, now: number): Hall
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
	local turn = line.turn
	local ok, why = MixLineRules.canStartVote(line, now)
	local hall: Hall = {
		nextName = if first ~= nil then nameOf(first) else nil,
		nextMore = more,
		onDecks = turn ~= nil,
		skipRefusal = if ok then nil else why,
		skipOpensAt = nil,
	}
	if why == Refusal.TooEarly and turn ~= nil then
		hall.skipOpensAt = turn.startedAt + MixConfig.Vote.NotBeforeSeconds
	end
	return hall
end

function MixLinePanel.extra(line: Line, id: number, now: number, result: MixLineView.Result?, may: boolean): Extra
	local turn = line.turn
	local vote = if turn ~= nil then turn.vote else nil
	local extra: Extra = {
		place = MixLineRules.placeOf(line, id),
		voted = vote ~= nil and vote.ballots[id] ~= nil,
		locked = not may,
		barredUntil = nil,
		turnResult = nil,
		turnResultEndsAt = nil,
	}
	if MixLineRules.isBarred(line, id, now) then
		extra.barredUntil = line.bars[id]
	end
	if result ~= nil and now < result.endsAt then
		extra.turnResult, extra.turnResultEndsAt = result.word, result.endsAt
	end
	return extra
end

-- ---------------------------------------------------------------- the client's reading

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
	return {
		nextName = str(get, H.NextName),
		nextMore = num(get, H.NextMore) or 0,
		onDecks = get(H.OnDecks) == true,
		skipRefusal = str(get, H.SkipRefusal),
		skipOpensAt = num(get, H.SkipOpensAt),
	}
end

function MixLinePanel.extraOf(get: (string) -> unknown): Extra
	local M = MixLineNames.PanelMine
	return {
		place = num(get, M.Place),
		voted = get(M.Voted) == true,
		locked = get(M.Locked) == true,
		barredUntil = num(get, M.BarredUntil),
		turnResult = str(get, M.TurnResult),
		turnResultEndsAt = num(get, M.TurnResultEndsAt),
	}
end

function MixLinePanel.markOf(get: (string) -> unknown): (number?, number?)
	local M = MixLineNames.PanelMine
	return num(get, M.MarkAt), num(get, M.MarkEndsAt)
end

-- ---------------------------------------------------------------- the model

-- the model being built: its rows, the times its words next change, and whether a confirm steps the rest down
type Build = { rows: { Row }, changes: { number }, stepped: boolean }

local function text(words: string, dim: boolean): Part
	return { kind = PartKind.Text, text = words, dim = dim, verb = nil, act = nil, role = nil, enabled = true }
end

-- a button that sends `verb` to the server, or runs `act` on the client; neither: unavailable
local function button(b: Build, words: string, role: string, verb: string?, act: string?): Part
	local live = (verb ~= nil or act ~= nil) and not b.stepped
	return { kind = PartKind.Button, text = words, dim = false, verb = verb, act = act, role = role, enabled = live }
end

-- a confirm's own buttons stay live while the rest steps down
local function confirmButton(words: string, role: string, verb: string?, act: string?): Part
	return { kind = PartKind.Button, text = words, dim = false, verb = verb, act = act, role = role, enabled = true }
end

local function row(b: Build, id: string, parts: { Part })
	table.insert(b.rows, { id = id, parts = parts })
end

-- the server time a clock to `endsAt` next shows other words: the next whole second left
local function nextChange(endsAt: number, now: number): number
	return endsAt - (math.ceil(endsAt - now) - 1)
end

local function clock(b: Build, endsAt: number, now: number): Part
	table.insert(b.changes, nextChange(endsAt, now))
	return text(MixLineView.clock(endsAt - now), false)
end

local function running(endsAt: number?, now: number): boolean
	return endsAt ~= nil and now < endsAt
end

local function waiting(hall: Hall): number
	return if hall.nextName ~= nil then hall.nextMore + HEAD else 0
end

local function tagRow(b: Build, mine: Mine, hall: Hall, extra: Extra)
	local count = waiting(hall)
	local max = MixLineConfig.Panel.MaxCount
	local words: string
	if mine.notice ~= nil then
		words = mine.notice
	elseif extra.locked and mine.state == nil then
		words = Words.DjRoleLocked
	elseif count > max then
		words = string.format(Words.InLineOver, max)
	elseif count > 0 then
		words = string.format(Words.InLine, count)
	else
		words = if hall.onDecks then Words.LineEmpty else Words.DecksFree
	end
	row(b, RowId.Tag, { text(words, mine.notice == nil) })
end

local function nextRows(b: Build, mine: Mine, hall: Hall, extra: Extra, ask: string?)
	if hall.nextName ~= nil and mine.state ~= LineState.CalledUp then
		local who = if extra.place == HEAD then Words.NextYou else hall.nextName :: string
		row(b, RowId.Next, { text(Words.NextLabel, true), text(who, false) })
	end
	local place = extra.place
	if mine.state == LineState.Waiting and place ~= nil and place > HEAD and ask ~= Ask.Leave then
		row(b, RowId.Place, { text(Words.YourPlaceLabel, true), text(MixLineQueue.ordinal(place), false) })
	end
end

local function lockedParts(b: Build, unlock: Unlock): { Part }
	local parts = {
		button(b, string.format(Words.PricedButton, Words.Unlock, unlock.price), PartRole.Spend, nil, Act.AskUnlock),
	}
	if unlock.pass ~= nil then
		local words = string.format(Words.PricedButton, unlock.passName, unlock.pass)
		table.insert(parts, button(b, words, PartRole.Robux, nil, Act.Pass))
	end
	return parts
end

local function lineRow(b: Build, mine: Mine, extra: Extra, now: number, unlock: Unlock?)
	local barredUntil = extra.barredUntil
	if mine.state == LineState.Waiting then
		row(b, RowId.Line, { button(b, Words.LeaveLine, PartRole.Secondary, nil, Act.AskLeave) })
	elseif mine.state == LineState.CalledUp then
		local parts = { text(Words.YoureUp, false) }
		local endsAt = mine.calledEndsAt
		if endsAt ~= nil and now < endsAt then
			table.insert(parts, clock(b, endsAt, now))
		end
		table.insert(parts, button(b, Words.TakeDecks, PartRole.Primary, Verb.TakeDecks, nil))
		row(b, RowId.Line, parts)
	elseif mine.state ~= nil then
		return
	elseif barredUntil ~= nil and now < barredUntil then
		table.insert(b.changes, nextChange(barredUntil, now))
		local words = string.format(Words.PanelBackIn, MixLineView.clock(barredUntil - now))
		row(b, RowId.Line, { button(b, words, PartRole.Secondary, nil, nil) })
	elseif extra.locked and unlock ~= nil then
		row(b, RowId.Line, lockedParts(b, unlock))
	else
		row(b, RowId.Line, { button(b, Words.JoinLine, PartRole.Primary, Verb.JoinLine, nil) })
	end
end

local function leaveAsk(b: Build, extra: Extra)
	local place = MixLineQueue.ordinal(extra.place or HEAD)
	row(b, RowId.Ask, {
		text(string.format(Words.LeaveAsk, place), false),
		confirmButton(Words.LeaveConfirm, PartRole.Danger, Verb.LeaveLine, nil),
		confirmButton(Words.Stay, PartRole.Cancel, nil, Act.Cancel),
	})
end

local function unlockAsk(b: Build, unlock: Unlock)
	local parts = { text(Words.UnlockAsk, false) }
	if unlock.now ~= nil and unlock.after ~= nil then
		table.insert(parts, text(string.format(Words.Balance, unlock.now, unlock.after), true))
	end
	table.insert(parts, confirmButton(string.format(Words.ConfirmPrice, unlock.price), PartRole.Spend, nil, Act.Unlock))
	table.insert(parts, confirmButton(Words.Cancel, PartRole.Cancel, nil, Act.Cancel))
	row(b, RowId.Ask, parts)
end

-- SKIP DJ's reason in words while it may not start, nil when there is none to give
local function skipReason(b: Build, hall: Hall, now: number): Part?
	local why = hall.skipRefusal
	local opensAt = hall.skipOpensAt
	if why == Refusal.TooEarly and opensAt ~= nil and now < opensAt then
		table.insert(b.changes, nextChange(opensAt, now))
		return text(string.format(Words.VotingOpensIn, MixLineView.clock(opensAt - now)), true)
	elseif why == Refusal.TooFew then
		return text(string.format(Words.TooFewToVote, MixConfig.Vote.MinVoters), true)
	elseif why == Refusal.VoteSpent then
		return text(Words.VoteUsed, true)
	elseif why == Refusal.Handover then
		return text(Words.NoVoteHandover, true)
	end
	return nil
end

local function voteParts(b: Build, strip: Strip, mine: Mine, extra: Extra, now: number): { Part }
	local parts =
		{ text(string.format(Format.Question, Words.SkipDj), false), clock(b, strip.voteEndsAt :: number, now) }
	if mine.canVote then
		table.insert(parts, button(b, Words.Yes, PartRole.Danger, Verb.VoteYes, nil))
		table.insert(parts, button(b, Words.No, PartRole.Secondary, Verb.VoteNo, nil))
	else
		table.insert(parts, text(strip.voteText :: string, false))
		if extra.voted then
			table.insert(parts, text(Words.Voted, true))
		end
	end
	return parts
end

local function setRow(b: Build, strip: Strip, mine: Mine, hall: Hall, extra: Extra, now: number, ask: string?)
	if strip.result ~= nil and running(strip.resultEndsAt, now) then
		table.insert(b.changes, strip.resultEndsAt :: number)
		row(b, RowId.Set, { text(strip.result :: string, false) })
	elseif strip.voteText ~= nil and running(strip.voteEndsAt, now) then
		row(b, RowId.Set, voteParts(b, strip, mine, extra, now))
	elseif ask == Ask.Skip then
		row(b, RowId.Set, {
			text(Words.SkipAsk, false),
			confirmButton(Words.VoteYes, PartRole.Danger, Verb.VoteStart, nil),
			confirmButton(Words.Cancel, PartRole.Cancel, nil, Act.Cancel),
		})
	elseif hall.onDecks then
		local parts = { button(b, Words.SkipDj, PartRole.Danger, nil, if strip.canSkip then Act.AskSkip else nil) }
		local reason = if strip.canSkip then nil else skipReason(b, hall, now)
		if reason ~= nil then
			table.insert(parts, reason)
		end
		row(b, RowId.Set, parts)
	end
end

local function inviteRow(b: Build, mine: Mine, now: number)
	local endsAt = mine.inviteEndsAt
	if mine.invite == nil or endsAt == nil or now >= endsAt then
		return
	end
	row(b, RowId.Invite, {
		text(Words.B2bInvite, false),
		clock(b, endsAt, now),
		button(b, Words.Decline, PartRole.Secondary, Verb.Decline, nil),
		button(b, Words.Accept, PartRole.Secondary, Verb.Accept, nil),
	})
end

-- the confirm that still applies: LEAVE while waiting, a skip while SKIP DJ may start, an unlock while locked with prices
local function liveAsk(ask: string?, strip: Strip, mine: Mine, extra: Extra, unlock: Unlock?, now: number): string?
	if ask == Ask.Leave and mine.state == LineState.Waiting then
		return ask
	elseif ask == Ask.Skip and strip.canSkip and not running(strip.voteEndsAt, now) then
		return ask
	elseif ask == Ask.Unlock and mine.state == nil and extra.locked and unlock ~= nil then
		return ask
	end
	return nil
end

function MixLinePanel.model(
	strip: Strip,
	mine: Mine,
	hall: Hall,
	extra: Extra,
	now: number,
	ask: string?,
	unlock: Unlock?
): Model
	if MixLineDisc.onDecks(mine.state) then
		return { rows = {}, refreshAt = nil, ask = nil }
	end
	local live = liveAsk(ask, strip, mine, extra, unlock, now)
	local b: Build = { rows = {}, changes = {}, stepped = live ~= nil }
	tagRow(b, mine, hall, extra)
	nextRows(b, mine, hall, extra, live)
	if live == Ask.Leave then
		leaveAsk(b, extra)
	elseif live == Ask.Unlock then
		unlockAsk(b, unlock :: Unlock)
	else
		lineRow(b, mine, extra, now, unlock)
	end
	inviteRow(b, mine, now)
	if live ~= Ask.Unlock then
		setRow(b, strip, mine, hall, extra, now, live)
	end
	local refreshAt: number? = nil
	for _, change in b.changes do
		if refreshAt == nil or change < refreshAt then
			refreshAt = change
		end
	end
	return { rows = b.rows, refreshAt = refreshAt, ask = live }
end

return table.freeze(MixLinePanel)
