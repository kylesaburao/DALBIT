--!strict
-- luau studio/player/tests/moon_shop_detail.luau
local Commerce = require("../client/MoonCommerce")
local Tab = require("../client/MoonNames").Tab
local Item = require("../client/MoonItemPaneView")
local Pane = require("../client/MoonPaneRules")
local Names = require("../client/HudNames")
local Types = require("../client/HudTypes")
local function noop() end
local function button(act: Pane.Act): Item.Button
	return { act = act, role = Names.Role.Secondary, main = false, text = act, state = Names.ButtonState.Rest }
end
local price: Types.AmountSpec = { currency = Names.Currency.Moon, value = 150, tier = Names.Tier.Value }
local action: Pane.Act? = nil
local function press(act: Pane.Act)
	action = act
end
local page = Commerce.review(Tab.Shop, "sample", {
	phase = Pane.Phase.Browse,
	header = { title = "SAMPLE", tagTyped = false },
	body = { kind = Item.BodyKind.Preview },
	price = { price = price, meta = { kind = Item.MetaKind.Need, word = "NEED", amount = price } },
	stack = {
		{ kind = Item.RowKind.One, button = button(Pane.Act.Gift) },
		{ kind = Item.RowKind.One, button = button(Pane.Act.GetMoon) },
	},
}, { back = noop, press = press, choose = noop, turn = noop, goals = true })
assert(assert(page.lead, "lead").art == "sample", "preview beside price")
for i, word in { "PRICE", "NEED" } do
	local row = page.rows[i]
	assert(row.reading and assert(row.cells[1].label, "label").text == word, "reading order")
	assert(assert(row.cells[2].amount, "price").value == price.value, "amount preserved")
end
assert(assert(page.rows[3].cells[1].button, "turn").text == "TURN", "turn below price")
assert(#page.footer == 1 and #page.footer[1].cells == 2, "one action row")
local first = assert(page.footer[1].cells[1].button, "goals")
assert(first.text == Tab.Goals, "goals label")
first.onActivated()
assert(action == Pane.Act.GetMoon, "goals dispatch")
assert(page.footer[1].cells[2].button, "gift").onActivated()
assert(action == Pane.Act.Gift, "gift dispatch")
print("Moon shop detail passed")
