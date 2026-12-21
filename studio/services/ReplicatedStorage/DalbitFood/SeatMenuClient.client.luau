--!strict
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
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Scope = require("./Scope")
local Kit = require("../DalbitShared/Kit")
local session, life = Scope.new(), Scope.new()
local PROP = table.freeze({ Humanoid = "Humanoid", Seat = "SeatPart" })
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

session:add(CollectionService:GetInstanceAddedSignal(TAG):Connect(sort))
session:add(CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(prompt)
	if prompt:IsA("ProximityPrompt") then
		local distance = kept[prompt]
		if distance ~= nil and prompt.Parent ~= nil then
			prompt.MaxActivationDistance = distance
		end
		kept[prompt] = nil
	end
end))
local function leave()
	life:clean()
	mySeat = nil
	sortAll()
end
local function watch(character: Model)
	leave()
	local humanoid = character:WaitForChild(PROP.Humanoid) :: Humanoid
	if character ~= player.Character then
		return
	end
	local function changed()
		mySeat = humanoid.SeatPart
		sortAll()
	end
	life:add(humanoid:GetPropertyChangedSignal(PROP.Seat):Connect(changed))
	changed()
end
session:add(player.CharacterAdded:Connect(watch))
session:add(player.CharacterRemoving:Connect(leave))
session:add(script.Destroying:Connect(function()
	session:clean()
	life:clean()
	for prompt, distance in kept do
		prompt.MaxActivationDistance = distance
	end
end))
if player.Character ~= nil then
	watch(player.Character)
else
	sortAll()
end
