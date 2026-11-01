--!strict
-- The EVENTS tab's values for the clients (Kit.Events): ReplicatedStorage.DalbitPlayer.Events (a Configuration,
-- PlayerNames.Config.Events) carries one attribute per Kit.Events entry; MoonHud, the client script, reads it for the
-- MOON panel's EVENTS tab.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Events. Mirror of studio/player/Events.server.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlayerNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.PlayerNames))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

-- the player system's folder in ReplicatedStorage and its names module, by their own names (written once here;
-- PlayerNames.Folder owns the first)
local BOOT = table.freeze({ Folder = "DalbitPlayer", Names = "PlayerNames" })
local folder = ReplicatedStorage:WaitForChild(BOOT.Folder)
local NAMES = require(folder:WaitForChild(BOOT.Names)) :: PlayerNamesT
local SHARED = NAMES.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ServerStorage:WaitForChild(P.Build):WaitForChild(P.Kit)) :: KitT

local old = folder:FindFirstChild(NAMES.Config.Events)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = NAMES.Config.Events
for name, value in Kit.Events do
	config:SetAttribute(name, value)
end
config.Parent = folder
