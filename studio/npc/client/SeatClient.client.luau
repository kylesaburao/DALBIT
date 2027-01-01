--!strict
-- SeatOffers disables the two acquisition actions on walk-only devices.
-- Keep the player's seated reach independent of the device. During a
-- change to touch input the neighbouring seats stay out of reach until
-- the player stands. Residence93Stream manages reach inside the apartment.
-- Lifetimes: the script's connections are in `session`, ended when the script goes; the current character's SeatPart
-- watch in `character`, ended with that character.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.SeatClient. Mirror of studio/npc/client/SeatClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local SeatOffers = require(ReplicatedStorage.DalbitShared.SeatOffers)
local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local Residence = require(ReplicatedStorage.DalbitShared.Residence93Names)
local PartyNames = require("./PartyNames")

local TAG = Kit.Seats.Name
local CLASS, PROP = PartyNames.Class, PartyNames.Prop

local session = Scope.new()
SeatOffers.bind(
	session,
	{ TAG, Residence.Tag.Offer },
	CollectionService,
	game:GetService("UserInputService"),
	game:GetService("VRService")
)
local seated = false
-- a hidden prompt -> its own MaxActivationDistance. A strong table: a weak-keyed one loses a prompt whose userdata
-- proxy is collected, and its distance would never come back. showAll empties it as the player stands.
local kept: { [ProximityPrompt]: number } = {}

local function hide(instance: Instance)
	if not instance:IsA(CLASS.ProximityPrompt) then
		return
	end
	local prompt = instance :: ProximityPrompt
	if kept[prompt] == nil then
		kept[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end

local function showAll()
	for prompt, distance in kept do
		prompt.MaxActivationDistance = distance
	end
	table.clear(kept)
end

local function set(on: boolean)
	if on == seated then
		return
	end
	seated = on
	if on then
		for _, prompt in CollectionService:GetTagged(TAG) do
			hide(prompt)
		end
	else
		showAll()
	end
end

session:add(CollectionService:GetInstanceAddedSignal(TAG):Connect(function(prompt: Instance)
	if seated then
		hide(prompt)
	end
end))
session:add(CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(instance: Instance)
	if instance:IsA(CLASS.ProximityPrompt) then
		local prompt = instance :: ProximityPrompt
		if kept[prompt] ~= nil then
			prompt.MaxActivationDistance = kept[prompt]
			kept[prompt] = nil
		end
	end
end))

local character = Scope.new() -- the current character's SeatPart watch
local alive = true
session:add(function()
	alive = false
	character:clean()
end)
local function watch(body: Model)
	character:clean()
	local humanoid = body:WaitForChild(CLASS.Humanoid) :: Humanoid
	if not alive or player.Character ~= body then
		return
	end
	character:add(humanoid:GetPropertyChangedSignal(PROP.SeatPart):Connect(function()
		set(humanoid.SeatPart ~= nil)
	end))
	set(humanoid.SeatPart ~= nil)
end

session:add(player.CharacterAdded:Connect(watch))
session:add(player.CharacterRemoving:Connect(function()
	character:clean()
	set(false)
end))
session:add(script.Destroying:Connect(function()
	session:clean()
	showAll()
end))
if player.Character ~= nil then
	watch(player.Character)
end
