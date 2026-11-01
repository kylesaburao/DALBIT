--!strict
-- Photo mode's values for the clients (Kit.PhotoMode): ReplicatedStorage.DalbitPlayer.PhotoMode (a Configuration)
-- carries one attribute per Kit.PhotoMode entry; PhotoCamera, the client script, reads it. Its name: PhotoNames.Config.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.PhotoMode. Mirror of studio/player/PhotoMode.server.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the modules by their paths in the place (both trees are there at the server's start)
local Kit = require(ServerStorage.DalbitBuild.Kit)
local folder = ReplicatedStorage.DalbitPlayer
local Names = require(folder.PhotoNames)

local old = folder:FindFirstChild(Names.Config)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = Names.Config
for name, value in Kit.PhotoMode do
	config:SetAttribute(name, value)
end
config.Parent = folder
