--!strict
-- The MOON panel's item pane, the pure part (brief 61 S4; items 109, 110 and 123; the States board A to S, the Shop,
-- Owned and Phone* item boards; note n1 "Button roles", "Motion" and "Steps"): the pane's state machine and what each
-- state shows, on plain values with no Roblox API, so the offline test (studio/player/tests/moon_pane.luau) drives it
-- and MoonPane only draws. SHOP, OWNED and STORE share it through the panel's one MoonPane.
--   Phases (MoonPaneRules.Phase): Browse (the item as it stands: the States board's B short, E not on sale, H1 no GIFT
--   PASS, I staff, J and K by preview), Confirm (A: BUY became CONFIRM), Pending (P: a MOON spend sent, BUYING after
--   PendingDelaySeconds), Waiting (C: Roblox's prompt for a Robux spend), Bought (D), Failed (Q), GiftList (F, H2 when
--   nobody is left), GiftConfirm (G), Sent (R), Left (S).
--   MoonPaneRules.new(names, V) -> Machine     names: the request and answer names (Names); V: Kit.MoonPanel's timing
--   MoonPaneRules.reset(m, key)                 Browse on item `key` (nil: no item), everything else dropped
--   MoonPaneRules.press(m, act, item, ctx, target?) -> Effect?   a press on the pane's button `act` (Act): the phase
--       moves and the request or STORE hand-off to make is returned (nil: none). CONFIRM is ignored until
--       ConfirmGuardSeconds after it appeared; a press the phase has no button for is ignored
--   MoonPaneRules.back(m, now) -> boolean       B in the pane (the Focus board: B is CANCEL): a confirm steps back as
--       CANCEL does (A to Browse, G to GIFT TO), an open GIFT TO closes as GIFT does; false when the phase has no step
--       back, so B closes the panel
--   MoonPaneRules.answer(m, payload, item, ctx) -> boolean   a Result payload (ProfileResult's shape, already checked by
--       ProfileResult.valid): applied when it answers this item's request in flight; true when the phase changed
--   MoonPaneRules.tick(m, item, ctx) -> boolean  the clock's checks at ctx.now: a request unanswered after
--       BuyAnswerSeconds shows NoAnswer (or Bought when the item is owned by then); GiftTargets unanswered falls back to
--       ctx.others (m.fallback, so the caller warns); true when anything changed
--   MoonPaneRules.wake(m, now) -> number?        when the view next changes by the clock alone (BUYING's delay, a
--                                                timeout): the caller's one timer, never a poll
--   MoonPaneRules.left(m, userId) -> boolean     a player left: the confirm for them becomes Left (S); the list drops them
--   MoonPaneRules.force(m, phase, ctx, recipient?, reason?)   a Studio fixture's forced state (plan section 8)
--   MoonPaneRules.isMoon(item), MoonPaneRules.affordable(item, ctx) -> boolean   a MOON item; the player can pay for it
--   MoonPaneRules.line(look, kind, T) -> string?   the pane's line: the catalogue's look, or the kind's own words
-- What each state shows (the View, Row and Button below) is MoonPaneView's.
-- No answer: the Result remote answers every Buy, Gift, BuyRobux and GiftTargets the server applies or refuses, so the
-- clock covers only a request dropped unanswered (MoonPane's header names the three ways).
-- Types: Phase, Act, Kind, Currency, Store, PaneItem, Recipient, Ctx, Names, Timing, Machine (State), Answer, Effect,
-- Button, Row, View, Pane (MoonPane's handle, typed here so MoonLook's Draw can name it without a require cycle).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneRules. Mirror of studio/player/client/MoonPaneRules.luau in
-- the project folder.
local HudNames = require("./HudNames")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonRules = require("./MoonRules")
local MoonType = require("./MoonType")

export type Phase =
	"Browse"
	| "Confirm"
	| "Pending"
	| "Waiting"
	| "Bought"
	| "Failed"
	| "GiftList"
	| "GiftConfirm"
	| "Sent"
	| "Left"
export type Act =
	"Buy"
	| "Confirm"
	| "Cancel"
	| "Gift"
	| "Send"
	| "TryAgain"
	| "PickAgain"
	| "Equip"
	| "GetMoon"
	| "ViewPass"
export type Kind = "Item" | "Pass" | "Pack" | "Moment"
export type Currency = "Moon" | "Robux"
export type Store = "Packs" | "GiftPass"
export type EffectKind = "Request" | "Store"

local Phase: {
	Browse: Phase,
	Confirm: Phase,
	Pending: Phase,
	Waiting: Phase,
	Bought: Phase,
	Failed: Phase,
	GiftList: Phase,
	GiftConfirm: Phase,
	Sent: Phase,
	Left: Phase,
} =
	table.freeze({
		Browse = "Browse" :: Phase,
		Confirm = "Confirm" :: Phase,
		Pending = "Pending" :: Phase,
		Waiting = "Waiting" :: Phase,
		Bought = "Bought" :: Phase,
		Failed = "Failed" :: Phase,
		GiftList = "GiftList" :: Phase,
		GiftConfirm = "GiftConfirm" :: Phase,
		Sent = "Sent" :: Phase,
		Left = "Left" :: Phase,
	})
local Act: {
	Buy: Act,
	Confirm: Act,
	Cancel: Act,
	Gift: Act,
	Send: Act,
	TryAgain: Act,
	PickAgain: Act,
	Equip: Act,
	GetMoon: Act,
	ViewPass: Act,
} =
	table.freeze({
		Buy = "Buy" :: Act,
		Confirm = "Confirm" :: Act,
		Cancel = "Cancel" :: Act,
		Gift = "Gift" :: Act,
		Send = "Send" :: Act,
		TryAgain = "TryAgain" :: Act,
		PickAgain = "PickAgain" :: Act,
		Equip = "Equip" :: Act,
		GetMoon = "GetMoon" :: Act,
		ViewPass = "ViewPass" :: Act,
	})
local Kind: { Item: Kind, Pass: Kind, Pack: Kind, Moment: Kind } = table.freeze({
	Item = "Item" :: Kind,
	Pass = "Pass" :: Kind,
	Pack = "Pack" :: Kind,
	Moment = "Moment" :: Kind,
})
local Currency: { Moon: Currency, Robux: Currency } =
	table.freeze({ Moon = "Moon" :: Currency, Robux = "Robux" :: Currency })
local StoreTarget: { Packs: Store, GiftPass: Store } =
	table.freeze({ Packs = "Packs" :: Store, GiftPass = "GiftPass" :: Store })
local EffectKind: { Request: EffectKind, Store: EffectKind } =
	table.freeze({ Request = "Request" :: EffectKind, Store = "Store" :: EffectKind })
-- a failed answer's reason the pane names itself: the server never answered
local NO_ANSWER = "NoAnswer"
-- the Kit.MoonPanel key prefix of a failed answer's line (Reason_<reason>)
local REASON_KEY = "Reason_"
-- the kinds of preview whose pane line is Kit.MoonPanel's KindLine_<kind>, not the catalogue's look
local KIND_LINE_KEY = "KindLine_"

-- an item as the pane shows it (plan section 5.5). price is MOON or Robux by `currency`, nil where the pane shows no
-- price row (OWNED). saleable: it can be bought now (a Robux item with a product id). giftable: GIFT shows (the kind
-- can be gifted, the player's policy allows it, a premium item's GIFT PASS is held or STAFF). needsPass: a premium
-- gift the GIFT PASS would allow (H1: VIEW PASS). equippable and equipWord: EQUIP's row (ON ME, AT YOUR TABLE).
-- slot: the item's catalogue slot (Equip's argument); slotWord the tag beside its name; from the gift's tag (OWNED).
export type PaneItem = {
	key: string,
	kind: Kind,
	name: string,
	slot: string?,
	slotWord: string,
	line: string?,
	price: number?,
	priceText: string?,
	currency: Currency,
	owned: boolean,
	worn: boolean,
	saleable: boolean,
	giftable: boolean,
	needsPass: boolean?,
	equippable: boolean?,
	equipWord: string?,
	from: string?,
	isNew: boolean?,
	preview: MoonPreviewRules.Spec?,
	extras: unknown?,
	adds: number?, -- the MOON a pack adds (its price row reads what the balance becomes)
	perks: { string }?, -- a pass's perks, BODY lines under its line (the VIP pass)
}
-- a player a gift can go to: their UserId, DisplayName and username
export type Recipient = { id: number, name: string, user: string }
-- what the pane reads of the world: the clock, the player's balance, STAFF, and the other players here (the gift
-- list's fallback and the names of GiftTargets' ids)
export type Ctx = { now: number, balance: number, staff: boolean, others: { Recipient } }
-- the requests' and answers' names: Kit.Profile.Actions, ProfileResult.Names.GiftTargets, Kit.Store.Kinds,
-- ProfileResult.Status
export type Names = {
	actions: { Buy: string, Gift: string, Equip: string, BuyRobux: string },
	giftTargets: string,
	kinds: { [string]: string },
	status: { Pending: string, Ok: string, Failed: string, Sent: string, Left: string },
	reason: { [string]: string },
}
-- Kit.MoonPanel's timing, seconds
export type Timing = { ConfirmGuardSeconds: number, PendingDelaySeconds: number, BuyAnswerSeconds: number }
export type Machine = {
	names: Names,
	V: Timing,
	phase: Phase,
	key: string?,
	since: number, -- when the phase began
	guardUntil: number, -- CONFIRM takes no press before this
	action: string?, -- the request in flight's action (answers to anything else are not this pane's)
	deadline: number?, -- when the request in flight times out; nil once answered (Pending) or settled
	asking: boolean, -- GiftTargets in flight
	askDeadline: number?,
	targets: { Recipient }?, -- the GIFT TO list (nil while asking)
	fallback: boolean, -- the list is every other player here: GiftTargets never answered
	recipient: Recipient?, -- the gift's recipient (G, its Pending or Waiting, R, S)
	reason: string?, -- Failed's reason (a ProfileResult.Reason or NoAnswer)
	before: number?, -- the balance at the spend's CONFIRM (R's LEAVES line)
}
export type State = Machine
-- a Result payload (ProfileResult.Payload's shape)
export type Answer = {
	action: string,
	status: string,
	item: string?,
	kind: string?,
	recipient: number?,
	reason: string?,
	targets: { number }?,
}
-- what a press asks of the runtime: a request (draw.send(action, a, b, c)) or STORE opened at `target`
export type Effect = {
	kind: EffectKind,
	action: string?,
	a: string?,
	b: (string | number)?,
	c: number?,
	target: Store?,
}
-- a button: its act, words, role (HudNames.ButtonRole), lit (a Secondary's full ring: GIFT open, WORN), confirm (its
-- width is ConfirmWidth, else MainButtonWidth or its words' own when wider) and target (SEND's user id)
export type Button = {
	act: Act,
	words: string,
	role: HudNames.ButtonRole,
	lit: boolean,
	confirm: boolean,
	target: number?,
}
-- a row: its words at the left on `tier` (default Item at Rest), a player's @username after them, a status word at the
-- right (Tag) or its buttons there. Compact (the Phone* boards), the item's action rows share one row (cells): each
-- one of its `parts`, a cell of at least Kit.MoonPanel.CompactActionCells equal cells (MoonPaneCompact.cellCount), a
-- plain row (FOR YOU, FOR SOMEONE HERE, FOR STAFF) without its label, a row with compact words showing them alone as its
-- status (GIFT NEEDS MOON in place of FOR SOMEONE HERE and NEEDS MOON), any other with its label; `buttons` is every
-- part's buttons
export type Row = {
	label: string?,
	compact: string?,
	tier: MoonType.Tier,
	strength: MoonType.Strength,
	user: string?,
	status: string?,
	buttons: { Button },
	plain: boolean,
	cells: boolean?,
	parts: { Row }?,
}
-- the price row: the price (dim: not on sale), and at its right words or a button (a pass's BUY R$ n)
export type PriceRow = { words: string, dim: boolean, right: string?, button: Button? }
-- GIFT TO: its heading, its rows, and WAITING at the heading's right while the list is asked for (empty)
export type List = { heading: string, rows: { Row }, empty: string? }
export type Focus = { act: Act, target: number? }
-- boxed: the rows stand in the highlight box (the confirm, SENT, LEFT; the GIFT TO list always does); mini: compact
-- GIFT TO, its mini item row in place of the preview and the name's row (PhoneGift)
export type View = {
	phase: Phase,
	price: PriceRow?,
	rows: { Row },
	boxed: boolean,
	list: List?,
	focus: Focus?,
	mini: boolean,
}
-- how a pane is shown: back, the compact view's BACK (in the preview, or in GIFT TO's mini item row) when nothing in the
-- pane steps back first; fit, the pane as tall as its rows (the Tablet's open item, the slot's rows under it)
export type ShowOptions = { back: (() -> ())?, fit: boolean? }
-- the pane as MoonPane makes it (plan section 5.5)
export type Pane = {
	show: (item: PaneItem, into: Frame, opts: ShowOptions?) -> (),
	state: () -> Machine,
	back: () -> boolean,
	clear: () -> (),
}

local MoonPaneRules = {}

MoonPaneRules.Phase = Phase
MoonPaneRules.Act = Act
MoonPaneRules.Kind = Kind
MoonPaneRules.Currency = Currency
MoonPaneRules.Store = StoreTarget
MoonPaneRules.EffectKind = EffectKind
MoonPaneRules.NoAnswer = NO_ANSWER
MoonPaneRules.ReasonKey = REASON_KEY

-- ---------------------------------------------------------------- the machine

local function enter(m: Machine, phase: Phase, now: number)
	m.phase, m.since = phase, now
end

function MoonPaneRules.new(names: Names, V: Timing): Machine
	return {
		names = names,
		V = V,
		phase = Phase.Browse,
		key = nil,
		since = 0,
		guardUntil = 0,
		action = nil,
		deadline = nil,
		asking = false,
		askDeadline = nil,
		targets = nil,
		fallback = false,
		recipient = nil,
		reason = nil,
		before = nil,
	}
end

function MoonPaneRules.reset(m: Machine, key: string?)
	m.phase, m.key, m.since, m.guardUntil = Phase.Browse, key, 0, 0
	m.action, m.deadline, m.asking, m.askDeadline = nil, nil, false, nil
	m.targets, m.fallback, m.recipient, m.reason, m.before = nil, false, nil, nil, nil
end

local function isMoon(item: PaneItem): boolean
	return item.currency == Currency.Moon
end

local function affordable(item: PaneItem, ctx: Ctx): boolean
	return not isMoon(item) or (item.price ~= nil and ctx.balance >= item.price)
end
MoonPaneRules.isMoon = isMoon
MoonPaneRules.affordable = affordable

-- a request in flight: its answer awaited until BuyAnswerSeconds from now
local function request(m: Machine, ctx: Ctx, action: string, a: string?, b: (string | number)?, c: number?): Effect
	m.action, m.deadline = action, ctx.now + m.V.BuyAnswerSeconds
	return { kind = EffectKind.Request, action = action, a = a, b = b, c = c }
end

-- the Robux kind BuyRobux and GiftTargets name (Kit.Store.Kinds)
local function storeKind(m: Machine, item: PaneItem): string
	return m.names.kinds[item.kind]
end

-- GIFT TO opened: the list asked for (GiftTargets), empty until it answers
local function openList(m: Machine, item: PaneItem, ctx: Ctx): Effect
	enter(m, Phase.GiftList, ctx.now)
	m.targets, m.fallback, m.recipient, m.asking = nil, false, nil, true
	m.askDeadline = ctx.now + m.V.BuyAnswerSeconds
	local kind = if isMoon(item) then nil else storeKind(m, item)
	return { kind = EffectKind.Request, action = m.names.giftTargets, a = item.key, b = kind }
end

-- BUY: a MOON item goes to CONFIRM; a Robux one opens Roblox's prompt (its own confirm)
local function buy(m: Machine, item: PaneItem, ctx: Ctx): Effect?
	if not item.saleable or item.owned or not affordable(item, ctx) then
		return nil
	end
	if isMoon(item) then
		enter(m, Phase.Confirm, ctx.now)
		m.guardUntil = ctx.now + m.V.ConfirmGuardSeconds
		return nil
	end
	enter(m, Phase.Waiting, ctx.now)
	m.recipient = nil
	return request(m, ctx, m.names.actions.BuyRobux, storeKind(m, item), item.key)
end

-- CONFIRM (after its guard): the MOON buy, or the gift to the confirmed recipient (MOON, or Roblox's prompt)
local function confirm(m: Machine, item: PaneItem, ctx: Ctx): Effect?
	if ctx.now < m.guardUntil then
		return nil
	end
	local A, to = m.names.actions, m.recipient
	m.before = ctx.balance
	if m.phase == Phase.Confirm then
		enter(m, Phase.Pending, ctx.now)
		return request(m, ctx, A.Buy, item.key)
	elseif to ~= nil and isMoon(item) then
		enter(m, Phase.Pending, ctx.now)
		return request(m, ctx, A.Gift, item.key, to.id)
	elseif to ~= nil then
		enter(m, Phase.Waiting, ctx.now)
		return request(m, ctx, A.BuyRobux, storeKind(m, item), item.key, to.id)
	end
	return nil
end

-- the recipient `target` from the list
local function pick(m: Machine, target: number?, ctx: Ctx): Effect?
	local targets: { Recipient } = if m.targets ~= nil then m.targets else {}
	for _, r in targets do
		if r.id == target then
			m.recipient = r
			enter(m, Phase.GiftConfirm, ctx.now)
			m.guardUntil = ctx.now + m.V.ConfirmGuardSeconds
			return nil
		end
	end
	return nil
end

local function equip(m: Machine, item: PaneItem): Effect?
	if item.slot == nil or item.equippable ~= true then
		return nil
	end
	return {
		kind = EffectKind.Request,
		action = m.names.actions.Equip,
		a = item.slot,
		b = if item.worn then nil else item.key,
	}
end

-- a step back from the phase: a confirm as CANCEL takes it (A to Browse, G to the list), the GIFT TO list closed as
-- GIFT closes it; false when the phase has none
local function stepBack(m: Machine, now: number): boolean
	local phase = m.phase
	if phase == Phase.Confirm then
		enter(m, Phase.Browse, now)
	elseif phase == Phase.GiftConfirm then
		enter(m, Phase.GiftList, now)
		m.recipient = nil
	elseif phase == Phase.GiftList then
		enter(m, Phase.Browse, now)
		m.asking, m.targets = false, nil
	else
		return false
	end
	return true
end

-- the presses each phase takes: Act -> what it does
local function pressIn(m: Machine, act: Act, item: PaneItem, ctx: Ctx, target: number?): Effect?
	local phase = m.phase
	if act == Act.Equip then
		return equip(m, item)
	elseif act == Act.GetMoon then
		return { kind = EffectKind.Store, target = StoreTarget.Packs }
	elseif act == Act.ViewPass then
		return { kind = EffectKind.Store, target = StoreTarget.GiftPass }
	elseif act == Act.Buy and (phase == Phase.Browse or phase == Phase.GiftList or phase == Phase.Bought) then
		return buy(m, item, ctx)
	elseif act == Act.Gift and phase == Phase.GiftList then
		stepBack(m, ctx.now)
		return nil
	elseif act == Act.Gift and (phase == Phase.Browse or phase == Phase.Bought or phase == Phase.Sent) then
		return if item.giftable then openList(m, item, ctx) else nil
	elseif act == Act.Send and phase == Phase.GiftList then
		return pick(m, target, ctx)
	elseif act == Act.Confirm and (phase == Phase.Confirm or phase == Phase.GiftConfirm) then
		return confirm(m, item, ctx)
	elseif act == Act.Cancel and (phase == Phase.Confirm or phase == Phase.GiftConfirm) then
		stepBack(m, ctx.now)
	elseif act == Act.PickAgain and phase == Phase.Left then
		return openList(m, item, ctx)
	elseif act == Act.TryAgain and phase == Phase.Failed then
		if m.recipient ~= nil then
			return openList(m, item, ctx)
		end
		enter(m, Phase.Browse, ctx.now)
		return buy(m, item, ctx)
	end
	return nil
end

function MoonPaneRules.back(m: Machine, now: number): boolean
	return stepBack(m, now)
end

function MoonPaneRules.press(m: Machine, act: Act, item: PaneItem, ctx: Ctx, target: number?): Effect?
	if m.key ~= item.key then
		MoonPaneRules.reset(m, item.key)
	end
	return pressIn(m, act, item, ctx, target)
end

-- ---------------------------------------------------------------- answers and the clock

-- a failed answer: a reason the item's own facts show goes back to Browse (Short: B; NoGiftPass: H1; Owned: D's
-- OWNED; Cancelled: Roblox's prompt closed, nothing to say); a gift's refusals stay with the gift; the rest is Q
local function failed(m: Machine, reason: string, ctx: Ctx)
	local R = m.names.reason
	m.action, m.deadline = nil, nil
	if reason == R.Cancelled then
		enter(m, if m.recipient ~= nil then Phase.GiftConfirm else Phase.Browse, ctx.now)
		return
	end
	if m.recipient == nil and (reason == R.Short or reason == R.Owned or reason == R.NoGiftPass) then
		enter(m, Phase.Browse, ctx.now)
		return
	end
	m.reason = reason
	enter(m, Phase.Failed, ctx.now)
end

local function targetsAnswer(m: Machine, a: Answer, ctx: Ctx): boolean
	if not m.asking then
		return false
	end
	m.asking, m.askDeadline = false, nil
	if a.status ~= m.names.status.Ok then
		failed(m, if a.reason ~= nil then a.reason else NO_ANSWER, ctx)
		return true
	end
	local list: { Recipient } = {}
	local ids: { number } = if a.targets ~= nil then a.targets else {}
	for _, id in ids do
		for _, r in ctx.others do
			if r.id == id then
				table.insert(list, r)
			end
		end
	end
	m.targets, m.fallback = list, false
	return true
end

function MoonPaneRules.answer(m: Machine, a: Answer, item: PaneItem, ctx: Ctx): boolean
	if a.item ~= item.key or m.key ~= item.key then
		return false
	end
	if a.action == m.names.giftTargets then
		return targetsAnswer(m, a, ctx)
	end
	if a.action ~= m.action then
		return false
	end
	local S = m.names.status
	if a.status == S.Pending then
		m.deadline = nil -- a prompt open or a gift held for its save: no clock
		return false
	elseif a.status == S.Ok then
		m.action, m.deadline = nil, nil
		enter(m, if item.kind == Kind.Item or item.kind == Kind.Pass then Phase.Bought else Phase.Browse, ctx.now)
	elseif a.status == S.Sent then
		m.action, m.deadline = nil, nil
		enter(m, Phase.Sent, ctx.now)
	elseif a.status == S.Left then
		m.action, m.deadline = nil, nil
		enter(m, Phase.Left, ctx.now)
	elseif a.status == S.Failed then
		failed(m, if a.reason ~= nil then a.reason else NO_ANSWER, ctx)
	else
		return false
	end
	return true
end

function MoonPaneRules.tick(m: Machine, item: PaneItem, ctx: Ctx): boolean
	local changed = false
	if m.asking and m.askDeadline ~= nil and ctx.now >= m.askDeadline then
		m.asking, m.askDeadline, m.targets, m.fallback = false, nil, ctx.others, true
		changed = true
	end
	if m.deadline ~= nil and ctx.now >= m.deadline then
		if m.recipient == nil and item.owned then
			m.action, m.deadline = nil, nil
			enter(m, Phase.Bought, ctx.now)
		else
			failed(m, NO_ANSWER, ctx)
		end
		changed = true
	end
	return changed
end

function MoonPaneRules.wake(m: Machine, now: number): number?
	local best: number? = nil
	local function consider(t: number?)
		if t ~= nil and t > now and (best == nil or t < best) then
			best = t
		end
	end
	if m.phase == Phase.Pending then
		consider(m.since + m.V.PendingDelaySeconds)
	end
	consider(m.deadline)
	consider(m.askDeadline)
	return best
end

function MoonPaneRules.left(m: Machine, userId: number): boolean
	local to = m.recipient
	if m.phase == Phase.GiftConfirm and to ~= nil and to.id == userId then
		enter(m, Phase.Left, m.since)
		return true
	end
	if m.targets == nil then
		return false
	end
	local kept: { Recipient } = {}
	for _, r in m.targets do
		if r.id ~= userId then
			table.insert(kept, r)
		end
	end
	local changed = #kept ~= #m.targets
	m.targets = kept
	return changed and m.phase == Phase.GiftList
end

function MoonPaneRules.force(m: Machine, phase: Phase, ctx: Ctx, recipient: Recipient?, reason: string?)
	m.recipient, m.reason = recipient, reason
	if phase == Phase.GiftList then
		m.targets, m.asking = ctx.others, false
	end
	enter(m, phase, ctx.now)
	m.guardUntil = ctx.now
end

-- ---------------------------------------------------------------- words

-- the pane's line: the catalogue's look, or the kind's own words (a dance, an emote, a title)
function MoonPaneRules.line(look: string?, kind: MoonPreviewRules.Kind?, T: MoonRules.Words): string?
	local own = if kind ~= nil then T[KIND_LINE_KEY .. kind] else nil
	if type(own) == "string" then
		return own
	end
	return if look ~= nil then string.upper(look) else nil
end

return table.freeze(MoonPaneRules)
