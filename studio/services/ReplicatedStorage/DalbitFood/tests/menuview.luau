--!strict
-- luau studio/services/ReplicatedStorage/DalbitFood/tests/menuview.luau
local Data = require("../MenuData")
local Basket = require("../MenuBasket")
local State = require("../MenuState")
local Nav = require("../MenuNavigation")
local View = require("../MenuView")
local Page = require("../DiningPage")
local V = {
	Title = "LIST",
	SendText = "SHARE",
	CheckText = "BILL",
	JoinText = "GUEST",
	OrderLineFormat = "%d: %s",
	OrderItemsFormat = "SEND %d",
	OrderOneFormat = "SEND ONE %d",
	MinusText = "LESS",
	PlusText = "MORE",
	CountFormat = "%d OF %d",
	MaxPerItem = 4,
	MaxLines = 3,
	MaxPerOrder = 5,
	MaxOpenPerPlayer = 7,
	MaxOpenPerDiner = 8,
	OpenPlayerFormat = "M %d/%d",
	OpenTableFormat = "T %d/%d",
	OrdersHeading = "TICKETS",
	StateDone = "DONE",
	CheckThanks = "THANKS",
	CheckTotal = "FREE",
	GiftTitleTable = "GIVE %s",
	SeatedFormat = "%d HERE",
	CancelText = "STOP",
	GiftWordNobodySeated = "LEFT",
	GiftNoTables = "EMPTY",
	NoOrders = "NONE",
	HeldWordPlayerFull = "FULL",
}
local item = Data.items[1]
local seat = "A"
local menu = State.new(item.places[1], item.category)
local basket = Basket.new(V)
local s = Nav.new(menu, basket, Data.items, { item.category })
local sent: { Nav.Effect } = {}
local function dispatch(session: number, event: Nav.Event)
	local effect = Nav.step(s, session, event)
	if effect ~= nil then
		table.insert(sent, effect)
	end
end
local calls = 0
local function press()
	calls += 1
end
local service: View.Service = { dispatch = dispatch, check = press }
local function page(): Page.Page
	return assert(View.page(s, V, service), "open menu")
end
local function pick(index: number)
	assert(page().rows[index].pick, "selectable row")()
end
local function last(): Page.Action
	local a = page().actions
	return a[#a]
end
local function open()
	State.openAt(menu, seat, item.places[1])
	basket.keepOpen(seat)
	Nav.open(s)
end
open()
assert(#page().actions == 2, "no gift or join permission")
local first = page().rows[1]
assert(first.art == item.key and first.name == item.name, "catalogue art")
pick(1)
assert(page().title == "QUANTITY", "compact heading")
local step = assert(page().rows[1].step, "quantity")
assert(step.less.disabled, "minimum")
step.more.run()
last().run()
assert(page().rows[1].name == "2: " .. item.name, "basket")
page().actions[1].run()
local added = page()
assert(
	#added.actions == 1 and added.actions[1].primary and added.rows[#added.rows].pick ~= nil,
	"review and table service remain reachable"
)
added.actions[1].run()
local submit = last()
submit.run()
submit.run()
assert(#sent == 1 and last().pending, "one pending order")
local result = sent[1]
assert(result.kind == Nav.Kind.Order, "order effect")
Nav.orderResult(s, result.seq, false)
assert(page().rows[1].name == "ORDER NOT SENT" and basket.total() == 2, "recovery")
last().run()
local retry = sent[2]
assert(retry.kind == Nav.Kind.Order, "retry")
Nav.orderResult(s, retry.seq, true)
assert(page().rows[1].name == "LOADING ORDERS...", "loading")
State.received(
	menu,
	seat,
	{ { id = 2, items = { [item.key] = 2 }, state = "Done" } },
	true,
	{ player = 2, table = 2, seated = 1 }
)
assert(page().rows[1].detail == V.CheckTotal and page().rows[2].detail == V.StateDone, "receipt and order")
assert(#page().actions == 0, "orders has only the header back action")
assert(page().back, "orders header")()
service.join = press
service.sendIcon, service.joinIcon = "gift", "user"
State.gifts(menu, true, { { key = "B", name = "B", seated = 2 } })
assert(page().actions[1].icon == service.sendIcon and page().actions[2].icon == service.joinIcon, "service icons")
assert(#page().actions == 4 and last().disabled, "service permission and checked")
page().actions[1].run()
pick(1)
pick(1)
assert(last().primary, "confirm")
State.gifts(menu, true, {})
assert(page().rows[1].name == V.GiftWordNobodySeated and page().rows[2].name == V.GiftNoTables, "recipient loss")
Nav.close(s)
assert(View.page(s, V, service) == nil, "dismiss")
open()
assert(first.pick, "stale pick")()
assert(s.page == Nav.Page.Menu, "new opening")
local check = View.check(V, seat, press, press, false)
check.actions[2].run()
assert(calls == 1 and check.rows[1].detail == V.CheckTotal, "check request")
print("PASS menuview")
