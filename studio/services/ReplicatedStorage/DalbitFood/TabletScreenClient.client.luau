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
-- The thank-you shows the meal's summary when the tablet carries one (brief 74 item 13): the Summary attribute (the table's
-- totals, JSON, written by FoodSummary at a CHECK with SummaryAt) as MealSummaryRules' rows in pages of Kit.Food.Eat.
-- Summary.PageRows, each page for PageSeconds (TabletScreen.pageAt from SummaryAt on the server's clock; one timer to the
-- next page, ended when the tablet drops or the screen changes). The player's own MOON is private: it never comes from
-- the attribute but from the OwnMoon remote (EatDepthNames.REMOTE: the server fires it to this player alone as
-- (summaryAt, moon)), and its MOON EARNED row shows only on the tablet whose SummaryAt equals that summaryAt; every other
-- viewer sees the table's totals alone (the Card view). A summary that does not decode is warned once and the plain
-- thank-you shows.
-- A tablet with no Screen attribute is left alone. The glyphs are the shared drawn icon set's (ReplicatedStorage.
-- DalbitPlayer.HudIcons: meat and cloche), drawn into the screen's SurfaceGui as TabletDraw's `icon`.
-- The Workspace's connection lasts as long as this script; the Tablets folder's is disconnected when a new folder
-- replaces it.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.TabletScreenClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.client.luau in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EatDepthNames = require("./EatDepthNames")
local MealSummaryRules = require("./MealSummaryRules")
local TabletScreen = require("./TabletScreen")

-- the modules this script requires and the player's GUI folder, by name (their one definition here)
local MODULE = {
	Shared = "DalbitShared",
	Kit = "Kit",
	FoodModels = "FoodModels",
	TabletDraw = "TabletDraw",
	PlayerFolder = "DalbitPlayer",
	HudIcons = "HudIcons",
}
local PLAYER_GUI = "PlayerGui"

local folder = script.Parent
-- their types, from their fixed locations (types only, never run)
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type FoodModelsT = typeof(require(script.Parent.FoodModels))
type TabletDrawT = typeof(require(script.Parent.TabletDraw))
type HudIconsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
local Kit = require(ReplicatedStorage:WaitForChild(MODULE.Shared):WaitForChild(MODULE.Kit)) :: KitT
local FoodModels = require(folder:WaitForChild(MODULE.FoodModels)) :: FoodModelsT
local TabletDraw = require(folder:WaitForChild(MODULE.TabletDraw)) :: TabletDrawT
local HudIcons = require(ReplicatedStorage:WaitForChild(MODULE.PlayerFolder):WaitForChild(MODULE.HudIcons)) :: HudIconsT

local E, T, W = Kit.Food.Eat, Kit.Food.Table, Kit.Food.Tablet
local ATTR = TabletScreen.ATTR
local SUMMARY = E.Summary
local SUMMARY_ATTR = EatDepthNames.ATTR
local CODEC: MealSummaryRules.Codec = {
	encode = function(value: any): string
		return HttpService:JSONEncode(value)
	end,
	decode = function(text: string): any
		return HttpService:JSONDecode(text)
	end,
}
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
-- each thank-you's page timer (one delay to its next page)
local pageTimers: { [Instance]: thread } = {}
-- this player's own MOON as the server last sent it, for the summary written at `at` (OwnMoon); nil before any
local ownMoon: { at: number, moon: number }? = nil

local function warnOnce(model: Instance, why: string)
	if warned[model] == nil then
		warned[model] = true
		warn("TabletScreenClient: " .. tostring(model:GetFullName()) .. ": " .. why)
	end
end

local function stopTimer(model: Instance)
	local timer = pageTimers[model]
	if timer ~= nil then
		task.cancel(timer)
		pageTimers[model] = nil
	end
end

local function drop(model: Instance)
	stopTimer(model)
	local d = drawn[model]
	if d ~= nil then
		d.destroy()
		drawn[model] = nil
	end
end

local draw: (model: Instance) -> ()

-- the summary the tablet's attribute holds, nil with none (or one that does not decode, warned once)
local function summaryOf(model: Instance): (MealSummaryRules.Summary?, number?)
	local text = model:GetAttribute(SUMMARY_ATTR.Summary)
	local at = model:GetAttribute(SUMMARY_ATTR.SummaryAt)
	if type(text) ~= "string" or type(at) ~= "number" then
		return nil, nil
	end
	local summary = MealSummaryRules.decode(text, CODEC)
	if summary == nil then
		warnOnce(model, "its Summary attribute is not a meal summary; showing the plain thank-you")
		return nil, nil
	end
	return summary, at
end

-- the summary page shown now on a thank-you screen (and the timer to the next page), nil with no summary
local function pageOf(model: Instance): TabletScreen.Page?
	local summary, at = summaryOf(model)
	if summary == nil or at == nil then
		return nil
	end
	local mine = ownMoon
	local view: MealSummaryRules.View = "Card"
	if mine ~= nil and mine.at == at then
		summary.moon, view = mine.moon, "Tablet"
	end
	local pages = TabletScreen.pages(MealSummaryRules.rows(summary, SUMMARY.Words, view), SUMMARY.PageRows)
	if #pages == 0 then
		return nil
	end
	local now = workspace:GetServerTimeNow()
	local shown = TabletScreen.pageAt(now, at, SUMMARY.PageSeconds, #pages)
	if #pages > 1 and pageTimers[model] == nil then
		pageTimers[model] = task.delay(TabletScreen.nextPageIn(now, at, SUMMARY.PageSeconds), function()
			pageTimers[model] = nil
			draw(model)
		end)
	end
	return { title = SUMMARY.Words.Title, rows = pages[shown] }
end

function draw(model: Instance)
	stopTimer(model)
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
	local page = if screen == TabletScreen.SCREEN.ThankYou then pageOf(model) else nil
	d.show(
		TabletScreen.content(screen, model:GetAttribute(ATTR.TableNumber), model:GetAttribute(ATTR.OrderLine), W, page)
	)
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
	for _, name in { ATTR.OrderLine, SUMMARY_ATTR.Summary, SUMMARY_ATTR.SummaryAt } do
		table.insert(
			conns,
			model:GetAttributeChangedSignal(name):Connect(function()
				draw(model)
			end)
		)
	end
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

-- this player's own MOON arrives on its own remote (made by the server's FoodBondWorld, maybe after this script runs)
local function listenOwnMoon()
	local remotes = folder:WaitForChild(Kit.Food.Menu.RemotesName)
	local remote = remotes:WaitForChild(EatDepthNames.REMOTE.OwnMoon)
	if not remote:IsA("RemoteEvent") then
		warn("TabletScreenClient: " .. EatDepthNames.REMOTE.OwnMoon .. " is not a RemoteEvent")
		return
	end
	remote.OnClientEvent:Connect(function(at: unknown, moon: unknown)
		if type(at) ~= "number" or type(moon) ~= "number" then
			warn("TabletScreenClient: a malformed " .. EatDepthNames.REMOTE.OwnMoon .. " message from the server")
			return
		end
		ownMoon = { at = at, moon = moon }
		for model in watched do
			draw(model)
		end
	end)
end
task.spawn(listenOwnMoon)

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
