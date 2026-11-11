--!strict
-- Line: THE LINE's server runtime (brief 61 item 52; docs/detail-notes/61/phase2-design.md "THE LINE"), thin wiring. It
-- binds DalbitWork.LineHooks so a Cook job's steps are graded (LineSession over ReplicatedStorage.DalbitLine.LineSteps),
-- sends the cook the current timed step on the remote LineNames.Folder/LineNames.Remote, bumps the perfectDishes stat
-- through ProfileApi, and runs ORDER RUSH (LineRush over the kitchen's rail, LineRushLight at the rail).
-- A dish's station is found with DalbitWork.JobStations from WorkConfig.Cook.Methods[method].station; its cook seconds are
-- Kit.Food.Kitchen.Classes[class].cook of the dish's kitchen class (MenuData's class through Kit.Food.Table.KitchenClass,
-- or the dish key itself when it is a kitchen class). ModuleScript-free script at ServerScriptService.DalbitLine.Line.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local GoalsNames = require(ReplicatedStorage.DalbitGoals.GoalsNames)
local LineNames = require(ReplicatedStorage.DalbitLine.LineNames)
local LineRush = require(ReplicatedStorage.DalbitLine.LineRush)
local LineConfig = require(ReplicatedStorage.DalbitLine.LineConfig)
local LineSteps = require(ReplicatedStorage.DalbitLine.LineSteps)
local MenuData = require(ReplicatedStorage.DalbitFood.MenuData)
local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local JobStations = require(ServerScriptService.DalbitWork.JobStations)
local LineHooks = require(ServerScriptService.DalbitWork.LineHooks)
local WorkPaths = require(ServerScriptService.DalbitWork.WorkPaths)
local LineRushLight = require("./LineRushLight")
local LineServerConfig = require("./LineServerConfig")
local LineSession = require("./LineSession")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type FoodBusT = typeof(require(ServerScriptService.DalbitNpcs.FoodBus))
type KitchenT = typeof(require(ServerScriptService.DalbitNpcs.Kitchen))
type ProfileApiT = typeof(require(ServerScriptService.DalbitProfile.ProfileApi))

local say = SayOnce.new(warn)
local scope = Scope.new()

local build = ServerStorage:WaitForChild(PlaceNames.Build)
local Kit = require(build:WaitForChild(PlaceNames.Kit)) :: KitT
local Plan = require(build:WaitForChild(PlaceNames.Plan)) :: PlanT
local npcs = ServerScriptService:WaitForChild(WorkPaths.Npcs)
local FoodBus = require(npcs:WaitForChild(WorkPaths.Npc.FoodBus)) :: FoodBusT
local Kitchen = require(npcs:WaitForChild(WorkPaths.Npc.Kitchen)) :: KitchenT
local ProfileApi =
	require(ServerScriptService:WaitForChild(WorkPaths.ProfileServer):WaitForChild(WorkPaths.ProfileApi)) :: ProfileApiT

local W = WorkConfig.build(Kit :: WorkConfig.KitView, Plan)
local stations = JobStations.new({ Kit = Kit, Plan = Plan, W = W, hooks = { tables = nil, setting = nil }, say = say })

-- the remote: the cook alone is fired
local folder = ReplicatedStorage:WaitForChild(LineNames.Folder)
local remote = Instance.new("RemoteEvent")
remote.Name = LineNames.Remote
remote.Parent = folder
scope:add(remote)

-- a dish's kitchen cook seconds: its menu class's kitchen class, or the key itself when it names a kitchen class
local menuClass: { [string]: string } = {}
for _, item in MenuData.items do
	menuClass[item.key] = item.class
end

local function cookSeconds(dish: string?): number?
	if dish == nil then
		return nil
	end
	local mc = menuClass[dish]
	local class = if mc ~= nil then Kit.Food.Table.KitchenClass[mc] else dish
	local spec = if class ~= nil then Kit.Food.Kitchen.Classes[class] else nil
	return if spec ~= nil then spec.cook else nil
end

local session = LineSession.new({
	lib = { Steps = LineSteps, Config = LineConfig, Names = LineNames },
	steps = function(method)
		local m = W.Cook.Methods[method]
		return if m ~= nil then m.steps else nil
	end,
	cookSeconds = cookSeconds,
	station = function(method)
		local m = W.Cook.Methods[method]
		return if m ~= nil then stations.station(m.station) else nil
	end,
	ping = function(player: Player)
		return player:GetNetworkPing()
	end,
	bump = function(player: Player, stat, delta)
		ProfileApi.bump(player, stat, delta)
	end,
	publish = function(player: Player, state)
		remote:FireClient(player, state)
	end,
	say = say,
	perfectStat = GoalsNames.Stat.PerfectDishes,
})

scope:add(LineHooks.bind(session))
scope:add(Players.PlayerRemoving:Connect(session.clear))

-- ORDER RUSH
local rushLight = LineRushLight.new({
	Kit = Kit,
	bell = W.Pass.Bell,
	rail = function()
		return stations.station(WorkPaths.Station.Rail)
	end,
	say = say,
})
scope:add(rushLight.destroy)

local rushOn = false
local waited = 0
scope:add(RunService.Heartbeat:Connect(function(dt)
	waited += dt
	if waited < LineServerConfig.RushCheckSeconds then
		return
	end
	waited = 0
	local kitchen = FoodBus.kitchen -- typed any by FoodBus (Life fills it)
	if kitchen == nil then
		say("kitchen", "DalbitLine.Line: no kitchen on the FoodBus yet, so ORDER RUSH waits")
		return
	end
	local on, chime = LineRush.update(rushOn, kitchen, { rail = Kitchen.rail })
	rushOn = on
	rushLight.set(on, chime)
end))

script.Destroying:Once(function()
	scope:clean()
end)
