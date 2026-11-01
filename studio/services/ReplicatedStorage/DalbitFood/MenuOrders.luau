--!strict
-- The MENU panel's YOUR ORDERS list (brief 36 panel 10; ReplicatedStorage.DalbitFood.MenuPanel wires it), as
-- MenuOrderRules.plan lays it out for the table the panel is open at:
--   once the check was asked for, the message: CheckThanks at the left and CheckTotal at the right, Message text in the
--     Primary role, one line OrderMessageHeight tall;
--   a line per open order, each a row OrderRowHeight tall (OrderBarDraw.rows'): its items' row in Chip text, Primary,
--     and at its right its state or step word in Label text, as wide as the widest such word (MenuLayout's stateW), at
--     rest (Secondary); a line whose state just changed is highlighted (the row lit, its word Primary) for FlashSeconds,
--     so a ticket that jumps the rail reads at once;
--   with no open order, NoOrders in Chip text at rest.
--
--   MenuOrders.new(deps) -> Orders   deps: chrome (MenuChrome), HudText, V (Kit.Food.Menu), L (MenuLayout's boxes),
--                                    items (the menu's items, in its order), list (the orders' ScrollingFrame)
--   orders.show(entries, checked, lastState)   the list made again for a table's open orders (nil before the server
--                                    sent them), whether its check was asked for, and lastState (order id -> the state
--                                    last shown: MenuState's, updated here)
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuOrders. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuOrders.luau in the project folder.
local MenuChrome = require("./MenuChrome")
local MenuData = require("./MenuData")
local MenuLayout = require("./MenuLayout")
local MenuOrderRules = require("./MenuOrderRules")
local MenuState = require("./MenuState")
local OrderBarDraw = require("./OrderBarDraw")

local MenuOrders = {}

local Role, Size = MenuChrome.Role, MenuChrome.Size
local NAMES = table.freeze({ Message = "Message", Line = "Order", Empty = "Empty" })

-- the HudText the list uses: MenuChrome's calls and the Message text size's name (HudText.Size.Message)
export type HudText = MenuChrome.HudText & { Size: { Message: string } }

export type Deps = {
	chrome: MenuChrome.Chrome,
	HudText: HudText,
	V: any,
	L: MenuLayout.Layout,
	items: { MenuData.Item },
	list: ScrollingFrame,
}

export type Orders = {
	show: (entries: { MenuState.Entry }?, checked: boolean, lastState: { [number]: string }) -> (),
}

function MenuOrders.new(deps: Deps): Orders
	local chrome, HudText, V, L, items, list = deps.chrome, deps.HudText, deps.V, deps.L, deps.items, deps.list
	local rowGap: number, stateW: number = V.RowGap, L.stateW
	local rows = OrderBarDraw.rows(chrome)

	-- a frame across the list, `h` tall, at LayoutOrder `order`
	local function strip(h: number, name: string, order: number): Frame
		local f = chrome.frame(list, UDim2.new(1, 0, 0, h), name)
		f.LayoutOrder = order
		return f
	end

	-- the check's message: CheckThanks and CheckTotal at its right
	local function message(order: number)
		local f = strip(V.OrderMessageHeight, NAMES.Message, order)
		chrome.label(f, V.CheckThanks, HudText.Size.Message, Role.Primary)
		chrome.label(f, V.CheckTotal, HudText.Size.Message, Role.Primary, Enum.TextXAlignment.Right)
	end

	-- an open order's line; highlighted for FlashSeconds when its state just changed
	local function line(entry: MenuOrderRules.Line, order: number)
		local row = rows.row(list, V.OrderRowHeight)
		row.root.Name, row.root.LayoutOrder = NAMES.Line, order
		local words = chrome.label(row.root, entry.words, Size.Chip, Role.Primary)
		words.Size = UDim2.new(1, -(stateW + rowGap), 1, 0)
		local st = chrome.label(row.root, entry.state, Size.Label, Role.Secondary, Enum.TextXAlignment.Right)
		st.Size = UDim2.new(0, stateW, 1, 0)
		st.AnchorPoint = Vector2.new(1, 0)
		st.Position = UDim2.fromScale(1, 0)
		if entry.changed then
			row.lit(true)
			HudText.role(st, Role.Primary)
			task.delay(V.FlashSeconds, function()
				if row.root.Parent ~= nil then
					row.lit(false)
					HudText.role(st, Role.Secondary)
				end
			end)
		end
	end

	local function show(entries: { MenuState.Entry }?, checked: boolean, lastState: { [number]: string })
		local plan = MenuOrderRules.plan(V, items, entries, checked, lastState)
		chrome.clearList(list)
		local order = 0
		if plan.message then
			order += 1
			message(order)
		end
		for _, entry in plan.lines do
			order += 1
			line(entry, order)
		end
		if plan.empty then
			chrome.label(strip(V.NameHeight, NAMES.Empty, order + 1), V.NoOrders, Size.Chip, Role.Secondary)
		end
	end

	return { show = show }
end

return table.freeze(MenuOrders)
