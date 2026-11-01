--!strict
-- The tablets' screens on this client (brief 22 item 44, brief 36 panel 12; docs/detail-notes/6b/interfaces.md "6b3"
-- C8): every tablet Model under Workspace.<Kit.Food.Eat.WorkspaceFolder>.<Kit.Food.Table.TabletsFolder> that carries the
-- Screen attribute (TabletScreen.ATTR) gets this client's own screen on its lit Screen part (TabletDraw): the header row
-- (the house wordmark, TABLE n from TableNumber), then TabletScreen.content's parts for its Screen: the menu prompt
-- (glyph, the lit MENU button, TAP TO ORDER), an order on its way (glyph, ORDER ON ITS WAY, the order's line from
-- OrderLine) or the thank-you (THANK YOU over 0 WON), in Kit.Food.Tablet's words. It redraws when Screen, TableNumber or
-- OrderLine changes, and when its Screen part arrives after the Model (streaming: FoodDevices.tablet streams the Model
-- Atomic, and its ChildAdded covers a part that still comes later); it drops a tablet's screen and its connections when
-- the tablet goes. A tablet with a Screen attribute and no Screen part yet waits for the part, unwarned.
-- A tablet with no Screen attribute is left alone. The glyphs are the shared drawn icon set's (ReplicatedStorage.
-- DalbitPlayer.HudIcons: meat and cloche), drawn into the screen's SurfaceGui as TabletDraw's `icon`.
-- The Workspace's connection lasts as long as this script; the Tablets folder's is disconnected when a new folder
-- replaces it.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.TabletScreenClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the modules this script requires and the player's GUI folder, by name (their one definition here)
local MODULE = {
	Shared = "DalbitShared",
	Kit = "Kit",
	FoodModels = "FoodModels",
	TabletScreen = "TabletScreen",
	TabletDraw = "TabletDraw",
	PlayerFolder = "DalbitPlayer",
	HudIcons = "HudIcons",
}
local PLAYER_GUI = "PlayerGui"

local folder = script.Parent
-- their types, from their fixed locations (types only, never run)
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type FoodModelsT = typeof(require(script.Parent.FoodModels))
type TabletScreenT = typeof(require(script.Parent.TabletScreen))
type TabletDrawT = typeof(require(script.Parent.TabletDraw))
type HudIconsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
local Kit = require(ReplicatedStorage:WaitForChild(MODULE.Shared):WaitForChild(MODULE.Kit)) :: KitT
local FoodModels = require(folder:WaitForChild(MODULE.FoodModels)) :: FoodModelsT
local TabletScreen = require(folder:WaitForChild(MODULE.TabletScreen)) :: TabletScreenT
local TabletDraw = require(folder:WaitForChild(MODULE.TabletDraw)) :: TabletDrawT
local HudIcons = require(ReplicatedStorage:WaitForChild(MODULE.PlayerFolder):WaitForChild(MODULE.HudIcons)) :: HudIconsT

local E, T, W = Kit.Food.Eat, Kit.Food.Table, Kit.Food.Tablet
local ATTR = TabletScreen.ATTR
local playerGui = Players.LocalPlayer:WaitForChild(PLAYER_GUI)

-- the drawing seam's dependencies: the glyphs from the shared drawn icon set (HudIcons, at Kit.Display.IconLarge), and
-- the layout's sizes and widest word, read once
local iconNames: { [string]: string } = {
	[TabletScreen.GLYPH.Meat] = HudIcons.Name.meat,
	[TabletScreen.GLYPH.Cloche] = HudIcons.Name.cloche,
}
local ICON = table.freeze(iconNames)
local function icon(parent: GuiObject, glyph: string, px: number): GuiObject
	return HudIcons.new(parent, ICON[glyph], { size = px })
end
local DEPS = { icon = icon, glyphSize = Kit.Display.IconLarge }
local FIT = TabletDraw.sizes(Kit, DEPS)
-- each drawn tablet's screen (TabletDraw's Drawn)
type Drawn = { show: (any) -> (), destroy: () -> () }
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
		d.destroy()
		drawn[model] = nil
	end
end

local function draw(model: Instance)
	local screen = model:GetAttribute(ATTR.Screen)
	if screen == nil then
		drop(model) -- no Screen yet: nothing to show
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
		d = TabletDraw.new(part, playerGui, Kit, DEPS, FIT)
		drawn[model] = d
	end
	d.show(TabletScreen.content(screen, model:GetAttribute(ATTR.TableNumber), model:GetAttribute(ATTR.OrderLine), W))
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
	table.insert(
		conns,
		model:GetAttributeChangedSignal(ATTR.OrderLine):Connect(function()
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
