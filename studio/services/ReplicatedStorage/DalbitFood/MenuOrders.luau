--!strict
-- The MENU panel's YOUR ORDERS list (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel wires it):
-- a line per open order the server has sent (Orders) for the table the panel is open at: its first item and +N MORE for
-- its other items' kinds (MenuLayout.orderLine, one row, in the menu's order), and at its right its state (Kit.Food.Menu's
-- State<state>: SENT, CHEF'S PLATE, ON ITS WAY) or, in StepState, its step's word (Step<step>: POURING, PREPARING or
-- COOKING, the slowest item's), as wide as the widest such word (MenuLayout's stateW). A line whose state just changed is
-- lit for FlashSeconds, so a ticket that jumps the rail reads at once; once the check was asked for, CheckThanks and
-- CheckTotal lead the list; with no line, NoOrders.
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
local MenuState = require("./MenuState")

local MenuOrders = {}

local Role, Size = MenuChrome.Role, MenuChrome.Size
local LINE_NAME = "Order"
local STATE_PREFIX, STEP_PREFIX = "State", "Step" -- Kit.Food.Menu's State<state> and Step<step> words

export type Deps = {
	chrome: MenuChrome.Chrome,
	HudText: MenuChrome.HudText,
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
	local labelH: number, rowGap: number, stateW: number = V.LabelHeight, V.RowGap, L.stateW
	local stepState: string = V.StepState

	-- a line of words with a state word at its right, at LayoutOrder `order`; returns the words' label
	local function say(order: number, text: string, state: string): TextLabel
		local line = chrome.frame(list, UDim2.new(1, 0, 0, labelH), LINE_NAME)
		line.LayoutOrder = order
		local words = chrome.label(line, text, Size.Label, Role.Secondary)
		words.Size = UDim2.new(1, -(stateW + rowGap), 1, 0)
		local st = chrome.label(line, state, Size.Label, Role.Primary, Enum.TextXAlignment.Right)
		st.Size = UDim2.new(0, stateW, 1, 0)
		st.AnchorPoint = Vector2.new(1, 0)
		st.Position = UDim2.fromScale(1, 0)
		return words
	end

	-- an order's items in the menu's order, as one row: "2 X NAME, +2 MORE" (MenuLayout.orderLine)
	local function lineOf(entry: MenuState.Entry): string
		local parts = {}
		for _, item in items do
			local n = entry.items[item.key]
			if n ~= nil then
				table.insert(parts, { count = n, name = item.name })
			end
		end
		return MenuLayout.orderLine(V, parts)
	end

	-- in the step state the order's step's word (its slowest item's), else the state's
	local function wordOf(entry: MenuState.Entry): string
		local word = if entry.state == stepState and entry.step ~= nil
			then V[STEP_PREFIX .. entry.step]
			else V[STATE_PREFIX .. entry.state]
		return if word ~= nil then word else ""
	end

	-- lit for FlashSeconds, then at rest unless the list was made again
	local function flash(words: TextLabel)
		HudText.role(words, Role.Primary)
		task.delay(V.FlashSeconds, function()
			if words.Parent ~= nil then
				HudText.role(words, Role.Secondary)
			end
		end)
	end

	local function show(entries: { MenuState.Entry }?, checked: boolean, lastState: { [number]: string })
		chrome.clearList(list)
		local lines = 0
		if checked then
			lines += 1
			HudText.role(say(lines, V.CheckThanks, V.CheckTotal), Role.Primary)
		end
		local shown: { MenuState.Entry } = if entries ~= nil then entries else {}
		for _, entry in shown do
			lines += 1
			local words = say(lines, lineOf(entry), wordOf(entry))
			if lastState[entry.id] ~= nil and lastState[entry.id] ~= entry.state then
				flash(words)
			end
			lastState[entry.id] = entry.state
		end
		if lines == 0 then
			chrome.note(list, V.NoOrders)
		end
	end

	return { show = show }
end

return table.freeze(MenuOrders)
