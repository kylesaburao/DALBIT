--!strict
-- The MOON item pane, what each state shows (brief 61 items 170, 171, 175 to 177 and 179; the item states of the
-- approved boards docs/detail-notes/61/moon-ui Shop, PhoneItem, PhoneShort and Tablet; docs/ui-spec/moonlight-hud/
-- components.md section 6, "the MOON item pane"): MoonPaneRules' machine read into the house components' specs, on
-- plain values with no Roblox API, so the offline test (studio/player/tests/moon_item_pane.luau) drives it and the
-- pane's Fusion tree only reads it. One general rule per block, never a list of cases:
--   - the PaneHeader: the item's name with its slot word as the META tag; while a spend is asked or sent the question
--     in its place (BUY <NAME>?, or GIFT TO <NAME>? with the recipient's @username as the tag);
--   - the body: the preview (a gift's GIFT FROM tag on its corner), GIFT TO's ListRows in its place, or a moment's
--     queue in its place;
--   - the PriceBlock: the price (a VALUE Amount, dimmed while it can't be bought) and one META line: LEFT and the
--     balance after a MOON confirm, NEED and the shortfall while short, YOU HAVE and the balance once a spend has
--     settled, BECOMES and the balance with a pack, or a status word (OWNED, WORN, FULL);
--   - the ActionStack, ItemStackSlots rows at most: the top slot is the state's main action or its Notice, the bottom
--     slot GIFT, its stand-in (VIEW PASS; a moment's FREE, the VIP's daily confetti) or the Notice's follow-up; a
--     pair is two halves, the keep or back-out (CANCEL) on the left; at most one filled button; every button is a
--     Button spec without its press (the act and target the glue presses).
--   MoonItemPaneView.view(m, item, ctx, T) -> View   the pane's specs for the machine's phase (MoonPaneRules.Phase) on
--       this item: header, body, price (nil: no price and no META line; a held pass shows OWNED alone), stack and
--       focus (the button or list row the gamepad's selection lands on; nil: none in the pane)
--   MoonItemPaneView.buttons(view) -> { Button }   every button of the view's stack, top to bottom and left to right
-- T is Kit.MoonPanel's words (Words below). The machine, its phases, acts and the item are MoonPaneRules'.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonItemPaneView. Mirror of studio/player/client/MoonItemPaneView.luau
-- in the project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")
local MoonPaneRules = require("./MoonPaneRules")
local MoonStoreRules = require("./MoonStoreRules")

local Phase, Act, Kind = MoonPaneRules.Phase, MoonPaneRules.Act, MoonPaneRules.Kind
local Role, BState, Tier = HudNames.Role, HudNames.ButtonState, HudNames.Tier
local Notice, Pick, Currency = HudNames.NoticeKind, HudNames.PickState, HudNames.Currency
local isMoon, affordable = MoonPaneRules.isMoon, MoonPaneRules.affordable

-- Kit.MoonPanel's words the pane reads
export type Words = {
	Buy: string,
	Gift: string,
	Send: string,
	Cancel: string,
	Confirm: string,
	Equip: string,
	Worn: string,
	Owned: string,
	GetMoon: string,
	ViewPass: string,
	TryAgain: string,
	PickAgain: string,
	NotOnSale: string,
	DidntGoThrough: string,
	SentToFormat: string,
	LeftFormat: string,
	Bought: string,
	NoOneHere: string,
	GiftHeading: string,
	QuestionBuyFormat: string,
	QuestionGiftFormat: string,
	UsernameFormat: string,
	Need: string,
	BalanceLeft: string,
	YouHave: string,
	Becomes: string,
	ItemStackSlots: number,
	StoreFree: string,
}

-- a Button's spec without its press: what the glue presses (act, target) and how it looks (HudTypes.ButtonSpec's
-- role, main, words, Robux price and state)
export type Button = {
	act: MoonPaneRules.Act,
	target: number?,
	role: HudNames.Role,
	main: boolean,
	text: string,
	price: HudTypes.AmountSpec?,
	state: HudNames.ButtonState,
}
export type RowKind = "One" | "Pair" | "Notice"
-- an ActionStack row (HudTypes.StackRow's shape with this pane's Button): One a Stack button, Pair two halves (keep on
-- the left), Notice a result in the slot
export type Row = { kind: RowKind, button: Button?, keep: Button?, commit: Button?, notice: HudTypes.NoticeSpec? }
export type MetaKind = "Left" | "Need" | "Have" | "Becomes" | "Status"
-- the PriceBlock's META line: its word, then an amount (Left, Need, Have, Becomes) or the word alone (Status)
export type Meta = { kind: MetaKind, word: string, amount: HudTypes.AmountSpec? }
export type Price = { price: HudTypes.AmountSpec?, meta: Meta? } -- no price: the META line alone (a held pass)
-- the PaneHeader's TITLE and META tag; tagTyped: the tag is a username, kept in its own case
export type Header = { title: string, tag: string?, tagTyped: boolean }
export type BodyKind = "Preview" | "List" | "Queue"
-- a GIFT TO row (a ListRow): the recipient's UserId, DisplayName (kept in its own case) and @username
export type ListRow = { id: number, name: string, detail: string, state: HudNames.PickState }
-- the body: the preview (tag: a gift's GIFT FROM words on its corner), GIFT TO's list (its heading; rows nil while the
-- list is asked for; empty, the Notice in the list's place when nobody can take it) or a moment's queue (rows: each
-- waiting moment and its buyer, ids their places in the queue)
export type Body = {
	kind: BodyKind,
	tag: string?,
	heading: string?,
	rows: { ListRow }?,
	empty: HudTypes.NoticeSpec?,
}
-- where the gamepad's selection lands: a stack button (act, target) or a list row (row)
export type Focus = { act: MoonPaneRules.Act?, target: number?, row: number? }
export type View = {
	phase: MoonPaneRules.Phase,
	header: Header,
	body: Body,
	price: Price?,
	stack: { Row },
	focus: Focus?,
}

local RowKind: { One: RowKind, Pair: RowKind, Notice: RowKind } =
	table.freeze({ One = "One" :: RowKind, Pair = "Pair" :: RowKind, Notice = "Notice" :: RowKind })
local MetaKind: { Left: MetaKind, Need: MetaKind, Have: MetaKind, Becomes: MetaKind, Status: MetaKind } = table.freeze({
	Left = "Left" :: MetaKind,
	Need = "Need" :: MetaKind,
	Have = "Have" :: MetaKind,
	Becomes = "Becomes" :: MetaKind,
	Status = "Status" :: MetaKind,
})
local BodyKind: { Preview: BodyKind, List: BodyKind, Queue: BodyKind } =
	table.freeze({ Preview = "Preview" :: BodyKind, List = "List" :: BodyKind, Queue = "Queue" :: BodyKind })

-- a phase that shows the spend's question in the header and the confirm's pair in the stack (a spend asked or sent)
local function isAsking(phase: MoonPaneRules.Phase): boolean
	return phase == Phase.Confirm or phase == Phase.GiftConfirm or phase == Phase.Pending
end
-- a phase after a spend settled, whose META line reads the balance (YOU HAVE)
local function isSettled(phase: MoonPaneRules.Phase): boolean
	return phase == Phase.Failed or phase == Phase.Sent or phase == Phase.Left
end

local MoonItemPaneView = {}
MoonItemPaneView.RowKind = RowKind
MoonItemPaneView.MetaKind = MetaKind
MoonItemPaneView.BodyKind = BodyKind

-- ---------------------------------------------------------------- the parts

local function amount(currency: HudNames.Currency, value: number, tier: HudNames.Tier): HudTypes.AmountSpec
	return { currency = currency, value = value, tier = tier }
end

local function currencyOf(item: MoonPaneRules.PaneItem): HudNames.Currency
	return if isMoon(item) then Currency.Moon else Currency.Robux
end

local function button(act: MoonPaneRules.Act, text: string, role: HudNames.Role, main: boolean?): Button
	return { act = act, role = role, main = main == true, text = text, state = BState.Rest }
end

local function one(b: Button?): Row?
	return if b ~= nil then { kind = RowKind.One, button = b } else nil
end

local function pair(keep: Button, commit: Button): Row
	return { kind = RowKind.Pair, keep = keep, commit = commit }
end

local function notice(kind: HudNames.NoticeKind, text: string): Row
	return { kind = RowKind.Notice, notice = { kind = kind, text = text } }
end

-- the spend's role: SPEND for MOON, ROBUX for Robux
local function spendRole(item: MoonPaneRules.PaneItem): HudNames.Role
	return if isMoon(item) then Role.Spend else Role.Robux
end

-- a Robux spend's price after its words (BUY R$ 199, GIFT R$ 199); a MOON spend's words stand alone, its price in the
-- PriceBlock right above (item 179.3)
local function robuxPrice(item: MoonPaneRules.PaneItem): HudTypes.AmountSpec?
	if isMoon(item) or item.price == nil then
		return nil
	end
	return amount(Currency.Robux, item.price, Tier.Action)
end

local function buyButton(item: MoonPaneRules.PaneItem, T: Words, main: boolean): Button
	local b = button(Act.Buy, T.Buy, spendRole(item), main)
	b.price = robuxPrice(item)
	return b
end

-- the bottom slot: GIFT (unavailable while short of MOON), VIEW PASS without the GIFT PASS, nothing when it can't be
-- gifted at all
local function giftButton(item: MoonPaneRules.PaneItem, ctx: MoonPaneRules.Ctx, T: Words): Button?
	if not item.giftable then
		return if item.needsPass == true then button(Act.ViewPass, T.ViewPass, Role.Secondary) else nil
	end
	local b = button(Act.Gift, T.Gift, Role.Secondary)
	b.price = robuxPrice(item)
	if not affordable(item, ctx) then
		b.state = BState.Unavailable
	end
	return b
end

-- EQUIP the PRIMARY, or WORN a lit SECONDARY that takes it off; nil for what isn't worn
local function equipButton(item: MoonPaneRules.PaneItem, T: Words): Button?
	if item.equippable ~= true then
		return nil
	end
	if item.worn then
		local b = button(Act.Equip, T.Worn, Role.Secondary)
		b.state = BState.Lit
		return b
	end
	return button(Act.Equip, T.Equip, Role.Primary)
end

-- a moment's bottom slot: the VIP's daily confetti, FREE while it is ready (unavailable once used today); nil without
-- the VIP pass
local function freeButton(item: MoonPaneRules.PaneItem, T: Words): Button?
	local e = item.extras
	local free = if type(e) == "table" then (e :: MoonStoreRules.Extras).free else nil
	if free == nil then
		return nil
	end
	local b = button(Act.Free, T.StoreFree, Role.Secondary)
	if not free.ready then
		b.state = BState.Unavailable
	end
	return b
end

local function add(rows: { Row }, r: Row?)
	if r ~= nil then
		table.insert(rows, r)
	end
end

-- a STORE moment's word while it can't be bought (its row's status in the pane's extras: FULL, ECLIPSE ONLY); nil for
-- anything else, which reads NOT ON SALE YET
local function statusOf(item: MoonPaneRules.PaneItem): string?
	local e = item.extras
	if item.saleable or type(e) ~= "table" then
		return nil
	end
	local moments = (e :: MoonStoreRules.Extras).moments
	for _, r in (if moments ~= nil then moments else {}) :: { MoonStoreRules.MomentRow } do
		if r.key == item.key then
			return r.status
		end
	end
	return nil
end

-- ---------------------------------------------------------------- the stack per state

-- the item as it stands (browsing, GIFT TO's item, Roblox's prompt): the main action on top, the gift slot under it.
-- Ownership alone decides the main action, for every account: EQUIP only on an item owned, else BUY, or GET MOON
-- while short (components.md section 6's states rest, short, owned and worn)
local function standing(item: MoonPaneRules.PaneItem, ctx: MoonPaneRules.Ctx, T: Words): { Row }
	local rows: { Row } = {}
	local gift = giftButton(item, ctx, T)
	if item.owned then
		add(rows, one(equipButton(item, T)))
		add(rows, one(gift))
	elseif not item.saleable and statusOf(item) == nil then
		add(rows, notice(Notice.Info, T.NotOnSale))
	elseif not item.saleable then
		local buy = buyButton(item, T, true)
		buy.state = BState.Unavailable
		add(rows, one(buy))
		add(rows, one(freeButton(item, T)))
	elseif item.kind == Kind.Moment then
		add(rows, one(buyButton(item, T, true)))
		add(rows, one(freeButton(item, T)))
	elseif not affordable(item, ctx) then
		add(rows, one(button(Act.GetMoon, T.GetMoon, Role.Spend, true)))
		add(rows, one(gift))
	else
		add(rows, one(buyButton(item, T, true)))
		add(rows, one(gift))
	end
	return rows
end

-- the confirm's pair: CANCEL, then CONFIRM in the spend's filled role (no amount: the PriceBlock above carries it)
local function confirmPair(item: MoonPaneRules.PaneItem, T: Words, pending: boolean): Row
	local cancel = button(Act.Cancel, T.Cancel, Role.Secondary)
	local yes = button(Act.Confirm, T.Confirm, spendRole(item), true)
	if pending then
		cancel.state, yes.state = BState.Unavailable, BState.Pending
	end
	return pair(cancel, yes)
end

-- a spend in flight without a confirm (Roblox's prompt for a Robux buy): BUY pends, the rest takes no press
local function waiting(rows: { Row }): { Row }
	for _, r in rows do
		for _, b in { r.button, r.keep, r.commit } :: { Button? } do
			if b ~= nil then
				b.state = if b.act == Act.Buy then BState.Pending else BState.Unavailable
			end
		end
	end
	return rows
end

local function giftList(m: MoonPaneRules.Machine, item: MoonPaneRules.PaneItem, T: Words): { Row }
	local send = button(Act.Send, T.Send, spendRole(item), true)
	if m.chosen == nil then
		send.state = BState.Unavailable
	end
	return { pair(button(Act.Cancel, T.Cancel, Role.Secondary), send) }
end

local function recipientName(m: MoonPaneRules.Machine): string
	return if m.recipient ~= nil then m.recipient.name else ""
end

local function stackOf(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: Words
): { Row }
	local phase: MoonPaneRules.Phase = m.phase
	if isAsking(phase) then
		return { confirmPair(item, T, phase == Phase.Pending) }
	elseif phase == Phase.Waiting and m.recipient ~= nil then
		return { confirmPair(item, T, true) }
	elseif phase == Phase.Waiting then
		return waiting(standing(item, ctx, T))
	elseif phase == Phase.GiftList then
		return giftList(m, item, T)
	elseif phase == Phase.Bought then
		local rows = { notice(Notice.Done, T.Bought) }
		add(rows, one(equipButton(item, T)))
		return rows
	elseif phase == Phase.Failed then
		if m.recipient ~= nil and MoonPaneRules.isMoon(item) and not item.giftable then
			return { notice(Notice.Failed, T.DidntGoThrough) }
		end
		return {
			notice(Notice.Failed, T.DidntGoThrough),
			one(button(Act.TryAgain, T.TryAgain, spendRole(item), true)) :: Row,
		}
	elseif phase == Phase.Sent then
		local rows = { notice(Notice.Done, string.format(T.SentToFormat, recipientName(m))) }
		add(rows, one(giftButton(item, ctx, T)))
		return rows
	elseif phase == Phase.Left then
		local left = notice(Notice.Info, string.format(T.LeftFormat, recipientName(m)))
		if MoonPaneRules.isMoon(item) and not item.giftable then
			return { left }
		end
		return {
			left,
			one(button(Act.PickAgain, T.PickAgain, Role.Secondary)) :: Row,
		}
	end
	return standing(item, ctx, T)
end

-- ---------------------------------------------------------------- the header, body and price

local function headerOf(m: MoonPaneRules.Machine, item: MoonPaneRules.PaneItem, T: Words): Header
	local to = m.recipient
	local asking = isAsking(m.phase) or (m.phase == Phase.Waiting and to ~= nil)
	if asking and to ~= nil then
		return {
			title = string.format(T.QuestionGiftFormat, to.name),
			tag = string.format(T.UsernameFormat, to.user),
			tagTyped = true,
		}
	elseif asking then
		return { title = string.format(T.QuestionBuyFormat, item.name), tag = item.slotWord, tagTyped = false }
	end
	return { title = item.name, tag = item.slotWord, tagTyped = false }
end

-- a moment's queue as rows: each waiting moment's name and its buyer, in the queue's order (States L)
local function queueRows(item: MoonPaneRules.PaneItem): { ListRow }
	local rows: { ListRow } = {}
	local e = item.extras
	if type(e) ~= "table" then
		return rows
	end
	local queue = (e :: MoonStoreRules.Extras).queue
	for i, q in (if queue ~= nil then queue else {}) :: { MoonStoreRules.Queued } do
		table.insert(rows, { id = i, name = q.name, detail = q.buyer, state = Pick.Rest })
	end
	return rows
end

local function bodyOf(m: MoonPaneRules.Machine, item: MoonPaneRules.PaneItem, T: Words): Body
	if m.phase == Phase.GiftList then
		local targets = m.targets
		if targets == nil then
			return { kind = BodyKind.List, heading = T.GiftHeading }
		end
		local rows: { ListRow } = {}
		for _, r in targets do
			local state: HudNames.PickState = if r.id == m.chosen then Pick.Selected else Pick.Rest
			table.insert(
				rows,
				{ id = r.id, name = r.name, detail = string.format(T.UsernameFormat, r.user), state = state }
			)
		end
		local empty: HudTypes.NoticeSpec? = if #rows == 0 then { kind = Notice.Info, text = T.NoOneHere } else nil
		return { kind = BodyKind.List, heading = T.GiftHeading, rows = rows, empty = empty }
	elseif item.kind == Kind.Moment then
		return { kind = BodyKind.Queue, rows = queueRows(item) }
	end
	return { kind = BodyKind.Preview, tag = item.from }
end

local function meta(kind: MetaKind, word: string, value: number): Meta
	return { kind = kind, word = word, amount = amount(Currency.Moon, value, Tier.Meta) }
end

local function metaOf(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: Words,
	price: number
): Meta?
	local phase: MoonPaneRules.Phase = m.phase
	local moon, status = isMoon(item), statusOf(item)
	if moon and (isAsking(phase) or (phase == Phase.Waiting and m.recipient ~= nil)) then
		return meta(MetaKind.Left, T.BalanceLeft, ctx.balance - price)
	elseif moon and isSettled(phase) then
		return meta(MetaKind.Have, T.YouHave, ctx.balance)
	elseif item.owned or phase == Phase.Bought then
		return { kind = MetaKind.Status, word = if item.worn then T.Worn else T.Owned }
	elseif status ~= nil then
		return { kind = MetaKind.Status, word = status }
	elseif moon and not affordable(item, ctx) then
		return meta(MetaKind.Need, T.Need, price - ctx.balance)
	elseif item.adds ~= nil then
		return meta(MetaKind.Becomes, T.Becomes, ctx.balance + item.adds)
	end
	return nil
end

local function priceOf(m: MoonPaneRules.Machine, item: MoonPaneRules.PaneItem, ctx: MoonPaneRules.Ctx, T: Words): Price?
	local price = item.price
	if price == nil then
		local held = metaOf(m, item, ctx, T, 0)
		return if held ~= nil then { price = nil, meta = held } else nil
	end
	local shown = amount(currencyOf(item), price, Tier.Value)
	if not item.saleable and statusOf(item) == nil and not item.owned then
		shown.strength = HudNames.Strength.Dim
	end
	return { price = shown, meta = metaOf(m, item, ctx, T, price) }
end

-- ---------------------------------------------------------------- the view

local function pressable(b: Button): boolean
	return b.state == BState.Rest or b.state == BState.Lit
end

function MoonItemPaneView.buttons(v: View): { Button }
	local out: { Button } = {}
	for _, r in v.stack do
		for _, b in { r.button, r.keep, r.commit } :: { Button? } do
			if b ~= nil then
				table.insert(out, b)
			end
		end
	end
	return out
end

-- the confirm's CONFIRM, GIFT TO's first row, else the first button that takes a press, top to bottom
local function focusOf(v: View): Focus?
	if v.body.kind == BodyKind.List and v.body.rows ~= nil and #v.body.rows > 0 then
		return { row = 1 }
	end
	local first: Button? = nil
	for _, b in MoonItemPaneView.buttons(v) do
		if pressable(b) and b.act == Act.Confirm then
			return { act = b.act, target = b.target }
		elseif pressable(b) and first == nil then
			first = b
		end
	end
	return if first ~= nil then { act = first.act, target = first.target } else nil
end

function MoonItemPaneView.view(
	m: MoonPaneRules.Machine,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	T: Words
): View
	if m.key ~= item.key then
		MoonPaneRules.reset(m, item.key)
	end
	local shown = item
	if m.phase == Phase.Bought and not item.owned then
		-- bought before State says so: it shows owned at once
		shown = table.clone(item)
		shown.owned = true
	end
	local v: View = {
		phase = m.phase,
		header = headerOf(m, shown, T),
		body = bodyOf(m, shown, T),
		price = priceOf(m, shown, ctx, T),
		stack = stackOf(m, shown, ctx, T),
		focus = nil,
	}
	if #v.stack > T.ItemStackSlots then
		warn("MoonItemPaneView: a state with more rows than ItemStackSlots; the stack shows its first ones")
		local kept: { Row } = {}
		table.move(v.stack, 1, T.ItemStackSlots, 1, kept)
		v.stack = kept
	end
	v.focus = focusOf(v)
	return v
end

return table.freeze(MoonItemPaneView)
