--!strict
-- luau studio/services/ReplicatedStorage/DalbitFood/tests/menunavigation.luau
local Nav = require("../MenuNavigation")
local Data = require("../MenuData")
local State = require("../MenuState")
local Basket = require("../MenuBasket")

local P, E = Nav.Page, Nav.Kind
local items: { Data.Item } = Data.items
local first, second = items[1], items[2]
local categories: { string } = {}
for _, item in items do
	if table.find(categories, item.category) == nil then
		table.insert(categories, item.category)
	end
end

-- Deliberately small fixture caps for a changing table.
local limits = { MaxPerItem = 3, MaxLines = 2, MaxPerOrder = 5, MaxOpenPerPlayer = 4, MaxOpenPerDiner = 4 }
local place, key = first.places[1], "home"
local menu = State.new(place, first.category)
local basket = Basket.new(limits)
local s = Nav.new(menu, basket, items, categories)
local function open(): number
	basket.keepOpen(key)
	State.openAt(menu, key, place)
	return Nav.open(s)
end
local function step(event: Nav.Event): Nav.Effect?
	return Nav.step(s, s.session, event)
end
local function view(page: Nav.Page): Nav.View
	local v = Nav.view(s)
	assert(v ~= nil and v.page == page, "expected page " .. page)
	return v
end
local function pick(item: string)
	step({ kind = E.Pick, key = item })
end
local function back()
	step({ kind = E.Back })
end

local session = open()
assert(#view(P.Menu).dishes == #Data.visible(items, first.category, place), "place catalogue")
step({ kind = E.Scroll, offset = 77, key = first.key })
pick(first.key)
step({ kind = E.More })
assert(view(P.Dish).quantity == 2 and basket.isEmpty(), "uncommitted draft")
back()
assert(view(P.Menu).scroll == 77 and view(P.Menu).selected == first.key and basket.isEmpty(), "Back restores menu")
pick(first.key)
step({ kind = E.More })
step({ kind = E.Review })
assert(view(P.Basket).lines[1].quantity == 2, "review commits quantity")
step({ kind = E.Scroll, offset = 11, key = first.key })
pick(first.key)
local path = view(P.Dish).trail
assert(#path == 2 and path[1] == P.Menu and path[2] == P.Basket, "edit breadcrumb")
step({ kind = E.Less })
back()
assert(view(P.Basket).scroll == 11 and basket.count(first.key) == 2, "discard edit")
pick(first.key)
step({ kind = E.More })
local full = { player = limits.MaxOpenPerPlayer, table = limits.MaxOpenPerPlayer, seated = 1 }
State.received(menu, key, {}, false, full)
step({ kind = E.Review })
assert(not view(P.Dish).canReview and basket.count(first.key) == 2, "new cap refuses entire draft")
assert(not basket.set(first.key, 3, full) and not basket.set(first.key, 0.5), "reject invalid replacements")
step({ kind = E.Remove })
assert(view(P.Menu).held ~= nil and basket.isEmpty(), "remove last when full")
State.received(menu, key, {}, false, nil)
pick(first.key)
step({ kind = E.Review })
back()
pick(second.key)
step({ kind = E.Review })
pick(first.key)
step({ kind = E.Remove })
assert(view(P.Basket).selected == second.key, "nearest surviving line")
local order = step({ kind = E.Submit })
assert(order ~= nil and order.kind == E.Order and order.items[second.key] == 1, "submit basket")
assert(view(P.Basket).lines[1].item.key == second.key, "pending order keeps its lines")
assert(view(P.Basket).pending and step({ kind = E.Submit }) == nil, "submit lock")
Nav.orderResult(s, order.seq, false)
assert(view(P.Basket).refused and basket.count(second.key) == 1, "restore refusal")
local retry = step({ kind = E.Submit })
assert(retry ~= nil and retry.kind == E.Order, "retry")
Nav.orderResult(s, retry.seq, true)
assert(#view(P.Orders).trail == 1 and basket.isEmpty(), "receipt")
back()
step({ kind = E.Orders })
back()

local a = { key = "a", name = "Table A", seated = 1 }
local b = { key = "b", name = "Table B", seated = 1 }
State.gifts(menu, true, { a, b })
step({ kind = E.Send })
local other = view(P.Send).track.labels[2]
step({ kind = E.Category, key = other })
local gift = view(P.Send).dishes[1]
pick(gift.key)
pick(a.key)
assert(view(P.Confirm).target == a, "confirm recipient")
State.gifts(menu, true, { b })
assert(
	step({ kind = E.Submit }) == nil and view(P.Tables).lostTarget and view(P.Tables).selected == b.key,
	"recipient lost"
)
pick(b.key)
step({ kind = E.Back, ancestor = P.Send })
assert(view(P.Send).selected == gift.key and menu.pending == nil, "breadcrumb never submits")
pick(gift.key)
pick(b.key)
local send = step({ kind = E.Submit })
assert(send ~= nil and send.kind == E.Gift and send.item == gift.key and send.tableKey == b.key, "gift effect")
State.gifts(menu, true, {})
local pending = view(P.Confirm)
assert(
	pending.pending and pending.target == b and pending.dish == gift and not pending.canSubmit,
	"gift in flight survives roster loss"
)
back()
State.gifts(menu, true, { b })
assert(view(P.Menu).track.chosen == first.category, "restore menu category")
back()
assert(Nav.view(s) == nil, "closed")
open()
Nav.step(s, session, { kind = E.Back })
assert(not view(P.Menu).canSend and menu.pending ~= nil, "old gift holds lock across reopen")
State.note(menu, "current")
assert(Nav.giftResult(s, true, "old") == nil and menu.note == "current" and view(P.Menu).canSend, "stale reply")
step({ kind = E.Send })
pick(first.key)
pick(b.key)
step({ kind = E.Submit })
assert(Nav.giftResult(s, false, "refused") ~= nil and view(P.Tables).dish == first, "retry gift at table list")
pick(b.key)
step({ kind = E.Submit })
assert(Nav.giftResult(s, true, "sent") ~= nil and menu.sent ~= nil, "authoritative gift result")
assert(view(P.Menu).gift == menu.sent, "receipt")
step({ kind = E.Send })
State.gifts(menu, false, {})
assert(not view(P.Menu).canSend, "gifts off")
pick(first.key)
step({ kind = E.Review })
local late = step({ kind = E.Submit })
assert(late ~= nil and late.kind == E.Order, "late order")
Nav.close(s)
open()
Nav.orderResult(s, late.seq, false)
assert(not view(P.Menu).refused and basket.count(first.key) == 1, "late refusal reconciles without navigating")
print("PASS menu navigation")
