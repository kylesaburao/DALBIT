-- The MOON panel's values for the clients (Kit.Moon): ReplicatedStorage.DalbitPlayer.Moon (a Configuration) carries one
-- attribute per Kit.Moon entry; MoonHud, the client script, reads it, so the MOON disc and its EVENTS tab stand without
-- the profile server.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Moon. Mirror of studio/player/Moon.server.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")

local old = folder:FindFirstChild("Moon")
if old then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = "Moon"
for name, value in Kit.Moon do
	config:SetAttribute(name, value)
end
config.Parent = folder
