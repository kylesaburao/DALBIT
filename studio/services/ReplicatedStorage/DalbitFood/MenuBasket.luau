--!strict
-- The MENU panel's basket (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel): the unsent items a
-- diner has picked, held to Kit.Food.Menu's limits as the server holds an order (MaxPerItem, MaxLines, MaxPerOrder, and
-- the open-items caps MaxOpenPerPlayer and MaxOpenPerDiner through MenuData.full); the server checks again. Pure Luau on
-- plain values, so the offline test (tests/menubasket.luau) drives it. The basket is MenuData's Kept one: kept for the
-- sitting at its table (MenuData.keepOpen, keepMove, keepEnd), so a panel closed and opened again at the same table
-- shows it unchanged. An order sent is kept, under the number it went with, until the server answers it (MenuRemotes'
-- onOrderResult): taken, it goes; refused, it comes back into the basket, so the player need not pick it again.
--
--   MenuBasket.new(V) -> Basket      V is Kit.Food.Menu as published (MaxPerItem, MaxLines, MaxPerOrder and the caps)
--   basket.count(key) -> number      how many of the item `key` are in the basket
--   basket.total() -> number         every item in it (MenuData.total)
--   basket.isEmpty() -> boolean
--   basket.canAdd(key, open?) -> boolean   whether one more of `key` fits the limits and, once the server has sent the
--                                    table's open items (`open`, MenuData's Open), their caps
--   basket.canSet(key, quantity, open?), basket.set(key, quantity, open?) -> boolean   checks or commits a draft
--                                    atomically against current caps. Reductions (including zero) always fit.
--   basket.change(key, by, open?) -> boolean   adds `by` (one more, or one less) of `key`; false (and nothing changes)
--                                    when an add does not fit (canAdd)
--   basket.held(open?) -> string?    why the open-items caps hold the order (MenuData.held), nil while it may go
--   basket.take() -> Basket          a copy of the basket to send, the basket emptied
--   basket.send(key) -> (number, Basket)   ORDER at table `key`: the number the order goes with (MenuRemotes.order's
--                                    seq, one more than the last) and the basket taken (take), kept under that number
--   basket.answered(seq, taken, open?) -> (boolean, number)   the server's answer to the order sent with `seq`: whether
--                                    any of it came back into the basket, and how many of its items are lost. Taken, or
--                                    an unknown seq (answered already, or sent before the meal ended: keepEnd forgets the
--                                    orders sent): nothing comes back and none are lost. Refused: its items come back
--                                    (change, one at a time, against the limits and `open`'s caps; one that does not fit
--                                    is lost) while the basket is kept at the order's table (keepMove moves the orders
--                                    sent with it); kept at another table, every item is lost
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
	canSet: (key: string, quantity: number, open: MenuData.Open?) -> boolean,
	set: (key: string, quantity: number, open: MenuData.Open?) -> boolean,
	change: (key: string, by: number, open: MenuData.Open?) -> boolean,
	held: (open: MenuData.Open?) -> string?,
	take: () -> MenuData.Basket,
	send: (key: string) -> (number, MenuData.Basket),
	answered: (seq: number, taken: boolean, open: MenuData.Open?) -> (boolean, number),
	keepOpen: (key: string) -> (),
	keepMove: (from: string, to: string) -> (),
	keepEnd: () -> (),
}

function MenuBasket.new(V: any): Basket
	local kept = MenuData.kept()
	local items: MenuData.Basket = kept.basket -- the one table MenuData's Kept holds; never replaced, only cleared
	local maxItem: number, maxLines: number, maxOrder: number = V.MaxPerItem, V.MaxLines, V.MaxPerOrder
	-- the orders sent and not yet answered: seq -> the table it went to and its items
	local sent: { [number]: { key: string, items: MenuData.Basket } } = {}
	local lastSeq = 0

	local function count(key: string): number
		local n = items[key]
		return if n ~= nil then n else 0
	end

	local function canSet(key: string, quantity: number, open: MenuData.Open?): boolean
		if quantity < 0 or quantity % 1 ~= 0 then
			return false
		end
		local delta = quantity - count(key)
		if delta <= 0 then
			return true
		end
		local total = MenuData.total(items) + delta
		return quantity <= MenuData.itemLimit(key, maxItem)
			and total <= maxOrder
			and (items[key] ~= nil or MenuData.lines(items) < maxLines)
			and (open == nil or MenuData.full(total, open, V) == nil)
	end

	local function set(key: string, quantity: number, open: MenuData.Open?): boolean
		if not canSet(key, quantity, open) then
			return false
		end
		if quantity > 0 then
			items[key] = quantity
		else
			items[key] = nil
		end
		return true
	end

	local function change(key: string, by: number, open: MenuData.Open?): boolean
		return (by == -1 or by == 1) and set(key, math.max(0, count(key) + by), open)
	end

	local function take(): MenuData.Basket
		local copy = table.clone(items)
		table.clear(items)
		return copy
	end

	local function answered(seq: number, taken: boolean, open: MenuData.Open?): (boolean, number)
		local order = sent[seq]
		sent[seq] = nil
		if order == nil or taken then
			return false, 0
		end
		if kept.key ~= order.key then
			return false, MenuData.total(order.items)
		end
		local back, dropped = false, 0
		for key, n in order.items do
			for _ = 1, n do
				if change(key, 1, open) then
					back = true
				else
					dropped += 1
				end
			end
		end
		return back, dropped
	end

	return {
		count = count,
		total = function(): number
			return MenuData.total(items)
		end,
		isEmpty = function(): boolean
			return next(items) == nil
		end,
		canAdd = function(key: string, open: MenuData.Open?): boolean
			return canSet(key, count(key) + 1, open)
		end,
		canSet = canSet,
		set = set,
		change = change,
		held = function(open: MenuData.Open?): string?
			return if open ~= nil then MenuData.held(items, open, V) else nil
		end,
		take = take,
		send = function(key: string): (number, MenuData.Basket)
			lastSeq += 1
			local copy = take()
			sent[lastSeq] = { key = key, items = copy }
			return lastSeq, copy
		end,
		answered = answered,
		keepOpen = function(key: string)
			MenuData.keepOpen(kept, key)
		end,
		keepMove = function(from: string, to: string)
			MenuData.keepMove(kept, from, to)
			for _, order in sent do
				if order.key == from then
					order.key = to
				end
			end
		end,
		keepEnd = function()
			MenuData.keepEnd(kept)
			table.clear(sent)
		end,
	}
end

return table.freeze(MenuBasket)
