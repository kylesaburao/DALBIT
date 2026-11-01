--!strict
-- The MOON panel's values for the clients (Kit.MoonPanel): ReplicatedStorage.DalbitPlayer.Moon (a Configuration,
-- MoonNames.Config.Moon) carries one attribute per Kit.MoonPanel entry; MoonHud, the client script, reads it, so the
-- MOON disc and its EVENTS tab stand without the profile server.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Moon. Mirror of studio/player/Moon.server.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local MoonNames = require(folder:WaitForChild("MoonNames"))

local old = folder:FindFirstChild(MoonNames.Config.Moon)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = MoonNames.Config.Moon
for name, value in Kit.MoonPanel do
	config:SetAttribute(name, value)
end
config.Parent = folder
