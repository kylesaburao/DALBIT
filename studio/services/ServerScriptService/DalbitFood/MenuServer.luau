-- The MENU panel's server half (phase 6b1, decisions 3 and 38; Kit.Food.Menu), required by its starter
-- (ServerScriptService.DalbitFood.Menu) and the food runtime (ServerScriptService.DalbitFood.Food); it runs once, on the
-- first require:
--   Publishes Kit.Food.Menu as the Configuration ReplicatedStorage.DalbitFood.Menu (one attribute per entry; the items,
--   MenuData.items, as JSON in the ItemsAttribute) and makes the Folder ReplicatedStorage.DalbitFood.Remotes (kept when
--   it exists: other slices' remotes live in it too) with its RemoteEvents, all at start (an old copy of each is
--   replaced):
--     OpenMenu (server to client): the table's key, its place (hooks.placeOf) and its title row (hooks.whereOf: { name,
--       seat? } at a tablet place, nil at a grill), or nil to close the panel (the player stood up or walked away).
--     Order (client to server): the table's key and a basket { [itemKey] = count }; a refill item in it refills the dishes.
--     Check (client to server): the table's key.
--     Orders (server to client): the table's key, its open orders, a list of { id, items { [itemKey] = count },
--       state "Sent" | "Cooking" | "ChefPlate" | "OnItsWay", step (one of Kit.Food.Menu.Steps: the word the line shows
--       in StepState, MenuData.step) }, whether the check has been asked for, and the open items { player, table,
--       seated } (MenuData's Open: the player's and the table's items not yet delivered and the diners seated there;
--       nil until hooks.openOf is set), which the panel's counters and held ORDER read.
--     Gifts (server to client): whether gift orders are on, and the tables a gift may go to, a list of
--       { key, name, seated }; the panel shows its SEND chip only while they are on.
--     Gift (client to server): the table to send to and the item key.
--     GiftResult (server to client): whether the gift went, and the reason when not.
--   Each request from a client is held to MenuRules (a short key, the per-player rate limit, then for an order or a gift
--   a clean basket within the limits, the table's place and what the player has unlocked, and for an order the
--   open-items caps on hooks.openOf's counts) before it reaches MenuServer.hooks.onOrder, onCheck or onGift. A gift is
--   not held to the caps (its ticket is not the giver's order).
--   Who may order where is hooks.mayOrderAt's, who may ask for the check hooks.mayCheckAt's (mayOrderAt's unless set), the place a table serves hooks.placeOf's, its title row hooks.whereOf's,
--   a panel opening hooks.onOpen's; the food runtime sets them (until then: anyone, the default place, no title row, and
--   requests go nowhere).
--   MenuServer.showMenu(player, key?), showOrders(player, key, list, checked, open) and showGifts(player, on, targets)
--   send the three server-to-client remotes.
-- The rules are MenuRules; the data MenuData.
-- ModuleScript at ServerScriptService.DalbitFood.MenuServer. Mirror of
-- studio/services/ServerScriptService/DalbitFood/MenuServer.luau in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local V = Kit.Food.Menu
local folder = ReplicatedStorage:WaitForChild(V.Folder)
local MenuData = require(folder:WaitForChild("MenuData"))
local MenuRules = require(script.Parent:WaitForChild("MenuRules"))

local items = MenuData.items
local ok, reason, where = MenuData.checkAll(items, V)
assert(ok, "DalbitFood: the menu data is not Kit.Food.Menu's vocabulary: " .. tostring(reason) .. " at " .. tostring(where))
local rules = MenuRules.new(MenuData, items, V)
local limiter = rules.limiter()

-- ---------------------------------------------------------------- publish
local old = folder:FindFirstChild(V.ConfigName)
if old then
	old:Destroy()
end
local config = Instance.new("Configuration")
config.Name = V.ConfigName
for name, value in V do
	if type(value) ~= "table" then
		config:SetAttribute(name, value)
	end
end
config:SetAttribute(V.ItemsAttribute, HttpService:JSONEncode(items))
config.Parent = folder

local remotes = folder:FindFirstChild(V.RemotesName)
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = V.RemotesName
	remotes.Parent = folder
end
local function remote(name: string): RemoteEvent
	local old = remotes:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local openMenu, order, check, orders = remote(V.RemoteOpen), remote(V.RemoteOrder), remote(V.RemoteCheck),
	remote(V.RemoteOrders)
local gifts, gift, giftResult = remote(V.RemoteGifts), remote(V.RemoteGift), remote(V.RemoteGiftResult)

-- ---------------------------------------------------------------- hooks for the kitchen and the tables
local MenuServer = {}
MenuServer.hooks = {
	-- Whether `player` may order or ask for the check at the table `tableKey`.
	mayOrderAt = function(player: Player, tableKey: string): boolean
		return true
	end,
	-- Whether `player` may ask for the check at the table `tableKey`: as for an order unless the runtime says otherwise.
	mayCheckAt = function(player: Player, tableKey: string): boolean
		return MenuServer.hooks.mayOrderAt(player, tableKey)
	end,
	-- The place the table `tableKey` serves (one of Kit.Food.Menu.Places): its items are the ones that may be ordered there.
	placeOf = function(tableKey: string): string
		return V.DefaultPlace
	end,
	-- A clean order: `basket` ({ [itemKey] = count }) from `player` at `tableKey`. The kitchen makes its ticket.
	onOrder = function(player: Player, tableKey: string, basket: { [string]: number }) end,
	-- A request for the check at `tableKey`.
	onCheck = function(player: Player, tableKey: string) end,
	-- A clean gift: one `itemKey` from `player` to the table `toKey`; true, or false and why (the panel shows it).
	onGift = function(player: Player, toKey: string, itemKey: string): (boolean, string?)
		return false, "NoRule"
	end,
	-- The panel was opened for `player` at `tableKey`: whatever the panel shows is sent again.
	onOpen = function(player: Player, tableKey: string) end,
	-- The open items at `tableKey` now, { player, table, seated } (MenuData's Open), that an order from `player` is held
	-- to; nil holds no caps.
	openOf = function(player: Player, tableKey: string): any
		return nil
	end,
	-- The panel's title row for `player` at `tableKey`, OpenMenu's `where`: { name, seat? } at a tablet place, nil at a
	-- grill (the panel reads the player's Dine there).
	whereOf = function(player: Player, tableKey: string): any
		return nil
	end,
}
MenuServer.items = items
local hooks = MenuServer.hooks
-- the player's attributes by name: what a locked item (MenuData's `unlock`) is checked against
local function attributesOf(player: Player): (string) -> any
	return function(name: string)
		return player:GetAttribute(name)
	end
end

-- Opens the MENU panel for `player` at the table `tableKey`, with the table's place and its title row (hooks.whereOf);
-- nil closes it.
function MenuServer.showMenu(player: Player, tableKey: string?)
	if tableKey == nil then
		openMenu:FireClient(player, nil)
		return
	end
	openMenu:FireClient(player, tableKey, hooks.placeOf(tableKey), hooks.whereOf(player, tableKey))
	hooks.onOpen(player, tableKey)
end

-- The player's place moved from fromKey to toKey (a SWITCH, brief 22 item 38): a panel open at fromKey goes on at toKey
-- and a basket kept there moves with it; a closed panel stays closed (OpenMenu's fourth value, fromKey)
function MenuServer.follow(player: Player, fromKey: string, toKey: string)
	openMenu:FireClient(player, toKey, hooks.placeOf(toKey), hooks.whereOf(player, toKey), fromKey)
	hooks.onOpen(player, toKey)
end

-- Sends `player` the table's open orders, whether its check was asked for and its open items ({ player, table, seated },
-- or nil); a list or counts that are not well formed are dropped with a warning.
function MenuServer.showOrders(player: Player, tableKey: string, list: { any }, checked: boolean?, open: any?)
	local clean, why = rules.orders(list)
	if not clean then
		warn("DalbitFood: orders for " .. tableKey .. " not sent: " .. tostring(why))
		return
	end
	local counts = if open ~= nil then MenuData.open(open) else nil
	if open ~= nil and not counts then
		warn("DalbitFood: open items for " .. tableKey .. " not sent: not { player, table, seated }")
	end
	orders:FireClient(player, tableKey, clean, checked == true, counts)
end

-- Sends `player` whether gift orders are on and the tables a gift may go to ({ key, name, seated } each).
function MenuServer.showGifts(player: Player, on: boolean, targets: { any })
	local clean = {}
	for _, t in targets do
		if rules.tableKey(t.key) and type(t.name) == "string" and type(t.seated) == "number" then
			table.insert(clean, { key = t.key, name = t.name, seated = t.seated })
		end
	end
	gifts:FireClient(player, on == true, clean)
end

-- ---------------------------------------------------------------- requests
-- The key and the rate limit every request passes first; the key when it may go on, else nil.
local function admit(player: Player, kind: string, tableKey: any, may: (Player, string) -> boolean): string?
	local key = rules.tableKey(tableKey)
	if not key or not limiter.allow(player, kind, os.clock()) or not may(player, key) then
		return nil
	end
	return key
end

order.OnServerEvent:Connect(function(player: Player, tableKey: any, basket: any)
	local key = admit(player, "Order", tableKey, hooks.mayOrderAt)
	if not key then
		return
	end
	local clean = rules.basket(basket, hooks.placeOf(key), attributesOf(player), hooks.openOf(player, key))
	if clean then
		hooks.onOrder(player, key, clean)
	end
end)
check.OnServerEvent:Connect(function(player: Player, tableKey: any)
	local key = admit(player, "Check", tableKey, hooks.mayCheckAt)
	if key then
		hooks.onCheck(player, key)
	end
end)
-- a gift: the table to send to is any table (the player sits at their own), so the key is not held to mayOrderAt; the
-- item must be one a single order could carry to that table (its place, what the player has unlocked), and a free refill
-- is no gift
gift.OnServerEvent:Connect(function(player: Player, toKey: any, itemKey: any)
	local key = rules.tableKey(toKey)
	if not key or not limiter.allow(player, "Gift", os.clock()) then
		return
	end
	local clean, why = rules.basket(if type(itemKey) == "string" then { [itemKey] = 1 } else nil, hooks.placeOf(key),
		attributesOf(player))
	if clean and MenuData.find(items, itemKey).refill then
		clean, why = nil, "NotAGift"
	end
	if not clean then
		giftResult:FireClient(player, false, why)
		return
	end
	local sent, reason = hooks.onGift(player, key, itemKey)
	giftResult:FireClient(player, sent == true, reason)
end)
Players.PlayerRemoving:Connect(limiter.forget)

return MenuServer
