--!strict
-- The house UI kit for the clients (Kit.Display): ReplicatedStorage.DalbitDisplay (a Configuration) carries one
-- attribute per Kit.Display entry, by its name (Kit.Display's header says each one's type and how a client rebuilds
-- a font). Every screen UI and digital display reads its look from it. Its child Configuration Loading carries one
-- attribute per Kit.Loading entry the same way, for the loading screen (ReplicatedFirst.Loading); the child is in place
-- before the parent is parented, so both replicate together.
-- Script (RunContext Legacy) at ServerScriptService.DalbitDisplay.Display. Mirror of studio/display/Display.server.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local NAME = "DalbitDisplay"

local old = ReplicatedStorage:FindFirstChild(NAME)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = NAME
for name, value in Kit.Display do
	config:SetAttribute(name, value)
end
local loading = Instance.new("Configuration")
loading.Name = "Loading"
for name, value in Kit.Loading do
	loading:SetAttribute(name, value)
end
loading.Parent = config
config.Parent = ReplicatedStorage
