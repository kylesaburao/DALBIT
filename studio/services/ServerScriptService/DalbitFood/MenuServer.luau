--!strict
-- The MENU panel's server half (phase 6b1, decisions 3 and 38; Kit.Food.Menu), required by its starter
-- (ServerScriptService.DalbitFood.Menu) and the food runtime (ServerScriptService.DalbitFood.Food); it runs once, on the
-- first require:
--   Publishes Kit.Food.Menu as the Configuration ReplicatedStorage.DalbitFood.Menu (one attribute per entry; the items,
--   MenuData.items, as JSON in the ItemsAttribute) and makes the Folder ReplicatedStorage.DalbitFood.Remotes (kept when
--   it exists: other slices' remotes live in it too) with its RemoteEvents, all at start (an old copy of each is
--   replaced):
--     OpenMenu (server to client): the table's key, its place (hooks.placeOf) and its title row (hooks.whereOf: { name,
--       seat? } at a tablet place, nil at a grill), or nil to close the panel (the player stood up or walked away).
--     Order (client to server): the table's key, a basket { [itemKey] = count } and the client's number for it (seq, a
--       whole number); a refill item in it refills the dishes. The server answers each order on Order itself (server to
--       client): the seq it came with and whether it was taken (hooks.onOrder returned true: the kitchen made its
--       ticket) or refused, so the panel keeps the basket until then and puts a refused one back. A seq that is not a whole number gets no answer; it is only
--       ever echoed.
--     Check (client to server): the table's key.
--     Grill (client to server): the table's key; REQUEST GRILL, a second press cancels (hooks.onGrill).
--     GrillState (server to client): the table's key and its chip's state (TablesideNames.Chip), to every player seated there.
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
--   not held to the caps (its ticket is not the giver's order); the food runtime holds a table to
--   Kit.Food.Menu.GiftMaxOpen unfinished gifts (FoodBus.sendGift's TooManyGifts, back on GiftResult).
--   A refused order or check (a bad key, the rate limit, mayOrderAt or mayCheckAt, a basket the rules refuse) goes to
--   hooks.onRefused(player, kind, reason) (kind MenuRules.KIND's, reason MenuRules.Reason's or MenuData.Reason's),
--   which the food runtime turns into the player's toast (FoodNotice); until it is set, a warning. A refused gift's
--   reason goes back on GiftResult, as its other refusals do.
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

local FoodNames = require("./FoodNames")
local MenuRules = require("./MenuRules")

local MODULE = FoodNames.MODULE
local KIND, REASON = MenuRules.KIND, MenuRules.Reason

-- Kit's and MenuData's types (a type only, never run)
type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type MenuDataT = typeof(require(game.ReplicatedStorage.DalbitFood.MenuData))

local Kit = require(ServerStorage:WaitForChild(MODULE.Build):WaitForChild(MODULE.Kit)) :: KitT
local V = Kit.Food.Menu
local folder = ReplicatedStorage:WaitForChild(V.Folder)
local MenuData = require(folder:WaitForChild(MODULE.MenuData)) :: MenuDataT

local items = MenuData.items
MenuData.addBayBar(items, V, Kit.SkyCar.Bar.Place)
local itemsOk, itemsWhy, itemsWhere = MenuData.checkAll(items, V)
assert(
	itemsOk,
	"DalbitFood: the menu data is not Kit.Food.Menu's vocabulary: "
		.. tostring(itemsWhy)
		.. " at "
		.. tostring(itemsWhere)
)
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
	local stale = remotes:FindFirstChild(name)
	if stale then
		stale:Destroy()
	end
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local openMenu, order, check, orders =
	remote(V.RemoteOpen), remote(V.RemoteOrder), remote(V.RemoteCheck), remote(V.RemoteOrders)
local gifts, gift, giftResult = remote(V.RemoteGifts), remote(V.RemoteGift), remote(V.RemoteGiftResult)
local grill, grillState = remote(V.RemoteGrill), remote(V.RemoteGrillState)

-- ---------------------------------------------------------------- hooks for the kitchen and the tables
export type Hooks = {
	selectAt: (player: Player, tableKey: string) -> boolean,
	mayOrderAt: (player: Player, tableKey: string) -> boolean,
	mayCheckAt: (player: Player, tableKey: string) -> boolean,
	mayGrillAt: (player: Player, tableKey: string) -> boolean,
	placeOf: (tableKey: string) -> string,
	onOrder: (player: Player, tableKey: string, basket: { [string]: number }) -> boolean,
	onCheck: (player: Player, tableKey: string) -> (),
	onGrill: (player: Player, tableKey: string) -> (),
	onGift: (player: Player, toKey: string, itemKey: string) -> (boolean, string?),
	onOpen: (player: Player, tableKey: string) -> (),
	openOf: (player: Player, tableKey: string) -> any,
	whereOf: (player: Player, tableKey: string) -> any,
	onRefused: (player: Player, kind: string, reason: string) -> (),
}

local MenuServer = {}
local hooks: Hooks
hooks = {
	-- Explicit selection precedes opening or counting an order. A follow only refreshes the existing panel.
	selectAt = function(_player: Player, _tableKey: string): boolean
		return false
	end,
	-- Whether `player` may order or ask for the check at the table `tableKey`.
	mayOrderAt = function(_player: Player, _tableKey: string): boolean
		return true
	end,
	-- Whether `player` may ask for the check at the table `tableKey`: as for an order unless the runtime says otherwise.
	mayCheckAt = function(player: Player, tableKey: string): boolean
		return hooks.mayOrderAt(player, tableKey)
	end,
	-- Whether `player` may press REQUEST GRILL at the table `tableKey`: as for the check unless the runtime says otherwise.
	mayGrillAt = function(player: Player, tableKey: string): boolean
		return hooks.mayCheckAt(player, tableKey)
	end,
	-- The place the table `tableKey` serves (one of Kit.Food.Menu.Places): its items are the ones that may be ordered there.
	placeOf = function(_tableKey: string): string
		return V.DefaultPlace
	end,
	-- A clean order: `basket` ({ [itemKey] = count }) from `player` at `tableKey`. The kitchen makes its ticket; true when
	-- it did (the panel's answer: taken), false when the order went nowhere (refused: the panel puts the basket back).
	onOrder = function(_player: Player, _tableKey: string, _basket: { [string]: number }): boolean
		return false
	end,
	-- A request for the check at `tableKey`.
	onCheck = function(_player: Player, _tableKey: string) end,
	-- A press on REQUEST GRILL at `tableKey` (a second press cancels): the runtime opens or closes the request.
	onGrill = function(_player: Player, _tableKey: string) end,
	-- A clean gift: one `itemKey` from `player` to the table `toKey`; true, or false and why (the panel shows it).
	onGift = function(_player: Player, _toKey: string, _itemKey: string): (boolean, string?)
		return false, REASON.NoRule
	end,
	-- The panel was opened for `player` at `tableKey`: whatever the panel shows is sent again.
	onOpen = function(_player: Player, _tableKey: string) end,
	-- The open items at `tableKey` now, { player, table, seated } (MenuData's Open), that an order from `player` is held
	-- to; nil holds no caps.
	openOf = function(_player: Player, _tableKey: string): any
		return nil
	end,
	-- The panel's title row for `player` at `tableKey`, OpenMenu's `where`: { name, seat? } at a tablet place, nil at a
	-- grill (the panel reads the player's Dine there).
	whereOf = function(_player: Player, _tableKey: string): any
		return nil
	end,
	-- A request of `kind` (MenuRules.KIND) from `player` was refused for `reason` (MenuRules.Reason, MenuData.Reason):
	-- the runtime tells the player (FoodNotice); until it is set, a warning.
	onRefused = function(player: Player, kind: string, reason: string)
		warn(
			"MenuServer: "
				.. player.Name
				.. "'s "
				.. kind
				.. " refused: "
				.. reason
				.. " (no onRefused hook to tell them)"
		)
	end,
}
MenuServer.hooks = hooks
MenuServer.items = items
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
	if not hooks.selectAt(player, tableKey) then
		hooks.onRefused(player, KIND.Order, REASON.NotHere)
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

-- Sends `player` the REQUEST GRILL chip's state at the table (a TablesideNames.Chip name); a malformed one is dropped with a
-- warning.
function MenuServer.showGrill(player: Player, tableKey: string, chip: string)
	if rules.tableKey(tableKey) == nil or type(chip) ~= "string" then
		warn(
			"MenuServer: a REQUEST GRILL state for "
				.. tostring(tableKey)
				.. " was not sent: it is not a key and a chip name"
		)
		return
	end
	grillState:FireClient(player, tableKey, chip)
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
-- The key and the rate limit every request passes first, then `may`: the key when it may go on, else nil and why
-- (MenuRules.Reason: BadKey, TooSoon, NotHere)
local function admit(player: Player, kind: string, tableKey: any, may: (Player, string) -> boolean): (string?, string?)
	local key, bad = rules.tableKey(tableKey)
	if key == nil then
		return nil, bad or REASON.BadKey
	end
	if not limiter.allow(player, kind, os.clock()) then
		return nil, REASON.TooSoon
	end
	if not may(player, key) then
		return nil, REASON.NotHere
	end
	return key, nil
end

-- a refused request: the runtime tells the player why (hooks.onRefused)
local function refuse(player: Player, kind: string, reason: string)
	hooks.onRefused(player, kind, reason)
end

-- the answer to an order sent with `seq` (echoed only when it is a whole number): taken or refused
local function answer(player: Player, seq: any, taken: boolean)
	if type(seq) == "number" and seq % 1 == 0 then
		order:FireClient(player, seq, taken)
	end
end

order.OnServerEvent:Connect(function(player: Player, tableKey: any, basket: any, seq: any)
	local key, why = admit(player, KIND.Order, tableKey, hooks.mayOrderAt)
	if key == nil then
		refuse(player, KIND.Order, why or REASON.BadKey)
		answer(player, seq, false)
		return
	end
	local clean, bad = rules.basket(basket, hooks.placeOf(key), attributesOf(player))
	-- A visit can transfer open drink tickets. Count the resulting TABLE before admission.
	if clean ~= nil then
		if not hooks.selectAt(player, key) then
			bad = REASON.NotHere
		else
			bad = MenuData.full(MenuData.total(clean), hooks.openOf(player, key), V)
		end
	end
	if clean == nil or bad ~= nil then
		refuse(player, KIND.Order, bad or REASON.Empty)
		answer(player, seq, false)
		return
	end
	answer(player, seq, hooks.onOrder(player, key, clean) == true)
end)
check.OnServerEvent:Connect(function(player: Player, tableKey: any)
	local key, why = admit(player, KIND.Check, tableKey, hooks.mayCheckAt)
	if key == nil then
		refuse(player, KIND.Check, why or REASON.BadKey)
		return
	end
	hooks.onCheck(player, key)
end)
-- REQUEST GRILL: the key, the rate limit and the table's membership, as the check; what it does is hooks.onGrill's
grill.OnServerEvent:Connect(function(player: Player, tableKey: any)
	local key, why = admit(player, KIND.Grill, tableKey, hooks.mayGrillAt)
	if key == nil then
		refuse(player, KIND.Grill, why or REASON.BadKey)
		return
	end
	hooks.onGrill(player, key)
end)
-- a gift: the table to send to is any table (the player sits at their own), so the key is not held to mayOrderAt; the
-- item must be one a single order could carry to that table (its place, what the player has unlocked), and a free refill
-- is no gift. A refusal goes back on GiftResult with its reason (the panel shows GiftWord<Reason>)
gift.OnServerEvent:Connect(function(player: Player, toKey: any, itemKey: any)
	local key, bad = rules.tableKey(toKey)
	if key == nil then
		giftResult:FireClient(player, false, bad or REASON.BadKey)
		return
	end
	if not limiter.allow(player, KIND.Gift, os.clock()) then
		giftResult:FireClient(player, false, REASON.TooSoon)
		return
	end
	local clean, why = rules.basket(
		if type(itemKey) == "string" then { [itemKey] = 1 } else nil,
		hooks.placeOf(key),
		attributesOf(player)
	)
	local item = if clean ~= nil then MenuData.find(items, itemKey) else nil
	if item ~= nil and item.refill then
		clean, why = nil, REASON.NotAGift
	end
	if clean == nil then
		giftResult:FireClient(player, false, why)
		return
	end
	local sent, reason = hooks.onGift(player, key, itemKey)
	giftResult:FireClient(player, sent == true, reason)
end)
Players.PlayerRemoving:Connect(limiter.forget)

return MenuServer
