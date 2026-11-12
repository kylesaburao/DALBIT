--!strict
-- The MOON panel's item pane, what each state shows (brief 61 S4; items 109, 110 and 123; the States board A to S, the
-- Shop, Owned and Phone* item boards; note n1 "Button roles"): MoonPaneRules' machine read into the rows MoonPane draws,
-- on plain values with no Roblox API, so the offline test (studio/player/tests/moon_pane.luau) drives it.
--   MoonPaneView.view(m, item, ctx, T, compact) -> MoonPaneRules.View   what the pane shows: the price row, the rows
--       (label, status, buttons with their words, roles and widths), the GIFT TO list and the focus target. compact
--       (phone and tablet): the item's action rows share one row, each a part in its own equal cell (cells, parts:
--       MoonPaneRules.Row; the Phone* boards); GIFT TO shows its mini item row and the recipients alone (mini,
--       PhoneGift).
--       A moment shows no price row and, browsing, no rows: its pane lists every moment (States L, MoonPaneExtras)
--       price: nil for a moment, and wide in the confirms, GIFT TO, SENT and LEFT (compact keeps it in the confirms)
--       boxed: the rows stand in the highlight box (the confirm, SENT and LEFT; States A, G, R and S)
--   MoonPaneView.part(buttons) -> MoonPaneRules.Row   a cells row's part of these buttons alone (a pass's BUY R$ n)
--   MoonPaneView.previewHeight(item, V) -> number   the wide pane's preview: StorePreviewHeight for a STORE tile (a
--       pass, a pack, a moment), PreviewHeight for a catalogue item
--   MoonPaneView.buttonWidth(b, V, D) -> number   a pane button's px: CONFIRM ConfirmWidth; a Robux spend and GET MOON
--       SpendButtonWidth; any other MainButtonWidth; each widened to its words' own room (ChipPaddingX at each end)
--   MoonPaneView.wordsWidth(words, width, D) -> number   `width`, or the words' own room when wider (their word form,
--       AmountRules.plain)
--   MoonPaneView.priceWords(item, T) -> string   the item's price as words (a MOON amount, MoonRules.price; R$ 199; or
--       its priceText). Every MOON amount in the view's words (prices, balances, the before and after) is
--       AmountRules.amount's, which Amount draws
--   MoonPaneView.hint(pad, views, T) -> { HintPart }   the preview's hint, each part a key cap (nil: none) and words:
--       DRAG TO TURN; while the last input is a gamepad (pad) RS TURN and, with more than one view, Y and the views'
--       words joined by ViewsJoin (ON ME OR ON SHOW; the Inputs board)
--   MoonPaneView.letter(m, item, ctx) -> string   the States board's letter for this state ("A", "H1", "Browse")
-- T is Kit.MoonPanel's words (MoonRules.Words). The machine, its phases and the types are MoonPaneRules'.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneView. Mirror of studio/player/client/MoonPaneView.luau in the
-- project folder.
local HudLayout = require("./HudLayout")
local HudNames = require("./HudNames")
local AmountRules = require("./AmountRules")
local MoonPaneRules = require("./MoonPaneRules")
local MoonRules = require("./MoonRules")
local MoonType = require("./MoonType")

local ROLE = HudNames.ButtonRole
local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local Phase, Act, Kind = MoonPaneRules.Phase, MoonPaneRules.Act, MoonPaneRules.Kind
local isMoon, affordable = MoonPaneRules.isMoon, MoonPaneRules.affordable
local NO_ANSWER, REASON_KEY = MoonPaneRules.NoAnswer, MoonPaneRules.ReasonKey

local MoonPaneView = {}

export type HintPart = { cap: string?, words: string }

-- the phases with no price row: wide, the confirms, GIFT TO open, SENT and LEFT (States A, F, G, H2, R, S); compact
-- keeps it above the confirm (PhoneConfirm, PhoneGiftConfirm)
local NO_PRICE_WIDE: { [MoonPaneRules.Phase]: boolean } = table.freeze({
	[Phase.Confirm] = true,
	[Phase.GiftConfirm] = true,
	[Phase.GiftList] = true,
	[Phase.Sent] = true,
	[Phase.Left] = true,
})
local NO_PRICE_COMPACT: { [MoonPaneRules.Phase]: boolean } = table.freeze({
	[Phase.GiftList] = true,
	[Phase.Sent] = true,
	[Phase.Left] = true,
})

-- the phases whose rows stand in the highlight box (States A, G, R and S)
local BOXED: { [MoonPaneRules.Phase]: boolean } = table.freeze({
	[Phase.Confirm] = true,
	[Phase.GiftConfirm] = true,
	[Phase.Sent] = true,
	[Phase.Left] = true,
})

local function button(
	act: MoonPaneRules.Act,
	words: string,
	role: HudNames.ButtonRole,
	lit: boolean?
): MoonPaneRules.Button
	return { act = act, words = words, role = role, lit = lit == true, confirm = false }
end

local function row(label: string?, buttons: { MoonPaneRules.Button }?, plain: boolean?): MoonPaneRules.Row
	return {
		label = label,
		tier = TIER.Item,
		strength = STRENGTH.Rest,
		buttons = if buttons ~= nil then buttons else {},
		plain = plain == true,
	}
end

local function statusRow(label: string?, status: string, plain: boolean?): MoonPaneRules.Row
	local r = row(label, nil, plain)
	r.status = status
	return r
end

-- a line of words alone (a reason, the LEAVES line, the pending line): BODY
local function bodyRow(words: string): MoonPaneRules.Row
	local r = row(words)
	r.tier, r.strength = TIER.Body, STRENGTH.Full
	return r
end

local function number(n: number, T: MoonRules.Words): string
	return MoonRules.number(n, T.Thousands)
end

-- a balance as a MOON amount: its figure alone in words (the screens write no MOON beside a balance)
local function balance(n: number, T: MoonRules.Words): string
	local figure = number(n, T)
	return AmountRules.amount(figure, figure)
end

-- a MOON amount worded with AmountAfterFormat ("1,240 MOON")
local function afterAmount(n: number, T: MoonRules.Words): string
	local figure = number(n, T)
	return AmountRules.amount(figure, string.format(T.AmountAfterFormat, figure))
end

-- a confirm's before and after (LeavesFormat): two MOON amounts, the first worded with AmountAfterFormat
local function leaves(before: number, after: number, T: MoonRules.Words): string
	return string.format(T.LeavesFormat, afterAmount(before, T), balance(after, T))
end

local function priceWords(item: MoonPaneRules.PaneItem, T: MoonRules.Words): string
	if item.priceText ~= nil then
		return item.priceText
	end
	local price = if item.price ~= nil then item.price else 0
	return if isMoon(item) then MoonRules.price(price, T) else MoonRules.robux(price, T)
end

-- a spend's words: the word with the price for a Robux spend (the R$ is the cue, n1), the word alone for MOON
local function spendWords(word: string, item: MoonPaneRules.PaneItem, T: MoonRules.Words): string
	return if isMoon(item) then word else string.format(T.RobuxActionFormat, word, priceWords(item, T))
end

local function spendRole(item: MoonPaneRules.PaneItem, main: boolean): HudNames.ButtonRole
	if isMoon(item) then
		return if main then ROLE.SpendMain else ROLE.SpendRing
	end
	return if main then ROLE.RobuxMain else ROLE.RobuxRing
end

local function buyButton(item: MoonPaneRules.PaneItem, T: MoonRules.Words, main: boolean): MoonPaneRules.Button
	return button(Act.Buy, spendWords(T.Buy, item, T), spendRole(item, main))
end

-- EQUIP's row: EQUIP the PRIMARY, or WORN as a lit SECONDARY that takes it off
local function equipRow(item: MoonPaneRules.PaneItem, T: MoonRules.Words): MoonPaneRules.Row
	local label = if item.equipWord ~= nil then item.equipWord else T.OnMe
	local b = if item.worn
		then button(Act.Equip, T.Worn, ROLE.Secondary, true)
		else button(Act.Equip, T.Equip, ROLE.Primary)
	return row(label, { b }, true)
end

-- the gift row: GIFT (lit while the list is open), NEEDS MOON when short, VIEW PASS without the GIFT PASS (H1), nothing
-- when the item can't be gifted at all
local function giftRow(
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words,
	label: string,
	lit: boolean
): MoonPaneRules.Row?
	if not item.giftable then
		if item.needsPass == true then
			return row(T.GiftNeedsPass, { button(Act.ViewPass, T.ViewPass, ROLE.Secondary) })
		end
		return nil
	end
	if not affordable(item, ctx) then
		local r = statusRow(label, T.NeedsMoon)
		r.compact = T.GiftNeedsMoon
		return r
	end
	return row(label, { button(Act.Gift, T.Gift, ROLE.Secondary, lit) }, true)
end

local function add(rows: { MoonPaneRules.Row }, r: MoonPaneRules.Row?)
	if r ~= nil then
		table.insert(rows, r)
	end
end

-- FOR YOU's row as the item stands: OWNED's EQUIP, NOT ON SALE YET, the MOON still needed with GET MOON, or BUY
-- (main unless something else is: STAFF's EQUIP, the open list)
local function forYou(
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words,
	main: boolean
): MoonPaneRules.Row?
	if item.owned then
		return if item.equippable == true then equipRow(item, T) else nil
	elseif not item.saleable or item.price == nil then
		return statusRow(T.ForYou, T.NotOnSale, true)
	elseif not affordable(item, ctx) then
		local short = (item.price :: number) - ctx.balance
		return row(
			string.format(T.ShortFormat, afterAmount(short, T)),
			{ button(Act.GetMoon, T.GetMoon, if main then ROLE.SpendMain else ROLE.SpendRing) }
		)
	end
	return row(T.ForYou, { buyButton(item, T, main) }, true)
end

local function browseRows(
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words,
	listOpen: boolean
): { MoonPaneRules.Row }
	local rows: { MoonPaneRules.Row } = {}
	local staffEquip = ctx.staff and not item.owned and item.equippable == true
	if staffEquip then
		local r = equipRow(item, T)
		r.label = T.ForStaff
		add(rows, r)
	end
	add(rows, forYou(item, ctx, T, not staffEquip and not listOpen))
	add(rows, giftRow(item, ctx, T, T.ForSomeoneHere, listOpen))
	return rows
end

-- a pack's price row at its right: the balance, then the balance with the pack's MOON (States O); nil for the rest
local function becomes(item: MoonPaneRules.PaneItem, ctx: MoonPaneRules.Ctx, T: MoonRules.Words): string?
	local adds = item.adds
	if adds == nil then
		return nil
	end
	return string.format(T.BecomesFormat, balance(ctx.balance, T), balance(ctx.balance + adds, T))
end

local function priceRow(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words
): MoonPaneRules.PriceRow?
	if item.price == nil then
		return nil
	elseif item.owned and item.kind == Kind.Item then
		return { words = T.Owned, dim = false, right = T.AlsoInOwned }
	elseif item.kind == Kind.Pass and m.phase == Phase.Browse then
		-- a pass's price row carries BUY R$ n, or NOT ON SALE YET at its right (the Store board, StoreToday)
		local buy = if item.saleable then buyButton(item, T, true) else nil
		return {
			words = priceWords(item, T),
			dim = not item.saleable,
			right = if item.saleable then nil else T.NotOnSale,
			button = buy,
		}
	elseif not isMoon(item) then
		return {
			words = priceWords(item, T),
			dim = not item.saleable,
			right = if m.phase == Phase.Waiting then T.RobloxConfirms else becomes(item, ctx, T),
		}
	end
	return { words = priceWords(item, T), dim = false, right = string.format(T.YouHaveFormat, balance(ctx.balance, T)) }
end

-- the confirm's rows (A, G): the question on its own row (a gift's @username under it), the LEAVES line on its own
-- (a MOON spend: 9,999,999 MOON LEAVES 9,987,499 beside CONFIRM would not fit the pane), then CANCEL and CONFIRM with its
-- price at the row's right end (PhoneConfirm's order)
local function confirmRows(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words
): { MoonPaneRules.Row }
	local to = m.recipient
	local q = if to ~= nil
		then string.format(T.QuestionGiftFormat, to.name)
		else string.format(T.QuestionBuyFormat, item.name)
	local question = row(q)
	question.strength = STRENGTH.Full
	question.user = if to ~= nil then string.format(T.UsernameFormat, to.user) else nil
	local rows = { question }
	if isMoon(item) and item.price ~= nil and to ~= nil then
		-- a gift's line names what it takes from the balance (States G)
		add(rows, bodyRow(string.format(T.GiftFromFormat, priceWords(item, T), balance(ctx.balance, T))))
	elseif isMoon(item) and item.price ~= nil then
		add(rows, bodyRow(leaves(ctx.balance, ctx.balance - item.price, T)))
	end
	local yes =
		button(Act.Confirm, string.format(T.SpendActionFormat, T.Confirm, priceWords(item, T)), spendRole(item, true))
	yes.confirm = true
	add(rows, row(nil, { button(Act.Cancel, T.Cancel, ROLE.Tertiary), yes }))
	return rows
end

local function waitingRows(
	m: MoonPaneRules.Machine,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words,
	pending: boolean
): { MoonPaneRules.Row }
	local label = if m.recipient ~= nil then T.ForSomeoneHere else T.ForYou
	if not pending then
		return { statusRow(label, T.Waiting) }
	end
	if ctx.now < m.since + m.V.PendingDelaySeconds then
		return { row(label) }
	end
	return { statusRow(label, T.Buying), bodyRow(T.PendingLine) }
end

local function failedRows(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	T: MoonRules.Words
): { MoonPaneRules.Row }
	local reason = if m.reason ~= nil then m.reason else NO_ANSWER
	local words = T[REASON_KEY .. reason]
	local retry = button(Act.TryAgain, spendWords(T.TryAgain, item, T), spendRole(item, true))
	return {
		row(T.DidntGoThrough, { retry }),
		bodyRow(if type(words) == "string" then words else T[REASON_KEY .. NO_ANSWER]),
	}
end

local function sentRows(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words
): { MoonPaneRules.Row }
	local to = m.recipient
	local sent = statusRow(string.format(T.SentToFormat, if to ~= nil then to.name else ""), T.Done)
	sent.strength = STRENGTH.Full
	sent.user = if to ~= nil then string.format(T.UsernameFormat, to.user) else nil
	local rows = { sent }
	if isMoon(item) and item.price ~= nil and m.before ~= nil then
		local before = m.before :: number
		add(rows, bodyRow(leaves(before, before - item.price, T)))
	end
	add(rows, giftRow(item, ctx, T, T.ForSomeoneElse, false))
	return rows
end

local function leftRows(m: MoonPaneRules.Machine, T: MoonRules.Words): { MoonPaneRules.Row }
	local to = m.recipient
	local gone = row(
		string.format(T.LeftFormat, if to ~= nil then to.name else ""),
		{ button(Act.PickAgain, T.PickAgain, ROLE.Secondary) }
	)
	gone.strength = STRENGTH.Full
	gone.user = if to ~= nil then string.format(T.UsernameFormat, to.user) else nil
	return { gone, bodyRow(T.NothingSpent) }
end

-- GIFT TO: each recipient's name over their @username with SEND; NO ONE HERE WITHOUT IT on its own row (the ITEM tier
-- at Rest, States H2) when none; WAITING at the heading's right while asked
local function giftList(m: MoonPaneRules.Machine, T: MoonRules.Words): MoonPaneRules.List
	local rows: { MoonPaneRules.Row } = {}
	local targets = m.targets
	if targets == nil then
		return { heading = T.GiftHeading, rows = rows, empty = T.Waiting }
	end
	for _, r in targets do
		local send = button(Act.Send, T.Send, ROLE.Secondary)
		send.target = r.id
		local line = row(r.name, { send })
		line.strength = STRENGTH.Full
		line.user = string.format(T.UsernameFormat, r.user)
		table.insert(rows, line)
	end
	if #rows == 0 then
		table.insert(rows, row(T.NoOneWithout)) -- an Item row at Rest with no button
	end
	return { heading = T.GiftHeading, rows = rows, empty = nil }
end

-- the focus target: the phase's main button, else the first button shown
local function focusOf(
	m: MoonPaneRules.Machine,
	rows: { MoonPaneRules.Row },
	list: MoonPaneRules.List?
): MoonPaneRules.Focus?
	local wants: MoonPaneRules.Act? = nil
	if m.phase == Phase.Confirm or m.phase == Phase.GiftConfirm then
		wants = Act.Confirm
	elseif m.phase == Phase.Failed then
		wants = Act.TryAgain
	elseif m.phase == Phase.Left then
		wants = Act.PickAgain
	elseif m.phase == Phase.GiftList and list ~= nil and #list.rows > 0 and #list.rows[1].buttons > 0 then
		local first = list.rows[1].buttons[1]
		return { act = first.act, target = first.target }
	end
	for _, r in rows do
		for _, b in r.buttons do
			if wants == nil or b.act == wants then
				return { act = b.act, target = b.target }
			end
		end
	end
	return nil
end

-- compact: the item's action rows (`actions`: browsing, GIFT TO open, just bought) as the parts of one cells row (the
-- Phone* boards: BUY GIFT, GET MOON and GIFT NEEDS MOON, BUY R$ n and VIEW PASS): a plain row without its label, a row
-- with compact words those words alone as its status, any other as it is; the other phases' rows stand as they are
local function compactRows(rows: { MoonPaneRules.Row }, actions: boolean): { MoonPaneRules.Row }
	if not actions or #rows == 0 then
		return rows
	end
	local shared = row(nil, {})
	shared.cells = true
	local parts: { MoonPaneRules.Row } = {}
	for _, r in rows do
		local part = table.clone(r)
		if r.compact ~= nil then
			part.label, part.status, part.compact = nil, r.compact, nil
		elseif r.plain then
			part.label = nil
		end
		table.insert(parts, part)
		for _, b in r.buttons do
			table.insert(shared.buttons, b)
		end
	end
	shared.parts = parts
	return { shared }
end

-- the pane's rows for the phase, and whether they are the item's action rows (browsing, GIFT TO open, just bought)
local function rowsOf(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words
): ({ MoonPaneRules.Row }, boolean)
	local phase = m.phase
	if phase == Phase.Confirm or phase == Phase.GiftConfirm then
		return confirmRows(m, item, ctx, T), false
	elseif phase == Phase.Pending or phase == Phase.Waiting then
		return waitingRows(m, ctx, T, phase == Phase.Pending), false
	elseif phase == Phase.Failed then
		return failedRows(m, item, T), false
	elseif phase == Phase.Sent then
		return sentRows(m, item, ctx, T), false
	elseif phase == Phase.Left then
		return leftRows(m, T), false
	elseif item.kind == Kind.Moment then
		return {}, false -- a moment's pane lists every moment, each row with its price and BUY (MoonPaneExtras, States L)
	elseif item.kind == Kind.Pass and not item.owned then
		return {}, false -- a pass's BUY stands on its price row (the Store board)
	end
	return browseRows(item, ctx, T, phase == Phase.GiftList), true
end

function MoonPaneView.view(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: MoonRules.Words,
	compact: boolean
): MoonPaneRules.View
	local phase: MoonPaneRules.Phase = if m.key == item.key then m.phase else Phase.Browse
	if m.key ~= item.key then
		MoonPaneRules.reset(m, item.key)
	end
	if phase == Phase.Bought and not item.owned then
		-- bought before State says so: D shows it owned at once
		local bought = table.clone(item)
		bought.owned = true
		item = bought
	end
	local mini = compact and phase == Phase.GiftList
	local rows: { MoonPaneRules.Row }, actions = {}, false
	if not mini then
		rows, actions = rowsOf(m, item, ctx, T)
	end
	local list = if phase == Phase.GiftList then giftList(m, T) else nil
	local noPrice = item.kind == Kind.Moment or (if compact then NO_PRICE_COMPACT else NO_PRICE_WIDE)[phase] == true
	local price = if noPrice then nil else priceRow(m, item, ctx, T)
	local focus = focusOf(m, rows, list)
	if focus == nil and price ~= nil and price.button ~= nil then
		focus = { act = price.button.act }
	end
	return {
		phase = phase,
		price = price,
		rows = if compact then compactRows(rows, actions) else rows,
		boxed = BOXED[phase] == true,
		list = list,
		focus = focus,
		mini = mini,
	}
end

function MoonPaneView.part(buttons: { MoonPaneRules.Button }): MoonPaneRules.Row
	return row(nil, buttons, true)
end

function MoonPaneView.previewHeight(item: MoonPaneRules.PaneItem, V: any): number
	return if item.kind == Kind.Item then V.PreviewHeight else V.StorePreviewHeight
end

MoonPaneView.priceWords = priceWords

function MoonPaneView.wordsWidth(words: string, width: number, D: any): number
	local own = HudLayout.estimateWidth(AmountRules.plain(words), D.ChipTextSize, D.TextAdvanceEstimate)
		+ 2 * D.ChipPaddingX
	return math.max(width, math.ceil(own))
end

function MoonPaneView.buttonWidth(b: MoonPaneRules.Button, V: any, D: any): number
	if b.confirm then
		return V.ConfirmWidth
	end
	local spend = b.role == ROLE.RobuxRing or b.role == ROLE.RobuxMain or b.act == Act.GetMoon
	return MoonPaneView.wordsWidth(b.words, if spend then V.SpendButtonWidth else V.MainButtonWidth, D)
end

function MoonPaneView.hint(pad: boolean, views: { string }, T: MoonRules.Words): { HintPart }
	if not pad then
		return { { cap = nil, words = T.DragToTurn } }
	end
	local parts: { HintPart } = { { cap = T.TurnCap, words = T.Turn } }
	if #views > 1 then
		table.insert(parts, { cap = T.ViewCap, words = table.concat(views, T.ViewsJoin) })
	end
	return parts
end

function MoonPaneView.letter(m: MoonPaneRules.Machine, item: MoonPaneRules.PaneItem, ctx: MoonPaneRules.Ctx): string
	local phase: MoonPaneRules.Phase = if m.key == item.key then m.phase else Phase.Browse
	local letters: { [MoonPaneRules.Phase]: string } = {
		[Phase.Confirm] = "A",
		[Phase.Waiting] = "C",
		[Phase.Bought] = "D",
		[Phase.GiftConfirm] = "G",
		[Phase.Pending] = "P",
		[Phase.Failed] = "Q",
		[Phase.Sent] = "R",
		[Phase.Left] = "S",
	}
	if letters[phase] ~= nil then
		return letters[phase]
	elseif phase == Phase.GiftList then
		return if m.targets ~= nil and #m.targets == 0 then "H2" else "F"
	elseif item.owned then
		return "D"
	elseif not item.saleable then
		return "E"
	elseif not affordable(item, ctx) then
		return "B"
	elseif ctx.staff and item.equippable == true then
		return "I"
	elseif not item.giftable and item.needsPass == true then
		return "H1"
	end
	return Phase.Browse
end
return table.freeze(MoonPaneView)
