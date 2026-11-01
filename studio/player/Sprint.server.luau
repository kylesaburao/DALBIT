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
type SprintNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.SprintNames))

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit")) :: KitT
-- the player system's folder in ReplicatedStorage and the names module in it, by their own names (written once here)
local FOLDER, NAMES_MODULE = "DalbitPlayer", "SprintNames"
local folder = ReplicatedStorage:WaitForChild(FOLDER)
local NAMES = require(folder:WaitForChild(NAMES_MODULE)) :: SprintNamesT
local S = Kit.Settings
local C = S.Client

local old = folder:FindFirstChild(NAMES.Config)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = NAMES.Config
for name, value in Kit.Player do
	config:SetAttribute(name, value)
end
local settings = Instance.new("Configuration")
settings.Name = NAMES.Settings
for name, value in C do
	settings:SetAttribute(name, value)
end
local groups = Instance.new("Configuration")
groups.Name = NAMES.Groups
for group, keys in S.Groups do
	for _, key in keys do
		groups:SetAttribute(NAMES.AssetPrefix .. Kit.Sound.Assets[key].id, group)
	end
end
groups.Parent = settings
settings.Parent = config
config.Parent = folder
