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
--   MixLinePanel.model(input) -> Model   the panel's rows in order, only those with something to say, as the DjLine board's
--       states 1 to 21 draw them. input: strip, mine, hall, extra, now; ask, the confirm the player has open (an Ask name, from a
--       press of an Act: AskLeave, AskSkip, AskUnlock; Cancel closes it), nil when none, and model.ask is the one that still
--       applies (nil when its moment passed); unlock, the role's prices as numbers from Kit
--       (Kit.Profile.RoleLocks.Dj's MOON, Kit.Store.Passes.Dj; robux nil where Robux purchases aren't allowed) and the
--       balance before and after (nil: no balance row); loading, before the line's attributes arrive; refused, the
--       player's last JOIN or LEAVE did not take (the client's MixLinePress).
--       Each row has a Form (how the layout draws it), a Group (Head: the header; Line: the line's rows and action; Set: the
--       set block under the rule) and its parts. Head: Tag, the header's right side: the notice (CALL MISSED, LEFT THE DJ
--       LINE, UNLOCK), else COULDN'T JOIN, else DJ ROLE LOCKED (each at the Label tier), else LINE PAUSED while the line is
--       paused (the strip's closed: MixLineRules.setClosed), else 4 IN LINE (MaxCount+ past MixLineConfig.Panel.MaxCount), LINE
--       EMPTY while a player DJs, or DECKS FREE (the Hint tier); empty while loading. A deck holder sees the notice in the DECKS
--       panel header's tag instead (MixPanelHeader.lineNotice), the disc being hidden on the decks.
--       Line: Next (NEXT and the name, both HINT, or YOU at the head; not while called up or while an unlock is asked;
--       nothing names the DJ), Place (YOUR PLACE and 3RD while waiting), Ask (LEAVE DJ LINE?, or UNLOCK FOR, the price as
--       a MOON Amount and the Question mark), Balance (BALANCE, then the balance and the balance after the spend as MOON
--       Amounts with TO between), Loading (LOADING), Called (YOU'RE UP and its clock, both ITEM), then Line: JOIN DJ LINE
--       (PRIMARY), LEAVE DJ LINE (asks first), TAKE THE DECKS (PRIMARY), BACK IN 14:20 (the PRIMARY, unavailable) while
--       barred, UNLOCK with its MOON price and the pass with its Robux price (each on its button) for a player without the
--       DJ role, or a confirm's halves, the keep on the left and the commit on the right: STAY (SECONDARY) and LEAVE
--       (DANGER), or CANCEL and CONFIRM (the solid brass, no price: the question holds it). Set (not while an unlock is
--       asked): SetHead, a title row at the Item tier (the result, SKIP DJ? or B2B INVITE with its clock, or START A SKIP
--       VOTE?) over SetActs (YES and NO, DECLINE and ACCEPT, or CANCEL and VOTE YES in halves; the tally and VOTED; or SKIP
--       DJ, which asks first, or SKIP DJ IN 1:12 unavailable until voting opens). SKIP DJ is not drawn when no vote can
--       start for another reason (item 169.2: state only, never a reason line). While a confirm is asked every other
--       control is unavailable. A player on the decks gets no rows.
--       Each part is Text, Amount (amount: a MOON number the client draws as its Amount) or Button (verb: the
--       MixNames.Verb a press sends; act: an Act the client handles; a PartRole; amount: its MOON price, robux: its Robux
--       price; enabled false: drawn, not pressable), each at a Tier; an attached part stands right after the one before
--       it, with no gap (the Question mark after an Amount). refreshAt is the server time the words next change, nil when
--       none.
--   MixLinePanel.balance(balance, price) -> Balance   the published MOON balance (nil before one arrives) around the unlock's
--       price: now, after (nil when it doesn't cover the price) and short (CONFIRM unavailable)
--   MixLinePanel.focus(model) -> (row, part)?   the gamepad's default focus when the panel opens or its state changes (the
--       board's Focus graph): STAY or CANCEL while a confirm asks, else NO in a running vote, DECLINE on an invite, TAKE THE
--       DECKS, UNLOCK (never the pass first), else the line action (JOIN or LEAVE DJ LINE); nil while loading or with no
--       live control
-- Types: Hall, Extra, PublishedMark, Published, Unlock, Balance, Input, Part, Row, Model. Names: RowId, Form, Group, Tier, PartKind,
-- PartRole, Act, Ask.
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
-- the role's prices and the balance as numbers (the client draws them as Amounts): moon the MOON price, robux the pass's
-- Robux price (nil: not offered), passName its name (DJ PASS), now and after the MOON balance before and after the spend
-- (nil: the balance row isn't drawn), short (the balance doesn't cover the price: CONFIRM is unavailable)
export type Unlock = {
	moon: number,
	robux: number?,
	passName: string,
	now: number?,
	after: number?,
	short: boolean,
}
-- the MOON balance around the unlock's price (MixLinePanel.balance): now, after the spend (nil when it doesn't cover it or
-- there is no balance yet) and whether it is short of the price
export type Balance = { now: number?, after: number?, short: boolean }
export type Part = {
	kind: string,
	text: string,
	amount: number?,
	robux: number?,
	attached: boolean?,
	tier: string,
	verb: string?,
	act: string?,
	role: string?,
	enabled: boolean,
}
export type Row = { id: string, form: string, group: string, parts: { Part } }
export type Model = { rows: { Row }, refreshAt: number?, ask: string? }
type Line = MixLineData.Line
type Strip = MixLineView.Strip
type Mine = MixLineView.Mine
export type Input = {
	strip: Strip,
	mine: Mine,
	hall: Hall,
	extra: Extra,
	now: number,
	ask: string?,
	unlock: Unlock?,
	loading: boolean,
	refused: boolean,
}

local Words, Verb, LineState = MixNames.Words, MixNames.Verb, MixNames.LineState
local Refusal = MixLineNames.Refusal
local RowId = table.freeze({
	Tag = "Tag",
	Next = "Next",
	Place = "Place",
	Ask = "Ask",
	Balance = "Balance",
	Loading = "Loading",
	Called = "Called",
	Line = "Line",
	SetHead = "SetHead",
	SetActs = "SetActs",
})
-- how a row is drawn: the header's tag; a label and its value; one line of words; a title with its clock at the right; one
-- or more full-width buttons stacked; two buttons in equal halves; the tally with its status at the right
local Form = table.freeze({
	Tag = "Tag",
	Pair = "Pair",
	Item = "Item",
	Title = "Title",
	Wide = "Wide",
	Halves = "Halves",
	Tally = "Tally",
})
local Group = table.freeze({ Head = "Head", Line = "Line", Set = "Set" })
-- the board's text tiers: TITLE (18 px), ITEM (14 px), LABEL (12 px, lit) and HINT (12 px at 55%)
local Tier = table.freeze({ Title = "Title", Item = "Item", Label = "Label", Hint = "Hint" })
local PartKind = table.freeze({ Text = "Text", Amount = "Amount", Button = "Button" })
local PartRole = table.freeze({
	Primary = "Primary",
	Secondary = "Secondary",
	Danger = "Danger",
	Cancel = "Cancel",
	Spend = "Spend",
	SpendMain = "SpendMain",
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
local Format = table.freeze({ Question = "%s" .. Words.Question })
local HEAD = 1 -- the head of the line's place

local MixLinePanel = {}
MixLinePanel.RowId = RowId
MixLinePanel.Form = Form
MixLinePanel.Group = Group
MixLinePanel.Tier = Tier
MixLinePanel.PartKind = PartKind
MixLinePanel.PartRole = PartRole
MixLinePanel.Act = Act
MixLinePanel.Ask = Ask

-- ---------------------------------------------------------------- the server's side

function MixLinePanel.hall(line: Line, nameOf: (number) -> string, now: number): Hall
	local first: number? = nil
	local more = 0
	for _, id in line.queue do
		if not MixLineData.isPair(line, id) and not (line.candidate and MixLineData.awaitingVote(line, id)) then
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
	local vote = line.vote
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

local function text(words: string, tier: string): Part
	return {
		kind = PartKind.Text,
		text = words,
		amount = nil,
		robux = nil,
		attached = nil,
		tier = tier,
		verb = nil,
		act = nil,
		role = nil,
		enabled = true,
	}
end

-- a MOON amount the client draws as its Amount
local function amount(moon: number, tier: string): Part
	local part = text("", tier)
	part.kind, part.amount = PartKind.Amount, moon
	return part
end

-- a button that sends `verb` to the server, or runs `act` on the client; neither: unavailable
local function button(b: Build, words: string, role: string, verb: string?, act: string?): Part
	local live = (verb ~= nil or act ~= nil) and not b.stepped
	return {
		kind = PartKind.Button,
		text = words,
		amount = nil,
		robux = nil,
		attached = nil,
		tier = Tier.Label,
		verb = verb,
		act = act,
		role = role,
		enabled = live,
	}
end

-- a confirm's own buttons stay live while the rest steps down
local function confirmButton(words: string, role: string, verb: string?, act: string?): Part
	return {
		kind = PartKind.Button,
		text = words,
		amount = nil,
		robux = nil,
		attached = nil,
		tier = Tier.Label,
		verb = verb,
		act = act,
		role = role,
		enabled = true,
	}
end

local function row(b: Build, id: string, form: string, group: string, parts: { Part })
	table.insert(b.rows, { id = id, form = form, group = group, parts = parts })
end

-- a label and its value on one row of the line group (the value at `tier`, default Item)
local function pair(b: Build, id: string, label: string, value: string, tier: string?)
	row(b, id, Form.Pair, Group.Line, { text(label, Tier.Hint), text(value, if tier ~= nil then tier else Tier.Item) })
end

-- the server time a clock to `endsAt` next shows other words: the next whole second left
local function nextChange(endsAt: number, now: number): number
	return endsAt - (math.ceil(endsAt - now) - 1)
end

local function clockWords(b: Build, endsAt: number, now: number): string
	table.insert(b.changes, nextChange(endsAt, now))
	return MixLineView.clock(endsAt - now)
end

local function clock(b: Build, endsAt: number, now: number): Part
	return text(clockWords(b, endsAt, now), Tier.Item)
end

local function running(endsAt: number?, now: number): boolean
	return endsAt ~= nil and now < endsAt
end

local function waiting(hall: Hall): number
	return if hall.nextName ~= nil then hall.nextMore + HEAD else 0
end

-- the header's tag: a notice (the server's, else the client's COULDN'T JOIN) at the label tier, else the line's state as a hint
-- (LINE PAUSED while it is paused, else its count); nothing while loading
local function tagRow(b: Build, input: Input)
	local mine, hall, extra = input.mine, input.hall, input.extra
	local count = waiting(hall)
	local max = MixLineConfig.Panel.MaxCount
	local words, tier = "", Tier.Hint
	if input.loading then
		words = ""
	elseif mine.notice ~= nil then
		words, tier = mine.notice, Tier.Label
	elseif input.refused then
		words, tier = Words.CouldntJoin, Tier.Label
	elseif extra.locked and mine.state == nil then
		words, tier = Words.DjRoleLocked, Tier.Label
	elseif input.strip.closed == true then
		words = Words.LinePaused
	elseif count > max then
		words = string.format(Words.InLineOver, max)
	elseif count > 0 then
		words = string.format(Words.InLine, count)
	else
		words = if hall.onDecks then Words.LineEmpty else Words.DecksFree
	end
	row(b, RowId.Tag, Form.Tag, Group.Head, { text(words, tier) })
end

local function nextRows(b: Build, input: Input, ask: string?)
	local mine, hall, extra = input.mine, input.hall, input.extra
	if hall.nextName ~= nil and mine.state ~= LineState.CalledUp and ask ~= Ask.Unlock then
		local name = if extra.place == HEAD then Words.NextYou else hall.nextName :: string
		pair(b, RowId.Next, Words.NextLabel, name, Tier.Hint)
	end
	local place = extra.place
	if mine.state == LineState.Waiting and place ~= nil and ask ~= Ask.Leave then
		pair(b, RowId.Place, Words.YourPlaceLabel, MixLineQueue.ordinal(place))
	end
end

local function lockedParts(b: Build, unlock: Unlock): { Part }
	local unlockButton = button(b, Words.Unlock, PartRole.Spend, nil, Act.AskUnlock)
	unlockButton.amount = unlock.moon
	local parts = { unlockButton }
	if unlock.robux ~= nil then
		local pass = button(b, unlock.passName, PartRole.Robux, nil, Act.Pass)
		pass.robux = unlock.robux
		table.insert(parts, pass)
	end
	return parts
end

local function wide(b: Build, parts: { Part })
	row(b, RowId.Line, Form.Wide, Group.Line, parts)
end

local function lineRow(b: Build, input: Input)
	local mine, extra, now, unlock = input.mine, input.extra, input.now, input.unlock
	local barredUntil = extra.barredUntil
	if mine.state == LineState.Waiting then
		wide(b, { button(b, Words.LeaveLine, PartRole.Secondary, nil, Act.AskLeave) })
	elseif mine.state == LineState.CalledUp then
		local parts = { text(Words.YoureUp, Tier.Item) }
		local endsAt = mine.calledEndsAt
		if endsAt ~= nil and now < endsAt then
			table.insert(parts, clock(b, endsAt, now))
		end
		row(b, RowId.Called, Form.Pair, Group.Line, parts)
		wide(b, { button(b, Words.TakeDecks, PartRole.Primary, Verb.TakeDecks, nil) })
	elseif mine.state ~= nil then
		return
	elseif barredUntil ~= nil and now < barredUntil then
		local words = string.format(Words.PanelBackIn, clockWords(b, barredUntil, now))
		wide(b, { button(b, words, PartRole.Primary, nil, nil) }) -- the line's PRIMARY action, unavailable (state 19)
	elseif extra.locked and unlock ~= nil then
		wide(b, lockedParts(b, unlock))
	else
		wide(b, { button(b, Words.JoinLine, PartRole.Primary, Verb.JoinLine, nil) })
	end
end

local function leaveAsk(b: Build)
	row(b, RowId.Ask, Form.Item, Group.Line, { text(string.format(Format.Question, Words.LeaveLine), Tier.Item) })
	row(b, RowId.Line, Form.Halves, Group.Line, {
		confirmButton(Words.Stay, PartRole.Secondary, nil, Act.Cancel),
		confirmButton(Words.LeaveConfirm, PartRole.Danger, Verb.LeaveLine, nil),
	})
end

local function unlockAsk(b: Build, unlock: Unlock)
	local mark = text(Words.Question, Tier.Item)
	mark.attached = true
	row(b, RowId.Ask, Form.Item, Group.Line, { text(Words.UnlockFor, Tier.Item), amount(unlock.moon, Tier.Item), mark })
	local now, after = unlock.now, unlock.after
	if now ~= nil and after ~= nil then
		row(b, RowId.Balance, Form.Pair, Group.Line, {
			text(Words.BalanceLabel, Tier.Hint),
			amount(now, Tier.Label),
			text(Words.BalanceTo, Tier.Label),
			amount(after, Tier.Label),
		})
	end
	local confirm = confirmButton(Words.Confirm, PartRole.SpendMain, nil, Act.Unlock)
	confirm.enabled = not unlock.short -- a balance short of the price can't spend it
	row(b, RowId.Line, Form.Halves, Group.Line, {
		confirmButton(Words.Cancel, PartRole.Cancel, nil, Act.Cancel),
		confirm,
	})
end

-- the set block's two rows: a title (with its clock) over a row of controls or a tally
local function setHead(b: Build, parts: { Part })
	row(b, RowId.SetHead, Form.Title, Group.Set, parts)
end

local function setActs(b: Build, form: string, parts: { Part })
	row(b, RowId.SetActs, form, Group.Set, parts)
end

local function voteRows(b: Build, input: Input)
	local strip, mine, extra, now = input.strip, input.mine, input.extra, input.now
	setHead(
		b,
		{ text(string.format(Format.Question, Words.SkipDj), Tier.Item), clock(b, strip.voteEndsAt :: number, now) }
	)
	if mine.canVote then
		setActs(b, Form.Halves, {
			button(b, Words.Yes, PartRole.Danger, Verb.VoteYes, nil),
			button(b, Words.No, PartRole.Secondary, Verb.VoteNo, nil),
		})
	else
		local parts = { text(strip.voteText :: string, Tier.Item) }
		if extra.voted then
			table.insert(parts, text(Words.Voted, Tier.Hint))
		end
		setActs(b, Form.Tally, parts)
	end
end

local function inviteRows(b: Build, mine: Mine, now: number)
	setHead(b, { text(Words.B2bInvite, Tier.Item), clock(b, mine.inviteEndsAt :: number, now) })
	setActs(b, Form.Halves, {
		button(b, Words.Decline, PartRole.Secondary, Verb.Decline, nil),
		button(b, Words.Accept, PartRole.Secondary, Verb.Accept, nil),
	})
end

-- SKIP DJ: pressable while a vote may start, unavailable with its clock until voting opens, else not drawn (item 169.2)
local function skipRow(b: Build, input: Input)
	local strip, hall, now = input.strip, input.hall, input.now
	local opensAt = hall.skipOpensAt
	if strip.canSkip then
		setActs(b, Form.Wide, { button(b, Words.SkipDj, PartRole.Danger, nil, Act.AskSkip) })
	elseif hall.skipRefusal == Refusal.TooEarly and opensAt ~= nil and now < opensAt then
		local words = string.format(Words.SkipDjIn, clockWords(b, opensAt, now))
		setActs(b, Form.Wide, { button(b, words, PartRole.Danger, nil, nil) })
	end
end

-- the set block: the vote's result, the running vote, the B2B invite, the skip's confirm, or SKIP DJ while a player DJs
local function setRows(b: Build, input: Input, ask: string?)
	local strip, mine, now = input.strip, input.mine, input.now
	if strip.result ~= nil and running(strip.resultEndsAt, now) then
		table.insert(b.changes, strip.resultEndsAt :: number)
		setHead(b, { text(strip.result :: string, Tier.Item) })
	elseif strip.voteText ~= nil and running(strip.voteEndsAt, now) then
		voteRows(b, input)
	elseif mine.invite ~= nil and running(mine.inviteEndsAt, now) then
		inviteRows(b, mine, now)
	elseif ask == Ask.Skip then
		setHead(b, { text(Words.SkipAsk, Tier.Item) })
		setActs(b, Form.Halves, {
			confirmButton(Words.Cancel, PartRole.Cancel, nil, Act.Cancel),
			confirmButton(Words.VoteYes, PartRole.Danger, Verb.VoteStart, nil),
		})
	elseif input.hall.onDecks then
		skipRow(b, input)
	end
end

-- the confirm that still applies: LEAVE while waiting, a skip while SKIP DJ may start, an unlock while locked with prices
local function liveAsk(input: Input): string?
	local ask, strip, mine, extra = input.ask, input.strip, input.mine, input.extra
	if ask == Ask.Leave and mine.state == LineState.Waiting then
		return ask
	elseif ask == Ask.Skip and strip.canSkip and not running(strip.voteEndsAt, input.now) then
		return ask
	elseif ask == Ask.Unlock and mine.state == nil and extra.locked and input.unlock ~= nil then
		return ask
	end
	return nil
end

-- before the line's attributes arrive: LOADING and JOIN unavailable (state 21)
local function loadingRows(b: Build)
	row(b, RowId.Loading, Form.Item, Group.Line, { text(Words.Loading, Tier.Item) })
	wide(b, { button(b, Words.JoinLine, PartRole.Primary, nil, nil) })
end

function MixLinePanel.model(input: Input): Model
	if MixLineDisc.onDecks(input.mine.state) then
		return { rows = {}, refreshAt = nil, ask = nil }
	end
	local live = if input.loading then nil else liveAsk(input)
	local b: Build = { rows = {}, changes = {}, stepped = live ~= nil }
	tagRow(b, input)
	if input.loading then
		loadingRows(b)
		return { rows = b.rows, refreshAt = nil, ask = nil }
	end
	nextRows(b, input, live)
	if live == Ask.Leave then
		leaveAsk(b)
	elseif live == Ask.Unlock then
		unlockAsk(b, input.unlock :: Unlock)
	else
		lineRow(b, input)
	end
	if live ~= Ask.Unlock then
		setRows(b, input, live)
	end
	local refreshAt: number? = nil
	for _, change in b.changes do
		if refreshAt == nil or change < refreshAt then
			refreshAt = change
		end
	end
	return { rows = b.rows, refreshAt = refreshAt, ask = live }
end

function MixLinePanel.balance(balance: number?, price: number): Balance
	if balance == nil then
		return { now = nil, after = nil, short = false }
	end
	local short = balance < price
	return { now = balance, after = if short then nil else balance - price, short = short }
end

-- the row and part of the first live button in `rows` reading `words`, nil when there is none
local function find(rows: { Row }, words: string): (number?, number?)
	for i, r in rows do
		for j, part in r.parts do
			if part.kind == PartKind.Button and part.enabled and part.text == words then
				return i, j
			end
		end
	end
	return nil, nil
end

function MixLinePanel.focus(model: Model): (number?, number?)
	for _, words in { Words.Stay, Words.Cancel, Words.No, Words.Decline, Words.TakeDecks, Words.Unlock } do
		local i, j = find(model.rows, words)
		if i ~= nil then
			return i, j
		end
	end
	for i, r in model.rows do
		if r.id == RowId.Line then
			for j, part in r.parts do
				if part.kind == PartKind.Button and part.enabled then
					return i, j
				end
			end
		end
	end
	return nil, nil
end

return table.freeze(MixLinePanel)
