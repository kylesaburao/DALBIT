-- The MENU panel's server half (phase 6b1, decisions 3 and 38; Kit.Food.Menu):
--   Publishes Kit.Food.Menu as the Configuration ReplicatedStorage.DalbitFood.Menu (one attribute per entry; the items,
--   MenuData.items, as JSON in the ItemsAttribute) and makes the Folder ReplicatedStorage.DalbitFood.Remotes with its
--   five RemoteEvents, all at start (an old copy is replaced):
--     OpenMenu (server to client): the table's key, or nil to close the panel (the player stood up or walked away).
--     Order (client to server): the table's key and a basket { [itemKey] = count }.
--     Refill (client to server): the table's key.
--     Check (client to server): the table's key.
--     Orders (server to client): the table's key and its open orders, a list of { id, items { [itemKey] = count },
--       state "Sent" | "Cooking" | "OnItsWay" }.
--   Each request from a client is held to MenuRules (a short key, the per-player rate limit, then for an order a clean
--   basket within the limits and the table's place) before it reaches onOrder, onRefill or onCheck: the stubs below,
--   which the kitchen replaces. Who may order where is mayOrderAt's, true for now; the place a table serves is placeOf's.
-- The rules are MenuRules; the data MenuData.
-- Script at ServerScriptService.DalbitFood.Menu. Mirror of studio/services/ServerScriptService/DalbitFood/Menu.server.luau
-- in the project folder.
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

local oldRemotes = folder:FindFirstChild(V.RemotesName)
if oldRemotes then
	oldRemotes:Destroy()
end
local remotes = Instance.new("Folder")
remotes.Name = V.RemotesName
local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local openMenu, order, refill, check, orders =
	remote(V.RemoteOpen), remote(V.RemoteOrder), remote(V.RemoteRefill), remote(V.RemoteCheck), remote(V.RemoteOrders)
remotes.Parent = folder

-- ---------------------------------------------------------------- hooks for the kitchen and the tables
-- Whether `player` may order, ask for a refill or ask for the check at the table `tableKey`: the seat and the party
-- are the tables' to say; true until they are wired.
local function mayOrderAt(player: Player, tableKey: string): boolean
	return true
end

-- The place the table `tableKey` serves (one of Kit.Food.Menu.Places): its items are the ones that may be ordered there.
local function placeOf(tableKey: string): string
	return V.DefaultPlace
end

-- A clean order: `basket` ({ [itemKey] = count }) from `player` at `tableKey`. The kitchen makes its ticket.
local function onOrder(player: Player, tableKey: string, basket: { [string]: number }) end

-- A request for the banchan to be refilled at `tableKey`.
local function onRefill(player: Player, tableKey: string) end

-- A request for the check at `tableKey`.
local function onCheck(player: Player, tableKey: string) end

-- Opens the MENU panel for `player` at the table `tableKey`; nil closes it.
local function showMenu(player: Player, tableKey: string?)
	openMenu:FireClient(player, tableKey)
end

-- Sends `player` the table's open orders; a list that is not well formed is dropped with a warning.
local function showOrders(player: Player, tableKey: string, list: { any })
	local clean, why = rules.orders(list)
	if not clean then
		warn("DalbitFood: orders for " .. tableKey .. " not sent: " .. tostring(why))
		return
	end
	orders:FireClient(player, tableKey, clean)
end

-- ---------------------------------------------------------------- requests
-- The key and the rate limit every request passes first; the key when it may go on, else nil.
local function admit(player: Player, kind: string, tableKey: any): string?
	local key = rules.tableKey(tableKey)
	if not key or not limiter.allow(player, kind, os.clock()) or not mayOrderAt(player, key) then
		return nil
	end
	return key
end

order.OnServerEvent:Connect(function(player: Player, tableKey: any, basket: any)
	local key = admit(player, "Order", tableKey)
	if not key then
		return
	end
	local clean = rules.basket(basket, placeOf(key))
	if clean then
		onOrder(player, key, clean)
	end
end)
refill.OnServerEvent:Connect(function(player: Player, tableKey: any)
	local key = admit(player, "Refill", tableKey)
	if key then
		onRefill(player, key)
	end
end)
check.OnServerEvent:Connect(function(player: Player, tableKey: any)
	local key = admit(player, "Check", tableKey)
	if key then
		onCheck(player, key)
	end
end)
Players.PlayerRemoving:Connect(limiter.forget)
