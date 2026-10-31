-- A tablet place's seat MENU prompts, shown to each seat's occupant alone (brief 23 answer 11, DECISIONS b22-f21: one
-- ordering menu at every order point). Every seat of a tablet place carries its own MENU prompt (ServerScriptService.
-- DalbitFood.Food: named Kit.Food.Table.PromptName with the tablet prompt's words and look, parented to the Seat,
-- tagged Kit.Food.Table.SeatPromptTag). On this client each such prompt is hidden (its MaxActivationDistance 0) unless
-- the local player's Humanoid.SeatPart is that prompt's seat; its own distance is kept and put back while they sit
-- there. It changes only the prompts with that tag: the sit prompts (ReplicatedStorage.DalbitNpcs.SeatClient, tagged
-- with Kit.Seats.Name) and the tablets' prompts (under Workspace.DalbitFood/Tablets, PlaceClient) are left alone, and
-- the server refuses a press by anyone but the seat's occupant as well.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.SeatMenuClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/SeatMenuClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local TAG = Kit.Food.Table.SeatPromptTag
local player = Players.LocalPlayer

local mySeat: Instance? = nil
-- a hidden prompt -> its own MaxActivationDistance (a strong table, as SeatClient's: a weak one could lose it)
local kept: { [ProximityPrompt]: number } = {}

local function sort(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local shown = mySeat ~= nil and prompt.Parent == mySeat
	if shown and kept[prompt] ~= nil then
		prompt.MaxActivationDistance = kept[prompt]
		kept[prompt] = nil
	elseif not shown and kept[prompt] == nil then
		kept[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end

local function sortAll()
	for _, prompt in CollectionService:GetTagged(TAG) do
		sort(prompt)
	end
	for prompt in kept do
		if prompt.Parent == nil then
			kept[prompt] = nil
		end
	end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(sort)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(prompt)
	kept[prompt :: ProximityPrompt] = nil
end)

local watching: RBXScriptConnection? = nil -- the current character's SeatPart connection
local function watch(character: Model)
	if watching then
		watching:Disconnect()
		watching = nil
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	watching = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		mySeat = humanoid.SeatPart
		sortAll()
	end)
	mySeat = humanoid.SeatPart
	sortAll()
end

player.CharacterAdded:Connect(watch)
player.CharacterRemoving:Connect(function()
	mySeat = nil
	sortAll()
end)
if player.Character then
	watch(player.Character)
end
sortAll()
