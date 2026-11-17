--!strict
-- The order rows over the tablets on this client (brief 71; docs/detail-notes/71/order-row-design.md sections 5 and 6):
-- every tablet Model under Workspace.<Kit.Food.Eat.WorkspaceFolder>.<Kit.Food.Table.TabletsFolder> carries the server's
-- published entries in the OrderRowRules.ATTR.Row attribute; this script decodes them when they change and, for a
-- tablet within Kit.Food.OrderRow.ShowDistance of this player's character (checked every CheckSeconds), draws its row
-- (OrderRowView) in the world over the tablet's Screen part and keeps it up; a tablet beyond the distance or with no
-- entries has no row built. One RenderStepped connection steps the near rows' rings and the slow turn of their
-- models (a turn takes Kit.Food.OrderRow.TurnSeconds; the models hold still while the player's Reduce Motion setting,
-- Kit.Motion.ReduceMotion, is on); it is connected only while a row exists.
-- The item models come from MenuCardFood, the one builder of the MENU cards (FoodRecipes through FoodModels), built
-- once per item key as a template the icons clone, so a change in what the builder makes shows here unchanged.
-- A tablet with no Screen part yet waits for it, unwarned (the part streams in after the Model).
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.OrderRowClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/OrderRowClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- the modules this script requires and the player's GUI folder, by name (their one definition here)
local MODULE = {
	Shared = "DalbitShared",
	Kit = "Kit",
	FoodModels = "FoodModels",
	MenuCardFood = "MenuCardFood",
	MenuCardLayout = "MenuCardLayout",
	MenuData = "MenuData",
	OrderRowRules = "OrderRowRules",
	OrderRowView = "OrderRowView",
}
local PLAYER_GUI = "PlayerGui"

local folder = script.Parent
-- their types, from their fixed locations (types only, never run)
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type FoodModelsT = typeof(require(script.Parent.FoodModels))
type MenuCardFoodT = typeof(require(script.Parent.MenuCardFood))
type MenuCardLayoutT = typeof(require(script.Parent.MenuCardLayout))
type MenuDataT = typeof(require(script.Parent.MenuData))
type OrderRowRulesT = typeof(require(script.Parent.OrderRowRules))
type OrderRowViewT = typeof(require(script.Parent.OrderRowView))
local Kit = require(ReplicatedStorage:WaitForChild(MODULE.Shared):WaitForChild(MODULE.Kit)) :: KitT
local FoodModels = require(folder:WaitForChild(MODULE.FoodModels)) :: FoodModelsT
local MenuCardFood = require(folder:WaitForChild(MODULE.MenuCardFood)) :: MenuCardFoodT
local MenuCardLayout = require(folder:WaitForChild(MODULE.MenuCardLayout)) :: MenuCardLayoutT
local MenuData = require(folder:WaitForChild(MODULE.MenuData)) :: MenuDataT
local OrderRowRules = require(folder:WaitForChild(MODULE.OrderRowRules)) :: OrderRowRulesT
local OrderRowView = require(folder:WaitForChild(MODULE.OrderRowView)) :: OrderRowViewT

local E, T, R = Kit.Food.Eat, Kit.Food.Table, Kit.Food.OrderRow
local ATTR = OrderRowRules.ATTR
local player = Players.LocalPlayer
local playerGui = player:WaitForChild(PLAYER_GUI)

-- the models' turn: the MENU card's view, turning one revolution every TurnSeconds
local FULL_TURN = 360 -- degrees
local card = Kit.Food.Menu.Card
local turnView = table.clone(card)
turnView.TurnSpeed = FULL_TURN / R.TurnSeconds

-- an item's model template, built once by the menu card's builder; nil for an item with no model (the builder warns)
local buildModel = MenuCardFood.new(Kit)
local templates: { [string]: Model? } = {}
local tried: { [string]: boolean } = {}
local function modelOf(key: string): Model?
	if not tried[key] then
		tried[key] = true
		local item = MenuData.find(MenuData.items, key)
		if item == nil then
			warn("OrderRowClient: the published item " .. key .. " is no menu item; its icon shows no model")
		end
		templates[key] = if item ~= nil then buildModel(item) else nil
	end
	return templates[key]
end

-- a row's calls (OrderRowView.View); its entries are OrderRowRules.decode's
type View = { set: ({ any }, number) -> (), step: (number, number) -> (), destroy: () -> () }
type Tablet = {
	entries: { any },
	view: View?,
	conns: { RBXScriptConnection },
}
local tablets: { [Instance]: Tablet } = {}
local warned: { [Instance]: boolean } = {}

local function warnOnce(model: Instance, why: string)
	if warned[model] == nil then
		warned[model] = true
		warn("OrderRowClient: " .. tostring(model:GetFullName()) .. ": " .. why)
	end
end

local stepping: RBXScriptConnection? = nil
local startedAt = os.clock()
local reduceMotion = player:GetAttribute(Kit.Motion.ReduceMotion) == true
player:GetAttributeChangedSignal(Kit.Motion.ReduceMotion):Connect(function()
	reduceMotion = player:GetAttribute(Kit.Motion.ReduceMotion) == true
end)

local function step()
	local yaw = OrderRowRules.viewYaw(reduceMotion, card.Yaw, MenuCardLayout.turn(os.clock() - startedAt, turnView))
	local now = workspace:GetServerTimeNow()
	for _, tablet in tablets do
		if tablet.view ~= nil then
			tablet.view.step(now, yaw)
		end
	end
end

local function anyView(): boolean
	for _, tablet in tablets do
		if tablet.view ~= nil then
			return true
		end
	end
	return false
end

local function syncStepping()
	if anyView() then
		if stepping == nil then
			stepping = RunService.RenderStepped:Connect(step)
		end
	elseif stepping ~= nil then
		stepping:Disconnect()
		stepping = nil
	end
end

local function dropView(tablet: Tablet)
	if tablet.view ~= nil then
		tablet.view.destroy()
		tablet.view = nil
	end
end

-- the row's height above its Screen part's centre: the model's top, Lift clear of it, and half the row
local function liftOf(model: Model, part: BasePart): number
	local box, size = model:GetBoundingBox()
	return (box.Position.Y + size.Y / 2 - part.Position.Y) + R.Lift + R.IconStuds / 2
end

local function ensureView(model: Instance, tablet: Tablet)
	if tablet.view ~= nil or not model:IsA("Model") then
		return
	end
	local part = model:FindFirstChild(FoodModels.PART.Screen)
	if part == nil or not part:IsA("BasePart") then
		return -- not streamed in yet: the next near check tries again
	end
	local view: View = OrderRowView.new({
		Kit = Kit,
		adornee = part,
		gui = playerGui,
		lift = liftOf(model, part),
		modelOf = modelOf,
	})
	tablet.view = view
	view.set(tablet.entries, workspace:GetServerTimeNow())
end

-- the tablet's published entries, decoded; a malformed value warns once and reads as no entries
local function read(model: Instance, tablet: Tablet)
	local raw = model:GetAttribute(ATTR.Row)
	if type(raw) ~= "string" then
		tablet.entries = {}
	else
		local entries, why = OrderRowRules.decode(raw)
		if why ~= nil then
			warnOnce(model, ATTR.Row .. ": " .. why)
		end
		tablet.entries = if entries ~= nil then entries else {}
	end
	local view = tablet.view
	if view ~= nil then
		view.set(tablet.entries, workspace:GetServerTimeNow())
	end
end

-- the near check for one tablet: its row stands within ShowDistance of the character and has entries
local function check(model: Instance, tablet: Tablet, at: Vector3?)
	local part = if model:IsA("Model") then model:FindFirstChild(FoodModels.PART.Screen) else nil
	local near = at ~= nil
		and #tablet.entries > 0
		and part ~= nil
		and part:IsA("BasePart")
		and (part.Position - at).Magnitude <= R.ShowDistance
	if near then
		ensureView(model, tablet)
	else
		dropView(tablet)
	end
end

local function checkAll()
	local character = player.Character
	local at: Vector3? = if character ~= nil then character:GetPivot().Position else nil
	for model, tablet in tablets do
		check(model, tablet, at)
	end
	syncStepping()
end

local function watch(model: Instance)
	if not model:IsA("Model") or tablets[model] ~= nil then
		return
	end
	local tablet: Tablet = { entries = {}, view = nil, conns = {} }
	tablets[model] = tablet
	table.insert(
		tablet.conns,
		model:GetAttributeChangedSignal(ATTR.Row):Connect(function()
			read(model, tablet)
			checkAll()
		end)
	)
	table.insert(
		tablet.conns,
		model.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				dropView(tablet)
				for _, c in tablet.conns do
					c:Disconnect()
				end
				tablets[model], warned[model] = nil, nil
				syncStepping()
			end
		end)
	)
	read(model, tablet)
end

local watchedRoot: Instance? = nil
local rootAdded: RBXScriptConnection? = nil
local function watchRoot()
	local food = workspace:FindFirstChild(E.WorkspaceFolder)
	local root = if food ~= nil then food:FindFirstChild(T.TabletsFolder) else nil
	if root == nil or root == watchedRoot then
		return
	end
	watchedRoot = root
	if rootAdded ~= nil then
		rootAdded:Disconnect()
	end
	for _, child in root:GetChildren() do
		watch(child)
	end
	rootAdded = root.ChildAdded:Connect(watch)
end

local _workspaceAdded = workspace.DescendantAdded:Connect(function(d)
	if d.Name == T.TabletsFolder or d.Name == E.WorkspaceFolder then
		task.defer(watchRoot)
	end
end)
watchRoot()
-- the near check runs for the life of the script
while true do
	checkAll()
	task.wait(R.CheckSeconds)
end
