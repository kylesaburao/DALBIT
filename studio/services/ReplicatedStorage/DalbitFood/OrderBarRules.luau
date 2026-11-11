--!strict
-- The MENU panel's ORDER bar, its rules (brief 36 panel 10; ReplicatedStorage.DalbitFood.OrderBar draws from them): pure
-- Luau on plain numbers and Kit.Food.Menu's values as published (`V`), so the offline test
-- (studio/services/ReplicatedStorage/DalbitFood/tests/orderbar.luau) checks them. The bar, PanelPadding inside the panel:
--   the counters: YOU at the left and TABLE at the right, two columns SectionGap apart, each its words
--     (OpenPlayerFormat, OpenTableFormat: the open items with the basket over their cap) over a progress rail
--     OrderRailHeight tall, RowGap apart; a counter at its cap is lit;
--   SectionGap, then ORDER across the bar, RowGap, then CHECK and JOIN in equal halves RowGap apart, and at the grill
--   tables (`grill`) RowGap and the REQUEST GRILL chip across the bar.
--
--   OrderBarRules.fraction(count, cap) -> number     a rail's fill: count of cap, from 0 to 1 (0 with no cap)
--   OrderBarRules.counters(V, open, n) -> Counters?  YOU's and TABLE's words, lit and fill with the basket's `n` items
--                                    over `open` (MenuData.Open, the server's open items); nil before the server sent them
--   OrderBarRules.orderWord(V, n, held) -> string    ORDER's words: why the caps hold the order (HeldWord<held>), else
--                                    OrderEmptyText, OrderOneFormat or OrderItemsFormat with the basket's count
--   OrderBarRules.layout(V, folded?, grill?) -> Layout       the bar's boxes (Layout's type); folded (brief 36 answer 22, a
--                                    short screen once YOUR ORDERS is down to one line): the rails fold into the
--                                    counters' words, each counter its words' line alone; grill adds REQUEST GRILL's row
-- ModuleScript at ReplicatedStorage.DalbitFood.OrderBarRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/OrderBarRules.luau in the project folder.
local MenuData = require("./MenuData")

local OrderBarRules = {}

local HELD_PREFIX = "HeldWord" -- Kit.Food.Menu's HeldWord<Reason>

export type Counter = { text: string, lit: boolean, fill: number }
export type Counters = { you: Counter, table: Counter }

export type Layout = {
	innerW: number, -- the bar's width: the panel's inside PanelPadding
	columnW: number, -- a counter's column: half the bar less half a SectionGap
	halfW: number, -- CHECK or JOIN: half the bar less half a RowGap
	counterH: number, -- a counter: its words' line, RowGap, its rail (folded: its words' line)
	buttonsH: number, -- ORDER, RowGap, CHECK and JOIN (and, with grill, RowGap and REQUEST GRILL)
	height: number, -- the bar: the counters, SectionGap, the buttons
}

function OrderBarRules.fraction(count: number, cap: number): number
	if cap <= 0 then
		return 0
	end
	return math.clamp(count / cap, 0, 1)
end

local function counter(format: string, count: number, cap: number): Counter
	return { text = string.format(format, count, cap), lit = count >= cap, fill = OrderBarRules.fraction(count, cap) }
end

function OrderBarRules.counters(V: any, open: MenuData.Open?, n: number): Counters?
	if open == nil then
		return nil
	end
	local mine, all = MenuData.caps(open.seated, V)
	return {
		you = counter(V.OpenPlayerFormat, open.player + n, mine),
		table = counter(V.OpenTableFormat, open.table + n, all),
	}
end

function OrderBarRules.orderWord(V: any, n: number, held: string?): string
	if held ~= nil then
		return V[HELD_PREFIX .. held] -- every MenuData.held reason has its word (tests/orderbar.luau)
	end
	if n <= 0 then
		return V.OrderEmptyText
	end
	return string.format(if n == 1 then V.OrderOneFormat else V.OrderItemsFormat, n)
end

function OrderBarRules.layout(V: any, folded: boolean?, grill: boolean?): Layout
	local innerW = V.PanelWidth - 2 * V.PanelPadding
	local counterH = if folded == true then V.LabelHeight else V.LabelHeight + V.RowGap + V.OrderRailHeight
	local buttonsH = 2 * V.ChipHeight + V.RowGap
	if grill == true then
		buttonsH += V.ChipHeight + V.RowGap
	end
	return table.freeze({
		innerW = innerW,
		columnW = (innerW - V.SectionGap) / 2,
		halfW = (innerW - V.RowGap) / 2,
		counterH = counterH,
		buttonsH = buttonsH,
		height = counterH + V.SectionGap + buttonsH,
	})
end

return table.freeze(OrderBarRules)
