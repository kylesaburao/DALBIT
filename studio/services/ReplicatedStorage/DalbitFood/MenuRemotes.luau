--!strict
-- The MENU panel's remotes, client side (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel wires
-- them): the nine RemoteEvents ServerScriptService.DalbitFood.Menu makes in ReplicatedStorage.DalbitFood.Remotes, by
-- Kit.Food.Menu's Remote<name> names. What the server sends is checked for its shape here, before the panel reads it;
-- the server checks everything the panel sends (MenuRules).
--
--   MenuRemotes.new(remotes, V, connections) -> Remotes   remotes: the Remotes folder; V: Kit.Food.Menu; connections: the
--                                    list the panel owns (every handler's connection goes in it)
--   sends:  order(key, basket, seq)  ORDER: the basket sent for table `key`, with the number the server's answer echoes
--                                    (MenuBasket.send's)
--           check(key)               CHECK: the check asked for at table `key`
--           gift(tableKey, itemKey)  SEND: a gift of the item to the table
--           grill(key)               REQUEST GRILL: the request asked for at table `key` (a second press cancels)
--   hears:  onOpen(fn(key?, place, where, from?))   OpenMenu: key (nil unless a string: the meal is over), the table's
--                                    place and where the player sits (as sent; the panel reads them), and from (the table
--                                    the player's place moved from, nil unless a string)
--           onOrders(fn(key, orders, checked, open?))   Orders for a table: its open orders, whether its check was asked
--                                    for, and its open items (MenuData.open's); dropped (one warning) unless key is
--                                    a string and orders a table
--           onGifts(fn(on, targets))   Gifts: whether gift orders are on (true only for true), the tables a gift may go
--                                    to (none unless a table)
--           onGiftResult(fn(sent, reason?))   GiftResult: whether the gift went (true only for true), and why not (nil
--                                    unless a string)
--           onGrillState(fn(key, chip))   GrillState: the REQUEST GRILL chip's state at table `key` (a TablesideNames.Chip name);
--                                    dropped (one warning) unless key is a string and chip one of those names
--           onOrderResult(fn(seq, taken))   the server's answer on Order itself (MenuServer): the order sent with `seq`
--                                    was taken (true only for true) or refused (the player's toast says why); dropped
--                                    (one warning) unless seq is a whole number
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuRemotes. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuRemotes.luau in the project folder.
local MenuData = require("./MenuData")
local MenuState = require("./MenuState")
local TablesideNames = require("../DalbitTableside/TablesideNames")

local MenuRemotes = {}

export type Remotes = {
	order: (key: string, basket: MenuData.Basket, seq: number) -> (),
	check: (key: string) -> (),
	gift: (tableKey: string, itemKey: string) -> (),
	grill: (key: string) -> (),
	onOpen: (fn: (key: string?, place: any, where: any, from: string?) -> ()) -> (),
	onOrders: (fn: (key: string, orders: { MenuState.Entry }, checked: boolean, open: MenuData.Open?) -> ()) -> (),
	onGifts: (fn: (on: boolean, targets: { MenuState.Target }) -> ()) -> (),
	onGiftResult: (fn: (sent: boolean, reason: string?) -> ()) -> (),
	onGrillState: (fn: (key: string, chip: TablesideNames.Chip) -> ()) -> (),
	onOrderResult: (fn: (seq: number, taken: boolean) -> ()) -> (),
}

local function stringOrNil(value: any): string?
	return if type(value) == "string" then value else nil
end

function MenuRemotes.new(remotes: Instance, V: any, connections: { RBXScriptConnection }): Remotes
	local function remote(name: string): RemoteEvent
		return remotes:WaitForChild(name) :: RemoteEvent
	end
	local OpenMenu, Order, Check = remote(V.RemoteOpen), remote(V.RemoteOrder), remote(V.RemoteCheck)
	local Orders, Gifts, Gift, GiftResult =
		remote(V.RemoteOrders), remote(V.RemoteGifts), remote(V.RemoteGift), remote(V.RemoteGiftResult)
	local Grill, GrillState = remote(V.RemoteGrill), remote(V.RemoteGrillState)
	local Chip = TablesideNames.Chip
	local chips: { [string]: boolean } = { [Chip.Request] = true, [Chip.Asked] = true, [Chip.OrderFirst] = true }

	local function hear(event: RemoteEvent, fn: (...any) -> ())
		connections[#connections + 1] = event.OnClientEvent:Connect(fn)
	end
	-- a malformed message from the server is dropped with one warning per remote, not one per message
	local warned: { [string]: boolean } = {}
	local function drop(name: string)
		if warned[name] == nil then
			warned[name] = true
			warn("MenuRemotes: dropped a malformed " .. name .. " message from the server")
		end
	end

	return {
		order = function(key: string, basket: MenuData.Basket, seq: number)
			Order:FireServer(key, basket, seq)
		end,
		check = function(key: string)
			Check:FireServer(key)
		end,
		gift = function(tableKey: string, itemKey: string)
			Gift:FireServer(tableKey, itemKey)
		end,
		grill = function(key: string)
			Grill:FireServer(key)
		end,
		onGrillState = function(fn)
			hear(GrillState, function(key: any, chip: any)
				if type(key) == "string" and type(chip) == "string" and chips[chip] == true then
					fn(key, chip)
				else
					drop(V.RemoteGrillState)
				end
			end)
		end,
		onOpen = function(fn)
			hear(OpenMenu, function(key: any, place: any, where: any, from: any)
				fn(stringOrNil(key), place, where, stringOrNil(from))
			end)
		end,
		onOrders = function(fn)
			hear(Orders, function(key: any, orders: any, checked: any, open: any)
				if type(key) == "string" and type(orders) == "table" then
					fn(key, orders, checked == true, MenuData.open(open))
				else
					drop(V.RemoteOrders)
				end
			end)
		end,
		onGifts = function(fn)
			hear(Gifts, function(on: any, targets: any)
				fn(on == true, if type(targets) == "table" then targets else {})
			end)
		end,
		onGiftResult = function(fn)
			hear(GiftResult, function(sent: any, reason: any)
				fn(sent == true, stringOrNil(reason))
			end)
		end,
		onOrderResult = function(fn)
			hear(Order, function(seq: any, taken: any)
				if type(seq) == "number" and seq % 1 == 0 then
					fn(seq, taken == true)
				else
					drop(V.RemoteOrder)
				end
			end)
		end,
	}
end

return table.freeze(MenuRemotes)
