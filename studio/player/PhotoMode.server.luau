-- Photo mode's values for the clients (Kit.PhotoMode): ReplicatedStorage.DalbitPlayer.PhotoMode (a Configuration)
-- carries one attribute per Kit.PhotoMode entry; PhotoCamera, the client script, reads it. Its name: PhotoNames.Config.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.PhotoMode. Mirror of studio/player/PhotoMode.server.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the player folder and the names module: the two names read before PhotoNames is (its folder, its own name)
local BOOT = table.freeze({ Folder = "DalbitPlayer", Names = "PhotoNames" })

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild(BOOT.Folder)
local Names = require(folder:WaitForChild(BOOT.Names))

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
