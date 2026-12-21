--!strict
-- One GoalsStore supplies the MOON tab and the FIRST NIGHT status action.
local Fusion = require("../Packages/Fusion")
local Status = require("./MoonStatus")
local View = require("./MoonStatusView")
local Host = require("./HudHost")
local Regions = require("./HudRegions")
local Types = require("./HudTypes")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GoalsConfig = require("../DalbitGoals/GoalsConfig")
local GoalsNames = require("../DalbitGoals/GoalsNames")
local GoalsStore = require("./GoalsStore")
local HudViewport = require("./HudViewport")
local HudNames = require("./HudNames")
local MoonGoalsTab = require("./MoonGoalsTab")
local PlayerNames = require("./PlayerNames")

type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type SayOnceT = typeof(require(ReplicatedStorage.DalbitShared.SayOnce))

local WARN = "DalbitGoals.GoalsHud: "
local SHARED = PlayerNames.Shared

local player = Players.LocalPlayer
local folder = script.Parent
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local shared = ReplicatedStorage:WaitForChild(P.Shared)
local SayOnce = require(shared:WaitForChild(GoalsNames.Module.SayOnce)) :: SayOnceT
local say = SayOnce.new(warn)
local moon = folder:WaitForChild(PlayerNames.Config.Moon)
local V: any = moon:GetAttributes() -- Kit.MoonPanel by name, published before the Configuration's Parent
local goals = ReplicatedStorage:WaitForChild(GoalsNames.Remote.Folder)
local viewRemote = goals:WaitForChild(GoalsNames.Remote.View) :: RemoteEvent
local requestRemote = goals:WaitForChild(GoalsNames.Remote.Request) :: RemoteEvent

local connections: { RBXScriptConnection } = {}
local store = GoalsStore.new()

local function request(action: string, slot: string?, day: number?)
	requestRemote:FireServer(action, slot, day)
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
local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = GoalsNames.Gui.Hud,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = V.DisplayOrder,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui),
}) :: ScreenGui
local holder = scope:New("Frame")({ Parent = gui, Visible = false, BackgroundTransparency = 1 }) :: Frame
local compact = scope:Value(false)
local spec = scope:Value(nil :: Types.SlotPillSpec?)
local row =
	View.mount(scope, { gui = gui, slot = HudNames.Slot.Status, compact = compact, spec = spec, placed = false })
row.Parent = holder
local function hide()
	request(GoalsNames.Action.Hide, nil, nil)
end
local function refresh()
	local payload = store.get()
	spec:set(Status.goal(if payload ~= nil then payload.pill else "", GoalsConfig.Words.Hide, hide))
	Host.invalidate()
end
table.insert(connections, store.changed:Connect(refresh))
table.insert(connections, row:GetPropertyChangedSignal("AbsoluteSize"):Connect(Host.invalidate))
table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(Host.invalidate))
table.insert(
	scope,
	Host.claim(gui.Name, function(screen)
		compact:set(screen.phone == true)
		local size = row.AbsoluteSize
		if not gui.Enabled or Fusion.peek(spec) == nil or size.X <= 0 then
			return nil
		end
		return {
			region = Regions.Region.TopStack,
			visible = true,
			priority = Host.Priority.Status,
			size = {
				w = size.X,
				h = size.Y,
			},
		}
	end, function(box)
		holder.Visible = box ~= nil
		if box ~= nil then
			holder.Position = UDim2.fromOffset(box.x, box.y)
			holder.Size = UDim2.fromOffset(box.w, box.h)
		end
	end)
)
table.insert(
	connections,
	gui.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
		Fusion.doCleanup(scope)
	end)
)
HudViewport.confine(gui)
refresh()
