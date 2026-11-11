--!strict
-- A held VIP booth's seat reads Reserved to a player who may not sit there (brief 61 item 32). VipBooths marks each
-- seat of a held booth with an attribute and publishes, on ReplicatedStorage.DalbitNpcs, that attribute's name, the
-- Player attributes of a VIP holder and of staff, and the text (NpcNames.Attr); for the local player this script sets
-- the ActionText of each sit prompt (the ProximityPrompts tagged with the name on the same folder's SitPromptName
-- attribute) to the text while VipBooth.reserved holds, and back to its own text otherwise. The prompt is changed on
-- this client only; SeatPrompts never writes ActionText after it makes the prompt, and refuses the press on the server.
-- Lifetimes: the script's connections are in `session`, ended when the script goes; each seat's attribute watch is in
-- its own scope, ended with the prompt. Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.VipBoothClient.
-- Mirror of studio/npc/client/VipBoothClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local player = Players.LocalPlayer

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local NpcNames = require("./NpcNames")
local PartyNames = require("./PartyNames")
local VipBooth = require("./VipBooth")

local ATTR = NpcNames.Attr

-- a published string, once VipBooths and SeatPrompts have set it
local function published(name: string): string
	local value = folder:GetAttribute(name)
	while type(value) ~= "string" do
		folder:GetAttributeChangedSignal(name):Wait()
		value = folder:GetAttribute(name)
	end
	return value
end

local TAG = published(ATTR.SitPromptName)
local HELD = published(VipBooth.Names.VipHeldName)
local VIP = published(VipBooth.Names.VipPassName)
local STAFF = published(VipBooth.Names.StaffPassName)
local RESERVED = published(VipBooth.Names.ReservedText)

local session = Scope.new()
local watched: { [ProximityPrompt]: { own: Scope.Scope, text: string } } = {}

local function update(prompt: ProximityPrompt, seat: Instance, text: string)
	local held = seat:GetAttribute(HELD) == true
	local vip = player:GetAttribute(VIP) == true
	local staff = player:GetAttribute(STAFF) == true
	local want = if VipBooth.reserved(held, vip, staff) then RESERVED else text
	if prompt.ActionText ~= want then
		prompt.ActionText = want
	end
end

local function seatOf(prompt: Instance): Instance?
	local holder = prompt.Parent
	return if holder ~= nil then holder.Parent else nil
end

local function watch(instance: Instance)
	if not instance:IsA(PartyNames.Class.ProximityPrompt) or watched[instance :: ProximityPrompt] ~= nil then
		return
	end
	local prompt = instance :: ProximityPrompt
	local seat = seatOf(prompt)
	if seat == nil then
		return
	end
	local own = Scope.new()
	local text = prompt.ActionText
	watched[prompt] = { own = own, text = text }
	own:add(seat:GetAttributeChangedSignal(HELD):Connect(function()
		update(prompt, seat, text)
	end))
	update(prompt, seat, text)
end

local function unwatch(instance: Instance)
	local entry = watched[instance :: ProximityPrompt]
	if entry ~= nil then
		entry.own:clean()
		watched[instance :: ProximityPrompt] = nil
	end
end

local function updateAll()
	for prompt, entry in watched do
		local seat = seatOf(prompt)
		if seat ~= nil then
			update(prompt, seat, entry.text)
		end
	end
end

session:add(CollectionService:GetInstanceAddedSignal(TAG):Connect(watch))
session:add(CollectionService:GetInstanceRemovedSignal(TAG):Connect(unwatch))
session:add(player:GetAttributeChangedSignal(VIP):Connect(updateAll))
session:add(player:GetAttributeChangedSignal(STAFF):Connect(updateAll))
session:add(script.Destroying:Connect(function()
	for prompt in table.clone(watched) do
		unwatch(prompt)
	end
	session:clean()
end))
for _, prompt in CollectionService:GetTagged(TAG) do
	watch(prompt)
end
