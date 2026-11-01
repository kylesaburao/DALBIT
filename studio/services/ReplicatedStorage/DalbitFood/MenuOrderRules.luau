--!strict
-- The MENU panel's YOUR ORDERS list, its rules (brief 36 panel 10; ReplicatedStorage.DalbitFood.MenuOrders draws from
-- them): pure Luau on the server's open orders and Kit.Food.Menu's values as published (`V`), so the offline test
-- (studio/services/ReplicatedStorage/DalbitFood/tests/orderbar.luau) checks them. The list for a table:
--   once the check was asked for, the message CheckThanks with CheckTotal at its right;
--   a line per open order: its items in the menu's order as one row (MenuLayout.orderLine: the first and +N MORE), and
--     at its right its state's word (State<state>) or, in StepState, its step's (Step<step>, the slowest item's); a line
--     whose state changed since it was last shown is highlighted;
--   with no open order, NoOrders.
--
--   MenuOrderRules.word(V, entry) -> string          an order's state or step word ("" with none)
--   MenuOrderRules.line(V, items, entry) -> string   an order's one row of items
--   MenuOrderRules.plan(V, items, entries, checked, lastState) -> Plan   the list for a table's open orders (nil before
--                                    the server sent them); lastState (order id -> the state last shown) is updated
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuOrderRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuOrderRules.luau in the project folder.
local MenuData = require("./MenuData")
local MenuLayout = require("./MenuLayout")
local MenuState = require("./MenuState")

local MenuOrderRules = {}

local STATE_PREFIX, STEP_PREFIX = "State", "Step" -- Kit.Food.Menu's State<state> and Step<step> words

export type Line = { words: string, state: string, changed: boolean }
export type Plan = {
	message: boolean, -- the check's message leads the list
	lines: { Line },
	empty: boolean, -- no open order: NoOrders
}

function MenuOrderRules.word(V: any, entry: MenuState.Entry): string
	local word = if entry.state == V.StepState and entry.step ~= nil
		then V[STEP_PREFIX .. entry.step]
		else V[STATE_PREFIX .. entry.state]
	return if word ~= nil then word else ""
end

function MenuOrderRules.line(V: any, items: { MenuData.Item }, entry: MenuState.Entry): string
	local parts = {}
	for _, item in items do
		local n = entry.items[item.key]
		if n ~= nil then
			table.insert(parts, { count = n, name = item.name })
		end
	end
	return MenuLayout.orderLine(V, parts)
end

function MenuOrderRules.plan(
	V: any,
	items: { MenuData.Item },
	entries: { MenuState.Entry }?,
	checked: boolean,
	lastState: { [number]: string }
): Plan
	local lines: { Line } = {}
	local shown: { MenuState.Entry } = if entries ~= nil then entries else {}
	for _, entry in shown do
		local last = lastState[entry.id]
		table.insert(lines, {
			words = MenuOrderRules.line(V, items, entry),
			state = MenuOrderRules.word(V, entry),
			changed = last ~= nil and last ~= entry.state,
		})
		lastState[entry.id] = entry.state
	end
	return { message = checked, lines = lines, empty = #lines == 0 }
end

return table.freeze(MenuOrderRules)
