--!strict
-- luau studio/player/tests/moon_directory.luau
local Directory = require("../client/MoonDirectory")
local Tab = require("../client/MoonNames").Tab
local Rules = require("../client/MoonRules")
local Commerce = require("../client/MoonCommerce")
local Goals = require("../client/GoalsSheet")
local Store = require("../client/GoalsStore")
local Item = require("../client/MoonItemPaneView")
local Pane = require("../client/MoonPaneRules")
local Names = require("../client/HudNames")
local function noop() end
local chosen = ""
local function open(key: string)
	chosen = key
end
local registered = { Tab.Store, Tab.Wraps, Tab.Vip, Tab.Events }
local function visit(canBuy: boolean)
	local page = Directory.home({ registered = registered, profile = Rules.state({ canBuy = canBuy }), open = open })
	local seen: { [string]: boolean } = {}
	for _, row in page.rows do
		for _, cell in row.cells do
			if cell.button ~= nil then
				cell.button.onActivated()
				seen[chosen] = true
			end
		end
	end
	return seen
end
local hidden = visit(false)
assert(hidden[Tab.Store] == nil and hidden[Tab.Vip] and hidden[Tab.Wraps], "policy and external tabs")
assert(visit(true)[Tab.Store], "eligible store")
local browse: Commerce.Browse = { back = noop, select = noop, open = open, selected = 1 }
assert(Commerce.store(false, {}, browse, nil, nil, noop) == nil, "deep link hidden")
local store = assert(
	Commerce.store(true, { { heading = "MOMENTS", tiles = {} } }, browse, nil, { ready = false }, noop),
	"store visible"
)
assert(
	assert(store.footer[1].cells[1].button, "free control").state == Names.ButtonState.Unavailable,
	"unavailable offer"
)
local pressed: Pane.Act? = nil
local function press(act: Pane.Act)
	pressed = act
end
local function button(act: Pane.Act): Item.Button
	return { act = act, role = Names.Role.Secondary, main = false, text = act, state = Names.ButtonState.Rest }
end
local actions: { Pane.Act } = { Pane.Act.Cancel, Pane.Act.Equip, Pane.Act.Free }
for _, act in actions do
	local page = Commerce.review(Tab.Shop, "sample", {
		phase = Pane.Phase.Browse,
		focus = { act = act :: Pane.Act },
		header = { title = "SAMPLE", tagTyped = false },
		body = { kind = Item.BodyKind.Preview },
		stack = { { kind = Item.RowKind.One, button = button(act :: Pane.Act) } },
	}, { back = noop, press = press, choose = noop })
	assert(page.footer[1].cells[1].button, "pane action").onActivated()
	assert(page.footer[1].cells[1].focus, "focus follows action")
	assert(pressed == act, "preserve machine action")
end
for _, phase in { Pane.Phase.Confirm, Pane.Phase.GiftConfirm } do
	local page = Commerce.review(Tab.Shop, "item", {
		phase = phase :: Pane.Phase,
		header = { title = "RECIPIENT", tagTyped = false },
		body = { kind = Item.BodyKind.Preview },
		focus = { act = Pane.Act.Confirm },
		stack = { { kind = Item.RowKind.Pair, keep = button(Pane.Act.Cancel), commit = button(Pane.Act.Confirm) } },
	}, { back = noop, press = press, choose = noop, itemName = "BRACELET" })
	assert(page.footer[1].cells[1].focus and not page.footer[1].cells[2].focus, "cancel first")
	if phase == Pane.Phase.GiftConfirm then
		assert(assert(page.rows[1].cells[1].label, "item").text == "BRACELET", "gift identity")
	end
end
local payload: Store.Payload = {
	pill = "",
	view = {
		day = 19,
		sections = {
			{
				id = "sample",
				words = "SAMPLE",
				rows = {
					{ words = "MEAL", points = 7, have = 0, need = 1, done = false, swap = true, slot = "fixture" },
				},
			},
		},
	},
}
local summary, progress, nextGoal = Goals.summary(payload, "sample")
assert(summary == "SAMPLE 0/1" and progress == 0 and nextGoal == "MEAL", "tonight progress")
local album = Directory.album({
	{
		cards = {
			{ id = "hidden", name = "secret", held = false, collected = false },
			{ id = "known", name = "seen", held = false, collected = true },
		},
	},
}, open, noop)
assert(album.header.tag == "1 / 2", "album count")
local lock = assert(album.rows[1].cells[1].button, "lock")
assert(
	lock.state == Names.ButtonState.Unavailable and lock.text == "LOCKED" and album.rows[1].cells[1].card == nil,
	"no hidden identity"
)
assert(album.rows[1].cells[2].card, "collected tile").onActivated()
assert(chosen == "known", "collected portrait")
local asked = false
local page = Goals.page(payload, 1, {
	Count = "%d/%d",
	Moon = "MOON",
	Bonus = {},
	Done = "DONE",
	Swap = "SWAP",
	Invite = "INVITE",
	InviteRow = "FRIEND",
}, {
	back = noop,
	invite = noop,
	select = noop,
	review = function(offer)
		asked = true
		local slot, day = Goals.confirm(offer, payload)
		assert(slot == "fixture" and day == payload.view.day, "current slot")
		assert(Goals.confirm(offer, table.clone(payload)) == nil, "stale same-day snapshot")
	end,
})
assert(page.rows[1].cells[4].button, "swap control").onActivated()
assert(asked, "swap review")
print("PASS moon directory and actions")
