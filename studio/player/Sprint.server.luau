--!strict
-- The player's values for the clients: ReplicatedStorage.DalbitPlayer.Config (a Configuration) carries one attribute
-- per Kit.Player entry (SprintScale and the touch sprint disc's, read by Sprint, the client script); its child Settings
-- one per Kit.Settings.Client entry (read by the panel and the Mixer on the clients), and Settings' child Groups the
-- Mixer's groups by asset: an attribute Asset<id> per Kit.Settings.Groups asset, holding its group's name.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Sprint. Mirror of studio/player/Sprint.server.luau in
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
local CONFIG = NAMES.Config
local S = Kit.Settings
local C = S.Client

local old = folder:FindFirstChild(CONFIG.Player)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = CONFIG.Player
for name, value in Kit.Player do
	config:SetAttribute(name, value)
end
local settings = Instance.new("Configuration")
settings.Name = CONFIG.Settings
for name, value in C do
	settings:SetAttribute(name, value)
end
local groups = Instance.new("Configuration")
groups.Name = CONFIG.Groups
for group, keys in S.Groups do
	for _, key in keys do
		groups:SetAttribute(NAMES.AssetPrefix .. Kit.Sound.Assets[key].id, group)
	end
end
groups.Parent = settings
settings.Parent = config
config.Parent = folder
