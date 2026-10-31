-- The player's values for the clients: ReplicatedStorage.DalbitPlayer.Config (a Configuration) carries one attribute
-- per Kit.Player entry (SprintScale and the touch sprint disc's, read by Sprint, the client script); its child Settings
-- one per Kit.Settings.Client entry (read by the settings' scripts: Settings beside this one, and the panel and the
-- Mixer on the clients), and Settings' child Groups the Mixer's groups by asset: an attribute Asset<id> per
-- Kit.Settings.Groups asset, holding its group's name.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Sprint. Mirror of studio/player/Sprint.server.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local S = Kit.Settings
local C = S.Client

local old = folder:FindFirstChild("Config")
if old then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = "Config"
for name, value in Kit.Player do
	config:SetAttribute(name, value)
end
local settings = Instance.new("Configuration")
settings.Name = "Settings"
for name, value in C do
	settings:SetAttribute(name, value)
end
local groups = Instance.new("Configuration")
groups.Name = "Groups"
for group, keys in S.Groups do
	for _, key in keys do
		groups:SetAttribute("Asset" .. Kit.Sound.Assets[key].id, group)
	end
end
groups.Parent = settings
settings.Parent = config
config.Parent = folder
