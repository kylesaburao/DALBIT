--!strict
-- The EVENTS tab's values for the clients (Kit.Events): ReplicatedStorage.DalbitPlayer.Events (a Configuration,
-- MoonNames.Config.Events) carries one attribute per Kit.Events entry; MoonHud, the client script, reads it for the
-- MOON panel's EVENTS tab.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Events. Mirror of studio/player/Events.server.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local MoonNames = require(folder:WaitForChild("MoonNames"))

local old = folder:FindFirstChild(MoonNames.Config.Events)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = MoonNames.Config.Events
for name, value in Kit.Events do
	config:SetAttribute(name, value)
end
config.Parent = folder
