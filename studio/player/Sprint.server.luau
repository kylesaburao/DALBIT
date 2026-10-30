-- The player's movement values for the clients (Kit.Player): ReplicatedStorage.DalbitPlayer.Config (a Configuration)
-- carries one attribute per Kit.Player entry (SprintScale, read by Sprint, the client script).
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Sprint. Mirror of studio/player/Sprint.server.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")

local old = folder:FindFirstChild("Config")
if old then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = "Config"
for name, value in Kit.Player do
	config:SetAttribute(name, value)
end
config.Parent = folder
