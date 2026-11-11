--!strict
-- Photo mode's values for the clients (Kit.PhotoMode): ReplicatedStorage.DalbitPlayer.PhotoMode (a Configuration)
-- carries one attribute per Kit.PhotoMode entry; PhotoCamera, the client script, reads it. Its name: PlayerNames.Config.PhotoMode.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.PhotoMode. Mirror of studio/player/PhotoMode.server.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlayerNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.PlayerNames))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

-- the player system's folder in ReplicatedStorage and its names module, by their own names (written once here;
-- PlayerNames.Folder owns the first)
local BOOT = table.freeze({ Folder = "DalbitPlayer", Names = "PlayerNames" })
local folder = ReplicatedStorage:WaitForChild(BOOT.Folder)
local NAMES = require(folder:WaitForChild(BOOT.Names)) :: PlayerNamesT
local SHARED = NAMES.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ServerStorage:WaitForChild(P.Build):WaitForChild(P.Kit)) :: KitT

local old = folder:FindFirstChild(NAMES.Config.PhotoMode)
if old ~= nil then
	old:Destroy()
end

-- the pass's price, from Kit.Store (the store core's table) when there is one: nil before it exists, so no price shows
local STORE = "Store"
type StoreT = { Passes: { PhotoExtras: { Robux: number? }? }? }
local function passRobux(): number?
	local store = rawget(Kit, STORE) :: StoreT?
	if store == nil or store.Passes == nil or store.Passes.PhotoExtras == nil then
		return nil
	end
	return store.Passes.PhotoExtras.Robux
end

-- an entry as attributes of `owner`: a number, string, boolean or Color3 as one attribute; a table as a child
-- Configuration named for it, so Kit.PhotoMode's Filters and Frames reach the client with their looks
local function publish(owner: Instance, name: string, value: any)
	if type(value) ~= "table" then
		owner:SetAttribute(name, value)
		return
	end
	local child = Instance.new("Configuration")
	child.Name = name
	for key, entry in value do
		publish(child, key, entry)
	end
	child.Parent = owner
end

local config = Instance.new("Configuration")
config.Name = NAMES.Config.PhotoMode
for name, value in Kit.PhotoMode do
	publish(config, name, value)
end
local robux = passRobux()
if robux ~= nil then
	config:SetAttribute(Kit.PhotoMode.PassRobuxName, robux)
end
config.Parent = folder
