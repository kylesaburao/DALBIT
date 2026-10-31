-- A seated player sees no sit prompt (brief 28, the user: "when seated, sit down prompt for other seats should not
-- appear. It looks cluttered and doesn't make sense"). While the local player's Humanoid has a SeatPart (any Seat or
-- VehicleSeat), every seat's sit prompt (the ProximityPrompts tagged with the name ServerScriptService.DalbitNpcs.
-- SeatPrompts publishes on this folder's attribute SitPromptName, Kit.Seats.Name) is hidden for this player only:
-- its MaxActivationDistance set to 0 on this client. SeatPrompts sets that distance once, as it makes the prompt, and
-- only ever changes Enabled, so the local value holds; the prompt's own distance is kept and put back as the player
-- stands (jumps out, is unseated, dies or respawns), when the prompts show again under SeatPrompts' rules. A prompt
-- streamed in or made while the player sits is hidden as it arrives. Every other prompt (a table's menu, the grill,
-- the bill, the lifts' calls) is untouched, and the server refuses a seated player's press as well.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.SeatClient. Mirror of studio/npc/client/SeatClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local folder = script.Parent
local player = Players.LocalPlayer

-- Kit.Seats.ClientAttribute: this client cannot read Kit (ServerStorage), so the attribute's name is written here too
local ATTRIBUTE = "SitPromptName"

local name = folder:GetAttribute(ATTRIBUTE)
while not name do
	folder:GetAttributeChangedSignal(ATTRIBUTE):Wait()
	name = folder:GetAttribute(ATTRIBUTE)
end

local seated = false
-- a hidden prompt -> its own MaxActivationDistance. A strong table: a weak-keyed one loses a prompt whose userdata
-- proxy is collected, and its distance would never come back. showAll empties it as the player stands.
local kept = {}

local function hide(prompt: Instance)
	if prompt:IsA("ProximityPrompt") and kept[prompt] == nil then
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
		for _, prompt in CollectionService:GetTagged(name) do
			hide(prompt)
		end
	else
		showAll()
	end
end

CollectionService:GetInstanceAddedSignal(name):Connect(function(prompt)
	if seated then
		hide(prompt)
	end
end)

local watching = nil -- the current character's SeatPart connection
local function watch(character: Model)
	if watching then
		watching:Disconnect()
		watching = nil
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	watching = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		set(humanoid.SeatPart ~= nil)
	end)
	set(humanoid.SeatPart ~= nil)
end

player.CharacterAdded:Connect(watch)
player.CharacterRemoving:Connect(function()
	set(false)
end)
if player.Character then
	watch(player.Character)
end
