--!strict
-- The MENU panel's basket (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel): the unsent items a
-- diner has picked, held to Kit.Food.Menu's limits as the server holds an order (MaxPerItem, MaxLines, MaxPerOrder, and
-- the open-items caps MaxOpenPerPlayer and MaxOpenPerDiner through MenuData.full); the server checks again. Pure Luau on
-- plain values, so the offline test (tests/menubasket.luau) drives it. The basket is MenuData's Kept one: kept for the
-- sitting at its table (MenuData.keepOpen, keepMove, keepEnd), so a panel closed and opened again at the same table
-- shows it unchanged.
--
--   MenuBasket.new(V) -> Basket      V is Kit.Food.Menu as published (MaxPerItem, MaxLines, MaxPerOrder and the caps)
--   basket.count(key) -> number      how many of the item `key` are in the basket
--   basket.total() -> number         every item in it (MenuData.total)
--   basket.isEmpty() -> boolean
--   basket.canAdd(key, open?) -> boolean   whether one more of `key` fits the limits and, once the server has sent the
--                                    table's open items (`open`, MenuData's Open), their caps
--   basket.change(key, by, open?) -> boolean   adds `by` (one more, or one less) of `key`; false (and nothing changes)
--                                    when an add does not fit (canAdd)
--   basket.held(open?) -> string?    why the open-items caps hold the order (MenuData.held), nil while it may go
--   basket.take() -> Basket          a copy of the basket to send, the basket emptied
--   basket.keepOpen(key), basket.keepMove(from, to), basket.keepEnd()   MenuData's Kept handling on this basket
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuBasket. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuBasket.luau in the project folder.
local MenuData = require("./MenuData")

local MenuBasket = {}

export type Basket = {
	count: (key: string) -> number,
	total: () -> number,
	isEmpty: () -> boolean,
	canAdd: (key: string, open: MenuData.Open?) -> boolean,
	change: (key: string, by: number, open: MenuData.Open?) -> boolean,
	held: (open: MenuData.Open?) -> string?,
	take: () -> MenuData.Basket,
	keepOpen: (key: string) -> (),
	keepMove: (from: string, to: string) -> (),
	keepEnd: () -> (),
}

function MenuBasket.new(V: any): Basket
	local kept = MenuData.kept()
	local items: MenuData.Basket = kept.basket -- the one table MenuData's Kept holds; never replaced, only cleared
	local maxItem: number, maxLines: number, maxOrder: number = V.MaxPerItem, V.MaxLines, V.MaxPerOrder

	local function count(key: string): number
		local n = items[key]
		return if n ~= nil then n else 0
	end

	local function canAdd(key: string, open: MenuData.Open?): boolean
		local total = MenuData.total(items)
		return count(key) < maxItem
			and total < maxOrder
			and (items[key] ~= nil or MenuData.lines(items) < maxLines)
			and (open == nil or MenuData.full(total + 1, open, V) == nil)
	end

	local function change(key: string, by: number, open: MenuData.Open?): boolean
		if by > 0 and not canAdd(key, open) then
			return false
		end
		local n = count(key) + by
		if n > 0 then
			items[key] = n
		else
			items[key] = nil
		end
		return true
	end

	return {
		count = count,
		total = function(): number
			return MenuData.total(items)
		end,
		isEmpty = function(): boolean
			return next(items) == nil
		end,
		canAdd = canAdd,
		change = change,
		held = function(open: MenuData.Open?): string?
			return if open ~= nil then MenuData.held(items, open, V) else nil
		end,
		take = function(): MenuData.Basket
			local sent = table.clone(items)
			table.clear(items)
			return sent
		end,
		keepOpen = function(key: string)
			MenuData.keepOpen(kept, key)
		end,
		keepMove = function(from: string, to: string)
			MenuData.keepMove(kept, from, to)
		end,
		keepEnd = function()
			MenuData.keepEnd(kept)
		end,
	}
end

return table.freeze(MenuBasket)
