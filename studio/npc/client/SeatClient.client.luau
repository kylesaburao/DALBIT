--!strict
-- A seated player sees no sit prompt (brief 28, the user: "when seated, sit down prompt for other seats should not
-- appear. It looks cluttered and doesn't make sense"). While the local player's Humanoid has a SeatPart (any Seat or
-- VehicleSeat), every seat's sit prompt (the ProximityPrompts tagged with the name ServerScriptService.DalbitNpcs.
-- SeatPrompts publishes on this folder's attribute NpcNames.Attr.SitPromptName, Kit.Seats.Name) is hidden for this
-- player only: its MaxActivationDistance set to 0 on this client. SeatPrompts sets that distance once, as it makes the
-- prompt, and only ever changes Enabled, so the local value holds; the prompt's own distance is kept and put back as
-- the player stands (jumps out, is unseated, dies or respawns), when the prompts show again under SeatPrompts' rules. A
-- prompt streamed in or made while the player sits is hidden as it arrives. Every other prompt (a table's menu, the grill,
-- the bill, the lifts' calls) is untouched, and the server refuses a seated player's press as well.
-- Lifetimes: the script's connections are in `session`, ended when the script goes; the current character's SeatPart
-- watch in `character`, ended with that character. Names: NpcNames.Attr, PartyNames.Class and Prop.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.SeatClient. Mirror of studio/npc/client/SeatClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local player = Players.LocalPlayer

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local NpcNames = require("./NpcNames")
local PartyNames = require("./PartyNames")

local ATTRIBUTE = NpcNames.Attr.SitPromptName
local CLASS, PROP = PartyNames.Class, PartyNames.Prop

-- the sit prompts' tag, once SeatPrompts has published it
local function tagName(): string
	local value = folder:GetAttribute(ATTRIBUTE)
	while type(value) ~= "string" do
		folder:GetAttributeChangedSignal(ATTRIBUTE):Wait()
		value = folder:GetAttribute(ATTRIBUTE)
	end
	return value
end
local TAG = tagName()

local session = Scope.new()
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

local character = Scope.new() -- the current character's SeatPart watch
session:add(character)
local function watch(body: Model)
	character:clean()
	local humanoid = body:WaitForChild(CLASS.Humanoid) :: Humanoid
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
