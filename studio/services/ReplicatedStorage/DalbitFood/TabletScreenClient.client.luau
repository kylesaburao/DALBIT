--!strict
-- The tablets' screens on this client (brief 22 item 44; docs/detail-notes/6b/interfaces.md "6b3" C8): every tablet
-- Model under Workspace.<Kit.Food.Eat.WorkspaceFolder>.<Kit.Food.Table.TabletsFolder> that carries the Screen attribute
-- (TabletScreen.ATTR) gets this client's own SurfaceGui on its lit Screen part (FoodModels.note with a parent: one
-- label a line, in Kit.Food.Models.TabletNote's spacing, which is Kit.Display's), showing TabletScreen.lines: TABLE n
-- over MENU (MENU alone with no TableNumber), ON ITS WAY, THANK YOU (Kit.Food.Tablet's words). It redraws when Screen or
-- TableNumber changes, and when its Screen part arrives after the Model (streaming: FoodDevices.tablet streams the Model
-- Atomic, and its ChildAdded covers a part that still comes later); it drops a tablet's gui and its connections when the
-- tablet goes. A tablet with a Screen attribute and no Screen part yet waits for the part, unwarned.
-- A tablet with no Screen attribute is left alone: the server's note (FoodModels.note on the screen part, set by
-- Food.server's tabletNotes) still shows there. When the food server writes Screen, it stops setting that note (one
-- writer per screen).
-- The Workspace's connection lasts as long as this script; the Tablets folder's is disconnected when a new folder
-- replaces it.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.TabletScreenClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the modules this script requires and the player's GUI folder, by name (their one definition here)
local MODULE = { Shared = "DalbitShared", Kit = "Kit", FoodModels = "FoodModels", TabletScreen = "TabletScreen" }
local PLAYER_GUI = "PlayerGui"

local folder = script.Parent
-- their types, from their fixed locations (types only, never run)
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type FoodModelsT = typeof(require(script.Parent.FoodModels))
type TabletScreenT = typeof(require(script.Parent.TabletScreen))
local Kit = require(ReplicatedStorage:WaitForChild(MODULE.Shared):WaitForChild(MODULE.Kit)) :: KitT
local FoodModels = require(folder:WaitForChild(MODULE.FoodModels)) :: FoodModelsT
local TabletScreen = require(folder:WaitForChild(MODULE.TabletScreen)) :: TabletScreenT

local E, T, W = Kit.Food.Eat, Kit.Food.Table, Kit.Food.Tablet
local ATTR = TabletScreen.ATTR
local playerGui = Players.LocalPlayer:WaitForChild(PLAYER_GUI)

type Drawn = { gui: any, text: string }
local drawn: { [Instance]: Drawn } = {}
-- each watched tablet's connections, disconnected when it goes
local watched: { [Instance]: { RBXScriptConnection } } = {}
local warned: { [Instance]: boolean } = {}

local function warnOnce(model: Instance, why: string)
	if warned[model] == nil then
		warned[model] = true
		warn("TabletScreenClient: " .. tostring(model:GetFullName()) .. ": " .. why)
	end
end

local function drop(model: Instance)
	local d = drawn[model]
	if d ~= nil then
		d.gui:Destroy()
		drawn[model] = nil
	end
end

local function draw(model: Instance)
	local screen = model:GetAttribute(ATTR.Screen)
	if screen == nil then
		drop(model) -- no Screen yet: the server's note shows
		return
	end
	if not TabletScreen.isScreen(screen) then
		warnOnce(model, "Screen " .. tostring(screen) .. " is none of TabletScreen.SCREEN; showing Menu's")
	end
	local part = model:FindFirstChild(FoodModels.PART.Screen)
	if part == nil or not part:IsA("BasePart") then
		return -- its Screen part has not streamed in yet: watch's ChildAdded draws when it does
	end
	local d = drawn[model]
	if d == nil then
		d = { gui = FoodModels.note(part, W.GuiName, playerGui), text = "" }
		drawn[model] = d
	end
	local lines = TabletScreen.lines(screen, model:GetAttribute(ATTR.TableNumber), W)
	local text = table.concat(lines, "\n")
	if text ~= d.text then
		d.text = text
		FoodModels.setNote(d.gui, lines)
	end
end

local function watch(model: Instance)
	if not model:IsA("Model") or watched[model] ~= nil then
		return
	end
	local conns: { RBXScriptConnection } = {}
	watched[model] = conns
	table.insert(
		conns,
		model:GetAttributeChangedSignal(ATTR.Screen):Connect(function()
			draw(model)
		end)
	)
	table.insert(
		conns,
		model:GetAttributeChangedSignal(ATTR.TableNumber):Connect(function()
			draw(model)
		end)
	)
	-- its Screen part may stream in after it
	table.insert(
		conns,
		model.ChildAdded:Connect(function(child)
			if child.Name == FoodModels.PART.Screen then
				draw(model)
			end
		end)
	)
	table.insert(
		conns,
		model.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				drop(model)
				for _, c in conns do
					c:Disconnect()
				end
				watched[model], warned[model] = nil, nil
			end
		end)
	)
	task.defer(draw, model)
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
