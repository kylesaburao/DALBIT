--!strict
-- MenuNavigation's snapshot projected onto dining components. The adapter supplies current
-- service permissions, published Menu values and a session-checked effect sink.
local Nav = require("./MenuNavigation")
local State = require("./MenuState")
local Data = require("./MenuData")
local Bar = require("./OrderBarRules")
local Orders = require("./MenuOrderRules")
local Page = require("./DiningPage")
local MenuView = {}
local P, E = Nav.Page, Nav.Kind
local REVIEW = "REVIEW ORDER"
local SENDING = "SENDING..."
local BASKET = "YOUR ORDER"
local SEND = "SEND A DISH"
export type Service = {
	dispatch: (number, Nav.Event) -> (),
	join: (() -> ())?,
	check: () -> (),
	grill: Page.Action?,
	where: string?,
	sendIcon: string?,
	joinIcon: string?,
	checking: boolean?,
	lost: number?,
}
type Emit = (Nav.Event) -> ()
local function total(v: Nav.View): number
	local n = 0
	for _, line in v.lines do
		n += line.quantity
	end
	return n
end
local function counters(page: Page.Page, s: Nav.State, V: any, n: number)
	local counts = Bar.counters(V, State.openHere(s.menu), n)
	if counts ~= nil then
		Page.row(page, counts.you.text, counts.table.text)
	end
end
local function browse(page: Page.Page, s: Nav.State, v: Nav.View, V: any, service: Service, emit: Emit)
	local gift = v.page == P.Send
	page.title = if gift then SEND else V.Title
	if v.gift ~= nil and not v.pending then
		local sent = Data.find(s.items, v.gift.item)
		if sent ~= nil then
			Page.row(page, sent.name, string.format(V.GiftSentToFormat, v.gift.target))
		end
	end
	local n = total(v)
	if v.held ~= nil and not gift then
		Page.row(page, Bar.orderWord(V, n, v.held))
		counters(page, s, V, n)
	end
	for _, name in v.track.labels do
		table.insert(page.tabs, {
			text = name,
			lit = name == v.track.chosen,
			run = function()
				emit({ kind = E.Category, key = name })
			end,
		})
	end
	page.grid = true
	page.feature = v.track.selected == 1 and #page.rows == 0
	for _, dish in v.dishes do
		local row =
			Page.row(page, dish.name, if dish.tag ~= nil then dish.english .. " | " .. dish.tag else dish.english)
		row.art, row.key = dish.key, dish.key
		row.pick = function()
			emit({ kind = E.Pick, key = dish.key })
		end
	end
	if #v.dishes == 0 then
		Page.row(page, V.NoItems)
	end
	if gift then
		Page.action(page, V.CancelText, (assert(page.back, "Missing page.back for menu page")))
	else
		if s.menu.giftsOn then
			local send = Page.action(page, V.SendText, function()
				emit({ kind = E.Send })
			end)
			send.disabled, send.icon = not v.canSend, service.sendIcon
		end
		if service.join ~= nil then
			Page.action(page, V.JoinText, service.join).icon = service.joinIcon
		end
		Page.action(page, "ORDERS", function()
			emit({ kind = E.Orders })
		end)
		local checked = s.menu.checkedAt[assert(s.menu.tableKey, "Missing s.menu.tableKey for menu page")] == true
		local check = Page.action(page, V.CheckText, service.check)
		check.disabled, check.pending = checked, service.checking
		if checked then
			Page.row(page, V.CheckThanks, V.CheckTotal)
		end
		if n > 0 then
			for _, a in page.actions do
				local row = Page.row(page, a.text)
				if not a.disabled and not a.pending and not v.pending then
					row.pick = a.run
				end
			end
			table.clear(page.actions)
			Page.action(page, REVIEW .. " (" .. n .. ")", function()
				emit({ kind = E.Review })
			end, true)
		end
	end
end
local function detail(page: Page.Page, v: Nav.View, V: any, emit: Emit)
	local dish = assert(v.dish, "Missing v.dish for menu page")
	local row = Page.row(page, dish.name, dish.english)
	row.art, row.hero = dish.key, true
	if v.page == P.Confirm then
		page.title = "SEND TO " .. assert(v.target, "Missing v.target for menu page").name .. "?"
		Page.action(page, V.CancelText, (assert(page.back, "Missing page.back for menu page")))
		local send = Page.action(page, if v.pending then SENDING else "SEND GIFT", function()
			emit({ kind = E.Submit })
		end, true)
		send.pending, send.disabled = v.pending, not v.canSubmit
		return
	end
	page.title = "QUANTITY"
	local n = assert(v.quantity, "Missing v.quantity for menu page")
	row.step = {
		less = {
			text = V.MinusText,
			disabled = n <= 1,
			run = function()
				emit({ kind = E.Less })
			end,
		},
		more = {
			text = V.PlusText,
			disabled = not v.canIncrease,
			run = function()
				emit({ kind = E.More })
			end,
		},
		count = string.format(V.CountFormat, n, Data.itemLimit(dish.key, V.MaxPerItem)),
	}
	if not v.canReview then
		Page.row(page, if v.held ~= nil then Bar.orderWord(V, n, v.held) else "ORDER LIMIT REACHED")
	end
	if v.canRemove then
		Page.action(page, "REMOVE", function()
			emit({ kind = E.Remove })
		end).danger = true
	end
	Page.action(page, REVIEW, function()
		emit({ kind = E.Review })
	end, true).disabled = not v.canReview
end
local function basket(page: Page.Page, s: Nav.State, v: Nav.View, V: any, service: Service, emit: Emit)
	page.title = BASKET
	if v.refused then
		local lost = service.lost or 0
		Page.row(page, "ORDER NOT SENT", if lost > 0 then tostring(lost) .. " NOT RESTORED" else "YOUR BASKET IS SAVED")
	end
	for _, line in v.lines do
		local key = line.item.key
		local row = Page.row(
			page,
			string.format(V.OrderLineFormat, line.quantity, line.item.name),
			if v.pending then SENDING else "EDIT"
		)
		row.key = key
		if not v.pending then
			row.pick = function()
				emit({ kind = E.Pick, key = key })
			end
		end
	end
	local n = total(v)
	counters(page, s, V, n)
	if not v.pending then
		Page.action(page, "ADD DISHES", (assert(page.back, "Missing page.back for menu page")))
	end
	local order = Page.action(page, if v.pending then SENDING else Bar.orderWord(V, n, v.held), function()
		emit({ kind = E.Submit })
	end, true)
	order.pending, order.disabled = v.pending, not v.canSubmit
end
local function status(page: Page.Page, s: Nav.State, v: Nav.View, V: any, service: Service)
	page.title = V.OrdersHeading
	if s.menu.checkedAt[assert(s.menu.tableKey, "Missing s.menu.tableKey for menu page")] then
		Page.row(page, V.CheckThanks, V.CheckTotal)
	end
	if v.orders == nil then
		Page.row(page, "LOADING ORDERS...")
	elseif #v.orders == 0 then
		Page.row(page, V.NoOrders)
	else
		for _, entry in v.orders do
			for _, item in s.items do
				local n = entry.items[item.key]
				if n ~= nil then
					Page.row(page, string.format(V.OrderLineFormat, n, item.name), Orders.word(V, entry)).key =
						tostring(entry.id)
				end
			end
		end
	end
	if service.grill ~= nil then
		table.insert(page.actions, service.grill)
	end
end
function MenuView.page(s: Nav.State, V: any, service: Service): Page.Page?
	local v = Nav.view(s)
	if v == nil then
		return nil
	end
	local function emit(event: Nav.Event)
		service.dispatch(v.session, event)
	end
	local function back()
		emit({ kind = E.Back })
	end
	local page = Page.new(V.Title, if #v.trail > 0 then back else nil)
	local parent = v.trail[#v.trail]
	page.parent = if parent == P.Menu
		then V.Title
		elseif parent == P.Basket then BASKET
		elseif parent == P.Send then SEND
		elseif parent == P.Tables then "TABLES"
		else nil
	page.tag = service.where
	page.offset, page.selected = v.scroll, v.selected
	page.scroll = function(y, key)
		emit({ kind = E.Scroll, offset = y, key = key })
	end
	if s.menu.note ~= nil then
		Page.row(page, s.menu.note)
	end
	if v.page == P.Menu or v.page == P.Send then
		browse(page, s, v, V, service, emit)
	elseif v.page == P.Dish or v.page == P.Confirm then
		detail(page, v, V, emit)
	elseif v.page == P.Basket then
		basket(page, s, v, V, service, emit)
	elseif v.page == P.Orders then
		status(page, s, v, V, service)
	else
		page.title = string.format(V.GiftTitleTable, assert(v.dish, "Missing v.dish for menu page").name)
		if v.lostTarget then
			Page.row(page, V.GiftWordNobodySeated)
		end
		local count = 0
		for _, target in v.targets do
			if target.seated > 0 then
				count += 1
				local row = Page.row(page, target.name, string.format(V.SeatedFormat, target.seated))
				row.key = target.key
				row.pick = function()
					emit({ kind = E.Pick, key = target.key })
				end
			end
		end
		if count == 0 then
			Page.row(page, V.GiftNoTables)
		end
		Page.action(page, V.CancelText, back)
	end
	if v.pending then
		for _, r in page.rows do
			r.pick = nil
		end
		for _, action in page.actions do
			action.disabled = true
		end
	end
	return page
end
function MenuView.check(V: any, where: string, back: () -> (), request: () -> (), pending: boolean): Page.Page
	local page = Page.new(V.CheckText, back)
	Page.row(page, where, V.CheckTotal)
	Page.action(page, V.CancelText, back)
	Page.action(page, "REQUEST CHECK", request, true).pending = pending
	return page
end
return table.freeze(MenuView)
