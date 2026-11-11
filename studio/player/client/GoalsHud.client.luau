--!strict
-- The retention HUD (brief 61 item 45), on each client: it listens to the goals server's View remote
-- (ReplicatedStorage.DalbitGoals.View, GoalsNames.Remote) into one GoalsStore, registers the GOALS tab with the MOON panel
-- (MoonGoalsTab.install), and shows the FIRST NIGHT pill: a small black-glass pill ("FIRST NIGHT 2/6: EAT A MEAL") with a
-- HIDE chip in one row, its top TopStack's (the Goals slot, under the ON SHIFT rows), centred or in the strip left of an
-- open edge panel (GoalsPillRules.centreX), hidden once FIRST NIGHT is finished or hidden (the payload's
-- pill is empty) and while the staff banner holds the top (MoonRules.bannerUntil). HIDE and a tab's SWAP go to the goals
-- server's Request remote (GoalsNames.Action).
-- Connections: every one is held in `connections` and ended when the HUD's GUI is destroyed (it never resets).
-- Values: Kit.MoonPanel (the Moon Configuration beside this script) and Kit.Display (HudLook, the shared Kit); names: GoalsNames.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.GoalsHud. Mirror of
-- studio/player/client/GoalsHud.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EdgeBox = require("./EdgeBox")
local GoalsConfig = require("../DalbitGoals/GoalsConfig")
local GoalsNames = require("../DalbitGoals/GoalsNames")
local GoalsPillRules = require("./GoalsPillRules")
local GoalsStore = require("./GoalsStore")
local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local MoonGoalsTab = require("./MoonGoalsTab")
local MoonRules = require("./MoonRules")
local PlayerNames = require("./PlayerNames")
local SettingsRules = require("./SettingsRules")
local SkyNames = require("../DalbitSky/SkyNames")
local TopStack = require("./TopStack")

type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type SayOnceT = typeof(require(ReplicatedStorage.DalbitShared.SayOnce))

local WARN = "DalbitGoals.GoalsHud: "
local SHARED = PlayerNames.Shared

local player = Players.LocalPlayer
local folder = script.Parent
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local shared = ReplicatedStorage:WaitForChild(P.Shared)
local Kit = require(shared:WaitForChild(P.Kit)) :: KitT
local SayOnce = require(shared:WaitForChild(GoalsNames.Module.SayOnce)) :: SayOnceT
local say = SayOnce.new(warn)
local moon = folder:WaitForChild(PlayerNames.Config.Moon)
local V: any = moon:GetAttributes() -- Kit.MoonPanel by name, published before the Configuration's Parent
local sync = ReplicatedStorage:WaitForChild(SkyNames.Inst.SkySync)
local goals = ReplicatedStorage:WaitForChild(GoalsNames.Remote.Folder)
local viewRemote = goals:WaitForChild(GoalsNames.Remote.View) :: RemoteEvent
local requestRemote = goals:WaitForChild(GoalsNames.Remote.Request) :: RemoteEvent
local EDGE_OPEN, EDGE_BOX = Kit.Display.EdgeOpenAttribute, Kit.Display.EdgeBoxAttribute

local SIZE_PROPERTY = "AbsoluteSize"
local connections: { RBXScriptConnection } = {}
local store = GoalsStore.new()

local function request(action: string, slot: string?)
	requestRemote:FireServer(action, slot)
end

table.insert(
	connections,
	viewRemote.OnClientEvent:Connect(function(payload: unknown)
		if not store.set(payload) then
			say("payload", WARN .. "a goals payload that is not a view and a pill is dropped")
		end
	end)
)
MoonGoalsTab.install(store, request, say)

-- ---------------------------------------------------------------- the pill
local gui = Instance.new("ScreenGui")
gui.Name = GoalsNames.Gui.Hud
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the MOON panel's GUI
gui.DisplayOrder = V.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local row = Instance.new("Frame")
row.Name = GoalsNames.Tab
row.BackgroundTransparency = 1
row.AutomaticSize = Enum.AutomaticSize.XY
row.Size = UDim2.fromOffset(0, 0)
row.AnchorPoint = Vector2.new(0.5, 0)
row.Visible = false
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, HudLook.number(HudLook.Name.RowGap))
layout.Parent = row
local scale = Instance.new("UIScale")
scale.Parent = row
local pill = HudChips.pill(row, { text = "", size = HudNames.PillSize.Small })
pill.root.LayoutOrder = 1
local hide = HudChips.chip(row, {
	text = GoalsConfig.Words.Hide,
	state = HudNames.State.Rest,
	role = HudNames.ButtonRole.Tertiary,
	onActivated = function()
		request(GoalsNames.Action.Hide, nil)
	end,
})
hide.root.LayoutOrder = 2
row.Parent = gui
local releaseSlot = TopStack.claim(TopStack.Slot.Goals, row)

local PLACE: GoalsPillRules.Place = {
	ScreenMargin = V.ScreenMargin,
	ButtonGap = V.ButtonGap,
}

-- the open edge panel's left edge in this GUI's px, nil while none is open (the toast's own clearance)
local function panelLeft(): number?
	local open = player:GetAttribute(EDGE_OPEN)
	if type(open) ~= "string" then
		return nil
	end
	local box = EdgeBox.read(player, EdgeBox.name(EDGE_BOX, open), gui.AbsolutePosition)
	return if box ~= nil then box.x else nil
end

local function place()
	local camera = workspace.CurrentCamera
	local s = SettingsRules.scale(if camera ~= nil then camera.ViewportSize.Y else V.ReferenceHeight, V)
	scale.Scale = s
	local x = GoalsPillRules.centreX(gui.AbsoluteSize.X, row.AbsoluteSize.X, panelLeft(), s, PLACE)
	row.Position = UDim2.new(0, x, row.Position.Y.Scale, row.Position.Y.Offset)
end

local bannerWait: thread? = nil
local refresh: () -> ()
function refresh()
	local payload = store.get()
	local text = if payload ~= nil then payload.pill else ""
	local bannerUntil = MoonRules.bannerUntil(sync:GetAttribute(V.BannerAttribute), V)
	local now = workspace:GetServerTimeNow()
	local show = GoalsPillRules.shown(text, bannerUntil, now)
	row.Visible = show
	if bannerWait ~= nil then
		task.cancel(bannerWait)
		bannerWait = nil
	end
	if text ~= "" and not show then
		-- the pill returns when the banner has faded; the wait clears itself first, so refresh never cancels its own thread
		bannerWait = task.delay(bannerUntil - now, function()
			bannerWait = nil
			refresh()
		end)
	end
	if show then
		HudChips.text(pill, text)
		place()
	end
end

table.insert(connections, store.changed:Connect(refresh))
table.insert(connections, sync:GetAttributeChangedSignal(V.BannerAttribute):Connect(refresh))
local function watchSize(watched: Instance)
	table.insert(connections, watched:GetPropertyChangedSignal(SIZE_PROPERTY):Connect(place))
end
watchSize(row)
watchSize(gui)
table.insert(
	connections,
	player.AttributeChanged:Connect(function(attribute: string)
		if attribute == EDGE_OPEN or EdgeBox.isName(EDGE_BOX, attribute) then
			place()
		end
	end)
)
table.insert(
	connections,
	gui.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
		releaseSlot()
		HudChips.destroy(hide)
	end)
)
gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
