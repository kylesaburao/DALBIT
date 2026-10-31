-- Photo mode's values for the clients (Kit.PhotoMode): ReplicatedStorage.DalbitPlayer.PhotoMode (a Configuration)
-- carries one attribute per Kit.PhotoMode entry; PhotoCamera, the client script, reads it.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.PhotoMode. Mirror of studio/player/PhotoMode.server.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")

local old = folder:FindFirstChild("PhotoMode")
if old then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = "PhotoMode"
for name, value in Kit.PhotoMode do
	config:SetAttribute(name, value)
end
config.Parent = folder
