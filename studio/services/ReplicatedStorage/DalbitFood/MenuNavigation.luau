--!strict
-- Pure dining presentation. Keep one State alongside MenuState and MenuBasket. Call open after
-- keepOpen/openAt (including a move), close on dismissal. Feed received/gifts to MenuState before
-- reading view or dispatching step. Capture view.session in callbacks. Only perform returned effects.
-- Order and gift answers always go through orderResult/giftResult, even after a close.
-- State: this module owns the current path, return cursors, draft and pending view identities.
-- MenuState owns the category, gift and server snapshots. MenuBasket owns quantities and order seqs.
local MenuBasket = require("./MenuBasket")
local MenuData = require("./MenuData")
local MenuState = require("./MenuState")
local MenuTabs = require("./MenuTabs")

local MenuNavigation = {}
export type Page = "Menu" | "Dish" | "Basket" | "Orders" | "Send" | "Tables" | "Confirm"
local P = table.freeze({
	Menu = "Menu" :: "Menu",
	Dish = "Dish" :: "Dish",
	Basket = "Basket" :: "Basket",
	Orders = "Orders" :: "Orders",
	Send = "Send" :: "Send",
	Tables = "Tables" :: "Tables",
	Confirm = "Confirm" :: "Confirm",
})
MenuNavigation.Page = P

local E = table.freeze({
	Pick = "Pick" :: "Pick",
	Category = "Category" :: "Category",
	Scroll = "Scroll" :: "Scroll",
	Back = "Back" :: "Back",
	Review = "Review" :: "Review",
	Orders = "Orders" :: "Orders",
	Send = "Send" :: "Send",
	More = "More" :: "More",
	Less = "Less" :: "Less",
	Remove = "Remove" :: "Remove",
	Submit = "Submit" :: "Submit",
	Order = "Order" :: "Order",
	Gift = "Gift" :: "Gift",
	Close = "Close" :: "Close",
})
MenuNavigation.Kind = E

export type Event =
	{ kind: "Pick", key: string }
	| { kind: "Category", key: string }
	| { kind: "Scroll", offset: number, key: string? }
	| { kind: "Back", ancestor: Page? }
	| { kind: "Review" | "Orders" | "Send" | "More" | "Less" | "Remove" | "Submit" }

export type Effect =
	{ kind: "Order", tableKey: string, items: MenuData.Basket, seq: number }
	| { kind: "Gift", tableKey: string, item: string }
	| { kind: "Close" }

type Cursor = { offset: number, key: string?, index: number? }
type Draft = { key: string, quantity: number, from: Page, original: number }
export type State = {
	menu: MenuState.State,
	basket: MenuBasket.Basket,
	items: { MenuData.Item },
	categories: { string },
	attribute: MenuData.Attribute?,
	session: number,
	page: Page?,
	cursors: { [string]: Cursor },
	draft: Draft?,
	menuCategory: string?,
	target: string?,
	order: { seq: number, items: MenuData.Basket }?,
	refused: boolean,
	giftRequest: { session: number, category: string, target: MenuState.Target }?,
	lostTarget: boolean,
}
export type Line = { item: MenuData.Item, quantity: number }
export type View = {
	session: number,
	page: Page,
	trail: { Page },
	selected: string?,
	scroll: number,
	track: MenuTabs.Track,
	dishes: { MenuData.Item },
	lines: { Line },
	orders: { MenuState.Entry }?,
	targets: { MenuState.Target },
	target: MenuState.Target?,
	gift: MenuState.Gift?,
	lostTarget: boolean,
	dish: MenuData.Item?,
	quantity: number?,
	canIncrease: boolean,
	canReview: boolean,
	canRemove: boolean,
	canSubmit: boolean,
	canSend: boolean,
	held: string?,
	pending: boolean,
	refused: boolean,
}

function MenuNavigation.new(
	menu: MenuState.State,
	basket: MenuBasket.Basket,
	items: { MenuData.Item },
	categories: { string },
	attribute: MenuData.Attribute?
): State
	return {
		menu = menu,
		basket = basket,
		items = items,
		categories = categories,
		attribute = attribute,
		session = 0,
		page = nil,
		cursors = {},
		draft = nil,
		menuCategory = nil,
		target = nil,
		order = nil,
		refused = false,
		giftRequest = nil,
		lostTarget = false,
	}
end

function MenuNavigation.close(s: State)
	s.page, s.draft, s.menuCategory, s.target = nil, nil, nil, nil
	s.order, s.refused, s.lostTarget = nil, false, false
	table.clear(s.cursors)
	MenuState.close(s.menu)
end

function MenuNavigation.open(s: State): number
	assert(s.menu.tableKey ~= nil, "MenuNavigation.open requires MenuState.openAt")
	s.session += 1
	s.page, s.draft, s.menuCategory, s.target = P.Menu, nil, nil, nil
	s.order, s.refused, s.lostTarget = nil, false, false
	table.clear(s.cursors)
	return s.session
end

-- Header ancestors, breadcrumb jumps and one-level Back all follow the same edges.
local parents: { [string]: Page } = {
	[P.Basket] = P.Menu,
	[P.Orders] = P.Menu,
	[P.Send] = P.Menu,
	[P.Tables] = P.Send,
	[P.Confirm] = P.Tables,
}
table.freeze(parents)

local function trail(s: State, page: Page): { Page }
	local path: { Page } = {}
	local parent: Page? = if s.draft ~= nil
		then s.draft.from
		elseif page == P.Confirm and s.giftRequest ~= nil then P.Menu
		else parents[page]
	while parent ~= nil do
		table.insert(path, 1, parent)
		parent = parents[parent]
	end
	return path
end

local function go(s: State, page: Page)
	if page ~= P.Confirm then
		s.target = nil
	end
	if page ~= P.Tables then
		s.lostTarget = false
	end
	if page == P.Send then
		MenuState.endGift(s.menu)
		MenuState.toggleSend(s.menu)
	elseif page == P.Menu and s.menuCategory ~= nil then
		MenuState.endGift(s.menu)
		MenuState.chooseCategory(s.menu, s.menuCategory)
		s.menuCategory = nil
	end
	s.page, s.draft = page, nil
end

local function targetOf(s: State, key: string?): MenuState.Target?
	for _, target in s.menu.targets do
		if target.key == key and target.seated > 0 then
			return target
		end
	end
	return nil
end

local function catalogue(s: State): (MenuTabs.Track, { MenuData.Item })
	local menu = s.menu
	local track = MenuTabs.track(s.items, s.categories, menu.place, s.attribute, menu.category)
	if track.chosen ~= menu.category then
		MenuState.chooseCategory(menu, track.chosen)
	end
	return track, MenuData.visible(s.items, track.chosen, menu.place, s.attribute)
end

local function reconcile(s: State, dishes: { MenuData.Item })
	local draft = s.draft
	if
		draft ~= nil
		and (
			s.basket.count(draft.key) ~= draft.original
			or (draft.from == P.Menu and MenuData.find(dishes, draft.key) == nil)
		)
	then
		go(s, draft.from)
	end
	if s.page == P.Basket and s.basket.isEmpty() and s.order == nil and not s.refused then
		go(s, P.Menu)
	end
	if s.menuCategory == nil or s.giftRequest ~= nil then
		return
	end
	local menu = s.menu
	if not menu.giftsOn then
		go(s, P.Menu)
	elseif s.page ~= P.Send and (menu.giftItem == nil or MenuData.find(dishes, menu.giftItem) == nil) then
		go(s, P.Send)
	elseif s.page == P.Confirm and targetOf(s, s.target) == nil then
		go(s, P.Tables)
		s.lostTarget = true
	end
end

local function cursorFor(s: State, page: Page): Cursor
	local cursor = s.cursors[page]
	if cursor == nil then
		cursor = { offset = 0, key = nil, index = nil }
		s.cursors[page] = cursor
	end
	return cursor
end

-- ID wins over position. A vanished row gives its old slot to its successor, or to
-- the last row at the end. No surviving row leaves selection with the heading.
local function restore(cursor: Cursor, keys: { string })
	local key = cursor.key
	if key == nil then
		return
	end
	local index = table.find(keys, key)
	if index == nil and cursor.index ~= nil and #keys > 0 then
		index = math.min(cursor.index, #keys)
	end
	cursor.index = index
	cursor.key = if index ~= nil then keys[index] else nil
end

local function rows(s: State, page: Page, dishes: { MenuData.Item }, orders: { MenuState.Entry }?): { Line }
	local lines: { Line } = {}
	local keys: { string } = {}
	for _, item in s.items do
		local quantity = if s.order ~= nil then s.order.items[item.key] else s.basket.count(item.key)
		if quantity ~= nil and quantity > 0 then
			table.insert(lines, { item = item, quantity = quantity })
			if page == P.Basket then
				table.insert(keys, item.key)
			end
		end
	end
	if page == P.Menu or page == P.Send then
		for _, item in dishes do
			table.insert(keys, item.key)
		end
	elseif page == P.Tables then
		for _, target in s.menu.targets do
			table.insert(keys, target.key)
		end
	elseif page == P.Orders and orders ~= nil then
		for _, order in orders do
			table.insert(keys, tostring(order.id))
		end
	end
	restore(cursorFor(s, page), keys)
	return lines
end

function MenuNavigation.view(s: State): View?
	local menu, basket = s.menu, s.basket
	local key = menu.tableKey
	if key == nil or s.page == nil then
		return nil
	end
	local track, dishes = catalogue(s)
	reconcile(s, dishes)
	if track.chosen ~= menu.category then
		track, dishes = catalogue(s)
	end
	local page: Page = s.page
	local draft, open = s.draft, MenuState.openHere(menu)
	local orders = menu.ordersAt[key]
	local lines = rows(s, page, dishes, orders)
	local cursor = cursorFor(s, page)
	local held = basket.held(open)
	local request = s.giftRequest
	local sending = request ~= nil and request.session == s.session
	local gift = if sending then menu.pending else menu.sent
	local target = if page == P.Confirm and request ~= nil then request.target else targetOf(s, s.target)
	local canSend = menu.giftsOn and menu.pending == nil
	return {
		session = s.session,
		page = page,
		trail = trail(s, page),
		selected = cursor.key,
		scroll = cursor.offset,
		track = track,
		dishes = dishes,
		lines = lines,
		orders = orders,
		targets = menu.targets,
		target = target,
		gift = gift,
		lostTarget = s.lostTarget,
		dish = MenuData.find(
			s.items,
			if draft ~= nil then draft.key elseif gift ~= nil then gift.item else menu.giftItem
		),
		quantity = if draft ~= nil then draft.quantity else nil,
		canIncrease = draft ~= nil and basket.canSet(draft.key, draft.quantity + 1, open),
		canReview = if draft ~= nil then basket.canSet(draft.key, draft.quantity, open) else not basket.isEmpty(),
		canRemove = draft ~= nil and draft.original > 0,
		canSubmit = (page == P.Basket and held == nil and not basket.isEmpty() and s.order == nil)
			or (page == P.Confirm and canSend and target ~= nil),
		canSend = canSend,
		held = held,
		pending = s.order ~= nil or sending,
		refused = s.refused,
	}
end

local function pick(s: State, v: View, key: string)
	local cursor = cursorFor(s, v.page)
	if v.page == P.Tables then
		local target = targetOf(s, key)
		if target ~= nil then
			cursor.key, cursor.index = key, table.find(v.targets, target)
			s.target = key
			go(s, P.Confirm)
		end
		return
	end
	if v.page == P.Basket then
		for index, line in v.lines do
			if line.item.key == key then
				cursor.key, cursor.index = key, index
				break
			end
		end
		if s.basket.count(key) == 0 or cursor.key ~= key then
			return
		end
	elseif v.page == P.Menu or v.page == P.Send then
		local item = MenuData.find(v.dishes, key)
		if item == nil then
			return
		end
		cursor.key, cursor.index = key, table.find(v.dishes, item)
	else
		return
	end
	if v.page == P.Send then
		MenuState.pickGift(s.menu, key)
		go(s, P.Tables)
	else
		local n = s.basket.count(key)
		s.draft = { key = key, quantity = math.max(1, n), original = n, from = v.page }
		s.page = P.Dish
	end
end

local function edit(s: State, v: View, draft: Draft, event: Event)
	if event.kind == E.More and v.canIncrease then
		draft.quantity += 1
	elseif event.kind == E.Less then
		draft.quantity = math.max(1, draft.quantity - 1)
	elseif (event.kind == E.Review and v.canReview) or (event.kind == E.Remove and v.canRemove) then
		local quantity = if event.kind == E.Remove then 0 else draft.quantity
		if s.basket.set(draft.key, quantity, MenuState.openHere(s.menu)) then
			s.refused = false
			go(s, if s.basket.isEmpty() then P.Menu else P.Basket)
		end
	end
end

local function submit(s: State, v: View): Effect?
	if not v.canSubmit then
		return nil
	end
	if v.target ~= nil then
		local item = assert(MenuState.sendGift(s.menu, v.target), "Gift requires dish")
		s.giftRequest = { session = s.session, category = s.menu.category, target = v.target }
		return { kind = E.Gift, tableKey = v.target.key, item = item }
	end
	local key = assert(s.menu.tableKey, "Order requires open menu")
	local seq, items = s.basket.send(key)
	s.order, s.refused = { seq = seq, items = items }, false
	return { kind = E.Order, tableKey = key, items = items, seq = seq }
end

function MenuNavigation.step(s: State, session: number, event: Event): Effect?
	if session ~= s.session then
		return nil
	end
	if event.kind == E.Scroll then
		if s.page ~= nil then
			local cursor = cursorFor(s, s.page)
			cursor.offset, cursor.key = event.offset, event.key
		end
		return nil
	end
	local v = MenuNavigation.view(s)
	if v == nil then
		return nil
	end
	if event.kind == E.Back then
		local ancestor: Page? = if event.ancestor ~= nil then event.ancestor else v.trail[#v.trail]
		if ancestor == nil then
			MenuNavigation.close(s)
			return { kind = E.Close }
		elseif table.find(v.trail, ancestor) ~= nil then
			go(s, if v.pending then P.Menu else ancestor)
		end
	elseif v.pending then
		return nil
	elseif event.kind == E.Pick then
		pick(s, v, event.key)
	elseif event.kind == E.Submit then
		return submit(s, v)
	elseif s.draft ~= nil then
		edit(s, v, s.draft, event)
	elseif event.kind == E.Category and (v.page == P.Menu or v.page == P.Send) then
		if event.key ~= v.track.chosen and table.find(v.track.labels, event.key) ~= nil then
			MenuState.chooseCategory(s.menu, event.key)
			s.cursors[v.page] = nil
		end
	elseif event.kind == E.Orders and (v.page == P.Menu or v.page == P.Basket) then
		go(s, P.Orders)
	elseif v.page == P.Menu then
		if event.kind == E.Review and v.canReview then
			go(s, P.Basket)
		elseif event.kind == E.Send and v.canSend then
			s.menuCategory = s.menu.category
			go(s, P.Send)
		end
	end
	return nil
end

-- Return the number lost so the adapter can report partial recovery. A late answer
-- still reconciles the kept basket but never moves the new panel.
function MenuNavigation.orderResult(s: State, seq: number, taken: boolean): number
	local _, lost = s.basket.answered(seq, taken, MenuState.openHere(s.menu))
	if s.order ~= nil and s.order.seq == seq then
		s.order, s.refused = nil, not taken
		if taken and s.page == P.Basket then
			go(s, P.Orders)
		end
	end
	return lost
end

-- GiftResult has no request ID. Keep the single outstanding gift across closes.
function MenuNavigation.giftResult(s: State, sent: boolean, words: string): number?
	local request = s.giftRequest
	s.giftRequest = nil
	if request == nil then
		return nil
	end
	if request.session ~= s.session or s.page == nil then
		MenuState.discardPending(s.menu)
		return nil
	end
	local gift = s.menu.pending
	if s.page == P.Confirm and not sent and gift ~= nil and s.menu.giftsOn then
		MenuState.chooseCategory(s.menu, request.category)
		MenuState.pickGift(s.menu, gift.item)
		go(s, P.Tables)
	elseif s.page == P.Confirm then
		go(s, P.Menu)
	end
	return MenuState.giftResult(s.menu, sent, words)
end

return table.freeze(MenuNavigation)
